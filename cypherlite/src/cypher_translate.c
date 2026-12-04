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
#include <stdlib.h>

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
  int nCreated;      /* nodes inserted so far by a standalone CREATE */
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

static void emitExpr(Translator *t, CypherExpr *e){
  if( e==0 ){ cypherStrAppend(t->pOut, "NULL", 4); return; }
  switch( e->eOp ){
    case CYPH_EXPR_NULL:  cypherStrAppend(t->pOut, "NULL", 4); break;
    case CYPH_EXPR_TRUE:  cypherStrAppend(t->pOut, "1", 1); break;
    case CYPH_EXPR_FALSE: cypherStrAppend(t->pOut, "0", 1); break;
    case CYPH_EXPR_INT:   cypherStrAppendf(t->pOut, "%lld", e->iVal); break;
    case CYPH_EXPR_FLOAT: cypherStrAppendf(t->pOut, "%g", e->rVal); break;
    case CYPH_EXPR_STRING:
      cypherStrAppendQuoted(t->pOut, e->zStr, -1);
      break;
    case CYPH_EXPR_PARAM:
      /* Keep Cypher's $name form: SQLite treats $name and :name as
      ** different parameters, and callers bind the name they wrote. */
      cypherStrAppendf(t->pOut, "$%s", e->zStr);
      break;
    case CYPH_EXPR_VAR:
      emitVar(t, e->zStr);
      break;
    case CYPH_EXPR_PROP:
      emitPropAccess(t, e);
      break;
    case CYPH_EXPR_LABEL_TEST:
      emitLabelTest(t, e);
      break;
    case CYPH_EXPR_STAR:
      cypherStrAppend(t->pOut, "*", 1);
      break;
    case CYPH_EXPR_LIST: {
      cypherStrAppend(t->pOut, "json_array(", 11);
      int i;
      for(i=0; e->pList && i<e->pList->nExpr; i++){
        if( i ) cypherStrAppend(t->pOut, ",", 1);
        emitExpr(t, e->pList->apExpr[i]);
      }
      cypherStrAppend(t->pOut, ")", 1);
      break;
    }
    case CYPH_EXPR_MAP: {
      cypherStrAppend(t->pOut, "json_object(", 12);
      int i;
      for(i=0; e->pList && i<e->pList->nExpr; i++){
        if( i ) cypherStrAppend(t->pOut, ",", 1);
        cypherStrAppendQuoted(t->pOut, e->azKeys[i], -1);
        cypherStrAppend(t->pOut, ",", 1);
        emitExpr(t, e->pList->apExpr[i]);
      }
      cypherStrAppend(t->pOut, ")", 1);
      break;
    }
    case CYPH_EXPR_FUNC: {
      const char *zFn = e->zStr;
      /* Cypher built-ins that need translation. */
      if( sqlite3_stricmp(zFn,"id")==0 && e->pList && e->pList->nExpr==1
       && e->pList->apExpr[0]->eOp==CYPH_EXPR_VAR ){
        CypherVar *v = scopeFind(&t->scope, e->pList->apExpr[0]->zStr);
        if( v && (v->eKind==0 || v->eKind==1) ){
          cypherStrAppendf(t->pOut, "%s.id", v->zAlias);
          return;
        }
      }
      if( sqlite3_stricmp(zFn,"labels")==0 && e->pList && e->pList->nExpr==1
       && e->pList->apExpr[0]->eOp==CYPH_EXPR_VAR ){
        CypherVar *v = scopeFind(&t->scope, e->pList->apExpr[0]->zStr);
        if( v && v->eKind==0 ){
          cypherStrAppendf(t->pOut, "json(%s.labels)", v->zAlias);
          return;
        }
      }
      if( sqlite3_stricmp(zFn,"type")==0 && e->pList && e->pList->nExpr==1
       && e->pList->apExpr[0]->eOp==CYPH_EXPR_VAR ){
        CypherVar *v = scopeFind(&t->scope, e->pList->apExpr[0]->zStr);
        if( v && v->eKind==1 ){
          cypherStrAppendf(t->pOut, "%s.type", v->zAlias);
          return;
        }
      }
      if( sqlite3_stricmp(zFn,"size")==0 && e->pList && e->pList->nExpr==1 ){
        cypherStrAppend(t->pOut, "json_array_length(", 18);
        emitExpr(t, e->pList->apExpr[0]);
        cypherStrAppend(t->pOut, ")", 1);
        return;
      }
      if( sqlite3_stricmp(zFn,"exists")==0 && e->pList && e->pList->nExpr==1 ){
        cypherStrAppend(t->pOut, "(", 1);
        emitExpr(t, e->pList->apExpr[0]);
        cypherStrAppend(t->pOut, " IS NOT NULL)", 13);
        return;
      }
      if( isAggFunc(zFn) ) t->hasAgg = 1;
      /* Map to SQL function with similar name (count, collect, sum, ...). */
      if( sqlite3_stricmp(zFn,"collect")==0 ){
        cypherStrAppend(t->pOut, "json_group_array(", 17);
      } else {
        cypherStrAppendf(t->pOut, "%s(", zFn);
      }
      if( e->iOp==1 ) cypherStrAppend(t->pOut, "DISTINCT ", 9);
      int i;
      for(i=0; e->pList && i<e->pList->nExpr; i++){
        if( i ) cypherStrAppend(t->pOut, ",", 1);
        emitExpr(t, e->pList->apExpr[i]);
      }
      cypherStrAppend(t->pOut, ")", 1);
      break;
    }
    case CYPH_EXPR_BINOP:
      cypherStrAppend(t->pOut, "(", 1);
      emitExpr(t, e->pLeft);
      cypherStrAppendf(t->pOut, " %s ", binopText(e->iOp));
      emitExpr(t, e->pRight);
      cypherStrAppend(t->pOut, ")", 1);
      break;
    case CYPH_EXPR_UNARYOP:
      cypherStrAppend(t->pOut, "(-", 2);
      emitExpr(t, e->pLeft);
      cypherStrAppend(t->pOut, ")", 1);
      break;
    case CYPH_EXPR_AND:
      cypherStrAppend(t->pOut, "(", 1); emitExpr(t, e->pLeft);
      cypherStrAppend(t->pOut, " AND ", 5); emitExpr(t, e->pRight);
      cypherStrAppend(t->pOut, ")", 1); break;
    case CYPH_EXPR_OR:
      cypherStrAppend(t->pOut, "(", 1); emitExpr(t, e->pLeft);
      cypherStrAppend(t->pOut, " OR ", 4); emitExpr(t, e->pRight);
      cypherStrAppend(t->pOut, ")", 1); break;
    case CYPH_EXPR_NOT:
      cypherStrAppend(t->pOut, "(NOT ", 5); emitExpr(t, e->pLeft);
      cypherStrAppend(t->pOut, ")", 1); break;
    case CYPH_EXPR_IS_NULL:
      cypherStrAppend(t->pOut, "(", 1); emitExpr(t, e->pLeft);
      cypherStrAppend(t->pOut, " IS NULL)", 9); break;
    case CYPH_EXPR_IS_NOT_NULL:
      cypherStrAppend(t->pOut, "(", 1); emitExpr(t, e->pLeft);
      cypherStrAppend(t->pOut, " IS NOT NULL)", 13); break;
    case CYPH_EXPR_IN:
      cypherStrAppend(t->pOut, "(", 1);
      emitExpr(t, e->pLeft);
      cypherStrAppend(t->pOut, " IN (SELECT value FROM json_each(", 33);
      emitExpr(t, e->pRight);
      cypherStrAppend(t->pOut, ")))", 3);
      break;
    default:
      cypherParseError(t->p, "unsupported expression kind %d", e->eOp);
      cypherStrAppend(t->pOut, "NULL", 4);
  }
}

/* --------------------------------------------------------------- */
/* Pattern emission for MATCH                                        */
/* --------------------------------------------------------------- */

static void emitPropMapPredicate(Translator *t, const char *zAlias, CypherExpr *pProps){
  /* pProps is a CYPH_EXPR_MAP. For each k/v emit:
  **   AND cypher_prop(<alias>.properties,'$.k') = <v>
  */
  if( pProps==0 || pProps->eOp != CYPH_EXPR_MAP ) return;
  int i;
  for(i=0; pProps->pList && i<pProps->pList->nExpr; i++){
    cypherStrAppendf(t->pOut, " AND cypher_prop(%s.properties,'$.%s') = (",
                     zAlias, pProps->azKeys[i]);
    emitExpr(t, pProps->pList->apExpr[i]);
    cypherStrAppend(t->pOut, ")", 1);
  }
}

typedef struct PatternEmit PatternEmit;
struct PatternEmit {
  CypherStr from;
  CypherStr where;
  int nJoins;
};

static void emitNodeFrom(Translator *t, PatternEmit *pe, CypherNodePat *n, int bFirst, int bLeft){
  char alias[24];
  CypherVar *v = n->zVar ? scopeFind(&t->scope, n->zVar) : 0;
  if( v ){
    /* re-used variable: join on same row */
    if( bFirst ){
      cypherStrAppendf(&pe->from, " FROM cypher_nodes %s", v->zAlias);
    } else if( bLeft ){
      cypherStrAppendf(&pe->from, " LEFT JOIN cypher_nodes %s_tmp", v->zAlias);
      /* unreachable for now in v1 since we forbid var reuse in optional */
    }
    /* No new alias needed; predicate adds via WHERE for join equality if needed */
    return;
  }
  sqlite3_snprintf(sizeof(alias), alias, "n%d", t->iNode++);
  v = scopeAdd(t, n->zVar ? n->zVar : alias, alias, 0);
  if( bFirst ){
    cypherStrAppendf(&pe->from, " FROM cypher_nodes %s", alias);
  } else if( bLeft ){
    cypherStrAppendf(&pe->from, " LEFT JOIN cypher_nodes %s", alias);
  } else {
    cypherStrAppendf(&pe->from, " JOIN cypher_nodes %s", alias);
  }

  /* label predicates and prop-map filters */
  CypherStr local;
  cypherStrInit(&local);
  int i;
  for(i=0; i<n->nLabel; i++){
    cypherStrAppendf(&local, " AND cypher_has_label(%s.labels,'%s')", alias, n->azLabels[i]);
  }
  /* Property predicates need access to the running translator state;
  ** emit them inline into pe->where. */
  cypherStrAppend(&pe->where, local.z ? local.z : "", local.n);
  cypherStrFree(&local);
  emitPropMapPredicate(t, alias, n->pProps);
}

static void emitRelJoin(
  Translator *t,
  PatternEmit *pe,
  CypherNodePat *prev,
  CypherRelPat *rel,
  CypherNodePat *nextN,
  int bLeft
){
  CypherVar *vPrev = scopeFind(&t->scope, prev->zVar ? prev->zVar : "");
  if( vPrev==0 ){
    /* Should have been added by emitNodeFrom; find by latest. */
    vPrev = t->scope.apVar[t->scope.nVar-1];
  }
  char relAlias[24];
  sqlite3_snprintf(sizeof(relAlias), relAlias, "r%d", t->iRel++);
  if( rel->zVar ){
    if( scopeFind(&t->scope, rel->zVar) ){
      cypherParseError(t->p, "relationship variable '%s' reused", rel->zVar);
      return;
    }
    scopeAdd(t, rel->zVar, relAlias, 1);
  } else {
    scopeAdd(t, relAlias, relAlias, 1);
  }

  if( rel->bVarLen ){
    /* For variable-length relationships, expand into a recursive CTE.
    ** v1 implementation: only when there is a single rel between two nodes
    ** and the next node will also be added next. */
    int iCte = t->iWalk++;
    char cteName[24];
    sqlite3_snprintf(sizeof(cteName), cteName, "walk%d", iCte);
    /* For simplicity in v1 we emit the CTE inline as a derived table. */
    int dir = rel->eDir;
    /* Build edge-type filter */
    CypherStr tflt; cypherStrInit(&tflt);
    if( rel->nType>0 ){
      cypherStrAppend(&tflt, "type IN (", 9);
      int i;
      for(i=0; i<rel->nType; i++){
        if(i) cypherStrAppend(&tflt, ",", 1);
        cypherStrAppendQuoted(&tflt, rel->azTypes[i], -1);
      }
      cypherStrAppend(&tflt, ")", 1);
    } else {
      cypherStrAppend(&tflt, "1", 1);
    }
    const char *zSrc = dir==-1 ? "dst" : "src";
    const char *zDst = dir==-1 ? "src" : "dst";

    cypherStrAppendf(&pe->from, " JOIN (");
    cypherStrAppendf(&pe->from,
      "WITH RECURSIVE %s(src,dst,depth) AS ("
        "SELECT %s,%s,1 FROM cypher_edges WHERE %s"
        " UNION ALL "
        "SELECT %s.src,e.%s,%s.depth+1 FROM %s JOIN cypher_edges e ON e.%s=%s.dst"
        " WHERE %s.depth<%d AND %s"
      ") SELECT src,dst,depth FROM %s WHERE depth>=%d) %s ON %s.src=%s.id",
      cteName, zSrc, zDst, tflt.z,
      cteName, zDst, cteName, cteName, zSrc, cteName,
      cteName, rel->iMax<0 ? 100 : rel->iMax, tflt.z,
      cteName, rel->iMin<1 ? 1 : rel->iMin,
      relAlias, relAlias, vPrev->zAlias);
    cypherStrFree(&tflt);

    /* now the next node */
    emitNodeFrom(t, pe, nextN, 0, bLeft);
    CypherVar *vNext = t->scope.apVar[t->scope.nVar-1];
    cypherStrAppendf(&pe->where, " AND %s.id=%s.dst", vNext->zAlias, relAlias);
    return;
  }

  if( bLeft ){
    cypherStrAppendf(&pe->from, " LEFT JOIN cypher_edges %s", relAlias);
  } else {
    cypherStrAppendf(&pe->from, " JOIN cypher_edges %s", relAlias);
  }
  /* direction handling */
  if( rel->eDir == 1 ){
    cypherStrAppendf(&pe->where, " AND %s.src=%s.id", relAlias, vPrev->zAlias);
  } else if( rel->eDir == -1 ){
    cypherStrAppendf(&pe->where, " AND %s.dst=%s.id", relAlias, vPrev->zAlias);
  } else {
    cypherStrAppendf(&pe->where,
       " AND (%s.src=%s.id OR %s.dst=%s.id)",
       relAlias, vPrev->zAlias, relAlias, vPrev->zAlias);
  }
  /* type predicate */
  if( rel->nType>0 ){
    cypherStrAppendf(&pe->where, " AND %s.type IN (", relAlias);
    int i;
    for(i=0; i<rel->nType; i++){
      if(i) cypherStrAppend(&pe->where, ",", 1);
      cypherStrAppendQuoted(&pe->where, rel->azTypes[i], -1);
    }
    cypherStrAppend(&pe->where, ")", 1);
  }
  emitPropMapPredicate(t, relAlias, rel->pProps);

  /* next node */
  emitNodeFrom(t, pe, nextN, 0, bLeft);
  CypherVar *vNext = t->scope.apVar[t->scope.nVar-1];
  if( rel->eDir == 1 ){
    cypherStrAppendf(&pe->where, " AND %s.dst=%s.id", relAlias, vNext->zAlias);
  } else if( rel->eDir == -1 ){
    cypherStrAppendf(&pe->where, " AND %s.src=%s.id", relAlias, vNext->zAlias);
  } else {
    cypherStrAppendf(&pe->where,
       " AND ((%s.src=%s.id AND %s.dst=%s.id) OR (%s.src=%s.id AND %s.dst=%s.id))",
       relAlias, vPrev->zAlias, relAlias, vNext->zAlias,
       relAlias, vNext->zAlias, relAlias, vPrev->zAlias);
  }
}

static void emitPattern(Translator *t, PatternEmit *pe, CypherPattern *pat, int bFirst, int bLeft){
  if( pat->nNode==0 ) return;
  emitNodeFrom(t, pe, pat->apNode[0], bFirst, bLeft);
  int i;
  for(i=0; i<pat->nNode-1; i++){
    emitRelJoin(t, pe, pat->apNode[i], pat->apRel[i], pat->apNode[i+1], bLeft);
  }
}

/* --------------------------------------------------------------- */
/* Statement-level translation                                       */
/* --------------------------------------------------------------- */

static void emitProjList(Translator *t, CypherProjList *pj){
  if( pj->bDistinct ) cypherStrAppend(t->pOut, "DISTINCT ", 9);
  int i;
  if( pj->nItem==0 ){
    cypherStrAppend(t->pOut, "*", 1);
  } else {
    for(i=0; i<pj->nItem; i++){
      if( i ) cypherStrAppend(t->pOut, ", ", 2);
      emitExpr(t, pj->apItem[i]->pExpr);
      if( pj->apItem[i]->zAlias ){
        cypherStrAppendf(t->pOut, " AS \"%s\"", pj->apItem[i]->zAlias);
      } else if( pj->apItem[i]->pExpr && pj->apItem[i]->pExpr->eOp==CYPH_EXPR_VAR ){
        cypherStrAppendf(t->pOut, " AS \"%s\"", pj->apItem[i]->pExpr->zStr);
      }
    }
  }
}

static void emitProjTail(Translator *t, CypherProjList *pj, int hasAgg){
  if( hasAgg && pj->nItem>0 ){
    /* Implicit GROUP BY over non-aggregate projections (Cypher semantics) */
    int nonAgg = 0;
    int i;
    cypherStrAppend(t->pOut, " GROUP BY ", 10);
    for(i=0; i<pj->nItem; i++){
      CypherExpr *e = pj->apItem[i]->pExpr;
      /* skip aggregates */
      if( e && e->eOp==CYPH_EXPR_FUNC && isAggFunc(e->zStr) ) continue;
      if( nonAgg ) cypherStrAppend(t->pOut, ", ", 2);
      emitExpr(t, e);
      nonAgg++;
    }
    if( nonAgg==0 ){
      /* No non-agg projections: GROUP BY 1 isn't valid; remove the GROUP BY
      ** by overwriting with a no-op. Easiest: append a dummy true. */
      cypherStrAppend(t->pOut, "NULL", 4);
    }
  }
  if( pj->pOrderBy && pj->pOrderBy->nExpr>0 ){
    cypherStrAppend(t->pOut, " ORDER BY ", 10);
    int i;
    for(i=0; i<pj->pOrderBy->nExpr; i++){
      if( i ) cypherStrAppend(t->pOut, ", ", 2);
      emitExpr(t, pj->pOrderBy->apExpr[i]);
      if( pj->aOrderDir && pj->aOrderDir[i]<0 ) cypherStrAppend(t->pOut, " DESC", 5);
    }
  }
  if( pj->pLimit ){
    cypherStrAppend(t->pOut, " LIMIT ", 7);
    emitExpr(t, pj->pLimit);
  } else if( pj->pSkip ){
    cypherStrAppend(t->pOut, " LIMIT -1", 9);
  }
  if( pj->pSkip ){
    cypherStrAppend(t->pOut, " OFFSET ", 8);
    emitExpr(t, pj->pSkip);
  }
}

/*
** Compile a read query: any sequence of MATCH/OPTIONAL MATCH/WHERE
** followed by RETURN.
*/
static int compileRead(Translator *t, CypherClause *pFirst){
  /* Collect MATCHes and a final RETURN. */
  PatternEmit pe;
  cypherStrInit(&pe.from);
  cypherStrInit(&pe.where);
  cypherStrAppend(&pe.where, " WHERE 1", 8);
  pe.nJoins = 0;

  CypherClause *c;
  CypherProjList *pjReturn = 0;
  CypherExpr *pExtraWhere = 0;
  CypherClause *pUnwind = 0;

  int bFirst = 1;
  for(c = pFirst; c; c = c->pNext){
    if( c->eClause == CYPH_CLAUSE_MATCH || c->eClause == CYPH_CLAUSE_OPTIONAL_MATCH ){
      int bLeft = (c->eClause == CYPH_CLAUSE_OPTIONAL_MATCH);
      int i;
      for(i=0; i<c->nPattern; i++){
        if( i>0 && bFirst==0 ){
          /* second pattern in a comma-separated MATCH: emit as cross join */
        }
        CypherStr savedFrom = pe.from;
        cypherStrInit(&pe.from);
        emitPattern(t, &pe, c->apPattern[i], bFirst, bLeft);
        /* prepend saved */
        CypherStr merged; cypherStrInit(&merged);
        cypherStrAppend(&merged, savedFrom.z ? savedFrom.z : "", savedFrom.n);
        cypherStrAppend(&merged, pe.from.z ? pe.from.z : "", pe.from.n);
        cypherStrFree(&savedFrom);
        cypherStrFree(&pe.from);
        pe.from = merged;
        bFirst = 0;
      }
      if( c->pWhere ){
        cypherStrAppend(&pe.where, " AND (", 6);
        CypherStr *prevOut = t->pOut;
        t->pOut = &pe.where;
        emitExpr(t, c->pWhere);
        t->pOut = prevOut;
        cypherStrAppend(&pe.where, ")", 1);
      }
    } else if( c->eClause == CYPH_CLAUSE_UNWIND ){
      pUnwind = c;
    } else if( c->eClause == CYPH_CLAUSE_RETURN ){
      pjReturn = c->pProj;
    } else {
      cypherParseError(t->p,
        "unsupported clause sequence in read query (kind %d)", c->eClause);
      cypherStrFree(&pe.from);
      cypherStrFree(&pe.where);
      return SQLITE_ERROR;
    }
  }

  if( pjReturn==0 ){
    cypherParseError(t->p, "read query missing RETURN");
    cypherStrFree(&pe.from);
    cypherStrFree(&pe.where);
    return SQLITE_ERROR;
  }

  /* Emit: SELECT proj FROM ... WHERE 1 AND ... [+ UNWIND derived] */
  cypherStrAppend(t->pOut, "SELECT ", 7);
  t->hasAgg = 0;
  emitProjList(t, pjReturn);

  if( pe.from.n > 0 ){
    cypherStrAppend(t->pOut, pe.from.z, pe.from.n);
  }
  if( pUnwind ){
    if( pe.from.n == 0 ){
      cypherStrAppend(t->pOut, " FROM ", 6);
    } else {
      cypherStrAppend(t->pOut, ", ", 2);
    }
    cypherStrAppend(t->pOut, "json_each(", 10);
    CypherStr *prev = t->pOut;
    /* Emit UNWIND expression via main output */
    emitExpr(t, pUnwind->pUnwindExpr);
    (void)prev;
    cypherStrAppend(t->pOut, ") ", 2);
    /* alias becomes a value-kind variable */
    char a[24];
    sqlite3_snprintf(sizeof(a), a, "u%d", t->iWalk++);
    cypherStrAppendf(t->pOut, "%s", a);
    /* Bind UNWIND alias: the json_each `value` column */
    char aDeref[64];
    sqlite3_snprintf(sizeof(aDeref), aDeref, "%s.value", a);
    scopeAdd(t, pUnwind->zUnwindAlias, aDeref, 3);
  }
  if( pe.where.n > 0 ){
    cypherStrAppend(t->pOut, pe.where.z, pe.where.n);
  }
  emitProjTail(t, pjReturn, t->hasAgg);
  cypherStrFree(&pe.from);
  cypherStrFree(&pe.where);
  (void)pExtraWhere;
  return SQLITE_OK;
}

/*
** Emit the labels and properties values of an INSERT for a node pattern.
*/
static void emitJsonForNode(Translator *t, CypherNodePat *n){
  /* labels JSON */
  cypherStrAppend(t->pOut, "json_array(", 11);
  int i;
  for(i=0; i<n->nLabel; i++){
    if( i ) cypherStrAppend(t->pOut, ",", 1);
    cypherStrAppendQuoted(t->pOut, n->azLabels[i], -1);
  }
  cypherStrAppend(t->pOut, ")", 1);
  cypherStrAppend(t->pOut, ", ", 2);
  if( n->pProps ){
    emitExpr(t, n->pProps);
  } else {
    cypherStrAppend(t->pOut, "json_object()", 13);
  }
}

/*
** SQL expression for the id of the node that was the iSeq'th (1-based) node
** inserted by this CREATE statement, valid once t->nCreated nodes have been
** inserted. cypher_nodes uses AUTOINCREMENT, so each new node gets an id
** larger than any existing one and the newest node has the largest id.
*/
static char *createdNodeIdExpr(Translator *t, int iSeq){
  return sqlite3_mprintf("((SELECT max(id) FROM cypher_nodes) - %d)",
                         t->nCreated - iSeq);
}

static int compileStandaloneCreate(Translator *t, CypherClause *c){
  /* Each node becomes an INSERT and each relationship an INSERT that
  ** refers to its endpoints. The statements run in order as one script
  ** (see sqlite3CypherTranslate), so a node created earlier in the same
  ** statement is found by its position among the inserted nodes.
  **
  ** v1: CREATE without MATCH may refer only to nodes it creates itself.
  ** CREATEs that follow a MATCH are handled in compileMatchedWrite. */
  int i, j;
  CypherStr setup;
  cypherStrInit(&setup);
  for(i=0; i<c->nPattern; i++){
    CypherPattern *pat = c->apPattern[i];
    int *aiSeq = (int*)cypherAlloc(t->p, sizeof(int) * pat->nNode);
    if( aiSeq==0 ){
      cypherStrFree(&setup);
      return SQLITE_NOMEM;
    }
    for(j=0; j<pat->nNode; j++){
      CypherNodePat *n = pat->apNode[j];
      CypherVar *v = n->zVar ? scopeFind(&t->scope, n->zVar) : 0;
      if( v ){
        /* A node this statement created earlier: zAlias holds its
        ** insertion sequence number. */
        aiSeq[j] = atoi(v->zAlias);
        continue;
      }
      cypherStrAppend(&setup, "INSERT INTO cypher_nodes(labels, properties) VALUES (", -1);
      CypherStr *prev = t->pOut;
      t->pOut = &setup;
      emitJsonForNode(t, n);
      t->pOut = prev;
      cypherStrAppend(&setup, "); ", 3);
      aiSeq[j] = ++t->nCreated;
      if( n->zVar ){
        char zSeq[16];
        sqlite3_snprintf(sizeof(zSeq), zSeq, "%d", aiSeq[j]);
        scopeAdd(t, n->zVar, zSeq, 4);
      }
    }
    for(j=0; j<pat->nNode-1; j++){
      CypherRelPat *rel = pat->apRel[j];
      if( rel->bVarLen ){
        cypherParseError(t->p, "CREATE cannot use variable-length relationships");
        cypherStrFree(&setup);
        return SQLITE_ERROR;
      }
      if( rel->nType != 1 ){
        cypherParseError(t->p, "CREATE relationship requires exactly one type");
        cypherStrFree(&setup);
        return SQLITE_ERROR;
      }
      const char *zType = rel->azTypes[0];
      int iSrc, iDst;
      if( rel->eDir == -1 ){ iSrc = aiSeq[j+1]; iDst = aiSeq[j]; }
      else                 { iSrc = aiSeq[j];   iDst = aiSeq[j+1]; }
      char *zSrc = createdNodeIdExpr(t, iSrc);
      char *zDst = createdNodeIdExpr(t, iDst);
      if( zSrc==0 || zDst==0 ){
        sqlite3_free(zSrc); sqlite3_free(zDst);
        cypherStrFree(&setup);
        return SQLITE_NOMEM;
      }
      cypherStrAppend(&setup, "INSERT INTO cypher_edges(src,dst,type,properties) VALUES (", -1);
      cypherStrAppendf(&setup, "%s, %s, '%s', ", zSrc, zDst, zType);
      sqlite3_free(zSrc);
      sqlite3_free(zDst);
      CypherStr *prev = t->pOut;
      t->pOut = &setup;
      if( rel->pProps ){
        emitExpr(t, rel->pProps);
      } else {
        cypherStrAppend(&setup, "json_object()", 13);
      }
      t->pOut = prev;
      cypherStrAppend(&setup, "); ", 3);
    }
  }
  /* A CREATE without RETURN returns no rows. */
  cypherStrAppend(t->pOut, setup.z ? setup.z : "", setup.n);
  cypherStrFree(&setup);
  return SQLITE_OK;
}

/*
** Compile a MERGE-of-a-single-node. v1: only `MERGE (n:Label {key:val,...})`
** with no relationships. Strategy:
**   INSERT INTO cypher_nodes(labels, properties)
**     SELECT json_array('Label'), json_object('k',v)
**     WHERE NOT EXISTS (SELECT 1 FROM cypher_nodes WHERE
**           cypher_has_label(labels,'Label') AND prop=val ...);
*/
static int compileMerge(Translator *t, CypherClause *c){
  if( c->nPattern!=1 || c->apPattern[0]->nNode!=1 ){
    cypherParseError(t->p,
      "v1 MERGE supports only a single node pattern");
    return SQLITE_ERROR;
  }
  CypherNodePat *n = c->apPattern[0]->apNode[0];
  /* Build the matching predicate. */
  CypherStr pred;
  cypherStrInit(&pred);
  int i;
  for(i=0; i<n->nLabel; i++){
    if( i ) cypherStrAppend(&pred, " AND ", 5);
    cypherStrAppendf(&pred, "cypher_has_label(labels,'%s')", n->azLabels[i]);
  }
  if( n->pProps && n->pProps->eOp==CYPH_EXPR_MAP ){
    for(i=0; i<n->pProps->pList->nExpr; i++){
      if( pred.n>0 ) cypherStrAppend(&pred, " AND ", 5);
      cypherStrAppendf(&pred, "cypher_prop(properties,'$.%s') = (",
                       n->pProps->azKeys[i]);
      CypherStr *prev = t->pOut;
      t->pOut = &pred;
      emitExpr(t, n->pProps->pList->apExpr[i]);
      t->pOut = prev;
      cypherStrAppend(&pred, ")", 1);
    }
  }
  if( pred.n==0 ) cypherStrAppend(&pred, "1", 1);

  /* INSERT-when-missing */
  cypherStrAppend(t->pOut, "INSERT INTO cypher_nodes(labels, properties) ", -1);
  cypherStrAppend(t->pOut, "SELECT ", 7);
  cypherStrAppend(t->pOut, "json_array(", 11);
  for(i=0; i<n->nLabel; i++){
    if( i ) cypherStrAppend(t->pOut, ",", 1);
    cypherStrAppendQuoted(t->pOut, n->azLabels[i], -1);
  }
  cypherStrAppend(t->pOut, "), ", 3);
  if( n->pProps ){
    emitExpr(t, n->pProps);
  } else {
    cypherStrAppend(t->pOut, "json_object()", 13);
  }
  /* A MERGE without RETURN returns no rows. */
  cypherStrAppendf(t->pOut, " WHERE NOT EXISTS (SELECT 1 FROM cypher_nodes WHERE %s)", pred.z);
  cypherStrFree(&pred);
  return SQLITE_OK;
}

/*
** Compile MATCH ... (SET|DELETE|DETACH DELETE|CREATE)
** as a write that references matched rows.
*/
static int compileMatchedWrite(Translator *t, CypherClause *pMatch, CypherClause *pWrite){
  /* We build the MATCH as a subquery that returns the relevant ids,
  ** then emit UPDATE/DELETE/INSERT against those ids. */
  PatternEmit pe;
  cypherStrInit(&pe.from);
  cypherStrInit(&pe.where);
  cypherStrAppend(&pe.where, " WHERE 1", 8);
  int bFirst = 1;
  int i;
  for(i=0; i<pMatch->nPattern; i++){
    CypherStr savedFrom = pe.from;
    cypherStrInit(&pe.from);
    emitPattern(t, &pe, pMatch->apPattern[i], bFirst,
                pMatch->eClause==CYPH_CLAUSE_OPTIONAL_MATCH);
    CypherStr merged; cypherStrInit(&merged);
    cypherStrAppend(&merged, savedFrom.z ? savedFrom.z : "", savedFrom.n);
    cypherStrAppend(&merged, pe.from.z ? pe.from.z : "", pe.from.n);
    cypherStrFree(&savedFrom);
    cypherStrFree(&pe.from);
    pe.from = merged;
    bFirst = 0;
  }
  if( pMatch->pWhere ){
    cypherStrAppend(&pe.where, " AND (", 6);
    CypherStr *prev = t->pOut;
    t->pOut = &pe.where;
    emitExpr(t, pMatch->pWhere);
    t->pOut = prev;
    cypherStrAppend(&pe.where, ")", 1);
  }

  if( pWrite->eClause == CYPH_CLAUSE_SET ){
    /* Each SET item -> one UPDATE statement filtered by id IN (matched). */
    for(i=0; i<pWrite->nSet; i++){
      CypherSetItem *si = pWrite->apSet[i];
      CypherVar *v = scopeFind(&t->scope, si->zVar);
      if( v==0 ){
        cypherParseError(t->p, "SET references undefined variable '%s'", si->zVar);
        cypherStrFree(&pe.from); cypherStrFree(&pe.where);
        return SQLITE_ERROR;
      }
      const char *zTbl = v->eKind==0 ? "cypher_nodes" : "cypher_edges";
      cypherStrAppendf(t->pOut, "UPDATE %s SET ", zTbl);
      if( si->eKind == 0 ){
        cypherStrAppendf(t->pOut,
          "properties = json_set(properties, '$.%s', ", si->zProp);
        emitExpr(t, si->pValue);
        cypherStrAppend(t->pOut, ")", 1);
      } else if( si->eKind == 1 ){
        cypherStrAppend(t->pOut, "properties = (", 14);
        emitExpr(t, si->pValue);
        cypherStrAppend(t->pOut, ")", 1);
      } else if( si->eKind == 2 ){
        cypherStrAppendf(t->pOut,
          "labels = (SELECT json_group_array(value) FROM "
          "(SELECT value FROM json_each(labels) UNION SELECT '%s'))", si->zLabel);
      } else if( si->eKind == 3 ){
        /* +=: merge map */
        cypherStrAppend(t->pOut, "properties = json_patch(properties, ", -1);
        emitExpr(t, si->pValue);
        cypherStrAppend(t->pOut, ")", 1);
      }
      cypherStrAppendf(t->pOut, " WHERE id IN (SELECT %s.id%s%s); ",
        v->zAlias, pe.from.z?pe.from.z:"", pe.where.z?pe.where.z:"");
    }
  }
  else if( pWrite->eClause == CYPH_CLAUSE_DELETE
        || pWrite->eClause == CYPH_CLAUSE_DETACH_DELETE ){
    int bDetach = pWrite->eClause == CYPH_CLAUSE_DETACH_DELETE;
    for(i=0; pWrite->pDelTargets && i<pWrite->pDelTargets->nExpr; i++){
      CypherExpr *eT = pWrite->pDelTargets->apExpr[i];
      if( eT->eOp != CYPH_EXPR_VAR ){
        cypherParseError(t->p, "DELETE target must be a variable");
        cypherStrFree(&pe.from); cypherStrFree(&pe.where);
        return SQLITE_ERROR;
      }
      CypherVar *v = scopeFind(&t->scope, eT->zStr);
      if( v==0 ){
        cypherParseError(t->p, "DELETE references undefined variable '%s'", eT->zStr);
        cypherStrFree(&pe.from); cypherStrFree(&pe.where);
        return SQLITE_ERROR;
      }
      if( v->eKind==1 ){
        cypherStrAppendf(t->pOut,
          "DELETE FROM cypher_edges WHERE id IN (SELECT %s.id%s%s); ",
          v->zAlias, pe.from.z?pe.from.z:"", pe.where.z?pe.where.z:"");
      } else {
        if( bDetach ){
          cypherStrAppendf(t->pOut,
            "DELETE FROM cypher_edges WHERE src IN (SELECT %s.id%s%s) "
            "OR dst IN (SELECT %s.id%s%s); ",
            v->zAlias, pe.from.z?pe.from.z:"", pe.where.z?pe.where.z:"",
            v->zAlias, pe.from.z?pe.from.z:"", pe.where.z?pe.where.z:"");
        }
        cypherStrAppendf(t->pOut,
          "DELETE FROM cypher_nodes WHERE id IN (SELECT %s.id%s%s); ",
          v->zAlias, pe.from.z?pe.from.z:"", pe.where.z?pe.where.z:"");
      }
    }
  }
  else if( pWrite->eClause == CYPH_CLAUSE_CREATE ){
    /* CREATE relationships referencing matched nodes. */
    int j;
    for(i=0; i<pWrite->nPattern; i++){
      CypherPattern *pat = pWrite->apPattern[i];
      /* Validate: every node either references an in-scope var, or is
      ** anonymous (we'd need to also INSERT it — keep v1 simple: require
      ** all nodes in MATCH+CREATE patterns to be already matched). */
      for(j=0; j<pat->nNode; j++){
        CypherNodePat *n = pat->apNode[j];
        if( !n->zVar || scopeFind(&t->scope, n->zVar)==0 ){
          cypherParseError(t->p,
            "MATCH ... CREATE: in v1 all nodes referenced by CREATE must be "
            "bound by a preceding MATCH");
          cypherStrFree(&pe.from); cypherStrFree(&pe.where);
          return SQLITE_ERROR;
        }
      }
      for(j=0; j<pat->nNode-1; j++){
        CypherRelPat *rel = pat->apRel[j];
        if( rel->bVarLen ){
          cypherParseError(t->p, "CREATE cannot use variable-length relationships");
          cypherStrFree(&pe.from); cypherStrFree(&pe.where);
          return SQLITE_ERROR;
        }
        if( rel->nType != 1 ){
          cypherParseError(t->p, "CREATE relationship requires exactly one type");
          cypherStrFree(&pe.from); cypherStrFree(&pe.where);
          return SQLITE_ERROR;
        }
        CypherVar *vA = scopeFind(&t->scope, pat->apNode[j]->zVar);
        CypherVar *vB = scopeFind(&t->scope, pat->apNode[j+1]->zVar);
        const char *zSrc, *zDst;
        char bufA[32], bufB[32];
        sqlite3_snprintf(sizeof(bufA), bufA, "%s.id", vA->zAlias);
        sqlite3_snprintf(sizeof(bufB), bufB, "%s.id", vB->zAlias);
        if( rel->eDir == -1 ){ zSrc = bufB; zDst = bufA; }
        else                 { zSrc = bufA; zDst = bufB; }
        cypherStrAppendf(t->pOut,
          "INSERT INTO cypher_edges(src,dst,type,properties) "
          "SELECT %s, %s, '%s', ", zSrc, zDst, rel->azTypes[0]);
        if( rel->pProps ) emitExpr(t, rel->pProps);
        else cypherStrAppend(t->pOut, "json_object()", 13);
        cypherStrAppendf(t->pOut, "%s%s; ",
          pe.from.z?pe.from.z:"", pe.where.z?pe.where.z:"");
      }
    }
  }
  else {
    cypherParseError(t->p, "unsupported write clause after MATCH");
    cypherStrFree(&pe.from); cypherStrFree(&pe.where);
    return SQLITE_ERROR;
  }
  cypherStrFree(&pe.from);
  cypherStrFree(&pe.where);
  return SQLITE_OK;
}

/* --------------------------------------------------------------- */
/* Top-level dispatch                                                */
/* --------------------------------------------------------------- */

int cypherTranslate(CypherParse *p, CypherStr *pOut){
  Translator t;
  memset(&t, 0, sizeof(t));
  t.p = p;
  t.pOut = pOut;

  if( p->pAst==0 || p->pAst->pFirst==0 ){
    cypherParseError(p, "empty AST");
    return SQLITE_ERROR;
  }

  CypherClause *pFirst = p->pAst->pFirst;
  CypherClause *pLast = p->pAst->pLast;

  /* Pure CREATE (one or more CREATE clauses, no MATCH). */
  if( pFirst->eClause == CYPH_CLAUSE_CREATE && pLast->eClause == CYPH_CLAUSE_CREATE ){
    /* Sanity: every clause in between must also be CREATE. */
    CypherClause *c;
    for(c=pFirst; c; c=c->pNext){
      if( c->eClause != CYPH_CLAUSE_CREATE ){
        cypherParseError(p, "mixed clause sequence not supported in v1");
        return SQLITE_ERROR;
      }
      if( compileStandaloneCreate(&t, c) != SQLITE_OK ) return p->rc;
    }
    return SQLITE_OK;
  }

  /* Pure MERGE single-node. */
  if( pFirst->eClause == CYPH_CLAUSE_MERGE && pFirst->pNext==0 ){
    return compileMerge(&t, pFirst);
  }

  /* MATCH (... ) [WHERE ...] then a single RETURN: read. */
  {
    int allRead = 1;
    CypherClause *c;
    for(c=pFirst; c; c=c->pNext){
      if( c->eClause != CYPH_CLAUSE_MATCH
       && c->eClause != CYPH_CLAUSE_OPTIONAL_MATCH
       && c->eClause != CYPH_CLAUSE_RETURN
       && c->eClause != CYPH_CLAUSE_UNWIND ){
        allRead = 0;
        break;
      }
    }
    if( allRead && pLast->eClause == CYPH_CLAUSE_RETURN ){
      return compileRead(&t, pFirst);
    }
  }

  /* MATCH ... SET|DELETE|DETACH DELETE|CREATE: matched write. */
  if( (pFirst->eClause == CYPH_CLAUSE_MATCH || pFirst->eClause == CYPH_CLAUSE_OPTIONAL_MATCH)
   && pFirst->pNext != 0
   && pFirst->pNext->pNext == 0
   && (pFirst->pNext->eClause == CYPH_CLAUSE_SET
    || pFirst->pNext->eClause == CYPH_CLAUSE_DELETE
    || pFirst->pNext->eClause == CYPH_CLAUSE_DETACH_DELETE
    || pFirst->pNext->eClause == CYPH_CLAUSE_CREATE)
  ){
    return compileMatchedWrite(&t, pFirst, pFirst->pNext);
  }

  cypherParseError(p,
    "unsupported Cypher clause combination in v1; see plan for supported set");
  return SQLITE_ERROR;
}
