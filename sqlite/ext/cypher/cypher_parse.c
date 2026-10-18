/*
** Cypherlite: recursive-descent parser for the openCypher v1 subset.
**
** Produces a CypherAst tree of CypherClause nodes hung off CypherParse.
** Memory is allocated from the parse arena and lives until
** cypherParseFree() is called.
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <string.h>
#include <stdlib.h>

/* Forward decls. */
static CypherExpr *parseExpr(CypherParse*);
static CypherPattern *parsePattern(CypherParse*);
static CypherClause *parseClause(CypherParse*);
static CypherExprList *parseExprList(CypherParse*);
static CypherProjList *parseProjList(CypherParse*, int bAllowWhere);

/* ---- token plumbing ---- */

typedef struct Tok Tok;
struct Tok {
  int e;
  CypherToken t;
};

static Tok peek(CypherParse *p){
  Tok r;
  cypherLexerPeek(p, &r.t, &r.e);
  return r;
}
static Tok next(CypherParse *p){
  Tok r;
  cypherLexerNext(p, &r.t, &r.e);
  return r;
}
static int accept(CypherParse *p, int code){
  Tok r = peek(p);
  if( r.e == code ){ next(p); return 1; }
  return 0;
}
static int expect(CypherParse *p, int code, const char *zWhat){
  Tok r = next(p);
  if( r.e != code ){
    cypherParseError(p,
      "expected %s at line %d col %d (got '%.*s')",
      zWhat, r.t.iLine, r.t.iCol, r.t.n, r.t.z);
    return 0;
  }
  return 1;
}

/* ---- AST allocators ---- */

static CypherExpr *newExpr(CypherParse *p, int eOp){
  CypherExpr *e = (CypherExpr*)cypherAlloc(p, sizeof(CypherExpr));
  if( e ) e->eOp = eOp;
  return e;
}
static CypherClause *newClause(CypherParse *p, int eClause){
  CypherClause *c = (CypherClause*)cypherAlloc(p, sizeof(CypherClause));
  if( c ) c->eClause = eClause;
  return c;
}
static void exprListAppend(CypherParse *p, CypherExprList *pList, CypherExpr *pExpr){
  if( pList->nExpr+1 > pList->nAlloc ){
    int n = pList->nAlloc ? pList->nAlloc*2 : 4;
    CypherExpr **a = (CypherExpr**)cypherAlloc(p, sizeof(CypherExpr*) * n);
    if( a==0 ) return;
    if( pList->apExpr ) memcpy(a, pList->apExpr, sizeof(CypherExpr*) * pList->nExpr);
    pList->apExpr = a;
    pList->nAlloc = n;
  }
  pList->apExpr[pList->nExpr++] = pExpr;
}
static CypherExprList *newExprList(CypherParse *p){
  return (CypherExprList*)cypherAlloc(p, sizeof(CypherExprList));
}

/* ---- helpers for label/identifier arrays ---- */

static void appendStr(CypherParse *p, char ***paz, int *pn, const char *z, int len){
  char **az = *paz;
  int n = *pn;
  char **az2 = (char**)cypherAlloc(p, sizeof(char*) * (n+1));
  if( az2==0 ) return;
  if( az ) memcpy(az2, az, sizeof(char*) * n);
  az2[n] = cypherStrDup(p, z, len);
  *paz = az2;
  *pn = n+1;
}
