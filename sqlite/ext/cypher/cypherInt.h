/*
** Cypherlite internal definitions: AST node types, parser context,
** and the string builder used by the translator.
*/
#ifndef SQLITE_CYPHER_INT_H
#define SQLITE_CYPHER_INT_H

#include "cypher.h"
#include <stddef.h>

typedef struct CypherStr CypherStr;
typedef struct CypherParse CypherParse;
typedef struct CypherToken CypherToken;
typedef struct CypherAst CypherAst;
typedef struct CypherExpr CypherExpr;
typedef struct CypherExprList CypherExprList;
typedef struct CypherNodePat CypherNodePat;
typedef struct CypherRelPat CypherRelPat;
typedef struct CypherPattern CypherPattern;
typedef struct CypherProj CypherProj;
typedef struct CypherProjList CypherProjList;
typedef struct CypherSetItem CypherSetItem;
typedef struct CypherClause CypherClause;
typedef struct CypherTranslator CypherTranslator;

/*
** Token: a slice of the source text. Not null-terminated.
*/
struct CypherToken {
  const char *z;
  int n;
  int iLine;
  int iCol;
};

/*
** Growable string buffer used by both the translator output and error
** messages.
*/
struct CypherStr {
  char *z;
  int n;
  int nAlloc;
  int oom;
};
