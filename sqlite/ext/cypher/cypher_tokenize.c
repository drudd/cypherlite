/*
** Cypherlite: lexer for openCypher.
**
** Scans the source one token at a time from p->zCursor. Updates iLine
** and iCol to keep error messages useful. Recognizes case-insensitive
** keywords by deferring to cypherKeywordCode().
**
** Token types are the CYPH_TK_* and CYPH_KW_* codes in cypherInt.h.
** For keyword tokens the type is the keyword code; otherwise it is the
** punctuation/literal code.
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <ctype.h>
#include <string.h>

static void advance(CypherParse *p, int n){
  int i;
  for(i=0; i<n; i++){
    if( p->zCursor[i]==0 ) break;
    if( p->zCursor[i]=='\n' ){
      p->iLine++;
      p->iCol = 1;
    } else {
      p->iCol++;
    }
  }
  p->zCursor += n;
}

static void skipTrivia(CypherParse *p){
  for(;;){
    while( p->zCursor[0]==' ' || p->zCursor[0]=='\t'
        || p->zCursor[0]=='\r' || p->zCursor[0]=='\n' ){
      advance(p, 1);
    }
    if( p->zCursor[0]=='-' && p->zCursor[1]=='-' ){
      while( p->zCursor[0] && p->zCursor[0]!='\n' ) advance(p, 1);
      continue;
    }
    if( p->zCursor[0]=='/' && p->zCursor[1]=='/' ){
      while( p->zCursor[0] && p->zCursor[0]!='\n' ) advance(p, 1);
      continue;
    }
    if( p->zCursor[0]=='/' && p->zCursor[1]=='*' ){
      advance(p, 2);
      while( p->zCursor[0] && !(p->zCursor[0]=='*' && p->zCursor[1]=='/') ){
        advance(p, 1);
      }
      if( p->zCursor[0] ) advance(p, 2);
      continue;
    }
    break;
  }
}

static int lexString(CypherParse *p, CypherToken *pOut, char quote){
  const char *zStart = p->zCursor;
  int iLine = p->iLine;
  int iCol = p->iCol;
  advance(p, 1); /* opening quote */
  while( p->zCursor[0] && p->zCursor[0]!=quote ){
    if( p->zCursor[0]=='\\' && p->zCursor[1] ){
      advance(p, 2);
    } else {
      advance(p, 1);
    }
  }
  if( p->zCursor[0]!=quote ){
    cypherParseError(p, "unterminated string at line %d col %d", iLine, iCol);
    return -1;
  }
  advance(p, 1); /* closing quote */
  pOut->z = zStart;
  pOut->n = (int)(p->zCursor - zStart);
  pOut->iLine = iLine;
  pOut->iCol = iCol;
  return CYPH_TK_STRING;
}
