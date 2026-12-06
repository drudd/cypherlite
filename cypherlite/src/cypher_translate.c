/*
** Cypherlite: AST -> SQL translator.
**
** Every Cypher statement compiles to SQL over the two backing tables
** cypher_nodes(id, labels, properties) and
** cypher_edges(id, src, dst, type, properties). SQLite's planner and
** B-trees do the work; this file is a source-to-source translator.
**
** A Cypher query is a pipeline of clauses, each of which turns a table of
** rows (one column per variable) into a new one. The translator keeps the
** "current block": the FROM and WHERE of an SQL SELECT that produces the
** current rows, plus a scope that says how to read each variable:
**
**   - a node or relationship variable is a table alias of cypher_nodes or
**     cypher_edges, so n.name is cypher_get(n7.properties, 'name');
**   - any other variable is an SQL expression.
**
** MATCH adds tables and conditions to the block. Clauses that change the
** shape of the rows (WITH, OPTIONAL MATCH) close the block into a SELECT
** whose columns c0, c1, ... hold the variables, and start a new block that
** reads from it: node and relationship variables travel as their id and are
** joined back to cypher_nodes / cypher_edges. Other values pass through
** cypher_pack() and cypher_unpack() to retain their Cypher types.
**
** Read queries become one SELECT, with each closed block as a subquery in
** FROM. Queries that write (CREATE, MERGE, SET, REMOVE, DELETE) become a
** script of SQL statements over a scratch table, temp.cypher_rows, which
** holds the current rows: each closed block is inserted into it, and each
** write clause is one or more INSERT/UPDATE/DELETE statements that read the
** rows from it. cypher_exec() runs the script (see cypher_funcs.c) inside a
** single statement, so a write is atomic; when the query ends with RETURN,
** that statement also returns the rows.
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <string.h>
#include <stdlib.h>
#include <stdarg.h>
#include <ctype.h>

#define VK_NODE  0
#define VK_REL   1
#define VK_VALUE 3

typedef struct Var Var;
struct Var {
  char *zName;       /* Cypher name; generated for anonymous elements */
  char *zAlias;      /* NODE/REL: SQL table alias. VALUE: SQL expression */
  int eKind;         /* VK_NODE, VK_REL or VK_VALUE */
  int bAnon;         /* anonymous pattern element: never carried over */
  int bHidden;       /* internal bookkeeping value (MERGE) */
  int iSlot;         /* column c<iSlot> of the current stage, or -1 */
  char *zSlot;       /* that column, e.g. "s.c3", or NULL */
  char *zLazy;       /* " LEFT JOIN ..." that binds zAlias, added only if used */
  int iBlock;        /* the block zLazy belongs to */
  int bUsed;         /* zLazy is needed */
  int bFlushed;      /* zLazy has been appended to the block's FROM */
  int bShadow;       /* inside CALL { }: carried along, but not visible */
  int bOuter;        /* inside CALL { }: a variable of the enclosing query */
  int bNotNode;      /* VALUE: certainly not a node (a path, a literal, ...) */
  const char *zPathLength; /* Named path: hop-count SQL, or "" after materialization */
  char *zRelTypeVar; /* REL: hidden var name holding saved type after DELETE */
};

/* A name in the query text and where it last appears; see srcIndex(). */
typedef struct SrcName SrcName;
struct SrcName {
  const char *z;     /* the last occurrence */
  int n;             /* its length */
};

typedef struct Translator Translator;
struct Translator {
  CypherParse *p;
  Var **apVar;
  int nVar;
  int nVarAlloc;
  CypherStr from;    /* FROM ... of the current block ("" if none yet) */
  CypherStr where;   /* " AND (...)" conditions of the current block */
  int bWrite;        /* compiling a script over temp.cypher_rows */
  int bDirty;        /* write mode: block has more than the stored rows */
  CypherStr script;  /* write mode: the statements so far */
  int iAlias;        /* counter for generated aliases */
  int iGen;          /* write mode: generation of the stored rows */
  int nSlot;         /* write mode: slots in use in temp.cypher_rows */
  CypherProjList *pAliasProj;  /* ORDER BY may use this projection's aliases */
  int nAliasScope;   /* scope depth where pAliasProj took effect */
  int bInAlias;
  int bSchemaChecked; /* hasPropColumn() checked this prepare's schema cookie */
  char **azParam;    /* parameter names used, without the '$' */
  int nParam;
  char **azOut;      /* names of the RETURN columns */
  int nOut;
  int nSlotMax;      /* write mode: most slots used at once */
  CypherExpr *pPreWhere;  /* WITH's WHERE, applied before the projection */
  CypherExpr *pSeedWhere; /* the WHERE of the MATCH being compiled */
  CypherExpr *pOrderHint; /* first ORDER BY expr of following RETURN/WITH */
  int nCall;         /* depth of CALL { } subqueries being compiled */
  int nSave;         /* write mode: depth of saved rows (FOREACH, CALL) */
  char *zLastStage;  /* read mode: the SELECT of the latest stage */
  int nSaveMax;
  int iBlock;        /* id of the current block */
  int iBlockMax;     /* highest block id allocated so far */
  char **azProcOut;   /* the variables a CALL procedure YIELDed */
  int nProcOut;
  char *zRawReturn;   /* the final RETURN's plain SELECT (see compileReturn) */
  CypherClause *pCur; /* the top-level clause being compiled */
  int bSrcIndexed;    /* srcIndex() has run */
  SrcName *aSrcName;  /* each name in the query text, by name: see srcIndex() */
  int nSrcName;
  const char *zLastStar;  /* the last * that projects every variable, or NULL */
  const char *zSrcEnd;    /* the end of the query text */
  int bDeleted;       /* write mode: a DELETE has been compiled */
  int bNeedDel;       /* write mode: temp.cypher_del is needed */
  int bSubqExpr;      /* compiling an EXISTS / COUNT / COLLECT { ... } subquery */
  int bOutRoot;       /* the next emitExpr() writes a column of the query's
                      ** result: a node, relationship or property shows a
                      ** temporal in a list or map as its string */
  Var **apOuterSubq;  /* outer visible variables for bSubqExpr */
  int nOuterSubq;
  int nBindNest;      /* >0 while compiling an operand that may be bound in a subquery */
};

typedef struct Col Col;
struct Col {
  char *zName;
  int eKind;
  int bHidden;
  int bShadow;
  int bOuter;
  int bNotNode;
  int bPath;
  char *zRelTypeVar; /* REL: hidden var name holding saved type after DELETE */
};

/* --------------------------------------------------------------- */
/* Small helpers                                                    */
/* --------------------------------------------------------------- */

static void sqlTooBig(Translator *t){
  if( t->p->rc==0 ){
    t->p->rc = SQLITE_TOOBIG;
    cypherParseError(t->p, "statement too long");
  }
}

static void strInit(Translator *t, CypherStr *s){
  cypherStrInit(s);
  s->nMax = t->p->nMaxSql;
}

static char *tPrintf(Translator *t, const char *zFmt, ...){
  va_list ap;
  char *z, *zOut;
  size_t n;
  if( t->p->rc ) return "";
  va_start(ap, zFmt);
  z = sqlite3_vmprintf(zFmt, ap);
  va_end(ap);
  if( z==0 ){ t->p->rc = SQLITE_NOMEM; return ""; }
  n = strlen(z);
  if( t->p->nMaxSql>0 && n>(size_t)t->p->nMaxSql ){
    sqlite3_free(z);
    sqlTooBig(t);
    return "";
  }
  zOut = cypherStrDup(t->p, z, (int)n);
  sqlite3_free(z);
  return zOut ? zOut : "";
}

static char *newAlias(Translator *t, const char *zPrefix){
  return tPrintf(t, "%s%d", zPrefix, ++t->iAlias);
}

static int tFailed(Translator *t){ return t->p->rc!=0; }

/* Take the contents of a CypherStr as an arena string and reset it. */
static char *strTake(Translator *t, CypherStr *s){
  char *z;
  if( s->oom==2 || (t->p->nMaxSql>0 && s->n>t->p->nMaxSql) ){
    cypherStrFree(s);
    sqlTooBig(t);
    return "";
  }
  if( s->oom ){
    cypherStrFree(s);
    t->p->rc = SQLITE_NOMEM;
    return "";
  }
  z = cypherStrDup(t->p, s->z ? s->z : "", s->n);
  cypherStrFree(s);
  return z ? z : "";
}

/* The SQL string '$."zKey"', a JSON path to the member zKey. A double
** quote or backslash in the key is escaped for the path. */
static char *keyPath(Translator *t, const char *zKey){
  CypherStr s;
  strInit(t, &s);
  cypherStrAppend(&s, "'$.\"", 4);
  for(; *zKey; zKey++){
    if( *zKey=='"' || *zKey=='\\' ) cypherStrAppend(&s, "\\", 1);
    cypherStrAppend(&s, zKey, 1);
    if( *zKey=='\'' ) cypherStrAppend(&s, "'", 1);
  }
  cypherStrAppend(&s, "\"'", 2);
  return strTake(t, &s);
}

static void strSet(CypherStr *s, const char *z){
  cypherStrFree(s);
  cypherStrAppend(s, z, -1);
}

static const char *strZ(CypherStr *s){ return s->z ? s->z : ""; }

/* --------------------------------------------------------------- */
/* Scope                                                            */
/* --------------------------------------------------------------- */

static Var *scopeFindSince(Translator *t, const char *zName, int iMin){
  int i;
  if( zName==0 ) return 0;
  for(i=t->nVar-1; i>=iMin; i--){
    if( !t->apVar[i]->bAnon && !t->apVar[i]->bShadow && strcmp(t->apVar[i]->zName, zName)==0 ){
      t->apVar[i]->bUsed = 1;
      return t->apVar[i];
    }
  }
  return 0;
}

static Var *scopeFind(Translator *t, const char *zName){
  return scopeFindSince(t, zName, 0);
}

/* Like scopeFind, for checks that do not read the variable's table. */
static Var *scopeLookup(Translator *t, const char *zName){
  int i;
  if( zName==0 ) return 0;
  for(i=t->nVar-1; i>=0; i--){
    if( !t->apVar[i]->bAnon && !t->apVar[i]->bShadow && strcmp(t->apVar[i]->zName, zName)==0 ){
      return t->apVar[i];
    }
  }
  return 0;
}

/* Like scopeLookup, but also matches shadowed/hidden internal variables. */
static Var *scopeFindAny(Translator *t, const char *zName){
  int i;
  if( zName==0 ) return 0;
  for(i=t->nVar-1; i>=0; i--){
    if( !t->apVar[i]->bAnon && strcmp(t->apVar[i]->zName, zName)==0 ){
      return t->apVar[i];
    }
  }
  return 0;
}

static Var *scopeAdd(Translator *t, const char *zName, const char *zAlias, int eKind){
  Var *v;
  if( t->nVar+1 > t->nVarAlloc ){
    int n = t->nVarAlloc ? t->nVarAlloc*2 : 16;
    Var **a = (Var**)cypherAlloc(t->p, sizeof(Var*)*n);
    if( a==0 ) return 0;
    if( t->apVar ) memcpy(a, t->apVar, sizeof(Var*)*t->nVar);
    t->apVar = a;
    t->nVarAlloc = n;
  }
  v = (Var*)cypherAlloc(t->p, sizeof(Var));
  if( v==0 ) return 0;
  v->bAnon = zName==0;
  v->zName = cypherStrDup(t->p, zName ? zName : zAlias, -1);
  v->zAlias = cypherStrDup(t->p, zAlias, -1);
  v->eKind = eKind;
  v->iSlot = -1;
  t->apVar[t->nVar++] = v;
  return v;
}

static void scopeAppendVar(Translator *t, Var *v){
  if( t->nVar+1 > t->nVarAlloc ){
    int n = t->nVarAlloc ? t->nVarAlloc*2 : 16;
    Var **a = (Var**)cypherAlloc(t->p, sizeof(Var*)*n);
    if( a==0 ) return;
    if( t->apVar ) memcpy(a, t->apVar, sizeof(Var*)*t->nVar);
    t->apVar = a;
    t->nVarAlloc = n;
  }
  t->apVar[t->nVar++] = v;
}

static void scopeDrop(Translator *t, Var *v){
  int i;
  for(i=0; i<t->nVar; i++){
    if( t->apVar[i]==v ){
      memmove(&t->apVar[i], &t->apVar[i+1], sizeof(Var*)*(t->nVar-i-1));
      t->nVar--;
      return;
    }
  }
}

/* Variables that a closed block carries over: everything not anonymous. */
static int isCarried(Var *v){ return !v->bAnon; }

/* --------------------------------------------------------------- */
/* Block                                                            */
/* --------------------------------------------------------------- */

/* Append the lazy joins of the current block that are used and not yet
** in its FROM. Done before anything else is joined, so that a later
** table (a json_each() of UNWIND, say) can refer to them. */
static void flushLazy(Translator *t, int bAll){
  int i;
  for(i=0; i<t->nVar; i++){
    Var *v = t->apVar[i];
    if( v->zLazy && !v->bFlushed && v->iBlock==t->iBlock && (v->bUsed || bAll) ){
      cypherStrAppend(&t->from, v->zLazy, -1);
      v->bFlushed = 1;
      v->bUsed = 1;
    }
  }
}

static void blkJoin(Translator *t, const char *zItem){
  flushLazy(t, 0);
  if( t->from.n==0 ){
    cypherStrAppendf(&t->from, "FROM %s", zItem);
  }else{
    cypherStrAppendf(&t->from, ", %s", zItem);
  }
}

/* Like blkJoin, but SQLite may not move zItem ahead of the tables before
** it in the join order. */
static void blkCrossJoin(Translator *t, const char *zItem){
  flushLazy(t, 0);
  if( t->from.n==0 ){
    cypherStrAppendf(&t->from, "FROM %s", zItem);
  }else{
    cypherStrAppendf(&t->from, " CROSS JOIN %s", zItem);
  }
}

static void blkWhere(Translator *t, const char *zCond){
  cypherStrAppendf(&t->where, " AND (%s)", zCond);
}

/* Append " FROM ... WHERE ..." of the current block to o. Call it after
** the rest of the statement has been generated, so that the lazy joins
** that the statement uses are known. */
static void emitBlock(Translator *t, CypherStr *o){
  if( t->bWrite && !t->bDirty ){
    /* The block is just the stored rows, read by many statements: join
    ** only the tables this statement used, and start afresh for the next. */
    int i;
    cypherStrAppend(o, " ", 1);
    cypherStrAppend(o, strZ(&t->from), t->from.n);
    for(i=0; i<t->nVar; i++){
      Var *v = t->apVar[i];
      if( v->zLazy && !v->bFlushed && v->iBlock==t->iBlock && v->bUsed ){
        cypherStrAppend(o, v->zLazy, -1);
      }
      if( !v->bFlushed && v->iBlock==t->iBlock ) v->bUsed = 0;
    }
  }else{
    flushLazy(t, 0);
    if( t->from.n ){
      cypherStrAppend(o, " ", 1);
      cypherStrAppend(o, t->from.z, t->from.n);
    }
  }
  if( t->where.n ){
    cypherStrAppend(o, " WHERE 1", -1);
    cypherStrAppend(o, t->where.z, t->where.n);
  }
}

/* Append " AND <zExtra>" or " WHERE <zExtra>" after emitBlock(). */
static void emitBlockFiltered(Translator *t, CypherStr *o, const char *zExtra){
  emitBlock(t, o);
  if( zExtra && zExtra[0] ){
    cypherStrAppendf(o, "%s %s", t->where.n ? " AND" : " WHERE", zExtra);
  }
}

/* --------------------------------------------------------------- */
/* Expressions                                                      */
/* --------------------------------------------------------------- */

static void emitExpr(Translator *t, CypherStr *o, CypherExpr *e);
static char *existsSubquery(Translator *t, CypherPattern **ap, int n, CypherExpr *pWhere);
static void labelExprSql(Translator *t, CypherStr *o, const char *zLabels, CypherExpr *e);

static char *exprSql(Translator *t, CypherExpr *e){
  CypherStr s;
  if( tFailed(t) ) return "";
  strInit(t, &s);
  emitExpr(t, &s, e);
  return strTake(t, &s);
}

static void noteParam(Translator *t, const char *zName){
  int i;
  char **a;
  for(i=0; i<t->nParam; i++){
    if( strcmp(t->azParam[i], zName)==0 ) return;
  }
  a = (char**)cypherAlloc(t->p, sizeof(char*)*(t->nParam+1));
  if( a==0 ) return;
  if( t->azParam ) memcpy(a, t->azParam, sizeof(char*)*t->nParam);
  a[t->nParam++] = cypherStrDup(t->p, zName, -1);
  t->azParam = a;
}

static int isAggName(const char *zName){
  static const char *const azAgg[] = {"count","collect","sum","avg","min","max","stdev",
                                      "stdevp","percentilecont","percentiledisc",0};
  int i;
  if( zName==0 ) return 0;
  for(i=0; azAgg[i]; i++){
    if( sqlite3_stricmp(zName, azAgg[i])==0 ) return 1;
  }
  return 0;
}

/* The same list, for the parser (see parseSubqueryExpr). */
int cypherIsAggName(const char *zName){
  return isAggName(zName);
}

static int containsAgg(CypherExpr *e){
  int i;
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_PATTERN ) return 0;
  if( e->eOp==CYPH_EXPR_FUNC && (isAggName(e->zStr) || e->iVal==1) ) return 1;   /* iVal: user-defined aggregate */

  if( containsAgg(e->pLeft) || containsAgg(e->pRight) ) return 1;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( containsAgg(e->pList->apExpr[i]) ) return 1;
  }
  return 0;
}

static int namesVar(CypherExpr *e){
  int i;
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_VAR ) return 1;
  if( namesVar(e->pLeft) || namesVar(e->pRight) ) return 1;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( namesVar(e->pList->apExpr[i]) ) return 1;
  }
  return 0;
}

/* True if e calls an aggregate that names no variable, such as count(*).
** SQLite gives an aggregate to the query whose columns it reads, so one
** that reads none belongs to the innermost query around it. */
static int containsBareAgg(CypherExpr *e){
  int i;
  if( e==0 || e->eOp==CYPH_EXPR_PATTERN ) return 0;
  if( e->eOp==CYPH_EXPR_FUNC && (isAggName(e->zStr) || e->iVal==1) ) return !namesVar(e);
  if( containsBareAgg(e->pLeft) || containsBareAgg(e->pRight) ) return 1;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( containsBareAgg(e->pList->apExpr[i]) ) return 1;
  }
  return 0;
}

/* The variable named by e, if e is a bare variable bound in scope. */
static Var *exprVar(Translator *t, CypherExpr *e){
  if( e==0 || e->eOp!=CYPH_EXPR_VAR ) return 0;
  if( t->pAliasProj && !t->bInAlias ){
    Var *vLocal = scopeFindSince(t, e->zStr, t->nAliasScope);
    int i;
    if( vLocal ) return vLocal;
    for(i=0; i<t->pAliasProj->nItem; i++){
      CypherProj *it = t->pAliasProj->apItem[i];
      if( it->zAlias && strcmp(it->zAlias, e->zStr)==0 ){
        Var *v;
        t->bInAlias = 1;      /* WITH x AS x: the x before WITH */
        v = exprVar(t, it->pExpr);
        t->bInAlias = 0;
        return v;
      }
    }
  }
  return scopeFind(t, e->zStr);
}

static int isEntity(Var *v){ return v && (v->eKind==VK_NODE || v->eKind==VK_REL); }

/* bOut: as a column of the query's result (see Translator.bOutRoot). */
static void emitNodeObj(CypherStr *o, const char *a, int bOut){
  cypherStrAppendf(o, "cypher_node(%s.id,%s.labels,%s.properties%s)", a, a, a, bOut ? ",1" : "");
}
static void emitRelObj(CypherStr *o, const char *a, int bOut){
  cypherStrAppendf(o, "cypher_rel(%s.id,%s.type,%s.src,%s.dst,%s.properties%s)",
                   a, a, a, a, a, bOut ? ",1" : "");
}

static void emitVarRef(Translator *t, CypherStr *o, const char *zName, int bOut){
  Var *v;
  if( t->pAliasProj && !t->bInAlias && scopeFindSince(t, zName, t->nAliasScope)==0 ){
    int i;
    for(i=0; i<t->pAliasProj->nItem; i++){
      CypherProj *it = t->pAliasProj->apItem[i];
      if( it->zAlias && strcmp(it->zAlias, zName)==0 ){
        t->bInAlias = 1;
        emitExpr(t, o, it->pExpr);
        t->bInAlias = 0;
        return;
      }
    }
  }
  v = scopeFind(t, zName);
  if( v==0 ){
    cypherParseError(t->p, "Variable `%s` not defined", zName);
    cypherStrAppend(o, "NULL", 4);
    return;
  }
  if( v->eKind==VK_NODE ){
    emitNodeObj(o, v->zAlias, bOut);
  }else if( v->eKind==VK_REL ){
    emitRelObj(o, v->zAlias, bOut);
  }else{
    cypherStrAppendf(o, "(%s)", v->zAlias);
  }
}

/*
** After a DELETE, a node or relationship variable may hold an entity that
** this query deleted: its slot still has the id, but the LEFT JOIN that
** binds the variable finds no row. openCypher allows returning such an
** entity or its id, but reading its properties or labels must raise
** DeletedEntityAccess rather than give null. If v may be such a variable,
** append the start of a CASE that raises, and return 1: the caller appends
** the read and then ")". Queries without DELETE get no CASE.
*/
static int deletedGuardBegin(Translator *t, CypherStr *o, Var *v){
  if( !t->bDeleted || !isEntity(v) || v->zLazy==0 || v->zSlot==0 ) return 0;
  cypherStrAppendf(o,
    "(CASE WHEN %s.id IS NULL AND %s IS NOT NULL THEN cypher_raise("
    "'EntityNotFound: DeletedEntityAccess: `%q` is a %s that this query deleted')"
    " ELSE ", v->zAlias, v->zSlot, v->zName,
    v->eKind==VK_NODE ? "node" : "relationship");
  return 1;
}
static void deletedGuardEnd(CypherStr *o, int bGuard){
  if( bGuard ) cypherStrAppend(o, " END)", 5);
}

/* Property k of the value x (a map, or a node/relationship object). */

static void emitPropAccess(Translator *t, CypherStr *o, CypherExpr *e, int bOut){
  Var *v = exprVar(t, e->pLeft);
  if( isEntity(v) ){
    int bGuard = deletedGuardBegin(t, o, v);
    cypherStrAppendf(o, "cypher_get(%s.properties,'%q'%s)", v->zAlias, e->zStr, bOut ? ",1" : "");
    deletedGuardEnd(o, bGuard);
  }else{
    cypherStrAppendf(o, "cypher_getv(%s,'%q')", exprSql(t, e->pLeft), e->zStr);
  }
}

/* One argument of a function call, or NULL if absent. */
static CypherExpr *arg(CypherExpr *e, int i){
  if( e->pList==0 || i>=e->pList->nExpr ) return 0;
  return e->pList->apExpr[i];
}
static int nArg(CypherExpr *e){ return e->pList ? e->pList->nExpr : 0; }

/* Simple one-to-one renames of Cypher functions to SQL functions. */
static const char *const azFuncMap[] = {
  "toupper", "upper",     "tolower", "lower",
  "upper", "upper",       "lower", "lower",
  "trim", "trim",         "ltrim", "ltrim",       "rtrim", "rtrim",
  "replace", "replace",   "abs", "cypher_abs",    "sqrt", "cypher_sqrt",
  "exp", "cypher_exp",    "log", "cypher_ln",     "log10", "cypher_log10",
  "sin", "cypher_sin",    "cos", "cypher_cos",    "tan", "cypher_tan",
  "asin", "cypher_asin",  "acos", "cypher_acos",  "atan", "cypher_atan",
  "atan2", "cypher_atan2","degrees", "cypher_degrees", "radians", "cypher_radians",
  "pi", "pi",             "sign", "cypher_sign",  "round", "cypher_round",
  "ceil", "cypher_ceil",  "floor", "cypher_floor",
  "coalesce", "coalesce", "split", "cypher_split",
  "reverse", "cypher_reverse", "tostring", "cypher_tostring",
  "tointeger", "cypher_tointeger", "tofloat", "cypher_tofloat",
  "toboolean", "cypher_toboolean", "range", "cypher_range",
  "size", "cypher_size",  "length", "cypher_length",
  "char_length", "cypher_size", "character_length", "cypher_size",
  "btrim", "trim",        "valuetype", "cypher_valuetype",
  "isempty", "cypher_isempty", "cot", "cypher_cot", "isnan", "cypher_isnan",
  "tointegerornull", "cypher_tointegerornull", "tofloatornull", "cypher_tofloatornull",
  "tobooleanornull", "cypher_tobooleanornull", "tostringornull", "cypher_tostringornull",
  0, 0
};

static int isCompareOp(int op);

/* True if e can evaluate to a value that SQLite's JSON functions would
** change, so that it needs cypher_jval() when embedded in a JSON array or
** object: a NaN, a float (they keep only 15 digits) or a temporal. */
static int needsJval(Translator *t, CypherExpr *e){
  Var *v;
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_NULL: case CYPH_EXPR_INT:
    case CYPH_EXPR_STRING: case CYPH_EXPR_TRUE: case CYPH_EXPR_FALSE:
    case CYPH_EXPR_LIST: case CYPH_EXPR_MAP: case CYPH_EXPR_MAPPROJ:
    case CYPH_EXPR_LISTCOMP: case CYPH_EXPR_PATTERN: case CYPH_EXPR_PATCOMP:
    case CYPH_EXPR_SLICE:
    case CYPH_EXPR_AND: case CYPH_EXPR_OR: case CYPH_EXPR_XOR: case CYPH_EXPR_NOT:
    case CYPH_EXPR_IS_NULL: case CYPH_EXPR_IS_NOT_NULL: case CYPH_EXPR_IN:
    case CYPH_EXPR_STARTS: case CYPH_EXPR_ENDS: case CYPH_EXPR_CONTAINS:
    case CYPH_EXPR_REGEX: case CYPH_EXPR_LABEL_TEST: case CYPH_EXPR_QUANT:
      return 0;
    case CYPH_EXPR_BINOP:
      return !isCompareOp(e->iOp);
    case CYPH_EXPR_VAR:
      v = exprVar(t, e);
      return !(v && (isEntity(v) || v->zPathLength));
    default:
      return 1;
  }
}

/* Can e be a list, map, node, relationship or path, which may hold a
** temporal that cypher_out() must show as a string in a query's result? */
static int mayHoldTemporal(CypherExpr *e){
  static const char *const azScalar[] = {
    "count", "size", "length", "id", "elementId", "type", "toString",
    "toInteger", "toFloat", "toBoolean", "sum", "avg", "abs", "ceil",
    "floor", "round", "sign", "sqrt", "exp", "log", "log10", "rand",
    "timestamp", "labels", "keys", "toUpper", "toLower", "trim",
    "substring", "replace", "split", 0
  };
  int i;
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_NULL: case CYPH_EXPR_INT: case CYPH_EXPR_FLOAT:
    case CYPH_EXPR_STRING: case CYPH_EXPR_TRUE: case CYPH_EXPR_FALSE:
    case CYPH_EXPR_AND: case CYPH_EXPR_OR: case CYPH_EXPR_XOR: case CYPH_EXPR_NOT:
    case CYPH_EXPR_IS_NULL: case CYPH_EXPR_IS_NOT_NULL: case CYPH_EXPR_IN:
    case CYPH_EXPR_STARTS: case CYPH_EXPR_ENDS: case CYPH_EXPR_CONTAINS:
    case CYPH_EXPR_REGEX: case CYPH_EXPR_LABEL_TEST: case CYPH_EXPR_QUANT:
    case CYPH_EXPR_STAR: case CYPH_EXPR_POW: case CYPH_EXPR_UNARYOP:
      return 0;
    case CYPH_EXPR_BINOP:
      return e->iOp=='+';    /* + also joins lists */
    case CYPH_EXPR_FUNC:
      for(i=0; azScalar[i]; i++){
        if( e->zStr && sqlite3_stricmp(e->zStr, azScalar[i])==0 ) return 0;
      }
      return 1;
    default:
      return 1;
  }
}

static void emitJsonVal(Translator *t, CypherStr *o, CypherExpr *e){
  if( needsJval(t, e) ){
    cypherStrAppend(o, "cypher_jval(", -1);
    emitExpr(t, o, e);
    cypherStrAppend(o, ")", 1);
  }else{
    emitExpr(t, o, e);
  }
}

static void emitArgs(Translator *t, CypherStr *o, CypherExpr *e, int iFirst){
  int i;
  for(i=iFirst; i<nArg(e); i++){
    if( i>iFirst ) cypherStrAppend(o, ",", 1);
    emitExpr(t, o, arg(e, i));
  }
}

/* Is zName an SQL function that a Cypher query must not call? These have
** effects outside the database: load_extension() loads native code;
** fts3_tokenizer() takes a raw pointer; the shell's readfile(),
** writefile() and realpath() use the file system, edit() runs a program,
** sha1_query()/sha3_query() run an SQL string (which could call any of the
** others), the shell_*() helpers reveal the user, host and paths or write
** to the output, sqlite_expert_*() belong to the shell's .expert, and
** usleep() stalls the process. cypher_exec() runs the
** scripts the translator writes; its token stops a forged script, but
** EXPLAIN shows the token. Any function registered SQLITE_DIRECTONLY is
** refused too: its author marked it unsafe outside top-level SQL, and that
** also covers such functions a host application or extension adds. */
static int isUnsafeSqlFunc(Translator *t, const char *zName){
  static const char *const azUnsafe[] = {
    "load_extension", "fts3_tokenizer", "readfile", "writefile", "realpath",
    "edit", "sha1_query", "sha3_query", "usleep", "cypher_exec", 0
  };
  sqlite3_stmt *pStmt = 0;
  int i, bUnsafe = 0;
  for(i=0; azUnsafe[i]; i++){
    if( sqlite3_stricmp(zName, azUnsafe[i])==0 ) return 1;
  }
  if( sqlite3_strnicmp(zName, "shell_", 6)==0 ) return 1;
  if( sqlite3_strnicmp(zName, "sqlite_expert_", 14)==0 ) return 1;
  /* pragma_function_list may be compiled out; then the names above are
  ** the whole check. */
  if( sqlite3_prepare_v2(t->p->db, "SELECT 1 FROM pragma_function_list"
        " WHERE name = lower(?1) AND (flags & ?2)<>0", -1, &pStmt, 0)==SQLITE_OK ){
    sqlite3_bind_text(pStmt, 1, zName, -1, SQLITE_STATIC);
    sqlite3_bind_int(pStmt, 2, SQLITE_DIRECTONLY);
    bUnsafe = sqlite3_step(pStmt)==SQLITE_ROW;
  }
  sqlite3_finalize(pStmt);
  return bUnsafe;
}

/*
** An operand that a construct uses more than once, such as a list that is
** tested for null and then scanned, is repeated in the SQL when it is short
** and has no subquery: evaluating it again costs less than a one-row
** subquery. A longer operand is bound once instead,
**
**   (SELECT ... cypher_unpack(b.v) ... FROM (SELECT cypher_pack(x) AS v
**    LIMIT 1 OFFSET 0) b WHERE b.v IS NOT NULL)
**
** which keeps the SQL linear in the nesting depth of the query: only
** operands of at most CYPHER_REPEAT_MAX bytes are ever copied.
*/
#define CYPHER_REPEAT_MAX 160
static int sqlRepeatable(const char *z){
  return strlen(z)<=CYPHER_REPEAT_MAX && strstr(z, "SELECT")==0;
}

/* Return a column expression on the first table of the current block's
** FROM clause (e.g. "n1.id", "s.rid", "s1.c0", "u1.value"), or NULL if
** the block has no FROM clause or an unrecognised first table. Referencing
** this column inside an otherwise bare aggregate (such as count(*)) anchors
** the aggregate to the outer query even when bindOperand() wraps the
** expression in a one-row derived table. */
static char *outerAnchorCol(Translator *t){
  const char *p, *zA;
  int nA = 0;
  if( t->from.n==0 || t->from.z==0 ) return 0;
  p = t->from.z;
  while( *p==' ' || *p=='\t' ) p++;
  if( sqlite3_strnicmp(p, "FROM", 4)!=0 ) return 0;
  p += 4;
  while( *p==' ' || *p=='\t' ) p++;
  if( strncmp(p, "temp.cypher_rows s", 18)==0
   && (p[18]==0 || isspace((unsigned char)p[18]) || p[18]==',') ){
    return "s.rid";
  }
  if( strncmp(p, "cypher_nodes ", 13)==0 || strncmp(p, "cypher_edges ", 13)==0 ){
    p += 13;
    while( *p==' ' || *p=='\t' ) p++;
    zA = p;
    while( isalnum((unsigned char)*p) || *p=='_' ) p++;
    nA = (int)(p - zA);
    if( nA>0 ) return tPrintf(t, "%.*s.id", nA, zA);
    return 0;
  }
  if( *p=='(' ){
    int depth = 1;
    p++;
    while( *p && depth>0 ){
      if( *p=='\'' || *p=='"' ){
        char q = *p++;
        while( *p ){
          if( *p==q ){ if( p[1]==q ){ p += 2; continue; } p++; break; }
          p++;
        }
        continue;
      }
      if( *p=='(' ) depth++;
      else if( *p==')' ) depth--;
      p++;
    }
    if( depth!=0 ) return 0;
    while( *p==' ' || *p=='\t' ) p++;
    zA = p;
    while( isalnum((unsigned char)*p) || *p=='_' ) p++;
    nA = (int)(p - zA);
    if( nA>0 && zA[0]=='s' ) return tPrintf(t, "%.*s.c0", nA, zA);
    return 0;
  }
  if( strncmp(p, "json_each(", 10)==0
   || strncmp(p, "cypher_range_each(", 18)==0
   || strncmp(p, "cypher_csv_rows(", 16)==0
   || strncmp(p, "cypher_bfs(", 11)==0 ){
    int bBfs = (p[7]=='b');
    int depth = 0;
    while( *p && *p!='(' ) p++;
    if( *p!='(' ) return 0;
    depth = 1; p++;
    while( *p && depth>0 ){
      if( *p=='\'' || *p=='"' ){
        char q = *p++;
        while( *p ){
          if( *p==q ){ if( p[1]==q ){ p += 2; continue; } p++; break; }
          p++;
        }
        continue;
      }
      if( *p=='(' ) depth++;
      else if( *p==')' ) depth--;
      p++;
    }
    if( depth!=0 ) return 0;
    while( *p==' ' || *p=='\t' ) p++;
    zA = p;
    while( isalnum((unsigned char)*p) || *p=='_' ) p++;
    nA = (int)(p - zA);
    if( nA>0 ) return tPrintf(t, "%.*s.%s", nA, zA, bBfs ? "st" : "value");
    return 0;
  }
  return 0;
}

/* Compile an operand expression that its caller may bind once in a
** one-row derived table. Sets nBindNest so any bare aggregate inside e
** (such as count(*)) anchors itself to the outer FROM table. */
static char *exprSqlBindable(Translator *t, CypherExpr *e){
  char *z;
  t->nBindNest++;
  z = exprSql(t, e);
  t->nBindNest--;
  return z;
}

/*
** Whether the construct e binds its operand, whose SQL is z, rather than
** repeat it. Bare aggregates inside e are anchored to the outer FROM table
** via outerAnchorCol() when one exists (and without a FROM table the query
** has a single constant row anyway), so binding stays linear even for
** nested expressions over count(*). With bAgg, an operand with an aggregate
** is always bound: reduce() folds its list in a recursive CTE, which cannot
** hold an aggregate of the outer query.
*/
static int bindOperand(Translator *t, CypherExpr *e, const char *z, int bAgg){
  if( containsBareAgg(e) && t->from.n>0 && outerAnchorCol(t)==0 ) return 0;
  if( bAgg && containsAgg(e) ) return 1;
  return !sqlRepeatable(z);
}

/* Emit an aggregate's argument expression, anchoring it to the outer FROM
** table when inside a bindable operand and the aggregate mentions no
** variable. Evaluates a0 once and preserves its SQLite subtype. */
static void emitAggArgExpr(Translator *t, CypherStr *o, CypherExpr *pAgg, CypherExpr *a0){
  char *zAnchor = (t->nBindNest>0 && !namesVar(pAgg)) ? outerAnchorCol(t) : 0;
  if( zAnchor ){
    cypherStrAppendf(o, "(CASE WHEN (%s IS NULL OR 1) THEN (", zAnchor);
    emitExpr(t, o, a0);
    cypherStrAppend(o, ") END)", 6);
  }else{
    emitExpr(t, o, a0);
  }
}

static void emitFunc(Translator *t, CypherStr *o, CypherExpr *e){
  const char *zFn = e->zStr;
  CypherExpr *a0 = arg(e, 0);
  Var *v0 = exprVar(t, a0);
  int i;

  /* toIntegerList() and friends: convert each element, null if it cannot be */
  if( nArg(e)==1 && (sqlite3_stricmp(zFn,"tointegerlist")==0 || sqlite3_stricmp(zFn,"tofloatlist")==0
       || sqlite3_stricmp(zFn,"tobooleanlist")==0 || sqlite3_stricmp(zFn,"tostringlist")==0) ){
    const char *zJ = newAlias(t, "j");
    int bFloat = sqlite3_strnicmp(zFn+2, "float", 5)==0;
    const char *zConv = sqlite3_strnicmp(zFn+2, "integer", 7)==0 ? "cypher_tointegerornull"
                      : bFloat ? "cypher_tofloatornull"
                      : sqlite3_strnicmp(zFn+2, "boolean", 7)==0 ? "cypher_tobooleanornull"
                      : "cypher_tostringornull";
    char *x = exprSqlBindable(t, a0);
    char *zConvList = tPrintf(t, "json_group_array(%s%s(cypher_elem(%s.type,%s.value))%s)",
                              bFloat ? "cypher_jval(" : "", zConv, zJ, zJ, bFloat ? ")" : "");
    if( !bindOperand(t, e, x, 0) ){
      cypherStrAppendf(o, "(CASE WHEN %s IS NULL THEN NULL ELSE (SELECT %s"
                          " FROM json_each(cypher_list(%s)) %s) END)", x, zConvList, x, zJ);
    }else{
      const char *zB = newAlias(t, "b");
      cypherStrAppendf(o,
        "(SELECT (SELECT %s FROM json_each(cypher_list(cypher_unpack(%s.v))) %s)"
        " FROM (SELECT cypher_pack(%s) AS v LIMIT 1 OFFSET 0) %s WHERE %s.v IS NOT NULL)",
        zConvList, zB, zJ, x, zB, zB);
    }
    return;
  }
  if( sqlite3_stricmp(zFn,"elementid")==0 && nArg(e)==1 ){
    if( isEntity(v0) ){
      cypherStrAppendf(o, "CAST(%s.id AS TEXT)", v0->zAlias);
    }else{
      cypherStrAppendf(o, "CAST(json_extract(%s,'$._id') AS TEXT)", exprSql(t, a0));
    }
    return;
  }

  /* Functions on nodes and relationships. */
  if( sqlite3_stricmp(zFn,"id")==0 && nArg(e)==1 ){
    if( isEntity(v0) ){
      cypherStrAppendf(o, "%s.id", v0->zAlias);
    }else{
      char *x = exprSql(t, a0);
      cypherStrAppendf(o, "json_extract(%s,'$._id')", x);
    }
    return;
  }
  if( sqlite3_stricmp(zFn,"labels")==0 && nArg(e)==1 ){
    if( v0 && v0->eKind==VK_NODE ){
      int bGuard = deletedGuardBegin(t, o, v0);
      cypherStrAppendf(o, "(CASE WHEN %s.id IS NULL THEN NULL ELSE json(%s.labels) END)",
                       v0->zAlias, v0->zAlias);
      deletedGuardEnd(o, bGuard);
    }else if( v0 && (v0->eKind==VK_REL || v0->zPathLength) ){
      cypherParseError(t->p, "Type mismatch: labels() expects a node");
    }else{
      cypherStrAppendf(o, "cypher_labels_of(%s)", exprSql(t, a0));
    }
    return;
  }
  if( sqlite3_stricmp(zFn,"type")==0 && nArg(e)==1 ){
    if( v0 && v0->eKind==VK_REL ){
      Var *vt = v0->zRelTypeVar ? scopeFindAny(t, v0->zRelTypeVar) : 0;
      if( vt ){
        cypherStrAppendf(o, "coalesce(%s.type,%s)", v0->zAlias,
                         vt->zSlot ? vt->zSlot : vt->zAlias);
      }else{
        cypherStrAppendf(o, "%s.type", v0->zAlias);
      }
    }else if( v0 && (v0->eKind==VK_NODE || v0->zPathLength) ){
      cypherParseError(t->p, "Type mismatch: type() expects a relationship");
    }else{
      cypherStrAppendf(o, "cypher_type_of(%s)", exprSql(t, a0));
    }
    return;
  }
  if( v0 && nArg(e)==1 && sqlite3_stricmp(zFn,"length")==0 ){
    if( isEntity(v0) ){
      cypherParseError(t->p, "Type mismatch: length() expects a path, a list or a string");
      return;
    }
    if( v0->zPathLength && v0->zPathLength[0] ){
      cypherStrAppend(o, v0->zPathLength, -1);
      return;
    }
  }
  if( v0 && (isEntity(v0) || v0->zPathLength) && nArg(e)==1
   && sqlite3_stricmp(zFn,"size")==0 ){
    cypherParseError(t->p, "Type mismatch: size() expects a string or a list");
    return;
  }
  if( (sqlite3_stricmp(zFn,"keys")==0 || sqlite3_stricmp(zFn,"properties")==0)
   && nArg(e)==1 ){
    char *zMap;
    int bGuard = 0;
    int bKeys = sqlite3_stricmp(zFn,"keys")==0;
    const char *zArg = 0;
    if( isEntity(v0) ){
      zMap = tPrintf(t, "%s.properties", v0->zAlias);
      bGuard = deletedGuardBegin(t, o, v0);
    }else if( bKeys ){
      char *x = exprSqlBindable(t, a0);
      zArg = x;
      zMap = tPrintf(t, "coalesce(json_extract(k.arg,'$._props'),k.arg)");
    }else{
      cypherStrAppendf(o, "cypher_properties(%s)", exprSql(t, a0));
      return;
    }
    if( bKeys ){
      /* An empty map has no keys; a missing map has a null result. Node and
      ** relationship properties never have null entries in openCypher, while
      ** plain maps keep null-valued keys. Bind a computed argument once. */
      if( zArg ){
        cypherStrAppendf(o, "(SELECT (SELECT json_group_array(key) FROM json_each(%s)"
                            " WHERE json_extract(k.arg,'$._props') IS NULL OR type!='null')"
                            " FROM (SELECT %s AS arg LIMIT 1 OFFSET 0) k WHERE k.arg IS NOT NULL)",
                         zMap, zArg);
      }else{
        cypherStrAppendf(o, "(CASE WHEN %s IS NOT NULL THEN"
                            " (SELECT json_group_array(key) FROM json_each(%s) WHERE type!='null') END)",
                         zMap, zMap);
      }
    }else{
      cypherStrAppendf(o, "json(%s)", zMap);
    }
    deletedGuardEnd(o, bGuard);
    return;
  }
  if( (sqlite3_stricmp(zFn,"startNode")==0 || sqlite3_stricmp(zFn,"endNode")==0)
   && nArg(e)==1 ){
    const char *zEnd = sqlite3_stricmp(zFn,"startNode")==0 ? "src" : "dst";
    char *zId;
    if( v0 && v0->eKind==VK_REL ){
      zId = tPrintf(t, "%s.%s", v0->zAlias, zEnd);
    }else{
      char *x = exprSql(t, a0);
      zId = tPrintf(t, "json_extract(%s,'$._%s')", x, zEnd);
    }
    cypherStrAppendf(o,
      "json((SELECT cypher_node(id,labels,properties) FROM cypher_nodes WHERE id=%s))",
      zId);
    return;
  }
  if( sqlite3_stricmp(zFn,"exists")==0 && nArg(e)==1 ){
    if( a0 && a0->eOp==CYPH_EXPR_PATTERN ){
      emitExpr(t, o, a0);
    }else{
      cypherStrAppend(o, "(", 1);
      emitExpr(t, o, a0);
      cypherStrAppend(o, " IS NOT NULL)", -1);
    }
    return;
  }

  /* Strings. Cypher indexes strings from 0, SQL from 1. */
  if( sqlite3_stricmp(zFn,"substring")==0 && (nArg(e)==2 || nArg(e)==3) ){
    cypherStrAppend(o, "substr(", -1);
    emitExpr(t, o, a0);
    cypherStrAppend(o, ",(", 2);
    emitExpr(t, o, arg(e,1));
    cypherStrAppend(o, ")+1", 3);
    if( nArg(e)==3 ){
      cypherStrAppend(o, ",", 1);
      emitExpr(t, o, arg(e,2));
    }
    cypherStrAppend(o, ")", 1);
    return;
  }
  if( sqlite3_stricmp(zFn,"left")==0 && nArg(e)==2 ){
    cypherStrAppend(o, "substr(", -1);
    emitExpr(t, o, a0);
    cypherStrAppend(o, ",1,", 3);
    emitExpr(t, o, arg(e,1));
    cypherStrAppend(o, ")", 1);
    return;
  }
  if( sqlite3_stricmp(zFn,"right")==0 && nArg(e)==2 ){
    cypherStrAppend(o, "cypher_right(", -1);
    emitExpr(t, o, a0);
    cypherStrAppend(o, ",", 1);
    emitExpr(t, o, arg(e,1));
    cypherStrAppend(o, ")", 1);
    return;
  }

  /* Temporal values (see cypher_temporal.c). */
  {
    static const char *const azType[] = {"date","localtime","time","localdatetime","datetime",
                                         "duration",0};
    const char *zDot = strchr(zFn, '.');
    int k, nType = zDot ? (int)(zDot - zFn) : (int)strlen(zFn);
    for(k=0; azType[k]; k++){
      if( (int)strlen(azType[k])==nType && sqlite3_strnicmp(zFn, azType[k], nType)==0 ) break;
    }
    if( azType[k] ){
      const char *zSub = zDot ? zDot+1 : 0;
      if( zSub==0 || sqlite3_stricmp(zSub,"statement")==0 || sqlite3_stricmp(zSub,"transaction")==0
       || sqlite3_stricmp(zSub,"realtime")==0 ){
        int realtime = zSub && sqlite3_stricmp(zSub,"realtime")==0;
        if( nArg(e)>1 ){ cypherParseError(t->p, "%s() takes at most one argument", zFn); return; }
        cypherStrAppendf(o, "%s('%s'", realtime ? "cypher_temporal_realtime" : "cypher_temporal", azType[k]);
        if( nArg(e)==1 ){ cypherStrAppend(o, ",", 1); emitExpr(t, o, a0); }
        cypherStrAppend(o, ")", 1);
        return;
      }
      if( sqlite3_stricmp(zSub,"truncate")==0 && (nArg(e)==2 || nArg(e)==3) ){
        cypherStrAppendf(o, "cypher_truncate('%s',", azType[k]);
        emitArgs(t, o, e, 0);
        cypherStrAppend(o, ")", 1);
        return;
      }
      if( k==4 && sqlite3_stricmp(zSub,"fromepoch")==0 && nArg(e)==2 ){
        cypherStrAppendf(o, "cypher_temporal_epoch(%s,%s,0)", exprSql(t, a0), exprSql(t, arg(e,1)));
        return;
      }
      if( k==4 && sqlite3_stricmp(zSub,"fromepochmillis")==0 && nArg(e)==1 ){
        cypherStrAppendf(o, "cypher_temporal_epoch(%s,NULL,1)", exprSql(t, a0));
        return;
      }
      if( k==5 && nArg(e)==2 && (sqlite3_stricmp(zSub,"between")==0 || sqlite3_stricmp(zSub,"inMonths")==0
                                 || sqlite3_stricmp(zSub,"inDays")==0 || sqlite3_stricmp(zSub,"inSeconds")==0) ){
        cypherStrAppendf(o, "cypher_temporal_between('%s',%s,%s)", zSub, exprSql(t, a0), exprSql(t, arg(e,1)));
        return;
      }
      cypherParseError(t->p, "Unknown function '%s'", zFn);
      return;
    }
  }

  /* Paths. */
  if( sqlite3_stricmp(zFn,"nodes")==0 && nArg(e)==1 ){
    cypherStrAppendf(o, "cypher_index(%s,'_nodes')", exprSql(t, a0));
    return;
  }
  if( (sqlite3_stricmp(zFn,"relationships")==0 || sqlite3_stricmp(zFn,"rels")==0) && nArg(e)==1 ){
    cypherStrAppendf(o, "cypher_index(%s,'_rels')", exprSql(t, a0));
    return;
  }

  /* Statistics. */
  if( (sqlite3_stricmp(zFn,"stDev")==0 || sqlite3_stricmp(zFn,"stDevP")==0) && nArg(e)==1 ){
    cypherStrAppendf(o, "cypher_%s(%s", sqlite3_stricmp(zFn,"stDev")==0 ? "stdev" : "stdevp",
                     e->iOp==1 ? "DISTINCT " : "");
    emitAggArgExpr(t, o, e, a0);
    cypherStrAppend(o, ")", 1);
    return;
  }
  if( (sqlite3_stricmp(zFn,"percentileCont")==0 || sqlite3_stricmp(zFn,"percentileDisc")==0)
   && nArg(e)==2 ){
    cypherStrAppendf(o, "%s(", sqlite3_stricmp(zFn,"percentileCont")==0
                     ? "cypher_percentile_cont" : "cypher_percentile_disc");
    emitAggArgExpr(t, o, e, a0);
    cypherStrAppendf(o, ",cypher_fraction(%s))", exprSql(t, arg(e,1)));
    return;
  }

  /* Lists. */
  if( sqlite3_stricmp(zFn,"head")==0 && nArg(e)==1 ){
    cypherStrAppend(o, "cypher_index(cypher_list(", -1);
    emitExpr(t, o, a0);
    cypherStrAppend(o, "),0)", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"last")==0 && nArg(e)==1 ){
    cypherStrAppend(o, "cypher_index(cypher_list(", -1);
    emitExpr(t, o, a0);
    cypherStrAppend(o, "),-1)", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"tail")==0 && nArg(e)==1 ){
    cypherStrAppendf(o, "cypher_slice(%s,1)", exprSql(t, a0));
    return;
  }

  /* Numbers. */
  if( sqlite3_stricmp(zFn,"rand")==0 && nArg(e)==0 ){
    cypherStrAppend(o, "((random() & 9007199254740991) / 9007199254740992.0)", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"e")==0 && nArg(e)==0 ){
    cypherStrAppend(o, "exp(1)", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"timestamp")==0 && nArg(e)==0 ){
    cypherStrAppend(o, "cypher_timestamp()", -1);   /* the statement's time */
    return;
  }

  /* Aggregates. */
  if( sqlite3_stricmp(zFn,"collect")==0 && nArg(e)==1 ){
    CypherStr ax;
    char *x;
    strInit(t, &ax);
    emitAggArgExpr(t, &ax, e, a0);
    x = strTake(t, &ax);
    if( isEntity(v0) && !t->bDeleted ){
      cypherStrAppendf(o, "json_group_array(%s%s) FILTER (WHERE %s.id IS NOT NULL)",
                       e->iOp==1 ? "DISTINCT " : "", x, v0->zAlias);
    }else if( e->iOp==1 && needsJval(t, a0) ){
      cypherStrAppendf(o, "cypher_collect(DISTINCT cypher_jval(%s))", x);
    }else{
      cypherStrAppendf(o, "cypher_collect(%s%s)", e->iOp==1 ? "DISTINCT " : "", x);
    }
    return;
  }
  if( sqlite3_stricmp(zFn,"count")==0 && nArg(e)==1 ){
    if( a0->eOp==CYPH_EXPR_STAR ){
      char *zAnchor = t->nBindNest>0 ? outerAnchorCol(t) : 0;
      if( zAnchor ){
        cypherStrAppendf(o, "count(coalesce(%s,1))", zAnchor);
      }else{
        cypherStrAppend(o, "count(*)", -1);
      }
    }else if( isEntity(v0) && e->iOp!=1 ){
      cypherStrAppendf(o, "count(%s.id)", v0->zAlias);
    }else{
      cypherStrAppendf(o, "count(%s", e->iOp==1 ? "DISTINCT " : "");
      emitAggArgExpr(t, o, e, a0);
      cypherStrAppend(o, ")", 1);
    }
    return;
  }
  if( (sqlite3_stricmp(zFn,"sum")==0 || sqlite3_stricmp(zFn,"avg")==0) && nArg(e)==1 ){
    /* SQLite's sum() and avg(), except that NaN propagates and sum() of
    ** no rows is 0 */
    cypherStrAppendf(o, "cypher_%s(%s", sqlite3_stricmp(zFn,"sum")==0 ? "sum" : "avg",
                     e->iOp==1 ? "DISTINCT " : "");
    emitAggArgExpr(t, o, e, a0);
    cypherStrAppend(o, ")", 1);
    return;
  }

  if( (sqlite3_stricmp(zFn,"min")==0 || sqlite3_stricmp(zFn,"max")==0) && nArg(e)==1 ){
    /* by Cypher's orderability, which orders mixed types */
    cypherStrAppendf(o, "cypher_%s(%s", sqlite3_stricmp(zFn,"min")==0 ? "min" : "max",
                     e->iOp==1 ? "DISTINCT " : "");
    emitAggArgExpr(t, o, e, a0);
    cypherStrAppend(o, ")", 1);
    return;
  }

  /* Renamed functions. */
  for(i=0; azFuncMap[i]; i+=2){
    if( sqlite3_stricmp(zFn, azFuncMap[i])==0 ){
      cypherStrAppendf(o, "%s(", azFuncMap[i+1]);
      emitArgs(t, o, e, 0);
      cypherStrAppend(o, ")", 1);
      return;
    }
  }

  /* SQL functions that reach outside the database are never passed
  ** through: a Cypher query must not read or write files, run programs,
  ** load code or run SQL of its own. The cypherlite shell, which the
  ** Node.js binding runs for every query, registers several of them. */
  if( isUnsafeSqlFunc(t, zFn) ){
    cypherParseError(t->p, "Unknown function '%s'", zFn);
    return;
  }

  /* Anything else is passed to SQL under its own name, so avg, min, max,
  ** and SQL functions such as printf() work. A name SQLite does not know
  ** is reported here rather than as an SQL error. */
  if( !isAggName(zFn) ){
    sqlite3_stmt *pStmt = 0;
    CypherStr q;
    int rc;
    cypherStrInit(&q);
    cypherStrAppendf(&q, "SELECT \"%w\"(", zFn);
    for(i=0; i<nArg(e); i++) cypherStrAppend(&q, i ? ",NULL" : "NULL", -1);
    cypherStrAppend(&q, ")", 1);
    rc = sqlite3_prepare_v2(t->p->db, strZ(&q), -1, &pStmt, 0);
    if( rc!=SQLITE_OK && sqlite3_strnicmp(sqlite3_errmsg(t->p->db), "no such function", 16)==0 ){
      cypherParseError(t->p, "Unknown function '%s'", zFn);
    }else if( rc!=SQLITE_OK && strstr(sqlite3_errmsg(t->p->db), "wrong number of arguments") ){
      cypherParseError(t->p, "Wrong number of arguments for %s()", zFn);
    }
    sqlite3_finalize(pStmt);
    cypherStrFree(&q);
  }
  cypherStrAppendf(o, "\"%w\"(", zFn);
  if( e->iOp==1 ) cypherStrAppend(o, "DISTINCT ", -1);
  emitArgs(t, o, e, 0);
  cypherStrAppend(o, ")", 1);
}

static const char *cmpText(int op){
  switch(op){
    case '=': return "=";
    case 1:   return "<>";
    case '<': return "<";
    case 2:   return "<=";
    case '>': return ">";
    case 3:   return ">=";
    case '-': return "-";
    case '*': return "*";
    case '/': return "/";
    case '%': return "%";
  }
  return "?";
}

static void emitBinary(Translator *t, CypherStr *o, const char *zFmt,
                       CypherExpr *pL, CypherExpr *pR){
  char *l = exprSql(t, pL);
  char *r = exprSql(t, pR);
  cypherStrAppendf(o, zFmt, l, r);
}

/* Literal kinds, for compile-time type errors. */
static int isLit(CypherExpr *e, const char *zKinds){
  int k;
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_INT:    k = 'i'; break;
    case CYPH_EXPR_FLOAT:  k = 'f'; break;
    case CYPH_EXPR_STRING: k = 's'; break;
    case CYPH_EXPR_TRUE:
    case CYPH_EXPR_FALSE:  k = 'b'; break;
    case CYPH_EXPR_LIST:   k = 'l'; break;
    case CYPH_EXPR_MAP:    k = 'm'; break;
    default: return 0;
  }
  return strchr(zKinds, k)!=0;
}

static void typeError(Translator *t, const char *zWhat){
  cypherParseError(t->p, "Type mismatch: %s", zWhat);
}

/* Errors that openCypher requires at compile time. */
static void checkExpr(Translator *t, CypherExpr *e){
  switch( e->eOp ){
    case CYPH_EXPR_AND: case CYPH_EXPR_OR: case CYPH_EXPR_XOR:
      if( isLit(e->pLeft, "ifslm") || isLit(e->pRight, "ifslm") ){
        typeError(t, "expected a boolean");
      }
      break;
    case CYPH_EXPR_NOT:
      if( isLit(e->pLeft, "ifslm") ) typeError(t, "expected a boolean");
      break;
    case CYPH_EXPR_IN:
      if( isLit(e->pRight, "ifsbm") ) typeError(t, "IN expects a list");
      break;
    case CYPH_EXPR_PROP: {
      Var *v = exprVar(t, e->pLeft);
      if( isLit(e->pLeft, "ifsbl") || (v && v->zPathLength) ){
        typeError(t, "property access needs a map, node or relationship");
      }
      break;
    }
    case CYPH_EXPR_INDEX:
      if( isLit(e->pLeft, "ifsb") ) typeError(t, "expected a list or a map");
      else if( isLit(e->pLeft, "l") && isLit(e->pRight, "fsblm") ) typeError(t, "list index must be an integer");
      else if( isLit(e->pLeft, "m") && isLit(e->pRight, "ifblm") ) typeError(t, "map key must be a string");
      break;
    case CYPH_EXPR_FUNC:
      if( e->pList && e->pList->nExpr==1
       && (sqlite3_stricmp(e->zStr,"labels")==0 || sqlite3_stricmp(e->zStr,"type")==0
        || sqlite3_stricmp(e->zStr,"properties")==0)
       && isLit(e->pList->apExpr[0], sqlite3_stricmp(e->zStr,"properties")==0 ? "ifsbl" : "ifsblm") ){
        cypherParseError(t->p, "Type mismatch: %s() expects a %s", e->zStr,
            sqlite3_stricmp(e->zStr,"properties")==0 ? "node, relationship or map"
            : sqlite3_stricmp(e->zStr,"type")==0 ? "relationship" : "node");
      }
      break;
  }
}

/* The operator, if e applies % to the variable zVar; else 0. Only % is
** checked: it fails on every string and boolean, while Cypherlite's -, *
** and / also accept strings that hold dates, times and durations
** ('2020-01-01' - duration('P1D')), ^ gives null for them, and + joins
** strings and lists. Nested scopes that rebind zVar are skipped. */
static int numericOpOnVar(CypherExpr *e, const char *zVar){
  int i, c;
  if( e==0 || e->eOp==CYPH_EXPR_PATTERN || e->eOp==CYPH_EXPR_PATCOMP ) return 0;
  if( (e->eOp==CYPH_EXPR_LISTCOMP || e->eOp==CYPH_EXPR_QUANT)
   && strcmp(e->zStr, zVar)==0 ){
    return numericOpOnVar(e->pLeft, zVar);
  }
  if( e->eOp==CYPH_EXPR_REDUCE
   && (strcmp(e->zStr, zVar)==0 || strcmp(e->azKeys[0], zVar)==0) ){
    c = numericOpOnVar(e->pLeft, zVar);
    return c ? c : numericOpOnVar(e->pList->apExpr[0], zVar);
  }
  c = e->eOp==CYPH_EXPR_POW ? '^' : e->eOp==CYPH_EXPR_BINOP ? e->iOp : 0;
  if( c=='%'
   && ((e->pLeft->eOp==CYPH_EXPR_VAR && strcmp(e->pLeft->zStr, zVar)==0)
    || (e->pRight->eOp==CYPH_EXPR_VAR && strcmp(e->pRight->zStr, zVar)==0)) ){
    return c;
  }
  if( (c = numericOpOnVar(e->pLeft, zVar))!=0 ) return c;
  if( (c = numericOpOnVar(e->pRight, zVar))!=0 ) return c;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( (c = numericOpOnVar(e->pList->apExpr[i], zVar))!=0 ) return c;
  }
  return 0;
}

/* openCypher rejects at compile time a quantifier or list comprehension
** whose predicate applies % to a variable that can only hold strings and
** booleans. Only a literal list of string and boolean literals is
** known to give that; any other element (a number, null, an expression)
** leaves the check to run time. */
static void checkLoopArith(Translator *t, CypherExpr *e){
  CypherExprList *pL = e->pLeft && e->pLeft->eOp==CYPH_EXPR_LIST ? e->pLeft->pList : 0;
  int i, c;
  if( pL==0 || pL->nExpr==0 ) return;
  for(i=0; i<pL->nExpr; i++){
    if( !isLit(pL->apExpr[i], "sb") ) return;
  }
  c = numericOpOnVar(e->pRight, e->zStr);
  if( c==0 && e->pList && e->pList->nExpr ) c = numericOpOnVar(e->pList->apExpr[0], e->zStr);
  if( c ){
    cypherParseError(t->p, "SyntaxError: InvalidArgumentType: %c expects numbers,"
                     " but `%s` is a string or boolean", c, e->zStr);
  }
}

static void emitPred(Translator *t, CypherStr *o, CypherExpr *e);
static int hasPropColumn(Translator *t, int bRel, const char *zKey);
static void matchPatterns(Translator *t, CypherPattern **ap, int n, CypherExpr *pWhere);

/* A pattern in an expression cannot introduce variables: 1 if all of its
** variables are bound, else 0 with an error. */
static int patternVarsBound(Translator *t, CypherPattern *pat){
  int i;
  for(i=0; i<pat->nNode; i++){
    if( pat->apNode[i]->zVar && !scopeLookup(t, pat->apNode[i]->zVar) ){
      cypherParseError(t->p, "Variable `%s` not defined (a pattern expression cannot"
                       " introduce new variables)", pat->apNode[i]->zVar);
      return 0;
    }
    if( i<pat->nNode-1 && pat->apRel[i]->zVar && !scopeLookup(t, pat->apRel[i]->zVar) ){
      cypherParseError(t->p, "Variable `%s` not defined (a pattern expression cannot"
                       " introduce new variables)", pat->apRel[i]->zVar);
      return 0;
    }
  }
  return 1;
}

static char *predSql(Translator *t, CypherExpr *e){
  CypherStr s;
  if( tFailed(t) ) return "";
  strInit(t, &s);
  emitPred(t, &s, e);
  return strTake(t, &s);
}

static int isCompareOp(int op){
  return op=='=' || op==1 || op=='<' || op==2 || op=='>' || op==3;
}

static int isBoolKind(CypherExpr *e);

/* True if e is certainly not a node: a literal, an arithmetic or boolean
** result, a path, a relationship. Such a variable cannot be used as a node
** in a pattern. */
static int exprNotNode(Translator *t, CypherExpr *e){
  Var *v;
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_INT: case CYPH_EXPR_FLOAT: case CYPH_EXPR_STRING:
    case CYPH_EXPR_LIST: case CYPH_EXPR_MAP: case CYPH_EXPR_BINOP:
    case CYPH_EXPR_UNARYOP: case CYPH_EXPR_POW: case CYPH_EXPR_LISTCOMP:
    case CYPH_EXPR_MAPPROJ: case CYPH_EXPR_PATCOMP: case CYPH_EXPR_REDUCE:
      return 1;
    case CYPH_EXPR_VAR:
      v = scopeLookup(t, e->zStr);
      return v && (v->eKind==VK_REL || (v->eKind==VK_VALUE && v->bNotNode));
  }
  return isBoolKind(e);
}

/* Expressions whose value is a boolean. */
static int isBoolKind(CypherExpr *e){
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_TRUE: case CYPH_EXPR_FALSE:
    case CYPH_EXPR_AND: case CYPH_EXPR_OR: case CYPH_EXPR_XOR: case CYPH_EXPR_NOT:
    case CYPH_EXPR_IS_NULL: case CYPH_EXPR_IS_NOT_NULL: case CYPH_EXPR_IN:
    case CYPH_EXPR_STARTS: case CYPH_EXPR_ENDS: case CYPH_EXPR_CONTAINS:
    case CYPH_EXPR_REGEX: case CYPH_EXPR_LABEL_TEST:
    case CYPH_EXPR_QUANT:
      return 1;
    case CYPH_EXPR_PATCOMP:
      return e->iOp==1;   /* EXISTS { } */
    case CYPH_EXPR_BINOP:
      return isCompareOp(e->iOp);
    case CYPH_EXPR_FUNC:
      return sqlite3_stricmp(e->zStr, "exists")==0 && e->pList && e->pList->nExpr==1;
  }
  return 0;
}

static char *subqueryExprSql(Translator *t, CypherExpr *e, int iKind);

/* A literal or parameter that SQL can compare with directly, keeping the
** comparison usable by an index: 'n' for a number, 's' for a string, 'p'
** for a parameter, 0 otherwise. */
static int scalarLitKind(CypherExpr *e){
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_INT: case CYPH_EXPR_FLOAT: return 'n';
    case CYPH_EXPR_UNARYOP:
      return (e->pLeft && (e->pLeft->eOp==CYPH_EXPR_INT || e->pLeft->eOp==CYPH_EXPR_FLOAT)) ? 'n' : 0;
    case CYPH_EXPR_STRING: return 's';
    case CYPH_EXPR_PARAM: return 'p';
  }
  return 0;
}

/* True if e is a simple, non-nesting expression (variable, entity property,
** id(entity), type(rel)) that SQLite can serve from an index or evaluate
** cheaply without amplifying nested subexpressions. */
static int isIndexableExpr(Translator *t, CypherExpr *e){
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_VAR ) return 1;
  if( e->eOp==CYPH_EXPR_PROP && e->pLeft && e->pLeft->eOp==CYPH_EXPR_VAR ){
    return isEntity(exprVar(t, e->pLeft));
  }
  if( e->eOp==CYPH_EXPR_FUNC && nArg(e)==1 && arg(e,0)->eOp==CYPH_EXPR_VAR
   && (sqlite3_stricmp(e->zStr,"id")==0 || sqlite3_stricmp(e->zStr,"type")==0) ){
    return isEntity(exprVar(t, arg(e,0)));
  }
  return 0;
}

/*
** A comparison. As an SQL truth value (bValue==0), comparisons with a
** literal stay plain SQL so that indexes apply, plus a type check that
** repeats the other operand, when that operand is indexable or short (see
** sqlRepeatable()). Others use cypher_eq()/cypher_cmp(), which follow
** Cypher's typing (comparing values of different types gives null; NaN
** equals nothing, and ordering it against a number gives false). With
** bValue, the result is null rather than false for incomparable types.
*/
static void emitCompare(Translator *t, CypherStr *o, CypherExpr *e, int bValue){
  Var *vl = exprVar(t, e->pLeft);
  Var *vr = exprVar(t, e->pRight);
  int op = e->iOp;
  int kl = scalarLitKind(e->pLeft), kr = scalarLitKind(e->pRight);
  int bPropCol = 0;
  char *l, *r;
  char *lRead, *rRead;   /* l and r before a generated column replaces them */
  if( (op=='=' || op==1) && isEntity(vl) && isEntity(vr) ){
    /* Nodes and relationships have separate id spaces. */
    if( vl->eKind==vr->eKind ){
      cypherStrAppendf(o, "(%s.id %s %s.id)", vl->zAlias, cmpText(op), vr->zAlias);
    }else{
      cypherStrAppendf(o, "(CASE WHEN %s.id IS NOT NULL AND %s.id IS NOT NULL THEN %d END)",
                       vl->zAlias, vr->zAlias, op==1);
    }
    return;
  }
  l = exprSql(t, e->pLeft);
  r = exprSql(t, e->pRight);
  lRead = l; rRead = r;
  if( !bValue && (kl || kr) ){
    /* entity.key compared with a literal: a generated column, if any */
    CypherExpr *pP = kr ? e->pLeft : e->pRight;
    Var *vp = pP->eOp==CYPH_EXPR_PROP ? exprVar(t, pP->pLeft) : 0;
    if( isEntity(vp) && hasPropColumn(t, vp->eKind==VK_REL, pP->zStr) ){
      char *zCol = tPrintf(t, "%s.\"prop_%w\"", vp->zAlias, pP->zStr);
      if( kr ) l = zCol; else r = zCol;
      bPropCol = 1;
    }
  }
  if( op=='=' || op==1 ){
    if( !bValue && (kl=='s' || kr=='s')
     && (isIndexableExpr(t, kr=='s' ? e->pLeft : e->pRight) || sqlRepeatable(kr=='s' ? l : r)) ){
      /* a string equals only a string (not a boolean, date, or NaN); the
      ** check reads the property, as a generated column read from an index
      ** has lost the value's type */
      const char *zOther = kr=='s' ? lRead : rRead;
      if( op=='=' ){
        cypherStrAppendf(o, "(%s = %s AND cypher_isstr(%s))", l, r, zOther);
      }else{
        cypherStrAppendf(o, "(%s <> %s OR NOT cypher_isstr(%s))", l, r, zOther);
      }
    }else if( kl=='n' || kr=='n' ){
      cypherStrAppendf(o, "(%s %s %s)", l, cmpText(op), r);
    }else if( (kl=='p' || kr=='p') && !bValue ){
      /* A parameter can have any type. Plain SQL equality suits all but a
      ** string parameter, which must not equal a boolean, a temporal or a
      ** NaN (SQL text too). SQLite computes typeof($p) once. */
      CypherExpr *pOther = kr=='p' ? e->pLeft : e->pRight;
      const char *zP = kr=='p' ? r : l, *zOther = kr=='p' ? l : r;
      int bId = pOther->eOp==CYPH_EXPR_FUNC && nArg(pOther)==1
             && sqlite3_stricmp(pOther->zStr, "id")==0;
      if( bPropCol || bId ){
        cypherStrAppendf(o, "(%s %s %s)", l, cmpText(op), r);
      }else if( isIndexableExpr(t, pOther) || sqlRepeatable(zOther) ){
        if( op=='=' ){
          cypherStrAppendf(o, "(%s = %s AND (typeof(%s)<>'text' OR cypher_isstr(%s)))",
                           l, r, zP, zOther);
        }else{
          cypherStrAppendf(o, "(%s <> %s OR (typeof(%s)='text' AND NOT cypher_isstr(%s)))",
                           l, r, zP, zOther);
        }
      }else{
        cypherStrAppendf(o, "(%scypher_eq(%s,%s))", op==1 ? "NOT " : "", l, r);
      }
    }else{
      cypherStrAppendf(o, "(%scypher_eq(%s,%s))", op==1 ? "NOT " : "", l, r);
    }
    return;
  }
  if( !bValue && ((kl=='n' || kl=='s') || (kr=='n' || kr=='s')) ){
    /* Guard the other side: it must have the literal's type. */
    int kLit = (kr=='n' || kr=='s') ? kr : kl;
    const char *zGuard = kLit=='n' ? "cypher_isnum" : "cypher_isstr";
    const char *zOther = (kr=='n' || kr=='s') ? l : r;
    if( isIndexableExpr(t, (kr=='n' || kr=='s') ? e->pLeft : e->pRight) || sqlRepeatable(zOther) ){
      cypherStrAppendf(o, "(%s %s %s AND %s(%s))", l, cmpText(op), r, zGuard, zOther);
      return;
    }
  }
  cypherStrAppendf(o, "cypher_cmp(%s,%s,'%s')", l, r, cmpText(op));
}

/*
** Quantifier unrolling helpers: check whether a quantifier's predicate and
** list elements are small, pure scalar expressions so a short literal list
** can be evaluated directly without building or parsing JSON.
*/
#define QUANT_UNROLL_MAX      8
#define QUANT_PRED_MAX_NODES  24
#define QUANT_ELEM_REPEAT_MAX 64

static int quantPredBudget(CypherExpr *e, int iLimit){
  int n = 1, i;
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_PATTERN:
    case CYPH_EXPR_LISTCOMP:
    case CYPH_EXPR_QUANT:
    case CYPH_EXPR_REDUCE:
    case CYPH_EXPR_MAPPROJ:
    case CYPH_EXPR_PATCOMP:
    case CYPH_EXPR_CASE:
      return iLimit + 1;
    default:
      break;
  }
  if( e->pLeft ){
    n += quantPredBudget(e->pLeft, iLimit - n);
    if( n>iLimit ) return iLimit + 1;
  }
  if( e->pRight ){
    n += quantPredBudget(e->pRight, iLimit - n);
    if( n>iLimit ) return iLimit + 1;
  }
  if( e->pList ){
    for(i=0; i<e->pList->nExpr; i++){
      n += quantPredBudget(e->pList->apExpr[i], iLimit - n);
      if( n>iLimit ) return iLimit + 1;
    }
  }
  return n;
}

static int isInfallibleAtom(CypherExpr *e){
  if( e==0 ) return 1;
  switch( e->eOp ){
    case CYPH_EXPR_NULL:
    case CYPH_EXPR_TRUE:
    case CYPH_EXPR_FALSE:
    case CYPH_EXPR_INT:
    case CYPH_EXPR_FLOAT:
    case CYPH_EXPR_STRING:
    case CYPH_EXPR_PARAM:
    case CYPH_EXPR_VAR:
      return 1;
    default:
      return 0;
  }
}

/* True if evaluating e is guaranteed to evaluate zVar (not only inside a
** short-circuited branch of AND, OR, XOR, IN or coalesce()). */
static int exprAlwaysEvalsVar(CypherExpr *e, const char *zVar){
  int i;
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_VAR:
      return strcmp(e->zStr, zVar)==0;
    case CYPH_EXPR_AND:
    case CYPH_EXPR_OR:
    case CYPH_EXPR_XOR:
    case CYPH_EXPR_IN:
      return exprAlwaysEvalsVar(e->pLeft, zVar);
    case CYPH_EXPR_FUNC:
      if( sqlite3_stricmp(e->zStr, "coalesce")==0 ){
        return e->pList && e->pList->nExpr>0
            && exprAlwaysEvalsVar(e->pList->apExpr[0], zVar);
      }
      break;
    case CYPH_EXPR_PATTERN:
    case CYPH_EXPR_LISTCOMP:
    case CYPH_EXPR_QUANT:
    case CYPH_EXPR_REDUCE:
    case CYPH_EXPR_MAPPROJ:
    case CYPH_EXPR_PATCOMP:
    case CYPH_EXPR_CASE:
      return 0;
    default:
      break;
  }
  if( exprAlwaysEvalsVar(e->pLeft, zVar) ) return 1;
  if( exprAlwaysEvalsVar(e->pRight, zVar) ) return 1;
  if( e->pList ){
    for(i=0; i<e->pList->nExpr; i++){
      if( exprAlwaysEvalsVar(e->pList->apExpr[i], zVar) ) return 1;
    }
  }
  return 0;
}

static int quantElemSafe(CypherExpr *e){
  return !containsAgg(e) && quantPredBudget(e, 16)<=16;
}

/* An unrolled element is evaluated wherever the predicate reads it, so it
** must be short and give the same value each time: no subquery, no random
** or real-time function, and no user-defined function ("name"(...)). */
static int quantElemSqlSafe(const char *z){
  return z && strlen(z)<=QUANT_ELEM_REPEAT_MAX
      && strstr(z, "SELECT")==0
      && strstr(z, "random(")==0
      && strstr(z, "randomblob(")==0
      && strstr(z, "cypher_temporal_realtime(")==0
      && strstr(z, "\"(")==0;
}

static CypherExpr *resolveAliasExpr(Translator *t, CypherExpr *e, int *pbFromAlias){
  *pbFromAlias = 0;
  if( e && e->eOp==CYPH_EXPR_VAR && t->pAliasProj && !t->bInAlias
   && scopeFindSince(t, e->zStr, t->nAliasScope)==0 ){
    int i;
    for(i=0; i<t->pAliasProj->nItem; i++){
      CypherProj *it = t->pAliasProj->apItem[i];
      if( it->zAlias && strcmp(it->zAlias, e->zStr)==0 ){
        *pbFromAlias = 1;
        return it->pExpr;
      }
    }
  }
  return e;
}

/* A Cypher boolean expression as an SQL truth value (1, 0 or NULL). */
static void emitPred(Translator *t, CypherStr *o, CypherExpr *e){
  int i;
  if( tFailed(t) ) return;
  if( o->oom ){ if( o->oom==2 ) sqlTooBig(t); else t->p->rc = SQLITE_NOMEM; return; }
  if( e==0 ){ cypherStrAppend(o, "NULL", 4); return; }
  checkExpr(t, e);
  if( isEntity(exprVar(t, e)) ){
    /* WHERE n, or WHERE (n): (n) alone is not a pattern predicate */
    typeError(t, "expected a boolean, not a node or relationship");
    return;
  }
  switch( e->eOp ){
    case CYPH_EXPR_TRUE:  cypherStrAppend(o, "1", 1); return;
    case CYPH_EXPR_FALSE: cypherStrAppend(o, "0", 1); return;
    case CYPH_EXPR_NULL:  cypherStrAppend(o, "NULL", 4); return;
    case CYPH_EXPR_AND:
      cypherStrAppendf(o, "(%s AND %s)", predSql(t, e->pLeft), predSql(t, e->pRight));
      return;
    case CYPH_EXPR_OR:
      cypherStrAppendf(o, "(%s OR %s)", predSql(t, e->pLeft), predSql(t, e->pRight));
      return;
    case CYPH_EXPR_XOR:
      cypherStrAppendf(o, "((%s) <> (%s))", predSql(t, e->pLeft), predSql(t, e->pRight));
      return;
    case CYPH_EXPR_NOT:
      cypherStrAppendf(o, "(NOT %s)", predSql(t, e->pLeft));
      return;
    case CYPH_EXPR_IS_NULL:
    case CYPH_EXPR_IS_NOT_NULL: {
      Var *v = exprVar(t, e->pLeft);
      const char *zOp = e->eOp==CYPH_EXPR_IS_NULL ? "IS NULL" : "IS NOT NULL";
      if( isEntity(v) ){
        cypherStrAppendf(o, "(%s.id %s)", v->zAlias, zOp);
      }else{
        cypherStrAppendf(o, "(%s %s)", exprSql(t, e->pLeft), zOp);
      }
      return;
    }
    case CYPH_EXPR_IN: {
      /* A uniform list of number or string literals: plain SQL IN, which
      ** an index can serve. String lists also guard cypher_isstr() so that
      ** booleans, temporals and NaN never match a string literal. */
      CypherExpr *pL = e->pRight;
      int bLits = pL && pL->eOp==CYPH_EXPR_LIST && pL->pList && pL->pList->nExpr>0;
      int bHasNum = 0, bHasStr = 0;
      char *zl;
      for(i=0; bLits && i<pL->pList->nExpr; i++){
        int k = scalarLitKind(pL->pList->apExpr[i]);
        if( k=='n' ) bHasNum = 1;
        else if( k=='s' ) bHasStr = 1;
        else bLits = 0;
      }
      zl = bLits && !(bHasNum && bHasStr) ? exprSql(t, e->pLeft) : 0;
      if( zl && (!bHasStr || isIndexableExpr(t, e->pLeft) || sqlRepeatable(zl)) ){
        cypherStrAppendf(o, "(%s IN (", zl);
        for(i=0; i<pL->pList->nExpr; i++){
          if( i ) cypherStrAppend(o, ",", 1);
          emitExpr(t, o, pL->pList->apExpr[i]);
        }
        if( bHasStr ){
          cypherStrAppendf(o, ") AND cypher_isstr(%s))", zl);
        }else{
          cypherStrAppend(o, "))", 2);
        }
      }else{
        emitBinary(t, o, "cypher_in(%s,cypher_list(%s))", e->pLeft, e->pRight);
      }
      return;
    }
    case CYPH_EXPR_STARTS:
      emitBinary(t, o, "cypher_starts_with(%s,%s)", e->pLeft, e->pRight);
      return;
    case CYPH_EXPR_ENDS:
      emitBinary(t, o, "cypher_ends_with(%s,%s)", e->pLeft, e->pRight);
      return;
    case CYPH_EXPR_CONTAINS:
      emitBinary(t, o, "cypher_contains(%s,%s)", e->pLeft, e->pRight);
      return;
    case CYPH_EXPR_REGEX:
      /* =~ must match the whole string. */
      emitBinary(t, o, "cypher_regex(%s,%s)", e->pLeft, e->pRight);
      return;
    case CYPH_EXPR_LABEL_TEST: {
      /* A node has a set of labels, a relationship has one type. */
      CypherExpr *pBase = e;
      Var *v;
      char *zLabels, *zBindSrc = 0;
      const char *zB = 0;
      int k = 0;
      int bMulti = e->pRight!=0 || (e->pLeft && e->pLeft->eOp==CYPH_EXPR_LABEL_TEST);
      while( pBase->eOp==CYPH_EXPR_LABEL_TEST && pBase->pLeft ) pBase = pBase->pLeft;
      v = exprVar(t, pBase);
      if( v && v->eKind==VK_NODE ){
        zLabels = tPrintf(t, "%s.labels", v->zAlias);
      }else if( v && v->eKind==VK_REL ){
        if( e->pLeft==pBase && !e->pRight ){
          cypherStrAppendf(o, "(%s.type='%q')", v->zAlias, e->zStr);
          return;
        }
        zLabels = tPrintf(t, "(CASE WHEN %s.type IS NOT NULL THEN json_array(%s.type) END)",
                          v->zAlias, v->zAlias);
      }else{
        zLabels = tPrintf(t, "cypher_match_labels(%s)", bMulti ? exprSqlBindable(t, pBase) : exprSql(t, pBase));
        if( bMulti && bindOperand(t, e, zLabels, 0) ){
          /* x:A:B on a long value: find its labels once */
          zB = newAlias(t, "b");
          zBindSrc = zLabels;
          zLabels = tPrintf(t, "%s.l", zB);
        }
      }
      if( zBindSrc ) cypherStrAppend(o, "(SELECT ", -1);
      cypherStrAppend(o, "(", 1);
      for(pBase=e; pBase->eOp==CYPH_EXPR_LABEL_TEST && pBase->pLeft; pBase=pBase->pLeft){
        if( k++ ) cypherStrAppend(o, " AND ", 5);
        if( pBase->pRight ){
          labelExprSql(t, o, zLabels, pBase->pRight);
        }else{
          cypherStrAppendf(o, "cypher_has_label(%s,'%q')", zLabels, pBase->zStr);
        }
      }
      cypherStrAppend(o, ")", 1);
      if( zBindSrc ){
        cypherStrAppendf(o, " FROM (SELECT %s AS l LIMIT 1 OFFSET 0) %s)", zBindSrc, zB);
      }
      return;
    }
    case CYPH_EXPR_PATTERN: {
      char *zSub;
      patternVarsBound(t, e->pPattern);
      zSub = existsSubquery(t, &e->pPattern, 1, 0);
      cypherStrAppendf(o, "EXISTS (%s)", zSub ? zSub : "SELECT 1");
      return;
    }
    case CYPH_EXPR_PATCOMP: {
      /* EXISTS { ... } */
      CypherPattern **ap;
      int n;
      char *zSub;
      if( e->iOp!=1 ) break;
      if( e->pSub ){
        zSub = subqueryExprSql(t, e, 1);
        cypherStrAppendf(o, "EXISTS (%s)", zSub ? zSub : "SELECT 1 WHERE 0");
        return;
      }
      if( e->pPattern ){
        ap = &e->pPattern; n = 1;
      }else{
        n = e->pList ? e->pList->nExpr : 0;
        ap = (CypherPattern**)cypherAlloc(t->p, sizeof(void*)*(n+1));
        if( ap==0 ) return;
        for(i=0; i<n; i++) ap[i] = e->pList->apExpr[i]->pPattern;
      }
      zSub = existsSubquery(t, ap, n, e->pRight);
      cypherStrAppendf(o, "EXISTS (%s)", zSub ? zSub : "SELECT 1");
      return;
    }
    case CYPH_EXPR_QUANT: {
      /* The variable is bound to each element in a subquery over the list,
      ** and cypher_all/any/none/single count the elements for which the
      ** predicate is true, false and null. For a small literal list, unroll
      ** the predicate directly over the elements without building or parsing
      ** JSON; for range(...), stream integers through cypher_range_each(). */
      static const char *const azQ[] = {
        "cypher_all", "cypher_any", "cypher_none", "cypher_single"
      };
      static const char *const azQv[] = {
        "cypher_all_v", "cypher_any_v", "cypher_none_v", "cypher_single_v"
      };
      int bFromAlias = 0;
      CypherExpr *pSrc = resolveAliasExpr(t, e->pLeft, &bFromAlias);
      checkLoopArith(t, e);
      if( tFailed(t) ) return;
      if( pSrc && pSrc->eOp==CYPH_EXPR_LIST ){
        CypherExprList *pL = pSrc->pList;
        int nElem = pL ? pL->nExpr : 0;
        if( nElem==0 ){
          int nVar0 = t->nVar;
          scopeAdd(t, e->zStr, "NULL", VK_VALUE);
          (void)predSql(t, e->pRight);
          t->nVar = nVar0;
          if( !tFailed(t) ){
            int q = e->iOp & 3;
            cypherStrAppend(o, (q==0 || q==2) ? "1" : "0", 1);
          }
          return;
        }
        if( nElem<=QUANT_UNROLL_MAX
         && quantPredBudget(e->pRight, QUANT_PRED_MAX_NODES)<=QUANT_PRED_MAX_NODES ){
          int bMustEval = exprAlwaysEvalsVar(e->pRight, e->zStr);
          int ok = 1, k;
          for(k=0; k<nElem; k++){
            CypherExpr *ek = pL->apExpr[k];
            if( !quantElemSafe(ek) || (!bMustEval && !isInfallibleAtom(ek)) ){
              ok = 0;
              break;
            }
          }
          if( ok ){
            char *azElem[QUANT_UNROLL_MAX];
            int bInAlias0 = t->bInAlias;
            if( bFromAlias ) t->bInAlias = 1;
            for(k=0; k<nElem; k++){
              azElem[k] = exprSql(t, pL->apExpr[k]);
              if( tFailed(t) || !quantElemSqlSafe(azElem[k]) ){
                ok = 0;
                break;
              }
            }
            t->bInAlias = bInAlias0;
            if( tFailed(t) ) return;
            if( ok ){
              int q = e->iOp & 3;
              int nVar0 = t->nVar;
              if( nElem==1 ){
                scopeAdd(t, e->zStr, azElem[0], VK_VALUE);
                if( q==2 ) cypherStrAppend(o, "(NOT (", 6);
                else cypherStrAppend(o, "(", 1);
                emitPred(t, o, e->pRight);
                cypherStrAppend(o, q==2 ? "))" : ")", q==2 ? 2 : 1);
                t->nVar = nVar0;
                return;
              }
              cypherStrAppendf(o, "%s(", azQv[q]);
              for(k=0; k<nElem; k++){
                if( k ) cypherStrAppend(o, ",", 1);
                t->nVar = nVar0;
                scopeAdd(t, e->zStr, azElem[k], VK_VALUE);
                emitPred(t, o, e->pRight);
              }
              t->nVar = nVar0;
              cypherStrAppend(o, ")", 1);
              return;
            }
          }
        }
      }
      if( pSrc && pSrc->eOp==CYPH_EXPR_FUNC && pSrc->iOp==0
       && sqlite3_stricmp(pSrc->zStr, "range")==0 && (nArg(pSrc)==2 || nArg(pSrc)==3)
       && !containsAgg(pSrc) ){
        const char *zU = newAlias(t, "u");
        CypherStr args;
        int nVar0 = t->nVar;
        int bInAlias0 = t->bInAlias;
        Var *v;
        char *zP;
        cypherStrInit(&args);
        if( bFromAlias ) t->bInAlias = 1;
        emitArgs(t, &args, pSrc, 0);
        t->bInAlias = bInAlias0;
        v = scopeAdd(t, e->zStr, tPrintf(t, "%s.value", zU), VK_VALUE);
        if( v ) v->bNotNode = 1;
        zP = predSql(t, e->pRight);
        t->nVar = nVar0;
        cypherStrAppendf(o, "(SELECT %s(%s) FROM cypher_range_each(%s) %s)",
                         azQ[e->iOp & 3], zP, strZ(&args), zU);
        cypherStrFree(&args);
        return;
      }
      {
        const char *zJ = newAlias(t, "j");
        char *zL = exprSqlBindable(t, e->pLeft);
        int nVar0 = t->nVar;
        char *zP;
        scopeAdd(t, e->zStr, tPrintf(t, "cypher_elem(%s.type,%s.value)", zJ, zJ), VK_VALUE);
        zP = predSql(t, e->pRight);
        t->nVar = nVar0;
        if( !bindOperand(t, e, zL, 0) ){
          cypherStrAppendf(o,
            "(CASE WHEN %s IS NULL THEN NULL ELSE (SELECT %s(%s)"
            " FROM json_each(cypher_list(%s)) %s) END)",
            zL, azQ[e->iOp & 3], zP, zL, zJ);
        }else{
          const char *zB = newAlias(t, "b");
          cypherStrAppendf(o,
            "(SELECT (SELECT %s(%s) FROM json_each(cypher_list(cypher_unpack(%s.v))) %s)"
            " FROM (SELECT cypher_pack(%s) AS v LIMIT 1 OFFSET 0) %s WHERE %s.v IS NOT NULL)",
            azQ[e->iOp & 3], zP, zB, zJ, zL, zB, zB);
        }
      }
      return;
    }
    case CYPH_EXPR_BINOP:
      if( isCompareOp(e->iOp) ){
        emitCompare(t, o, e, 0);
        return;
      }
      break;
    case CYPH_EXPR_FUNC:
      if( sqlite3_stricmp(e->zStr, "exists")==0 && e->pList && e->pList->nExpr==1 ){
        CypherExpr *a0 = e->pList->apExpr[0];
        if( a0 && a0->eOp==CYPH_EXPR_PATTERN ){
          emitPred(t, o, a0);
        }else{
          cypherStrAppendf(o, "(%s IS NOT NULL)", exprSql(t, a0));
        }
        return;
      }
      break;
  }
  /* Any other value used as a condition. */
  cypherStrAppendf(o, "cypher_truthy(%s)", exprSql(t, e));
}

static void emitExpr(Translator *t, CypherStr *o, CypherExpr *e){
  int i;
  int bOut = t->bOutRoot;   /* for this expression, not the ones inside it */
  t->bOutRoot = 0;
  if( tFailed(t) ) return;
  if( o->oom ){ if( o->oom==2 ) sqlTooBig(t); else t->p->rc = SQLITE_NOMEM; return; }
  if( e==0 ){ cypherStrAppend(o, "NULL", 4); return; }
  if( isBoolKind(e) ){
    if( e->eOp==CYPH_EXPR_BINOP ){
      checkExpr(t, e);
      cypherStrAppend(o, "cypher_bool(", -1);
      emitCompare(t, o, e, 1);
      cypherStrAppend(o, ")", 1);
    }else{
      cypherStrAppendf(o, "cypher_bool(%s)", predSql(t, e));
    }
    return;
  }
  checkExpr(t, e);
  switch( e->eOp ){
    case CYPH_EXPR_NULL:  cypherStrAppend(o, "NULL", 4); break;
    case CYPH_EXPR_INT:   cypherStrAppendf(o, "%lld", e->iVal); break;
    case CYPH_EXPR_FLOAT: cypherStrAppend(o, e->zStr, -1); break;
    case CYPH_EXPR_STRING:
      cypherStrAppendQuoted(o, e->zStr, -1);
      break;
    case CYPH_EXPR_PARAM:
      noteParam(t, e->zStr);
      cypherStrAppendf(o, "$%s", e->zStr);
      break;
    case CYPH_EXPR_VAR:
      emitVarRef(t, o, e->zStr, bOut);
      break;
    case CYPH_EXPR_PROP:
      emitPropAccess(t, o, e, bOut);
      break;
    case CYPH_EXPR_STAR:
      cypherStrAppend(o, "*", 1);
      break;
    case CYPH_EXPR_LIST:
      /* json_array() and json_object() would write a NaN as "NaN" */
      cypherStrAppend(o, "cypher_jarray(", -1);
      for(i=0; e->pList && i<e->pList->nExpr; i++){
        if( i ) cypherStrAppend(o, ",", 1);
        emitExpr(t, o, e->pList->apExpr[i]);
      }
      cypherStrAppend(o, ")", 1);
      break;
    case CYPH_EXPR_MAP:
      cypherStrAppend(o, "cypher_jobject(", -1);
      for(i=0; e->pList && i<e->pList->nExpr; i++){
        if( i ) cypherStrAppend(o, ",", 1);
        cypherStrAppendQuoted(o, e->azKeys[i], -1);
        cypherStrAppend(o, ",", 1);
        emitExpr(t, o, e->pList->apExpr[i]);
      }
      cypherStrAppend(o, ")", 1);
      break;
    case CYPH_EXPR_FUNC:
      emitFunc(t, o, e);
      break;
    case CYPH_EXPR_BINOP: {
      switch( e->iOp ){
        /* The C functions check types and integer overflow. With constant
        ** arguments SQLite evaluates them once. */
        case '+':
          emitBinary(t, o, "cypher_add(%s,%s)", e->pLeft, e->pRight);
          break;
        case '-':
          emitBinary(t, o, "cypher_sub(%s,%s)", e->pLeft, e->pRight);
          break;
        case '*':
          emitBinary(t, o, "cypher_mul(%s,%s)", e->pLeft, e->pRight);
          break;
        case '/':
          emitBinary(t, o, "cypher_div(%s,%s)", e->pLeft, e->pRight);
          break;
        case '%':
          emitBinary(t, o, "cypher_mod(%s,%s)", e->pLeft, e->pRight);
          break;
      }
      break;
    }
    case CYPH_EXPR_POW:
      emitBinary(t, o, "cypher_pow(%s,%s)", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_UNARYOP:
      cypherStrAppendf(o, "cypher_neg(%s)", exprSql(t, e->pLeft));
      break;
    case CYPH_EXPR_CASE: {
      char *zTest = e->pLeft ? (e->pList->nExpr>2 ? exprSqlBindable(t, e->pLeft) : exprSql(t, e->pLeft)) : 0;
      const char *zB = 0;
      char *zTestRef = zTest;
      if( zTest && e->pList->nExpr>2 && bindOperand(t, e, zTest, 0) ){
        /* a simple CASE compares its test with each WHEN value */
        zB = newAlias(t, "b");
        zTestRef = tPrintf(t, "cypher_unpack(%s.v)", zB);
        cypherStrAppend(o, "cypher_unpack((SELECT cypher_pack(", -1);
      }
      cypherStrAppend(o, "(CASE", -1);
      for(i=0; i+1<e->pList->nExpr; i+=2){
        cypherStrAppend(o, " WHEN ", -1);
        if( zTest ){
          /* simple CASE: Cypher equality */
          cypherStrAppendf(o, "cypher_eq(%s,%s)", zTestRef, exprSql(t, e->pList->apExpr[i]));
        }else{
          emitPred(t, o, e->pList->apExpr[i]);
        }
        cypherStrAppend(o, " THEN ", -1);
        emitExpr(t, o, e->pList->apExpr[i+1]);
      }
      if( e->pRight ){
        cypherStrAppend(o, " ELSE ", -1);
        emitExpr(t, o, e->pRight);
      }
      cypherStrAppend(o, " END)", -1);
      if( zB ){
        cypherStrAppendf(o, ") FROM (SELECT cypher_pack(%s) AS v LIMIT 1 OFFSET 0) %s))",
                         zTest, zB);
      }
      break;
    }
    case CYPH_EXPR_INDEX: {
      Var *v = exprVar(t, e->pLeft);
      char *ix = exprSql(t, e->pRight);
      char *x = isEntity(v) ? tPrintf(t, "json(%s.properties)", v->zAlias)
                            : exprSql(t, e->pLeft);
      cypherStrAppendf(o, "cypher_index(%s,%s)", x, ix);
      break;
    }
    case CYPH_EXPR_SLICE: {
      CypherExpr *pFrom = e->pList->apExpr[0];
      CypherExpr *pTo = e->pList->apExpr[1];
      cypherStrAppendf(o, "cypher_slice(%s,%s", exprSql(t, e->pLeft),
                       pFrom ? exprSql(t, pFrom) : "0");
      if( pTo ) cypherStrAppendf(o, ",%s", exprSql(t, pTo));
      cypherStrAppend(o, ")", 1);
      break;
    }
    case CYPH_EXPR_REDUCE: {
      /* A recursive CTE folds the list, element by element. */
      const char *zR = newAlias(t, "rd");
      const char *zJ = newAlias(t, "j");
      char *zL = exprSqlBindable(t, e->pList->apExpr[0]);
      char *zInit = exprSql(t, e->pLeft);
      int nVar0 = t->nVar;
      char *zBody, *zHead, *zTail;
      scopeAdd(t, e->zStr, tPrintf(t, "cypher_unpack(%s.acc)", zR), VK_VALUE);
      scopeAdd(t, e->azKeys[0], tPrintf(t, "cypher_elem(%s.type,%s.value)", zJ, zJ), VK_VALUE);
      zBody = exprSql(t, e->pList->apExpr[1]);
      t->nVar = nVar0;
      /* the fold is zHead, the list, zTail */
      zHead = tPrintf(t,
        "cypher_unpack((WITH RECURSIVE %s(i, acc) AS"
        " (SELECT 0, cypher_pack(%s) UNION ALL SELECT %s.i+1, cypher_pack(%s) FROM %s"
        " JOIN json_each(cypher_list(", zR, zInit, zR, zBody, zR);
      zTail = tPrintf(t, ")) %s ON %s.key = %s.i) SELECT acc FROM %s ORDER BY i DESC LIMIT 1))",
                      zJ, zJ, zR, zR);
      if( !bindOperand(t, e, zL, 1) ){
        cypherStrAppendf(o, "(CASE WHEN %s IS NULL THEN NULL ELSE %s%s%s END)",
                         zL, zHead, zL, zTail);
      }else{
        const char *zB = newAlias(t, "b");
        cypherStrAppendf(o, "(SELECT %scypher_unpack(%s.v)%s"
                            " FROM (SELECT cypher_pack(%s) AS v LIMIT 1 OFFSET 0) %s"
                            " WHERE %s.v IS NOT NULL)", zHead, zB, zTail, zL, zB, zB);
      }
      break;
    }
    case CYPH_EXPR_MAPPROJ: {
      /* n {.name, .*, key: expr}: json_set() on {} or on all the properties */
      Var *v = exprVar(t, e->pLeft);
      int bAll = 0;
      for(i=0; i<e->pList->nExpr; i++) if( strcmp(e->azKeys[i], ".*")==0 ) bAll = 1;
      if( isEntity(v) ){
        char *zNull = tPrintf(t, "%s.id", v->zAlias);
        char *zBase = bAll ? tPrintf(t, "%s.properties", v->zAlias) : "'{}'";
        cypherStrAppendf(o, "(CASE WHEN %s IS NULL THEN NULL ELSE json_set(%s", zNull, zBase);
        for(i=0; i<e->pList->nExpr; i++){
          if( strcmp(e->azKeys[i], ".*")==0 ) continue;
          cypherStrAppendf(o, ",%s,", keyPath(t, e->azKeys[i]));
          emitJsonVal(t, o, e->pList->apExpr[i]);
        }
        cypherStrAppend(o, ") END)", -1);
      }else{
        char *x = exprSqlBindable(t, e->pLeft);
        const char *zB = bindOperand(t, e, x, 0) ? newAlias(t, "b") : 0;
        const char *zX = zB ? tPrintf(t, "cypher_unpack(%s.v)", zB) : x;
        char *zBase = bAll ? tPrintf(t, "cypher_properties(%s)", zX) : "'{}'";
        if( zB ){
          cypherStrAppendf(o, "(SELECT json_set(%s", zBase);
        }else{
          cypherStrAppendf(o, "(CASE WHEN %s IS NULL THEN NULL ELSE json_set(%s", x, zBase);
        }
        for(i=0; i<e->pList->nExpr; i++){
          if( strcmp(e->azKeys[i], ".*")==0 ) continue;
          cypherStrAppendf(o, ",%s,", keyPath(t, e->azKeys[i]));
          emitJsonVal(t, o, e->pList->apExpr[i]);
        }
        if( zB ){
          cypherStrAppendf(o, ") FROM (SELECT cypher_pack(%s) AS v LIMIT 1 OFFSET 0) %s"
                              " WHERE %s.v IS NOT NULL)", x, zB, zB);
        }else{
          cypherStrAppend(o, ") END)", -1);
        }
      }
      break;
    }
    case CYPH_EXPR_PATTERN: {
      /* A pattern used as a value is the list of the paths that match it
      ** (openCypher 9), that is [p = pattern | p]. As a predicate (WHERE,
      ** AND, NOT) it is compiled by emitPred() as EXISTS. */
      CypherPattern *pc = (CypherPattern*)cypherAlloc(t->p, sizeof(CypherPattern));
      CypherExpr *ec = (CypherExpr*)cypherAlloc(t->p, sizeof(CypherExpr));
      CypherExpr *ev = (CypherExpr*)cypherAlloc(t->p, sizeof(CypherExpr));
      CypherExprList *pl = (CypherExprList*)cypherAlloc(t->p, sizeof(CypherExprList));
      CypherExpr **ap1 = (CypherExpr**)cypherAlloc(t->p, sizeof(CypherExpr*));
      if( pc==0 || ec==0 || ev==0 || pl==0 || ap1==0 ) return;
      if( !patternVarsBound(t, e->pPattern) ) return;
      *pc = *e->pPattern;
      pc->zPathVar = tPrintf(t, " path%d", ++t->iAlias);
      ev->eOp = CYPH_EXPR_VAR;
      ev->zStr = pc->zPathVar;
      ap1[0] = ev;
      pl->nExpr = pl->nAlloc = 1;
      pl->apExpr = ap1;
      ec->eOp = CYPH_EXPR_PATCOMP;
      ec->pPattern = pc;
      ec->pList = pl;
      emitExpr(t, o, ec);
      break;
    }
    case CYPH_EXPR_PATCOMP: {
      /* [pattern WHERE pred | expr]: a correlated subquery over the matches;
      ** COUNT { } counts the matches, COLLECT { } lists a value of each */
      CypherStr from0 = t->from, where0 = t->where;
      int nVar0 = t->nVar, iBlock0 = t->iBlock, nBind0 = t->nBindNest;
      CypherStr q;
      char *zProj;
      CypherPattern **ap = &e->pPattern;
      int nPat = 1;
      t->nBindNest = 0;
      if( e->pSub ){
        char *zSub = subqueryExprSql(t, e, e->iOp);
        t->nBindNest = nBind0;
        if( e->iOp==2 ){
          cypherStrAppendf(o, "(SELECT count(*) FROM (%s))", zSub ? zSub : "SELECT 1 WHERE 0");
        }else{
          cypherStrAppendf(o, "json((SELECT json_group_array(cypher_jval(cypher_unpack(c0))) FROM (%s)))",
                           zSub ? zSub : "SELECT NULL AS c0 WHERE 0");
        }
        break;
      }
      if( e->iOp>=2 && e->pPattern==0 ){
        nPat = e->pList ? e->pList->nExpr : 0;
        ap = (CypherPattern**)cypherAlloc(t->p, sizeof(void*)*(nPat+1));
        if( ap==0 ) return;
        for(i=0; i<nPat; i++) ap[i] = e->pList->apExpr[i]->pPattern;
      }
      cypherStrInit(&t->from);
      cypherStrInit(&t->where);
      t->iBlock = -1;
      matchPatterns(t, ap, nPat, e->pRight);
      cypherStrInit(&q);
      if( e->iOp==2 ){
        cypherStrAppend(&q, "(SELECT count(*)", -1);
      }else{
        CypherExpr *pP = e->iOp==3 ? e->pLeft : e->pList->apExpr[0];
        zProj = exprSql(t, pP);
        if( needsJval(t, pP) ) zProj = tPrintf(t, "cypher_jval(%s)", zProj);
        cypherStrAppendf(&q, "json((SELECT json_group_array(%s%s)",
                         e->iOp==3 && e->iVal ? "DISTINCT " : "", zProj);
      }
      emitBlock(t, &q);
      cypherStrAppend(&q, e->iOp==2 ? ")" : "))", -1);
      cypherStrFree(&t->from);
      cypherStrFree(&t->where);
      t->from = from0;
      t->where = where0;
      t->nVar = nVar0;
      t->iBlock = iBlock0;
      t->nBindNest = nBind0;
      cypherStrAppend(o, strZ(&q), q.n);
      cypherStrFree(&q);
      break;
    }
    case CYPH_EXPR_LISTCOMP: {
      /* The variable is bound to each element in a subquery over the list. */
      const char *zJ = newAlias(t, "j");
      char *zL = exprSqlBindable(t, e->pLeft);
      int nVar0 = t->nVar;
      char *zPred = 0, *zProj;
      char *zElem = tPrintf(t, "cypher_elem(%s.type,%s.value)", zJ, zJ);
      checkLoopArith(t, e);
      scopeAdd(t, e->zStr, zElem, VK_VALUE);
      if( e->pRight ) zPred = predSql(t, e->pRight);
      if( e->pList && e->pList->nExpr ){
        CypherExpr *pP = e->pList->apExpr[0];
        zProj = exprSql(t, pP);
        if( needsJval(t, pP) ) zProj = tPrintf(t, "cypher_jval(%s)", zProj);
      }else{
        /* the element itself, kept as JSON (a NaN stays {"_nan":1}) */
        zProj = tPrintf(t, "cypher_jelem(%s.type,%s.value)", zJ, zJ);
      }
      t->nVar = nVar0;
      if( !bindOperand(t, e, zL, 0) ){
        cypherStrAppendf(o,
          "(CASE WHEN %s IS NULL THEN NULL ELSE (SELECT json_group_array(%s)"
          " FROM json_each(cypher_list(%s)) %s%s%s) END)",
          zL, zProj, zL, zJ, zPred ? " WHERE " : "", zPred ? zPred : "");
      }else{
        const char *zB = newAlias(t, "b");
        cypherStrAppendf(o,
          "(SELECT (SELECT json_group_array(%s) FROM json_each(cypher_list(cypher_unpack(%s.v))) %s%s%s)"
          " FROM (SELECT cypher_pack(%s) AS v LIMIT 1 OFFSET 0) %s WHERE %s.v IS NOT NULL)",
          zProj, zB, zJ, zPred ? " WHERE " : "", zPred ? zPred : "", zL, zB, zB);
      }
      break;
    }
    default:
      cypherParseError(t->p, "unsupported expression kind %d", e->eOp);
      cypherStrAppend(o, "NULL", 4);
  }
}

/* --------------------------------------------------------------- */
/* Patterns                                                         */
/* --------------------------------------------------------------- */

/* Parse an SQL single-quoted string starting at *pp, unescaping '' into
** zOut (capacity nOut). Advances *pp past the closing quote and returns 1
** on success. */
static int parseSqlQuoted(const char **pp, char *zOut, int nOut){
  const char *p = *pp;
  int n = 0;
  if( *p!='\'' ) return 0;
  p++;
  while( *p ){
    if( *p=='\'' ){
      if( p[1]=='\'' ){
        if( n+1<nOut ) zOut[n++] = '\'';
        p += 2;
        continue;
      }
      zOut[n] = 0;
      *pp = p + 1;
      return 1;
    }
    if( n+1<nOut ) zOut[n++] = *p;
    p++;
  }
  return 0;
}

/* Parse a property expression in an index DDL: either
** cypher_get(properties,'key') or "prop_key" / prop_key. */
static int parseIdxProp(const char **pp, char *zKey, int nKey, int *pbPropCol){
  const char *p = *pp;
  while( *p==' ' || *p=='\t' ) p++;
  if( sqlite3_strnicmp(p, "cypher_get(", 11)==0 ){
    p += 11;
    while( *p==' ' || *p=='\t' ) p++;
    if( sqlite3_strnicmp(p, "properties", 10)!=0 ) return 0;
    p += 10;
    while( *p==' ' || *p=='\t' ) p++;
    if( *p!=',' ) return 0;
    p++;
    while( *p==' ' || *p=='\t' ) p++;
    if( !parseSqlQuoted(&p, zKey, nKey) ) return 0;
    while( *p==' ' || *p=='\t' ) p++;
    if( *p!=')' ) return 0;
    *pp = p + 1;
    *pbPropCol = 0;
    return zKey[0]!=0;
  }
  if( *p=='"' ){
    int n = 0;
    p++;
    if( strncmp(p, "prop_", 5)!=0 ) return 0;
    p += 5;
    while( *p ){
      if( *p=='"' ){
        if( p[1]=='"' ){
          if( n+1<nKey ) zKey[n++] = '"';
          p += 2;
          continue;
        }
        zKey[n] = 0;
        *pp = p + 1;
        *pbPropCol = 1;
        return n>0;
      }
      if( n+1<nKey ) zKey[n++] = *p;
      p++;
    }
    return 0;
  }
  if( strncmp(p, "prop_", 5)==0 ){
    int n = 0;
    p += 5;
    while( isalnum((unsigned char)*p) || *p=='_' ){
      if( n+1<nKey ) zKey[n++] = *p;
      p++;
    }
    zKey[n] = 0;
    *pp = p;
    *pbPropCol = 1;
    return n>0;
  }
  return 0;
}

static void connAddIdx(CypherConn *pConn, int eKind, const char *zName,
                       const char *zScope, const char *zProp, int bPropCol, int bUnique){
  CypherIdx *aNew = (CypherIdx*)sqlite3_realloc(pConn->aIdx, (int)(sizeof(CypherIdx)*(pConn->nIdx+1)));
  CypherIdx *pIdx;
  if( aNew==0 ) return;
  pConn->aIdx = aNew;
  pIdx = &pConn->aIdx[pConn->nIdx];
  memset(pIdx, 0, sizeof(*pIdx));
  pIdx->eKind = eKind;
  pIdx->zName = sqlite3_mprintf("%s", zName);
  pIdx->zScope = zScope ? sqlite3_mprintf("%s", zScope) : 0;
  pIdx->zProp = sqlite3_mprintf("%s", zProp);
  pIdx->bPropCol = bPropCol;
  pIdx->bUnique = bUnique;
  if( pIdx->zName && pIdx->zProp && (zScope==0 || pIdx->zScope) ){
    pConn->nIdx++;
  }else{
    sqlite3_free(pIdx->zName);
    sqlite3_free(pIdx->zScope);
    sqlite3_free(pIdx->zProp);
  }
}

/* Parse one sqlite_schema index row for cypher_nodes or cypher_edges and
** record it in pConn->aIdx if it matches a recognised property or
** vertex-centric index shape. */
static void parseSchemaIndexRow(CypherConn *pConn, const char *zName,
                                const char *zTbl, const char *zSql){
  const char *p = zSql, *zOn = 0;
  int bUnique = 0, bPropCol = 0, depth;
  char zProp[256], zScope[256];
  if( zName==0 || zTbl==0 || zSql==0 ) return;
  while( *p==' ' || *p=='\t' ) p++;
  if( sqlite3_strnicmp(p, "CREATE", 6)!=0 ) return;
  p += 6;
  while( *p==' ' || *p=='\t' ) p++;
  if( sqlite3_strnicmp(p, "UNIQUE", 6)==0 && isspace((unsigned char)p[6]) ){
    bUnique = 1;
    p += 6;
  }
  /* Find " ON " outside quotes. */
  while( *p ){
    if( *p=='"' || *p=='\'' ){
      char q = *p++;
      while( *p && *p!=q ){
        if( *p==q && p[1]==q ) p += 2; else p++;
      }
      if( *p ) p++;
      continue;
    }
    if( isspace((unsigned char)p[0]) && sqlite3_strnicmp(p+1, "ON", 2)==0
     && isspace((unsigned char)p[3]) ){
      zOn = p + 4;
      break;
    }
    p++;
  }
  if( zOn==0 ) return;
  p = zOn;
  while( *p==' ' || *p=='\t' ) p++;
  if( *p=='"' ){ p++; while( *p && *p!='"' ) p++; if( *p ) p++; }
  else{ while( isalnum((unsigned char)*p) || *p=='_' ) p++; }
  while( *p==' ' || *p=='\t' ) p++;
  if( *p!='(' ) return;
  p++;
  if( strcmp(zTbl, "cypher_nodes")==0 ){
    if( !parseIdxProp(&p, zProp, sizeof(zProp), &bPropCol) ) return;
    /* Advance to the closing ')' of the index column list. */
    depth = 1;
    while( *p && depth>0 ){
      if( *p=='\'' || *p=='"' ){
        char q = *p++;
        while( *p ){
          if( *p==q ){ if( p[1]==q ){ p += 2; continue; } p++; break; }
          p++;
        }
        continue;
      }
      if( *p=='(' ) depth++;
      else if( *p==')' ) depth--;
      p++;
    }
    if( depth!=0 ) return;
    while( *p==' ' || *p=='\t' || *p=='\r' || *p=='\n' ) p++;
    if( *p==0 ){
      connAddIdx(pConn, CYPHER_IDX_NODE_GLOBAL, zName, 0, zProp, bPropCol, bUnique);
    }else if( sqlite3_strnicmp(p, "WHERE", 5)==0 && isspace((unsigned char)p[5]) ){
      p += 6;
      while( *p==' ' || *p=='\t' ) p++;
      if( sqlite3_strnicmp(p, "cypher_has_label(", 17)==0 ){
        p += 17;
        while( *p==' ' || *p=='\t' ) p++;
        if( sqlite3_strnicmp(p, "labels", 6)==0 ){
          p += 6;
          while( *p==' ' || *p=='\t' ) p++;
          if( *p==',' ){
            p++;
            while( *p==' ' || *p=='\t' ) p++;
            if( parseSqlQuoted(&p, zScope, sizeof(zScope)) ){
              while( *p==' ' || *p=='\t' ) p++;
              if( *p==')' ){
                p++;
                while( *p==' ' || *p=='\t' || *p=='\r' || *p=='\n' ) p++;
                if( *p==0 ){
                  connAddIdx(pConn, CYPHER_IDX_NODE_PARTIAL, zName, zScope, zProp, bPropCol, bUnique);
                }
              }
            }
          }
        }
      }
    }
  }else if( strcmp(zTbl, "cypher_edges")==0 ){
    int eKind = 0;
    while( *p==' ' || *p=='\t' ) p++;
    if( sqlite3_strnicmp(p, "src", 3)==0 && (p[3]==',' || isspace((unsigned char)p[3])) ){
      eKind = CYPHER_IDX_EDGE_VC_OUT;
      p += 3;
    }else if( sqlite3_strnicmp(p, "dst", 3)==0 && (p[3]==',' || isspace((unsigned char)p[3])) ){
      eKind = CYPHER_IDX_EDGE_VC_IN;
      p += 3;
    }else{
      return;
    }
    while( *p==' ' || *p=='\t' ) p++;
    if( *p!=',' ) return;
    p++;
    while( *p==' ' || *p=='\t' ) p++;
    if( sqlite3_strnicmp(p, "cypher_orderkey(", 16)!=0 ) return;
    p += 16;
    if( !parseIdxProp(&p, zProp, sizeof(zProp), &bPropCol) ) return;
    while( *p==' ' || *p=='\t' ) p++;
    if( *p!=')' ) return;
    p++;
    depth = 1;
    while( *p && depth>0 ){
      if( *p=='\'' || *p=='"' ){
        char q = *p++;
        while( *p ){
          if( *p==q ){ if( p[1]==q ){ p += 2; continue; } p++; break; }
          p++;
        }
        continue;
      }
      if( *p=='(' ) depth++;
      else if( *p==')' ) depth--;
      p++;
    }
    if( depth!=0 ) return;
    while( *p==' ' || *p=='\t' || *p=='\r' || *p=='\n' ) p++;
    if( sqlite3_strnicmp(p, "WHERE", 5)==0 && isspace((unsigned char)p[5]) ){
      p += 6;
      while( *p==' ' || *p=='\t' ) p++;
      if( sqlite3_strnicmp(p, "type", 4)==0 ){
        p += 4;
        while( *p==' ' || *p=='\t' ) p++;
        if( *p=='=' ){
          p++;
          while( *p==' ' || *p=='\t' ) p++;
          if( parseSqlQuoted(&p, zScope, sizeof(zScope)) ){
            while( *p==' ' || *p=='\t' || *p=='\r' || *p=='\n' ) p++;
            if( *p==0 ){
              connAddIdx(pConn, eKind, zName, zScope, zProp, bPropCol, bUnique);
            }
          }
        }
      }
    }
  }
}

/*
** Refresh per-connection cached schema metadata (generated prop_<key>
** columns and user-defined property / vertex-centric indexes) whenever
** PRAGMA main.schema_version changes.
*/
static CypherConn *ensureSchemaCache(Translator *t){
  CypherConn *pConn = cypherConnGet(t->p->db);
  sqlite3 *db = t->p->db;
  if( pConn==0 ) return 0;
  if( !t->bSchemaChecked || pConn->zPropCols==0 ){
    sqlite3_stmt *pStmt = 0;
    int iCookie = -1;
    if( sqlite3_prepare_v2(db, "PRAGMA main.schema_version", -1, &pStmt, 0)==SQLITE_OK
     && sqlite3_step(pStmt)==SQLITE_ROW ){
      iCookie = sqlite3_column_int(pStmt, 0);
    }
    sqlite3_finalize(pStmt);
    if( iCookie!=pConn->iSchemaCookie || pConn->zPropCols==0 ){
      sqlite3_str *s = sqlite3_str_new(0);
      sqlite3_str_appendchar(s, 1, ',');
      if( sqlite3_prepare_v2(db,
            "SELECT 'n:'||substr(name,6) FROM pragma_table_xinfo('cypher_nodes')"
            " WHERE name GLOB 'prop_*' AND hidden IN (2,3)"
            " UNION ALL SELECT 'r:'||substr(name,6) FROM pragma_table_xinfo('cypher_edges')"
            " WHERE name GLOB 'prop_*' AND hidden IN (2,3)", -1, &pStmt, 0)==SQLITE_OK ){
        while( sqlite3_step(pStmt)==SQLITE_ROW ){
          sqlite3_str_appendf(s, "%s,", (const char*)sqlite3_column_text(pStmt, 0));
        }
      }
      sqlite3_finalize(pStmt);
      sqlite3_free(pConn->zPropCols);
      pConn->zPropCols = sqlite3_str_finish(s);

      cypherConnClearIdx(pConn);
      if( sqlite3_prepare_v2(db,
            "SELECT name, tbl_name, sql FROM main.sqlite_schema"
            " WHERE type='index' AND tbl_name IN ('cypher_nodes','cypher_edges')"
            " AND sql IS NOT NULL", -1, &pStmt, 0)==SQLITE_OK ){
        while( sqlite3_step(pStmt)==SQLITE_ROW ){
          parseSchemaIndexRow(pConn,
              (const char*)sqlite3_column_text(pStmt, 0),
              (const char*)sqlite3_column_text(pStmt, 1),
              (const char*)sqlite3_column_text(pStmt, 2));
        }
      }
      sqlite3_finalize(pStmt);
      pConn->iSchemaCookie = iCookie;
    }
    t->bSchemaChecked = 1;
  }
  return pConn;
}

/*
** Does cypher_nodes (bRel==0) or cypher_edges (bRel==1) have a generated
** column prop_<zKey> for the property? (CREATE PROPERTY COLUMN makes them.)
** The list is reread whenever the schema changes.
*/
static int hasPropColumn(Translator *t, int bRel, const char *zKey){
  CypherConn *pConn = ensureSchemaCache(t);
  char *zWant;
  int bFound;
  if( pConn==0 || pConn->zPropCols==0 || pConn->zPropCols[1]==0 ) return 0;
  zWant = sqlite3_mprintf(",%c:%s,", bRel ? 'r' : 'n', zKey);
  bFound = zWant && strstr(pConn->zPropCols, zWant)!=0;
  sqlite3_free(zWant);
  return bFound;
}

/* Find the best declared node index matching property zProp on pattern n.
** Prefers a label-scoped partial index matching one of n->azLabels, then
** falls back to a global node index on zProp. */
static CypherIdx *findNodeIndex(Translator *t, CypherNodePat *n, const char *zProp){
  CypherConn *pConn = ensureSchemaCache(t);
  CypherIdx *pGlobal = 0;
  int i, j;
  if( pConn==0 || zProp==0 ) return 0;
  for(i=0; i<pConn->nIdx; i++){
    CypherIdx *pIdx = &pConn->aIdx[i];
    if( strcmp(pIdx->zProp, zProp)!=0 ) continue;
    if( pIdx->eKind==CYPHER_IDX_NODE_PARTIAL && n ){
      for(j=0; j<n->nLabel; j++){
        if( strcmp(pIdx->zScope, n->azLabels[j])==0 ) return pIdx;
      }
    }else if( pIdx->eKind==CYPHER_IDX_NODE_GLOBAL && pGlobal==0 ){
      pGlobal = pIdx;
    }
  }
  return pGlobal;
}

/* Find a directed vertex-centric edge index for (eDir, zType, zProp). */
static const char *findEdgeVcIndex(Translator *t, int eDir, const char *zType, const char *zProp){
  CypherConn *pConn = ensureSchemaCache(t);
  int i, wantKind;
  if( pConn==0 || zType==0 || zProp==0 || eDir==0 ) return 0;
  wantKind = eDir>0 ? CYPHER_IDX_EDGE_VC_OUT : CYPHER_IDX_EDGE_VC_IN;
  for(i=0; i<pConn->nIdx; i++){
    CypherIdx *pIdx = &pConn->aIdx[i];
    if( pIdx->eKind==wantKind && strcmp(pIdx->zScope, zType)==0
     && strcmp(pIdx->zProp, zProp)==0 ){
      return pIdx->zName;
    }
  }
  return 0;
}

/* Walk top-level AND terms of e looking for indexable predicates on node
** pattern n (n.prop <cmp> lit/param, n.prop IN [lits], or id(n) = lit/param).
** Sets *pzPartial if a label-scoped partial index matches and *pbIndexed if
** any property index or primary-key lookup applies. */
static void scanNodeWhereIndexes(Translator *t, CypherNodePat *n, CypherExpr *e,
                                 const char **pzPartial, int *pbIndexed){
  if( e==0 || n->zVar==0 ) return;
  if( e->eOp==CYPH_EXPR_AND ){
    scanNodeWhereIndexes(t, n, e->pLeft, pzPartial, pbIndexed);
    scanNodeWhereIndexes(t, n, e->pRight, pzPartial, pbIndexed);
    return;
  }
  if( e->eOp==CYPH_EXPR_BINOP
   && (e->iOp=='=' || e->iOp=='<' || e->iOp=='>' || e->iOp==2 || e->iOp==3) ){
    CypherExpr *pL = e->pLeft, *pR = e->pRight;
    int kl = scalarLitKind(pL), kr = scalarLitKind(pR);
    CypherExpr *pTarget = kr ? pL : (kl ? pR : 0);
    int kLit = kr ? kr : kl;
    if( pTarget && (e->iOp=='=' || kLit=='n' || kLit=='s') ){
      if( pTarget->eOp==CYPH_EXPR_PROP && pTarget->pLeft
       && pTarget->pLeft->eOp==CYPH_EXPR_VAR
       && strcmp(pTarget->pLeft->zStr, n->zVar)==0 ){
        CypherIdx *pIdx = findNodeIndex(t, n, pTarget->zStr);
        if( pIdx ){
          *pbIndexed = 1;
          if( pIdx->eKind==CYPHER_IDX_NODE_PARTIAL && *pzPartial==0 ){
            *pzPartial = pIdx->zScope;
          }
        }
      }else if( e->iOp=='=' && pTarget->eOp==CYPH_EXPR_FUNC && nArg(pTarget)==1
             && sqlite3_stricmp(pTarget->zStr, "id")==0
             && arg(pTarget,0)->eOp==CYPH_EXPR_VAR
             && strcmp(arg(pTarget,0)->zStr, n->zVar)==0 ){
        *pbIndexed = 1;
      }
    }
    return;
  }
  if( e->eOp==CYPH_EXPR_IN && e->pLeft && e->pLeft->eOp==CYPH_EXPR_PROP
   && e->pLeft->pLeft && e->pLeft->pLeft->eOp==CYPH_EXPR_VAR
   && strcmp(e->pLeft->pLeft->zStr, n->zVar)==0 ){
    CypherExpr *pList = e->pRight;
    int bLits = pList && pList->eOp==CYPH_EXPR_LIST && pList->pList && pList->pList->nExpr>0;
    int i, bNum = 0, bStr = 0;
    for(i=0; bLits && i<pList->pList->nExpr; i++){
      int k = scalarLitKind(pList->pList->apExpr[i]);
      if( k=='n' ) bNum = 1; else if( k=='s' ) bStr = 1; else bLits = 0;
    }
    if( bLits && !(bNum && bStr) ){
      CypherIdx *pIdx = findNodeIndex(t, n, e->pLeft->zStr);
      if( pIdx ){
        *pbIndexed = 1;
        if( pIdx->eKind==CYPHER_IDX_NODE_PARTIAL && *pzPartial==0 ){
          *pzPartial = pIdx->zScope;
        }
      }
    }
  }
}

/* Determine whether node pattern n (with optional pSeedWhere) can be driven
** by a selective property index or primary-key lookup instead of scanning
** cypher_node_labels. */
static void nodeIndexPlan(Translator *t, CypherNodePat *n, CypherExpr *pWhere,
                          const char **pzPartial, int *pbIndexed){
  int i;
  *pzPartial = 0;
  *pbIndexed = 0;
  if( n==0 ) return;
  if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
    for(i=0; i<n->pProps->pList->nExpr; i++){
      if( scalarLitKind(n->pProps->pList->apExpr[i]) ){
        CypherIdx *pIdx = findNodeIndex(t, n, n->pProps->azKeys[i]);
        if( pIdx ){
          *pbIndexed = 1;
          if( pIdx->eKind==CYPHER_IDX_NODE_PARTIAL && *pzPartial==0 ){
            *pzPartial = pIdx->zScope;
          }
        }
      }
    }
  }
  if( pWhere && n->zVar ){
    scanNodeWhereIndexes(t, n, pWhere, pzPartial, pbIndexed);
  }
}

/*
** Condition: property zKey of the JSON properties zProps (alias.properties
** or properties) equals pV. Compared with a literal or parameter, a
** generated column for the property is used if there is one.
*/
static char *propCond(Translator *t, int bRel, const char *zProps, const char *zKey, CypherExpr *pV){
  char *v = exprSql(t, pV);
  int k = scalarLitKind(pV);
  if( k ){
    /* a string equals only a string, not a boolean or a temporal with the
    ** same text; the check reads the property, as a column read from an
    ** index has lost the value's type */
    char *zEq;
    if( hasPropColumn(t, bRel, zKey) ){
      int n = (int)strlen(zProps) - 10;   /* strip "properties" */
      zEq = tPrintf(t, "%.*s\"prop_%w\" = %s", n, zProps, zKey, v);
    }else{
      zEq = tPrintf(t, "cypher_get(%s,'%q') = %s", zProps, zKey, v);
    }
    if( k!='s' ) return zEq;
    return tPrintf(t, "(%s AND cypher_isstr(cypher_get(%s,'%q')))", zEq, zProps, zKey);
  }
  return tPrintf(t, "cypher_eq(cypher_get(%s,'%q'),%s)", zProps, zKey, v);
}

/* A parameter as a pattern's properties, (n $props), is only allowed in
** CREATE. Returns "1" after setting the error. */
static char *paramPropsError(Translator *t, const char *zProps, CypherExpr *pMap){
  (void)zProps; (void)pMap;
  cypherParseError(t->p, "SyntaxError: InvalidParameterUse: Parameter maps cannot be used in"
      " MATCH patterns (use a literal map instead, e.g. {id: $user.id})");
  return "1";
}

static void emitTypeList(CypherStr *o, CypherRelPat *rel){
  int i;
  cypherStrAppend(o, "(", 1);
  for(i=0; i<rel->nType; i++){
    if( i ) cypherStrAppend(o, ",", 1);
    cypherStrAppendQuoted(o, rel->azTypes[i], -1);
  }
  cypherStrAppend(o, ")", 1);
}

/* SQL condition for a label expression over the JSON label array zLabels. */
static void labelExprSql(Translator *t, CypherStr *o, const char *zLabels, CypherExpr *e){
  if( e==0 ){ cypherStrAppend(o, "1", 1); return; }
  switch( e->eOp ){
    case CYPH_EXPR_LABEL_TEST:
      cypherStrAppendf(o, "cypher_has_label(%s,", zLabels);
      cypherStrAppendQuoted(o, e->zStr, -1);
      cypherStrAppend(o, ")", 1);
      return;
    case CYPH_EXPR_STAR:
      cypherStrAppendf(o, "(json_array_length(%s)>0)", zLabels);
      return;
    case CYPH_EXPR_NOT:
      cypherStrAppend(o, "(NOT ", 5);
      labelExprSql(t, o, zLabels, e->pLeft);
      cypherStrAppend(o, ")", 1);
      return;
    case CYPH_EXPR_AND: case CYPH_EXPR_OR:
      cypherStrAppend(o, "(", 1);
      labelExprSql(t, o, zLabels, e->pLeft);
      cypherStrAppend(o, e->eOp==CYPH_EXPR_AND ? " AND " : " OR ", -1);
      labelExprSql(t, o, zLabels, e->pRight);
      cypherStrAppend(o, ")", 1);
      return;
  }
  cypherParseError(t->p, "invalid label expression");
}

/* SQL condition: the node zAlias has label zLabel. Through the label
** table, an index lookup, when the database has one. */
static char *labelCond(Translator *t, const char *zAlias, const char *zLabel){
  CypherConn *pConn = cypherConnGet(t->p->db);
  if( pConn && pConn->bLabelTable ){
    return tPrintf(t, "%s.id IN (SELECT node_id FROM cypher_node_labels WHERE label='%q')",
                   zAlias, zLabel);
  }
  return tPrintf(t, "cypher_has_label(%s.labels,'%q')", zAlias, zLabel);
}

/* Conditions on alias for the labels and property map of a node pattern.
** When bById is set or a selective property index / primary-key lookup
** applies, labels are tested inline with cypher_has_label() so SQLite
** seeks the partial/property index directly with zero label-table reads
** and without introducing extra join loops. */
static void nodeConds(Translator *t, const char *zAlias, CypherNodePat *n, int bById){
  const char *zPartial = 0;
  int bIndexed = 0;
  int i;
  if( !bById ){
    nodeIndexPlan(t, n, t->pSeedWhere, &zPartial, &bIndexed);
  }
  for(i=0; i<n->nLabel; i++){
    if( bById || bIndexed || (zPartial && strcmp(n->azLabels[i], zPartial)==0) ){
      blkWhere(t, tPrintf(t, "cypher_has_label(%s.labels,'%q')", zAlias, n->azLabels[i]));
    }else{
      blkWhere(t, labelCond(t, zAlias, n->azLabels[i]));
    }
  }
  if( n->pLabelExpr ){
    CypherStr s;
    cypherStrInit(&s);
    labelExprSql(t, &s, tPrintf(t, "%s.labels", zAlias), n->pLabelExpr);
    blkWhere(t, strTake(t, &s));
  }
  if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
    for(i=0; i<n->pProps->pList->nExpr; i++){
      blkWhere(t, propCond(t, 0, tPrintf(t, "%s.properties", zAlias), n->pProps->azKeys[i],
                           n->pProps->pList->apExpr[i]));
    }
  }else if( n->pProps ){
    blkWhere(t, paramPropsError(t, tPrintf(t, "%s.properties", zAlias), n->pProps));
  }
}

/* Does e refer to a variable (or hold a pattern, which may)? */
static int exprUsesVar(CypherExpr *e){
  int i;
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_VAR || e->pPattern ) return 1;
  if( exprUsesVar(e->pLeft) || exprUsesVar(e->pRight) ) return 1;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( exprUsesVar(e->pList->apExpr[i]) ) return 1;
  }
  return 0;
}

/*
** A node pattern such as (n:L {k: row.k}), whose property value changes
** from row to row, was matched by comparing every row with every candidate
** node, in time proportional to their product: UNWIND ... MERGE and
** UNWIND ... MATCH were quadratic. keyedNodes() returns a subquery that
** lists the candidates (the nodes with the pattern's labels and literal
** properties) with cypher_eqkey() of the first property whose value uses a
** variable, and sets *pzVal to the SQL of that value. The caller joins it
** as "... CROSS JOIN (subquery) k CROSS JOIN cypher_nodes n" with
** "n.id = k.id AND k.k = cypher_eqkey(value)": SQLite materializes the
** subquery once and looks each row's key up in an automatic index, and the
** CROSS JOINs keep that order (left to itself, SQLite may scan the rows for
** each candidate instead). cypher_eqkey() is equal for any two values that
** Cypher calls equal and the pattern's own conditions still apply, so the
** result is the same. Returns 0 if no property value uses a variable.
*/
static char *keyedNodes(Translator *t, CypherNodePat *n, char **pzVal){
  CypherExpr *pm = n->pProps;
  CypherStr o;
  const char *zQ;
  int i, iKey = -1;
  if( pm==0 || pm->eOp!=CYPH_EXPR_MAP ) return 0;
  for(i=0; i<pm->pList->nExpr && iKey<0; i++){
    if( exprUsesVar(pm->pList->apExpr[i]) ) iKey = i;
  }
  if( iKey<0 ) return 0;
  zQ = newAlias(t, "q");
  cypherStrInit(&o);
  cypherStrAppendf(&o, "(SELECT %s.id AS id, cypher_eqkey(cypher_get(%s.properties,'%q')) AS k"
                       " FROM cypher_nodes %s WHERE 1", zQ, zQ, pm->azKeys[iKey], zQ);
  for(i=0; i<n->nLabel; i++){
    cypherStrAppendf(&o, " AND %s", labelCond(t, zQ, n->azLabels[i]));
  }
  for(i=0; i<pm->pList->nExpr; i++){
    if( scalarLitKind(pm->pList->apExpr[i]) ){
      cypherStrAppendf(&o, " AND %s", propCond(t, 0, tPrintf(t, "%s.properties", zQ),
                                               pm->azKeys[i], pm->pList->apExpr[i]));
    }
  }
  /* LIMIT keeps SQLite from flattening the subquery into the join. */
  cypherStrAppend(&o, " LIMIT -1)", -1);
  *pzVal = exprSql(t, pm->pList->apExpr[iKey]);
  return strTake(t, &o);
}

/*
** Persistent-index batch lookup for a lone node pattern (n:L {k: expr})
** where expr uses a runtime variable (e.g. UNWIND $ids AS x MATCH/MERGE)
** and a declared property index exists on k.
**
** For scalar lookup values (STRING, BOOL, NUM: typerank >= 7), SQLite's
** B-tree = on the persistent index is an exact superset of Cypher's =, so
** each input row does one O(log N) index seek instead of scanning all
** candidates into an automatic temporary index. For compound or temporal
** values (LIST, MAP, TEMPORAL: typerank <= 6, where [1] = [1.0] or
** equivalent timezone instants differ as raw text), a lazy CASE branch
** falls back to exact cypher_eq() over the label candidates. NULL skips
** both branches.
**
** If bExistsOnly is 0 (MATCH), returns a scalar subquery yielding a JSON
** array of matching node ids suitable for CROSS JOIN json_each(...).
** If bExistsOnly is 1 (MERGE NOT EXISTS), returns a boolean subquery
** condition "EXISTS (SELECT 1 FROM ... WHERE ...)" including all pattern
** properties. Returns 0 if no variable-valued property has a declared index.
*/
static char *indexedBatchLookup(Translator *t, CypherNodePat *n, int bExistsOnly){
  CypherExpr *pm = n->pProps;
  CypherIdx *pIdx = 0;
  int i, iKey = -1;
  const char *zV, *zQ;
  char *zVal, *zCol;
  CypherStr o;
  if( pm==0 || pm->eOp!=CYPH_EXPR_MAP ) return 0;
  for(i=0; i<pm->pList->nExpr; i++){
    if( exprUsesVar(pm->pList->apExpr[i]) ){
      CypherIdx *pCand = findNodeIndex(t, n, pm->azKeys[i]);
      if( pCand ){
        pIdx = pCand;
        iKey = i;
        if( pCand->eKind==CYPHER_IDX_NODE_PARTIAL ) break;
      }
    }
  }
  if( pIdx==0 || iKey<0 ) return 0;
  zVal = exprSql(t, pm->pList->apExpr[iKey]);
  zV = newAlias(t, "v");
  zQ = newAlias(t, "q");
  zCol = pIdx->bPropCol
       ? tPrintf(t, "%s.\"prop_%w\"", zQ, pm->azKeys[iKey])
       : tPrintf(t, "cypher_get(%s.properties,'%q')", zQ, pm->azKeys[iKey]);
  strInit(t, &o);
  if( bExistsOnly ){
    cypherStrAppendf(&o,
      "SELECT 1 FROM (SELECT cypher_pack(%s) AS p LIMIT 1 OFFSET 0) %s WHERE CASE"
      " WHEN cypher_typerank(cypher_unpack(%s.p))>=7 THEN EXISTS (SELECT 1 FROM cypher_nodes %s WHERE %s = cypher_unpack(%s.p)",
      zVal, zV, zV, zQ, zCol, zV);
  }else{
    cypherStrAppendf(&o,
      "(SELECT CASE"
      " WHEN cypher_typerank(cypher_unpack(%s.p))>=7 THEN (SELECT json_group_array(%s.id) FROM cypher_nodes %s WHERE %s = cypher_unpack(%s.p)",
      zV, zQ, zQ, zCol, zV);
  }
  for(i=0; i<n->nLabel; i++){
    cypherStrAppendf(&o, " AND cypher_has_label(%s.labels,'%q')", zQ, n->azLabels[i]);
  }
  if( bExistsOnly ){
    cypherStrAppendf(&o, " AND cypher_eq(cypher_get(%s.properties,'%q'),cypher_unpack(%s.p))",
                     zQ, pm->azKeys[iKey], zV);
    for(i=0; i<pm->pList->nExpr; i++){
      if( i==iKey ) continue;
      cypherStrAppendf(&o, " AND %s", propCond(t, 0, tPrintf(t, "%s.properties", zQ),
                                               pm->azKeys[i], pm->pList->apExpr[i]));
    }
  }else{
    for(i=0; i<pm->pList->nExpr; i++){
      if( scalarLitKind(pm->pList->apExpr[i]) ){
        cypherStrAppendf(&o, " AND %s", propCond(t, 0, tPrintf(t, "%s.properties", zQ),
                                                 pm->azKeys[i], pm->pList->apExpr[i]));
      }
    }
  }
  if( bExistsOnly ){
    cypherStrAppendf(&o,
      ") WHEN cypher_typerank(cypher_unpack(%s.p))<=6 THEN EXISTS (SELECT 1 FROM cypher_nodes %s WHERE 1",
      zV, zQ);
  }else{
    cypherStrAppendf(&o,
      ") WHEN cypher_typerank(cypher_unpack(%s.p))<=6 THEN (SELECT json_group_array(%s.id) FROM cypher_nodes %s WHERE 1",
      zV, zQ, zQ);
  }
  for(i=0; i<n->nLabel; i++){
    cypherStrAppendf(&o, " AND %s", labelCond(t, zQ, n->azLabels[i]));
  }
  cypherStrAppendf(&o, " AND cypher_eq(cypher_get(%s.properties,'%q'),cypher_unpack(%s.p))",
                   zQ, pm->azKeys[iKey], zV);
  if( bExistsOnly ){
    for(i=0; i<pm->pList->nExpr; i++){
      if( i==iKey ) continue;
      cypherStrAppendf(&o, " AND %s", propCond(t, 0, tPrintf(t, "%s.properties", zQ),
                                               pm->azKeys[i], pm->pList->apExpr[i]));
    }
    cypherStrAppend(&o, ") ELSE 0 END", -1);
  }else{
    for(i=0; i<pm->pList->nExpr; i++){
      if( scalarLitKind(pm->pList->apExpr[i]) ){
        cypherStrAppendf(&o, " AND %s", propCond(t, 0, tPrintf(t, "%s.properties", zQ),
                                                 pm->azKeys[i], pm->pList->apExpr[i]));
      }
    }
    cypherStrAppendf(&o, ") ELSE '[]' END FROM (SELECT cypher_pack(%s) AS p LIMIT 1 OFFSET 0) %s)",
                     zVal, zV);
  }
  return strTake(t, &o);
}

/* The alias of the node of a pattern element, joining it if it is new. */
static const char *matchNode(Translator *t, CypherNodePat *n, int bAlone){
  Var *v = n->zVar ? scopeFind(t, n->zVar) : 0;
  const char *zAlias;
  int bById = 0;
  if( v && v->eKind==VK_VALUE && !v->bNotNode ){
    /* A value that may hold a node (from UNWIND, a list, a map): match the
    ** stored node it refers to. */
    CypherExpr ve;
    char *zv;
    memset(&ve, 0, sizeof(ve));
    ve.eOp = CYPH_EXPR_VAR;
    ve.zStr = n->zVar;
    zv = exprSql(t, &ve);
    zAlias = newAlias(t, "n");
    blkJoin(t, tPrintf(t, "cypher_nodes %s", zAlias));
    blkWhere(t, tPrintf(t, "%s.id = (CASE WHEN json_valid(%s) AND json_type(%s,'$._labels')"
                           " IS NOT NULL THEN json_extract(%s,'$._id') END)", zAlias, zv, zv, zv));
    nodeConds(t, zAlias, n, 1);
    return zAlias;
  }
  if( v ){
    if( v->eKind!=VK_NODE ){
      cypherParseError(t->p, "Variable `%s` already declared as a %s",
          n->zVar, v->eKind==VK_REL ? "relationship" : "value");
      return "NULL";
    }
    zAlias = v->zAlias;
    bById = 1;
    if( bAlone ) blkWhere(t, tPrintf(t, "%s.id IS NOT NULL", zAlias));
  }else{
    char *zVal = 0, *zBatch = 0, *zKeyed = 0;
    zAlias = newAlias(t, "n");
    scopeAdd(t, n->zVar, zAlias, VK_NODE);
    /* A lone node, the whole pattern: prefer a declared persistent property
    ** index when available (O(log N) per row); otherwise fall back to an
    ** automatic temporary index over the candidates (see keyedNodes). */
    zBatch = bAlone ? indexedBatchLookup(t, n, 0) : 0;
    if( zBatch ){
      const char *zK = newAlias(t, "k");
      blkCrossJoin(t, tPrintf(t, "json_each(%s) %s", zBatch, zK));
      blkCrossJoin(t, tPrintf(t, "cypher_nodes %s", zAlias));
      blkWhere(t, tPrintf(t, "%s.id = %s.value", zAlias, zK));
      bById = 1;
    }else{
      zKeyed = bAlone ? keyedNodes(t, n, &zVal) : 0;
      if( zKeyed ){
        const char *zK = newAlias(t, "k");
        blkCrossJoin(t, tPrintf(t, "%s %s", zKeyed, zK));
        blkCrossJoin(t, tPrintf(t, "cypher_nodes %s", zAlias));
        blkWhere(t, tPrintf(t, "%s.id = %s.id", zAlias, zK));
        blkWhere(t, tPrintf(t, "%s.k = cypher_eqkey(%s)", zK, zVal));
        bById = 1;
      }else{
        blkJoin(t, tPrintf(t, "cypher_nodes %s", zAlias));
      }
    }
  }
  nodeConds(t, zAlias, n, bById);
  return zAlias;
}

/* A variable-length relationship: a recursive walk over cypher_edges
** that never uses the same relationship twice in one path. */
/* Add to s the conditions "var.key = literal" and "var:Label" among the
** top-level AND terms of e. */
static void seedFromWhere(Translator *t, CypherExpr *e, const char *zVar,
                          const char *zCol, CypherStr *pNode, CypherStr *pOut){
  if( e==0 || zVar==0 ) return;
  if( e->eOp==CYPH_EXPR_AND ){
    seedFromWhere(t, e->pLeft, zVar, zCol, pNode, pOut);
    seedFromWhere(t, e->pRight, zVar, zCol, pNode, pOut);
    return;
  }
  if( e->eOp==CYPH_EXPR_BINOP && e->iOp=='=' ){
    CypherExpr *pProp = e->pLeft, *pVal = e->pRight;
    if( pProp->eOp!=CYPH_EXPR_PROP ){ pProp = e->pRight; pVal = e->pLeft; }
    if( pProp->eOp==CYPH_EXPR_PROP && pProp->pLeft && pProp->pLeft->eOp==CYPH_EXPR_VAR
     && strcmp(pProp->pLeft->zStr, zVar)==0 && scalarLitKind(pVal) ){
      cypherStrAppendf(pNode, " AND %s", propCond(t, 0, "properties", pProp->zStr, pVal));
    }
    return;
  }
  (void)zCol; (void)pOut;
}

/*
** Conditions that the node a walk starts from must meet, on its id column
** zCol, so that the walk only starts where it can match: the labels and
** literal properties of the start node's pattern, "n.key = literal" terms of
** the MATCH's WHERE, and, for a variable already bound to stored rows, the
** ids stored. Returns "" if there are none.
*/
static char *seedCond(Translator *t, CypherNodePat *n, Var *vBound, const char *zCol){
  CypherStr out, node;
  int i;
  cypherStrInit(&out);
  cypherStrInit(&node);
  if( vBound ){
    if( t->bWrite && vBound->iSlot>=0 && vBound->zLazy ){
      cypherStrAppendf(&out, " AND %s IN (SELECT c%d FROM temp.cypher_rows)", zCol, vBound->iSlot);
    }
  }else{
    const char *zPartial = 0;
    int bIndexed = 0;
    nodeIndexPlan(t, n, t->pSeedWhere, &zPartial, &bIndexed);
    for(i=0; i<n->nLabel; i++){
      CypherConn *pConn = cypherConnGet(t->p->db);
      if( zPartial && strcmp(n->azLabels[i], zPartial)==0 ){
        cypherStrAppendf(&node, " AND cypher_has_label(labels,'%q')", n->azLabels[i]);
      }else if( bIndexed ){
        cypherStrAppendf(&node, " AND cypher_has_label(labels,'%q')", n->azLabels[i]);
      }else if( pConn && pConn->bLabelTable ){
        cypherStrAppendf(&out, " AND %s IN (SELECT node_id FROM cypher_node_labels WHERE label='%q')",
                         zCol, n->azLabels[i]);
      }else{
        cypherStrAppendf(&node, " AND cypher_has_label(labels,'%q')", n->azLabels[i]);
      }
    }
    if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
      for(i=0; i<n->pProps->pList->nExpr; i++){
        CypherExpr *v = n->pProps->pList->apExpr[i];
        if( scalarLitKind(v) ){
          cypherStrAppendf(&node, " AND %s", propCond(t, 0, "properties", n->pProps->azKeys[i], v));
        }
      }
    }
    if( n->zVar && t->pSeedWhere ){
      CypherStr lab;
      cypherStrInit(&lab);
      seedFromWhere(t, t->pSeedWhere, n->zVar, zCol, &node, &lab);
      cypherStrFree(&lab);   /* label tests in WHERE: the pattern's labels suffice */
    }
  }
  if( node.n ){
    cypherStrAppendf(&out, " AND %s IN (SELECT id FROM cypher_nodes WHERE 1%s)", zCol, strZ(&node));
  }
  cypherStrFree(&node);
  return strTake(t, &out);
}

static const char *matchVarLength(Translator *t, CypherRelPat *rel,
                           const char *zPrev, const char *zNext,
                           CypherNodePat *pPrevPat, Var *vPrevBound,
                           CypherNodePat *pNextPat, Var *vNextBound, int eShortest,
                           int iVar0){
  /* The extra orientation of an undirected edge adds no new path for a loop. */
  static const char *const azDirFilter[] = {"", " AND e.src<>e.dst"};
  Var *pRelList = 0;
  const char *zW = newAlias(t, "w");
  if( eShortest && rel->pProps==0 && rel->iMin<=1 ){
    /* Native C bidirectional / single-source BFS via cypher_bfs(). */
    CypherStr types;
    int i;
    cypherStrInit(&types);
    if( rel->nType>0 ){
      cypherStrAppend(&types, "[", 1);
      for(i=0; i<rel->nType; i++){
        const char *z;
        if( i ) cypherStrAppend(&types, ",", 1);
        cypherStrAppend(&types, "\"", 1);
        for(z=rel->azTypes[i]; *z; z++){
          if( *z=='\\' || *z=='"' ) cypherStrAppend(&types, "\\", 1);
          cypherStrAppend(&types, z, 1);
        }
        cypherStrAppend(&types, "\"", 1);
      }
      cypherStrAppend(&types, "]", 1);
    }
    blkJoin(t, tPrintf(t, "cypher_bfs(%d,'%q',%d,%d,%d) %s",
                       rel->eDir, strZ(&types), rel->iMin, rel->iMax, eShortest, zW));
    cypherStrFree(&types);
    blkWhere(t, tPrintf(t, "%s.st = %s.id", zW, zPrev));
    blkWhere(t, tPrintf(t, "%s.en = %s.id", zW, zNext));
  }else{
  CypherStr flt, sub;
  int i, d;
  int nDir = rel->eDir==0 ? 2 : 1;
  int startDepth = rel->iMin==0 ? 0 : 1;
  cypherStrInit(&flt);
  cypherStrInit(&sub);
  cypherStrAppend(&flt, "1", 1);
  if( rel->nType==1 ){
    cypherStrAppend(&flt, " AND e.type = ", -1);
    cypherStrAppendQuoted(&flt, rel->azTypes[0], -1);
  }else if( rel->nType>1 ){
    cypherStrAppend(&flt, " AND e.type IN ", -1);
    emitTypeList(&flt, rel);
  }
  if( rel->pProps && rel->pProps->eOp==CYPH_EXPR_MAP ){
    for(i=0; i<rel->pProps->pList->nExpr; i++){
      cypherStrAppendf(&flt, " AND %s",
          propCond(t, 1, "e.properties", rel->pProps->azKeys[i], rel->pProps->pList->apExpr[i]));
    }
  }else if( rel->pProps ){
    cypherStrAppendf(&flt, " AND %s", paramPropsError(t, "e.properties", rel->pProps));
  }
  /* path: the relationship ids along the walk; npath: the node ids */
  cypherStrAppendf(&sub, "(WITH RECURSIVE %s_t(st,en,depth,path,npath) AS (", zW);
  if( startDepth==0 ){
    cypherStrAppendf(&sub, "SELECT id, id, 0, ',', ','||id||',' FROM cypher_nodes WHERE 1%s",
                     seedCond(t, pPrevPat, vPrevBound, "id"));
  }
  for(d=0; startDepth==1 && d<nDir; d++){
    /* d==0: follow the arrow (or src->dst if undirected); d==1: reverse */
    int bRev = (rel->eDir==-1) ^ (d==1);
    const char *zFrom = bRev ? "dst" : "src";
    const char *zTo = bRev ? "src" : "dst";
    if( d ) cypherStrAppend(&sub, " UNION ALL ", -1);
    cypherStrAppendf(&sub,
      "SELECT e.%s, e.%s, 1, ','||e.id||',', ','||e.%s||','||e.%s||',' FROM cypher_edges e WHERE %s%s%s",
      zFrom, zTo, zFrom, zTo, strZ(&flt), azDirFilter[d],
      seedCond(t, pPrevPat, vPrevBound, tPrintf(t, "e.%s", zFrom)));
  }
  for(d=0; d<nDir && (rel->iMax<0 || rel->iMax>startDepth); d++){
    int bRev = (rel->eDir==-1) ^ (d==1);
    const char *zFrom = bRev ? "dst" : "src";
    const char *zTo = bRev ? "src" : "dst";
    cypherStrAppendf(&sub,
      " UNION ALL SELECT w.st, e.%s, w.depth+1, w.path||e.id||',', w.npath||e.%s||','"
      " FROM %s_t w CROSS JOIN cypher_edges e ON e.%s = w.en WHERE %s%s AND instr(w.path, ','||e.id||',')=0",
      zTo, zTo, zW, zFrom, strZ(&flt), azDirFilter[d]);
    if( rel->iMax>=0 ) cypherStrAppendf(&sub, " AND w.depth < %d", rel->iMax);
    if( eShortest && rel->iMin<=1 ){
      /* Removing a cycle always shortens a walk. With a one-hop minimum,
      ** a cycle back to the start may itself be a shortest answer, but
      ** extending it cannot be. Higher lower bounds may require cycles. */
      if( rel->iMin==1 ){
        cypherStrAppendf(&sub, " AND w.en<>w.st AND (e.%s=w.st OR instr(w.npath, ','||e.%s||',')=0)",
                         zTo, zTo);
      }else{
        cypherStrAppendf(&sub, " AND instr(w.npath, ','||e.%s||',')=0", zTo);
      }
    }
  }
  cypherStrAppendf(&sub, ") SELECT st, en, depth, path, npath FROM %s_t WHERE depth >= %d",
                   zW, rel->iMin);
  if( rel->iMax>=0 ) cypherStrAppendf(&sub, " AND depth <= %d", rel->iMax);
  if( eShortest ){
    /* Filter completed walks before ranking. Intermediate nodes need not
    ** match the destination pattern. */
    cypherStrAppend(&sub, seedCond(t, pNextPat, vNextBound, "en"), -1);
  }
  cypherStrAppend(&sub, ")", 1);
  if( eShortest ){
    /* Rank each endpoint pair in one pass. The path tie-breaker preserves
    ** the choice of one walk; rank by depth alone to keep every shortest tie. */
    const char *zRank = eShortest==1 ? "row_number() OVER (PARTITION BY st,en ORDER BY depth,path)"
                                    : "rank() OVER (PARTITION BY st,en ORDER BY depth)";
    blkJoin(t, tPrintf(t, "(SELECT walks.*, %s AS pos FROM %s walks) %s", zRank, strZ(&sub), zW));
    blkWhere(t, tPrintf(t, "%s.pos = 1", zW));
  }else{
    blkJoin(t, tPrintf(t, "%s %s", strZ(&sub), zW));
  }
  blkWhere(t, tPrintf(t, "%s.st = %s.id", zW, zPrev));
  blkWhere(t, tPrintf(t, "%s.en = %s.id", zW, zNext));
  cypherStrFree(&flt);
  cypherStrFree(&sub);
  }
  if( rel->zVar ){
    char *zWalkRels = tPrintf(t,
      "json((SELECT json_group_array(cypher_rel(e.id,e.type,e.src,e.dst,e.properties))"
      " FROM (SELECT e.* FROM json_each('['||trim(%s.path,',')||']') j"
      " JOIN cypher_edges e ON e.id=j.value ORDER BY j.key) e))", zW);
    Var *vPrev = scopeFind(t, rel->zVar);
    if( vPrev ){
      int k, bSameMatch = 0;
      for(k=iVar0; k<t->nVar; k++){
        if( t->apVar[k]==vPrev ){ bSameMatch = 1; break; }
      }
      if( bSameMatch || vPrev->eKind!=VK_VALUE || vPrev->zPathLength ){
        cypherParseError(t->p, "Variable `%s` already declared", rel->zVar);
        return zW;
      }
      blkWhere(t, tPrintf(t, "cypher_eq(%s,(%s)) = 1", zWalkRels, vPrev->zAlias));
    }else{
      /* The relationships along the path, in order. */
      pRelList = scopeAdd(t, rel->zVar, zWalkRels, VK_VALUE);
      if( pRelList ) pRelList->bNotNode = 1;
    }
  }
  return zW;
}

/* A path value from a JSON list of node ids and one of relationship ids. */
static char *pathValue(Translator *t, const char *zFirstId, const char *zNodeIds, const char *zRelIds){
  return tPrintf(t,
    "(CASE WHEN %s IS NULL THEN NULL ELSE json_object("
    "'_nodes', json((SELECT json_group_array(cypher_node(x.id,x.labels,x.properties)) FROM"
    " (SELECT n.* FROM json_each(%s) j JOIN cypher_nodes n ON n.id = j.value ORDER BY j.key) x)),"
    "'_rels', json((SELECT json_group_array(cypher_rel(x.id,x.type,x.src,x.dst,x.properties)) FROM"
    " (SELECT e.* FROM json_each(%s) j JOIN cypher_edges e ON e.id = j.value ORDER BY j.key) x))) END)",
    zFirstId, zNodeIds, zRelIds);
}

/* Add one pattern to the current block. Appends the aliases of its
** fixed-length relationships to *pazRel and variable-length walks to
** *pazWalk so that the caller can enforce relationship uniqueness. */
static void matchPattern(Translator *t, CypherPattern *pat,
                         char ***pazRel, int *pnRel,
                         char ***pazWalk, int *pnWalk, int iVar0){
  const char *zPrev;
  CypherNodePat *pPrevPat;
  Var *vPrevBound;
  const char *zFirst;
  CypherStr nodeIds, relIds, depths; /* for a named path */
  int i, nFixed = 0;
  if( pat->nNode==0 ) return;
  if( pat->zPathVar && scopeLookup(t, pat->zPathVar) ){
    cypherParseError(t->p, "Variable `%s` already declared", pat->zPathVar);
    return;
  }
  if( pat->eShortest ){
    if( pat->nNode!=2 ){
      cypherParseError(t->p, "shortestPath() needs a pattern with one relationship");
      return;
    }
    if( !pat->apRel[0]->bVarLen ){
      pat->apRel[0]->bVarLen = 1;
      pat->apRel[0]->iMin = pat->apRel[0]->iMax = 1;
    }
  }
  cypherStrInit(&nodeIds);
  cypherStrInit(&relIds);
  cypherStrInit(&depths);
  {
    Var *vb = pat->apNode[0]->zVar ? scopeLookup(t, pat->apNode[0]->zVar) : 0;
    pPrevPat = pat->apNode[0];
    vPrevBound = vb && vb->eKind==VK_NODE ? vb : 0;
  }
  zPrev = matchNode(t, pat->apNode[0], pat->nNode==1);
  zFirst = zPrev;
  cypherStrAppendf(&nodeIds, "json_array(%s.id)", zPrev);
  cypherStrAppend(&relIds, "json_array()", -1);
  for(i=0; i<pat->nNode-1 && !tFailed(t); i++){
    CypherRelPat *rel = pat->apRel[i];
    Var *vbNext = pat->apNode[i+1]->zVar ? scopeLookup(t, pat->apNode[i+1]->zVar) : 0;
    /* Join the far node first so the relationship can refer to it. */
    const char *zNext = matchNode(t, pat->apNode[i+1], 0);
    if( rel->bVarLen ){
      const char *zW = matchVarLength(t, rel, zPrev, zNext, pPrevPat, vPrevBound,
                                      pat->apNode[i+1], vbNext, pat->eShortest, iVar0);
      if( pazWalk ){
        char **a = (char**)cypherAlloc(t->p, sizeof(char*)*(*pnWalk+1));
        if( a ){
          if( *pazWalk ) memcpy(a, *pazWalk, sizeof(char*)*(*pnWalk));
          a[(*pnWalk)++] = (char*)zW;
          *pazWalk = a;
        }
      }
      if( pat->zPathVar ){
        char *z = tPrintf(t, "cypher_add(%s,cypher_idlist(%s.npath,1))", strZ(&nodeIds), zW);
        strSet(&nodeIds, z);
        z = tPrintf(t, "cypher_add(%s,cypher_idlist(%s.path,0))", strZ(&relIds), zW);
        strSet(&relIds, z);
        cypherStrAppendf(&depths, "+%s.depth", zW);
      }
    }else{
      Var *v = rel->zVar ? scopeFind(t, rel->zVar) : 0;
      const char *zR;
      if( v ){
        int k;
        if( v->eKind!=VK_REL ){
          cypherParseError(t->p, "Variable `%s` already declared as a %s",
              rel->zVar, v->eKind==VK_NODE ? "node" : "value");
          break;
        }
        if( pazRel ){
          for(k=0; k<*pnRel; k++){
            if( strcmp((*pazRel)[k], v->zAlias)==0 ){
              cypherParseError(t->p,
                "RelationshipUniquenessViolation: Relationship `%s` cannot be matched more than once in the same pattern",
                rel->zVar);
              break;
            }
          }
          if( tFailed(t) ) break;
        }
        zR = v->zAlias;
      }else{
        const char *zVcIdx = 0;
        zR = newAlias(t, "r");
        if( rel->zVar && rel->nType==1 && rel->eDir!=0 && rel->pProps==0
         && t->pOrderHint && t->pOrderHint->eOp==CYPH_EXPR_PROP
         && t->pOrderHint->pLeft && t->pOrderHint->pLeft->eOp==CYPH_EXPR_VAR
         && strcmp(t->pOrderHint->pLeft->zStr, rel->zVar)==0 ){
          CypherNodePat *pAnchor = rel->eDir>0 ? pPrevPat : pat->apNode[i+1];
          Var *vAnchor = rel->eDir>0 ? vPrevBound : vbNext;
          CypherNodePat *pOther = rel->eDir>0 ? pat->apNode[i+1] : pPrevPat;
          int bAnchored = vAnchor!=0 || pAnchor->pProps!=0 || pAnchor->nLabel>0
                       || (pAnchor->zVar && t->pSeedWhere) || pOther->pProps==0;
          if( bAnchored ){
            zVcIdx = findEdgeVcIndex(t, rel->eDir, rel->azTypes[0], t->pOrderHint->zStr);
          }
        }
        if( zVcIdx ){
          blkJoin(t, tPrintf(t, "cypher_edges %s INDEXED BY \"%w\"", zR, zVcIdx));
        }else{
          blkJoin(t, tPrintf(t, "cypher_edges %s", zR));
        }
        scopeAdd(t, rel->zVar, zR, VK_REL);
      }
      if( pazRel ){
        char **a = (char**)cypherAlloc(t->p, sizeof(char*)*(*pnRel+1));
        if( a ){
          if( *pazRel ) memcpy(a, *pazRel, sizeof(char*)*(*pnRel));
          a[(*pnRel)++] = (char*)zR;
          *pazRel = a;
        }
      }
      if( rel->eDir==1 ){
        blkWhere(t, tPrintf(t, "%s.src = %s.id AND %s.dst = %s.id", zR, zPrev, zR, zNext));
      }else if( rel->eDir==-1 ){
        blkWhere(t, tPrintf(t, "%s.dst = %s.id AND %s.src = %s.id", zR, zPrev, zR, zNext));
      }else{
        blkWhere(t, tPrintf(t,
          "(%s.src = %s.id AND %s.dst = %s.id) OR (%s.dst = %s.id AND %s.src = %s.id)",
          zR, zPrev, zR, zNext, zR, zPrev, zR, zNext));
      }
      if( rel->nType==1 ){
        CypherStr ty;
        cypherStrInit(&ty);
        cypherStrAppendf(&ty, "%s.type = ", zR);
        cypherStrAppendQuoted(&ty, rel->azTypes[0], -1);
        blkWhere(t, strTake(t, &ty));
      }else if( rel->nType>1 ){
        CypherStr ty;
        cypherStrInit(&ty);
        cypherStrAppendf(&ty, "%s.type IN ", zR);
        emitTypeList(&ty, rel);
        blkWhere(t, strTake(t, &ty));
      }
      if( rel->pProps && rel->pProps->eOp==CYPH_EXPR_MAP ){
        int k;
        for(k=0; k<rel->pProps->pList->nExpr; k++){
          blkWhere(t, propCond(t, 1, tPrintf(t, "%s.properties", zR), rel->pProps->azKeys[k],
                               rel->pProps->pList->apExpr[k]));
        }
      }else if( rel->pProps ){
        blkWhere(t, paramPropsError(t, tPrintf(t, "%s.properties", zR), rel->pProps));
      }
      if( pat->zPathVar ){
        char *z = tPrintf(t, "cypher_add(%s,json_array(%s.id))", strZ(&nodeIds), zNext);
        strSet(&nodeIds, z);
        z = tPrintf(t, "cypher_add(%s,json_array(%s.id))", strZ(&relIds), zR);
        strSet(&relIds, z);
        nFixed++;
      }
    }
    zPrev = zNext;
    pPrevPat = pat->apNode[i+1];
    vPrevBound = vbNext && vbNext->eKind==VK_NODE ? vbNext : 0;
  }
  if( pat->zPathVar && !tFailed(t) ){
    if( scopeLookup(t, pat->zPathVar) ){
      cypherParseError(t->p, "Variable `%s` already declared", pat->zPathVar);
    }else{
      Var *pv = scopeAdd(t, pat->zPathVar, pathValue(t, tPrintf(t, "%s.id", zFirst),
                                           strZ(&nodeIds), strZ(&relIds)), VK_VALUE);
      if( pv ){
        pv->bNotNode = 1;
        pv->zPathLength = tPrintf(t, "(CASE WHEN %s.id IS NOT NULL THEN %d%s END)",
                                  zFirst, nFixed, strZ(&depths));
      }
    }
  }
  cypherStrFree(&nodeIds);
  cypherStrFree(&relIds);
  cypherStrFree(&depths);
}

/* Add the patterns of one MATCH (and its WHERE) to the current block. */
static void matchPatterns(Translator *t, CypherPattern **ap, int n, CypherExpr *pWhere){
  char **azRel = 0, **azWalk = 0;
  int nRel = 0, nWalk = 0;
  int iVar0 = t->nVar;
  int i, j;
  CypherExpr *pSeed0 = t->pSeedWhere;
  t->pSeedWhere = pWhere;
  for(i=0; i<n && !tFailed(t); i++){
    matchPattern(t, ap[i], &azRel, &nRel, &azWalk, &nWalk, iVar0);
  }
  t->pSeedWhere = pSeed0;
  /* Within one MATCH, a relationship is matched at most once per row. */
  for(i=0; i<nRel; i++){
    for(j=i+1; j<nRel; j++){
      blkWhere(t, tPrintf(t, "%s.id <> %s.id", azRel[i], azRel[j]));
    }
    for(j=0; j<nWalk; j++){
      blkWhere(t, tPrintf(t, "instr(%s.path, ','||%s.id||',')=0", azWalk[j], azRel[i]));
    }
  }
  for(i=0; i<nWalk; i++){
    for(j=i+1; j<nWalk; j++){
      blkWhere(t, tPrintf(t, "cypher_paths_disjoint(%s.path,%s.path)", azWalk[i], azWalk[j]));
    }
  }
  if( pWhere && !tFailed(t) ){
    if( containsAgg(pWhere) ){
      cypherParseError(t->p, "Invalid use of aggregating function in WHERE");
      return;
    }
    blkWhere(t, predSql(t, pWhere));
  }
}

/* "SELECT 1 FROM ... WHERE ..." for patterns, correlated to the current
** scope. Variables the patterns introduce are local to the subquery. */
static char *existsSubquery(Translator *t, CypherPattern **ap, int n, CypherExpr *pWhere){
  CypherStr from0 = t->from, where0 = t->where;
  int nVar0 = t->nVar;
  int iBlock0 = t->iBlock;
  CypherStr o;
  cypherStrInit(&t->from);
  cypherStrInit(&t->where);
  t->iBlock = -1;     /* the outer block's lazy joins stay in the outer block */
  matchPatterns(t, ap, n, pWhere);
  cypherStrInit(&o);
  cypherStrAppend(&o, "SELECT 1", -1);
  emitBlock(t, &o);
  cypherStrFree(&t->from);
  cypherStrFree(&t->where);
  t->from = from0;
  t->where = where0;
  t->nVar = nVar0;
  t->iBlock = iBlock0;
  return strTake(t, &o);
}

/* --------------------------------------------------------------- */
/* Closing a block into a stage                                     */
/* --------------------------------------------------------------- */

/* The column that carries variable v into the next stage. */
static void emitCarry(CypherStr *o, Var *v){
  if( v->zSlot ){
    /* Already stored in the right form in the current stage. */
    cypherStrAppend(o, v->zSlot, -1);
  }else if( v->eKind==VK_VALUE ){
    cypherStrAppendf(o, "cypher_pack(%s)", v->zAlias);
  }else{
    cypherStrAppendf(o, "%s.id", v->zAlias);
  }
}

/*
** Start a new block that reads the rows of zSelect, whose columns c0..
** carry the variables described by aCol.
*/
static void stageFrom(Translator *t, const char *zSelect, Col *aCol, int nCol){
  const char *zS;
  int i;
  if( nCol > CYPHER_NSLOT ){
    cypherParseError(t->p, "too many variables (more than %d)", CYPHER_NSLOT);
    return;
  }
  cypherStrFree(&t->from);
  cypherStrFree(&t->where);
  if( t->bWrite ){
    int g = ++t->iGen;
    zS = "s";
    cypherStrAppendf(&t->script, "INSERT INTO temp.cypher_rows(g");
    for(i=0; i<nCol; i++) cypherStrAppendf(&t->script, ",c%d", i);
    cypherStrAppendf(&t->script, ") SELECT %d", g);
    for(i=0; i<nCol; i++) cypherStrAppendf(&t->script, ",c%d", i);
    cypherStrAppendf(&t->script, " FROM (%s); DELETE FROM temp.cypher_rows WHERE g < %d; ",
                     zSelect, g);
    cypherStrAppend(&t->from, "FROM temp.cypher_rows s", -1);
    t->nSlot = nCol;
    if( nCol > t->nSlotMax ) t->nSlotMax = nCol;
    t->bDirty = 0;
  }else{
    zS = newAlias(t, "s");
    if( strstr(zSelect, "random()") ){
      /* SQLite never flattens a subquery with OFFSET, so each row's random
      ** value is computed once even if the next stage reads it twice. */
      cypherStrAppendf(&t->from, "FROM (SELECT * FROM (%s) LIMIT -1 OFFSET 0) %s", zSelect, zS);
    }else{
      cypherStrAppendf(&t->from, "FROM (%s) %s", zSelect, zS);
    }
    t->zLastStage = cypherStrDup(t->p, zSelect, -1);
  }
  t->nVar = 0;
  t->iBlock = ++t->iBlockMax;
  for(i=0; i<nCol; i++){
    Var *v;
    if( aCol[i].eKind==VK_VALUE ){
      v = scopeAdd(t, aCol[i].zName, tPrintf(t, "cypher_unpack(%s.c%d)", zS, i), VK_VALUE);
    }else{
      const char *zA = newAlias(t, aCol[i].eKind==VK_NODE ? "n" : "r");
      v = scopeAdd(t, aCol[i].zName, zA, aCol[i].eKind);
      if( v ){
        v->zLazy = tPrintf(t, " LEFT JOIN %s %s ON %s.id = %s.c%d",
            aCol[i].eKind==VK_NODE ? "cypher_nodes" : "cypher_edges", zA, zA, zS, i);
        v->iBlock = t->iBlock;
      }
    }
    if( v ){
      v->bHidden = aCol[i].bHidden;
      v->bShadow = aCol[i].bShadow;
      v->bOuter = aCol[i].bOuter;
      v->bNotNode = aCol[i].bNotNode;
      if( aCol[i].bPath ) v->zPathLength = "";
      v->zRelTypeVar = aCol[i].zRelTypeVar;
      v->iSlot = i;
      v->zSlot = tPrintf(t, "%s.c%d", zS, i);
    }
  }
}

/* Columns for every carried variable in scope. */
static int carriedCols(Translator *t, Col **paCol, Var ***papVar){
  int i, n = 0;
  Col *aCol = (Col*)cypherAlloc(t->p, sizeof(Col)*(t->nVar+1));
  Var **apVar = (Var**)cypherAlloc(t->p, sizeof(Var*)*(t->nVar+1));
  if( aCol==0 || apVar==0 ) return 0;
  for(i=0; i<t->nVar; i++){
    Var *v = t->apVar[i];
    if( !isCarried(v) ) continue;
    aCol[n].zName = v->zName;
    aCol[n].eKind = v->eKind;
    aCol[n].bHidden = v->bHidden;
    aCol[n].bShadow = v->bShadow;
    aCol[n].bOuter = v->bOuter;
    aCol[n].bNotNode = v->bNotNode;
    aCol[n].bPath = v->zPathLength!=0;
    aCol[n].zRelTypeVar = v->zRelTypeVar;
    apVar[n] = v;
    n++;
  }
  *paCol = aCol;
  if( papVar ) *papVar = apVar;
  return n;
}

/* "SELECT <carried vars as c0..> FROM ... WHERE ..." */
static char *selectCarried(Translator *t, Var **apVar, int n, const char *zExtra){
  CypherStr o;
  int i;
  cypherStrInit(&o);
  cypherStrAppend(&o, "SELECT ", -1);
  for(i=0; i<n; i++){
    if( i ) cypherStrAppend(&o, ", ", 2);
    emitCarry(&o, apVar[i]);
    cypherStrAppendf(&o, " AS c%d", i);
  }
  if( n==0 ) cypherStrAppend(&o, "1 AS c0", -1);
  emitBlockFiltered(t, &o, zExtra);
  return strTake(t, &o);
}

/* The next token of the Cypher text at *pz, for the index below. Sets
** *pzTok and *pn to its text and returns its kind: 'n' a name or keyword,
** 'q' a `quoted` name (without the backticks), 's' a string, 'p' a
** parameter, 'x' anything else, or 0 at the end. Comments, strings and
** names are recognised as the lexer (cypher_tokenize.c) does. A number is
** only its leading digits, so that "0..n" or "1RETURN" yields the name
** after it: splitting a token here can add a mention, never hide one. */
static int srcToken(const char **pz, const char **pzTok, int *pn){
  const char *z = *pz;
  int k;
  for(;;){
    while( *z==' ' || *z=='\t' || *z=='\r' || *z=='\n' ) z++;
    if( z[0]=='/' && z[1]=='/' ){
      while( *z && *z!='\n' ) z++;
    }else if( z[0]=='/' && z[1]=='*' ){
      z += 2;
      while( *z && !(z[0]=='*' && z[1]=='/') ) z++;
      if( *z ) z += 2;
    }else{
      break;
    }
  }
  *pzTok = z;
  if( *z==0 ){
    k = 0;
  }else if( isalpha((unsigned char)*z) || *z=='_' || *z=='$' ){
    k = *z=='$' ? 'p' : 'n';
    if( *z=='$' ) z++;
    while( isalnum((unsigned char)*z) || *z=='_' ) z++;
  }else if( isdigit((unsigned char)*z) ){
    k = 'x';
    while( isdigit((unsigned char)*z) ) z++;
  }else if( *z=='`' ){
    k = 'q';
    *pzTok = ++z;
    while( *z && *z!='`' ) z++;
    *pn = (int)(z - *pzTok);
    if( *z ) z++;
    *pz = z;
    return k;
  }else if( *z=='\'' || *z=='"' ){
    char q = *z++;
    k = 's';
    while( *z && *z!=q ){
      z += (z[0]=='\\' && z[1]) ? 2 : 1;
    }
    if( *z ) z++;
  }else{
    k = 'x';
    z++;
  }
  *pn = (int)(z - *pzTok);
  *pz = z;
  return k;
}

/* Order SrcName entries by text, then by position. */
static int srcNameCmp(const char *zA, int nA, const char *zB, int nB){
  if( nA!=nB ) return nA<nB ? -1 : 1;
  return memcmp(zA, zB, nA);
}
static int srcNameSort(const void *pA, const void *pB){
  const SrcName *a = (const SrcName*)pA, *b = (const SrcName*)pB;
  int c = srcNameCmp(a->z, a->n, b->z, b->n);
  if( c ) return c;
  return a->z < b->z ? -1 : (a->z > b->z);
}

/* Index the query text once: for each name, where it last appears, and
** where the last * that imports or projects every variable appears (WITH
** *, RETURN [DISTINCT] *, YIELD *, CALL (*)). A name counts wherever it
** appears as a name, also as a property key, a label or in another
** scope: the index may keep a variable that is not used, never drop one
** that is. */
static void srcIndex(Translator *t){
  const char *z = t->p->zSrc, *zTok, *zPrev = 0, *zPrev2 = 0;
  int n, nPrev = 0, nPrev2 = 0, k, nAlloc = 0, i, j;
  SrcName *a = 0;
  t->bSrcIndexed = 1;
  if( z==0 ) return;
  while( (k = srcToken(&z, &zTok, &n))!=0 ){
    if( k=='n' || k=='q' ){
      if( t->nSrcName>=nAlloc ){
        SrcName *aNew;
        nAlloc = nAlloc ? nAlloc*2 : 64;
        aNew = (SrcName*)cypherAlloc(t->p, sizeof(SrcName)*nAlloc);
        if( aNew==0 ) return;
        if( a ) memcpy(aNew, a, sizeof(SrcName)*t->nSrcName);
        a = aNew;
      }
      a[t->nSrcName].z = zTok;
      a[t->nSrcName].n = n;
      t->nSrcName++;
    }else if( n==1 && zTok[0]=='*' && zPrev ){
      if( (nPrev==4 && sqlite3_strnicmp(zPrev, "WITH", 4)==0)
       || (nPrev==6 && sqlite3_strnicmp(zPrev, "RETURN", 6)==0)
       || (nPrev==8 && sqlite3_strnicmp(zPrev, "DISTINCT", 8)==0)
       || (nPrev==5 && sqlite3_strnicmp(zPrev, "YIELD", 5)==0)
       || (nPrev==1 && zPrev[0]=='(' && zPrev2
           && nPrev2==4 && sqlite3_strnicmp(zPrev2, "CALL", 4)==0) ){
        t->zLastStar = zTok;
      }
    }
    zPrev2 = zPrev; nPrev2 = nPrev;
    zPrev = zTok; nPrev = n;
  }
  t->zSrcEnd = z;
  if( a==0 ) return;
  /* Sort, then keep the last occurrence of each name. */
  qsort(a, t->nSrcName, sizeof(SrcName), srcNameSort);
  for(i=j=0; i<t->nSrcName; i++){
    if( i+1<t->nSrcName && srcNameCmp(a[i].z, a[i].n, a[i+1].z, a[i+1].n)==0 ) continue;
    a[j++] = a[i];
  }
  t->nSrcName = j;
  t->aSrcName = a;
}

/* Might the query text from z on call type()? Any name "type", in any
** case, counts: a property or label called type gives a needless yes,
** never a wrong no. Without a position, assume it might. */
static int srcCallsTypeFrom(const char *z){
  const char *zTok;
  int n, k;
  if( z==0 ) return 1;
  while( (k = srcToken(&z, &zTok, &n))!=0 ){
    if( (k=='n' || k=='q') && n==4 && sqlite3_strnicmp(zTok, "type", 4)==0 ) return 1;
  }
  return 0;
}

/* Is zName named at or after z in the query text? */
static int srcNamedFrom(Translator *t, const char *zName, const char *z){
  int lo = 0, hi = t->nSrcName-1, n = (int)strlen(zName);
  while( lo<=hi ){
    int mid = (lo+hi)/2;
    int c = srcNameCmp(t->aSrcName[mid].z, t->aSrcName[mid].n, zName, n);
    if( c==0 ) return t->aSrcName[mid].z >= z;
    if( c<0 ) lo = mid+1; else hi = mid-1;
  }
  return 0;
}

/* Write mode: can value variables that the rest of the query never names
** be left out of the stored rows? Only at the top level of the query
** (not inside CALL { } or FOREACH, whose rows are saved and restored),
** and not when a later * might project them. */
static int canDropDead(Translator *t){
  const char *z = t->pCur ? t->pCur->zSrc : 0;
  if( !t->bWrite || z==0 || t->nCall || t->nSave ) return 0;
  if( !t->bSrcIndexed ) srcIndex(t);
  if( tFailed(t) || t->zSrcEnd==0 || z<t->p->zSrc || z>=t->zSrcEnd ) return 0;
  return t->zLastStar==0 || t->zLastStar<z;
}

/* Is v a value variable (a list, map or scalar, not a node, relationship
** or path) that is not named anywhere from the current clause on? It need
** not be stored. Storing it copies it into every row, which is quadratic
** for a collected list that UNWIND then turns into rows. */
static int isDeadValue(Translator *t, Var *v){
  return v->eKind==VK_VALUE && !v->bHidden && !v->bShadow && !v->bOuter
      && v->zPathLength==0 && v->zName[0]!=' '
      && !srcNamedFrom(t, v->zName, t->pCur->zSrc);
}

/* Close the current block, keeping every carried variable. In write mode,
** a value variable that is no longer used is not stored, but it stays in
** scope as NULL, so that declaring the name again is still an error. */
static void materialize(Translator *t){
  Col *aCol;
  Var **apVar, **apDead = 0;
  int n = carriedCols(t, &aCol, &apVar);
  int nDead = 0, i, k;
  char *zSel;
  if( n>0 && canDropDead(t) ){
    apDead = (Var**)cypherAlloc(t->p, sizeof(Var*)*n);
    if( apDead==0 ) return;
    for(i=k=0; i<n; i++){
      if( isDeadValue(t, apVar[i]) ){
        apDead[nDead++] = apVar[i];
      }else{
        aCol[k] = aCol[i];
        apVar[k] = apVar[i];
        k++;
      }
    }
    n = k;
  }
  zSel = selectCarried(t, apVar, n, 0);
  stageFrom(t, zSel, aCol, n);
  for(i=0; i<nDead; i++){
    Var *v = scopeAdd(t, apDead[i]->zName, "NULL", VK_VALUE);
    if( v ) v->bNotNode = 1;
  }
}

/* Write mode: make sure the current rows are the stored rows. */
static void ensureStored(Translator *t){
  if( t->bWrite && t->bDirty ) materialize(t);
}

/* --------------------------------------------------------------- */
/* Projections: WITH and RETURN                                     */
/* --------------------------------------------------------------- */

typedef struct PItem PItem;
struct PItem {
  char *zName;
  CypherExpr *pExpr;
  Var *pVar;          /* set if the item is a bare node/relationship variable */
  int bAgg;
  Var *pCarry;        /* inside CALL { }: an outer variable carried through */
  char *zRaw;         /* raw SQL expression for internal companion columns */
};

static int cmpVarName(const void *a, const void *b){
  return strcmp((*(Var*const*)a)->zName, (*(Var*const*)b)->zName);
}

static int buildItems(Translator *t, CypherProjList *pj, int bWith, PItem **paItem){
  int nMax = pj->nItem + t->nVar;
  PItem *a = (PItem*)cypherAlloc(t->p, sizeof(PItem)*(nMax+1));
  int n = 0, i;
  if( a==0 ) return 0;
  if( pj->bStar ){
    Var **apV = (Var**)cypherAlloc(t->p, sizeof(Var*)*(t->nVar+1));
    int nV = 0;
    for(i=0; i<t->nVar; i++){
      if( !t->apVar[i]->bAnon && !t->apVar[i]->bHidden ){
        t->apVar[i]->bUsed = 1;
        apV[nV++] = t->apVar[i];
      }
    }
    if( nV==0 && pj->nItem==0 && !bWith ){
      cypherParseError(t->p, "%s * is not allowed when there are no variables in scope",
                       bWith ? "WITH" : "RETURN");
      return 0;
    }
    qsort(apV, nV, sizeof(Var*), cmpVarName);
    for(i=0; i<nV; i++){
      CypherExpr *e = (CypherExpr*)cypherAlloc(t->p, sizeof(CypherExpr));
      if( e==0 ) return 0;
      e->eOp = CYPH_EXPR_VAR;
      e->zStr = apV[i]->zName;
      a[n].zName = apV[i]->zName;
      a[n].pExpr = e;
      a[n].pVar = isEntity(apV[i]) ? apV[i] : 0;
      n++;
    }
  }
  for(i=0; i<pj->nItem; i++){
    CypherProj *it = pj->apItem[i];
    CypherExpr *e = it->pExpr;
    if( it->zAlias ){
      a[n].zName = it->zAlias;
    }else if( e->eOp==CYPH_EXPR_VAR ){
      a[n].zName = e->zStr;
    }else if( bWith ){
      cypherParseError(t->p,
        "Expression in WITH must be aliased (use AS): %s", it->zText ? it->zText : "?");
      return 0;
    }else if( e->eOp==CYPH_EXPR_MAPPROJ && e->pLeft && e->pLeft->eOp==CYPH_EXPR_VAR ){
      /* n {.name} is named after its variable, as in openCypher 9 */
      a[n].zName = e->pLeft->zStr;
    }else{
      a[n].zName = it->zText ? it->zText : tPrintf(t, "col%d", i);
    }
    a[n].pExpr = e;
    {
      int k;
      for(k=0; k<n; k++){
        if( strcmp(a[k].zName, a[n].zName)==0 ){
          cypherParseError(t->p,
            "Multiple result columns with the same name `%s` are not supported", a[n].zName);
          return 0;
        }
      }
    }
    if( e->eOp==CYPH_EXPR_VAR ){
      Var *v = scopeFind(t, e->zStr);
      if( v==0 ){
        cypherParseError(t->p, "Variable `%s` not defined", e->zStr);
        return 0;
      }
      if( isEntity(v) ) a[n].pVar = v;
    }
    a[n].bAgg = containsAgg(e);
    n++;
  }
  *paItem = a;
  return n;
}

/* SKIP / LIMIT must be non-negative integers. */
/* Does e refer to a variable (outside nested scopes it binds itself)? */
static int refersToVar(CypherExpr *e){
  int i;
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_VAR || e->eOp==CYPH_EXPR_PATTERN ) return 1;
  if( refersToVar(e->pLeft) || refersToVar(e->pRight) ) return 1;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( refersToVar(e->pList->apExpr[i]) ) return 1;
  }
  return 0;
}

static char *limitExpr(Translator *t, CypherExpr *e, const char *zWhat){
  if( refersToVar(e) ){
    cypherParseError(t->p,
      "It is not allowed to refer to variables in %s", zWhat);
    return 0;
  }
  if( e->eOp==CYPH_EXPR_INT && e->iVal>=0 ) return tPrintf(t, "%lld", e->iVal);
  if( e->eOp==CYPH_EXPR_INT || e->eOp==CYPH_EXPR_FLOAT
   || (e->eOp==CYPH_EXPR_UNARYOP && e->pLeft
       && (e->pLeft->eOp==CYPH_EXPR_INT || e->pLeft->eOp==CYPH_EXPR_FLOAT)) ){
    cypherParseError(t->p,
      "Invalid input for %s: expected a non-negative integer", zWhat);
    return 0;
  }
  return tPrintf(t, "cypher_nonneg(%s,'%s')", exprSql(t, e), zWhat);
}

/* Validate aggregation nesting, rand() inside aggregates, and aggregates
** inside list comprehensions / quantifiers / reduce. */
static void validateAggExpr(Translator *t, CypherExpr *e, int bInAgg, int bInLoop){
  int i;
  if( e==0 || tFailed(t) ) return;
  if( e->eOp==CYPH_EXPR_PATTERN || e->eOp==CYPH_EXPR_PATCOMP ) return;
  if( e->eOp==CYPH_EXPR_FUNC && (isAggName(e->zStr) || e->iVal==1) ){
    if( bInAgg ){
      cypherParseError(t->p, "SyntaxError: NestedAggregation: Cannot nest aggregating functions");
      return;
    }
    if( bInLoop ){
      cypherParseError(t->p, "SyntaxError: InvalidAggregation: Cannot use aggregating function in comprehension or quantifier");
      return;
    }
    for(i=0; e->pList && i<e->pList->nExpr; i++){
      validateAggExpr(t, e->pList->apExpr[i], 1, 0);
    }
    return;
  }
  if( bInAgg && e->eOp==CYPH_EXPR_FUNC && sqlite3_stricmp(e->zStr, "rand")==0 ){
    cypherParseError(t->p, "SyntaxError: NonConstantExpression: Cannot use rand() inside an aggregating function");
    return;
  }
  if( e->eOp==CYPH_EXPR_LISTCOMP || e->eOp==CYPH_EXPR_QUANT ){
    validateAggExpr(t, e->pLeft, bInAgg, bInLoop);
    validateAggExpr(t, e->pRight, bInAgg, 1);
    for(i=0; e->pList && i<e->pList->nExpr; i++){
      validateAggExpr(t, e->pList->apExpr[i], bInAgg, 1);
    }
    return;
  }
  if( e->eOp==CYPH_EXPR_REDUCE ){
    validateAggExpr(t, e->pLeft, bInAgg, bInLoop);
    if( e->pList && e->pList->nExpr>0 ) validateAggExpr(t, e->pList->apExpr[0], bInAgg, bInLoop);
    if( e->pList && e->pList->nExpr>1 ) validateAggExpr(t, e->pList->apExpr[1], bInAgg, 1);
    return;
  }
  validateAggExpr(t, e->pLeft, bInAgg, bInLoop);
  validateAggExpr(t, e->pRight, bInAgg, bInLoop);
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    validateAggExpr(t, e->pList->apExpr[i], bInAgg, bInLoop);
  }
}

/*
** Projection scope. A projection that aggregates or is DISTINCT hides the
** variables in scope before it, except where an expression equals one it
** projects. The checks below are deliberately narrow: they give up (and
** accept) at anything that binds its own variables or that they cannot
** compare, so that they never reject a valid query.
*/

/* Does e bind variables of its own, or hide them in a pattern? */
static int bindsVars(CypherExpr *e){
  switch( e->eOp ){
    case CYPH_EXPR_LISTCOMP: case CYPH_EXPR_QUANT: case CYPH_EXPR_REDUCE:
    case CYPH_EXPR_PATCOMP:  case CYPH_EXPR_PATTERN: case CYPH_EXPR_MAPPROJ:
      return 1;
  }
  return 0;
}

static int isAggCall(CypherExpr *e){
  return e->eOp==CYPH_EXPR_FUNC && (isAggName(e->zStr) || e->iVal==1);
}

/* Are a and b the same expression? False only when the trees differ:
** every field is compared. */
static int exprSame(CypherExpr *a, CypherExpr *b){
  int i;
  if( a==0 || b==0 ) return a==b;
  if( a->eOp!=b->eOp || a->iOp!=b->iOp || a->iVal!=b->iVal ) return 0;
  if( bindsVars(a) ) return 0;
  if( a->eOp!=CYPH_EXPR_MAP && (a->azKeys || b->azKeys) ) return 0;
  if( (a->zStr==0)!=(b->zStr==0) ) return 0;
  if( a->zStr && (a->eOp==CYPH_EXPR_FUNC ? sqlite3_stricmp(a->zStr, b->zStr)
                                         : strcmp(a->zStr, b->zStr)) ) return 0;
  if( !exprSame(a->pLeft, b->pLeft) || !exprSame(a->pRight, b->pRight) ) return 0;
  if( nArg(a)!=nArg(b) ) return 0;
  for(i=0; i<nArg(a); i++){
    if( !exprSame(a->pList->apExpr[i], b->pList->apExpr[i]) ) return 0;
    if( a->eOp==CYPH_EXPR_MAP && strcmp(a->azKeys[i], b->azKeys[i]) ) return 0;
  }
  return 1;
}

/* Is zName a grouping key, i.e. a variable projected as itself? */
static int isGroupVar(PItem *a, int n, const char *zName){
  int j;
  for(j=0; j<n; j++){
    if( a[j].bAgg ) continue;
    if( a[j].pCarry && strcmp(a[j].zName, zName)==0 ) return 1;
    if( a[j].pExpr && a[j].pExpr->eOp==CYPH_EXPR_VAR
     && strcmp(a[j].pExpr->zStr, zName)==0 ) return 1;
  }
  return 0;
}

static int isProjName(PItem *a, int n, const char *zName){
  int j;
  for(j=0; j<n; j++) if( strcmp(a[j].zName, zName)==0 ) return 1;
  return 0;
}

/*
** In an expression that aggregates, the parts outside the aggregating
** functions may use only grouping keys that are variables or property
** accesses (and, in ORDER BY, the projection's names): a key such as
** a.x + b.x cannot be reused inside a.x + b.x + count(*).
*/
static void checkAmbiguousAgg(Translator *t, CypherExpr *e, PItem *a, int n,
                              int bOrderBy){
  int i;
  if( e==0 || tFailed(t) || isAggCall(e) || bindsVars(e) ) return;
  if( e->eOp==CYPH_EXPR_PROP ){
    for(i=0; i<n; i++){
      if( !a[i].bAgg && exprSame(a[i].pExpr, e) ) return;
    }
  }
  if( e->eOp==CYPH_EXPR_VAR ){
    if( isGroupVar(a, n, e->zStr) ) return;
    if( bOrderBy && isProjName(a, n, e->zStr) ) return;
    if( scopeLookup(t, e->zStr)==0 ) return;
    cypherParseError(t->p, "SyntaxError: AmbiguousAggregationExpression: "
      "`%s` is used outside an aggregating function in an expression that "
      "aggregates, but is not a grouping key", e->zStr);
    return;
  }
  checkAmbiguousAgg(t, e->pLeft, a, n, bOrderBy);
  checkAmbiguousAgg(t, e->pRight, a, n, bOrderBy);
  for(i=0; i<nArg(e); i++){
    checkAmbiguousAgg(t, e->pList->apExpr[i], a, n, bOrderBy);
  }
}

/*
** ORDER BY after an aggregating or DISTINCT projection sees only the
** projection's names and expressions equal to projected ones.
*/
static void checkOrderScope(Translator *t, CypherExpr *e, PItem *a, int n){
  int i;
  if( e==0 || tFailed(t) || bindsVars(e) ) return;
  for(i=0; i<n; i++){
    if( exprSame(a[i].pExpr, e) ) return;
  }
  if( e->eOp==CYPH_EXPR_VAR ){
    if( isProjName(a, n, e->zStr) || scopeLookup(t, e->zStr)==0 ) return;
    cypherParseError(t->p, "SyntaxError: UndefinedVariable: Variable `%s` "
      "not defined (ORDER BY after DISTINCT or aggregation sees only what "
      "the projection returns)", e->zStr);
    return;
  }
  checkOrderScope(t, e->pLeft, a, n);
  checkOrderScope(t, e->pRight, a, n);
  for(i=0; i<nArg(e); i++) checkOrderScope(t, e->pList->apExpr[i], a, n);
}

/* Can a WITH DISTINCT ... WHERE predicate be evaluated before DISTINCT?
** True when every variable/expression it mentions is projected by WITH. */
static int whereUsesOnlyProjected(CypherExpr *e, PItem *a, int n){
  int i;
  if( e==0 ) return 1;
  if( bindsVars(e) ) return 0;
  for(i=0; i<n; i++){
    if( a[i].pExpr && exprSame(a[i].pExpr, e) ) return 1;
  }
  if( e->eOp==CYPH_EXPR_VAR ){
    return isProjName(a, n, e->zStr);
  }
  if( !whereUsesOnlyProjected(e->pLeft, a, n)
   || !whereUsesOnlyProjected(e->pRight, a, n) ) return 0;
  for(i=0; i<nArg(e); i++){
    if( !whereUsesOnlyProjected(e->pList->apExpr[i], a, n) ) return 0;
  }
  return 1;
}

static void checkProjScope(Translator *t, CypherProjList *pj, PItem *a, int n,
                           int bAgg){
  CypherExprList *pOrd = pj->pOrderBy;
  int i;
  if( bAgg ){
    for(i=0; i<n; i++){
      if( a[i].bAgg ) checkAmbiguousAgg(t, a[i].pExpr, a, n, 0);
    }
  }
  if( pOrd==0 || (!bAgg && !pj->bDistinct) ) return;
  for(i=0; i<pOrd->nExpr; i++){
    /* Without aggregation, projSelect reports an aggregate in ORDER BY. */
    if( bAgg || !containsAgg(pOrd->apExpr[i]) ){
      checkOrderScope(t, pOrd->apExpr[i], a, n);
    }
  }
  for(i=0; bAgg && i<pOrd->nExpr; i++){
    if( containsAgg(pOrd->apExpr[i]) ){
      checkAmbiguousAgg(t, pOrd->apExpr[i], a, n, 1);
    }
  }
}

/*
** The SELECT for a projection over the current block. Columns are
** c0, c1, ... carrying values to the next stage (eMode 0), the Cypher
** column names with nodes as JSON objects (eMode 1), or o0, o1, ... with
** nodes as JSON objects (eMode 2, for a write's RETURN).
*/
static char *projSelect(Translator *t, CypherProjList *pj, PItem *a, int n, int eMode){
  CypherStr o, tail;
  int i, bAgg = 0, nGroup = 0;
  cypherStrInit(&o);
  cypherStrInit(&tail);
  for(i=0; i<n; i++){
    bAgg |= a[i].bAgg;
    if( a[i].bAgg ) validateAggExpr(t, a[i].pExpr, 0, 0);
  }
  for(i=0; pj->pOrderBy && i<pj->pOrderBy->nExpr; i++){
    validateAggExpr(t, pj->pOrderBy->apExpr[i], 0, 0);
  }
  checkProjScope(t, pj, a, n, bAgg);
  if( tFailed(t) ) return 0;
  cypherStrAppend(&o, "SELECT ", -1);
  if( pj->bDistinct ) cypherStrAppend(&o, "DISTINCT ", -1);
  for(i=0; i<n; i++){
    if( i ) cypherStrAppend(&o, ", ", 2);
    if( eMode==0 ){
      if( a[i].zRaw ){
        cypherStrAppend(&o, a[i].zRaw, -1);
      }else if( a[i].pCarry ){
        a[i].pCarry->bUsed = 1;
        emitCarry(&o, a[i].pCarry);
      }else if( a[i].pVar ){
        emitCarry(&o, a[i].pVar);
      }else{
        cypherStrAppend(&o, "cypher_pack(", -1);
        emitExpr(t, &o, a[i].pExpr);
        cypherStrAppend(&o, ")", 1);
      }
      cypherStrAppendf(&o, " AS c%d", i);
    }else if( eMode==1 && !t->bSubqExpr && mayHoldTemporal(a[i].pExpr) ){
      /* The query's result: a temporal in a list or map shows as text. A
      ** node, relationship or property does that itself, which saves a
      ** function call and a copy of every value; others use cypher_out(). */
      CypherExpr *pe = a[i].pExpr;
      if( (pe->eOp==CYPH_EXPR_VAR && isEntity(exprVar(t, pe)))
       || (pe->eOp==CYPH_EXPR_PROP && isEntity(exprVar(t, pe->pLeft))) ){
        t->bOutRoot = 1;
        emitExpr(t, &o, pe);
        t->bOutRoot = 0;
      }else{
        cypherStrAppend(&o, "cypher_out(", -1);
        emitExpr(t, &o, pe);
        cypherStrAppend(&o, ")", 1);
      }
    }else{
      emitExpr(t, &o, a[i].pExpr);
    }
    if( eMode!=0 ){
      if( eMode==1 ){
        char *zQ = sqlite3_mprintf("%w", a[i].zName);
        cypherStrAppendf(&o, " AS \"%s\"", zQ ? zQ : "");
        sqlite3_free(zQ);
      }else{
        cypherStrAppendf(&o, " AS o%d", i);
      }
    }
  }
  if( n==0 ) cypherStrAppend(&o, "1 AS c0", -1);

  if( t->pPreWhere ){
    /* WITH ... WHERE without aggregation, DISTINCT, SKIP or LIMIT filters
    ** the rows before they are projected, and may use both the new names
    ** and the variables in scope before WITH. */
    CypherStr w;
    cypherStrInit(&w);
    t->pAliasProj = pj;
    t->nAliasScope = t->nVar;
    emitPred(t, &w, t->pPreWhere);
    t->pAliasProj = 0;
    blkWhere(t, strZ(&w));
    cypherStrFree(&w);
  }

  /* GROUP BY, ORDER BY, LIMIT go in tail; the FROM is emitted last so
  ** that it has every join they use. */
  if( bAgg ){
    for(i=0; i<n; i++){
      if( a[i].bAgg ) continue;
      /* By position: the grouping key is the output column itself. */
      cypherStrAppendf(&tail, "%s%d", nGroup ? ", " : " GROUP BY ", i+1);
      nGroup++;
    }
  }
  if( pj->pOrderBy && pj->pOrderBy->nExpr>0 && !bAgg ){
    for(i=0; i<pj->pOrderBy->nExpr; i++){
      if( containsAgg(pj->pOrderBy->apExpr[i]) ){
        cypherParseError(t->p,
          "Invalid use of aggregating function in ORDER BY: the projection does not aggregate");
        cypherStrFree(&o);
        cypherStrFree(&tail);
        return 0;
      }
    }
  }
  if( pj->pOrderBy && pj->pOrderBy->nExpr>0 ){
    t->pAliasProj = pj;
    t->nAliasScope = t->nVar;
    cypherStrAppend(&tail, " ORDER BY ", -1);
    for(i=0; i<pj->pOrderBy->nExpr; i++){
      CypherExpr *e = pj->pOrderBy->apExpr[i];
      Var *v = exprVar(t, e);
      if( i ) cypherStrAppend(&tail, ", ", 2);
      {
        /* Values of different types sort in Cypher's order of types; null
        ** sorts after everything else (cypher_orderkey encodes NULL as 0x7f,
        ** so plain ASC/DESC puts NULL last/first and lets SQLite walk a
        ** cypher_orderkey(...) index in order without sorting). */
        if( isEntity(v) ){
          const char *zDir = pj->aOrderDir && pj->aOrderDir[i]<0 ? " DESC NULLS FIRST" : " NULLS LAST";
          cypherStrAppendf(&tail, "%s.id%s", v->zAlias, zDir);
        }else{
          const char *zDir = pj->aOrderDir && pj->aOrderDir[i]<0 ? " DESC" : "";
          char *x = 0;
          if( e->eOp==CYPH_EXPR_PROP ){
            Var *vp = exprVar(t, e->pLeft);
            if( isEntity(vp) && !(t->bDeleted && vp->zLazy && vp->zSlot)
             && hasPropColumn(t, vp->eKind==VK_REL, e->zStr) ){
              x = tPrintf(t, "%s.\"prop_%w\"", vp->zAlias, e->zStr);
            }
          }
          if( x==0 ) x = exprSql(t, e);
          cypherStrAppendf(&tail, "cypher_orderkey(%s)%s", x, zDir);
        }
      }
    }
    t->pAliasProj = 0;
  }else if( eMode==2 && !bAgg && !pj->bDistinct ){
    cypherStrAppend(&tail, " ORDER BY s.rid", -1);
  }
  if( pj->pLimit || pj->pSkip ){
    char *zLimit = pj->pLimit ? limitExpr(t, pj->pLimit, "LIMIT") : "-1";
    char *zSkip = pj->pSkip ? limitExpr(t, pj->pSkip, "SKIP") : 0;
    cypherStrAppendf(&tail, " LIMIT %s", zLimit ? zLimit : "0");
    if( zSkip ) cypherStrAppendf(&tail, " OFFSET %s", zSkip);
  }
  emitBlock(t, &o);
  cypherStrAppend(&o, strZ(&tail), tail.n);
  cypherStrFree(&tail);
  return strTake(t, &o);
}

static void compileWith(Translator *t, CypherProjList *pj){
  PItem *a = 0;
  Col *aCol;
  int n, nBase, i, nTypeExtra = 0;
  char *zSel;
  if( t->bSubqExpr ){
    /* Inside EXISTS / COUNT / COLLECT { ... }, WITH cannot shadow a variable
    ** from the enclosing query with a different expression. */
    for(i=0; i<pj->nItem; i++){
      CypherProj *it = pj->apItem[i];
      if( it->zAlias ){
        int k;
        int bSameVar = it->pExpr && it->pExpr->eOp==CYPH_EXPR_VAR
                       && strcmp(it->pExpr->zStr, it->zAlias)==0;
        if( !bSameVar ){
          for(k=0; k<t->nOuterSubq; k++){
            if( strcmp(t->apOuterSubq[k]->zName, it->zAlias)==0 ){
              cypherParseError(t->p, "Variable `%s` already declared", it->zAlias);
              return;
            }
          }
        }
      }
    }
  }
  n = buildItems(t, pj, 1, &a);
  if( tFailed(t) ) return;
  if( t->nCall>0 ){
    /* Inside CALL { }, the enclosing query's variables (including the row
    ** tag) travel along unseen, so the results stay with their outer row. */
    PItem *a2 = (PItem*)cypherAlloc(t->p, sizeof(PItem)*(n + t->nVar + 1));
    int k;
    if( a2==0 ) return;
    memcpy(a2, a, sizeof(PItem)*n);
    a = a2;
    for(k=0; k<t->nVar; k++){
      Var *v = t->apVar[k];
      int j, bDup = 0;
      if( !v->bOuter || !isCarried(v) ) continue;
      for(j=0; j<n; j++) if( a[j].pVar==v || (a[j].pExpr && a[j].pExpr->eOp==CYPH_EXPR_VAR
                                               && strcmp(a[j].pExpr->zStr, v->zName)==0) ) bDup = 1;
      if( bDup ) continue;
      memset(&a[n], 0, sizeof(PItem));
      a[n].zName = v->zName;
      a[n].pCarry = v;
      n++;
    }
  }
  nBase = n;
  for(i=0; i<nBase; i++){
    Var *rv = a[i].pCarry ? a[i].pCarry : a[i].pVar;
    if( rv && rv->eKind==VK_REL && rv->zRelTypeVar ) nTypeExtra++;
  }
  if( nTypeExtra>0 ){
    PItem *a2 = (PItem*)cypherAlloc(t->p, sizeof(PItem)*(nBase + nTypeExtra + 1));
    if( a2==0 ) return;
    memcpy(a2, a, sizeof(PItem)*nBase);
    a = a2;
  }
  /* Hidden bookkeeping values do not survive WITH. */
  aCol = (Col*)cypherAlloc(t->p, sizeof(Col)*(nBase + nTypeExtra + 1));
  if( aCol==0 ) return;
  for(i=0; i<nBase; i++){
    Var *rv = a[i].pCarry ? a[i].pCarry : a[i].pVar;
    aCol[i].zName = a[i].zName;
    if( a[i].pCarry ){
      aCol[i].eKind = a[i].pCarry->eKind;
      aCol[i].bHidden = a[i].pCarry->bHidden;
      aCol[i].bNotNode = a[i].pCarry->bNotNode;
      aCol[i].bPath = a[i].pCarry->zPathLength!=0;
      aCol[i].bShadow = 1;
      aCol[i].bOuter = 1;
    }else{
      aCol[i].eKind = a[i].pVar ? a[i].pVar->eKind : VK_VALUE;
      if( a[i].pVar==0 ){
        Var *v = exprVar(t, a[i].pExpr);
        aCol[i].bNotNode = exprNotNode(t, a[i].pExpr);
        aCol[i].bPath = v && v->zPathLength;
      }
      if( a[i].pVar && a[i].pVar->bOuter ) aCol[i].bOuter = 1;
    }
    if( rv && rv->eKind==VK_REL && rv->zRelTypeVar ){
      Var *vt = scopeFindAny(t, rv->zRelTypeVar);
      if( vt ){
        int j, bHave = 0;
        for(j=0; j<n; j++){
          if( strcmp(a[j].zName, rv->zRelTypeVar)==0 ){ bHave = 1; break; }
        }
        if( !bHave ){
          int iCol = n++;
          memset(&a[iCol], 0, sizeof(PItem));
          a[iCol].zName = rv->zRelTypeVar;
          a[iCol].zRaw = vt->zSlot ? vt->zSlot : vt->zAlias;
          aCol[iCol].zName = rv->zRelTypeVar;
          aCol[iCol].eKind = VK_VALUE;
          aCol[iCol].bHidden = 1;
          aCol[iCol].bShadow = aCol[i].bShadow;
          aCol[iCol].bOuter = aCol[i].bOuter;
        }
        aCol[i].zRelTypeVar = rv->zRelTypeVar;
      }
    }
  }
  {
    int bAgg = 0;
    for(i=0; i<nBase; i++) bAgg |= a[i].bAgg;
    if( pj->pWhere && !bAgg && !pj->pSkip && !pj->pLimit
     && (!pj->bDistinct || whereUsesOnlyProjected(pj->pWhere, a, nBase)) ){
      t->pPreWhere = pj->pWhere;
    }
  }
  zSel = projSelect(t, pj, a, n, 0);
  if( t->pPreWhere ){
    t->pPreWhere = 0;
    if( tFailed(t) ) return;
    stageFrom(t, zSel, aCol, n);
    if( t->bSubqExpr ){
      for(i=0; i<t->nOuterSubq; i++){
        if( scopeLookup(t, t->apOuterSubq[i]->zName)==0 ){
          scopeAppendVar(t, t->apOuterSubq[i]);
        }
      }
    }
    return;
  }
  if( tFailed(t) ) return;
  stageFrom(t, zSel, aCol, n);
  if( t->bSubqExpr ){
    for(i=0; i<t->nOuterSubq; i++){
      if( scopeLookup(t, t->apOuterSubq[i]->zName)==0 ){
        scopeAppendVar(t, t->apOuterSubq[i]);
      }
    }
  }
  if( pj->pWhere ){
    blkWhere(t, predSql(t, pj->pWhere));
    if( t->bWrite ) t->bDirty = 1;
  }
}

/* --------------------------------------------------------------- */
/* Reading clauses                                                  */
/* --------------------------------------------------------------- */

static void compileMatch(Translator *t, CypherClause *c){
  matchPatterns(t, c->apPattern, c->nPattern, c->pWhere);
  if( t->bWrite ) t->bDirty = 1;
}

/* MANDATORY MATCH: like MATCH, but a row that finds no match is an error
** instead of being dropped. The check runs as its own step of a script
** (a query with MANDATORY MATCH is compiled like a write): in one SELECT,
** SQLite could skip it when a table joined later is empty. */
static void compileMandatory(Translator *t, CypherClause *c){
  char *zSub = existsSubquery(t, c->apPattern, c->nPattern, c->pWhere);
  blkWhere(t, tPrintf(t, "CASE WHEN EXISTS (%s) THEN 1 ELSE"
      " cypher_raise('EntityNotFound: MANDATORY MATCH found no match') END", zSub));
  if( t->bWrite ) t->bDirty = 1;
  materialize(t);
  compileMatch(t, c);
}

/*
** OPTIONAL MATCH: the rows that match, plus, for each row that does not,
** that row with the new variables set to NULL.
*/
static void compileOptionalCore(Translator *t, CypherPattern **ap, int nPat,
                                CypherExpr *pWhere, Var *pFlag){
  CypherStr from0, where0;
  int nVar0 = t->nVar;
  Col *aCol;
  Var **apVar;
  int nCol, nOld = 0, i;
  char *zA, *zB, *zNot;
  CypherStr sel;

  flushLazy(t, 1);
  cypherStrInit(&from0);
  cypherStrInit(&where0);
  cypherStrAppend(&from0, strZ(&t->from), t->from.n);
  cypherStrAppend(&where0, strZ(&t->where), t->where.n);
  for(i=0; i<nVar0; i++) if( isCarried(t->apVar[i]) ) nOld++;

  /* Rows that match. */
  if( pFlag ) pFlag->zAlias = "0";
  matchPatterns(t, ap, nPat, pWhere);
  nCol = carriedCols(t, &aCol, &apVar);
  zA = selectCarried(t, apVar, nCol, 0);

  /* Rows that do not: the old variables, NULL for the new ones. */
  t->nVar = nVar0;
  strSet(&t->from, strZ(&from0));
  strSet(&t->where, strZ(&where0));
  cypherStrFree(&from0);
  cypherStrFree(&where0);
  zNot = tPrintf(t, "NOT EXISTS (%s)", existsSubquery(t, ap, nPat, pWhere));
  if( pFlag ) pFlag->zAlias = "1";
  cypherStrInit(&sel);
  cypherStrAppend(&sel, "SELECT ", -1);
  for(i=0; i<nCol; i++){
    if( i ) cypherStrAppend(&sel, ", ", 2);
    if( i<nOld ){
      emitCarry(&sel, apVar[i]);
    }else{
      cypherStrAppend(&sel, "NULL", 4);
    }
    cypherStrAppendf(&sel, " AS c%d", i);
  }
  if( nCol==0 ) cypherStrAppend(&sel, "1 AS c0", -1);
  emitBlockFiltered(t, &sel, zNot);
  zB = strTake(t, &sel);
  if( tFailed(t) ) return;
  stageFrom(t, tPrintf(t, "%s UNION ALL %s", zA, zB), aCol, nCol);
}

static void compileOptional(Translator *t, CypherClause *c){
  compileOptionalCore(t, c->apPattern, c->nPattern, c->pWhere, 0);
}

static void compileUnwind(Translator *t, CypherClause *c){
  const char *zU = newAlias(t, "u");
  CypherExpr *e = c->pUnwindExpr;
  if( scopeLookup(t, c->zUnwindAlias) ){
    cypherParseError(t->p, "Variable `%s` already declared", c->zUnwindAlias);
    return;
  }
  if( e && e->eOp==CYPH_EXPR_FUNC && e->iOp==0
   && sqlite3_stricmp(e->zStr, "range")==0 && (nArg(e)==2 || nArg(e)==3) ){
    CypherStr args;
    Var *v;
    cypherStrInit(&args);
    emitArgs(t, &args, e, 0);
    blkJoin(t, tPrintf(t, "cypher_range_each(%s) %s", strZ(&args), zU));
    cypherStrFree(&args);
    v = scopeAdd(t, c->zUnwindAlias, tPrintf(t, "%s.value", zU), VK_VALUE);
    if( v ) v->bNotNode = 1;
  }else{
    /* a list keeps temporals, floats and NaN as they are */
    char *elem = tPrintf(t, "cypher_elem(%s.type,%s.value)", zU, zU);
    blkJoin(t, tPrintf(t, "json_each(cypher_list(%s)) %s", exprSql(t, e), zU));
    scopeAdd(t, c->zUnwindAlias, elem, VK_VALUE);
  }
  if( t->bWrite ) t->bDirty = 1;
}

/* LOAD CSV ... AS row: one row per CSV record, read by the table-valued
** function cypher_csv_rows() (see cypher_csv.c), which yields each record
** as a JSON array of strings or, WITH HEADERS, a JSON object. */
static void compileLoadCsv(Translator *t, CypherClause *c){
  const char *zU = newAlias(t, "csv");
  char zDelim[2];
  char *x;
  Var *v;
  if( scopeLookup(t, c->zUnwindAlias) ){
    cypherParseError(t->p, "Variable `%s` already declared", c->zUnwindAlias);
    return;
  }
  x = exprSql(t, c->pUnwindExpr);
  zDelim[0] = c->cCsvDelim;
  zDelim[1] = 0;
  blkJoin(t, tPrintf(t, "cypher_csv_rows(%s,%d,'%q') %s", x, c->bCsvHeaders, zDelim, zU));
  v = scopeAdd(t, c->zUnwindAlias, tPrintf(t, "cypher_elem('%s',%s.value)",
               c->bCsvHeaders ? "object" : "array", zU), VK_VALUE);
  if( v ) v->bNotNode = 1;
  if( t->bWrite ) t->bDirty = 1;
}

/* --------------------------------------------------------------- */
/* Writing clauses (write mode only)                                */
/* --------------------------------------------------------------- */

static int newSlot(Translator *t){
  if( t->nSlot >= CYPHER_NSLOT ){
    cypherParseError(t->p, "too many variables (more than %d)", CYPHER_NSLOT);
    return 0;
  }
  if( t->nSlot+1 > t->nSlotMax ) t->nSlotMax = t->nSlot+1;
  return t->nSlot++;
}

/* Properties JSON for a CREATE: the map without its null entries. */
static char *createProps(Translator *t, CypherExpr *pProps){
  if( pProps==0 ) return "'{}'";
  return tPrintf(t, "json_patch('{}',%s)", exprSql(t, pProps));
}

/* Record, for each row passing zFilter, the id of the row it inserted
** into zTable (the inserts were made in rid order). */
static void assignIds(Translator *t, int iSlot, const char *zTable, const char *zFilter){
  cypherStrAppendf(&t->script,
    "UPDATE temp.cypher_rows AS u SET c%d = x.nid FROM (SELECT s.rid AS rid,"
    " (SELECT max(id) FROM %s) - count(*) OVER () + row_number() OVER (ORDER BY s.rid) AS nid"
    " FROM temp.cypher_rows s%s%s) AS x WHERE x.rid = u.rid; ",
    iSlot, zTable, zFilter ? " WHERE " : "", zFilter ? zFilter : "");
}

static int inList(const char *z, char **az, int n){
  int i;
  if( z==0 ) return 0;
  for(i=0; i<n; i++) if( strcmp(az[i], z)==0 ) return 1;
  return 0;
}

static void setItems(Translator*, CypherSetItem**, int, const char*);

/* A repeated name in one new MERGE pattern denotes the same node.
** Apply any extra predicates to that node on the rows that create it. */
static void mergeRepeatedNode(Translator *t, CypherNodePat *first, CypherNodePat *n,
                              const char *zSlot, const char *zFilter){
  CypherSetItem item = {0}, *one = &item;
  CypherExpr *props = n->pProps;
  int k;
  item.zVar = n->zVar;
  item.eKind = 2;
  for(k=0; k<n->nLabel; k++){
    item.zLabel = n->azLabels[k];
    if( !inList(item.zLabel, first->azLabels, first->nLabel) ) setItems(t, &one, 1, zFilter);
  }
  if( props && props->pList->nExpr ){
    CypherStr check;
    cypherStrInit(&check);
    for(k=0; k<props->pList->nExpr; k++){
      const char *key = props->azKeys[k];
      const char *old = tPrintf(t, "cypher_get(prev.properties,'%q')", key);
      cypherStrAppendf(&check,
        "SELECT cypher_raise('ConstraintVerificationFailed: conflicting MERGE property `%q`')", key);
      emitBlockFiltered(t, &check, tPrintf(t,
        "(%s) AND EXISTS (SELECT 1 FROM cypher_nodes prev WHERE prev.id=%s"
        " AND %s IS NOT NULL AND NOT cypher_eq(%s,%s))",
        zFilter, zSlot, old, old, exprSql(t, props->pList->apExpr[k])));
      cypherStrAppend(&check, "; ", -1);
    }
    cypherStrAppend(&t->script, strZ(&check), check.n);
    cypherStrFree(&check);
    item.eKind = 3;
    item.pValue = props;
    setItems(t, &one, 1, zFilter);
  }
}

/* Bind a fixed-length path from the stored node and relationship ids. */
static void bindStoredPath(Translator *t, const char *name, int nNode,
                           const char **azA, const char **azR){
  int j;
  CypherStr nodes, rels;
  cypherStrInit(&nodes);
  cypherStrInit(&rels);
  cypherStrAppend(&nodes, "json_array(", -1);
  cypherStrAppend(&rels, "json_array(", -1);
  for(j=0; j<nNode; j++){
    cypherStrAppendf(&nodes, "%s%s", j ? "," : "", azA[j]);
    if( j<nNode-1 ) cypherStrAppendf(&rels, "%s%s", j ? "," : "", azR[j]);
  }
  cypherStrAppend(&nodes, ")", 1);
  cypherStrAppend(&rels, ")", 1);
  Var *pv = scopeAdd(t, name, pathValue(t, azA[0], strZ(&nodes), strZ(&rels)), VK_VALUE);
  if( pv ){
    pv->bNotNode = 1;
    pv->zPathLength = tPrintf(t, "(CASE WHEN %s IS NOT NULL THEN %d END)", azA[0], nNode-1);
  }
  cypherStrFree(&nodes);
  cypherStrFree(&rels);
}

/*
** CREATE the patterns for each stored row passing zFilter. Variables
** named in azForce are created even though they are in scope (MERGE binds
** them to NULL first); they keep their slot.
*/
static void createPatterns(Translator *t, CypherPattern **ap, int nPat,
                           const char *zFilter, char **azForce, int nForce){
  int i, j;
  ensureStored(t);
  for(i=0; i<nPat && !tFailed(t); i++){
    CypherPattern *pat = ap[i];
    const char **azA = (const char**)cypherAlloc(t->p, sizeof(char*)*(pat->nNode+1));
    const char **azR = (const char**)cypherAlloc(t->p, sizeof(char*)*(pat->nNode+1));
    if( azA==0 || azR==0 ) return;
    if( pat->zPathVar && scopeLookup(t, pat->zPathVar) ){
      cypherParseError(t->p, "Variable `%s` already declared", pat->zPathVar);
      return;
    }
    for(j=0; j<pat->nNode && !tFailed(t); j++){
      CypherNodePat *n = pat->apNode[j];
      Var *v = n->zVar ? scopeLookup(t, n->zVar) : 0;
      int bForce = inList(n->zVar, azForce, nForce);
      CypherStr ins;
      int k, iSlot;
      if( bForce ){
        for(k=0; k<j; k++){
          if( pat->apNode[k]->zVar && strcmp(pat->apNode[k]->zVar, n->zVar)==0 ){
            azA[j] = azA[k];
            mergeRepeatedNode(t, pat->apNode[k], n, azA[j], zFilter);
            break;
          }
        }
        if( k<j ) continue;
      }
      if( v && !bForce ){
        if( v->eKind==VK_NODE ){
          if( n->nLabel>0 || n->pProps || pat->nNode==1 ){
            cypherParseError(t->p, "Variable `%s` already declared", n->zVar);
            return;
          }
          azA[j] = v->zSlot;
          continue;
        }
        if( v->eKind==VK_VALUE && !v->bNotNode && v->zSlot
         && n->nLabel==0 && n->pProps==0 && pat->nNode>1 ){
          cypherStrAppendf(&t->script,
            "SELECT cypher_raise('TypeError: CREATE expects a node, but got '"
            "||cypher_valuetype(cypher_unpack(%s))) FROM temp.cypher_rows s"
            " WHERE %s AND cypher_valuetype(cypher_unpack(%s)) <> 'NODE NOT NULL'; ",
            v->zSlot, zFilter ? zFilter : "1", v->zSlot);
          azA[j] = tPrintf(t, "json_extract(cypher_unpack(%s),'$._id')", v->zSlot);
          continue;
        }
        cypherParseError(t->p, "Variable `%s` already declared", n->zVar);
        return;
      }
      /* Insert one node per row. */
      cypherStrInit(&ins);
      cypherStrAppend(&ins, "INSERT INTO cypher_nodes(labels, properties) SELECT json_array(", -1);
      for(k=0; k<n->nLabel; k++){
        if( k ) cypherStrAppend(&ins, ",", 1);
        cypherStrAppendQuoted(&ins, n->azLabels[k], -1);
      }
      cypherStrAppendf(&ins, "), %s", createProps(t, n->pProps));
      emitBlockFiltered(t, &ins, zFilter);
      cypherStrAppend(&ins, " ORDER BY s.rid; ", -1);
      cypherStrAppend(&t->script, strZ(&ins), ins.n);
      cypherStrFree(&ins);
      if( bForce ){
        iSlot = v->iSlot;
      }else{
        const char *zA = newAlias(t, "n");
        iSlot = newSlot(t);
        v = scopeAdd(t, n->zVar, zA, VK_NODE);
        if( v ){
          v->iSlot = iSlot;
          v->zSlot = tPrintf(t, "s.c%d", iSlot);
          v->zLazy = tPrintf(t, " LEFT JOIN cypher_nodes %s ON %s.id = s.c%d", zA, zA, iSlot);
          v->iBlock = t->iBlock;
          v->bUsed = 0;
        }
      }
      azA[j] = tPrintf(t, "s.c%d", iSlot);
      assignIds(t, iSlot, "cypher_nodes", zFilter);
    }
    for(j=0; j<pat->nNode-1 && !tFailed(t); j++){
      CypherRelPat *rel = pat->apRel[j];
      const char *zSrc, *zDst;
      CypherStr ins;
      Var *v = rel->zVar ? scopeLookup(t, rel->zVar) : 0;
      int bForce = inList(rel->zVar, azForce, nForce);
      if( rel->bVarLen ){
        cypherParseError(t->p, "CREATE cannot use variable-length relationships");
        return;
      }
      if( rel->nType!=1 ){
        cypherParseError(t->p, "A relationship in CREATE must have exactly one type");
        return;
      }
      if( rel->eDir==0 && azForce==0 ){
        cypherParseError(t->p, "A relationship in CREATE must have a direction");
        return;
      }
      /* MERGE (a)-[:R]-(b) creates a->b when neither direction exists. */
      if( v && !bForce ){
        cypherParseError(t->p, "Variable `%s` already declared", rel->zVar);
        return;
      }
      if( rel->eDir==-1 ){ zSrc = azA[j+1]; zDst = azA[j]; }
      else               { zSrc = azA[j];   zDst = azA[j+1]; }
      cypherStrInit(&ins);
      cypherStrAppendf(&ins,
        "INSERT INTO cypher_edges(src, dst, type, properties) SELECT %s, %s, ",
        zSrc, zDst);
      cypherStrAppendQuoted(&ins, rel->azTypes[0], -1);
      cypherStrAppendf(&ins, ", %s", createProps(t, rel->pProps));
      emitBlockFiltered(t, &ins, zFilter);
      cypherStrAppend(&ins, " ORDER BY s.rid; ", -1);
      cypherStrAppend(&t->script, strZ(&ins), ins.n);
      cypherStrFree(&ins);
      if( rel->zVar || pat->zPathVar ){
        int iSlot;
        if( bForce ){
          iSlot = v->iSlot;
        }else{
          const char *zA = newAlias(t, "r");
          iSlot = newSlot(t);
          v = scopeAdd(t, rel->zVar, zA, VK_REL);
          if( v ){
            v->iSlot = iSlot;
            v->zSlot = tPrintf(t, "s.c%d", iSlot);
            v->zLazy = tPrintf(t, " LEFT JOIN cypher_edges %s ON %s.id = s.c%d", zA, zA, iSlot);
            v->iBlock = t->iBlock;
            v->bUsed = 0;
          }
        }
        assignIds(t, iSlot, "cypher_edges", zFilter);
        azR[j] = tPrintf(t, "s.c%d", iSlot);
      }
    }
    if( pat->zPathVar && !tFailed(t) ){
      bindStoredPath(t, pat->zPathVar, pat->nNode, azA, azR);
    }
  }
}

/* " WHERE <zFilter>" or "" */
static char *whereFilter(Translator *t, const char *zFilter){
  return zFilter ? tPrintf(t, " WHERE %s", zFilter) : "";
}

/*
** A value variable that holds node or relationship values (FOREACH (n IN
** nodes(p) | ...), UNWIND collect(n) AS n): store their ids in two new
** slots, and return node and relationship variables for them.
*/
static void entityVarsFor(Translator *t, Var *v, Var **pvNode, Var **pvRel){
  int k;
  for(k=0; k<2; k++){
    int iSlot = newSlot(t);
    const char *zA = newAlias(t, k ? "r" : "n");
    char *zName = tPrintf(t, " %s_%s", k ? "rel" : "node", zA);
    Var *e;
    CypherStr q;
    cypherStrInit(&q);
    cypherStrAppendf(&q,
      "UPDATE temp.cypher_rows AS u SET c%d = (SELECT CASE WHEN json_type(%s,'$.%s') IS NOT NULL"
      " THEN json_extract(%s,'$._id') END", iSlot, v->zAlias, k ? "_type" : "_labels", v->zAlias);
    emitBlockFiltered(t, &q, "s.rid = u.rid");
    cypherStrAppend(&q, "); ", 2);
    cypherStrAppend(&t->script, strZ(&q), q.n);
    cypherStrFree(&q);
    e = scopeAdd(t, zName, zA, k ? VK_REL : VK_NODE);
    if( e==0 ) return;
    e->bHidden = 1;
    e->iSlot = iSlot;
    e->zSlot = tPrintf(t, "s.c%d", iSlot);
    e->zLazy = tPrintf(t, " LEFT JOIN %s %s ON %s.id = s.c%d",
                       k ? "cypher_edges" : "cypher_nodes", zA, zA, iSlot);
    e->iBlock = t->iBlock;
    if( k ) *pvRel = e; else *pvNode = e;
  }
}

/* Apply SET or REMOVE items to the stored rows that pass zFilter. */
static void setItems(Translator *t, CypherSetItem **ap, int n, const char *zFilter){
  int i;
  ensureStored(t);
  for(i=0; i<n && !tFailed(t); i++){
    CypherSetItem *si = ap[i];
    Var *v = scopeLookup(t, si->zVar);
    const char *zTbl;
    char *zIds;
    if( v==0 ){
      cypherParseError(t->p, "Variable `%s` not defined", si->zVar);
      return;
    }
    if( v->eKind==VK_VALUE ){
      /* a node or relationship value: apply the item to the ids it holds */
      Var *vn = 0, *vr = 0;
      CypherSetItem tmp = *si, *pTmp = &tmp;
      entityVarsFor(t, v, &vn, &vr);
      if( vn==0 || vr==0 ) return;
      tmp.zVar = vn->zName;
      setItems(t, &pTmp, 1, zFilter);
      if( si->eKind!=2 && si->eKind!=5 ){
        tmp.zVar = vr->zName;
        setItems(t, &pTmp, 1, zFilter);
      }
      /* A materialized entity value still holds its old properties. Read
      ** the updated entity by id for every row carrying this variable. */
      if( v->iSlot>=0 ){
        cypherStrAppendf(&t->script,
          "UPDATE temp.cypher_rows AS s SET c%d = coalesce("
          "(SELECT cypher_node(id,labels,properties) FROM cypher_nodes WHERE id=s.c%d),"
          "(SELECT cypher_rel(id,type,src,dst,properties) FROM cypher_edges WHERE id=s.c%d),"
          "s.c%d) WHERE s.c%d IS NOT NULL OR s.c%d IS NOT NULL; ",
          v->iSlot, vn->iSlot, vr->iSlot, v->iSlot, vn->iSlot, vr->iSlot);
      }
      scopeDrop(t, vr);
      scopeDrop(t, vn);
      continue;
    }
    if( !isEntity(v) || v->iSlot<0 ){
      cypherParseError(t->p, "Type mismatch: `%s` is not a node or relationship", si->zVar);
      return;
    }
    zTbl = v->eKind==VK_NODE ? "cypher_nodes" : "cypher_edges";
    zIds = tPrintf(t, "(SELECT s.c%d FROM temp.cypher_rows s%s)", v->iSlot,
                   whereFilter(t, zFilter));
    if( (si->eKind==2 || si->eKind==5) && v->eKind!=VK_NODE ){
      cypherParseError(t->p, "Only nodes have labels");
      return;
    }
    if( si->eKind==0 || si->eKind==1 || si->eKind==3 ){
      /* The new value of each target, computed from the first stored row
      ** that holds it, as the target is updated, so that a value can read
      ** what an earlier target's update wrote. temp.cypher_keys maps each
      ** target's id to that row's rid, both primary keys: finding the row
      ** by the target's id in temp.cypher_rows instead scans the stored
      ** rows once per target, which is quadratic. (UPDATE ... FROM would
      ** compute every value before writing any, which changes results.) */
      CypherStr val;
      Var *vv = exprVar(t, si->pValue);
      cypherStrAppendf(&t->script,
        "DELETE FROM temp.cypher_keys; INSERT OR IGNORE INTO temp.cypher_keys(id, rid)"
        " SELECT s.c%d, s.rid FROM temp.cypher_rows s WHERE s.c%d IS NOT NULL%s%s"
        " ORDER BY s.rid; ",
        v->iSlot, v->iSlot, zFilter ? " AND " : "", zFilter ? zFilter : "");
      cypherStrInit(&val);
      cypherStrAppend(&val, "json((SELECT json_quote(", -1);
      if( si->eKind!=0 && isEntity(vv) ){
        cypherStrAppendf(&val, "json(%s.properties)", vv->zAlias);
      }else{
        /* n.key = x: x must be a valid property value. n = x, n += x: a
        ** map given as JSON text (a parameter) is read as a map. */
        cypherStrAppend(&val, si->eKind!=0 ? "json(" : "cypher_propvalue(", -1);
        emitExpr(t, &val, si->pValue);
        cypherStrAppend(&val, ")", 1);
      }
      cypherStrAppend(&val, ")", 1);
      emitBlockFiltered(t, &val, "s.rid = (SELECT k.rid FROM temp.cypher_keys k WHERE k.id = tgt.id)");
      cypherStrAppend(&val, "))", -1);
      zIds = "(SELECT k.id FROM temp.cypher_keys k)";
      if( si->eKind==0 ){
        cypherStrAppendf(&t->script,
          "UPDATE %s AS tgt SET properties = json_patch(tgt.properties, json_object('%q', %s))"
          " WHERE tgt.id IN %s; ", zTbl, si->zProp, strZ(&val), zIds);
      }else if( si->eKind==1 ){
        cypherStrAppendf(&t->script,
          "UPDATE %s AS tgt SET properties = json_patch('{}', %s)"
          " WHERE tgt.id IN %s; ", zTbl, strZ(&val), zIds);
      }else{
        cypherStrAppendf(&t->script,
          "UPDATE %s AS tgt SET properties = json_patch(tgt.properties, %s)"
          " WHERE tgt.id IN %s; ", zTbl, strZ(&val), zIds);
      }
      cypherStrFree(&val);
    }else if( si->eKind==2 ){
      char *zL = si->zLabel ? tPrintf(t, "'%q'", si->zLabel) : exprSql(t, si->pValue);
      cypherStrAppendf(&t->script,
        "UPDATE cypher_nodes SET labels = json_insert(labels,'$[#]',%s)"
        " WHERE id IN %s AND NOT cypher_has_label(labels,%s); ",
        zL, zIds, zL);
    }else if( si->eKind==4 ){
      cypherStrAppendf(&t->script,
        "UPDATE %s SET properties = json_remove(properties,%s) WHERE id IN %s; ",
        zTbl, keyPath(t, si->zProp), zIds);
    }else if( si->eKind==5 ){
      char *zL = si->zLabel ? tPrintf(t, "'%q'", si->zLabel) : exprSql(t, si->pValue);
      cypherStrAppendf(&t->script,
        "UPDATE cypher_nodes SET labels = (SELECT json_group_array(value) FROM json_each(labels)"
        " WHERE value <> %s) WHERE id IN %s AND cypher_has_label(labels,%s); ",
        zL, zIds, zL);
    }
  }
}

/* Can a DELETE target of this form hold a node, relationship or path?
** Literals, arithmetic, comparisons and the like never do, and are
** rejected when the query is compiled, as openCypher requires. */
static int deletableExpr(CypherExpr *e){
  switch( e->eOp ){
    case CYPH_EXPR_VAR:  case CYPH_EXPR_PARAM: case CYPH_EXPR_PROP:
    case CYPH_EXPR_FUNC: case CYPH_EXPR_CASE:  case CYPH_EXPR_INDEX:
    case CYPH_EXPR_REDUCE:
      return 1;
  }
  return 0;
}

static void compileDelete(Translator *t, CypherClause *c){
  int i, nTarget, bHasValue = 0;
  int bDetach = c->eClause==CYPH_CLAUSE_DETACH_DELETE;
  char **azNodes = 0, **azRels = 0;   /* direct entity targets when bHasValue==0 */
  ensureStored(t);
  if( c->pDelTargets==0 ) return;
  nTarget = c->pDelTargets->nExpr;
  for(i=0; i<nTarget; i++){
    CypherExpr *e = c->pDelTargets->apExpr[i];
    Var *v = e->eOp==CYPH_EXPR_VAR ? scopeLookup(t, e->zStr) : 0;
    if( e->eOp==CYPH_EXPR_NULL ) continue;
    if( e->eOp==CYPH_EXPR_VAR && v==0 ){
      cypherParseError(t->p, "Variable `%s` not defined", e->zStr);
      return;
    }
    if( !deletableExpr(e) ){
      cypherParseError(t->p,
        "InvalidArgumentType: DELETE expects a node, relationship or path");
      return;
    }
    if( containsAgg(e) ){
      /* would be computed per row, not over the rows */
      cypherParseError(t->p,
        "InvalidAggregation: DELETE cannot use an aggregating function");
      return;
    }
    if( !isEntity(v) ) bHasValue = 1;
  }
  if( bHasValue ){
    /* Extract distinct (kind, id) targets into temp.cypher_del in one pass
    ** (kind 1 = node, kind 2 = relationship), validating types via
    ** cypher_del_each() without copying or re-parsing JSON per delete step. */
    t->bNeedDel = 1;
    cypherStrAppend(&t->script, "DELETE FROM temp.cypher_del; ", -1);
    for(i=0; i<nTarget && !tFailed(t); i++){
      CypherExpr *e = c->pDelTargets->apExpr[i];
      Var *v = e->eOp==CYPH_EXPR_VAR ? scopeLookup(t, e->zStr) : 0;
      if( e->eOp==CYPH_EXPR_NULL ) continue;
      if( isEntity(v) ){
        cypherStrAppendf(&t->script,
          "INSERT OR IGNORE INTO temp.cypher_del(kind,id)"
          " SELECT %d, s.c%d FROM temp.cypher_rows s WHERE s.c%d IS NOT NULL; ",
          v->eKind==VK_NODE ? 1 : 2, v->iSlot, v->iSlot);
      }else if( e->eOp==CYPH_EXPR_VAR && v && v->eKind==VK_VALUE && v->iSlot>=0 ){
        cypherStrAppendf(&t->script,
          "INSERT OR IGNORE INTO temp.cypher_del(kind,id)"
          " SELECT d.kind, d.id FROM temp.cypher_rows s, cypher_del_each(s.c%d) d; ",
          v->iSlot);
      }else{
        char *zX = exprSql(t, e);
        CypherStr q;
        if( zX==0 ) return;
        cypherStrInit(&q);
        cypherStrAppendf(&q, "SELECT cypher_pack(%s) AS v", zX);
        emitBlockFiltered(t, &q, 0);
        cypherStrAppendf(&t->script,
          "INSERT OR IGNORE INTO temp.cypher_del(kind,id)"
          " SELECT d.kind, d.id FROM (%s) q, cypher_del_each(q.v) d; ",
          strZ(&q));
        cypherStrFree(&q);
      }
    }
  }else{
    azNodes = (char**)cypherAlloc(t->p, sizeof(char*)*(nTarget+1));
    azRels = (char**)cypherAlloc(t->p, sizeof(char*)*(nTarget+1));
    if( azNodes==0 || azRels==0 ) return;
    for(i=0; i<nTarget && !tFailed(t); i++){
      CypherExpr *e = c->pDelTargets->apExpr[i];
      Var *v = e->eOp==CYPH_EXPR_VAR ? scopeLookup(t, e->zStr) : 0;
      azNodes[i] = azRels[i] = 0;
      if( e->eOp==CYPH_EXPR_NULL ) continue;
      {
        char *zIds = tPrintf(t, "(SELECT s.c%d FROM temp.cypher_rows s)", v->iSlot);
        if( v->eKind==VK_NODE ) azNodes[i] = zIds; else azRels[i] = zIds;
      }
    }
  }
  if( tFailed(t) ) return;
  /* Preserve each in-scope relationship's immutable type before deleting
  ** rows from cypher_edges, so type(r) still works after DELETE r. That
  ** costs a pass over the rows for each relationship, so only when the
  ** rest of the query may call type(). */
  if( srcCallsTypeFrom(c->zSrc) ){
    int nVar0 = t->nVar;
    for(i=0; i<nVar0; i++){
      Var *v = t->apVar[i];
      if( v->eKind==VK_REL && v->zSlot && v->zRelTypeVar==0 && !v->bAnon ){
        int iTypeSlot = newSlot(t);
        char *zTSlot, *zTName;
        Var *vt;
        if( tFailed(t) ) return;
        cypherStrAppendf(&t->script,
          "UPDATE temp.cypher_rows SET c%d = (SELECT type FROM cypher_edges WHERE id = temp.cypher_rows.c%d); ",
          iTypeSlot, v->iSlot);
        zTSlot = tPrintf(t, "s.c%d", iTypeSlot);
        zTName = tPrintf(t, " reltype%d", iTypeSlot);
        vt = scopeAdd(t, zTName, zTSlot, VK_VALUE);
        if( vt ){
          vt->bHidden = 1;
          vt->bShadow = v->bShadow;
          vt->bOuter = v->bOuter;
          vt->iSlot = iTypeSlot;
          vt->zSlot = zTSlot;
        }
        v->zRelTypeVar = zTName;
      }
    }
  }
  t->bDeleted = 1;
  /* Relationships first, so that deleting a node together with its
  ** relationships in one DELETE works without DETACH. */
  if( bHasValue ){
    /* The targets are in temp.cypher_del. "kind = (CASE WHEN EXISTS (SELECT
    ** 1 FROM cypher_edges ...) THEN k END)" selects none of them when there
    ** are no relationships at all, so the statements that only touch
    ** relationships skip reading the targets. */
    cypherStrAppend(&t->script,
      "DELETE FROM cypher_edges WHERE id IN (SELECT id FROM temp.cypher_del"
      " WHERE kind = (CASE WHEN EXISTS (SELECT 1 FROM cypher_edges LIMIT 1) THEN 2 END)); ", -1);
    if( bDetach ){
      cypherStrAppend(&t->script,
        "DELETE FROM cypher_edges WHERE src IN (SELECT id FROM temp.cypher_del"
        " WHERE kind = (CASE WHEN EXISTS (SELECT 1 FROM cypher_edges LIMIT 1) THEN 1 END))"
        " OR dst IN (SELECT id FROM temp.cypher_del"
        " WHERE kind = (CASE WHEN EXISTS (SELECT 1 FROM cypher_edges LIMIT 1) THEN 1 END)); ", -1);
    }else{
      cypherStrAppend(&t->script,
        "SELECT cypher_raise('ConstraintVerificationFailed: Cannot delete node<'||id||'>, because it still has"
        " relationships. To delete this node, you must first delete its relationships"
        " or use DETACH DELETE.') FROM cypher_nodes WHERE id IN (SELECT id FROM temp.cypher_del"
        " WHERE kind = (CASE WHEN EXISTS (SELECT 1 FROM cypher_edges LIMIT 1) THEN 1 END))"
        " AND (EXISTS (SELECT 1 FROM cypher_edges WHERE src = cypher_nodes.id) OR EXISTS"
        " (SELECT 1 FROM cypher_edges WHERE dst = cypher_nodes.id)); ", -1);
    }
    cypherStrAppend(&t->script,
      "DELETE FROM cypher_nodes WHERE id IN (SELECT id FROM temp.cypher_del WHERE kind = 1); ", -1);
  }else{
    for(i=0; i<nTarget; i++){
      if( azRels[i] ){
        cypherStrAppendf(&t->script, "DELETE FROM cypher_edges WHERE id IN %s; ", azRels[i]);
      }
    }
    for(i=0; i<nTarget; i++){
      const char *zIds = azNodes[i];
      if( zIds==0 ) continue;
      if( bDetach ){
        cypherStrAppendf(&t->script,
          "DELETE FROM cypher_edges WHERE src IN %s OR dst IN %s; ", zIds, zIds);
      }else{
        cypherStrAppendf(&t->script,
          "SELECT cypher_raise('ConstraintVerificationFailed: Cannot delete node<'||id||'>, because it still has"
          " relationships. To delete this node, you must first delete its relationships"
          " or use DETACH DELETE.') FROM cypher_nodes WHERE id IN %s AND (EXISTS"
          " (SELECT 1 FROM cypher_edges WHERE src = cypher_nodes.id) OR EXISTS"
          " (SELECT 1 FROM cypher_edges WHERE dst = cypher_nodes.id)); ", zIds);
      }
    }
    for(i=0; i<nTarget; i++){
      if( azNodes[i] ){
        cypherStrAppendf(&t->script, "DELETE FROM cypher_nodes WHERE id IN %s; ", azNodes[i]);
      }
    }
  }
}

/* Add a hidden value variable read from a new slot. */
static Var *hiddenSlot(Translator *t, const char *zName, int *piSlot){
  int iSlot = newSlot(t);
  Var *v = scopeAdd(t, zName, tPrintf(t, "cypher_value(s.c%d)", iSlot), VK_VALUE);
  if( v ){
    v->bHidden = 1;
    v->iSlot = iSlot;
    v->zSlot = tPrintf(t, "s.c%d", iSlot);
  }
  *piSlot = iSlot;
  return v;
}

/*
** openCypher forbids MERGE with a null property value: such a pattern
** never matches, so every run would create it again. NaN equals nothing
** either, so it is refused the same way. Raise if a property in the
** pattern is null or NaN on a stored row that passes zFilter (or on any
** row if zFilter is NULL). Non-null literals need no check, so a MERGE
** whose property values are all literals gets no extra statement.
*/
static void mergeNullCheck(Translator *t, CypherPattern *pat, const char *zFilter){
  CypherStr msg, cond, q;
  int i, k;
  cypherStrInit(&msg);
  cypherStrInit(&cond);
  for(i=0; i<pat->nNode*2-1; i++){
    int bRel = i&1;
    CypherExpr *pm = bRel ? pat->apRel[i/2]->pProps : pat->apNode[i/2]->pProps;
    if( pm==0 || pm->eOp!=CYPH_EXPR_MAP ) continue;
    for(k=0; k<pm->pList->nExpr; k++){
      CypherExpr *e = pm->pList->apExpr[k];
      char *z;
      if( isLit(e, "ifsblm") ) continue;
      z = exprSql(t, e);
      cypherStrAppendf(&msg, " WHEN (%s) IS NULL THEN 'SemanticError: MergeReadOwnWrites:"
          " Cannot merge %s using null property value for ''%q'''"
          " WHEN cypher_isnum(%s,1)=2 THEN 'SemanticError: MergeReadOwnWrites:"
          " Cannot merge %s using NaN property value for ''%q'''",
          z, bRel ? "relationship" : "node", pm->azKeys[k],
          z, bRel ? "relationship" : "node", pm->azKeys[k]);
      cypherStrAppendf(&cond, "%s(%s) IS NULL OR cypher_isnum(%s,1)=2", cond.n ? " OR " : "", z, z);
    }
  }
  if( cond.n ){
    cypherStrInit(&q);
    cypherStrAppendf(&q, "SELECT cypher_raise(CASE%s END)", strZ(&msg));
    emitBlockFiltered(t, &q, zFilter ? tPrintf(t, "%s AND (%s)", zFilter, strZ(&cond))
                                     : tPrintf(t, "(%s)", strZ(&cond)));
    cypherStrAppend(&q, " LIMIT 1; ", -1);
    cypherStrAppend(&t->script, strZ(&q), q.n);
    cypherStrFree(&q);
  }
  cypherStrFree(&msg);
  cypherStrFree(&cond);
}

/*
** MERGE: bind the pattern where it exists, create it where it does not.
** A hidden flag records, per row, whether the pattern was created, for
** ON CREATE SET and ON MATCH SET.
*/
static void mergePattern(Translator *t, CypherPattern *pat, int bActions){
  char **azNew = 0;
  int nNew = 0, i;
  Var *pFlag;
  char *zFlag;
  ensureStored(t);
  for(i=0; i<pat->nNode; i++){
    CypherExpr *pm = pat->apNode[i]->pProps;
    CypherExpr *pr = i<pat->nNode-1 ? pat->apRel[i]->pProps : 0;
    if( (pm && pm->eOp!=CYPH_EXPR_MAP) || (pr && pr->eOp!=CYPH_EXPR_MAP) ){
      cypherParseError(t->p, "Parameter maps cannot be used in MERGE patterns (use a literal map, e.g. {id: $id})");
      return;
    }
  }
  /* The variables this MERGE introduces. */
  azNew = (char**)cypherAlloc(t->p, sizeof(char*)*(pat->nNode*2+1));
  if( azNew==0 ) return;
  for(i=0; i<pat->nNode; i++){
    char *z = pat->apNode[i]->zVar;
    if( z && !scopeLookup(t, z) && !inList(z, azNew, nNew) ) azNew[nNew++] = z;
  }
  for(i=0; i<pat->nNode-1; i++){
    char *z = pat->apRel[i]->zVar;
    if( pat->apRel[i]->bVarLen ){
      cypherParseError(t->p, "MERGE cannot use variable-length relationships");
      return;
    }
    if( z ){
      if( scopeLookup(t, z) ){
        cypherParseError(t->p, "Variable `%s` already declared", z);
        return;
      }
      azNew[nNew++] = z;
    }
  }

  if( pat->nNode==1 && (pat->apNode[0]->zVar==0 || nNew==1) ){
    /* A single new node. Create the missing ones first, once per distinct
    ** labels and properties, so that rows wanting the same node share it;
    ** then every row matches. Nodes newer than the remembered maximum id
    ** were created. */
    CypherNodePat *n = pat->apNode[0];
    CypherStr ins, pred;
    int iMax, k;
    Var *pMax = 0;
    const char *zM, *zFrom;
    mergeNullCheck(t, pat, 0);
    if( bActions ){
      pMax = hiddenSlot(t, " merge_max", &iMax);
      if( pMax==0 ) return;
      cypherStrAppendf(&t->script,
        "UPDATE temp.cypher_rows SET c%d = (SELECT coalesce(max(id),0) FROM cypher_nodes); ",
        iMax);
    }
    {
      char *zBatchExists = indexedBatchLookup(t, n, 1);
      if( zBatchExists ){
        cypherStrInit(&ins);
        cypherStrAppend(&ins, "INSERT INTO cypher_nodes(labels, properties) SELECT DISTINCT json_array(", -1);
        for(k=0; k<n->nLabel; k++){
          if( k ) cypherStrAppend(&ins, ",", 1);
          cypherStrAppendQuoted(&ins, n->azLabels[k], -1);
        }
        cypherStrAppendf(&ins, "), %s", createProps(t, n->pProps));
        emitBlockFiltered(t, &ins, tPrintf(t, "NOT EXISTS (%s)", zBatchExists));
        cypherStrAppend(&ins, " ORDER BY s.rid; ", -1);
        cypherStrAppend(&t->script, strZ(&ins), ins.n);
        cypherStrFree(&ins);
      }else{
        const char *zPartial = 0;
        int bIndexed = 0;
        zM = newAlias(t, "m");
        cypherStrInit(&pred);
        cypherStrAppend(&pred, "1", 1);
        nodeIndexPlan(t, n, 0, &zPartial, &bIndexed);
        for(k=0; k<n->nLabel; k++){
          if( bIndexed || (zPartial && strcmp(n->azLabels[k], zPartial)==0) ){
            cypherStrAppendf(&pred, " AND cypher_has_label(%s.labels,'%q')", zM, n->azLabels[k]);
          }else{
            cypherStrAppendf(&pred, " AND %s", labelCond(t, zM, n->azLabels[k]));
          }
        }
        if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
          for(k=0; k<n->pProps->pList->nExpr; k++){
            cypherStrAppendf(&pred, " AND %s", propCond(t, 0, tPrintf(t, "%s.properties", zM),
                             n->pProps->azKeys[k], n->pProps->pList->apExpr[k]));
          }
        }
        {
          /* Each row looks its node up by key, not by reading every node. */
          char *zVal = 0, *zKeyed = keyedNodes(t, n, &zVal);
          if( zKeyed ){
            const char *zK = newAlias(t, "k");
            zFrom = tPrintf(t, "%s %s CROSS JOIN cypher_nodes %s", zKeyed, zK, zM);
            cypherStrAppendf(&pred, " AND %s.id = %s.id AND %s.k = cypher_eqkey(%s)",
                             zM, zK, zK, zVal);
          }else{
            zFrom = tPrintf(t, "cypher_nodes %s", zM);
          }
        }
        cypherStrInit(&ins);
        cypherStrAppend(&ins, "INSERT INTO cypher_nodes(labels, properties) SELECT DISTINCT json_array(", -1);
        for(k=0; k<n->nLabel; k++){
          if( k ) cypherStrAppend(&ins, ",", 1);
          cypherStrAppendQuoted(&ins, n->azLabels[k], -1);
        }
        cypherStrAppendf(&ins, "), %s", createProps(t, n->pProps));
        emitBlockFiltered(t, &ins,
            tPrintf(t, "NOT EXISTS (SELECT 1 FROM %s WHERE %s)", zFrom, strZ(&pred)));
        cypherStrAppend(&ins, " ORDER BY s.rid; ", -1);
        cypherStrAppend(&t->script, strZ(&ins), ins.n);
        cypherStrFree(&ins);
        cypherStrFree(&pred);
      }
    }
    /* Now match it. */
    matchPatterns(t, &pat, 1, 0);
    if( bActions && !tFailed(t) ){
      const char *zA = t->apVar[t->nVar-1]->zAlias;  /* the node just matched */
      const char *created = tPrintf(t,
          "(%s.id > %s AND row_number() OVER (PARTITION BY %s.id ORDER BY s.rid)=1)",
          zA, pMax->zAlias, zA);
      pFlag = scopeAdd(t, " merge_created", created, VK_VALUE);
      if( pFlag ) pFlag->bHidden = 1;
    }
    t->bDirty = 1;
    materialize(t);
    if( bActions ) scopeDrop(t, scopeFind(t, " merge_max"));
  }else{
    /* Any other pattern: match it where possible (flag 0), keep the other
    ** rows with NULLs (flag 1), then create the pattern for those. */
    pFlag = scopeAdd(t, " merge_created", "0", VK_VALUE);
    if( pFlag ) pFlag->bHidden = 1;
    compileOptionalCore(t, &pat, 1, 0, pFlag);
    if( tFailed(t) ) return;
    pFlag = scopeFind(t, " merge_created");
    zFlag = tPrintf(t, "%s = 1", pFlag->zAlias);
    /* A null property never matches, so only the rows that create the
    ** pattern can have one. */
    mergeNullCheck(t, pat, zFlag);
    if( azNew==0 ) azNew = (char**)cypherAlloc(t->p, sizeof(char*));
    {
      /* Rows that would create the same pattern (same bound nodes, same
      ** property values) create it once: the first such row (the leader)
      ** creates it, and the others take its new variables. */
      int iKey = newSlot(t), iLead = newSlot(t), k, j;
      int iF = pFlag->iSlot;
      CypherStr key, q;
      cypherStrInit(&key);
      cypherStrAppend(&key, "cypher_jarray(0", -1);
      for(k=0; k<pat->nNode; k++){
        CypherNodePat *n = pat->apNode[k];
        Var *vb = n->zVar && !inList(n->zVar, azNew, nNew) ? scopeFind(t, n->zVar) : 0;
        if( vb && isEntity(vb) ) cypherStrAppendf(&key, ",%s.id", vb->zAlias);
        if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
          for(j=0; j<n->pProps->pList->nExpr; j++){
            cypherStrAppendf(&key, ",%s", exprSql(t, n->pProps->pList->apExpr[j]));
          }
        }
        if( k<pat->nNode-1 && pat->apRel[k]->pProps && pat->apRel[k]->pProps->eOp==CYPH_EXPR_MAP ){
          CypherExpr *pm = pat->apRel[k]->pProps;
          for(j=0; j<pm->pList->nExpr; j++){
            cypherStrAppendf(&key, ",%s", exprSql(t, pm->pList->apExpr[j]));
          }
        }
      }
      cypherStrAppend(&key, ")", 1);
      cypherStrInit(&q);
      cypherStrAppendf(&q, "UPDATE temp.cypher_rows AS u SET c%d = (SELECT %s", iKey, strZ(&key));
      emitBlockFiltered(t, &q, "s.rid = u.rid");
      cypherStrAppendf(&q, ") WHERE cypher_value(u.c%d) = 1; ", iF);
      cypherStrAppendf(&q,
        "WITH leaders AS MATERIALIZED (SELECT rid, min(rid) OVER (PARTITION BY c%d) AS first_rid"
        " FROM temp.cypher_rows WHERE cypher_value(c%d)=1)"
        " UPDATE temp.cypher_rows AS u SET c%d = l.first_rid FROM leaders l WHERE u.rid=l.rid; ",
        iKey, iF, iLead);
      cypherStrAppend(&t->script, strZ(&q), q.n);
      cypherStrFree(&q);
      cypherStrFree(&key);
      createPatterns(t, &pat, 1, tPrintf(t, "%s AND s.rid = s.c%d", zFlag, iLead),
                     azNew, nNew);
      for(k=0; k<nNew; k++){
        Var *vn = scopeLookup(t, azNew[k]);
        if( vn==0 || vn->iSlot<0 ) continue;
        cypherStrAppendf(&t->script,
          "UPDATE temp.cypher_rows AS u SET c%d = (SELECT v.c%d FROM temp.cypher_rows v"
          " WHERE v.rid = u.c%d) WHERE cypher_value(u.c%d) = 1 AND u.rid <> u.c%d; ",
          vn->iSlot, vn->iSlot, iLead, iF, iLead);
      }
      if( bActions ){
        cypherStrAppendf(&t->script,
          "UPDATE temp.cypher_rows SET c%d=0 WHERE cypher_value(c%d)=1 AND rid<>c%d; ",
          iF, iF, iLead);
      }else{
        scopeDrop(t, pFlag);
      }
    }
  }
}

static char **mergeVarAt(CypherPattern *pat, int i){
  return i%2 ? &pat->apRel[i/2]->zVar : &pat->apNode[i/2]->zVar;
}

static void compileMerge(Translator *t, CypherClause *c){
  CypherPattern *original = c->apPattern[0], pat;
  const char *zPath;
  char **saved = 0;
  const char **azSlot = 0;
  Var *pFlag;
  int i, iFlag, n;
  if( original==0 || original->nNode==0 ) return;
  pat = *original;
  n = 2*pat.nNode-1;
  zPath = pat.zPathVar;
  if( zPath ){
    if( scopeLookup(t, zPath) ){
      cypherParseError(t->p, "Variable `%s` already declared", zPath);
      return;
    }
    for(i=0; i<n; i++){
      const char *z = *mergeVarAt(&pat, i);
      if( z && strcmp(z, zPath)==0 ){
        cypherParseError(t->p, "Variable `%s` already declared", zPath);
        return;
      }
    }
    saved = (char**)cypherAlloc(t->p, sizeof(*saved)*(size_t)n);
    azSlot = (const char**)cypherAlloc(t->p, sizeof(*azSlot)*(size_t)n);
    if( !saved || !azSlot ) return;
    /* The match and create branches must carry the same ids, including
    ** anonymous components. Keep their temporary names out of user scope. */
    for(i=0; i<n; i++){
      char **name = mergeVarAt(&pat, i);
      saved[i] = *name;
      if( *name==0 ){
        do { *name = newAlias(t, " merge_path"); }
        while( *name && strstr(t->p->zSrc, *name) );
      }
    }
    pat.zPathVar = 0;
  }
  if( !tFailed(t) ) mergePattern(t, &pat, c->nOnCreate || c->nOnMatch);
  if( zPath ){
    for(i=0; i<n; i++){
      char **name = mergeVarAt(&pat, i);
      Var *v = scopeLookup(t, *name);
      if( !tFailed(t) && (v==0 || v->zSlot==0) ){
        cypherParseError(t->p, "missing MERGE path component");
      }
      if( v ) azSlot[i%2 ? pat.nNode+i/2 : i/2] = v->zSlot;
      if( saved[i]==0 && v ) scopeDrop(t, v);
      *name = saved[i];
    }
    if( !tFailed(t) ) bindStoredPath(t, zPath, pat.nNode, azSlot, azSlot+pat.nNode);
  }
  if( tFailed(t) ) return;
  if( c->nOnCreate || c->nOnMatch ){
    pFlag = scopeFind(t, " merge_created");
    if( pFlag==0 ) return;
    iFlag = pFlag->iSlot;
    if( c->nOnCreate ){
      setItems(t, c->apOnCreate, c->nOnCreate, tPrintf(t, "json_extract(s.c%d,'$') = 1", iFlag));
    }
    if( c->nOnMatch ){
      setItems(t, c->apOnMatch, c->nOnMatch, tPrintf(t, "json_extract(s.c%d,'$') = 0", iFlag));
    }
    scopeDrop(t, pFlag);
  }
  if( zPath ) t->bDirty = 1;
}

/* --------------------------------------------------------------- */
/* Top level                                                        */
/* --------------------------------------------------------------- */

/* --------------------------------------------------------------- */
/* Procedures: CALL name(args) [YIELD ...]                          */
/* --------------------------------------------------------------- */

typedef struct ProcDef ProcDef;
struct ProcDef {
  const char *zName;
  const char *zSignature;     /* as dbms.procedures() shows it */
  const char *zDescription;
  int nArg, nReq;             /* parameters, and how many have no default */
  const char *const *azArg;
  const char *const *azArgType;   /* Cypher types, or NULL: not checked */
  const char *const *azDefault;   /* SQL for an optional argument left out */
  int nOut;
  const char *const *azOut;       /* output fields */
  const char *const *azOutType;   /* or NULL */
  int iBuiltin;               /* which built-in (see procSelect), or -1 */
  int bWrite;
};

static const char *const azNone[] = {0};
static const char *const azLabelOut[] = {"label"};
static const char *const azRelTypeOut[] = {"relationshipType"};
static const char *const azPropKeyOut[] = {"propertyKey"};
static const char *const azProcsOut[] = {"name", "signature", "description"};
static const char *const azIndexArg[] = {"indexName", "node", "propKey"};
static const char *const azIndexDefault[] = {0, 0, "'name'"};

static const ProcDef aProc[] = {
  { "db.labels", "db.labels() :: (label :: STRING?)",
    "List all labels in the database.",
    0, 0, azNone, 0, azNone, 1, azLabelOut, 0, 0, 0 },
  { "db.relationshipTypes", "db.relationshipTypes() :: (relationshipType :: STRING?)",
    "List all relationship types in the database.",
    0, 0, azNone, 0, azNone, 1, azRelTypeOut, 0, 1, 0 },
  { "db.propertyKeys", "db.propertyKeys() :: (propertyKey :: STRING?)",
    "List all property keys in the database.",
    0, 0, azNone, 0, azNone, 1, azPropKeyOut, 0, 2, 0 },
  { "dbms.procedures",
    "dbms.procedures() :: (name :: STRING?, signature :: STRING?, description :: STRING?)",
    "List all procedures in the DBMS.",
    0, 0, azNone, 0, azNone, 3, azProcsOut, 0, 3, 0 },
  { "org.opencypher.procedure.example.addNodeToIndex",
    "org.opencypher.procedure.example.addNodeToIndex(indexName :: STRING?, node :: NODE?,"
    " propKey = name :: STRING?) :: VOID",
    "Add a node to an index on one of its properties; the index is the SQL table"
    " cypher_node_index (the example procedure of the openCypher 9 reference).",
    3, 2, azIndexArg, 0, azIndexDefault, 0, azNone, 0, 4, 1 },
};
#define N_PROC ((int)(sizeof(aProc)/sizeof(aProc[0])))

static const ProcDef *findBuiltinProc(const char *zName){
  int i;
  for(i=0; zName && i<N_PROC; i++){
    if( strcmp(aProc[i].zName, zName)==0 ) return &aProc[i];
  }
  return 0;
}

static int procWrites(CypherClause *c){
  const ProcDef *pd = c->eClause==CYPH_CLAUSE_CALL ? findBuiltinProc(c->zProc) : 0;
  return pd && pd->bWrite;
}

/*
** A procedure defined with CREATE VIRTUAL TABLE "name" USING
** cypher_procedure(...) (see cypher_funcs.c): its inputs are the table's
** HIDDEN columns, its outputs the others, each declared with its Cypher
** type. Returns 0 if there is none.
*/
static const ProcDef *findUserProc(Translator *t, const char *zName){
  sqlite3 *db = t->p->db;
  sqlite3_stmt *pStmt = 0;
  ProcDef *pd;
  int bFound = 0, nCol = 0, i;
  char **az, **azType;
  CypherStr sig;
  if( db==0 || zName==0 ) return 0;
  if( sqlite3_prepare_v2(db,
        "SELECT 1 FROM sqlite_schema WHERE type='table' AND name=?1"
        " AND sql LIKE 'CREATE VIRTUAL TABLE%USING cypher_procedure%'"
        " UNION ALL SELECT 1 FROM temp.sqlite_schema WHERE type='table' AND name=?1"
        " AND sql LIKE 'CREATE VIRTUAL TABLE%USING cypher_procedure%'", -1, &pStmt, 0)==SQLITE_OK ){
    sqlite3_bind_text(pStmt, 1, zName, -1, SQLITE_STATIC);
    bFound = sqlite3_step(pStmt)==SQLITE_ROW;
  }
  sqlite3_finalize(pStmt);
  if( !bFound ) return 0;
  pd = (ProcDef*)cypherAlloc(t->p, sizeof(ProcDef));
  az = (char**)cypherAlloc(t->p, sizeof(char*)*64);
  azType = (char**)cypherAlloc(t->p, sizeof(char*)*64);
  if( pd==0 || az==0 || azType==0 ) return 0;
  pd->zName = cypherStrDup(t->p, zName, -1);
  pd->iBuiltin = -1;
  /* outputs first, then the inputs (columns 0..nOut-1, then hidden) */
  if( sqlite3_prepare_v2(db, "SELECT name, type, hidden FROM pragma_table_xinfo(?1)"
                             " WHERE name<>'_' ORDER BY hidden, cid", -1, &pStmt, 0)==SQLITE_OK ){
    sqlite3_bind_text(pStmt, 1, zName, -1, SQLITE_STATIC);
    while( sqlite3_step(pStmt)==SQLITE_ROW && nCol<64 ){
      az[nCol] = cypherStrDup(t->p, (const char*)sqlite3_column_text(pStmt, 0), -1);
      azType[nCol] = cypherStrDup(t->p, (const char*)sqlite3_column_text(pStmt, 1), -1);
      if( azType[nCol] && azType[nCol][0]=='\'' ){
        /* a hidden column's type keeps its quotes: 'INTEGER?' */
        char *z = azType[nCol];
        int n = (int)strlen(z);
        if( n>=2 && z[n-1]=='\'' ){ z[n-1] = 0; azType[nCol] = z+1; }
      }
      if( sqlite3_column_int(pStmt, 2)==0 ) pd->nOut++; else pd->nArg++;
      nCol++;
    }
  }
  sqlite3_finalize(pStmt);
  pd->nReq = pd->nArg;
  pd->azOut = (const char *const*)az;
  pd->azOutType = (const char *const*)azType;
  pd->azArg = (const char *const*)(az + pd->nOut);
  pd->azArgType = (const char *const*)(azType + pd->nOut);
  pd->azDefault = 0;
  cypherStrInit(&sig);
  cypherStrAppendf(&sig, "%s(", zName);
  for(i=0; i<pd->nArg; i++){
    cypherStrAppendf(&sig, "%s%s :: %s", i ? ", " : "", pd->azArg[i], pd->azArgType[i]);
  }
  cypherStrAppend(&sig, ") :: ", -1);
  if( pd->nOut==0 ){
    cypherStrAppend(&sig, "VOID", -1);
  }else{
    cypherStrAppend(&sig, "(", 1);
    for(i=0; i<pd->nOut; i++){
      cypherStrAppendf(&sig, "%s%s :: %s", i ? ", " : "", pd->azOut[i], pd->azOutType[i]);
    }
    cypherStrAppend(&sig, ")", 1);
  }
  pd->zSignature = strTake(t, &sig);
  pd->zDescription = "User-defined procedure (cypher_procedure).";
  return pd;
}

static const ProcDef *findProc(Translator *t, const char *zName){
  const ProcDef *pd = findBuiltinProc(zName);
  return pd ? pd : findUserProc(t, zName);
}

/* The SELECT of a built-in procedure that reads: a column per output. */
static char *procSelect(Translator *t, const ProcDef *pd){
  int i;
  CypherStr s;
  switch( pd->iBuiltin ){
    case 0:
      return "SELECT DISTINCT pj.value AS label FROM cypher_nodes pn, json_each(pn.labels) pj";
    case 1:
      return "SELECT DISTINCT type AS relationshipType FROM cypher_edges";
    case 2:
      return "SELECT pj.key AS propertyKey FROM cypher_nodes pn, json_each(pn.properties) pj"
             " UNION SELECT pj.key FROM cypher_edges pe, json_each(pe.properties) pj";
    case 3: {
      sqlite3_stmt *pStmt = 0;
      cypherStrInit(&s);
      cypherStrAppend(&s, "SELECT column1 AS name, column2 AS signature, column3 AS description"
                          " FROM (VALUES ", -1);
      for(i=0; i<N_PROC; i++){
        char *z = sqlite3_mprintf("%s(%Q,%Q,%Q)", i ? "," : "",
                                  aProc[i].zName, aProc[i].zSignature, aProc[i].zDescription);
        cypherStrAppend(&s, z, -1);
        sqlite3_free(z);
      }
      /* and the user-defined ones */
      if( sqlite3_prepare_v2(t->p->db,
            "SELECT name FROM sqlite_schema WHERE type='table'"
            " AND sql LIKE 'CREATE VIRTUAL TABLE%USING cypher_procedure%'"
            " UNION SELECT name FROM temp.sqlite_schema WHERE type='table'"
            " AND sql LIKE 'CREATE VIRTUAL TABLE%USING cypher_procedure%' ORDER BY 1",
            -1, &pStmt, 0)==SQLITE_OK ){
        char **azName = 0;
        int nName = 0;
        while( sqlite3_step(pStmt)==SQLITE_ROW ){
          char **a = (char**)cypherAlloc(t->p, sizeof(char*)*(nName+1));
          if( a==0 ) break;
          if( azName ) memcpy(a, azName, sizeof(char*)*nName);
          a[nName++] = cypherStrDup(t->p, (const char*)sqlite3_column_text(pStmt, 0), -1);
          azName = a;
        }
        sqlite3_finalize(pStmt);
        for(i=0; i<nName; i++){
          const ProcDef *pu = findUserProc(t, azName[i]);
          if( pu ){
            char *z = sqlite3_mprintf(",(%Q,%Q,%Q)", pu->zName, pu->zSignature, pu->zDescription);
            cypherStrAppend(&s, z, -1);
            sqlite3_free(z);
          }
        }
      }
      cypherStrAppend(&s, ")", 1);
      return strTake(t, &s);
    }
  }
  return "SELECT 1 WHERE 0";
}

/* Can a literal argument a be passed for a parameter of Cypher type zType?
** Only literals are checked; anything else is accepted. */
static int argTypeOk(const char *zType, CypherExpr *a, const char **pzGot){
  char zT[32];
  int i, n, bNullable;
  const char *zGot = 0;
  switch( a->eOp ){
    case CYPH_EXPR_INT:    zGot = "INTEGER"; break;
    case CYPH_EXPR_FLOAT:  zGot = "FLOAT"; break;
    case CYPH_EXPR_STRING: zGot = "STRING"; break;
    case CYPH_EXPR_TRUE: case CYPH_EXPR_FALSE: zGot = "BOOLEAN"; break;
    case CYPH_EXPR_LIST:   zGot = "LIST"; break;
    case CYPH_EXPR_MAP:    zGot = "MAP"; break;
    case CYPH_EXPR_NULL:   zGot = "NULL"; break;
    default: return 1;
  }
  *pzGot = zGot;
  if( zType==0 ) return 1;
  n = (int)strlen(zType);
  bNullable = n>0 && zType[n-1]=='?';
  if( bNullable ) n--;
  for(i=0; i<n && i<(int)sizeof(zT)-1; i++) zT[i] = (char)toupper((unsigned char)zType[i]);
  zT[i] = 0;
  if( strcmp(zGot, "NULL")==0 ) return bNullable || strstr(zT, "NOT NULL")==0;
  if( strncmp(zT, "ANY", 3)==0 ) return 1;
  if( strcmp(zT, "INTEGER")==0 ) return strcmp(zGot, "INTEGER")==0;
  if( strcmp(zT, "FLOAT")==0 || strcmp(zT, "NUMBER")==0 ){
    return strcmp(zGot, "INTEGER")==0 || strcmp(zGot, "FLOAT")==0;
  }
  if( strcmp(zT, "STRING")==0 ) return strcmp(zGot, "STRING")==0;
  if( strcmp(zT, "BOOLEAN")==0 ) return strcmp(zGot, "BOOLEAN")==0;
  if( strncmp(zT, "LIST", 4)==0 ) return strcmp(zGot, "LIST")==0;
  if( strcmp(zT, "MAP")==0 ) return strcmp(zGot, "MAP")==0;
  return 1;
}

/* An output of a user-defined procedure, read as a Cypher value of its
** declared type (an SQL table loses JSON's subtype). */
static char *procOutValue(Translator *t, const char *zCol, const char *zType){
  if( zType && (sqlite3_strnicmp(zType, "LIST", 4)==0 || sqlite3_strnicmp(zType, "MAP", 3)==0) ){
    return tPrintf(t, "cypher_value(%s)", zCol);
  }
  if( zType && sqlite3_strnicmp(zType, "BOOLEAN", 7)==0 ){
    return tPrintf(t, "(CASE WHEN %s IS NULL THEN NULL ELSE cypher_bool(%s IN (1,'true')) END)",
                   zCol, zCol);
  }
  return (char*)zCol;
}

static int ensureNodeIndexTable(Translator *t){
  int rc = sqlite3_exec(t->p->db,
    "CREATE TABLE IF NOT EXISTS cypher_node_index("
    "index_name TEXT NOT NULL, node_id INTEGER NOT NULL, prop_key TEXT NOT NULL, value,"
    " PRIMARY KEY(index_name, node_id, prop_key)) WITHOUT ROWID", 0, 0, 0);
  if( rc!=SQLITE_OK ){
    cypherParseError(t->p, "cannot create cypher_node_index: %s", sqlite3_errmsg(t->p->db));
  }
  return rc;
}

/*
** CALL name(args) [YIELD ...]. A procedure that reads is joined to the rows
** like UNWIND, adding its yielded fields as variables; a user-defined one
** is a table-valued function, so its arguments may use the row. Without
** ( ), a standalone CALL takes its arguments from the parameters of the
** same names. A procedure without outputs leaves the rows as they are.
*/
static void compileProc(Translator *t, CypherClause *c, int bStandalone){
  const ProcDef *pd = findProc(t, c->zProc);
  char **azArg;
  int nGiven = c->pProcArgs ? c->pProcArgs->nExpr : 0, i;
  t->nProcOut = 0;
  if( pd==0 ){
    cypherParseError(t->p, "ProcedureError: There is no procedure with the name `%s`", c->zProc);
    return;
  }
  azArg = (char**)cypherAlloc(t->p, sizeof(char*)*(pd->nArg+1));
  if( azArg==0 ) return;
  if( pd->bWrite && t->bWrite ) ensureStored(t);   /* before the arguments refer to the rows */
  if( c->bProcArgs ){
    if( nGiven<pd->nReq || nGiven>pd->nArg ){
      cypherParseError(t->p, "SyntaxError: InvalidNumberOfArguments: Procedure call does not"
          " provide the required number of arguments: got %d expected %s%d (%s)", nGiven,
          pd->nReq<pd->nArg ? "at least " : "", pd->nReq, pd->zSignature);
      return;
    }
    for(i=0; i<nGiven; i++){
      CypherExpr *a = c->pProcArgs->apExpr[i];
      const char *zGot = 0;
      if( containsAgg(a) ){
        cypherParseError(t->p, "SyntaxError: InvalidAggregation: a procedure argument cannot"
            " use an aggregating function");
        return;
      }
      if( pd->azArgType && !argTypeOk(pd->azArgType[i], a, &zGot) ){
        cypherParseError(t->p, "SyntaxError: InvalidArgumentType: Type mismatch for `%s`:"
            " expected %s but was %s", pd->azArg[i], pd->azArgType[i], zGot);
        return;
      }
    }
    for(i=0; i<pd->nArg; i++){
      azArg[i] = i<nGiven ? exprSql(t, c->pProcArgs->apExpr[i]) : (char*)pd->azDefault[i];
    }
  }else{
    if( pd->nArg>0 && !bStandalone ){
      cypherParseError(t->p, "SyntaxError: InvalidArgumentPassingMode: Procedure call inside a"
          " query does not support passing arguments implicitly (pass explicitly after"
          " procedure name)");
      return;
    }
    for(i=0; i<pd->nArg; i++){
      noteParam(t, pd->azArg[i]);
      azArg[i] = (pd->azDefault && pd->azDefault[i])
               ? tPrintf(t, "coalesce($%s,%s)", pd->azArg[i], pd->azDefault[i])
               : tPrintf(t, "$%s", pd->azArg[i]);
    }
  }
  if( c->pProj && pd->nOut==0 ){
    cypherParseError(t->p, "SyntaxError: Cannot yield value from void procedure.");
    return;
  }
  if( c->pProj && c->pProj->bStar && !bStandalone ){
    cypherParseError(t->p, "SyntaxError: UnexpectedSyntax: YIELD * is only allowed in a"
        " standalone procedure call");
    return;
  }

  if( pd->bWrite ){
    /* addNodeToIndex(indexName, node, propKey): node is a node or its id */
    CypherStr s;
    if( !t->bWrite || ensureNodeIndexTable(t)!=SQLITE_OK ) return;
    cypherStrInit(&s);
    cypherStrAppendf(&s,
      "INSERT OR REPLACE INTO cypher_node_index(index_name, node_id, prop_key, value)"
      " SELECT x.a0, pn.id, x.a2, cypher_get(pn.properties, x.a2) FROM (SELECT %s AS a0,"
      " %s AS a1, %s AS a2", azArg[0], azArg[1], azArg[2]);
    emitBlock(t, &s);
    cypherStrAppend(&s, ") x JOIN cypher_nodes pn ON pn.id = coalesce(CASE WHEN json_valid(x.a1)"
                        " THEN json_extract(x.a1,'$._id') END, x.a1)"
                        " WHERE x.a0 IS NOT NULL AND x.a2 IS NOT NULL; ", -1);
    cypherStrAppend(&t->script, strZ(&s), s.n);
    cypherStrFree(&s);
    return;
  }

  if( c->pProj==0 && !bStandalone && pd->nOut>0 ){
    cypherParseError(t->p, "SyntaxError: Procedure call inside a query does not support naming"
        " results implicitly (name explicitly using `YIELD` instead)");
    return;
  }
  {
    const char *zP = newAlias(t, "p");
    int bAll = c->pProj==0 || c->pProj->bStar;
    int n = bAll ? pd->nOut : c->pProj->nItem;
    CypherStr args;
    t->azProcOut = (char**)cypherAlloc(t->p, sizeof(char*)*(n+1));
    if( t->azProcOut==0 ) return;
    cypherStrInit(&args);
    for(i=0; i<pd->nArg; i++) cypherStrAppendf(&args, "%s%s", i ? "," : "", azArg[i]);
    if( pd->iBuiltin>=0 ){
      blkJoin(t, tPrintf(t, "(%s) %s", procSelect(t, pd), zP));
    }else if( pd->nOut>0 ){
      blkJoin(t, tPrintf(t, "\"%w\"(%s) %s", pd->zName, strZ(&args), zP));
    }else{
      /* no outputs: run it for each row, keeping the row */
      blkWhere(t, tPrintf(t, "(SELECT count(*) FROM \"%w\"(%s)) >= 0", pd->zName, strZ(&args)));
    }
    cypherStrFree(&args);
    if( t->bWrite ) t->bDirty = 1;
    for(i=0; i<n; i++){
      const char *zField = bAll ? pd->azOut[i] : c->pProj->apItem[i]->pExpr->zStr;
      const char *zName = (!bAll && c->pProj->apItem[i]->zAlias) ? c->pProj->apItem[i]->zAlias : zField;
      const char *zType = 0;
      int k, bFound = 0;
      Var *v;
      for(k=0; k<pd->nOut; k++){
        if( strcmp(pd->azOut[k], zField)==0 ){
          bFound = 1;
          if( pd->azOutType ) zType = pd->azOutType[k];
        }
      }
      if( !bFound ){
        cypherParseError(t->p, "SyntaxError: Unknown procedure output: `%s`", zField);
        return;
      }
      if( scopeLookup(t, zName) ){
        cypherParseError(t->p, "SyntaxError: VariableAlreadyBound: Variable `%s` already declared", zName);
        return;
      }
      v = scopeAdd(t, zName, procOutValue(t, tPrintf(t, "%s.\"%w\"", zP, zField), zType), VK_VALUE);
      if( v ) v->bNotNode = 1;
      t->azProcOut[t->nProcOut++] = (char*)zName;
    }
    if( c->pWhere ) blkWhere(t, predSql(t, c->pWhere));
  }
}

static int isWriteClause(int e){
  return e==CYPH_CLAUSE_CREATE || e==CYPH_CLAUSE_MERGE || e==CYPH_CLAUSE_SET
      || e==CYPH_CLAUSE_DELETE || e==CYPH_CLAUSE_DETACH_DELETE
      || e==CYPH_CLAUSE_REMOVE;
}

/* Does the clause write, here or in a subquery? */
static int hasWrite(CypherClause *c){
  CypherClause *s;
  if( isWriteClause(c->eClause) || c->eClause==CYPH_CLAUSE_FOREACH || procWrites(c) ) return 1;
  for(s=c->pSub; s; s=s->pNext) if( hasWrite(s) ) return 1;
  return 0;
}

/* Does the clause, or a subquery in it, use MANDATORY MATCH? */
static int hasMandatory(CypherClause *c){
  CypherClause *s;
  if( c->eClause==CYPH_CLAUSE_MANDATORY_MATCH ) return 1;
  for(s=c->pSub; s; s=s->pNext) if( hasMandatory(s) ) return 1;
  return 0;
}

static void resetTranslator(Translator *t){
  cypherStrFree(&t->from);
  cypherStrFree(&t->where);
  t->nVar = 0;
  t->bDirty = 0;
  t->nSlot = 0;
}

/*
** Compile the clauses pFirst..(before pEnd). On success returns the SQL of
** the final SELECT (the RETURN), or "" for a write without RETURN. For a
** write, the script is left in t->script.
*/
/* Save the stored rows and scope, to restore them after FOREACH or a
** CALL { } that returns nothing. */
typedef struct SavedRows SavedRows;
struct SavedRows {
  int iDepth;
  Var **apVar;
  int nVar;
  int nSlot;
  int iBlock;
  char *zFrom;
  char *zCols;
};

/* Scratch tables can have extra columns from earlier queries on this
** connection. Only copy the slots used by the current query. */
static char *copyToSaveTable(Translator *t, int depth){
  CypherStr cols;
  char *zCols;
  int i;
  cypherStrInit(&cols);
  cypherStrAppend(&cols, "rid,g", -1);
  for(i=0; i<t->nSlot; i++) cypherStrAppendf(&cols, ",c%d", i);
  zCols = strTake(t, &cols);
  cypherStrAppendf(&t->script,
    "DELETE FROM temp.cypher_save%d; INSERT INTO temp.cypher_save%d(%s) SELECT %s FROM temp.cypher_rows; ",
    depth, depth, zCols, zCols);
  return zCols;
}

static void saveRows(Translator *t, SavedRows *pS){
  ensureStored(t);
  memset(pS, 0, sizeof(*pS));
  pS->iDepth = ++t->nSave;
  if( t->nSave > t->nSaveMax ) t->nSaveMax = t->nSave;
  pS->zCols = copyToSaveTable(t, pS->iDepth);
  pS->apVar = (Var**)cypherAlloc(t->p, sizeof(Var*)*(t->nVar+1));
  if( pS->apVar ) memcpy(pS->apVar, t->apVar, sizeof(Var*)*t->nVar);
  pS->nVar = t->nVar;
  pS->nSlot = t->nSlot;
  pS->iBlock = t->iBlock;
  pS->zFrom = cypherStrDup(t->p, strZ(&t->from), t->from.n);
}

static void restoreRows(Translator *t, SavedRows *pS){
  int i;
  cypherStrAppendf(&t->script,
    "DELETE FROM temp.cypher_rows; INSERT INTO temp.cypher_rows(%s) SELECT %s FROM temp.cypher_save%d; ",
    pS->zCols, pS->zCols, pS->iDepth);
  if( pS->apVar ) memcpy(t->apVar, pS->apVar, sizeof(Var*)*pS->nVar);
  t->nVar = pS->nVar;
  t->nSlot = pS->nSlot;
  t->iBlock = pS->iBlock;
  strSet(&t->from, pS->zFrom);
  cypherStrFree(&t->where);
  t->bDirty = 0;
  for(i=0; i<t->nVar; i++){
    t->apVar[i]->bFlushed = 0;
    t->apVar[i]->bUsed = 0;
  }
  t->nSave--;
}

static char *compilePart(Translator *t, CypherClause *pFirst, CypherClause *pEnd, int bInner);

/* A WITH that only names variables of the enclosing query. */
static int isImportingWith(CypherProjList *pj){
  int i;
  if( pj->bDistinct || pj->pOrderBy || pj->pSkip || pj->pLimit || pj->pWhere ) return 0;
  for(i=0; i<pj->nItem; i++){
    CypherProj *it = pj->apItem[i];
    if( it->pExpr->eOp!=CYPH_EXPR_VAR ) return 0;
    if( it->zAlias && strcmp(it->zAlias, it->pExpr->zStr)!=0 ) return 0;
  }
  return 1;
}

/*
** CALL { ... }: the subquery runs for each row. Its RETURN adds variables
** to the row (a row whose subquery returns nothing is dropped); without
** RETURN it only updates, and the rows stay as they were.
*/
static void compileCall(Translator *t, CypherClause *c, int bStandalone){
  CypherClause *s, *pLast = 0;
  int i;
  if( c->zProc ){
    compileProc(t, c, bStandalone);
    return;
  }
  for(s=c->pSub; s; s=s->pNext) pLast = s;
  if( pLast==0 ) return;
  if( pLast->eClause!=CYPH_CLAUSE_RETURN ){
    SavedRows sv;
    if( !t->bWrite ){
      cypherParseError(t->p, "A CALL subquery without RETURN must update the graph");
      return;
    }
    saveRows(t, &sv);
    t->nCall++;
    compilePart(t, c->pSub, 0, 1);
    t->nCall--;
    restoreRows(t, &sv);
    return;
  }
  /* Tag each row, so that the subquery's rows stay with their outer row. */
  {
    Var *pRow = scopeAdd(t, " callrow", "row_number() OVER ()", VK_VALUE);
    if( pRow ) pRow->bHidden = 1;
  }
  if( t->bWrite ) t->bDirty = 1;
  materialize(t);
  for(i=0; i<t->nVar; i++){
    if( isCarried(t->apVar[i]) ){
      t->apVar[i]->bShadow = 1;
      t->apVar[i]->bOuter = 1;
    }
  }
  s = c->pSub;
  if( s->eClause==CYPH_CLAUSE_WITH && isImportingWith(s->pProj) ){
    int k;
    if( s->pProj->bStar ){
      for(i=0; i<t->nVar; i++) if( !t->apVar[i]->bHidden ) t->apVar[i]->bShadow = 0;
    }
    for(k=0; k<s->pProj->nItem; k++){
      const char *zName = s->pProj->apItem[k]->pExpr->zStr;
      int bFound = 0;
      for(i=t->nVar-1; i>=0; i--){
        if( t->apVar[i]->bShadow && !t->apVar[i]->bAnon && strcmp(t->apVar[i]->zName, zName)==0 ){
          t->apVar[i]->bShadow = 0;
          bFound = 1;
          break;
        }
      }
      if( !bFound ){
        cypherParseError(t->p, "Variable `%s` not defined", zName);
        return;
      }
    }
    s = s->pNext;
  }
  /* Remember the outer rows: a subquery whose RETURN only aggregates
  ** returns a row even for an outer row it finds nothing for. */
  {
    char *zOuter = 0;
    int iSave = 0, nOuter = 0;
    char **azOuter = (char**)cypherAlloc(t->p, sizeof(char*)*(t->nVar+1));
    int *aOuterSlot = (int*)cypherAlloc(t->p, sizeof(int)*(t->nVar+1));
    int iRowSlot = -1;
    int bAggOnly = pLast->pProj && pLast->pProj->nItem>0 && !pLast->pProj->bStar;
    for(i=0; bAggOnly && i<pLast->pProj->nItem; i++){
      if( !containsAgg(pLast->pProj->apItem[i]->pExpr) ) bAggOnly = 0;
    }
    if( azOuter==0 || aOuterSlot==0 ) return;
    for(i=0; i<t->nVar; i++){
      Var *v = t->apVar[i];
      if( !isCarried(v) ) continue;
      azOuter[nOuter] = v->zName;
      aOuterSlot[nOuter++] = v->iSlot;
      if( strcmp(v->zName, " callrow")==0 ) iRowSlot = v->iSlot;
    }
    if( bAggOnly ){
      if( t->bWrite ){
        iSave = ++t->nSave;
        if( t->nSave > t->nSaveMax ) t->nSaveMax = t->nSave;
        copyToSaveTable(t, iSave);
      }else{
        zOuter = t->zLastStage;
      }
    }
    t->nCall++;
    compilePart(t, s, 0, 1);
    t->nCall--;
    if( bAggOnly && !tFailed(t) && iRowSlot>=0 ){
      /* The subquery's rows, plus each outer row it had none for, with the
      ** aggregates' values for no input: count 0, collect [], sum 0. */
      Col *aCol;
      Var **apVar;
      int n = carriedCols(t, &aCol, &apVar), k, iRowNew = -1;
      char *zA = selectCarried(t, apVar, n, 0);
      CypherStr b;
      for(k=0; k<n; k++) if( strcmp(apVar[k]->zName, " callrow")==0 ) iRowNew = k;
      cypherStrInit(&b);
      cypherStrAppend(&b, "SELECT ", -1);
      for(k=0; k<n; k++){
        int j, iSlot = -1;
        if( k ) cypherStrAppend(&b, ", ", 2);
        if( apVar[k]->bOuter ){
          for(j=0; j<nOuter; j++) if( strcmp(azOuter[j], apVar[k]->zName)==0 ) iSlot = aOuterSlot[j];
        }
        if( iSlot>=0 ){
          cypherStrAppendf(&b, "b.c%d", iSlot);
        }else{
          const char *zDefault = "NULL";
          for(j=0; j<pLast->pProj->nItem; j++){
            CypherProj *it = pLast->pProj->apItem[j];
            const char *zName = it->zAlias ? it->zAlias : (it->pExpr->eOp==CYPH_EXPR_VAR ? it->pExpr->zStr : 0);
            if( zName && strcmp(zName, apVar[k]->zName)==0 && it->pExpr->eOp==CYPH_EXPR_FUNC ){
              if( sqlite3_stricmp(it->pExpr->zStr, "count")==0 || sqlite3_stricmp(it->pExpr->zStr, "sum")==0 ){
                zDefault = "0";
              }else if( sqlite3_stricmp(it->pExpr->zStr, "collect")==0 ){
                zDefault = "'[]'";
              }
            }
          }
          cypherStrAppend(&b, zDefault, -1);
        }
        cypherStrAppendf(&b, " AS c%d", k);
      }
      if( t->bWrite ){
        cypherStrAppendf(&b, " FROM temp.cypher_save%d b WHERE b.c%d NOT IN (SELECT c%d FROM temp.cypher_rows)",
                         iSave, iRowSlot, iRowNew);
      }else{
        cypherStrAppendf(&b, " FROM (%s) b WHERE b.c%d NOT IN (SELECT c%d FROM (%s))",
                         zOuter ? zOuter : "SELECT 1", iRowSlot, iRowNew, zA);
      }
      stageFrom(t, tPrintf(t, "%s UNION ALL %s", zA, strZ(&b)), aCol, n);
      cypherStrFree(&b);
    }
    if( iSave ) t->nSave--;
  }
  for(i=0; i<t->nVar; i++){
    t->apVar[i]->bShadow = 0;
    t->apVar[i]->bOuter = 0;
  }
}

/* FOREACH (x IN list | updates): the updates run for each element; the
** rows stay as they were. */
static void compileForeach(Translator *t, CypherClause *c){
  SavedRows sv;
  CypherClause u;
  if( !t->bWrite ){
    cypherParseError(t->p, "FOREACH must contain update clauses");
    return;
  }
  saveRows(t, &sv);
  memset(&u, 0, sizeof(u));
  u.eClause = CYPH_CLAUSE_UNWIND;
  u.pUnwindExpr = c->pUnwindExpr;
  u.zUnwindAlias = c->zUnwindAlias;
  compileUnwind(t, &u);
  compilePart(t, c->pSub, 0, 2);
  restoreRows(t, &sv);
}

/*
** The query's final RETURN: its SELECT, or for a write the SELECT of the
** rows as one JSON array. t->zRawReturn keeps the plain SELECT (columns o0,
** o1, ...) and t->azOut the column names.
*/
static char *compileReturn(Translator *t, CypherProjList *pj){
  PItem *a = 0;
  int n = buildItems(t, pj, 0, &a), i;
  char *zFinal;
  if( tFailed(t) ) return 0;
  zFinal = projSelect(t, pj, a, n, t->bWrite ? 2 : 1);
  if( zFinal==0 ) zFinal = "";
  t->zRawReturn = zFinal;
  t->azOut = (char**)cypherAlloc(t->p, sizeof(char*)*(n+1));
  if( t->azOut ){
    for(i=0; i<n; i++) t->azOut[i] = a[i].zName;
    t->nOut = n;
  }
  if( t->bWrite && zFinal[0] ){
    CypherStr o;
    cypherStrInit(&o);
    cypherStrAppend(&o, "SELECT json_group_array(json_array(", -1);
    for(i=0; i<n; i++) cypherStrAppendf(&o, "%scypher_jval(o%d)", i ? "," : "", i);
    if( n==0 ) cypherStrAppend(&o, "NULL", 4);
    cypherStrAppendf(&o, ")) FROM (%s)", zFinal);
    zFinal = strTake(t, &o);
    if( n > CYPHER_NSLOT ){
      cypherParseError(t->p, "too many columns (more than %d)", CYPHER_NSLOT);
    }
  }
  return zFinal;
}

static char *compilePartClauses(Translator*, CypherClause*, CypherClause*, int);

/* Compile the clauses pFirst up to pEnd. t->pCur (see canDropDead) is
** restored afterwards, so that a nested part does not leave it pointing
** into the middle of the enclosing clause. */
static char *compilePart(Translator *t, CypherClause *pFirst, CypherClause *pEnd, int bInner){
  CypherClause *pCur0 = t->pCur;
  char *zFinal = compilePartClauses(t, pFirst, pEnd, bInner);
  t->pCur = pCur0;
  return zFinal;
}

/* Compile a full read subquery (EXISTS { }, COUNT { }, COLLECT { }) stored
** in e->pSub. Supports WITH, UNWIND, OPTIONAL MATCH, UNION [ALL], ORDER BY,
** SKIP, LIMIT and aggregation while keeping enclosing variables visible. */
static char *subqueryExprSql(Translator *t, CypherExpr *e, int iKind){
  CypherStr from0 = t->from, where0 = t->where;
  Var **apVar0, **apOuter;
  int nVar0 = t->nVar;
  int iBlock0 = t->iBlock;
  int bWrite0 = t->bWrite;
  int nCall0 = t->nCall;
  int bSubq0 = t->bSubqExpr;
  Var **apOuter0 = t->apOuterSubq;
  int nOuter0 = t->nOuterSubq;
  char *zLast0 = t->zLastStage;
  CypherProjList *pAlias0 = t->pAliasProj;
  int nAliasScope0 = t->nAliasScope;
  char **azOut0 = t->azOut;
  int nOut0 = t->nOut;
  char *zRaw0 = t->zRawReturn;
  int nOuter = 0, i, bUnion = 0, eUnionKind = -1;
  char **azFirst = 0;
  int nFirst = 0;
  CypherClause *pStart = e->pSub, *c;
  CypherStr sql;

  apVar0 = (Var**)cypherAlloc(t->p, sizeof(Var*)*(nVar0+1));
  apOuter = (Var**)cypherAlloc(t->p, sizeof(Var*)*(nVar0+1));
  if( apVar0==0 || apOuter==0 ) return "SELECT 1 WHERE 0";
  if( nVar0>0 ) memcpy(apVar0, t->apVar, sizeof(Var*)*nVar0);
  for(i=0; i<nVar0; i++){
    Var *v = apVar0[i];
    if( !v->bAnon && !v->bShadow
     && (!v->bHidden || strncmp(v->zName, " reltype", 8)==0) ){
      apOuter[nOuter++] = v;
    }
  }
  for(c=pStart; c; c=c->pNext){
    if( c->eClause==CYPH_CLAUSE_UNION ) bUnion = 1;
  }

  cypherStrInit(&sql);
  t->bWrite = 0;
  t->nCall = 0;
  t->bSubqExpr = 1;
  t->apOuterSubq = apOuter;
  t->nOuterSubq = nOuter;
  t->pAliasProj = 0;

  for(;;){
    CypherClause *pEnd = pStart, *pLast = 0;
    char *zBranch = 0;
    while( pEnd && pEnd->eClause!=CYPH_CLAUSE_UNION ){
      pLast = pEnd;
      pEnd = pEnd->pNext;
    }
    if( pStart==pEnd ){
      cypherParseError(t->p, "UNION needs a query on both sides");
      break;
    }
    cypherStrInit(&t->from);
    cypherStrInit(&t->where);
    t->iBlock = ++t->iBlockMax;
    t->nVar = nVar0;
    if( nVar0>0 ) memcpy(t->apVar, apVar0, sizeof(Var*)*nVar0);
    t->azOut = 0;
    t->nOut = 0;
    t->zRawReturn = 0;
    t->zLastStage = 0;

    if( pLast && pLast->eClause==CYPH_CLAUSE_RETURN ){
      if( iKind==3 ){
        CypherProjList *pj = pLast->pProj;
        if( pj->bStar || pj->nItem!=1 ){
          cypherParseError(t->p, "COLLECT { } must RETURN exactly one column");
          cypherStrFree(&t->from); cypherStrFree(&t->where);
          break;
        }
        if( pStart!=pLast ){
          compilePart(t, pStart, pLast, 1);
        }
        if( !tFailed(t) ){
          PItem *a = 0;
          int nIt = buildItems(t, pj, 0, &a);
          if( !tFailed(t) && nIt==1 ){
            t->azOut = (char**)cypherAlloc(t->p, sizeof(char*));
            if( t->azOut ){ t->azOut[0] = a[0].zName; t->nOut = 1; }
            a[0].pVar = 0;   /* pack nodes/rels as JSON values */
            zBranch = projSelect(t, pj, a, nIt, 0);
          }
        }
      }else{
        zBranch = compilePart(t, pStart, pEnd, 0);
      }
    }else{
      if( iKind==3 ){
        cypherParseError(t->p, "COLLECT { } must end with RETURN");
        cypherStrFree(&t->from); cypherStrFree(&t->where);
        break;
      }
      compilePart(t, pStart, pEnd, 1);
      if( !tFailed(t) ){
        CypherStr b;
        cypherStrInit(&b);
        cypherStrAppend(&b, "SELECT 1 AS c0", -1);
        emitBlock(t, &b);
        zBranch = strTake(t, &b);
        t->azOut = (char**)cypherAlloc(t->p, sizeof(char*));
        if( t->azOut ){ t->azOut[0] = "1"; t->nOut = 1; }
      }
    }
    cypherStrFree(&t->from);
    cypherStrFree(&t->where);
    if( tFailed(t) || zBranch==0 ) break;
    if( azFirst==0 ){
      azFirst = t->azOut;
      nFirst = t->nOut;
    }else{
      int k, bSame = nFirst==t->nOut;
      for(k=0; bSame && k<nFirst; k++){
        if( strcmp(azFirst[k], t->azOut[k])!=0 ) bSame = 0;
      }
      if( !bSame ){
        cypherParseError(t->p, "All sub queries in a UNION must have the same column names");
        break;
      }
    }
    if( bUnion ){
      cypherStrAppendf(&sql, "SELECT * FROM (%s)", zBranch);
    }else{
      cypherStrAppend(&sql, zBranch, -1);
    }
    if( pEnd==0 ) break;
    if( eUnionKind>=0 && eUnionKind!=pEnd->bAll ){
      cypherParseError(t->p, "Invalid combination of UNION and UNION ALL");
      break;
    }
    eUnionKind = pEnd->bAll;
    cypherStrAppend(&sql, pEnd->bAll ? " UNION ALL " : " UNION ", -1);
    pStart = pEnd->pNext;
  }

  t->from = from0;
  t->where = where0;
  t->nVar = nVar0;
  if( nVar0>0 ) memcpy(t->apVar, apVar0, sizeof(Var*)*nVar0);
  t->iBlock = iBlock0;
  t->bWrite = bWrite0;
  t->nCall = nCall0;
  t->bSubqExpr = bSubq0;
  t->apOuterSubq = apOuter0;
  t->nOuterSubq = nOuter0;
  t->zLastStage = zLast0;
  t->pAliasProj = pAlias0;
  t->nAliasScope = nAliasScope0;
  t->azOut = azOut0;
  t->nOut = nOut0;
  t->zRawReturn = zRaw0;
  if( tFailed(t) ){ cypherStrFree(&sql); return "SELECT 1 WHERE 0"; }
  return strTake(t, &sql);
}

/*
** O(1) count store fast path for standalone read queries of the form:
**   MATCH (n) RETURN count(*) / count(n)             -> ('N', '')
**   MATCH (n:Label) RETURN count(*) / count(n)       -> ('L', 'Label')
**   MATCH ()-[r]->() RETURN count(*) / count(r)      -> ('E', '')
**   MATCH ()-[r:TYPE]->() RETURN count(*) / count(r) -> ('T', 'TYPE')
** Returns the translated SELECT or NULL if the query does not qualify.
*/
static char *tryCountFastPath(Translator *t, CypherClause *pMatch, CypherClause *pRet){
  CypherConn *pConn = cypherConnGet(t->p->db);
  CypherPattern *pat;
  CypherProjList *pj;
  const char *zKind = 0, *zKey = "";
  const char *zVars[3] = {0, 0, 0};
  int nVars = 0, i, k;
  char **azNames;
  CypherStr o;
  if( pConn==0 || !pConn->bCountsTable ) return 0;
  if( pMatch->pWhere || pMatch->nPattern!=1 ) return 0;
  pat = pMatch->apPattern[0];
  if( pat==0 || pat->zPathVar || pat->eShortest ) return 0;
  pj = pRet->pProj;
  if( pj==0 || pj->bStar || pj->bDistinct || pj->nItem<=0
   || pj->pOrderBy || pj->pSkip || pj->pLimit ) return 0;

  if( pat->nNode==1 ){
    CypherNodePat *n = pat->apNode[0];
    if( n->pProps || n->pLabelExpr || n->pWhere || n->nLabel>1 ) return 0;
    zKind = n->nLabel==1 ? "L" : "N";
    zKey = n->nLabel==1 ? n->azLabels[0] : "";
    if( n->zVar ) zVars[nVars++] = n->zVar;
  }else if( pat->nNode==2 ){
    CypherNodePat *a = pat->apNode[0], *b = pat->apNode[1];
    CypherRelPat *r = pat->apRel[0];
    if( a->nLabel || a->pProps || a->pLabelExpr || a->pWhere ) return 0;
    if( b->nLabel || b->pProps || b->pLabelExpr || b->pWhere ) return 0;
    if( r->bVarLen || r->pProps || r->pWhere || r->nType>1 ) return 0;
    if( r->eDir!=1 && r->eDir!=-1 ) return 0;  /* undirected counts non-loops twice */
    if( a->zVar && b->zVar && strcmp(a->zVar, b->zVar)==0 ) return 0;
    if( r->zVar && ((a->zVar && strcmp(r->zVar, a->zVar)==0)
                 || (b->zVar && strcmp(r->zVar, b->zVar)==0)) ) return 0;
    zKind = r->nType==1 ? "T" : "E";
    zKey = r->nType==1 ? r->azTypes[0] : "";
    if( a->zVar ) zVars[nVars++] = a->zVar;
    if( b->zVar ) zVars[nVars++] = b->zVar;
    if( r->zVar ) zVars[nVars++] = r->zVar;
  }else{
    return 0;
  }

  azNames = (char**)cypherAlloc(t->p, sizeof(char*)*(pj->nItem+1));
  if( azNames==0 ) return 0;
  for(i=0; i<pj->nItem; i++){
    CypherProj *it = pj->apItem[i];
    CypherExpr *e = it->pExpr;
    CypherExpr *a0;
    if( e==0 || e->eOp!=CYPH_EXPR_FUNC || e->iOp!=0 || nArg(e)!=1
     || sqlite3_stricmp(e->zStr, "count")!=0 ) return 0;
    a0 = arg(e, 0);
    if( a0->eOp!=CYPH_EXPR_STAR ){
      int bOk = 0;
      if( a0->eOp!=CYPH_EXPR_VAR ) return 0;
      for(k=0; k<nVars; k++){
        if( strcmp(zVars[k], a0->zStr)==0 ){ bOk = 1; break; }
      }
      if( !bOk ) return 0;
    }
    azNames[i] = it->zAlias ? it->zAlias : (it->zText ? it->zText : tPrintf(t, "col%d", i));
    for(k=0; k<i; k++){
      if( strcmp(azNames[k], azNames[i])==0 ) return 0;
    }
  }

  strInit(t, &o);
  cypherStrAppend(&o, "SELECT ", 7);
  for(i=0; i<pj->nItem; i++){
    char *zQ = sqlite3_mprintf("%w", azNames[i]);
    if( i ) cypherStrAppend(&o, ", ", 2);
    cypherStrAppendf(&o, "coalesce((SELECT cnt FROM cypher_counts WHERE kind='%s' AND key='%q'),0) AS \"%s\"",
                     zKind, zKey, zQ ? zQ : "");
    sqlite3_free(zQ);
  }
  t->azOut = azNames;
  t->nOut = pj->nItem;
  t->zRawReturn = strTake(t, &o);
  return t->zRawReturn;
}

static char *compilePartClauses(Translator *t, CypherClause *pFirst, CypherClause *pEnd, int bInner){
  CypherClause *c;
  char *zFinal = "";
  if( !t->bWrite && !bInner && t->nVar==0 && t->from.n==0 && !t->bSubqExpr && t->nCall==0
   && pFirst && pFirst->eClause==CYPH_CLAUSE_MATCH
   && pFirst->pNext && pFirst->pNext->eClause==CYPH_CLAUSE_RETURN
   && pFirst->pNext->pNext==pEnd ){
    char *zFast = tryCountFastPath(t, pFirst, pFirst->pNext);
    if( zFast ) return zFast;
  }
  for(c=pFirst; c!=pEnd && !tFailed(t); c=c->pNext){
    if( !bInner ) t->pCur = c;
    if( bInner==2 && !isWriteClause(c->eClause) && c->eClause!=CYPH_CLAUSE_FOREACH ){
      cypherParseError(t->p, "FOREACH may contain only update clauses");
      return 0;
    }
    if( bInner && c->eClause==CYPH_CLAUSE_RETURN ){
      if( c->pNext ){ cypherParseError(t->p, "RETURN must be the last clause"); return 0; }
      compileWith(t, c->pProj);
      continue;
    }
    if( zFinal[0] ){
      cypherParseError(t->p, "RETURN must be the last clause");
      return 0;
    }
    switch( c->eClause ){
      case CYPH_CLAUSE_MATCH: {
        CypherExpr *pHint = 0;
        CypherClause *pNx = c->pNext!=pEnd ? c->pNext : 0;
        if( pNx && (pNx->eClause==CYPH_CLAUSE_RETURN || pNx->eClause==CYPH_CLAUSE_WITH)
         && pNx->pProj && pNx->pProj->pOrderBy && pNx->pProj->pOrderBy->nExpr>0 ){
          pHint = pNx->pProj->pOrderBy->apExpr[0];
          if( pHint && pHint->eOp==CYPH_EXPR_VAR ){
            int k;
            for(k=0; k<pNx->pProj->nItem; k++){
              CypherProj *it = pNx->pProj->apItem[k];
              if( it->zAlias && strcmp(it->zAlias, pHint->zStr)==0 ){
                pHint = it->pExpr;
                break;
              }
            }
          }
        }
        t->pOrderHint = pHint;
        compileMatch(t, c);
        t->pOrderHint = 0;
        break;
      }
      case CYPH_CLAUSE_OPTIONAL_MATCH: compileOptional(t, c); break;
      case CYPH_CLAUSE_MANDATORY_MATCH: compileMandatory(t, c); break;
      case CYPH_CLAUSE_UNWIND:         compileUnwind(t, c); break;
      case CYPH_CLAUSE_LOAD_CSV:       compileLoadCsv(t, c); break;
      case CYPH_CLAUSE_WITH:           compileWith(t, c->pProj); break;
      case CYPH_CLAUSE_FILTER:
        if( c->pWhere ){
          if( containsAgg(c->pWhere) ){
            cypherParseError(t->p, "Invalid use of aggregating function in FILTER");
            break;
          }
          blkWhere(t, predSql(t, c->pWhere));
          if( t->bWrite ) t->bDirty = 1;
        }
        break;
      case CYPH_CLAUSE_CREATE:
        createPatterns(t, c->apPattern, c->nPattern, 0, 0, 0);
        break;
      case CYPH_CLAUSE_MERGE:          compileMerge(t, c); break;
      case CYPH_CLAUSE_CALL:
        compileCall(t, c, !bInner && c==pFirst && c->pNext==pEnd);
        break;
      case CYPH_CLAUSE_FOREACH:        compileForeach(t, c); break;
      case CYPH_CLAUSE_SET:
      case CYPH_CLAUSE_REMOVE:
        setItems(t, c->apSet, c->nSet, 0);
        break;
      case CYPH_CLAUSE_DELETE:
      case CYPH_CLAUSE_DETACH_DELETE:
        compileDelete(t, c);
        break;
      case CYPH_CLAUSE_RETURN:
        zFinal = compileReturn(t, c->pProj);
        if( zFinal==0 ) return 0;
        break;
      default:
        cypherParseError(t->p, "unsupported clause");
        return 0;
    }
  }
  if( tFailed(t) ) return 0;
  if( bInner ) return "";
  if( zFinal[0]==0 && pFirst && pFirst->pNext==pEnd && pFirst->eClause==CYPH_CLAUSE_CALL
   && pFirst->zProc && !procWrites(pFirst) ){
    /* A standalone CALL returns the fields it yields. */
    if( t->nProcOut==0 && !t->bWrite ){
      /* a procedure without outputs: no rows */
      CypherStr o;
      cypherStrInit(&o);
      cypherStrAppend(&o, "SELECT NULL AS \"\"", -1);
      emitBlockFiltered(t, &o, "0");
      zFinal = strTake(t, &o);
      t->nOut = 0;
    }else{
      CypherProjList *pj = (CypherProjList*)cypherAlloc(t->p, sizeof(CypherProjList));
      int k;
      if( pj==0 ) return 0;
      pj->apItem = (CypherProj**)cypherAlloc(t->p, sizeof(CypherProj*)*(t->nProcOut+1));
      if( pj->apItem==0 ) return 0;
      for(k=0; k<t->nProcOut; k++){
        CypherProj *it = (CypherProj*)cypherAlloc(t->p, sizeof(CypherProj));
        CypherExpr *e = (CypherExpr*)cypherAlloc(t->p, sizeof(CypherExpr));
        if( it==0 || e==0 ) return 0;
        e->eOp = CYPH_EXPR_VAR;
        e->zStr = t->azProcOut[k];
        it->pExpr = e;
        it->zText = t->azProcOut[k];
        pj->apItem[pj->nItem++] = it;
      }
      zFinal = compileReturn(t, pj);
      if( zFinal==0 ) return 0;
    }
  }
  if( !t->bWrite && zFinal[0]==0 ){
    cypherParseError(t->p, "Query cannot conclude with %s (must be RETURN or an update clause)",
        pFirst ? "this clause" : "nothing");
    return 0;
  }
  if( t->bWrite && zFinal[0]==0 ){
    CypherClause *pLast = pFirst;
    for(c=pFirst; c!=pEnd; c=c->pNext) pLast = c;
    if( !isWriteClause(pLast->eClause) && pLast->eClause!=CYPH_CLAUSE_FOREACH
     && pLast->eClause!=CYPH_CLAUSE_CALL ){
      cypherParseError(t->p,
        "Query cannot conclude with %s (must be RETURN or an update clause)",
        pLast->eClause==CYPH_CLAUSE_WITH ? "WITH" :
        pLast->eClause==CYPH_CLAUSE_UNWIND ? "UNWIND" :
        pLast->eClause==CYPH_CLAUSE_LOAD_CSV ? "LOAD CSV" : "MATCH");
      return 0;
    }
  }
  return zFinal;
}

/*
** UNION of queries that write: the parts run in turn, each seeing what the
** parts before it wrote, and each part's rows are set aside in a scratch
** table as it ends. The result is the rows of all parts (without
** duplicates for UNION).
*/
static char *compileWriteUnion(Translator *t){
  CypherParse *p = t->p;
  CypherClause *pStart = p->pAst->pFirst;
  char **azFirst = 0;
  int nFirst = 0, eKind = -1, bAll = 1, iAcc, k;
  CypherStr o;
  iAcc = ++t->nSave;
  if( t->nSave > t->nSaveMax ) t->nSaveMax = t->nSave;
  cypherStrAppendf(&t->script, "DELETE FROM temp.cypher_save%d; ", iAcc);
  for(;;){
    CypherClause *pEnd = pStart;
    char *zSel;
    while( pEnd && pEnd->eClause!=CYPH_CLAUSE_UNION ) pEnd = pEnd->pNext;
    if( pStart==pEnd ){
      cypherParseError(p, "UNION needs a query on both sides");
      return 0;
    }
    resetTranslator(t);
    t->azOut = 0;
    t->nOut = 0;
    t->zRawReturn = 0;
    cypherStrAppend(&t->script,
      "DELETE FROM temp.cypher_rows; INSERT INTO temp.cypher_rows(g) VALUES(0); ", -1);
    cypherStrAppend(&t->from, "FROM temp.cypher_rows s", -1);
    zSel = compilePart(t, pStart, pEnd, 0);
    if( zSel==0 ) return 0;
    if( zSel[0]==0 || t->zRawReturn==0 || t->zRawReturn[0]==0 ){
      cypherParseError(p, "All sub queries in a UNION must end with RETURN");
      return 0;
    }
    if( azFirst==0 ){
      azFirst = t->azOut;
      nFirst = t->nOut;
    }else{
      int bSame = nFirst==t->nOut;
      for(k=0; bSame && k<nFirst; k++){
        if( strcmp(azFirst[k], t->azOut[k])!=0 ) bSame = 0;
      }
      if( !bSame ){
        cypherParseError(p, "All sub queries in a UNION must have the same column names");
        return 0;
      }
    }
    if( nFirst > t->nSlotMax ) t->nSlotMax = nFirst;
    cypherStrAppendf(&t->script, "INSERT INTO temp.cypher_save%d(", iAcc);
    for(k=0; k<nFirst; k++) cypherStrAppendf(&t->script, "%sc%d", k ? "," : "", k);
    if( nFirst==0 ) cypherStrAppend(&t->script, "g", 1);
    cypherStrAppend(&t->script, ") SELECT ", -1);
    for(k=0; k<nFirst; k++) cypherStrAppendf(&t->script, "%sjson_quote(cypher_jval(o%d))", k ? "," : "", k);
    if( nFirst==0 ) cypherStrAppend(&t->script, "0", 1);
    cypherStrAppendf(&t->script, " FROM (%s); ", t->zRawReturn);
    if( pEnd==0 ) break;
    if( eKind>=0 && eKind!=pEnd->bAll ){
      cypherParseError(p, "Invalid combination of UNION and UNION ALL");
      return 0;
    }
    eKind = bAll = pEnd->bAll;
    pStart = pEnd->pNext;
  }
  t->azOut = azFirst;
  t->nOut = nFirst;
  cypherStrInit(&o);
  cypherStrAppend(&o, "SELECT json_group_array(json_array(", -1);
  for(k=0; k<nFirst; k++) cypherStrAppendf(&o, "%scypher_jval(cypher_value(c%d))", k ? "," : "", k);
  if( nFirst==0 ) cypherStrAppend(&o, "NULL", 4);
  cypherStrAppendf(&o, ")) FROM (SELECT %s", bAll ? "" : "DISTINCT ");
  for(k=0; k<nFirst; k++) cypherStrAppendf(&o, "%sc%d", k ? "," : "", k);
  if( nFirst==0 ) cypherStrAppend(&o, "g", 1);
  cypherStrAppendf(&o, " FROM temp.cypher_save%d)", iAcc);
  return strTake(t, &o);
}

int cypherTranslate(CypherParse *p, CypherStr *pOut){
  Translator t;
  CypherClause *c, *pStart;
  int bWrite = 0, bUnion = 0;
  memset(&t, 0, sizeof(t));
  t.p = p;
  p->nMaxSql = p->db ? sqlite3_limit(p->db, SQLITE_LIMIT_SQL_LENGTH, -1) : 0;
  pOut->nMax = p->nMaxSql;
  t.from.nMax = p->nMaxSql;
  t.where.nMax = p->nMaxSql;
  t.script.nMax = p->nMaxSql;

  if( p->pAst==0 || p->pAst->pFirst==0 ){
    cypherParseError(p, "empty query");
    return SQLITE_ERROR;
  }
  for(c=p->pAst->pFirst; c; c=c->pNext){
    if( hasWrite(c) || hasMandatory(c) ) bWrite = 1;
    if( c->eClause==CYPH_CLAUSE_UNION ) bUnion = 1;
  }

  if( !bWrite ){
    /* One SELECT; UNION parts joined with UNION [ALL]. */
    char **azFirst = 0;
    int nFirst = 0, eKind = -1;
    pStart = p->pAst->pFirst;
    for(;;){
      CypherClause *pEnd = pStart;
      char *zSel;
      while( pEnd && pEnd->eClause!=CYPH_CLAUSE_UNION ) pEnd = pEnd->pNext;
      if( pStart==pEnd ){
        cypherParseError(p, "UNION needs a query on both sides");
        break;
      }
      resetTranslator(&t);
      zSel = compilePart(&t, pStart, pEnd, 0);
      if( zSel==0 ) break;
      if( azFirst==0 ){
        azFirst = t.azOut;
        nFirst = t.nOut;
      }else{
        int k, bSame = nFirst==t.nOut;
        for(k=0; bSame && k<nFirst; k++){
          if( strcmp(azFirst[k], t.azOut[k])!=0 ) bSame = 0;
        }
        if( !bSame ){
          cypherParseError(p, "All sub queries in a UNION must have the same column names");
          break;
        }
      }
      if( bUnion ){
        cypherStrAppendf(pOut, "SELECT * FROM (%s)", zSel);
      }else{
        cypherStrAppend(pOut, zSel, -1);
      }
      if( pEnd==0 ) break;
      if( eKind>=0 && eKind!=pEnd->bAll ){
        cypherParseError(p, "Invalid combination of UNION and UNION ALL");
        break;
      }
      eKind = pEnd->bAll;
      cypherStrAppend(pOut, pEnd->bAll ? " UNION ALL " : " UNION ", -1);
      pStart = pEnd->pNext;
    }
    if( pOut->oom==2 || t.from.oom==2 || t.where.oom==2 ){
      sqlTooBig(&t);
    }else if( pOut->oom ){
      p->rc = SQLITE_NOMEM;
    }
    resetTranslator(&t);
    return p->rc ? p->rc : SQLITE_OK;
  }

  /* A write: a script over temp.cypher_rows, run by cypher_exec(). */
  {
    CypherConn *pConn = cypherConnGet(p->db);
    char *zFinal;
    int rc;
    int i;
    CypherStr args;
    if( pConn==0 ) return SQLITE_NOMEM;
    t.bWrite = 1;
    if( bUnion ){
      zFinal = compileWriteUnion(&t);
    }else{
      cypherStrAppend(&t.script,
        "DELETE FROM temp.cypher_rows; INSERT INTO temp.cypher_rows(g) VALUES(0); ", -1);
      cypherStrAppend(&t.from, "FROM temp.cypher_rows s", -1);
      zFinal = compilePart(&t, p->pAst->pFirst, 0, 0);
    }
    if( t.script.oom==2 || t.from.oom==2 || t.where.oom==2 ) sqlTooBig(&t);
    else if( t.script.oom ) p->rc = SQLITE_NOMEM;
    if( zFinal==0 || p->rc ){
      resetTranslator(&t);
      cypherStrFree(&t.script);
      return p->rc ? p->rc : SQLITE_ERROR;
    }
    rc = cypherEnsureScratch(p->db, t.nSlotMax, t.nOut, t.nSaveMax, t.bNeedDel);
    if( rc!=SQLITE_OK ){
      cypherParseError(p, "cannot create Cypherlite's temporary tables: %s",
                       sqlite3_errmsg(p->db));
      resetTranslator(&t);
      cypherStrFree(&t.script);
      return rc;
    }

    /* cypher_exec(token, script, final, 'names', $p1, $p2, ...) */
    strInit(&t, &args);
    {
      char *z = sqlite3_mprintf("%Q, %Q, %Q, '", pConn->zExecToken, strZ(&t.script),
                                zFinal[0] ? zFinal : 0);
      cypherStrAppend(&args, z, -1);
      sqlite3_free(z);
    }
    for(i=0; i<t.nParam; i++){
      cypherStrAppendf(&args, "%s$%s", i ? " " : "", t.azParam[i]);
    }
    cypherStrAppend(&args, "'", 1);
    for(i=0; i<t.nParam; i++) cypherStrAppendf(&args, ", $%s", t.azParam[i]);

    if( zFinal[0]==0 ){
      /* No rows to return. An INSERT that never inserts a row, so that
      ** sqlite3_stmt_readonly(), read-only connections and authorizers
      ** all see the write; if the script fails, SQLite rolls back this
      ** statement and with it everything the script did. */
      cypherStrAppendf(pOut,
        "INSERT INTO cypher_meta(key, value) SELECT NULL, NULL WHERE cypher_exec(%s) AND 0",
        strZ(&args));
    }else{
      /* Rows to return: cypher_exec() runs the script and the final
      ** SELECT and returns the rows as a JSON array; this INSERT stores
      ** them in temp.cypher_out and returns them with RETURNING. Being an
      ** INSERT, it is a write statement for the same reasons as above. */
      char **azName = t.azOut;
      int n = t.nOut;
      cypherStrAppend(pOut, "INSERT OR REPLACE INTO temp.cypher_out(rid", -1);
      for(i=0; i<n; i++) cypherStrAppendf(pOut, ",c%d", i);
      cypherStrAppend(pOut, ") SELECT key", -1);
      for(i=0; i<n; i++) cypherStrAppendf(pOut, ", cypher_out(cypher_value(value -> '$[%d]'))", i);
      cypherStrAppendf(pOut, " FROM json_each(cypher_exec(%s)) RETURNING ", strZ(&args));
      for(i=0; i<n; i++){
        char *zQ = sqlite3_mprintf("%w", azName[i]);
        cypherStrAppendf(pOut, "%sc%d AS \"%s\"", i ? ", " : "", i, zQ ? zQ : "");
        sqlite3_free(zQ);
      }
      if( n==0 ) cypherStrAppend(pOut, "NULL", 4);
    }
    if( args.oom==2 || pOut->oom==2 ) sqlTooBig(&t);
    else if( args.oom || pOut->oom ) p->rc = SQLITE_NOMEM;
    cypherStrFree(&args);
    cypherStrFree(&t.script);
    resetTranslator(&t);
  }
  return p->rc ? p->rc : SQLITE_OK;
}
