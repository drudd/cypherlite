/*
** Cypherlite: AST -> SQL translator.
**
** The translation strategy is "Apache AGE on SQLite": every Cypher
** statement compiles to one or more SQL statements that operate on
** the two backing tables `cypher_nodes(id,labels,properties)` and
** `cypher_edges(id,src,dst,type,properties)`. SQLite's planner and
** B-tree do all the heavy lifting; we are just a source-to-source
** translator.
**
** Supported in v1:
**   - MATCH / OPTIONAL MATCH ... [WHERE ...] RETURN ...
**   - Patterns: nodes with labels and property filters, fixed-length
**     and variable-length (*min..max) relationships in any direction
**   - Expressions: property access, label tests, comparisons, AND/OR/NOT,
**     IS NULL, IN, arithmetic, function calls, list and map literals
**   - Aggregates: count/collect/sum/avg/min/max with auto GROUP BY
**   - CREATE node and edge patterns referencing already-matched vars
**   - SET prop / replace / +=
**   - DETACH DELETE / DELETE
**   - MERGE on a single node pattern
**   - UNWIND list AS x (single-clause)
**   - DISTINCT / ORDER BY / SKIP / LIMIT
**
** Not yet supported (returns a translator error so the user gets a
** clear message rather than wrong results):
**   - Multi-statement chains with intermediate WITH
**   - Multi-pattern MERGE with ON CREATE / ON MATCH
**   - REMOVE
**   - List/pattern comprehensions
**   - CALL
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <string.h>
#include <ctype.h>
#include <stdio.h>

/* --------------------------------------------------------------- */
/* Symbol table                                                     */
/* --------------------------------------------------------------- */

typedef struct CypherVar CypherVar;
struct CypherVar {
  char *zName;       /* Cypher variable name */
  char *zAlias;      /* SQL alias (n0, r0, etc) */
  int eKind;         /* 0=node, 1=relationship, 2=path-segment, 3=value */
};

typedef struct CypherScope CypherScope;
struct CypherScope {
  CypherVar **apVar;
  int nVar;
  int nAlloc;
};

typedef struct Translator Translator;
struct Translator {
  CypherParse *p;
  CypherStr *pOut;
  CypherScope scope;
  int iNode;         /* counter for n0,n1,... aliases */
  int iRel;          /* counter for r0,r1,... aliases */
  int iWalk;         /* counter for variable-length CTE names */
  int hasAgg;        /* set during projection emit */
  int bInOptional;   /* compiling an OPTIONAL MATCH */
};

static CypherVar *scopeFind(CypherScope *s, const char *zName){
  if( zName==0 ) return 0;
  int i;
  for(i=0; i<s->nVar; i++){
    if( strcmp(s->apVar[i]->zName, zName)==0 ) return s->apVar[i];
  }
  return 0;
}

static CypherVar *scopeAdd(Translator *t, const char *zName, const char *zAlias, int eKind){
  CypherScope *s = &t->scope;
  if( s->nVar+1 > s->nAlloc ){
    int n = s->nAlloc ? s->nAlloc*2 : 8;
    CypherVar **a = (CypherVar**)cypherAlloc(t->p, sizeof(void*) * n);
    if( a==0 ) return 0;
    if( s->apVar ) memcpy(a, s->apVar, sizeof(void*) * s->nVar);
    s->apVar = a;
    s->nAlloc = n;
  }
  CypherVar *v = (CypherVar*)cypherAlloc(t->p, sizeof(CypherVar));
  if( v==0 ) return 0;
  v->zName = cypherStrDup(t->p, zName, -1);
  v->zAlias = cypherStrDup(t->p, zAlias, -1);
  v->eKind = eKind;
  s->apVar[s->nVar++] = v;
  return v;
}

/* --------------------------------------------------------------- */
/* Expression emission                                              */
/* --------------------------------------------------------------- */

static void emitExpr(Translator *t, CypherExpr *e);

static void emitVar(Translator *t, const char *zName){
  CypherVar *v = scopeFind(&t->scope, zName);
  if( v==0 ){
    cypherParseError(t->p, "undefined variable '%s'", zName);
    cypherStrAppend(t->pOut, "NULL", 4);
    return;
  }
  if( v->eKind==0 || v->eKind==1 ){
    /* Whole node/rel: project as a JSON object including id+labels|type+props */
    if( v->eKind==0 ){
      cypherStrAppendf(t->pOut,
        "json_object('_id',%s.id,'_labels',json(%s.labels),'_props',json(%s.properties))",
        v->zAlias, v->zAlias, v->zAlias);
    } else {
      cypherStrAppendf(t->pOut,
        "json_object('_id',%s.id,'_type',%s.type,'_src',%s.src,'_dst',%s.dst,'_props',json(%s.properties))",
        v->zAlias, v->zAlias, v->zAlias, v->zAlias, v->zAlias);
    }
  } else {
    /* Plain value (from UNWIND etc.) — emit the alias directly. */
    cypherStrAppendf(t->pOut, "%s", v->zAlias);
  }
}

static void emitPropAccess(Translator *t, CypherExpr *e){
  /* e->pLeft must be a CYPH_EXPR_VAR */
  if( e->pLeft==0 || e->pLeft->eOp != CYPH_EXPR_VAR ){
    cypherParseError(t->p, "property access requires a variable on the left");
    cypherStrAppend(t->pOut, "NULL", 4);
    return;
  }
  CypherVar *v = scopeFind(&t->scope, e->pLeft->zStr);
  if( v==0 ){
    cypherParseError(t->p, "undefined variable '%s'", e->pLeft->zStr);
    cypherStrAppend(t->pOut, "NULL", 4);
    return;
  }
  if( v->eKind==0 || v->eKind==1 ){
    cypherStrAppendf(t->pOut, "cypher_prop(%s.properties,'$.%s')", v->zAlias, e->zStr);
  } else {
    /* Path-segment value: extract from JSON */
    cypherStrAppendf(t->pOut, "json_extract(%s,'$.%s')", v->zAlias, e->zStr);
  }
}

static void emitLabelTest(Translator *t, CypherExpr *e){
  if( e->pLeft==0 || e->pLeft->eOp != CYPH_EXPR_VAR ){
    cypherParseError(t->p, "label test requires a variable on the left");
    cypherStrAppend(t->pOut, "0", 1);
    return;
  }
  CypherVar *v = scopeFind(&t->scope, e->pLeft->zStr);
  if( v==0 ){
    cypherParseError(t->p, "undefined variable '%s'", e->pLeft->zStr);
    cypherStrAppend(t->pOut, "0", 1);
    return;
  }
  cypherStrAppendf(t->pOut, "cypher_has_label(%s.labels,'%s')", v->zAlias, e->zStr);
}

static const char *binopText(int op){
  switch(op){
    case '=': return "=";
    case 1:   return "<>";
    case '<': return "<";
    case 2:   return "<=";
    case '>': return ">";
    case 3:   return ">=";
    case '+': return "+";
    case '-': return "-";
    case '*': return "*";
    case '/': return "/";
    case '%': return "%";
  }
  return "?";
}

static int isAggFunc(const char *zName){
  if( zName==0 ) return 0;
  static const char *const agg[] = {"count","collect","sum","avg","min","max",0};
  int i;
  for(i=0; agg[i]; i++){
    if( sqlite3_stricmp(zName, agg[i])==0 ) return 1;
  }
  return 0;
}
