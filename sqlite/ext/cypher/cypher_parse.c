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
