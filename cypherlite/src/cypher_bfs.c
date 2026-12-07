/*
** Cypherlite: native C bidirectional BFS virtual table for shortestPath()
** and allShortestPaths().
**
** Table-valued function:
**   cypher_bfs(dir, types, min_depth, max_depth, mode)
**
** Output columns:
**   st     INTEGER   start node id
**   en     INTEGER   end node id
**   depth  INTEGER   hop count
**   path   TEXT      "," for depth 0, or ",e1,e2,...,ed,"
**   npath  TEXT      ",n0," for depth 0, or ",n0,n1,...,nd,"
**
** Hidden arguments:
**   _dir   INTEGER   1 (src->dst), -1 (dst->src), 0 (undirected)
**   _types TEXT      "" for any type, or JSON array of allowed type names
**   _min   INTEGER   0 or 1
**   _max   INTEGER   -1 (unbounded) or >= 0
**   _mode  INTEGER   1 (shortestPath) or 2 (allShortestPaths)
**
** Supported query plans (xBestIndex):
**   1. st=? AND en=?  -> bidirectional BFS, expanding the smaller frontier
**                        (cost 10); when one end repeats across calls, a
**                        tree from it kept on the cursor answers instead
**   2. st=?           -> forward single-source BFS (cost 200)
**   3. en=?           -> reverse single-source BFS (cost 200)
**
** Reads edges through cached prepared statements over the covering indexes
** cypher_edges_src(src, type, id, dst) and cypher_edges_dst(dst, type, id, src).
*/
#include "cypherInt.h"
#include "sqlite3.h"

#include <stdlib.h>
#include <string.h>

/* ------------------------------------------------------------------ */
/* Dynamic hash map of visited nodes + parent edge pool                */
/* ------------------------------------------------------------------ */

typedef struct BfsEdge BfsEdge;
struct BfsEdge {
  int iParent;           /* index in BfsGraph.aNode of predecessor */
  sqlite3_int64 iEdgeId; /* cypher_edges.id */
  int iNext;             /* next parent edge index, or -1 */
};

typedef struct BfsNode BfsNode;
struct BfsNode {
  sqlite3_int64 iId;     /* cypher_nodes.id */
  int iDist;             /* shortest distance from origin */
  int iFirstEdge;        /* head of parent edge linked list, or -1 */
  int bMeet;             /* 1 if already recorded as a meeting node */
  sqlite3_int64 iBranch; /* first edge id from origin (>0), or -1 if multiple */
};

typedef struct BfsGraph BfsGraph;
struct BfsGraph {
  BfsNode *aNode;
  int nNode;
  int nNodeAlloc;
  BfsEdge *aEdge;
  int nEdge;
  int nEdgeAlloc;
  int *aHash;            /* open-addressing hash table -> node index + 1 (0 = empty) */
  int nHashMask;         /* capacity - 1 (power of 2) */
  int oom;
};

static void graphInit(BfsGraph *g){
  memset(g, 0, sizeof(*g));
}

static void graphFree(BfsGraph *g){
  sqlite3_free(g->aNode);
  sqlite3_free(g->aEdge);
  sqlite3_free(g->aHash);
  memset(g, 0, sizeof(*g));
}

static unsigned int hashId(sqlite3_int64 id){
  sqlite3_uint64 x = (sqlite3_uint64)id;
  x ^= x >> 33;
  x *= (sqlite3_uint64)0xff51afd7ed558ccdULL;
  x ^= x >> 33;
  x *= (sqlite3_uint64)0xc4ceb9fe1a85ec53ULL;
  x ^= x >> 33;
  return (unsigned int)x;
}

static int graphGrowHash(BfsGraph *g, int nCap){
  int *aNew = (int*)sqlite3_malloc64((sqlite3_uint64)nCap * sizeof(int));
  int mask = nCap - 1;
  int i;
  if( aNew==0 ){ g->oom = 1; return 0; }
  memset(aNew, 0, (size_t)nCap * sizeof(int));
  for(i=0; i<g->nNode; i++){
    unsigned int h = hashId(g->aNode[i].iId) & (unsigned int)mask;
    while( aNew[h]!=0 ) h = (h + 1) & (unsigned int)mask;
    aNew[h] = i + 1;
  }
  sqlite3_free(g->aHash);
  g->aHash = aNew;
  g->nHashMask = mask;
  return 1;
}

static int graphFind(const BfsGraph *g, sqlite3_int64 id){
  unsigned int h;
  if( g->aHash==0 ) return -1;
  h = hashId(id) & (unsigned int)g->nHashMask;
  while( g->aHash[h]!=0 ){
    int idx = g->aHash[h] - 1;
    if( g->aNode[idx].iId==id ) return idx;
    h = (h + 1) & (unsigned int)g->nHashMask;
  }
  return -1;
}

static int graphAddNode(BfsGraph *g, sqlite3_int64 id, int iDist, sqlite3_int64 iBranch){
  unsigned int h;
  int idx;
  if( g->oom ) return -1;
  if( g->aHash==0 || (g->nNode + 1) * 2 > g->nHashMask + 1 ){
    int nCap = g->aHash ? (g->nHashMask + 1) * 2 : 64;
    if( !graphGrowHash(g, nCap) ) return -1;
  }
  if( g->nNode>=g->nNodeAlloc ){
    int nNew = g->nNodeAlloc ? g->nNodeAlloc * 2 : 64;
    BfsNode *aNew = (BfsNode*)sqlite3_realloc64(g->aNode, (sqlite3_uint64)nNew * sizeof(BfsNode));
    if( aNew==0 ){ g->oom = 1; return -1; }
    g->aNode = aNew;
    g->nNodeAlloc = nNew;
  }
  idx = g->nNode++;
  g->aNode[idx].iId = id;
  g->aNode[idx].iDist = iDist;
  g->aNode[idx].iFirstEdge = -1;
  g->aNode[idx].bMeet = 0;
  g->aNode[idx].iBranch = iBranch;
  h = hashId(id) & (unsigned int)g->nHashMask;
  while( g->aHash[h]!=0 ) h = (h + 1) & (unsigned int)g->nHashMask;
  g->aHash[h] = idx + 1;
  return idx;
}

static void graphAddEdge(BfsGraph *g, int iNode, int iParent, sqlite3_int64 iEdgeId){
  int idx;
  if( g->oom ) return;
  if( g->nEdge>=g->nEdgeAlloc ){
    int nNew = g->nEdgeAlloc ? g->nEdgeAlloc * 2 : 128;
    BfsEdge *aNew = (BfsEdge*)sqlite3_realloc64(g->aEdge, (sqlite3_uint64)nNew * sizeof(BfsEdge));
    if( aNew==0 ){ g->oom = 1; return; }
    g->aEdge = aNew;
    g->nEdgeAlloc = nNew;
  }
  idx = g->nEdge++;
  g->aEdge[idx].iParent = iParent;
  g->aEdge[idx].iEdgeId = iEdgeId;
  g->aEdge[idx].iNext = g->aNode[iNode].iFirstEdge;
  g->aNode[iNode].iFirstEdge = idx;
}

/* ------------------------------------------------------------------ */
/* Dynamic integer array (frontiers, meeting lists, DFS scratch)       */
/* ------------------------------------------------------------------ */

typedef struct IntVec IntVec;
struct IntVec {
  int *a;
  int n;
  int nAlloc;
  int oom;
};

static void vecInit(IntVec *v){ memset(v, 0, sizeof(*v)); }
static void vecFree(IntVec *v){ sqlite3_free(v->a); memset(v, 0, sizeof(*v)); }
static void vecPush(IntVec *v, int x){
  if( v->oom ) return;
  if( v->n>=v->nAlloc ){
    int nNew = v->nAlloc ? v->nAlloc * 2 : 32;
    int *aNew = (int*)sqlite3_realloc64(v->a, (sqlite3_uint64)nNew * sizeof(int));
    if( aNew==0 ){ v->oom = 1; return; }
    v->a = aNew;
    v->nAlloc = nNew;
  }
  v->a[v->n++] = x;
}

/* ------------------------------------------------------------------ */
/* Output row buffer                                                   */
/* ------------------------------------------------------------------ */

typedef struct BfsRow BfsRow;
struct BfsRow {
  sqlite3_int64 st;
  sqlite3_int64 en;
  int depth;
  char *zPath;            /* NULL until read, for a row of the cursor's tree */
  char *zNPath;
  int iNode;              /* >=0: the row is the tree path to this tree node */
};

typedef struct BfsResult BfsResult;
struct BfsResult {
  BfsRow *a;
  int n;
  int nAlloc;
  int oom;
};

static void resClear(BfsResult *r){
  int i;
  for(i=0; i<r->n; i++){
    sqlite3_free(r->a[i].zPath);
    sqlite3_free(r->a[i].zNPath);
  }
  r->n = 0;
  r->oom = 0;
}

static void resFree(BfsResult *r){
  resClear(r);
  sqlite3_free(r->a);
  memset(r, 0, sizeof(*r));
}

/* Format node ids (nDepth+1 entries) and edge ids (nDepth entries) into
** ",e1,...,ed," and ",n0,...,nd," and append to BfsResult. */
static void resEmit(BfsResult *r, const sqlite3_int64 *aNodes,
                    const sqlite3_int64 *aEdges, int nDepth){
  sqlite3_str *sp, *sn;
  char *zp, *zn;
  int i;
  if( r->oom ) return;
  if( r->n>=r->nAlloc ){
    int nNew = r->nAlloc ? r->nAlloc * 2 : 16;
    BfsRow *aNew = (BfsRow*)sqlite3_realloc64(r->a, (sqlite3_uint64)nNew * sizeof(BfsRow));
    if( aNew==0 ){ r->oom = 1; return; }
    r->a = aNew;
    r->nAlloc = nNew;
  }
  sp = sqlite3_str_new(0);
  sn = sqlite3_str_new(0);
  sqlite3_str_appendchar(sp, 1, ',');
  for(i=0; i<nDepth; i++){
    sqlite3_str_appendf(sp, "%lld,", aEdges[i]);
  }
  sqlite3_str_appendchar(sn, 1, ',');
  for(i=0; i<=nDepth; i++){
    sqlite3_str_appendf(sn, "%lld,", aNodes[i]);
  }
  zp = sqlite3_str_finish(sp);
  zn = sqlite3_str_finish(sn);
  if( zp==0 || zn==0 ){
    sqlite3_free(zp);
    sqlite3_free(zn);
    r->oom = 1;
    return;
  }
  r->a[r->n].st = aNodes[0];
  r->a[r->n].en = aNodes[nDepth];
  r->a[r->n].depth = nDepth;
  r->a[r->n].zPath = zp;
  r->a[r->n].zNPath = zn;
  r->a[r->n].iNode = -1;
  r->n++;
}

/* A row whose path is the cursor's tree path to tree node iNode: its text
** is built only if a query reads it (see bfsColumn()), so that a search
** reaching many nodes costs little when the query keeps few of them. */
static void resEmitLazy(BfsResult *r, sqlite3_int64 st, sqlite3_int64 en,
                        int nDepth, int iNode){
  if( r->oom ) return;
  if( r->n>=r->nAlloc ){
    int nNew = r->nAlloc ? r->nAlloc * 2 : 16;
    BfsRow *aNew = (BfsRow*)sqlite3_realloc64(r->a, (sqlite3_uint64)nNew * sizeof(BfsRow));
    if( aNew==0 ){ r->oom = 1; return; }
    r->a = aNew;
    r->nAlloc = nNew;
  }
  r->a[r->n].st = st;
  r->a[r->n].en = en;
  r->a[r->n].depth = nDepth;
  r->a[r->n].zPath = 0;
  r->a[r->n].zNPath = 0;
  r->a[r->n].iNode = iNode;
  r->n++;
}

/* ------------------------------------------------------------------ */
/* Virtual table and cursor structures                                 */
/* ------------------------------------------------------------------ */

typedef struct BfsVtab BfsVtab;
struct BfsVtab {
  sqlite3_vtab base;
  sqlite3 *db;
};

typedef struct BfsCursor BfsCursor;
struct BfsCursor {
  sqlite3_vtab_cursor base;
  sqlite3 *db;
  sqlite3_stmt *pOutAny;  /* SELECT id, dst FROM main.cypher_edges WHERE src=? */
  sqlite3_stmt *pInAny;   /* SELECT id, src FROM main.cypher_edges WHERE dst=? */
  sqlite3_stmt *pOutOne;  /* SELECT id, dst FROM main.cypher_edges WHERE src=? AND type=? */
  sqlite3_stmt *pInOne;   /* SELECT id, src FROM main.cypher_edges WHERE dst=? AND type=? */
  BfsResult res;
  int iCur;
  int rc;                 /* SQLITE_OK, SQLITE_NOMEM, SQLITE_INTERRUPT, or SQLITE_ERROR */
  /* A breadth-first tree from one node, grown a layer at a time and kept
  ** across xFilter calls with the same arguments: a single-source plan
  ** reads it whole, and a st=? AND en=? plan whose start (or end) repeats
  ** answers each new pair from it instead of searching again. */
  BfsGraph tree;
  IntVec treeCur;         /* the tree's frontier: nodes at depth treeDepth */
  int treeDepth;
  int bTree;              /* the tree is in use */
  int bTreeDone;          /* no node is left to discover */
  int bTreeReverse;       /* searched backwards (from an end node) */
  sqlite3_int64 iTreeOrigin;
  char *zTreeKey;         /* the arguments the tree was built with */
  sqlite3_int64 iLastSt, iLastEn;
  int nSameSt, nSameEn;   /* consecutive st=? AND en=? calls sharing st, en */
  char *zLastKey;
};

/* Lazily prepare one of the 4 adjacency statements on the cursor. */
static sqlite3_stmt *bfsStmt(BfsCursor *c, int bIn, int bTyped){
  sqlite3_stmt **pp = bIn ? (bTyped ? &c->pInOne : &c->pInAny)
                          : (bTyped ? &c->pOutOne : &c->pOutAny);
  if( *pp==0 ){
    const char *zSql = bIn
      ? (bTyped ? "SELECT id, src FROM main.cypher_edges WHERE dst=?1 AND type=?2"
                : "SELECT id, src FROM main.cypher_edges WHERE dst=?1")
      : (bTyped ? "SELECT id, dst FROM main.cypher_edges WHERE src=?1 AND type=?2"
                : "SELECT id, dst FROM main.cypher_edges WHERE src=?1");
    int rc = sqlite3_prepare_v2(c->db, zSql, -1, pp, 0);
    if( rc!=SQLITE_OK ){
      c->rc = rc;
      return 0;
    }
  }
  return *pp;
}

/* ------------------------------------------------------------------ */
/* Type-filter list parser ("" -> any, or JSON string array)           */
/* ------------------------------------------------------------------ */

typedef struct TypeFilter TypeFilter;
struct TypeFilter {
  char **az;
  int n;
};

static void typeFilterFree(TypeFilter *tf){
  int i;
  for(i=0; i<tf->n; i++) sqlite3_free(tf->az[i]);
  sqlite3_free(tf->az);
  tf->az = 0;
  tf->n = 0;
}

/* Decode _types argument: "" or NULL means any type (n==0). Otherwise a
** JSON array of strings '["T1","T2"]'. Deduplicates identical names. */
static int typeFilterParse(TypeFilter *tf, const char *z){
  const char *p;
  tf->az = 0;
  tf->n = 0;
  if( z==0 || z[0]==0 ) return SQLITE_OK;
  p = z;
  while( *p==' ' || *p=='\t' ) p++;
  if( *p!='[' ) return SQLITE_OK;
  p++;
  for(;;){
    sqlite3_str *s;
    char *zTok;
    int i, bDup = 0;
    while( *p==' ' || *p=='\t' || *p==',' ) p++;
    if( *p==']' || *p==0 ) break;
    if( *p!='"' ) break;
    p++;
    s = sqlite3_str_new(0);
    while( *p && *p!='"' ){
      if( *p=='\\' && p[1] ){
        p++;
        switch( *p ){
          case 'n': sqlite3_str_appendchar(s, 1, '\n'); break;
          case 'r': sqlite3_str_appendchar(s, 1, '\r'); break;
          case 't': sqlite3_str_appendchar(s, 1, '\t'); break;
          default:  sqlite3_str_appendchar(s, 1, *p); break;
        }
        p++;
      }else{
        sqlite3_str_appendchar(s, 1, *p++);
      }
    }
    if( *p=='"' ) p++;
    zTok = sqlite3_str_finish(s);
    if( zTok==0 ){
      typeFilterFree(tf);
      return SQLITE_NOMEM;
    }
    for(i=0; i<tf->n; i++){
      if( strcmp(tf->az[i], zTok)==0 ){ bDup = 1; break; }
    }
    if( bDup ){
      sqlite3_free(zTok);
    }else{
      char **aNew = (char**)sqlite3_realloc64(tf->az, (sqlite3_uint64)(tf->n+1) * sizeof(char*));
      if( aNew==0 ){
        sqlite3_free(zTok);
        typeFilterFree(tf);
        return SQLITE_NOMEM;
      }
      tf->az = aNew;
      tf->az[tf->n++] = zTok;
    }
  }
  return SQLITE_OK;
}

/* ------------------------------------------------------------------ */
/* Edge iteration callback helper                                      */
/* ------------------------------------------------------------------ */

typedef void (*EdgeCallback)(void *pCtx, sqlite3_int64 iEdgeId, sqlite3_int64 iNbr);

/* Iterate all incident edges of node iNode in direction eDir (1=out,
** -1=in, 0=both) matching pTypes. For eDir==0, self-loops are yielded only
** during the outgoing pass (matching "e.src <> e.dst" on the reverse pass). */
static void forEachEdge(BfsCursor *c, sqlite3_int64 iNode, int eDir,
                        const TypeFilter *pTypes, EdgeCallback xCb, void *pCtx){
  int pass, nPass = eDir==0 ? 2 : 1;
  for(pass=0; pass<nPass && c->rc==SQLITE_OK; pass++){
    int bIn = (eDir==-1) || (eDir==0 && pass==1);
    int bSkipLoop = (eDir==0 && pass==1);
    int t, nT = pTypes->n>0 ? pTypes->n : 1;
    for(t=0; t<nT && c->rc==SQLITE_OK; t++){
      sqlite3_stmt *pStmt = bfsStmt(c, bIn, pTypes->n>0);
      int rc;
      if( pStmt==0 ) return;
      sqlite3_reset(pStmt);
      sqlite3_bind_int64(pStmt, 1, iNode);
      if( pTypes->n>0 ){
        sqlite3_bind_text(pStmt, 2, pTypes->az[t], -1, SQLITE_STATIC);
      }
      while( (rc = sqlite3_step(pStmt))==SQLITE_ROW ){
        sqlite3_int64 iEdge = sqlite3_column_int64(pStmt, 0);
        sqlite3_int64 iNbr = sqlite3_column_int64(pStmt, 1);
        if( bSkipLoop && iNbr==iNode ) continue;
        xCb(pCtx, iEdge, iNbr);
        if( c->rc!=SQLITE_OK ) break;
      }
      sqlite3_reset(pStmt);
      if( rc!=SQLITE_DONE && rc!=SQLITE_ROW && c->rc==SQLITE_OK ){
        c->rc = rc;
      }
    }
  }
}

/* ------------------------------------------------------------------ */
/* Path reconstruction helpers                                         */
/* ------------------------------------------------------------------ */

/* Flat path storage used when combining two halves (bidirectional BFS or
** undirected cycles). Each path of length L stores L+1 nodes and L edges. */
typedef struct PathSet PathSet;
struct PathSet {
  sqlite3_int64 *aNodes;  /* nPath * (nLen + 1) */
  sqlite3_int64 *aEdges;  /* nPath * nLen */
  int nLen;
  int nPath;
  int nAlloc;
  int oom;
};

static void pathSetInit(PathSet *ps, int nLen){
  memset(ps, 0, sizeof(*ps));
  ps->nLen = nLen;
}
static void pathSetFree(PathSet *ps){
  sqlite3_free(ps->aNodes);
  sqlite3_free(ps->aEdges);
  memset(ps, 0, sizeof(*ps));
}
static void pathSetAdd(PathSet *ps, const sqlite3_int64 *aN, const sqlite3_int64 *aE){
  if( ps->oom ) return;
  if( ps->nPath>=ps->nAlloc ){
    int nNew = ps->nAlloc ? ps->nAlloc * 2 : 8;
    sqlite3_int64 *an = (sqlite3_int64*)sqlite3_realloc64(
        ps->aNodes, (sqlite3_uint64)nNew * (sqlite3_uint64)(ps->nLen + 1) * sizeof(sqlite3_int64));
    sqlite3_int64 *ae = ps->nLen>0 ? (sqlite3_int64*)sqlite3_realloc64(
        ps->aEdges, (sqlite3_uint64)nNew * (sqlite3_uint64)ps->nLen * sizeof(sqlite3_int64)) : 0;
    if( an==0 || (ps->nLen>0 && ae==0) ){
      if( an ) ps->aNodes = an;
      if( ae ) ps->aEdges = ae;
      ps->oom = 1;
      return;
    }
    ps->aNodes = an;
    ps->aEdges = ae;
    ps->nAlloc = nNew;
  }
  memcpy(ps->aNodes + (size_t)ps->nPath * (size_t)(ps->nLen + 1),
         aN, (size_t)(ps->nLen + 1) * sizeof(sqlite3_int64));
  if( ps->nLen>0 ){
    memcpy(ps->aEdges + (size_t)ps->nPath * (size_t)ps->nLen,
           aE, (size_t)ps->nLen * sizeof(sqlite3_int64));
  }
  ps->nPath++;
}

/* Recursively collect shortest paths from origin to iNodeIdx in g.
** Stored in forward order (origin -> ... -> node) if !bReverse, or in
** reverse order (node -> ... -> origin) if bReverse. */
typedef struct CollectCtx CollectCtx;
struct CollectCtx {
  const BfsGraph *g;
  PathSet *ps;
  sqlite3_int64 *aN;
  sqlite3_int64 *aE;
  int nLen;
  int bReverse;
  int bSingle;
  sqlite3 *db;
  int *pRc;
};

/* Every path from origin to iStart in g's parent lists, depth first. An
** explicit stack, not recursion: a path may be many thousands of hops. */
static void collectDfs(CollectCtx *ctx, int iStart, int nLen){
  const BfsGraph *g = ctx->g;
  int *aAt = 0, *aIt = 0, lvl;
  if( nLen==0 ){
    ctx->aN[0] = g->aNode[iStart].iId;
    pathSetAdd(ctx->ps, ctx->aN, ctx->aE);
    return;
  }
  aAt = (int*)sqlite3_malloc64((sqlite3_uint64)(nLen+1) * sizeof(int));
  aIt = (int*)sqlite3_malloc64((sqlite3_uint64)(nLen+1) * sizeof(int));
  if( aAt==0 || aIt==0 ){
    sqlite3_free(aAt); sqlite3_free(aIt);
    ctx->ps->oom = 1;
    return;
  }
  /* level l: the node l hops from iStart, with nLen-l hops left to origin */
  aAt[0] = iStart;
  aIt[0] = g->aNode[iStart].iFirstEdge;
  ctx->aN[ctx->bReverse ? 0 : nLen] = g->aNode[iStart].iId;
  lvl = 0;
  while( lvl>=0 ){
    int ei = aIt[lvl], iRem = nLen - lvl;
    const BfsEdge *e;
    if( ctx->ps->oom || *ctx->pRc!=SQLITE_OK ) break;
    if( ctx->bSingle && ctx->ps->nPath>0 ) break;
    if( sqlite3_is_interrupted(ctx->db) ){ *ctx->pRc = SQLITE_INTERRUPT; break; }
    if( ei<0 ){
      lvl--;
      if( lvl>=0 ) aIt[lvl] = g->aEdge[aIt[lvl]].iNext;
      continue;
    }
    e = &g->aEdge[ei];
    ctx->aE[ctx->bReverse ? nLen - iRem : iRem - 1] = e->iEdgeId;
    ctx->aN[ctx->bReverse ? nLen - (iRem-1) : iRem - 1] = g->aNode[e->iParent].iId;
    if( iRem-1==0 ){
      pathSetAdd(ctx->ps, ctx->aN, ctx->aE);
      aIt[lvl] = e->iNext;
      continue;
    }
    lvl++;
    aAt[lvl] = e->iParent;
    aIt[lvl] = g->aNode[e->iParent].iFirstEdge;
  }
  sqlite3_free(aAt);
  sqlite3_free(aIt);
}

static void collectPaths(BfsCursor *c, const BfsGraph *g, int iNodeIdx,
                         int bReverse, int bSingle, PathSet *ps){
  int nLen = g->aNode[iNodeIdx].iDist;
  sqlite3_int64 *aN = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)(nLen+1) * sizeof(sqlite3_int64));
  sqlite3_int64 *aE = nLen>0 ? (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)nLen * sizeof(sqlite3_int64)) : 0;
  CollectCtx ctx;
  pathSetInit(ps, nLen);
  if( aN==0 || (nLen>0 && aE==0) ){
    sqlite3_free(aN);
    sqlite3_free(aE);
    ps->oom = 1;
    c->rc = SQLITE_NOMEM;
    return;
  }
  ctx.g = g;
  ctx.ps = ps;
  ctx.aN = aN;
  ctx.aE = aE;
  ctx.nLen = nLen;
  ctx.bReverse = bReverse;
  ctx.bSingle = bSingle;
  ctx.db = c->db;
  ctx.pRc = &c->rc;
  collectDfs(&ctx, iNodeIdx, nLen);
  sqlite3_free(aN);
  sqlite3_free(aE);
  if( ps->oom && c->rc==SQLITE_OK ) c->rc = SQLITE_NOMEM;
}

/* ------------------------------------------------------------------ */
/* 1. Shortest positive-length cycle from origin back to origin        */
/* ------------------------------------------------------------------ */

typedef struct LoopCtx LoopCtx;
struct LoopCtx {
  BfsCursor *c;
  sqlite3_int64 iOrigin;
  int bSingle;
  int bFound;
};

static void cbSelfLoop(void *pCtx, sqlite3_int64 iEdgeId, sqlite3_int64 iNbr){
  LoopCtx *lc = (LoopCtx*)pCtx;
  if( iNbr!=lc->iOrigin ) return;
  if( lc->bSingle && lc->bFound ) return;
  {
    sqlite3_int64 aN[2];
    aN[0] = lc->iOrigin;
    aN[1] = lc->iOrigin;
    resEmit(&lc->c->res, aN, &iEdgeId, 1);
    lc->bFound = 1;
    if( lc->c->res.oom ) lc->c->rc = SQLITE_NOMEM;
  }
}

typedef struct DirCycleCtx DirCycleCtx;
struct DirCycleCtx {
  BfsCursor *c;
  BfsGraph *g;
  IntVec *pNext;
  IntVec *pHitNodes;
  sqlite3_int64 **paHitEdges;
  int *pnHit;
  int *pnHitAlloc;
  sqlite3_int64 iOrigin;
  int iCurNode;
  int iNextDist;
  int bSingle;
  int bFound;
};

static void cbDirCycle(void *pCtx, sqlite3_int64 iEdgeId, sqlite3_int64 iNbr){
  DirCycleCtx *dc = (DirCycleCtx*)pCtx;
  if( dc->bSingle && dc->bFound ) return;
  if( iNbr==dc->iOrigin ){
    if( dc->iNextDist==1 ) return;  /* self-loop already handled */
    if( *dc->pnHit>=*dc->pnHitAlloc ){
      int nNew = *dc->pnHitAlloc ? (*dc->pnHitAlloc)*2 : 16;
      sqlite3_int64 *aNew = (sqlite3_int64*)sqlite3_realloc64(
          *dc->paHitEdges, (sqlite3_uint64)nNew * sizeof(sqlite3_int64));
      if( aNew==0 ){ dc->c->rc = SQLITE_NOMEM; return; }
      *dc->paHitEdges = aNew;
      *dc->pnHitAlloc = nNew;
    }
    vecPush(dc->pHitNodes, dc->iCurNode);
    (*dc->paHitEdges)[(*dc->pnHit)++] = iEdgeId;
    dc->bFound = 1;
    if( dc->pHitNodes->oom ) dc->c->rc = SQLITE_NOMEM;
    return;
  }
  if( dc->bFound ) return;
  {
    int idx = graphFind(dc->g, iNbr);
    if( idx<0 ){
      idx = graphAddNode(dc->g, iNbr, dc->iNextDist, 0);
      if( idx<0 ){ dc->c->rc = SQLITE_NOMEM; return; }
      graphAddEdge(dc->g, idx, dc->iCurNode, iEdgeId);
      vecPush(dc->pNext, idx);
      if( dc->pNext->oom ) dc->c->rc = SQLITE_NOMEM;
    }else if( !dc->bSingle && dc->g->aNode[idx].iDist==dc->iNextDist ){
      graphAddEdge(dc->g, idx, dc->iCurNode, iEdgeId);
    }
    if( dc->g->oom ) dc->c->rc = SQLITE_NOMEM;
  }
}

/* Check whether two paths a[0..nA] and b[0..nB] share any internal node
** (indices 1..nA-1 of a vs indices 1..nB-1 of b, or 1..nA vs 1..nB when
** bCheckEnds is set for odd-cycle endpoints). */
static int pathsInternallyDisjoint(const sqlite3_int64 *a, int nA,
                                   const sqlite3_int64 *b, int nB, int bCheckEnds){
  int i, j;
  int iMaxA = bCheckEnds ? nA : nA - 1;
  int iMaxB = bCheckEnds ? nB : nB - 1;
  for(i=1; i<=iMaxA; i++){
    for(j=1; j<=iMaxB; j++){
      if( a[i]==b[j] ) return 0;
    }
  }
  return 1;
}

typedef struct UndirStepCtx UndirStepCtx;
struct UndirStepCtx {
  BfsCursor *c;
  BfsGraph *g;
  IntVec *pNext;
  IntVec *pCrossU;
  IntVec *pCrossV;
  sqlite3_int64 **paCrossE;
  int *pnCross;
  int *pnCrossAlloc;
  int iCurNode;
  int iCurDist;
  int bBuildNext;
};

static void cbUndirCycle(void *pCtx, sqlite3_int64 iEdgeId, sqlite3_int64 iNbr){
  UndirStepCtx *uc = (UndirStepCtx*)pCtx;
  int idx = graphFind(uc->g, iNbr);
  sqlite3_int64 iCurBranch = uc->g->aNode[uc->iCurNode].iBranch;
  sqlite3_int64 iNewBranch = uc->iCurDist==0 ? iEdgeId : iCurBranch;
  if( idx<0 ){
    if( !uc->bBuildNext ) return;
    idx = graphAddNode(uc->g, iNbr, uc->iCurDist + 1, iNewBranch);
    if( idx<0 ){ uc->c->rc = SQLITE_NOMEM; return; }
    graphAddEdge(uc->g, idx, uc->iCurNode, iEdgeId);
    vecPush(uc->pNext, idx);
    if( uc->pNext->oom || uc->g->oom ) uc->c->rc = SQLITE_NOMEM;
  }else if( uc->g->aNode[idx].iDist==uc->iCurDist + 1 ){
    if( !uc->bBuildNext ) return;
    graphAddEdge(uc->g, idx, uc->iCurNode, iEdgeId);
    if( uc->g->aNode[idx].iBranch!=iNewBranch ){
      uc->g->aNode[idx].iBranch = -1;
    }
    if( uc->g->oom ) uc->c->rc = SQLITE_NOMEM;
  }else if( uc->iCurDist>=1 && uc->g->aNode[idx].iDist==uc->iCurDist && idx!=uc->iCurNode ){
    /* Same-level edge: candidate odd cycle of length 2*iCurDist + 1.
    ** Skip immediately if both endpoints belong to the same unique branch
    ** from origin (cannot form a simple cycle through origin). */
    sqlite3_int64 bU = iCurBranch;
    sqlite3_int64 bV = uc->g->aNode[idx].iBranch;
    if( bU>0 && bU==bV ) return;
    if( *uc->pnCross>=*uc->pnCrossAlloc ){
      int nNew = *uc->pnCrossAlloc ? (*uc->pnCrossAlloc)*2 : 16;
      sqlite3_int64 *aNew = (sqlite3_int64*)sqlite3_realloc64(
          *uc->paCrossE, (sqlite3_uint64)nNew * sizeof(sqlite3_int64));
      if( aNew==0 ){ uc->c->rc = SQLITE_NOMEM; return; }
      *uc->paCrossE = aNew;
      *uc->pnCrossAlloc = nNew;
    }
    vecPush(uc->pCrossU, uc->iCurNode);
    vecPush(uc->pCrossV, idx);
    (*uc->paCrossE)[(*uc->pnCross)++] = iEdgeId;
    if( uc->pCrossU->oom || uc->pCrossV->oom ) uc->c->rc = SQLITE_NOMEM;
  }
}

static void bfsShortestCycle(BfsCursor *c, sqlite3_int64 iOrigin, int eDir,
                             const TypeFilter *pTypes, int iMax, int iMode){
  int bSingle = (iMode==1);
  if( iMax==0 || c->rc!=SQLITE_OK ) return;

  /* Length 1: self-loops. For undirected (eDir==0), scan outgoing only so
  ** each self-loop is counted once. */
  {
    LoopCtx lc;
    lc.c = c;
    lc.iOrigin = iOrigin;
    lc.bSingle = bSingle;
    lc.bFound = 0;
    forEachEdge(c, iOrigin, eDir==0 ? 1 : eDir, pTypes, cbSelfLoop, &lc);
    if( lc.bFound || c->rc!=SQLITE_OK || iMax==1 ) return;
  }

  /* Directed cycle (length >= 2): plain forward BFS from origin. */
  if( eDir!=0 ){
    BfsGraph g;
    IntVec cur, nxt, hitNodes;
    sqlite3_int64 *aHitEdges = 0;
    int nHit = 0, nHitAlloc = 0, d = 0, i;
    graphInit(&g);
    vecInit(&cur);
    vecInit(&nxt);
    vecInit(&hitNodes);
    i = graphAddNode(&g, iOrigin, 0, 0);
    if( i<0 ){ c->rc = SQLITE_NOMEM; goto dir_done; }
    vecPush(&cur, i);
    while( cur.n>0 && c->rc==SQLITE_OK ){
      DirCycleCtx dc;
      if( iMax>=0 && d>=iMax ) break;
      if( sqlite3_is_interrupted(c->db) ){ c->rc = SQLITE_INTERRUPT; break; }
      nxt.n = 0;
      hitNodes.n = 0;
      nHit = 0;
      memset(&dc, 0, sizeof(dc));
      dc.c = c;
      dc.g = &g;
      dc.pNext = &nxt;
      dc.pHitNodes = &hitNodes;
      dc.paHitEdges = &aHitEdges;
      dc.pnHit = &nHit;
      dc.pnHitAlloc = &nHitAlloc;
      dc.iOrigin = iOrigin;
      dc.iNextDist = d + 1;
      dc.bSingle = bSingle;
      for(i=0; i<cur.n && c->rc==SQLITE_OK; i++){
        dc.iCurNode = cur.a[i];
        forEachEdge(c, g.aNode[cur.a[i]].iId, eDir, pTypes, cbDirCycle, &dc);
        if( bSingle && dc.bFound ) break;
      }
      if( dc.bFound && c->rc==SQLITE_OK ){
        int len = d + 1;
        sqlite3_int64 *aN = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)(len+1) * sizeof(sqlite3_int64));
        sqlite3_int64 *aE = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)len * sizeof(sqlite3_int64));
        if( aN==0 || aE==0 ){
          sqlite3_free(aN);
          sqlite3_free(aE);
          c->rc = SQLITE_NOMEM;
          break;
        }
        for(i=0; i<nHit && c->rc==SQLITE_OK; i++){
          PathSet ps;
          int p;
          collectPaths(c, &g, hitNodes.a[i], 0, bSingle, &ps);
          for(p=0; p<ps.nPath && c->rc==SQLITE_OK; p++){
            const sqlite3_int64 *pn = ps.aNodes + (size_t)p * (size_t)(ps.nLen + 1);
            const sqlite3_int64 *pe = ps.aEdges + (size_t)p * (size_t)ps.nLen;
            memcpy(aN, pn, (size_t)(ps.nLen + 1) * sizeof(sqlite3_int64));
            aN[len] = iOrigin;
            if( ps.nLen>0 ) memcpy(aE, pe, (size_t)ps.nLen * sizeof(sqlite3_int64));
            aE[len - 1] = aHitEdges[i];
            resEmit(&c->res, aN, aE, len);
            if( c->res.oom ) c->rc = SQLITE_NOMEM;
            if( bSingle ) break;
          }
          pathSetFree(&ps);
          if( bSingle && c->res.n>0 ) break;
        }
        sqlite3_free(aN);
        sqlite3_free(aE);
        break;
      }
      {
        IntVec tmp = cur; cur = nxt; nxt = tmp;
      }
      d++;
    }
  dir_done:
    sqlite3_free(aHitEdges);
    vecFree(&hitNodes);
    vecFree(&nxt);
    vecFree(&cur);
    graphFree(&g);
    return;
  }

  /* Undirected cycle (length >= 2): level-by-level BFS checking lengths
  ** 2, 3, 4, 5, ... in strictly ascending order. */
  {
    BfsGraph g;
    IntVec cur, nxt, crossU, crossV;
    sqlite3_int64 *aCrossE = 0;
    int nCross = 0, nCrossAlloc = 0;
    int k, i, idx0;
    graphInit(&g);
    vecInit(&cur);
    vecInit(&nxt);
    vecInit(&crossU);
    vecInit(&crossV);

    idx0 = graphAddNode(&g, iOrigin, 0, 0);
    if( idx0<0 ){ c->rc = SQLITE_NOMEM; goto undir_done; }

    /* Build level 1 from origin. */
    {
      UndirStepCtx uc;
      memset(&uc, 0, sizeof(uc));
      uc.c = c;
      uc.g = &g;
      uc.pNext = &cur;
      uc.iCurNode = idx0;
      uc.iCurDist = 0;
      uc.bBuildNext = 1;
      forEachEdge(c, iOrigin, 0, pTypes, cbUndirCycle, &uc);
    }
    if( c->rc!=SQLITE_OK || cur.n==0 ) goto undir_done;

    /* Check length 2: parallel edges between origin and a level-1 neighbor. */
    {
      int bHit2 = 0;
      for(i=0; i<cur.n && c->rc==SQLITE_OK; i++){
        int u = cur.a[i];
        int e1, e2;
        if( g.aNode[u].iBranch!=-1 ) continue;  /* only 1 edge from origin */
        for(e1=g.aNode[u].iFirstEdge; e1>=0 && c->rc==SQLITE_OK; e1=g.aEdge[e1].iNext){
          for(e2=g.aNode[u].iFirstEdge; e2>=0 && c->rc==SQLITE_OK; e2=g.aEdge[e2].iNext){
            sqlite3_int64 aN[3], aE[2];
            if( g.aEdge[e1].iEdgeId==g.aEdge[e2].iEdgeId ) continue;
            aN[0] = iOrigin; aN[1] = g.aNode[u].iId; aN[2] = iOrigin;
            aE[0] = g.aEdge[e1].iEdgeId; aE[1] = g.aEdge[e2].iEdgeId;
            resEmit(&c->res, aN, aE, 2);
            bHit2 = 1;
            if( c->res.oom ) c->rc = SQLITE_NOMEM;
            if( bSingle ) break;
          }
          if( bSingle && bHit2 ) break;
        }
        if( bSingle && bHit2 ) break;
      }
      if( bHit2 || iMax==2 ) goto undir_done;
    }

    /* For k = 1, 2, ...:
    **   1. Expand frontier[k], collecting same-level cross-edges (length 2k+1)
    **      and building frontier[k+1].
    **   2. Test odd cycles of length 2k+1; if any valid, emit & stop.
    **   3. Test even cycles of length 2(k+1) on nodes in frontier[k+1]; if
    **      any valid, emit & stop. */
    for(k=1; cur.n>0 && c->rc==SQLITE_OK; k++){
      int bWantOdd = (iMax<0 || 2*k + 1 <= iMax);
      int bWantEven = (iMax<0 || 2*(k + 1) <= iMax);
      int bFoundOdd = 0, bFoundEven = 0;
      if( !bWantOdd ) break;
      if( sqlite3_is_interrupted(c->db) ){ c->rc = SQLITE_INTERRUPT; break; }
      nxt.n = 0;
      crossU.n = 0;
      crossV.n = 0;
      nCross = 0;
      {
        UndirStepCtx uc;
        memset(&uc, 0, sizeof(uc));
        uc.c = c;
        uc.g = &g;
        uc.pNext = &nxt;
        uc.pCrossU = &crossU;
        uc.pCrossV = &crossV;
        uc.paCrossE = &aCrossE;
        uc.pnCross = &nCross;
        uc.pnCrossAlloc = &nCrossAlloc;
        uc.iCurDist = k;
        uc.bBuildNext = bWantEven;
        for(i=0; i<cur.n && c->rc==SQLITE_OK; i++){
          uc.iCurNode = cur.a[i];
          forEachEdge(c, g.aNode[cur.a[i]].iId, 0, pTypes, cbUndirCycle, &uc);
        }
      }
      if( c->rc!=SQLITE_OK ) break;

      /* Odd cycles of length 2k+1 via same-level cross edges (u, v, e). */
      if( nCross>0 ){
        int len = 2 * k + 1;
        sqlite3_int64 *aN = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)(len+1) * sizeof(sqlite3_int64));
        sqlite3_int64 *aE = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)len * sizeof(sqlite3_int64));
        if( aN==0 || aE==0 ){
          sqlite3_free(aN); sqlite3_free(aE);
          c->rc = SQLITE_NOMEM;
          break;
        }
        for(i=0; i<nCross && c->rc==SQLITE_OK; i++){
          PathSet psU, psV;
          int pu, pv;
          collectPaths(c, &g, crossU.a[i], 0, 0, &psU);
          collectPaths(c, &g, crossV.a[i], 0, 0, &psV);
          for(pu=0; pu<psU.nPath && c->rc==SQLITE_OK; pu++){
            const sqlite3_int64 *nu = psU.aNodes + (size_t)pu * (size_t)(k + 1);
            const sqlite3_int64 *eu = psU.aEdges + (size_t)pu * (size_t)k;
            for(pv=0; pv<psV.nPath && c->rc==SQLITE_OK; pv++){
              const sqlite3_int64 *nv = psV.aNodes + (size_t)pv * (size_t)(k + 1);
              if( sqlite3_is_interrupted(c->db) ){ c->rc = SQLITE_INTERRUPT; break; }
              const sqlite3_int64 *ev = psV.aEdges + (size_t)pv * (size_t)k;
              int j;
              if( !pathsInternallyDisjoint(nu, k, nv, k, 1) ) continue;
              for(j=0; j<=k; j++) aN[j] = nu[j];
              for(j=0; j<k; j++) aE[j] = eu[j];
              aE[k] = aCrossE[i];
              for(j=0; j<=k; j++) aN[k + 1 + j] = nv[k - j];
              for(j=0; j<k; j++) aE[k + 1 + j] = ev[k - 1 - j];
              resEmit(&c->res, aN, aE, len);
              bFoundOdd = 1;
              if( c->res.oom ) c->rc = SQLITE_NOMEM;
              if( bSingle ) break;
            }
            if( bSingle && bFoundOdd ) break;
          }
          pathSetFree(&psU);
          pathSetFree(&psV);
          if( bSingle && bFoundOdd ) break;
        }
        sqlite3_free(aN);
        sqlite3_free(aE);
        if( bFoundOdd ) break;
      }

      if( !bWantEven || nxt.n==0 ) break;

      /* Even cycles of length 2*(k+1) through nodes w in nxt with multiple branches. */
      {
        int half = k + 1;
        int len = 2 * half;
        sqlite3_int64 *aN = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)(len+1) * sizeof(sqlite3_int64));
        sqlite3_int64 *aE = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)len * sizeof(sqlite3_int64));
        if( aN==0 || aE==0 ){
          sqlite3_free(aN); sqlite3_free(aE);
          c->rc = SQLITE_NOMEM;
          break;
        }
        for(i=0; i<nxt.n && c->rc==SQLITE_OK; i++){
          int w = nxt.a[i];
          PathSet ps;
          int p1, p2;
          if( g.aNode[w].iBranch!=-1 ) continue;
          collectPaths(c, &g, w, 0, 0, &ps);
          for(p1=0; p1<ps.nPath && c->rc==SQLITE_OK; p1++){
            const sqlite3_int64 *n1 = ps.aNodes + (size_t)p1 * (size_t)(half + 1);
            const sqlite3_int64 *e1 = ps.aEdges + (size_t)p1 * (size_t)half;
            for(p2=0; p2<ps.nPath && c->rc==SQLITE_OK; p2++){
              const sqlite3_int64 *n2 = ps.aNodes + (size_t)p2 * (size_t)(half + 1);
              if( sqlite3_is_interrupted(c->db) ){ c->rc = SQLITE_INTERRUPT; break; }
              const sqlite3_int64 *e2 = ps.aEdges + (size_t)p2 * (size_t)half;
              int j;
              if( p1==p2 ) continue;
              if( !pathsInternallyDisjoint(n1, half, n2, half, 0) ) continue;
              for(j=0; j<=half; j++) aN[j] = n1[j];
              for(j=0; j<half; j++) aE[j] = e1[j];
              for(j=1; j<=half; j++) aN[half + j] = n2[half - j];
              for(j=0; j<half; j++) aE[half + j] = e2[half - 1 - j];
              resEmit(&c->res, aN, aE, len);
              bFoundEven = 1;
              if( c->res.oom ) c->rc = SQLITE_NOMEM;
              if( bSingle ) break;
            }
            if( bSingle && bFoundEven ) break;
          }
          pathSetFree(&ps);
          if( bSingle && bFoundEven ) break;
        }
        sqlite3_free(aN);
        sqlite3_free(aE);
        if( bFoundEven ) break;
      }

      {
        IntVec tmp = cur; cur = nxt; nxt = tmp;
      }
    }

  undir_done:
    sqlite3_free(aCrossE);
    vecFree(&crossV);
    vecFree(&crossU);
    vecFree(&nxt);
    vecFree(&cur);
    graphFree(&g);
  }
}

/* ------------------------------------------------------------------ */
/* 2. Bidirectional BFS (st=? AND en=?)                                 */
/* ------------------------------------------------------------------ */

typedef struct BiStepCtx BiStepCtx;
struct BiStepCtx {
  BfsCursor *c;
  BfsGraph *gThis;
  const BfsGraph *gOther;
  IntVec *pNext;
  IntVec *pMeet;
  int iCurNode;
  int iNextDist;
  int iOtherDist;
  int bSingle;
  int bMet;
};

static void cbBiStep(void *pCtx, sqlite3_int64 iEdgeId, sqlite3_int64 iNbr){
  BiStepCtx *bc = (BiStepCtx*)pCtx;
  int idx;
  if( bc->bSingle && bc->bMet ) return;
  if( iNbr==bc->gThis->aNode[bc->iCurNode].iId ) return;  /* self-loop cannot shorten */
  idx = graphFind(bc->gThis, iNbr);
  if( idx<0 ){
    idx = graphAddNode(bc->gThis, iNbr, bc->iNextDist, 0);
    if( idx<0 ){ bc->c->rc = SQLITE_NOMEM; return; }
    graphAddEdge(bc->gThis, idx, bc->iCurNode, iEdgeId);
    vecPush(bc->pNext, idx);
    if( bc->pNext->oom || bc->gThis->oom ) bc->c->rc = SQLITE_NOMEM;
  }else if( !bc->bSingle && bc->gThis->aNode[idx].iDist==bc->iNextDist ){
    graphAddEdge(bc->gThis, idx, bc->iCurNode, iEdgeId);
    if( bc->gThis->oom ) bc->c->rc = SQLITE_NOMEM;
  }else{
    return;
  }
  {
    int otherIdx = graphFind(bc->gOther, iNbr);
    if( otherIdx>=0 && bc->gOther->aNode[otherIdx].iDist==bc->iOtherDist ){
      bc->bMet = 1;
      if( !bc->gThis->aNode[idx].bMeet ){
        bc->gThis->aNode[idx].bMeet = 1;
        vecPush(bc->pMeet, idx);
        if( bc->pMeet->oom ) bc->c->rc = SQLITE_NOMEM;
      }
    }
  }
}

static void bfsBidirectional(BfsCursor *c, sqlite3_int64 iSrc, sqlite3_int64 iDst,
                             int eDir, const TypeFilter *pTypes,
                             int iMin, int iMax, int iMode){
  BfsGraph gF, gB;
  IntVec fCur, fNxt, bCur, bNxt, meet;
  int dF = 0, dB = 0, bMet = 0, bMetFromF = 1;
  int bSingle = (iMode==1);
  int i;

  if( iSrc==iDst ){
    if( iMin==0 ){
      resEmit(&c->res, &iSrc, 0, 0);
      if( c->res.oom ) c->rc = SQLITE_NOMEM;
    }else{
      bfsShortestCycle(c, iSrc, eDir, pTypes, iMax, iMode);
    }
    return;
  }
  if( iMax==0 ) return;

  graphInit(&gF); graphInit(&gB);
  vecInit(&fCur); vecInit(&fNxt);
  vecInit(&bCur); vecInit(&bNxt);
  vecInit(&meet);

  i = graphAddNode(&gF, iSrc, 0, 0);
  if( i<0 ){ c->rc = SQLITE_NOMEM; goto bi_done; }
  vecPush(&fCur, i);
  i = graphAddNode(&gB, iDst, 0, 0);
  if( i<0 ){ c->rc = SQLITE_NOMEM; goto bi_done; }
  vecPush(&bCur, i);

  while( fCur.n>0 && bCur.n>0 && c->rc==SQLITE_OK ){
    int bExpandF;
    BiStepCtx bc;
    if( iMax>=0 && dF + dB >= iMax ) break;
    if( sqlite3_is_interrupted(c->db) ){ c->rc = SQLITE_INTERRUPT; break; }
    bExpandF = (fCur.n <= bCur.n);
    memset(&bc, 0, sizeof(bc));
    bc.c = c;
    bc.pMeet = &meet;
    bc.bSingle = bSingle;
    if( bExpandF ){
      fNxt.n = 0;
      bc.gThis = &gF;
      bc.gOther = &gB;
      bc.pNext = &fNxt;
      bc.iNextDist = dF + 1;
      bc.iOtherDist = dB;
      for(i=0; i<fCur.n && c->rc==SQLITE_OK; i++){
        bc.iCurNode = fCur.a[i];
        forEachEdge(c, gF.aNode[fCur.a[i]].iId, eDir, pTypes, cbBiStep, &bc);
        if( bSingle && bc.bMet ) break;
      }
      dF++;
      if( bc.bMet ){ bMet = 1; bMetFromF = 1; break; }
      { IntVec tmp = fCur; fCur = fNxt; fNxt = tmp; }
    }else{
      bNxt.n = 0;
      bc.gThis = &gB;
      bc.gOther = &gF;
      bc.pNext = &bNxt;
      bc.iNextDist = dB + 1;
      bc.iOtherDist = dF;
      for(i=0; i<bCur.n && c->rc==SQLITE_OK; i++){
        bc.iCurNode = bCur.a[i];
        forEachEdge(c, gB.aNode[bCur.a[i]].iId, -eDir, pTypes, cbBiStep, &bc);
        if( bSingle && bc.bMet ) break;
      }
      dB++;
      if( bc.bMet ){ bMet = 1; bMetFromF = 0; break; }
      { IntVec tmp = bCur; bCur = bNxt; bNxt = tmp; }
    }
  }

  if( bMet && c->rc==SQLITE_OK ){
    int totalLen = dF + dB;
    sqlite3_int64 *aN = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)(totalLen+1) * sizeof(sqlite3_int64));
    sqlite3_int64 *aE = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)totalLen * sizeof(sqlite3_int64));
    if( aN==0 || aE==0 ){
      sqlite3_free(aN); sqlite3_free(aE);
      c->rc = SQLITE_NOMEM;
      goto bi_done;
    }
    for(i=0; i<meet.n && c->rc==SQLITE_OK; i++){
      sqlite3_int64 iMeetId = bMetFromF ? gF.aNode[meet.a[i]].iId : gB.aNode[meet.a[i]].iId;
      int iF = bMetFromF ? meet.a[i] : graphFind(&gF, iMeetId);
      int iB = bMetFromF ? graphFind(&gB, iMeetId) : meet.a[i];
      PathSet psF, psB;
      int pf, pb;
      collectPaths(c, &gF, iF, 0, bSingle, &psF);
      collectPaths(c, &gB, iB, 1, bSingle, &psB);
      for(pf=0; pf<psF.nPath && c->rc==SQLITE_OK; pf++){
        const sqlite3_int64 *nf = psF.aNodes + (size_t)pf * (size_t)(psF.nLen + 1);
        const sqlite3_int64 *ef = psF.aEdges + (size_t)pf * (size_t)psF.nLen;
        for(pb=0; pb<psB.nPath && c->rc==SQLITE_OK; pb++){
          const sqlite3_int64 *nb = psB.aNodes + (size_t)pb * (size_t)(psB.nLen + 1);
          if( sqlite3_is_interrupted(c->db) ){ c->rc = SQLITE_INTERRUPT; break; }
          const sqlite3_int64 *eb = psB.aEdges + (size_t)pb * (size_t)psB.nLen;
          memcpy(aN, nf, (size_t)(psF.nLen + 1) * sizeof(sqlite3_int64));
          if( psF.nLen>0 ) memcpy(aE, ef, (size_t)psF.nLen * sizeof(sqlite3_int64));
          if( psB.nLen>0 ){
            memcpy(aN + psF.nLen + 1, nb + 1, (size_t)psB.nLen * sizeof(sqlite3_int64));
            memcpy(aE + psF.nLen, eb, (size_t)psB.nLen * sizeof(sqlite3_int64));
          }
          resEmit(&c->res, aN, aE, totalLen);
          if( c->res.oom ) c->rc = SQLITE_NOMEM;
          if( bSingle ) break;
        }
        if( bSingle && c->res.n>0 ) break;
      }
      pathSetFree(&psF);
      pathSetFree(&psB);
      if( bSingle && c->res.n>0 ) break;
    }
    sqlite3_free(aN);
    sqlite3_free(aE);
  }

bi_done:
  vecFree(&meet);
  vecFree(&bNxt); vecFree(&bCur);
  vecFree(&fNxt); vecFree(&fCur);
  graphFree(&gB); graphFree(&gF);
}

/* ------------------------------------------------------------------ */
/* 3. Single-source BFS (st=? only, or en=? only with bReverse=1)      */
/* ------------------------------------------------------------------ */

typedef struct SsStepCtx SsStepCtx;
struct SsStepCtx {
  BfsCursor *c;
  BfsGraph *g;
  IntVec *pNext;
  int iCurNode;
  int iNextDist;
  int bSingle;
};

static void cbSsStep(void *pCtx, sqlite3_int64 iEdgeId, sqlite3_int64 iNbr){
  SsStepCtx *sc = (SsStepCtx*)pCtx;
  int idx = graphFind(sc->g, iNbr);
  if( idx<0 ){
    idx = graphAddNode(sc->g, iNbr, sc->iNextDist, 0);
    if( idx<0 ){ sc->c->rc = SQLITE_NOMEM; return; }
    graphAddEdge(sc->g, idx, sc->iCurNode, iEdgeId);
    vecPush(sc->pNext, idx);
    if( sc->pNext->oom || sc->g->oom ) sc->c->rc = SQLITE_NOMEM;
  }else if( !sc->bSingle && sc->g->aNode[idx].iDist==sc->iNextDist ){
    graphAddEdge(sc->g, idx, sc->iCurNode, iEdgeId);
    if( sc->g->oom ) sc->c->rc = SQLITE_NOMEM;
  }
}

/* ------------------------------------------------------------------ */
/* The cursor's breadth-first tree                                     */
/* ------------------------------------------------------------------ */

static void treeReset(BfsCursor *c){
  graphFree(&c->tree);
  vecFree(&c->treeCur);
  sqlite3_free(c->zTreeKey);
  c->zTreeKey = 0;
  c->bTree = 0;
  c->bTreeDone = 0;
  c->treeDepth = 0;
}

/* Make the cursor's tree the one from iOrigin for zKey, keeping what an
** earlier call already found. */
static void treeStart(BfsCursor *c, sqlite3_int64 iOrigin, int bReverse, const char *zKey){
  int i;
  if( c->bTree && c->iTreeOrigin==iOrigin && c->bTreeReverse==bReverse
   && c->zTreeKey && strcmp(c->zTreeKey, zKey)==0 ){
    return;
  }
  treeReset(c);
  c->zTreeKey = sqlite3_mprintf("%s", zKey);
  if( c->zTreeKey==0 ){ c->rc = SQLITE_NOMEM; return; }
  c->iTreeOrigin = iOrigin;
  c->bTreeReverse = bReverse;
  c->bTree = 1;
  i = graphAddNode(&c->tree, iOrigin, 0, 0);
  if( i<0 ){ c->rc = SQLITE_NOMEM; return; }
  vecPush(&c->treeCur, i);
  if( c->treeCur.oom ) c->rc = SQLITE_NOMEM;
}

/* Discover the tree's next layer: every node one hop further, each with
** its first parent edge (bSingle) or all its parent edges at that depth. */
static void treeGrow(BfsCursor *c, int eDir, const TypeFilter *pTypes, int iMax, int bSingle){
  IntVec nxt;
  SsStepCtx sc;
  int i;
  if( c->bTreeDone || c->rc!=SQLITE_OK ) return;
  if( c->treeCur.n==0 || (iMax>=0 && c->treeDepth>=iMax) ){
    c->bTreeDone = 1;
    return;
  }
  if( sqlite3_is_interrupted(c->db) ){ c->rc = SQLITE_INTERRUPT; return; }
  vecInit(&nxt);
  sc.c = c;
  sc.g = &c->tree;
  sc.pNext = &nxt;
  sc.iNextDist = c->treeDepth + 1;
  sc.bSingle = bSingle;
  for(i=0; i<c->treeCur.n && c->rc==SQLITE_OK; i++){
    sc.iCurNode = c->treeCur.a[i];
    forEachEdge(c, c->tree.aNode[c->treeCur.a[i]].iId,
                c->bTreeReverse ? -eDir : eDir, pTypes, cbSsStep, &sc);
  }
  vecFree(&c->treeCur);
  c->treeCur = nxt;
  c->treeDepth++;
  if( c->treeCur.n==0 ) c->bTreeDone = 1;
}

/* The tree node for iId, growing the tree until it is found or complete;
** -1 if it is not reachable within iMax hops. */
static int treeFind(BfsCursor *c, sqlite3_int64 iId, int eDir, const TypeFilter *pTypes,
                    int iMax, int bSingle){
  int idx;
  while( (idx = graphFind(&c->tree, iId))<0 && !c->bTreeDone && c->rc==SQLITE_OK ){
    treeGrow(c, eDir, pTypes, iMax, bSingle);
  }
  return idx;
}

/* Emit the shortest path(s) from the tree's origin to tree node idx. */
static void treeEmit(BfsCursor *c, int idx, int bSingle){
  const BfsNode *nd = &c->tree.aNode[idx];
  if( bSingle ){
    if( c->bTreeReverse ){
      resEmitLazy(&c->res, nd->iId, c->iTreeOrigin, nd->iDist, idx);
    }else{
      resEmitLazy(&c->res, c->iTreeOrigin, nd->iId, nd->iDist, idx);
    }
    if( c->res.oom ) c->rc = SQLITE_NOMEM;
  }else{
    PathSet ps;
    int p;
    collectPaths(c, &c->tree, idx, c->bTreeReverse, 0, &ps);
    for(p=0; p<ps.nPath && c->rc==SQLITE_OK; p++){
      resEmit(&c->res, ps.aNodes + (size_t)p * (size_t)(ps.nLen + 1),
              ps.aEdges + (size_t)p * (size_t)ps.nLen, ps.nLen);
      if( c->res.oom ) c->rc = SQLITE_NOMEM;
    }
    pathSetFree(&ps);
  }
}

/* The text of a lazy row: the tree's parent edges from its node back to
** the origin, in the path's direction. */
static int treeRowText(BfsCursor *c, BfsRow *r){
  int n = r->depth, k, idx = r->iNode;
  sqlite3_int64 *aN = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)(n+1) * sizeof(sqlite3_int64));
  sqlite3_int64 *aE = (sqlite3_int64*)sqlite3_malloc64((sqlite3_uint64)(n+1) * sizeof(sqlite3_int64));
  sqlite3_str *sp, *sn;
  if( aN==0 || aE==0 ){ sqlite3_free(aN); sqlite3_free(aE); return SQLITE_NOMEM; }
  /* walk: aN[0] is the row's tree node, aN[n] the origin */
  for(k=0; k<n; k++){
    const BfsEdge *e = &c->tree.aEdge[c->tree.aNode[idx].iFirstEdge];
    aN[k] = c->tree.aNode[idx].iId;
    aE[k] = e->iEdgeId;
    idx = e->iParent;
  }
  aN[n] = c->tree.aNode[idx].iId;
  sp = sqlite3_str_new(0);
  sn = sqlite3_str_new(0);
  sqlite3_str_appendchar(sp, 1, ',');
  sqlite3_str_appendchar(sn, 1, ',');
  for(k=0; k<n; k++){
    sqlite3_str_appendf(sp, "%lld,", aE[c->bTreeReverse ? k : n-1-k]);
  }
  for(k=0; k<=n; k++){
    sqlite3_str_appendf(sn, "%lld,", aN[c->bTreeReverse ? k : n-k]);
  }
  sqlite3_free(aN);
  sqlite3_free(aE);
  r->zPath = sqlite3_str_finish(sp);
  r->zNPath = sqlite3_str_finish(sn);
  return (r->zPath && r->zNPath) ? SQLITE_OK : SQLITE_NOMEM;
}

static void bfsSingleSource(BfsCursor *c, sqlite3_int64 iOrigin, int bReverse,
                            int eDir, const TypeFilter *pTypes,
                            int iMin, int iMax, int iMode, const char *zKey){
  int bSingle = (iMode==1);
  int i;

  /* 1. Handle path back to origin itself (st == en == iOrigin). */
  if( iMin==0 ){
    resEmit(&c->res, &iOrigin, 0, 0);
    if( c->res.oom ){ c->rc = SQLITE_NOMEM; return; }
  }else{
    bfsShortestCycle(c, iOrigin, eDir, pTypes, iMax, iMode);
    if( c->rc!=SQLITE_OK ) return;
  }
  if( iMax==0 ) return;

  /* 2. Every other reachable node, in breadth-first order. */
  treeStart(c, iOrigin, bReverse, zKey);
  while( !c->bTreeDone && c->rc==SQLITE_OK ){
    treeGrow(c, eDir, pTypes, iMax, bSingle);
  }
  for(i=1; i<c->tree.nNode && c->rc==SQLITE_OK; i++){
    treeEmit(c, i, bSingle);
  }
}

/* ------------------------------------------------------------------ */
/* SQLite virtual table interface                                      */
/* ------------------------------------------------------------------ */

#define BFS_COL_ST    0
#define BFS_COL_EN    1
#define BFS_COL_DEPTH 2
#define BFS_COL_PATH  3
#define BFS_COL_NPATH 4
#define BFS_COL_DIR   5
#define BFS_COL_TYPES 6
#define BFS_COL_MIN   7
#define BFS_COL_MAX   8
#define BFS_COL_MODE  9

static int bfsConnect(sqlite3 *db, void *pAux, int argc, const char *const *argv,
                      sqlite3_vtab **ppVtab, char **pzErr){
  BfsVtab *v;
  int rc;
  (void)pAux; (void)argc; (void)argv; (void)pzErr;
  rc = sqlite3_declare_vtab(db,
    "CREATE TABLE x("
    " st INTEGER, en INTEGER, depth INTEGER, path TEXT, npath TEXT,"
    " _dir HIDDEN, _types HIDDEN, _min HIDDEN, _max HIDDEN, _mode HIDDEN"
    ")");
  if( rc!=SQLITE_OK ) return rc;
  v = (BfsVtab*)sqlite3_malloc(sizeof(*v));
  if( v==0 ) return SQLITE_NOMEM;
  memset(v, 0, sizeof(*v));
  v->db = db;
  *ppVtab = &v->base;
  return SQLITE_OK;
}

static int bfsDisconnect(sqlite3_vtab *pVtab){
  sqlite3_free(pVtab);
  return SQLITE_OK;
}

/* idxNum bitmask:
**   bit 0 (1): st is constrained (=)
**   bit 1 (2): en is constrained (=)
** All 5 hidden arguments (_dir, _types, _min, _max, _mode) are required.
** At least one of st or en must be constrained. */
static int bfsBestIndex(sqlite3_vtab *pVtab, sqlite3_index_info *p){
  int aArg[5] = {-1, -1, -1, -1, -1};
  int iSt = -1, iEn = -1;
  int i, nArg = 0, mask = 0;
  (void)pVtab;
  for(i=0; i<p->nConstraint; i++){
    const struct sqlite3_index_constraint *con = &p->aConstraint[i];
    if( con->op!=SQLITE_INDEX_CONSTRAINT_EQ ) continue;
    if( con->iColumn>=BFS_COL_DIR && con->iColumn<=BFS_COL_MODE ){
      if( con->usable ) aArg[con->iColumn - BFS_COL_DIR] = i;
    }else if( con->iColumn==BFS_COL_ST && con->usable && iSt<0 ){
      iSt = i;
    }else if( con->iColumn==BFS_COL_EN && con->usable && iEn<0 ){
      iEn = i;
    }
  }
  for(i=0; i<5; i++){
    if( aArg[i]<0 ) return SQLITE_CONSTRAINT;
  }
  if( iSt<0 && iEn<0 ) return SQLITE_CONSTRAINT;
  for(i=0; i<5; i++){
    p->aConstraintUsage[aArg[i]].argvIndex = ++nArg;
    p->aConstraintUsage[aArg[i]].omit = 1;
  }
  if( iSt>=0 ){
    p->aConstraintUsage[iSt].argvIndex = ++nArg;
    p->aConstraintUsage[iSt].omit = 1;
    mask |= 1;
  }
  if( iEn>=0 ){
    p->aConstraintUsage[iEn].argvIndex = ++nArg;
    p->aConstraintUsage[iEn].omit = 1;
    mask |= 2;
  }
  p->idxNum = mask;
  if( mask==3 ){
    /* Bidirectional BFS: both endpoints known. */
    p->estimatedCost = 10.0;
    p->estimatedRows = 1;
  }else{
    /* Single-source BFS from one endpoint. */
    p->estimatedCost = 200.0;
    p->estimatedRows = 50;
  }
  return SQLITE_OK;
}

static int bfsOpen(sqlite3_vtab *pVtab, sqlite3_vtab_cursor **ppCur){
  BfsVtab *v = (BfsVtab*)pVtab;
  BfsCursor *c = (BfsCursor*)sqlite3_malloc(sizeof(*c));
  if( c==0 ) return SQLITE_NOMEM;
  memset(c, 0, sizeof(*c));
  c->db = v->db;
  *ppCur = &c->base;
  return SQLITE_OK;
}

static int bfsClose(sqlite3_vtab_cursor *pCur){
  BfsCursor *c = (BfsCursor*)pCur;
  sqlite3_finalize(c->pOutAny);
  sqlite3_finalize(c->pInAny);
  sqlite3_finalize(c->pOutOne);
  sqlite3_finalize(c->pInOne);
  resFree(&c->res);
  treeReset(c);
  sqlite3_free(c->zLastKey);
  sqlite3_free(c);
  return SQLITE_OK;
}

static int bfsFilter(sqlite3_vtab_cursor *pCur, int idxNum, const char *idxStr,
                     int argc, sqlite3_value **argv){
  BfsCursor *c = (BfsCursor*)pCur;
  int eDir, iMin, iMax, iMode, rc;
  const char *zTypes;
  char *zKey;
  TypeFilter tf;
  (void)idxStr;
  resClear(&c->res);
  c->iCur = 0;
  c->rc = SQLITE_OK;
  if( argc<6 ) return SQLITE_ERROR;
  eDir  = sqlite3_value_int(argv[0]);
  iMin  = sqlite3_value_int(argv[2]);
  iMax  = sqlite3_value_int(argv[3]);
  iMode = sqlite3_value_int(argv[4]);
  if( iMax>=0 && iMax<iMin ) return SQLITE_OK;
  zTypes = (const char*)sqlite3_value_text(argv[1]);
  rc = typeFilterParse(&tf, zTypes);
  if( rc!=SQLITE_OK ) return rc;
  zKey = sqlite3_mprintf("%d|%d|%d|%s", eDir, iMax, iMode, zTypes ? zTypes : "");
  if( zKey==0 ){ typeFilterFree(&tf); return SQLITE_NOMEM; }

  if( idxNum==3 ){
    sqlite3_int64 iSt, iEn;
    int bSameKey;
    if( argc<7 || sqlite3_value_type(argv[5])==SQLITE_NULL
               || sqlite3_value_type(argv[6])==SQLITE_NULL ){
      typeFilterFree(&tf);
      sqlite3_free(zKey);
      return SQLITE_OK;
    }
    iSt = sqlite3_value_int64(argv[5]);
    iEn = sqlite3_value_int64(argv[6]);
    /* One start with many ends (or the reverse), as when a query asks for
    ** the shortest paths from one node to every node with some label, would
    ** search from that start again for each end: from the third such call
    ** on, the cursor's tree from it answers instead, grown only as far as
    ** the ends need. */
    bSameKey = c->zLastKey && strcmp(c->zLastKey, zKey)==0;
    c->nSameSt = bSameKey && iSt==c->iLastSt ? c->nSameSt+1 : 0;
    c->nSameEn = bSameKey && iEn==c->iLastEn ? c->nSameEn+1 : 0;
    c->iLastSt = iSt;
    c->iLastEn = iEn;
    sqlite3_free(c->zLastKey);
    c->zLastKey = sqlite3_mprintf("%s", zKey);
    if( iSt!=iEn && iMax!=0 && (c->nSameSt>=2 || c->nSameEn>=2) ){
      int bRev = c->nSameSt<2;
      int idx;
      treeStart(c, bRev ? iEn : iSt, bRev, zKey);
      idx = c->rc==SQLITE_OK ? treeFind(c, bRev ? iSt : iEn, eDir, &tf, iMax, iMode==1) : -1;
      if( idx>0 ) treeEmit(c, idx, iMode==1);
    }else{
      bfsBidirectional(c, iSt, iEn, eDir, &tf, iMin, iMax, iMode);
    }
  }else if( idxNum==1 || idxNum==2 ){
    if( sqlite3_value_type(argv[5])!=SQLITE_NULL ){
      bfsSingleSource(c, sqlite3_value_int64(argv[5]), idxNum==2, eDir, &tf,
                      iMin, iMax, iMode, zKey);
    }
  }

  typeFilterFree(&tf);
  sqlite3_free(zKey);
  return c->rc;
}

static int bfsNext(sqlite3_vtab_cursor *pCur){
  BfsCursor *c = (BfsCursor*)pCur;
  if( c->iCur<c->res.n ) c->iCur++;
  return SQLITE_OK;
}

static int bfsEof(sqlite3_vtab_cursor *pCur){
  BfsCursor *c = (BfsCursor*)pCur;
  return c->iCur>=c->res.n;
}

static int bfsColumn(sqlite3_vtab_cursor *pCur, sqlite3_context *ctx, int i){
  BfsCursor *c = (BfsCursor*)pCur;
  BfsRow *r = &c->res.a[c->iCur];
  if( (i==BFS_COL_PATH || i==BFS_COL_NPATH) && r->zPath==0 && r->iNode>=0 ){
    int rc = treeRowText(c, r);
    if( rc!=SQLITE_OK ) return rc;
  }
  switch( i ){
    case BFS_COL_ST:    sqlite3_result_int64(ctx, r->st); break;
    case BFS_COL_EN:    sqlite3_result_int64(ctx, r->en); break;
    case BFS_COL_DEPTH: sqlite3_result_int(ctx, r->depth); break;
    case BFS_COL_PATH:  sqlite3_result_text(ctx, r->zPath, -1, SQLITE_TRANSIENT); break;
    case BFS_COL_NPATH: sqlite3_result_text(ctx, r->zNPath, -1, SQLITE_TRANSIENT); break;
    default:            sqlite3_result_null(ctx); break;
  }
  return SQLITE_OK;
}

static int bfsRowid(sqlite3_vtab_cursor *pCur, sqlite3_int64 *pRowid){
  BfsCursor *c = (BfsCursor*)pCur;
  *pRowid = c->iCur + 1;
  return SQLITE_OK;
}

static const sqlite3_module bfsModule = {
  0, 0, bfsConnect, bfsBestIndex, bfsDisconnect, 0,
  bfsOpen, bfsClose, bfsFilter, bfsNext, bfsEof,
  bfsColumn, bfsRowid,
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
};

int cypherBfsRegister(sqlite3 *db){
  return sqlite3_create_module(db, "cypher_bfs", &bfsModule, 0);
}
