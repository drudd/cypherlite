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
**     cypher_edges, so n.name is json_extract(n7.properties, '$.name');
**   - any other variable is an SQL expression.
**
** MATCH adds tables and conditions to the block. Clauses that change the
** shape of the rows (WITH, OPTIONAL MATCH) close the block into a SELECT
** whose columns c0, c1, ... hold the variables, and start a new block that
** reads from it: node and relationship variables travel as their id and are
** joined back to cypher_nodes / cypher_edges; other values travel as JSON
** text (json_quote) and are read back with json_extract, which keeps
** strings, numbers, lists and maps apart.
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
  int bInAlias;
  char **azParam;    /* parameter names used, without the '$' */
  int nParam;
  char **azOut;      /* names of the RETURN columns */
  int nOut;
  int nSlotMax;      /* write mode: most slots used at once */
  CypherExpr *pPreWhere;  /* WITH's WHERE, applied before the projection */
  int iBlock;        /* id of the current block */
};

typedef struct Col Col;
struct Col {
  char *zName;
  int eKind;
  int bHidden;
};

/* --------------------------------------------------------------- */
/* Small helpers                                                    */
/* --------------------------------------------------------------- */

static char *tPrintf(Translator *t, const char *zFmt, ...){
  va_list ap;
  char *z, *zOut;
  va_start(ap, zFmt);
  z = sqlite3_vmprintf(zFmt, ap);
  va_end(ap);
  if( z==0 ){ t->p->rc = SQLITE_NOMEM; return 0; }
  zOut = cypherStrDup(t->p, z, -1);
  sqlite3_free(z);
  return zOut;
}

static char *newAlias(Translator *t, const char *zPrefix){
  return tPrintf(t, "%s%d", zPrefix, ++t->iAlias);
}

static int tFailed(Translator *t){ return t->p->rc!=0; }

/* Take the contents of a CypherStr as an arena string and reset it. */
static char *strTake(Translator *t, CypherStr *s){
  char *z = cypherStrDup(t->p, s->z ? s->z : "", s->n);
  cypherStrFree(s);
  return z;
}

static void strSet(CypherStr *s, const char *z){
  cypherStrFree(s);
  cypherStrAppend(s, z, -1);
}

static const char *strZ(CypherStr *s){ return s->z ? s->z : ""; }

/* --------------------------------------------------------------- */
/* Scope                                                            */
/* --------------------------------------------------------------- */

static Var *scopeFind(Translator *t, const char *zName){
  int i;
  if( zName==0 ) return 0;
  for(i=t->nVar-1; i>=0; i--){
    if( !t->apVar[i]->bAnon && strcmp(t->apVar[i]->zName, zName)==0 ){
      t->apVar[i]->bUsed = 1;
      return t->apVar[i];
    }
  }
  return 0;
}

/* Like scopeFind, for checks that do not read the variable's table. */
static Var *scopeLookup(Translator *t, const char *zName){
  int i;
  if( zName==0 ) return 0;
  for(i=t->nVar-1; i>=0; i--){
    if( !t->apVar[i]->bAnon && strcmp(t->apVar[i]->zName, zName)==0 ) return t->apVar[i];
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
      if( !v->bFlushed ) v->bUsed = 0;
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

static char *exprSql(Translator *t, CypherExpr *e){
  CypherStr s;
  cypherStrInit(&s);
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
  static const char *const azAgg[] = {"count","collect","sum","avg","min","max",0};
  int i;
  if( zName==0 ) return 0;
  for(i=0; azAgg[i]; i++){
    if( sqlite3_stricmp(zName, azAgg[i])==0 ) return 1;
  }
  return 0;
}

static int containsAgg(CypherExpr *e){
  int i;
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_PATTERN ) return 0;
  if( e->eOp==CYPH_EXPR_FUNC && isAggName(e->zStr) ) return 1;
  if( containsAgg(e->pLeft) || containsAgg(e->pRight) ) return 1;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( containsAgg(e->pList->apExpr[i]) ) return 1;
  }
  return 0;
}

/* True if e is certainly a number, so '+' can be SQL addition. */
static int isStaticNum(CypherExpr *e){
  if( e==0 ) return 0;
  switch( e->eOp ){
    case CYPH_EXPR_INT: case CYPH_EXPR_FLOAT: return 1;
    case CYPH_EXPR_UNARYOP: return isStaticNum(e->pLeft);
    case CYPH_EXPR_POW: return 1;
    case CYPH_EXPR_BINOP:
      if( e->iOp=='+' || e->iOp=='-' || e->iOp=='*' || e->iOp=='/' || e->iOp=='%' ){
        return isStaticNum(e->pLeft) && isStaticNum(e->pRight);
      }
      return 0;
  }
  return 0;
}

/* The variable named by e, if e is a bare variable bound in scope. */
static Var *exprVar(Translator *t, CypherExpr *e){
  if( e==0 || e->eOp!=CYPH_EXPR_VAR ) return 0;
  if( t->pAliasProj && !t->bInAlias ){
    int i;
    for(i=0; i<t->pAliasProj->nItem; i++){
      CypherProj *it = t->pAliasProj->apItem[i];
      if( it->zAlias && strcmp(it->zAlias, e->zStr)==0 ){
        return exprVar(t, it->pExpr);
      }
    }
  }
  return scopeFind(t, e->zStr);
}

static int isEntity(Var *v){ return v && (v->eKind==VK_NODE || v->eKind==VK_REL); }

static void emitNodeObj(CypherStr *o, const char *a){
  cypherStrAppendf(o, "cypher_node(%s.id,%s.labels,%s.properties)", a, a, a);
}
static void emitRelObj(CypherStr *o, const char *a){
  cypherStrAppendf(o, "cypher_rel(%s.id,%s.type,%s.src,%s.dst,%s.properties)",
                   a, a, a, a, a);
}

static void emitVarRef(Translator *t, CypherStr *o, const char *zName){
  Var *v;
  if( t->pAliasProj && !t->bInAlias ){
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
    emitNodeObj(o, v->zAlias);
  }else if( v->eKind==VK_REL ){
    emitRelObj(o, v->zAlias);
  }else{
    cypherStrAppendf(o, "(%s)", v->zAlias);
  }
}

/* Property k of the value x (a map, or a node/relationship object). */
static void emitValueProp(CypherStr *o, const char *x, const char *k){
  cypherStrAppendf(o,
    "(CASE WHEN json_type(%s,'$._props')='object' AND json_type(%s,'$._id') IS NOT NULL"
    " THEN json_extract(%s,'$._props.%s') ELSE json_extract(%s,'$.%s') END)",
    x, x, x, k, x, k);
}

static void emitPropAccess(Translator *t, CypherStr *o, CypherExpr *e){
  Var *v = exprVar(t, e->pLeft);
  if( isEntity(v) ){
    cypherStrAppendf(o, "json_extract(%s.properties,'$.%s')", v->zAlias, e->zStr);
  }else{
    char *x = exprSql(t, e->pLeft);
    emitValueProp(o, x, e->zStr);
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
  "replace", "replace",   "abs", "abs",           "sqrt", "sqrt",
  "exp", "exp",           "log", "ln",            "log10", "log10",
  "sin", "sin",           "cos", "cos",           "tan", "tan",
  "asin", "asin",         "acos", "acos",         "atan", "atan",
  "atan2", "atan2",       "degrees", "degrees",   "radians", "radians",
  "pi", "pi",             "sign", "sign",         "round", "round",
  "coalesce", "coalesce", "split", "cypher_split",
  "reverse", "cypher_reverse", "tostring", "cypher_tostring",
  "tointeger", "cypher_tointeger", "tofloat", "cypher_tofloat",
  "toboolean", "cypher_toboolean", "range", "cypher_range",
  "size", "cypher_size",  "length", "cypher_size",
  0, 0
};

static void emitArgs(Translator *t, CypherStr *o, CypherExpr *e, int iFirst){
  int i;
  for(i=iFirst; i<nArg(e); i++){
    if( i>iFirst ) cypherStrAppend(o, ",", 1);
    emitExpr(t, o, arg(e, i));
  }
}

static void emitFunc(Translator *t, CypherStr *o, CypherExpr *e){
  const char *zFn = e->zStr;
  CypherExpr *a0 = arg(e, 0);
  Var *v0 = exprVar(t, a0);
  int i;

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
      cypherStrAppendf(o, "(CASE WHEN %s.id IS NULL THEN NULL ELSE json(%s.labels) END)",
                       v0->zAlias, v0->zAlias);
    }else{
      char *x = exprSql(t, a0);
      cypherStrAppendf(o, "json_extract(%s,'$._labels')", x);
    }
    return;
  }
  if( sqlite3_stricmp(zFn,"type")==0 && nArg(e)==1 ){
    if( v0 && v0->eKind==VK_REL ){
      cypherStrAppendf(o, "%s.type", v0->zAlias);
    }else{
      char *x = exprSql(t, a0);
      cypherStrAppendf(o, "json_extract(%s,'$._type')", x);
    }
    return;
  }
  if( (sqlite3_stricmp(zFn,"keys")==0 || sqlite3_stricmp(zFn,"properties")==0)
   && nArg(e)==1 ){
    char *zMap;
    if( isEntity(v0) ){
      zMap = tPrintf(t, "%s.properties", v0->zAlias);
    }else{
      char *x = exprSql(t, a0);
      zMap = tPrintf(t, "coalesce(json_extract(%s,'$._props'),%s)", x, x);
    }
    if( sqlite3_stricmp(zFn,"keys")==0 ){
      cypherStrAppendf(o,
        "(SELECT json_group_array(key) FROM json_each(%s))", zMap);
    }else{
      cypherStrAppendf(o, "json(%s)", zMap);
    }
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
    char *s = exprSql(t, a0);
    char *n = exprSql(t, arg(e,1));
    cypherStrAppendf(o, "substr(%s,max(length(%s)-(%s)+1,1))", s, s, n);
    return;
  }

  /* Lists. */
  if( sqlite3_stricmp(zFn,"head")==0 && nArg(e)==1 ){
    cypherStrAppend(o, "json_extract(cypher_list(", -1);
    emitExpr(t, o, a0);
    cypherStrAppend(o, "),'$[0]')", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"last")==0 && nArg(e)==1 ){
    cypherStrAppend(o, "json_extract(cypher_list(", -1);
    emitExpr(t, o, a0);
    cypherStrAppend(o, "),'$[#-1]')", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"tail")==0 && nArg(e)==1 ){
    char *x = exprSql(t, a0);
    cypherStrAppendf(o,
      "(CASE WHEN %s IS NULL THEN NULL ELSE (SELECT json_group_array(value) FROM"
      " json_each(cypher_list(%s)) WHERE key>0) END)", x, x);
    return;
  }

  /* Numbers. */
  if( (sqlite3_stricmp(zFn,"ceil")==0 || sqlite3_stricmp(zFn,"floor")==0)
   && nArg(e)==1 ){
    cypherStrAppendf(o, "CAST(%s(", zFn);
    emitExpr(t, o, a0);
    cypherStrAppend(o, ") AS REAL)", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"rand")==0 && nArg(e)==0 ){
    cypherStrAppend(o, "((random() & 9007199254740991) / 9007199254740992.0)", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"e")==0 && nArg(e)==0 ){
    cypherStrAppend(o, "exp(1)", -1);
    return;
  }
  if( sqlite3_stricmp(zFn,"timestamp")==0 && nArg(e)==0 ){
    cypherStrAppend(o, "CAST(unixepoch('subsec')*1000 AS INTEGER)", -1);
    return;
  }

  /* Aggregates. */
  if( sqlite3_stricmp(zFn,"collect")==0 && nArg(e)==1 ){
    char *x = exprSql(t, a0);
    cypherStrAppendf(o, "json_group_array(%s%s) FILTER (WHERE %s IS NOT NULL)",
                     e->iOp==1 ? "DISTINCT " : "", x, x);
    return;
  }
  if( sqlite3_stricmp(zFn,"count")==0 && nArg(e)==1 ){
    if( a0->eOp==CYPH_EXPR_STAR ){
      cypherStrAppend(o, "count(*)", -1);
    }else if( isEntity(v0) && e->iOp!=1 ){
      cypherStrAppendf(o, "count(%s.id)", v0->zAlias);
    }else{
      cypherStrAppendf(o, "count(%s", e->iOp==1 ? "DISTINCT " : "");
      emitExpr(t, o, a0);
      cypherStrAppend(o, ")", 1);
    }
    return;
  }
  if( sqlite3_stricmp(zFn,"sum")==0 && nArg(e)==1 ){
    cypherStrAppendf(o, "coalesce(sum(%s", e->iOp==1 ? "DISTINCT " : "");
    emitExpr(t, o, a0);
    cypherStrAppend(o, "),0)", -1);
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

  /* Anything else is passed to SQL under its own name, so avg, min, max,
  ** and SQL functions such as printf() work. */
  cypherStrAppendf(o, "%s(", zFn);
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
    case CYPH_EXPR_PROP:
      if( isLit(e->pLeft, "ifsbl") ) typeError(t, "property access needs a map, node or relationship");
      break;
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

static void emitExpr(Translator *t, CypherStr *o, CypherExpr *e){
  int i;
  if( e==0 ){ cypherStrAppend(o, "NULL", 4); return; }
  checkExpr(t, e);
  switch( e->eOp ){
    case CYPH_EXPR_NULL:  cypherStrAppend(o, "NULL", 4); break;
    case CYPH_EXPR_TRUE:  cypherStrAppend(o, "1", 1); break;
    case CYPH_EXPR_FALSE: cypherStrAppend(o, "0", 1); break;
    case CYPH_EXPR_INT:   cypherStrAppendf(o, "%lld", e->iVal); break;
    case CYPH_EXPR_FLOAT: {
      char *z = sqlite3_mprintf("%!.17g", e->rVal);
      cypherStrAppend(o, z, -1);
      if( z && strchr(z,'.')==0 && strchr(z,'e')==0 && strchr(z,'n')==0 ){
        cypherStrAppend(o, ".0", 2);
      }
      sqlite3_free(z);
      break;
    }
    case CYPH_EXPR_STRING:
      cypherStrAppendQuoted(o, e->zStr, -1);
      break;
    case CYPH_EXPR_PARAM:
      noteParam(t, e->zStr);
      cypherStrAppendf(o, "$%s", e->zStr);
      break;
    case CYPH_EXPR_VAR:
      emitVarRef(t, o, e->zStr);
      break;
    case CYPH_EXPR_PROP:
      emitPropAccess(t, o, e);
      break;
    case CYPH_EXPR_LABEL_TEST: {
      /* n:A:B is a chain of label tests on n */
      CypherExpr *pBase = e;
      Var *v;
      char *zLabels;
      int k = 0;
      while( pBase->eOp==CYPH_EXPR_LABEL_TEST ) pBase = pBase->pLeft;
      v = exprVar(t, pBase);
      if( v && v->eKind==VK_NODE ){
        zLabels = tPrintf(t, "%s.labels", v->zAlias);
      }else{
        zLabels = tPrintf(t, "json_extract(%s,'$._labels')", exprSql(t, pBase));
      }
      cypherStrAppend(o, "(", 1);
      for(pBase=e; pBase->eOp==CYPH_EXPR_LABEL_TEST; pBase=pBase->pLeft){
        cypherStrAppendf(o, "%scypher_has_label(%s,'%s')", k++ ? " AND " : "",
                         zLabels, pBase->zStr);
      }
      cypherStrAppend(o, ")", 1);
      break;
    }
    case CYPH_EXPR_STAR:
      cypherStrAppend(o, "*", 1);
      break;
    case CYPH_EXPR_LIST:
      cypherStrAppend(o, "json_array(", -1);
      for(i=0; e->pList && i<e->pList->nExpr; i++){
        if( i ) cypherStrAppend(o, ",", 1);
        emitExpr(t, o, e->pList->apExpr[i]);
      }
      cypherStrAppend(o, ")", 1);
      break;
    case CYPH_EXPR_MAP:
      cypherStrAppend(o, "json_object(", -1);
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
      Var *vl = exprVar(t, e->pLeft);
      Var *vr = exprVar(t, e->pRight);
      if( (e->iOp=='=' || e->iOp==1) && isEntity(vl) && isEntity(vr) ){
        /* Nodes and relationships are equal when they are the same one. */
        cypherStrAppendf(o, "(%s.id %s %s.id)", vl->zAlias, cmpText(e->iOp), vr->zAlias);
      }else if( e->iOp=='+' ){
        if( isStaticNum(e->pLeft) && isStaticNum(e->pRight) ){
          emitBinary(t, o, "(%s + %s)", e->pLeft, e->pRight);
        }else{
          emitBinary(t, o, "cypher_add(%s,%s)", e->pLeft, e->pRight);
        }
      }else{
        char *l = exprSql(t, e->pLeft);
        char *r = exprSql(t, e->pRight);
        cypherStrAppendf(o, "(%s %s %s)", l, cmpText(e->iOp), r);
      }
      break;
    }
    case CYPH_EXPR_POW:
      emitBinary(t, o, "pow(%s,%s)", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_UNARYOP:
      cypherStrAppend(o, "(-", 2);
      emitExpr(t, o, e->pLeft);
      cypherStrAppend(o, ")", 1);
      break;
    case CYPH_EXPR_AND:
      emitBinary(t, o, "(%s AND %s)", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_OR:
      emitBinary(t, o, "(%s OR %s)", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_XOR:
      emitBinary(t, o, "((%s) <> (%s))", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_NOT:
      cypherStrAppend(o, "(NOT ", -1);
      emitExpr(t, o, e->pLeft);
      cypherStrAppend(o, ")", 1);
      break;
    case CYPH_EXPR_IS_NULL:
    case CYPH_EXPR_IS_NOT_NULL: {
      Var *v = exprVar(t, e->pLeft);
      const char *zOp = e->eOp==CYPH_EXPR_IS_NULL ? "IS NULL" : "IS NOT NULL";
      if( isEntity(v) ){
        cypherStrAppendf(o, "(%s.id %s)", v->zAlias, zOp);
      }else{
        cypherStrAppend(o, "(", 1);
        emitExpr(t, o, e->pLeft);
        cypherStrAppendf(o, " %s)", zOp);
      }
      break;
    }
    case CYPH_EXPR_IN:
      emitBinary(t, o, "(%s IN (SELECT value FROM json_each(cypher_list(%s))))",
                 e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_STARTS:
      emitBinary(t, o, "cypher_starts_with(%s,%s)", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_ENDS:
      emitBinary(t, o, "cypher_ends_with(%s,%s)", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_CONTAINS:
      emitBinary(t, o, "cypher_contains(%s,%s)", e->pLeft, e->pRight);
      break;
    case CYPH_EXPR_REGEX:
      /* =~ must match the whole string. */
      { char *zs = exprSql(t, e->pLeft); char *zp = exprSql(t, e->pRight);
        cypherStrAppendf(o, "regexp('^('||(%s)||')$',%s)", zp, zs); }
      break;
    case CYPH_EXPR_CASE:
      cypherStrAppend(o, "(CASE", -1);
      if( e->pLeft ){
        cypherStrAppend(o, " ", 1);
        emitExpr(t, o, e->pLeft);
      }
      for(i=0; i+1<e->pList->nExpr; i+=2){
        cypherStrAppend(o, " WHEN ", -1);
        emitExpr(t, o, e->pList->apExpr[i]);
        cypherStrAppend(o, " THEN ", -1);
        emitExpr(t, o, e->pList->apExpr[i+1]);
      }
      if( e->pRight ){
        cypherStrAppend(o, " ELSE ", -1);
        emitExpr(t, o, e->pRight);
      }
      cypherStrAppend(o, " END)", -1);
      break;
    case CYPH_EXPR_INDEX: {
      Var *v = exprVar(t, e->pLeft);
      char *ix = exprSql(t, e->pRight);
      char *x = isEntity(v) ? tPrintf(t, "%s.properties", v->zAlias)
                            : exprSql(t, e->pLeft);
      cypherStrAppendf(o,
        "json_extract(%s, CASE WHEN typeof(%s)='text' THEN '$.'||json_quote(%s)"
        " WHEN (%s)<0 THEN '$[#'||(%s)||']' ELSE '$['||(%s)||']' END)",
        x,
        ix, ix, ix, ix, ix);
      break;
    }
    case CYPH_EXPR_SLICE: {
      char *x = exprSql(t, e->pLeft);
      CypherExpr *pFrom = e->pList->apExpr[0];
      CypherExpr *pTo = e->pList->apExpr[1];
      char *zL = tPrintf(t, "cypher_list(%s)", x);
      char *zLen = tPrintf(t, "json_array_length(%s)", zL);
      cypherStrAppendf(o,
        "(CASE WHEN %s IS NULL THEN NULL ELSE (SELECT json_group_array(value) FROM json_each(%s) WHERE 1",
        x, zL);
      if( pFrom ){
        char *f = exprSql(t, pFrom);
        cypherStrAppendf(o, " AND key >= (CASE WHEN (%s)<0 THEN %s+(%s) ELSE (%s) END)",
                         f, zLen, f, f);
      }
      if( pTo ){
        char *z = exprSql(t, pTo);
        cypherStrAppendf(o, " AND key < (CASE WHEN (%s)<0 THEN %s+(%s) ELSE (%s) END)",
                         z, zLen, z, z);
      }
      cypherStrAppend(o, ") END)", -1);
      break;
    }
    case CYPH_EXPR_LISTCOMP:
    case CYPH_EXPR_QUANT: {
      /* The variable is bound to each element in a subquery over the list. */
      const char *zJ = newAlias(t, "j");
      char *zL = exprSql(t, e->pLeft);
      int nVar0 = t->nVar;
      char *zPred = 0, *zProj = 0;
      scopeAdd(t, e->zStr, tPrintf(t, "%s.value", zJ), VK_VALUE);
      if( e->pRight ) zPred = exprSql(t, e->pRight);
      if( e->eOp==CYPH_EXPR_LISTCOMP ){
        zProj = (e->pList && e->pList->nExpr) ? exprSql(t, e->pList->apExpr[0])
                                              : tPrintf(t, "%s.value", zJ);
      }
      t->nVar = nVar0;
      if( e->eOp==CYPH_EXPR_LISTCOMP ){
        cypherStrAppendf(o,
          "(CASE WHEN %s IS NULL THEN NULL ELSE (SELECT json_group_array(%s)"
          " FROM json_each(cypher_list(%s)) %s%s%s) END)",
          zL, zProj, zL, zJ, zPred ? " WHERE " : "", zPred ? zPred : "");
      }else{
        /* Counts of elements for which the predicate is true, false, null. */
        static const char *const azQ[] = {
          "CASE WHEN f>0 THEN 0 WHEN n>0 THEN NULL ELSE 1 END",            /* all */
          "CASE WHEN t>0 THEN 1 WHEN n>0 THEN NULL ELSE 0 END",            /* any */
          "CASE WHEN t>0 THEN 0 WHEN n>0 THEN NULL ELSE 1 END",            /* none */
          "CASE WHEN t>1 THEN 0 WHEN n>0 THEN NULL WHEN t=1 THEN 1 ELSE 0 END" /* single */
        };
        cypherStrAppendf(o,
          "(CASE WHEN %s IS NULL THEN NULL ELSE (SELECT %s FROM (SELECT"
          " coalesce(sum((%s) IS 1),0) AS t, coalesce(sum((%s) IS 0),0) AS f,"
          " coalesce(sum((%s) IS NULL),0) AS n FROM json_each(cypher_list(%s)) %s)) END)",
          zL, azQ[e->iOp & 3], zPred, zPred, zPred, zL, zJ);
      }
      break;
    }
    case CYPH_EXPR_PATTERN: {
      char *zSub;
      CypherPattern *pat = e->pPattern;
      for(i=0; i<pat->nNode; i++){
        if( pat->apNode[i]->zVar && !scopeLookup(t, pat->apNode[i]->zVar) ){
          cypherParseError(t->p, "Variable `%s` not defined (a pattern predicate cannot"
                           " introduce new variables)", pat->apNode[i]->zVar);
        }
        if( i<pat->nNode-1 && pat->apRel[i]->zVar && !scopeLookup(t, pat->apRel[i]->zVar) ){
          cypherParseError(t->p, "Variable `%s` not defined (a pattern predicate cannot"
                           " introduce new variables)", pat->apRel[i]->zVar);
        }
      }
      zSub = existsSubquery(t, &e->pPattern, 1, 0);
      cypherStrAppendf(o, "EXISTS (%s)", zSub ? zSub : "SELECT 1");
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

static void emitTypeList(CypherStr *o, CypherRelPat *rel){
  int i;
  cypherStrAppend(o, "(", 1);
  for(i=0; i<rel->nType; i++){
    if( i ) cypherStrAppend(o, ",", 1);
    cypherStrAppendQuoted(o, rel->azTypes[i], -1);
  }
  cypherStrAppend(o, ")", 1);
}

/* Conditions on alias for the labels and property map of a node pattern. */
static void nodeConds(Translator *t, const char *zAlias, CypherNodePat *n){
  int i;
  for(i=0; i<n->nLabel; i++){
    blkWhere(t, tPrintf(t, "cypher_has_label(%s.labels,'%s')", zAlias, n->azLabels[i]));
  }
  if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
    for(i=0; i<n->pProps->pList->nExpr; i++){
      char *v = exprSql(t, n->pProps->pList->apExpr[i]);
      blkWhere(t, tPrintf(t, "json_extract(%s.properties,'$.%s') = %s",
                          zAlias, n->pProps->azKeys[i], v));
    }
  }
}

/* The alias of the node of a pattern element, joining it if it is new. */
static const char *matchNode(Translator *t, CypherNodePat *n, int bAlone){
  Var *v = n->zVar ? scopeFind(t, n->zVar) : 0;
  const char *zAlias;
  if( v ){
    if( v->eKind!=VK_NODE ){
      cypherParseError(t->p, "Variable `%s` already declared as a %s",
          n->zVar, v->eKind==VK_REL ? "relationship" : "value");
      return "NULL";
    }
    zAlias = v->zAlias;
    if( bAlone ) blkWhere(t, tPrintf(t, "%s.id IS NOT NULL", zAlias));
  }else{
    zAlias = newAlias(t, "n");
    blkJoin(t, tPrintf(t, "cypher_nodes %s", zAlias));
    scopeAdd(t, n->zVar, zAlias, VK_NODE);
  }
  nodeConds(t, zAlias, n);
  return zAlias;
}

/* A variable-length relationship: a recursive walk over cypher_edges
** that never uses the same relationship twice in one path. */
static void matchVarLength(Translator *t, CypherRelPat *rel,
                           const char *zPrev, const char *zNext){
  const char *zW = newAlias(t, "w");
  CypherStr flt, sub;
  int i, d;
  int nDir = rel->eDir==0 ? 2 : 1;
  cypherStrInit(&flt);
  cypherStrInit(&sub);
  cypherStrAppend(&flt, "1", 1);
  if( rel->nType>0 ){
    cypherStrAppend(&flt, " AND e.type IN ", -1);
    emitTypeList(&flt, rel);
  }
  if( rel->pProps && rel->pProps->eOp==CYPH_EXPR_MAP ){
    for(i=0; i<rel->pProps->pList->nExpr; i++){
      char *v = exprSql(t, rel->pProps->pList->apExpr[i]);
      cypherStrAppendf(&flt, " AND json_extract(e.properties,'$.%s') = %s",
                       rel->pProps->azKeys[i], v);
    }
  }
  cypherStrAppendf(&sub, "(WITH RECURSIVE %s_t(st,en,depth,path) AS (", zW);
  for(d=0; d<nDir; d++){
    /* d==0: follow the arrow (or src->dst if undirected); d==1: reverse */
    int bRev = (rel->eDir==-1) ^ (d==1);
    const char *zFrom = bRev ? "dst" : "src";
    const char *zTo = bRev ? "src" : "dst";
    if( d ) cypherStrAppend(&sub, " UNION ALL ", -1);
    cypherStrAppendf(&sub,
      "SELECT e.%s, e.%s, 1, ','||e.id||',' FROM cypher_edges e WHERE %s",
      zFrom, zTo, strZ(&flt));
  }
  for(d=0; d<nDir; d++){
    int bRev = (rel->eDir==-1) ^ (d==1);
    const char *zFrom = bRev ? "dst" : "src";
    const char *zTo = bRev ? "src" : "dst";
    cypherStrAppendf(&sub,
      " UNION ALL SELECT w.st, e.%s, w.depth+1, w.path||e.id||',' FROM %s_t w"
      " JOIN cypher_edges e ON e.%s = w.en WHERE %s AND instr(w.path, ','||e.id||',')=0",
      zTo, zW, zFrom, strZ(&flt));
    if( rel->iMax>=0 ) cypherStrAppendf(&sub, " AND w.depth < %d", rel->iMax);
  }
  cypherStrAppendf(&sub, ") SELECT st, en, path FROM %s_t WHERE depth >= %d",
                   zW, rel->iMin<1 ? 1 : rel->iMin);
  if( rel->iMax>=0 ) cypherStrAppendf(&sub, " AND depth <= %d", rel->iMax);
  if( rel->iMin==0 ){
    cypherStrAppend(&sub, " UNION ALL SELECT id, id, ',' FROM cypher_nodes", -1);
  }
  cypherStrAppendf(&sub, ") %s", zW);
  blkJoin(t, strZ(&sub));
  blkWhere(t, tPrintf(t, "%s.st = %s.id", zW, zPrev));
  blkWhere(t, tPrintf(t, "%s.en = %s.id", zW, zNext));
  cypherStrFree(&flt);
  cypherStrFree(&sub);
  if( rel->zVar ){
    if( scopeLookup(t, rel->zVar) ){
      cypherParseError(t->p, "Variable `%s` already declared", rel->zVar);
      return;
    }
    /* The relationships along the path, in order. */
    scopeAdd(t, rel->zVar, tPrintf(t,
      "json((SELECT json_group_array(cypher_rel(e.id,e.type,e.src,e.dst,e.properties))"
      " FROM (SELECT e.* FROM json_each('['||trim(%s.path,',')||']') j"
      " JOIN cypher_edges e ON e.id=j.value ORDER BY j.key) e))", zW), VK_VALUE);
  }
}

/* Add one pattern to the current block. Appends the aliases of its
** fixed-length relationships to *pazRel so that the caller can require
** them to be distinct. */
static void matchPattern(Translator *t, CypherPattern *pat,
                         char ***pazRel, int *pnRel){
  const char *zPrev;
  int i;
  if( pat->zPathVar ){
    cypherParseError(t->p, "named paths (%s = ...) are not supported", pat->zPathVar);
    return;
  }
  if( pat->nNode==0 ) return;
  zPrev = matchNode(t, pat->apNode[0], pat->nNode==1);
  for(i=0; i<pat->nNode-1 && !tFailed(t); i++){
    CypherRelPat *rel = pat->apRel[i];
    /* Join the far node first so the relationship can refer to it. */
    const char *zNext = matchNode(t, pat->apNode[i+1], 0);
    if( rel->bVarLen ){
      matchVarLength(t, rel, zPrev, zNext);
    }else{
      Var *v = rel->zVar ? scopeFind(t, rel->zVar) : 0;
      const char *zR;
      if( v ){
        if( v->eKind!=VK_REL ){
          cypherParseError(t->p, "Variable `%s` already declared as a %s",
              rel->zVar, v->eKind==VK_NODE ? "node" : "value");
          return;
        }
        zR = v->zAlias;
      }else{
        zR = newAlias(t, "r");
        blkJoin(t, tPrintf(t, "cypher_edges %s", zR));
        scopeAdd(t, rel->zVar, zR, VK_REL);
        if( pazRel ){
          char **a = (char**)cypherAlloc(t->p, sizeof(char*)*(*pnRel+1));
          if( a ){
            if( *pazRel ) memcpy(a, *pazRel, sizeof(char*)*(*pnRel));
            a[(*pnRel)++] = (char*)zR;
            *pazRel = a;
          }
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
      if( rel->nType>0 ){
        CypherStr ty;
        cypherStrInit(&ty);
        cypherStrAppendf(&ty, "%s.type IN ", zR);
        emitTypeList(&ty, rel);
        blkWhere(t, strTake(t, &ty));
      }
      if( rel->pProps && rel->pProps->eOp==CYPH_EXPR_MAP ){
        int k;
        for(k=0; k<rel->pProps->pList->nExpr; k++){
          char *val = exprSql(t, rel->pProps->pList->apExpr[k]);
          blkWhere(t, tPrintf(t, "json_extract(%s.properties,'$.%s') = %s",
                              zR, rel->pProps->azKeys[k], val));
        }
      }
    }
    zPrev = zNext;
  }
}

/* Add the patterns of one MATCH (and its WHERE) to the current block. */
static void matchPatterns(Translator *t, CypherPattern **ap, int n, CypherExpr *pWhere){
  char **azRel = 0;
  int nRel = 0;
  int i, j;
  for(i=0; i<n && !tFailed(t); i++){
    matchPattern(t, ap[i], &azRel, &nRel);
  }
  /* Within one MATCH, a relationship is matched at most once per row. */
  for(i=0; i<nRel; i++){
    for(j=i+1; j<nRel; j++){
      blkWhere(t, tPrintf(t, "%s.id <> %s.id", azRel[i], azRel[j]));
    }
  }
  if( pWhere && !tFailed(t) ){
    blkWhere(t, exprSql(t, pWhere));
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
    cypherStrAppendf(o, "json_quote(%s)", v->zAlias);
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
    cypherStrAppendf(&t->from, "FROM (%s) %s", zSelect, zS);
  }
  t->nVar = 0;
  t->iBlock++;
  for(i=0; i<nCol; i++){
    Var *v;
    if( aCol[i].eKind==VK_VALUE ){
      v = scopeAdd(t, aCol[i].zName, tPrintf(t, "json_extract(%s.c%d,'$')", zS, i), VK_VALUE);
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

/* Close the current block, keeping every carried variable. */
static void materialize(Translator *t){
  Col *aCol;
  Var **apVar;
  int n = carriedCols(t, &aCol, &apVar);
  char *zSel = selectCarried(t, apVar, n, 0);
  stageFrom(t, zSel, aCol, n);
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
    }else{
      a[n].zName = it->zText ? it->zText : tPrintf(t, "col%d", i);
    }
    a[n].pExpr = e;
    if( e->eOp==CYPH_EXPR_PATTERN ){
      cypherParseError(t->p, "a pattern cannot be used as a value in %s",
                       bWith ? "WITH" : "RETURN");
      return 0;
    }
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
static char *limitExpr(Translator *t, CypherExpr *e, const char *zWhat){
  if( e->eOp==CYPH_EXPR_INT ) return tPrintf(t, "%lld", e->iVal);
  if( e->eOp==CYPH_EXPR_FLOAT
   || (e->eOp==CYPH_EXPR_UNARYOP && e->pLeft
       && (e->pLeft->eOp==CYPH_EXPR_INT || e->pLeft->eOp==CYPH_EXPR_FLOAT)) ){
    cypherParseError(t->p,
      "Invalid input for %s: expected a non-negative integer", zWhat);
    return 0;
  }
  return tPrintf(t, "cypher_nonneg(%s,'%s')", exprSql(t, e), zWhat);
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
  for(i=0; i<n; i++) bAgg |= a[i].bAgg;
  cypherStrAppend(&o, "SELECT ", -1);
  if( pj->bDistinct ) cypherStrAppend(&o, "DISTINCT ", -1);
  for(i=0; i<n; i++){
    if( i ) cypherStrAppend(&o, ", ", 2);
    if( eMode==0 ){
      if( a[i].pVar ){
        emitCarry(&o, a[i].pVar);
      }else{
        cypherStrAppend(&o, "json_quote(", -1);
        emitExpr(t, &o, a[i].pExpr);
        cypherStrAppend(&o, ")", 1);
      }
      cypherStrAppendf(&o, " AS c%d", i);
    }else{
      emitExpr(t, &o, a[i].pExpr);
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
    emitExpr(t, &w, t->pPreWhere);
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
    cypherStrAppend(&tail, " ORDER BY ", -1);
    for(i=0; i<pj->pOrderBy->nExpr; i++){
      CypherExpr *e = pj->pOrderBy->apExpr[i];
      Var *v = exprVar(t, e);
      if( i ) cypherStrAppend(&tail, ", ", 2);
      if( isEntity(v) ){
        cypherStrAppendf(&tail, "%s.id", v->zAlias);
      }else{
        emitExpr(t, &tail, e);
      }
      /* Cypher sorts null after everything else. */
      if( pj->aOrderDir && pj->aOrderDir[i]<0 ){
        cypherStrAppend(&tail, " DESC NULLS FIRST", -1);
      }else{
        cypherStrAppend(&tail, " NULLS LAST", -1);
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
  int n, i;
  char *zSel;
  n = buildItems(t, pj, 1, &a);
  if( tFailed(t) ) return;
  /* Hidden bookkeeping values do not survive WITH. */
  aCol = (Col*)cypherAlloc(t->p, sizeof(Col)*(n+1));
  if( aCol==0 ) return;
  for(i=0; i<n; i++){
    aCol[i].zName = a[i].zName;
    aCol[i].eKind = a[i].pVar ? a[i].pVar->eKind : VK_VALUE;
  }
  {
    int bAgg = 0;
    for(i=0; i<n; i++) bAgg |= a[i].bAgg;
    if( pj->pWhere && !bAgg && !pj->bDistinct && !pj->pSkip && !pj->pLimit ){
      t->pPreWhere = pj->pWhere;
    }
  }
  zSel = projSelect(t, pj, a, n, 0);
  if( t->pPreWhere ){
    t->pPreWhere = 0;
    if( tFailed(t) ) return;
    stageFrom(t, zSel, aCol, n);
    return;
  }
  if( tFailed(t) ) return;
  stageFrom(t, zSel, aCol, n);
  if( pj->pWhere ){
    blkWhere(t, exprSql(t, pj->pWhere));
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
  char *x = exprSql(t, c->pUnwindExpr);
  if( scopeLookup(t, c->zUnwindAlias) ){
    cypherParseError(t->p, "Variable `%s` already declared", c->zUnwindAlias);
    return;
  }
  blkJoin(t, tPrintf(t, "json_each(cypher_list(%s)) %s", x, zU));
  scopeAdd(t, c->zUnwindAlias, tPrintf(t, "%s.value", zU), VK_VALUE);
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
    if( azA==0 ) return;
    if( pat->zPathVar ){
      cypherParseError(t->p, "named paths (%s = ...) are not supported", pat->zPathVar);
      return;
    }
    for(j=0; j<pat->nNode && !tFailed(t); j++){
      CypherNodePat *n = pat->apNode[j];
      Var *v = n->zVar ? scopeLookup(t, n->zVar) : 0;
      int bForce = inList(n->zVar, azForce, nForce);
      CypherStr ins;
      int k, iSlot;
      if( v && !bForce ){
        if( v->eKind!=VK_NODE ){
          cypherParseError(t->p, "Variable `%s` already declared", n->zVar);
          return;
        }
        if( n->nLabel>0 || n->pProps || pat->nNode==1 ){
          cypherParseError(t->p, "Variable `%s` already declared", n->zVar);
          return;
        }
        azA[j] = v->zSlot;
        continue;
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
      if( rel->zVar ){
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
      }
    }
  }
}

/* " WHERE <zFilter>" or "" */
static char *whereFilter(Translator *t, const char *zFilter){
  return zFilter ? tPrintf(t, " WHERE %s", zFilter) : "";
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
      /* The new value, computed from the row that holds the target. */
      CypherStr val;
      Var *vv = exprVar(t, si->pValue);
      cypherStrInit(&val);
      cypherStrAppend(&val, "json((SELECT json_quote(", -1);
      if( si->eKind!=0 && isEntity(vv) ){
        cypherStrAppendf(&val, "json(%s.properties)", vv->zAlias);
      }else{
        emitExpr(t, &val, si->pValue);
      }
      cypherStrAppend(&val, ")", 1);
      {
        char *zCond = tPrintf(t, "s.c%d = tgt.id%s%s", v->iSlot,
                              zFilter ? " AND " : "", zFilter ? zFilter : "");
        emitBlockFiltered(t, &val, zCond);
      }
      cypherStrAppend(&val, " LIMIT 1))", -1);
      if( si->eKind==0 ){
        cypherStrAppendf(&t->script,
          "UPDATE %s AS tgt SET properties = json_patch(tgt.properties, json_object('%s', %s))"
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
      cypherStrAppendf(&t->script,
        "UPDATE cypher_nodes SET labels = json_insert(labels,'$[#]','%s')"
        " WHERE id IN %s AND NOT cypher_has_label(labels,'%s'); ",
        si->zLabel, zIds, si->zLabel);
    }else if( si->eKind==4 ){
      cypherStrAppendf(&t->script,
        "UPDATE %s SET properties = json_remove(properties,'$.%s') WHERE id IN %s; ",
        zTbl, si->zProp, zIds);
    }else if( si->eKind==5 ){
      cypherStrAppendf(&t->script,
        "UPDATE cypher_nodes SET labels = (SELECT json_group_array(value) FROM json_each(labels)"
        " WHERE value <> '%s') WHERE id IN %s AND cypher_has_label(labels,'%s'); ",
        si->zLabel, zIds, si->zLabel);
    }
  }
}

static void compileDelete(Translator *t, CypherClause *c){
  int i, pass;
  int bDetach = c->eClause==CYPH_CLAUSE_DETACH_DELETE;
  ensureStored(t);
  if( c->pDelTargets==0 ) return;
  for(i=0; i<c->pDelTargets->nExpr; i++){
    CypherExpr *e = c->pDelTargets->apExpr[i];
    Var *v = e->eOp==CYPH_EXPR_VAR ? scopeLookup(t, e->zStr) : 0;
    if( e->eOp==CYPH_EXPR_NULL ) continue;
    if( v==0 ){
      if( e->eOp==CYPH_EXPR_VAR ){
        cypherParseError(t->p, "Variable `%s` not defined", e->zStr);
      }else{
        cypherParseError(t->p, "DELETE supports only variables");
      }
      return;
    }
    if( !isEntity(v) ){
      cypherParseError(t->p, "Type mismatch: `%s` is not a node or relationship", v->zName);
      return;
    }
  }
  /* Relationships first, so that deleting a node together with its
  ** relationships in one DELETE works without DETACH. */
  for(pass=0; pass<2; pass++){
    for(i=0; i<c->pDelTargets->nExpr; i++){
      CypherExpr *eT = c->pDelTargets->apExpr[i];
      Var *v = eT->eOp==CYPH_EXPR_VAR ? scopeLookup(t, eT->zStr) : 0;
      char *zIds;
      if( v==0 ) continue;
      zIds = tPrintf(t, "(SELECT s.c%d FROM temp.cypher_rows s)", v->iSlot);
      if( pass==0 && v->eKind==VK_REL ){
        cypherStrAppendf(&t->script, "DELETE FROM cypher_edges WHERE id IN %s; ", zIds);
      }else if( pass==1 && v->eKind==VK_NODE ){
        if( bDetach ){
          cypherStrAppendf(&t->script,
            "DELETE FROM cypher_edges WHERE src IN %s OR dst IN %s; ", zIds, zIds);
        }else{
          cypherStrAppendf(&t->script,
            "SELECT cypher_raise('Cannot delete node<'||id||'>, because it still has"
            " relationships. To delete this node, you must first delete its relationships"
            " or use DETACH DELETE.') FROM cypher_nodes WHERE id IN %s AND (EXISTS"
            " (SELECT 1 FROM cypher_edges WHERE src = cypher_nodes.id) OR EXISTS"
            " (SELECT 1 FROM cypher_edges WHERE dst = cypher_nodes.id)); ", zIds);
        }
      }
    }
    if( pass==1 ){
      for(i=0; i<c->pDelTargets->nExpr; i++){
        CypherExpr *eT = c->pDelTargets->apExpr[i];
        Var *v = eT->eOp==CYPH_EXPR_VAR ? scopeLookup(t, eT->zStr) : 0;
        if( v && v->eKind==VK_NODE ){
          cypherStrAppendf(&t->script,
            "DELETE FROM cypher_nodes WHERE id IN (SELECT s.c%d FROM temp.cypher_rows s); ",
            v->iSlot);
        }
      }
    }
  }
}

/* Add a hidden value variable read from a new slot. */
static Var *hiddenSlot(Translator *t, const char *zName, int *piSlot){
  int iSlot = newSlot(t);
  Var *v = scopeAdd(t, zName, tPrintf(t, "json_extract(s.c%d,'$')", iSlot), VK_VALUE);
  if( v ){
    v->bHidden = 1;
    v->iSlot = iSlot;
    v->zSlot = tPrintf(t, "s.c%d", iSlot);
  }
  *piSlot = iSlot;
  return v;
}

/*
** MERGE: bind the pattern where it exists, create it where it does not.
** A hidden flag records, per row, whether the pattern was created, for
** ON CREATE SET and ON MATCH SET.
*/
static void compileMerge(Translator *t, CypherClause *c){
  CypherPattern *pat = c->apPattern[0];
  char **azNew = 0;
  int nNew = 0, i, iFlag;
  Var *pFlag;
  char *zFlag;
  ensureStored(t);
  if( pat==0 || pat->nNode==0 ) return;
  if( pat->zPathVar ){
    cypherParseError(t->p, "named paths (%s = ...) are not supported", pat->zPathVar);
    return;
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
    Var *pMax = hiddenSlot(t, " merge_max", &iMax);
    const char *zM = newAlias(t, "m");
    cypherStrAppendf(&t->script,
      "UPDATE temp.cypher_rows SET c%d = (SELECT coalesce(max(id),0) FROM cypher_nodes); ",
      iMax);
    cypherStrInit(&pred);
    cypherStrAppend(&pred, "1", 1);
    for(k=0; k<n->nLabel; k++){
      cypherStrAppendf(&pred, " AND cypher_has_label(%s.labels,'%s')", zM, n->azLabels[k]);
    }
    if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
      for(k=0; k<n->pProps->pList->nExpr; k++){
        char *val = exprSql(t, n->pProps->pList->apExpr[k]);
        cypherStrAppendf(&pred, " AND json_extract(%s.properties,'$.%s') = %s",
                         zM, n->pProps->azKeys[k], val);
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
        tPrintf(t, "NOT EXISTS (SELECT 1 FROM cypher_nodes %s WHERE %s)", zM, strZ(&pred)));
    cypherStrAppend(&ins, " ORDER BY s.rid; ", -1);
    cypherStrAppend(&t->script, strZ(&ins), ins.n);
    cypherStrFree(&ins);
    cypherStrFree(&pred);
    /* Now match it. */
    matchPatterns(t, c->apPattern, 1, 0);
    {
      const char *zA = t->apVar[t->nVar-1]->zAlias;  /* the node just matched */
      pFlag = scopeAdd(t, " merge_created", tPrintf(t, "(%s.id > %s)", zA, pMax->zAlias), VK_VALUE);
      if( pFlag ) pFlag->bHidden = 1;
    }
    t->bDirty = 1;
    materialize(t);
    scopeDrop(t, scopeFind(t, " merge_max"));
  }else{
    /* Any other pattern: match it where possible (flag 0), keep the other
    ** rows with NULLs (flag 1), then create the pattern for those. */
    pFlag = scopeAdd(t, " merge_created", "0", VK_VALUE);
    if( pFlag ) pFlag->bHidden = 1;
    compileOptionalCore(t, c->apPattern, 1, 0, pFlag);
    if( tFailed(t) ) return;
    pFlag = scopeFind(t, " merge_created");
    zFlag = tPrintf(t, "%s = 1", pFlag->zAlias);
    if( azNew==0 ) azNew = (char**)cypherAlloc(t->p, sizeof(char*));
    createPatterns(t, c->apPattern, 1, zFlag, azNew, nNew);
  }
  pFlag = scopeFind(t, " merge_created");
  if( pFlag==0 || tFailed(t) ) return;
  iFlag = pFlag->iSlot;
  if( c->nOnCreate ){
    setItems(t, c->apOnCreate, c->nOnCreate, tPrintf(t, "json_extract(s.c%d,'$') = 1", iFlag));
  }
  if( c->nOnMatch ){
    setItems(t, c->apOnMatch, c->nOnMatch, tPrintf(t, "json_extract(s.c%d,'$') = 0", iFlag));
  }
  scopeDrop(t, pFlag);
}

/* --------------------------------------------------------------- */
/* Top level                                                        */
/* --------------------------------------------------------------- */

static int isWriteClause(int e){
  return e==CYPH_CLAUSE_CREATE || e==CYPH_CLAUSE_MERGE || e==CYPH_CLAUSE_SET
      || e==CYPH_CLAUSE_DELETE || e==CYPH_CLAUSE_DETACH_DELETE
      || e==CYPH_CLAUSE_REMOVE;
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
static char *compilePart(Translator *t, CypherClause *pFirst, CypherClause *pEnd){
  CypherClause *c;
  char *zFinal = "";
  for(c=pFirst; c!=pEnd && !tFailed(t); c=c->pNext){
    if( zFinal[0] ){
      cypherParseError(t->p, "RETURN must be the last clause");
      return 0;
    }
    switch( c->eClause ){
      case CYPH_CLAUSE_MATCH:          compileMatch(t, c); break;
      case CYPH_CLAUSE_OPTIONAL_MATCH: compileOptional(t, c); break;
      case CYPH_CLAUSE_UNWIND:         compileUnwind(t, c); break;
      case CYPH_CLAUSE_WITH:           compileWith(t, c->pProj); break;
      case CYPH_CLAUSE_CREATE:
        createPatterns(t, c->apPattern, c->nPattern, 0, 0, 0);
        break;
      case CYPH_CLAUSE_MERGE:          compileMerge(t, c); break;
      case CYPH_CLAUSE_SET:
      case CYPH_CLAUSE_REMOVE:
        setItems(t, c->apSet, c->nSet, 0);
        break;
      case CYPH_CLAUSE_DELETE:
      case CYPH_CLAUSE_DETACH_DELETE:
        compileDelete(t, c);
        break;
      case CYPH_CLAUSE_RETURN: {
        PItem *a = 0;
        int n = buildItems(t, c->pProj, 0, &a);
        if( tFailed(t) ) return 0;
        zFinal = projSelect(t, c->pProj, a, n, t->bWrite ? 2 : 1);
        if( zFinal==0 ) zFinal = "";
        if( !t->bWrite ){
          int k;
          t->azOut = (char**)cypherAlloc(t->p, sizeof(char*)*(n+1));
          if( t->azOut ){
            for(k=0; k<n; k++) t->azOut[k] = a[k].zName;
            t->nOut = n;
          }
        }
        if( t->bWrite && zFinal[0] ){
          int i;
          CypherStr o;
          cypherStrInit(&o);
          cypherStrAppend(&o, "SELECT json_group_array(json_array(", -1);
          for(i=0; i<n; i++) cypherStrAppendf(&o, "%so%d", i ? "," : "", i);
          if( n==0 ) cypherStrAppend(&o, "NULL", 4);
          cypherStrAppendf(&o, ")) FROM (%s)", zFinal);
          zFinal = strTake(t, &o);
          if( n > CYPHER_NSLOT ){
            cypherParseError(t->p, "too many columns (more than %d)", CYPHER_NSLOT);
          }
          /* Remember the column names for the outer statement. */
          t->azOut = (char**)cypherAlloc(t->p, sizeof(char*)*(n+1));
          if( t->azOut ){
            for(i=0; i<n; i++) t->azOut[i] = a[i].zName;
            t->nOut = n;
          }
        }
        break;
      }
      default:
        cypherParseError(t->p, "unsupported clause");
        return 0;
    }
  }
  if( tFailed(t) ) return 0;
  if( !t->bWrite && zFinal[0]==0 ){
    cypherParseError(t->p, "Query cannot conclude with %s (must be RETURN or an update clause)",
        pFirst ? "this clause" : "nothing");
    return 0;
  }
  if( t->bWrite && zFinal[0]==0 ){
    CypherClause *pLast = pFirst;
    for(c=pFirst; c!=pEnd; c=c->pNext) pLast = c;
    if( !isWriteClause(pLast->eClause) ){
      cypherParseError(t->p,
        "Query cannot conclude with %s (must be RETURN or an update clause)",
        pLast->eClause==CYPH_CLAUSE_WITH ? "WITH" :
        pLast->eClause==CYPH_CLAUSE_UNWIND ? "UNWIND" : "MATCH");
      return 0;
    }
  }
  return zFinal;
}

int cypherTranslate(CypherParse *p, CypherStr *pOut){
  Translator t;
  CypherClause *c, *pStart;
  int bWrite = 0, bUnion = 0;
  memset(&t, 0, sizeof(t));
  t.p = p;

  if( p->pAst==0 || p->pAst->pFirst==0 ){
    cypherParseError(p, "empty query");
    return SQLITE_ERROR;
  }
  for(c=p->pAst->pFirst; c; c=c->pNext){
    if( isWriteClause(c->eClause) ) bWrite = 1;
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
      zSel = compilePart(&t, pStart, pEnd);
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
    resetTranslator(&t);
    return p->rc ? p->rc : SQLITE_OK;
  }

  if( bUnion ){
    cypherParseError(p, "UNION of queries that write is not supported");
    return SQLITE_ERROR;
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
    cypherStrAppend(&t.script,
      "DELETE FROM temp.cypher_rows; INSERT INTO temp.cypher_rows(g) VALUES(0); ", -1);
    cypherStrAppend(&t.from, "FROM temp.cypher_rows s", -1);
    zFinal = compilePart(&t, p->pAst->pFirst, 0);
    if( zFinal==0 || p->rc ){
      resetTranslator(&t);
      cypherStrFree(&t.script);
      return p->rc ? p->rc : SQLITE_ERROR;
    }
    rc = cypherEnsureScratch(p->db, t.nSlotMax, t.nOut);
    if( rc!=SQLITE_OK ){
      cypherParseError(p, "cannot create Cypherlite's temporary tables: %s",
                       sqlite3_errmsg(p->db));
      resetTranslator(&t);
      cypherStrFree(&t.script);
      return rc;
    }

    /* cypher_exec(token, script, final, 'names', $p1, $p2, ...) */
    cypherStrInit(&args);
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
      for(i=0; i<n; i++) cypherStrAppendf(pOut, ", json_extract(value,'$[%d]')", i);
      cypherStrAppendf(pOut, " FROM json_each(cypher_exec(%s)) RETURNING ", strZ(&args));
      for(i=0; i<n; i++){
        char *zQ = sqlite3_mprintf("%w", azName[i]);
        cypherStrAppendf(pOut, "%sc%d AS \"%s\"", i ? ", " : "", i, zQ ? zQ : "");
        sqlite3_free(zQ);
      }
      if( n==0 ) cypherStrAppend(pOut, "NULL", 4);
    }
    cypherStrFree(&args);
    cypherStrFree(&t.script);
    resetTranslator(&t);
  }
  return p->rc ? p->rc : SQLITE_OK;
}
