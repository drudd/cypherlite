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
    /* Cypher comments are // and slash-star. "--" is not a comment in
    ** Cypher: it is an undirected relationship, as in (a)--(b). */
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

static int lexNumber(CypherParse *p, CypherToken *pOut){
  const char *zStart = p->zCursor;
  int iLine = p->iLine;
  int iCol = p->iCol;
  int isFloat = 0;
  if( p->zCursor[0]=='0' && (p->zCursor[1]=='x' || p->zCursor[1]=='X'
                            || p->zCursor[1]=='o' || p->zCursor[1]=='O') ){
    /* 0x1F (hexadecimal), 0o17 (octal) */
    advance(p, 2);
    while( isalnum((unsigned char)p->zCursor[0]) ) advance(p, 1);
    pOut->z = zStart;
    pOut->n = (int)(p->zCursor - zStart);
    pOut->iLine = iLine;
    pOut->iCol = iCol;
    return CYPH_TK_INT;
  }
  while( isdigit((unsigned char)p->zCursor[0]) ) advance(p, 1);
  if( p->zCursor[0]=='.' && isdigit((unsigned char)p->zCursor[1]) ){
    isFloat = 1;
    advance(p, 1);
    while( isdigit((unsigned char)p->zCursor[0]) ) advance(p, 1);
  }
  if( p->zCursor[0]=='e' || p->zCursor[0]=='E' ){
    isFloat = 1;
    advance(p, 1);
    if( p->zCursor[0]=='+' || p->zCursor[0]=='-' ) advance(p, 1);
    if( !isdigit((unsigned char)p->zCursor[0]) ){
      cypherParseError(p, "invalid number literal at line %d col %d", iLine, iCol);
    }
    while( isdigit((unsigned char)p->zCursor[0]) ) advance(p, 1);
  }
  pOut->z = zStart;
  pOut->n = (int)(p->zCursor - zStart);
  pOut->iLine = iLine;
  pOut->iCol = iCol;
  return isFloat ? CYPH_TK_FLOAT : CYPH_TK_INT;
}

static int lexIdent(CypherParse *p, CypherToken *pOut){
  const char *zStart = p->zCursor;
  int iLine = p->iLine;
  int iCol = p->iCol;
  advance(p, 1);
  while( isalnum((unsigned char)p->zCursor[0]) || p->zCursor[0]=='_' ){
    advance(p, 1);
  }
  pOut->z = zStart;
  pOut->n = (int)(p->zCursor - zStart);
  pOut->iLine = iLine;
  pOut->iCol = iCol;
  int kw = cypherKeywordCode(zStart, pOut->n);
  return kw ? kw : CYPH_TK_ID;
}

static int lexParam(CypherParse *p, CypherToken *pOut){
  const char *zStart = p->zCursor;
  int iLine = p->iLine;
  int iCol = p->iCol;
  advance(p, 1); /* the $ */
  if( isdigit((unsigned char)p->zCursor[0]) ){
    do { advance(p, 1); } while( isdigit((unsigned char)p->zCursor[0]) );
    if( isalpha((unsigned char)p->zCursor[0]) || p->zCursor[0]=='_' ){
      cypherParseError(p, "invalid numeric parameter name at line %d col %d", iLine, iCol);
      return -1;
    }
  }else if( isalpha((unsigned char)p->zCursor[0]) || p->zCursor[0]=='_' ){
    do { advance(p, 1); } while( isalnum((unsigned char)p->zCursor[0]) || p->zCursor[0]=='_' );
  }else{
    cypherParseError(p, "expected parameter name after $ at line %d col %d", iLine, iCol);
    return -1;
  }
  pOut->z = zStart;
  pOut->n = (int)(p->zCursor - zStart);
  pOut->iLine = iLine;
  pOut->iCol = iCol;
  return CYPH_TK_PARAM;
}

static int lexOne(CypherParse *p, CypherToken *pOut){
  pOut->bQuoted = 0;
  skipTrivia(p);
  if( p->zCursor[0]==0 ){
    pOut->z = p->zCursor;
    pOut->n = 0;
    pOut->iLine = p->iLine;
    pOut->iCol = p->iCol;
    return CYPH_TK_EOF;
  }
  unsigned char c = (unsigned char)p->zCursor[0];
  unsigned char c2 = (unsigned char)p->zCursor[1];

  /* Identifiers / keywords */
  if( isalpha(c) || c=='_' ){
    return lexIdent(p, pOut);
  }

  /* Numbers, including .5 */
  if( isdigit(c) || (c=='.' && isdigit(c2)) ){
    return lexNumber(p, pOut);
  }

  /* `quoted identifier` */
  if( c=='`' ){
    int iLine = p->iLine, iCol = p->iCol;
    const char *zStart;
    advance(p, 1);
    zStart = p->zCursor;
    while( p->zCursor[0] && p->zCursor[0]!='`' ) advance(p, 1);
    if( p->zCursor[0]!='`' ){
      cypherParseError(p, "unterminated `identifier` at line %d col %d", iLine, iCol);
      return -1;
    }
    pOut->z = zStart;
    pOut->n = (int)(p->zCursor - zStart);
    pOut->iLine = iLine;
    pOut->bQuoted = 1;
    pOut->iCol = iCol;
    advance(p, 1);
    return CYPH_TK_ID;
  }

  /* Strings */
  if( c=='\'' || c=='"' ){
    return lexString(p, pOut, (char)c);
  }

  /* Parameters */
  if( c=='$' ){
    return lexParam(p, pOut);
  }

  /* Punctuation and multi-char operators. */
  pOut->z = p->zCursor;
  pOut->iLine = p->iLine;
  pOut->iCol = p->iCol;

  switch( c ){
    case '(':  pOut->n=1; advance(p,1); return CYPH_TK_LP;
    case ')':  pOut->n=1; advance(p,1); return CYPH_TK_RP;
    case '[':  pOut->n=1; advance(p,1); return CYPH_TK_LB;
    case ']':  pOut->n=1; advance(p,1); return CYPH_TK_RB;
    case '{':  pOut->n=1; advance(p,1); return CYPH_TK_LC;
    case '}':  pOut->n=1; advance(p,1); return CYPH_TK_RC;
    case ',':  pOut->n=1; advance(p,1); return CYPH_TK_COMMA;
    case ':':  pOut->n=1; advance(p,1); return CYPH_TK_COLON;
    case ';':  pOut->n=1; advance(p,1); return CYPH_TK_SEMI;
    case '|':
      if( c2=='|' ){ pOut->n=2; advance(p,2); return CYPH_TK_CONCAT; }
      pOut->n=1; advance(p,1); return CYPH_TK_PIPE;
    case '&':  pOut->n=1; advance(p,1); return CYPH_TK_AMP;
    case '*':  pOut->n=1; advance(p,1); return CYPH_TK_STAR;
    case '/':  pOut->n=1; advance(p,1); return CYPH_TK_SLASH;
    case '%':  pOut->n=1; advance(p,1); return CYPH_TK_PERCENT;
    case '=':
      if( c2=='~' ){ pOut->n=2; advance(p,2); return CYPH_TK_REGEX; }
      pOut->n=1; advance(p,1); return CYPH_TK_EQ;
    case '^':  pOut->n=1; advance(p,1); return CYPH_TK_CARET;
    case '.':
      if( c2=='.' ){ pOut->n=2; advance(p,2); return CYPH_TK_DOTDOT; }
      pOut->n=1; advance(p,1); return CYPH_TK_DOT;
    case '-':
      if( c2=='>' ){ pOut->n=2; advance(p,2); return CYPH_TK_ARROW_R; }
      pOut->n=1; advance(p,1); return CYPH_TK_DASH;
    case '<':
      if( c2=='-' ){ pOut->n=2; advance(p,2); return CYPH_TK_ARROW_L; }
      if( c2=='=' ){ pOut->n=2; advance(p,2); return CYPH_TK_LE; }
      if( c2=='>' ){ pOut->n=2; advance(p,2); return CYPH_TK_NE; }
      pOut->n=1; advance(p,1); return CYPH_TK_LT;
    case '>':
      if( c2=='=' ){ pOut->n=2; advance(p,2); return CYPH_TK_GE; }
      pOut->n=1; advance(p,1); return CYPH_TK_GT;
    case '!':
      if( c2=='=' ){ pOut->n=2; advance(p,2); return CYPH_TK_NE; }
      pOut->n=1; advance(p,1); return CYPH_TK_BANG;
    case '+':
      if( c2=='=' ){ pOut->n=2; advance(p,2); return CYPH_TK_PLUSEQ; }
      pOut->n=1; advance(p,1); return CYPH_TK_PLUS;
  }

  cypherParseError(p, "unexpected character '%c' at line %d col %d",
                   c, p->iLine, p->iCol);
  pOut->n = 1;
  advance(p, 1);
  return -1;
}

int cypherLexerNext(CypherParse *p, CypherToken *pOut, int *peTok){
  if( p->bHaveNext ){
    p->bHaveNext = 0;
    *pOut = p->sNext;
    /* Re-determine the token code from the saved token text/position. */
  }
  int t = lexOne(p, pOut);
  *peTok = t;
  return p->rc;
}

int cypherLexerPeek(CypherParse *p, CypherToken *pOut, int *peTok){
  /* For simplicity we re-scan from the current cursor and rewind. */
  const char *zSaved = p->zCursor;
  int iLineSaved = p->iLine;
  int iColSaved = p->iCol;
  int t = lexOne(p, pOut);
  p->zCursor = zSaved;
  p->iLine = iLineSaved;
  p->iCol = iColSaved;
  *peTok = t;
  return p->rc;
}
