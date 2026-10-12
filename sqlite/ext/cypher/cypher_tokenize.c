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
