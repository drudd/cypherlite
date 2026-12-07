/*
** Cypherlite: recursive-descent parser for the openCypher v1 subset.
**
** Produces a CypherAst tree of CypherClause nodes hung off CypherParse.
** Memory is allocated from the parse arena and lives until
** cypherParseFree() is called.
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <limits.h>
#include <string.h>
#include <stdlib.h>

/* Forward decls. */
static CypherExpr *parseExpr(CypherParse*);
static CypherPattern *parsePattern(CypherParse*);
static CypherClause *parseClause(CypherParse*);
static CypherClause *parseClauseList(CypherParse*, int eEnd);
static CypherExprList *parseExprList(CypherParse*);
static CypherProjList *parseProjList(CypherParse*, int bAllowWhere);
static void parseSetItems(CypherParse*, int bRemove, CypherSetItem ***pa, int *pn);
static CypherExpr *parseLabelOr(CypherParse*, int bExpr);
static CypherExpr *patternWhere(CypherParse*, CypherPattern*, CypherExpr *pWhere);
static CypherExpr *parseSubqueryExpr(CypherParse*, int iKind);

/* ---- token plumbing ---- */

typedef struct Tok Tok;
struct Tok {
  int e;
  CypherToken t;
};
static int isWord(Tok r, const char *zWord);
static int acceptWord(CypherParse *p, const char *zWord);

static Tok peek(CypherParse *p){
  Tok r;
  cypherLexerPeek(p, &r.t, &r.e);
  return r;
}
static Tok next(CypherParse *p){
  Tok r;
  cypherLexerNext(p, &r.t, &r.e);
  if( r.e!=CYPH_TK_EOF ) p->zPrevEnd = r.t.z + r.t.n + (r.t.bQuoted ? 1 : 0);
  return r;
}

/* Labels, relationship types, property keys and map keys may be any
** identifier, including one that is spelled like a keyword (n.end). */
/* A `quoted` name may hold any character but a control character; the
** translator quotes and escapes every name it puts in SQL. */
static int nameOk(Tok r){
  int i;
  if( !r.t.bQuoted ) return cypherIdentSafe(r.t.z, r.t.n);
  if( r.t.n<=0 ) return 0;
  for(i=0; i<r.t.n; i++){
    if( (unsigned char)r.t.z[i]<0x20 ) return 0;
  }
  return 1;
}
static int isName(Tok r){
  return (r.e==CYPH_TK_ID || r.e>=100) && nameOk(r);
}
/* A name that schema commands may put in an index definition. */
static int isPlainName(Tok r){
  return (r.e==CYPH_TK_ID || r.e>=100) && cypherIdentSafe(r.t.z, r.t.n);
}

/* Lexer position, saved to try one parse and fall back to another. */
typedef struct ParseMark ParseMark;
struct ParseMark {
  const char *zCursor;
  int iLine, iCol;
  const char *zPrevEnd;
};
static ParseMark markPos(CypherParse *p){
  ParseMark m;
  m.zCursor = p->zCursor; m.iLine = p->iLine; m.iCol = p->iCol;
  m.zPrevEnd = p->zPrevEnd;
  return m;
}
static void rewindPos(CypherParse *p, ParseMark m){
  p->zCursor = m.zCursor; p->iLine = m.iLine; p->iCol = m.iCol;
  p->zPrevEnd = m.zPrevEnd;
  if( p->bTooDeep ) return;   /* keep that error, see parseEnter() */
  sqlite3_free(p->zErrMsg);
  p->zErrMsg = 0;
  p->rc = 0;
  p->nErr = 0;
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

/* Enter one more level of nesting. Every call is paired with a
** "p->nDepth--" when the level is left, whether or not it succeeded.
** Returns 0, with an error, past CYPHER_MAX_DEPTH: the recursive descent
** would otherwise overflow the stack on input such as ((((...)))). The
** error survives rewindPos(), so that backtracking cannot drop it and go
** on parsing a tree with missing parts. */
static int parseEnter(CypherParse *p){
  if( ++p->nDepth > CYPHER_MAX_DEPTH ){
    if( !p->bTooDeep ){
      /* replace any error of a speculative parse, which rewindPos()
      ** would otherwise have cleared */
      sqlite3_free(p->zErrMsg);
      p->zErrMsg = 0;
      cypherParseError(p, "expression nested too deeply");
      p->bTooDeep = 1;
    }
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

/* ---- expression parser (precedence climbing variant) ---- */

/* Accumulate a negative value so that LLONG_MIN is representable too. */
static CypherExpr *integerLiteral(CypherParse *p, Tok r, int bNegative){
  const char *z = r.t.z;
  long long v = 0, limit = bNegative ? LLONG_MIN : -LLONG_MAX;
  int base = 10, i = 0;
  CypherExpr *e;
  if( r.t.n>=2 && z[0]=='0' ){
    if( z[1]=='x' || z[1]=='X' ){ base = 16; i = 2; }
    if( z[1]=='o' || z[1]=='O' ){ base = 8; i = 2; }
  }
  if( i<r.t.n ){
    for(; i<r.t.n; i++){
      int digit;
      if( z[i]>='0' && z[i]<='9' ) digit = z[i]-'0';
      else if( z[i]>='a' && z[i]<='f' ) digit = z[i]-'a'+10;
      else if( z[i]>='A' && z[i]<='F' ) digit = z[i]-'A'+10;
      else break;
      if( digit>=base ) break;
      if( v < (limit+digit)/base ){
        cypherParseError(p, "integer literal is too large: %.*s", r.t.n, z);
        return 0;
      }
      v = v*base - digit;
    }
    if( i==r.t.n ){
      e = newExpr(p, CYPH_EXPR_INT);
      if( e ) e->iVal = bNegative ? v : -v;
      return e;
    }
  }
  cypherParseError(p, "invalid number literal: %.*s", r.t.n, z);
  return 0;
}

static int isSoftExprKw(CypherParse *p, Tok r){
  if( r.e < 100 ) return 0;
  if( r.e==CYPH_KW_ORDER ){
    ParseMark m = markPos(p);
    int bBy;
    next(p);
    bBy = (peek(p).e == CYPH_KW_BY);
    rewindPos(p, m);
    return !bBy;
  }
  if( r.e==CYPH_KW_WHERE || r.e==CYPH_KW_OR ){
    ParseMark m = markPos(p);
    Tok t2;
    next(p);
    t2 = peek(p);
    rewindPos(p, m);
    return t2.e==CYPH_TK_DOT || t2.e==CYPH_TK_LB || t2.e==CYPH_TK_RP
        || t2.e==CYPH_TK_COMMA || t2.e==CYPH_TK_RB || t2.e==CYPH_TK_RC;
  }
  switch( r.e ){
    case CYPH_KW_BY:
    case CYPH_KW_ASC:
    case CYPH_KW_DESC:
    case CYPH_KW_ASCENDING:
    case CYPH_KW_DESCENDING:
    case CYPH_KW_STARTS:
    case CYPH_KW_ENDS:
    case CYPH_KW_CONTAINS:
    case CYPH_KW_SKIP:
    case CYPH_KW_LIMIT:
    case CYPH_KW_ON:
    case CYPH_KW_ALL:
    case CYPH_KW_DETACH:
    case CYPH_KW_REMOVE:
      return 1;
  }
  return 0;
}

static int isPatternVarKw(CypherParse *p, Tok r){
  if( r.e==CYPH_TK_ID ) return 1;
  if( r.e < 100 ) return 0;
  if( r.e==CYPH_KW_TRUE || r.e==CYPH_KW_FALSE || r.e==CYPH_KW_NULL
   || r.e==CYPH_KW_NOT || r.e==CYPH_KW_AND || r.e==CYPH_KW_XOR ) return 0;
  if( r.e==CYPH_KW_WHERE || r.e==CYPH_KW_OR ){
    ParseMark m = markPos(p);
    Tok t2;
    next(p);
    t2 = peek(p);
    rewindPos(p, m);
    return t2.e==CYPH_TK_COLON || t2.e==CYPH_TK_LC || t2.e==CYPH_TK_RP
        || t2.e==CYPH_TK_RB || t2.e==CYPH_KW_WHERE || t2.e==CYPH_TK_STAR;
  }
  return 1;
}

/* Read the \uXXXX or \UXXXXXXXX escape at z[0..n). Return its length
** and set *pV, or return 0 if the hex digits are missing. */
static int hexEscape(const char *z, int n, unsigned *pV){
  int nLen = z[1]=='u' ? 6 : 10, i;
  unsigned v = 0;
  if( n<nLen ) return 0;
  for(i=2; i<nLen; i++){
    char c = z[i];
    if( c>='0' && c<='9' ) v = v*16 + (unsigned)(c-'0');
    else if( c>='a' && c<='f' ) v = v*16 + (unsigned)(c-'a'+10);
    else if( c>='A' && c<='F' ) v = v*16 + (unsigned)(c-'A'+10);
    else return 0;
  }
  *pV = v;
  return nLen;
}

/* Decode a Unicode escape at z[0..n) as UTF-8 into zOut, joining a UTF-16
** surrogate pair written as two escapes. Set *pnOut to the bytes written
** and return the bytes read, or 0 if the escape is not a code point. NUL
** is refused because string values are NUL-terminated here. */
static int unicodeEscape(const char *z, int n, char *zOut, int *pnOut){
  unsigned v, lo;
  int nIn = hexEscape(z, n, &v), n2;
  if( nIn==0 ) return 0;
  if( v>=0xd800 && v<0xdc00 && nIn+1<n && z[nIn]=='\\'
   && (z[nIn+1]=='u' || z[nIn+1]=='U')
   && (n2 = hexEscape(z+nIn, n-nIn, &lo))>0 && lo>=0xdc00 && lo<0xe000 ){
    v = 0x10000 + ((v-0xd800)<<10) + (lo-0xdc00);
    nIn += n2;
  }
  if( v==0 || (v>=0xd800 && v<0xe000) || v>0x10ffff ) return 0;
  if( v<0x80 ){
    zOut[0] = (char)v;
    *pnOut = 1;
  }else if( v<0x800 ){
    zOut[0] = (char)(0xc0|(v>>6));
    zOut[1] = (char)(0x80|(v&0x3f));
    *pnOut = 2;
  }else if( v<0x10000 ){
    zOut[0] = (char)(0xe0|(v>>12));
    zOut[1] = (char)(0x80|((v>>6)&0x3f));
    zOut[2] = (char)(0x80|(v&0x3f));
    *pnOut = 3;
  }else{
    zOut[0] = (char)(0xf0|(v>>18));
    zOut[1] = (char)(0x80|((v>>12)&0x3f));
    zOut[2] = (char)(0x80|((v>>6)&0x3f));
    zOut[3] = (char)(0x80|(v&0x3f));
    *pnOut = 4;
  }
  return nIn;
}

static CypherExpr *parseAtom(CypherParse *p){
  Tok r = peek(p);
  if( r.e==CYPH_TK_INT ) return integerLiteral(p, next(p), 0);
  if( r.e==CYPH_TK_FLOAT ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_FLOAT);
    if( e ){
      e->zStr = cypherStrDup(p, r.t.z, r.t.n);
      if( e->zStr && !cypherFiniteFloatLiteral(e->zStr) ){
        cypherParseError(p, "FloatingPointOverflow: %s", e->zStr);
      }
    }
    return e;
  }
  if( r.e==CYPH_TK_STRING ){
    next(p);
    /* Strip surrounding quotes and decode escapes below. */
    CypherExpr *e = newExpr(p, CYPH_EXPR_STRING);
    if( e && r.t.n>=2 ){
      const char *zRaw = r.t.z + 1;
      int nRaw = r.t.n - 2;
      /* Process \" \\ \n \t \r common escapes and \u \U code points. An
      ** escape never decodes to more bytes than it takes, so zOut fits. */
      char *zOut = (char*)cypherAlloc(p, (size_t)nRaw + 1);
      int iIn=0, iOut=0;
      if( zOut==0 ) return e;
      while( iIn < nRaw ){
        if( zRaw[iIn]=='\\' && iIn+1<nRaw ){
          char c = zRaw[iIn+1];
          if( c=='u' || c=='U' ){
            int nOut = 0;
            int nIn = unicodeEscape(zRaw+iIn, nRaw-iIn, zOut+iOut, &nOut);
            if( nIn==0 ){
              /* Show the backslash, the letter and the hex digits that
              ** follow, so a multi-byte character is never cut in half. */
              int nShow = 2, nMax = c=='u' ? 6 : 10;
              if( nMax>nRaw-iIn ) nMax = nRaw-iIn;
              while( nShow<nMax ){
                char h = zRaw[iIn+nShow];
                if( !((h>='0' && h<='9') || (h>='a' && h<='f') || (h>='A' && h<='F')) ) break;
                nShow++;
              }
              /* and the offending character, if it is a single byte */
              if( nShow<nMax && (unsigned char)zRaw[iIn+nShow]<0x80 ) nShow++;
              cypherParseError(p, "InvalidUnicodeLiteral: Invalid Unicode escape `%.*s`"
                  " in string literal at line %d col %d",
                  nShow, zRaw+iIn, r.t.iLine, r.t.iCol);
              return e;
            }
            iIn += nIn;
            iOut += nOut;
            continue;
          }
          switch(c){
            case 'n': zOut[iOut++]='\n'; break;
            case 't': zOut[iOut++]='\t'; break;
            case 'r': zOut[iOut++]='\r'; break;
            case '\\': zOut[iOut++]='\\'; break;
            case '\'': zOut[iOut++]='\''; break;
            case '"': zOut[iOut++]='"'; break;
            default:  zOut[iOut++]=c; break;
          }
          iIn += 2;
        } else {
          zOut[iOut++] = zRaw[iIn++];
        }
      }
      zOut[iOut] = 0;
      e->zStr = zOut;
    }
    return e;
  }
  if( r.e==CYPH_TK_PARAM ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_PARAM);
    if( e ) e->zStr = cypherStrDup(p, r.t.z+1, r.t.n-1);
    return e;
  }
  if( r.e==CYPH_KW_NULL ){ next(p); return newExpr(p, CYPH_EXPR_NULL); }
  if( r.e==CYPH_KW_TRUE ){ next(p); return newExpr(p, CYPH_EXPR_TRUE); }
  if( r.e==CYPH_KW_FALSE ){ next(p); return newExpr(p, CYPH_EXPR_FALSE); }

  if( r.e==CYPH_TK_STAR ){
    next(p);
    return newExpr(p, CYPH_EXPR_STAR);
  }

  if( r.e==CYPH_TK_LP ){
    /* A pattern such as (a)-[:KNOWS]->(b) used as a predicate, or a
    ** parenthesized expression. Try the pattern first. */
    if( p->rc==0 ){
      ParseMark m = markPos(p);
      CypherPattern *pat = parsePattern(p);
      if( p->rc==0 && pat && pat->nNode>=2 && pat->zPathVar==0 ){
        CypherExpr *e = newExpr(p, CYPH_EXPR_PATTERN);
        if( e ) e->pPattern = pat;
        return e;
      }
      rewindPos(p, m);
    }
    next(p);
    CypherExpr *e = parseExpr(p);
    expect(p, CYPH_TK_RP, "')'");
    return e;
  }

  if( r.e==CYPH_KW_ALL || (r.e==CYPH_TK_ID && (
        (r.t.n==3 && sqlite3_strnicmp(r.t.z,"any",3)==0)
     || (r.t.n==4 && sqlite3_strnicmp(r.t.z,"none",4)==0)
     || (r.t.n==6 && sqlite3_strnicmp(r.t.z,"single",6)==0))) ){
    /* all(x IN list WHERE pred), any(...), none(...), single(...) */
    ParseMark m = markPos(p);
    Tok v;
    next(p);
    if( accept(p, CYPH_TK_LP) ){
      v = next(p);
      if( v.e==CYPH_TK_ID && peek(p).e==CYPH_KW_IN && p->rc==0 ){
        CypherExpr *e = newExpr(p, CYPH_EXPR_QUANT);
        next(p);
        if( e==0 ) return 0;
        e->iOp = r.e==CYPH_KW_ALL ? 0 : (r.t.z[0]=='a' || r.t.z[0]=='A') ? 1
               : (r.t.z[0]=='n' || r.t.z[0]=='N') ? 2 : 3;
        e->zStr = cypherStrDup(p, v.t.z, v.t.n);
        e->pLeft = parseExpr(p);
        if( !expect(p, CYPH_KW_WHERE, "WHERE") ) return e;
        e->pRight = parseExpr(p);
        expect(p, CYPH_TK_RP, "')'");
        return e;
      }
    }
    if( p->rc==0 ) rewindPos(p, m);
  }

  if( r.e==CYPH_KW_CASE ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_CASE);
    if( e==0 ) return 0;
    e->pList = newExprList(p);
    if( peek(p).e != CYPH_KW_WHEN ) e->pLeft = parseExpr(p);
    while( accept(p, CYPH_KW_WHEN) ){
      exprListAppend(p, e->pList, parseExpr(p));
      if( !expect(p, CYPH_KW_THEN, "THEN") ) return e;
      exprListAppend(p, e->pList, parseExpr(p));
    }
    if( e->pList->nExpr==0 ){
      cypherParseError(p, "CASE needs at least one WHEN");
      return e;
    }
    if( accept(p, CYPH_KW_ELSE) ) e->pRight = parseExpr(p);
    expect(p, CYPH_KW_END, "END");
    return e;
  }

  if( r.e==CYPH_TK_LB ){
    next(p);
    if( peek(p).e==CYPH_TK_LP || peek(p).e==CYPH_TK_ID ){
      /* [(a)-->(b) WHERE pred | expr], [p = (a)-->(b) | p] */
      ParseMark m = markPos(p);
      CypherPattern *pat = 0;
      if( peek(p).e==CYPH_TK_LP || p->rc==0 ) pat = parsePattern(p);
      if( p->rc==0 && pat && pat->nNode>=1
       && (peek(p).e==CYPH_TK_PIPE || peek(p).e==CYPH_KW_WHERE)
       && (pat->nNode>=2 || pat->zPathVar) ){
        CypherExpr *e = newExpr(p, CYPH_EXPR_PATCOMP);
        if( e==0 ) return 0;
        e->pPattern = pat;
        if( accept(p, CYPH_KW_WHERE) ) e->pRight = parseExpr(p);
        e->pRight = patternWhere(p, pat, e->pRight);
        expect(p, CYPH_TK_PIPE, "'|'");
        e->pList = newExprList(p);
        exprListAppend(p, e->pList, parseExpr(p));
        expect(p, CYPH_TK_RB, "']'");
        return e;
      }
      rewindPos(p, m);
    }
    {
      /* [x IN list WHERE pred | expr] */
      ParseMark m = markPos(p);
      Tok v = next(p);
      if( v.e==CYPH_TK_ID && peek(p).e==CYPH_KW_IN && p->rc==0 ){
        CypherExpr *e = newExpr(p, CYPH_EXPR_LISTCOMP);
        next(p);
        if( e==0 ) return 0;
        e->zStr = cypherStrDup(p, v.t.z, v.t.n);
        e->pLeft = parseExpr(p);
        if( accept(p, CYPH_KW_WHERE) ) e->pRight = parseExpr(p);
        if( accept(p, CYPH_TK_PIPE) ){
          e->pList = newExprList(p);
          exprListAppend(p, e->pList, parseExpr(p));
        }
        expect(p, CYPH_TK_RB, "']'");
        return e;
      }
      if( p->rc==0 ) rewindPos(p, m);
    }
    CypherExpr *e = newExpr(p, CYPH_EXPR_LIST);
    if( e ) e->pList = newExprList(p);
    if( peek(p).e != CYPH_TK_RB ){
      for(;;){
        CypherExpr *el = parseExpr(p);
        if( el==0 ) break;
        exprListAppend(p, e->pList, el);
        if( !accept(p, CYPH_TK_COMMA) ) break;
      }
    }
    expect(p, CYPH_TK_RB, "']'");
    return e;
  }

  if( r.e==CYPH_TK_LC ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_MAP);
    if( e ) e->pList = newExprList(p);
    int nKeys = 0;
    char **azKeys = 0;
    if( peek(p).e != CYPH_TK_RC ){
      for(;;){
        Tok k = next(p);
        if( !isName(k) ){
          cypherParseError(p, "expected property key at line %d col %d", k.t.iLine, k.t.iCol);
          break;
        }
        expect(p, CYPH_TK_COLON, "':'");
        CypherExpr *v = parseExpr(p);
        if( v==0 ) break;
        appendStr(p, &azKeys, &nKeys, k.t.z, k.t.n);
        exprListAppend(p, e->pList, v);
        if( !accept(p, CYPH_TK_COMMA) ) break;
      }
    }
    expect(p, CYPH_TK_RC, "'}'");
    if( e ) e->azKeys = azKeys;
    return e;
  }

  if( r.e==CYPH_TK_ID ){
    next(p);
    if( !nameOk(r) ){
      cypherParseError(p, "invalid identifier '%.*s'", r.t.n, r.t.z);
      return 0;
    }
    /* reduce(acc = init, x IN list | expr) */
    if( r.t.n==6 && sqlite3_strnicmp(r.t.z, "reduce", 6)==0 && peek(p).e==CYPH_TK_LP ){
      ParseMark m = markPos(p);
      Tok acc, x;
      next(p);
      acc = next(p);
      if( acc.e==CYPH_TK_ID && peek(p).e==CYPH_TK_EQ && p->rc==0 ){
        CypherExpr *e = newExpr(p, CYPH_EXPR_REDUCE);
        next(p);
        if( e==0 ) return 0;
        e->zStr = cypherStrDup(p, acc.t.z, acc.t.n);
        e->pLeft = parseExpr(p);
        expect(p, CYPH_TK_COMMA, "','");
        x = next(p);
        if( x.e!=CYPH_TK_ID ){ cypherParseError(p, "expected a variable in reduce()"); return e; }
        {
          int nKey = 0;
          appendStr(p, &e->azKeys, &nKey, x.t.z, x.t.n);
        }
        if( !expect(p, CYPH_KW_IN, "IN") ) return e;
        e->pList = newExprList(p);
        exprListAppend(p, e->pList, parseExpr(p));
        if( !expect(p, CYPH_TK_PIPE, "'|'") ) return e;
        exprListAppend(p, e->pList, parseExpr(p));
        expect(p, CYPH_TK_RP, "')'");
        return e;
      }
      if( p->rc==0 ) rewindPos(p, m);
    }
    /* namespaced function: date.truncate(...), duration.between(...), and
    ** user-defined functions such as org.example.join(...) */
    if( peek(p).e == CYPH_TK_DOT && !r.t.bQuoted ){
      ParseMark m = markPos(p);
      for(;;){
        Tok nm;
        next(p);
        nm = next(p);
        if( !isName(nm) || nm.t.bQuoted || p->rc ){ rewindPos(p, m); break; }
        if( peek(p).e==CYPH_TK_LP ){
          r.t.n = (int)(nm.t.z + nm.t.n - r.t.z);   /* "date.truncate" */
          break;
        }
        if( peek(p).e!=CYPH_TK_DOT ){ rewindPos(p, m); break; }
      }
    }
    /* function call vs bare variable */
    if( peek(p).e == CYPH_TK_LP ){
      next(p);
      CypherExpr *e = newExpr(p, CYPH_EXPR_FUNC);
      if( e ){
        e->zStr = cypherStrDup(p, r.t.z, r.t.n);
        e->pList = newExprList(p);
      }
      if( peek(p).e != CYPH_TK_RP ){
        /* Special case: foo(*) */
        if( peek(p).e == CYPH_TK_STAR ){
          next(p);
          CypherExpr *st = newExpr(p, CYPH_EXPR_STAR);
          exprListAppend(p, e->pList, st);
        } else if( peek(p).e == CYPH_KW_DISTINCT ){
          /* count(DISTINCT x) -- we mark by smuggling DISTINCT into iOp */
          next(p);
          e->iOp = 1;
          CypherExpr *a = parseExpr(p);
          if( a ) exprListAppend(p, e->pList, a);
        } else {
          for(;;){
            CypherExpr *a = parseExpr(p);
            if( a==0 ) break;
            exprListAppend(p, e->pList, a);
            if( !accept(p, CYPH_TK_COMMA) ) break;
          }
        }
      }
      expect(p, CYPH_TK_RP, "')'");
      if( e && p->rc==0 && p->db && strchr(e->zStr, '.') ){
        /* A user-defined function (an SQL function with a dotted name): it
        ** is an aggregate if SQLite refuses it in a WHERE clause. */
        CypherStr q;
        sqlite3_stmt *pStmt = 0;
        int k;
        cypherStrInit(&q);
        cypherStrAppendf(&q, "SELECT 1 WHERE \"%w\"(", e->zStr);
        for(k=0; e->pList && k<e->pList->nExpr; k++) cypherStrAppend(&q, k ? ",NULL" : "NULL", -1);
        cypherStrAppend(&q, ")", 1);
        if( q.z && sqlite3_prepare_v2(p->db, q.z, -1, &pStmt, 0)!=SQLITE_OK
         && strstr(sqlite3_errmsg(p->db), "misuse of aggregate") ) e->iVal = 1;
        sqlite3_finalize(pStmt);
        cypherStrFree(&q);
      }
      return e;
    }
    CypherExpr *e = newExpr(p, CYPH_EXPR_VAR);
    if( e ) e->zStr = cypherStrDup(p, r.t.z, r.t.n);
    return e;
  }

  if( isSoftExprKw(p, r) ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_VAR);
    if( e ) e->zStr = cypherStrDup(p, r.t.z, r.t.n);
    return e;
  }

  cypherParseError(p, "unexpected token '%.*s' at line %d col %d",
                   r.t.n, r.t.z, r.t.iLine, r.t.iCol);
  next(p);
  return 0;
}

/* n {.name, .*, key: expr, var} */
static CypherExpr *parseMapProjection(CypherParse *p, CypherExpr *pBase){
  CypherExpr *e = newExpr(p, CYPH_EXPR_MAPPROJ);
  int nKeys = 0;
  char **azKeys = 0;
  if( e==0 ) return 0;
  e->pLeft = pBase;
  e->pList = newExprList(p);
  next(p);  /* { */
  if( peek(p).e != CYPH_TK_RC ){
    for(;;){
      Tok k = next(p);
      if( k.e==CYPH_TK_DOT ){
        if( accept(p, CYPH_TK_STAR) ){
          appendStr(p, &azKeys, &nKeys, ".*", 2);
          exprListAppend(p, e->pList, 0);
        }else{
          Tok nm = next(p);
          CypherExpr *pe = newExpr(p, CYPH_EXPR_PROP);
          if( !isName(nm) ){ cypherParseError(p, "expected a property name after '.'"); break; }
          if( pe ){ pe->pLeft = pBase; pe->zStr = cypherStrDup(p, nm.t.z, nm.t.n); }
          appendStr(p, &azKeys, &nKeys, nm.t.z, nm.t.n);
          exprListAppend(p, e->pList, pe);
        }
      }else if( isName(k) && peek(p).e==CYPH_TK_COLON ){
        next(p);
        appendStr(p, &azKeys, &nKeys, k.t.z, k.t.n);
        exprListAppend(p, e->pList, parseExpr(p));
      }else if( k.e==CYPH_TK_ID ){
        CypherExpr *pv = newExpr(p, CYPH_EXPR_VAR);
        if( pv ) pv->zStr = cypherStrDup(p, k.t.z, k.t.n);
        appendStr(p, &azKeys, &nKeys, k.t.z, k.t.n);
        exprListAppend(p, e->pList, pv);
      }else{
        cypherParseError(p, "unexpected '%.*s' in a map projection", k.t.n, k.t.z);
        break;
      }
      if( !accept(p, CYPH_TK_COMMA) ) break;
    }
  }
  expect(p, CYPH_TK_RC, "'}'");
  e->azKeys = azKeys;
  return e;
}

/* Does e call an aggregating function, built in or user-defined (which
** the function-call parser marks with iVal 1)? An aggregating RETURN
** changes how many rows a subquery yields, so the subquery cannot be
** compiled as a pattern comprehension; other functions can. */
static int exprHasAgg(CypherExpr *e){
  int i;
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_FUNC && (cypherIsAggName(e->zStr) || e->iVal==1) ) return 1;
  if( exprHasAgg(e->pLeft) || exprHasAgg(e->pRight) ) return 1;
  for(i=0; e->pList && i<e->pList->nExpr; i++){
    if( exprHasAgg(e->pList->apExpr[i]) ) return 1;
  }
  return 0;
}

static int clauseHasWriteOrMand(CypherClause *c){
  for(; c; c=c->pNext){
    switch( c->eClause ){
      case CYPH_CLAUSE_CREATE: case CYPH_CLAUSE_MERGE:
      case CYPH_CLAUSE_SET: case CYPH_CLAUSE_REMOVE:
      case CYPH_CLAUSE_DELETE: case CYPH_CLAUSE_DETACH_DELETE:
      case CYPH_CLAUSE_FOREACH: case CYPH_CLAUSE_MANDATORY_MATCH:
        return 1;
    }
    if( c->pSub && clauseHasWriteOrMand(c->pSub) ) return 1;
  }
  return 0;
}

/* EXISTS { ... }, COUNT { ... } (iKind 1, 2) over a pattern with an optional
** WHERE, or a read subquery (simple MATCH* [RETURN] uses the PATCOMP fast
** path; general read queries with WITH, UNWIND, OPTIONAL MATCH, UNION,
** ORDER BY/SKIP/LIMIT or RETURN aggregation are stored in e->pSub). */
static CypherExpr *parseSubqueryExpr(CypherParse *p, int iKind){
  static const char *const azKind[] = {"", "EXISTS", "COUNT", "COLLECT"};
  CypherExpr *e = newExpr(p, CYPH_EXPR_PATCOMP);
  CypherExprList *pPats = 0;
  if( e==0 ) return 0;
  e->iOp = iKind;
  next(p);       /* { */
  if( peek(p).e==CYPH_TK_LP && iKind!=3 ){
    e->pPattern = parsePattern(p);
    if( accept(p, CYPH_KW_WHERE) ) e->pRight = parseExpr(p);
    e->pRight = patternWhere(p, e->pPattern, e->pRight);
  }else{
    CypherClause *c = parseClauseList(p, CYPH_TK_RC), *x;
    CypherExpr *pWhere = 0;
    int bSimple = 1;
    if( p->rc==0 && clauseHasWriteOrMand(c) ){
      cypherParseError(p, "InvalidClauseComposition: %s { } cannot contain update clauses", azKind[iKind]);
      return e;
    }
    for(x=c; x && p->rc==0; x=x->pNext){
      if( x->eClause==CYPH_CLAUSE_RETURN && x->pNext==0 ){
        CypherProjList *pj = x->pProj;
        int k;
        if( pj->pOrderBy || pj->pSkip || pj->pLimit || (iKind!=3 && pj->bDistinct) ){
          bSimple = 0;
        }else if( iKind==3 && (pj->bStar || pj->nItem!=1) ){
          bSimple = 0;
        }
        for(k=0; bSimple && k<pj->nItem; k++){
          if( exprHasAgg(pj->apItem[k]->pExpr) ) bSimple = 0;
        }
        continue;
      }
      if( x->eClause!=CYPH_CLAUSE_MATCH ){
        bSimple = 0;
        break;
      }
    }
    if( bSimple && p->rc==0 ){
      for(x=c; x && p->rc==0; x=x->pNext){
        int i;
        if( x->eClause==CYPH_CLAUSE_RETURN && x->pNext==0 ){
          CypherProjList *pj = x->pProj;
          if( iKind!=3 ) break;     /* EXISTS and COUNT ignore what is returned */
          e->pLeft = pj->apItem[0]->pExpr;
          e->iVal = pj->bDistinct;
          break;
        }
        for(i=0; i<x->nPattern; i++){
          CypherExpr *pp = newExpr(p, CYPH_EXPR_PATTERN);
          if( pp==0 ) return e;
          pp->pPattern = x->apPattern[i];
          if( pPats==0 ) pPats = newExprList(p);
          exprListAppend(p, pPats, pp);
        }
        if( x->pWhere ){
          if( pWhere ){
            CypherExpr *a = newExpr(p, CYPH_EXPR_AND);
            if( a ){ a->pLeft = pWhere; a->pRight = x->pWhere; }
            pWhere = a;
          }else{
            pWhere = x->pWhere;
          }
        }
      }
      e->pList = pPats;
      e->pRight = pWhere;
      if( iKind==3 && e->pLeft==0 && p->rc==0 ){
        cypherParseError(p, "COLLECT { } must end with RETURN");
      }
    }else if( p->rc==0 ){
      e->pSub = c;
    }
  }
  expect(p, CYPH_TK_RC, "'}'");
  return e;
}

/* ---- label expressions: A|B, A&B, A:B, !A, (A|B), % ---- */

static CypherExpr *labelAtom(CypherParse *p, int bExpr){
  Tok t = peek(p);
  CypherExpr *e;
  if( t.e==CYPH_TK_BANG ){
    next(p);
    e = newExpr(p, CYPH_EXPR_NOT);
    if( parseEnter(p) && e ) e->pLeft = labelAtom(p, bExpr);
    p->nDepth--;
    return e;
  }
  if( t.e==CYPH_TK_LP ){
    next(p);
    e = parseEnter(p) ? parseLabelOr(p, 0) : 0;
    p->nDepth--;
    expect(p, CYPH_TK_RP, "')'");
    return e;
  }
  if( t.e==CYPH_TK_PERCENT ){
    next(p);
    return newExpr(p, CYPH_EXPR_STAR);
  }
  if( !isName(t) ){
    cypherParseError(p, "expected label after ':' at line %d col %d", t.t.iLine, t.t.iCol);
    return 0;
  }
  next(p);
  e = newExpr(p, CYPH_EXPR_LABEL_TEST);
  if( e ) e->zStr = cypherStrDup(p, t.t.z, t.t.n);
  return e;
}

static CypherExpr *labelAnd(CypherParse *p, int bExpr){
  CypherExpr *l = labelAtom(p, bExpr);
  while( l && p->rc==0 && (peek(p).e==CYPH_TK_AMP || peek(p).e==CYPH_TK_COLON) ){
    CypherExpr *e;
    if( peek(p).e==CYPH_TK_COLON ){
      /* n:A:B, but not the "::" of a type predicate */
      ParseMark m = markPos(p);
      next(p);
      if( peek(p).e==CYPH_TK_COLON ){ rewindPos(p, m); break; }
    }else{
      next(p);
    }
    e = newExpr(p, CYPH_EXPR_AND);
    if( e ){ e->pLeft = l; e->pRight = labelAtom(p, bExpr); }
    l = e;
  }
  return l;
}

/* In an expression, '|' after a label may instead end the predicate of a
** list comprehension: [x IN list WHERE x:A | x.name]. Read it as a label
** disjunction only if a label follows that is not used as a value. */
static int labelPipeFollows(CypherParse *p){
  ParseMark m = markPos(p);
  Tok t, u;
  int ok = 0;
  next(p);                      /* | */
  t = next(p);
  if( t.e==CYPH_TK_COLON || t.e==CYPH_TK_BANG || t.e==CYPH_TK_PERCENT ){
    ok = 1;
  }else if( isName(t) ){
    u = peek(p);
    ok = u.e==CYPH_TK_RP || u.e==CYPH_TK_COMMA || u.e==CYPH_TK_PIPE || u.e==CYPH_TK_AMP
      || u.e==CYPH_TK_EOF || u.e==CYPH_TK_SEMI || u.e==CYPH_TK_RC || u.e>=100;
  }
  rewindPos(p, m);
  return ok;
}

static CypherExpr *parseLabelOr(CypherParse *p, int bExpr){
  CypherExpr *l = labelAnd(p, bExpr);
  while( l && p->rc==0 && peek(p).e==CYPH_TK_PIPE && (!bExpr || labelPipeFollows(p)) ){
    CypherExpr *e;
    next(p);
    accept(p, CYPH_TK_COLON);   /* :A|:B */
    e = newExpr(p, CYPH_EXPR_OR);
    if( e ){ e->pLeft = l; e->pRight = labelAnd(p, bExpr); }
    l = e;
  }
  return l;
}

/* If the label expression e is a conjunction of labels, store them in the
** node pattern's label list (which can use the label index). A tree deeper
** than CYPHER_MAX_EXPR_DEPTH (A&B&...) is left as an expression, which
** checkDepth() rejects. */
static int labelConjunction(CypherParse *p, CypherExpr *e, CypherNodePat *n, int iDepth){
  if( e==0 ) return 1;
  if( iDepth>CYPHER_MAX_EXPR_DEPTH ) return 0;
  if( e->eOp==CYPH_EXPR_LABEL_TEST && e->zStr ){
    appendStr(p, &n->azLabels, &n->nLabel, e->zStr, (int)strlen(e->zStr));
    return 1;
  }
  if( e->eOp==CYPH_EXPR_AND ){
    int nLabel = n->nLabel;
    if( labelConjunction(p, e->pLeft, n, iDepth+1)
     && labelConjunction(p, e->pRight, n, iDepth+1) ) return 1;
    n->nLabel = nLabel;
  }
  return 0;
}

/* ---- types: x IS :: INTEGER, IS :: LIST<STRING NOT NULL>, ... ---- */

/* Append the canonical name of one type (with "!" for NOT NULL) to pOut;
** a union is written with '|'. See cypher_istype() in cypher_values.c. */
static void parseTypeSpec(CypherParse *p, CypherStr *pOut);
static void parseTypeOne(CypherParse *p, CypherStr *pOut){
  static const struct { const char *zIn; const char *zOut; } aWord[] = {
    {"SIGNED INTEGER", "INTEGER"}, {"INTEGER", "INTEGER"}, {"INT", "INTEGER"},
    {"INTEGER64", "INTEGER"}, {"INTEGER32", "INTEGER"}, {"INTEGER16", "INTEGER"},
    {"INTEGER8", "INTEGER"}, {"INT64", "INTEGER"}, {"INT32", "INTEGER"},
    {"INT16", "INTEGER"}, {"INT8", "INTEGER"},
    {"FLOAT", "FLOAT"}, {"FLOAT64", "FLOAT"}, {"FLOAT32", "FLOAT"},
    {"STRING", "STRING"}, {"VARCHAR", "STRING"},
    {"BOOLEAN", "BOOLEAN"}, {"BOOL", "BOOLEAN"},
    {"DATE", "DATE"},
    {"LOCAL TIME", "LOCAL TIME"}, {"TIME WITHOUT TIME ZONE", "LOCAL TIME"},
    {"ZONED TIME", "ZONED TIME"}, {"TIME WITH TIME ZONE", "ZONED TIME"},
    {"LOCAL DATETIME", "LOCAL DATETIME"}, {"TIMESTAMP WITHOUT TIME ZONE", "LOCAL DATETIME"},
    {"ZONED DATETIME", "ZONED DATETIME"}, {"TIMESTAMP WITH TIME ZONE", "ZONED DATETIME"},
    {"DURATION", "DURATION"}, {"POINT", "POINT"},
    {"ANY NODE", "NODE"}, {"NODE", "NODE"}, {"ANY VERTEX", "NODE"}, {"VERTEX", "NODE"},
    {"ANY RELATIONSHIP", "RELATIONSHIP"}, {"RELATIONSHIP", "RELATIONSHIP"},
    {"ANY EDGE", "RELATIONSHIP"}, {"EDGE", "RELATIONSHIP"},
    {"ANY MAP", "MAP"}, {"MAP", "MAP"}, {"PATH", "PATH"}, {"PATHS", "PATH"},
    {"ANY PROPERTY VALUE", "PROPERTY VALUE"}, {"PROPERTY VALUE", "PROPERTY VALUE"},
    {"ANY VALUE", "ANY"}, {"NOTHING", "NOTHING"}, {"NULL", "NULL"},
  };
  Tok t = peek(p);
  int i;
  if( (isWord(t, "LIST") || isWord(t, "ARRAY") || isWord(t, "ANY")) ){
    ParseMark m = markPos(p);
    int bAny = isWord(t, "ANY");
    next(p);
    if( accept(p, CYPH_TK_LT) ){
      if( !bAny ) cypherStrAppend(pOut, "LIST<", 5);
      if( parseEnter(p) ) parseTypeSpec(p, pOut);
      p->nDepth--;
      if( !accept(p, CYPH_TK_GT) ){
        cypherParseError(p, "expected '>' in type at line %d col %d",
                         peek(p).t.iLine, peek(p).t.iCol);
        return;
      }
      if( !bAny ) cypherStrAppend(pOut, ">", 1);
      goto notnull;
    }
    rewindPos(p, m);
  }
  for(i=0; i<(int)(sizeof(aWord)/sizeof(aWord[0])); i++){
    /* match the words of aWord[i].zIn one token at a time */
    ParseMark m = markPos(p);
    const char *z = aWord[i].zIn;
    int ok = 1;
    while( *z ){
      int n = 0;
      Tok w;
      while( z[n] && z[n]!=' ' ) n++;
      w = next(p);
      if( w.t.n!=n || sqlite3_strnicmp(w.t.z, z, n)!=0 ){ ok = 0; break; }
      z += n;
      while( *z==' ' ) z++;
    }
    if( ok ){
      cypherStrAppend(pOut, aWord[i].zOut, -1);
      goto notnull;
    }
    rewindPos(p, m);
  }
  if( isWord(t, "ANY") ){
    next(p);
    cypherStrAppend(pOut, "ANY", 3);
    goto notnull;
  }
  cypherParseError(p, "expected a type at line %d col %d", t.t.iLine, t.t.iCol);
  return;
notnull:
  if( peek(p).e==CYPH_KW_NOT ){
    ParseMark m = markPos(p);
    next(p);
    if( accept(p, CYPH_KW_NULL) ){
      cypherStrAppend(pOut, "!", 1);
    }else{
      rewindPos(p, m);
    }
  }
}

static void parseTypeSpec(CypherParse *p, CypherStr *pOut){
  parseTypeOne(p, pOut);
  while( p->rc==0 && peek(p).e==CYPH_TK_PIPE ){
    next(p);
    cypherStrAppend(pOut, "|", 1);
    parseTypeOne(p, pOut);
  }
}

static CypherExpr *parsePostfix(CypherParse *p){
  CypherExpr *e = parseAtom(p);
  if( e && e->eOp==CYPH_EXPR_VAR && peek(p).e==CYPH_TK_LC ){
    if( sqlite3_stricmp(e->zStr, "exists")==0 ){
      e = parseSubqueryExpr(p, 1);
    }else if( sqlite3_stricmp(e->zStr, "count")==0 ){
      e = parseSubqueryExpr(p, 2);
    }else if( sqlite3_stricmp(e->zStr, "collect")==0 ){
      e = parseSubqueryExpr(p, 3);
    }else{
      e = parseMapProjection(p, e);
    }
  }
  for(;;){
    Tok r = peek(p);
    if( r.e == CYPH_TK_LB ){
      /* list[index] or list[from..to] */
      next(p);
      CypherExpr *pFrom = 0, *pTo = 0;
      int bSlice = 0;
      if( peek(p).e != CYPH_TK_DOTDOT ) pFrom = parseExpr(p);
      if( accept(p, CYPH_TK_DOTDOT) ){
        bSlice = 1;
        if( peek(p).e != CYPH_TK_RB ) pTo = parseExpr(p);
      }
      expect(p, CYPH_TK_RB, "']'");
      CypherExpr *ie = newExpr(p, bSlice ? CYPH_EXPR_SLICE : CYPH_EXPR_INDEX);
      if( ie ){
        ie->pLeft = e;
        if( bSlice ){
          ie->pList = newExprList(p);
          exprListAppend(p, ie->pList, pFrom);
          exprListAppend(p, ie->pList, pTo);
        }else{
          ie->pRight = pFrom;
        }
      }
      e = ie;
    } else if( r.e == CYPH_TK_DOT ){
      next(p);
      Tok k = next(p);
      if( !isName(k) ){
        cypherParseError(p, "expected property name after '.'");
        return e;
      }
      CypherExpr *pe = newExpr(p, CYPH_EXPR_PROP);
      if( pe ){
        pe->pLeft = e;
        pe->zStr = cypherStrDup(p, k.t.z, k.t.n);
      }
      e = pe;
    } else if( r.e == CYPH_TK_COLON ){
      /* label test e:Label, e:A:B, or a label expression e:A|B */
      {
        ParseMark m = markPos(p);
        int bType;
        next(p);
        bType = peek(p).e==CYPH_TK_COLON;
        rewindPos(p, m);
        if( bType ) break;
      }
      CypherExpr *pTree, *le;
      next(p);
      pTree = parseLabelOr(p, 1);
      if( pTree==0 ) return e;
      if( pTree->eOp==CYPH_EXPR_LABEL_TEST ){
        le = pTree;
        le->pLeft = e;
      }else{
        le = newExpr(p, CYPH_EXPR_LABEL_TEST);
        if( le ){ le->pLeft = e; le->pRight = pTree; }
      }
      e = le;
    } else {
      break;
    }
  }
  return e;
}

static CypherExpr *parseUnary(CypherParse *p){
  Tok r = peek(p);
  if( r.e == CYPH_TK_DASH ){
    next(p);
    if( peek(p).e==CYPH_TK_INT ){
      ParseMark m = markPos(p);
      Tok number = next(p);
      int op = peek(p).e;
      /* Postfix operators bind before the unary minus. */
      if( op!=CYPH_TK_LB && op!=CYPH_TK_DOT && op!=CYPH_TK_COLON ){
        return integerLiteral(p, number, 1);
      }
      rewindPos(p, m);
    }
    CypherExpr *e = newExpr(p, CYPH_EXPR_UNARYOP);
    if( parseEnter(p) && e ){
      e->iOp = '-';
      e->pLeft = parseUnary(p);
    }
    p->nDepth--;
    return e;
  }
  if( r.e == CYPH_TK_PLUS ){
    CypherExpr *e = 0;
    next(p);
    if( parseEnter(p) ) e = parseUnary(p);
    p->nDepth--;
    return e;
  }
  return parsePostfix(p);
}

static CypherExpr *parsePow(CypherParse *p){
  CypherExpr *l = parseUnary(p);
  while( peek(p).e == CYPH_TK_CARET ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_POW);
    if( e ){ e->pLeft = l; e->pRight = parseUnary(p); }
    l = e;
  }
  return l;
}

static CypherExpr *parseMul(CypherParse *p){
  CypherExpr *l = parsePow(p);
  for(;;){
    Tok r = peek(p);
    int op = 0;
    if( r.e == CYPH_TK_STAR ) op = '*';
    else if( r.e == CYPH_TK_SLASH ) op = '/';
    else if( r.e == CYPH_TK_PERCENT ) op = '%';
    else break;
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_BINOP);
    if( e ){ e->iOp = op; e->pLeft = l; e->pRight = parsePow(p); }
    l = e;
  }
  return l;
}

static CypherExpr *parseAdd(CypherParse *p){
  CypherExpr *l = parseMul(p);
  for(;;){
    Tok r = peek(p);
    int op = 0;
    if( r.e == CYPH_TK_PLUS || r.e == CYPH_TK_CONCAT ) op = '+';
    else if( r.e == CYPH_TK_DASH ) op = '-';
    else break;
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_BINOP);
    if( e ){ e->iOp = op; e->pLeft = l; e->pRight = parseMul(p); }
    l = e;
  }
  return l;
}

/* String, list and null predicates, which bind tighter than comparisons:
** a IS NULL, a STARTS WITH b, a ENDS WITH b, a CONTAINS b, a =~ b, a IN b. */
static CypherExpr *parsePredicate(CypherParse *p){
  CypherExpr *l = parseAdd(p);
  for(;;){
    Tok r = peek(p);
    CypherExpr *e = 0;
    if( r.e == CYPH_KW_STARTS || r.e == CYPH_KW_ENDS ){
      next(p);
      if( !expect(p, CYPH_KW_WITH, "WITH") ) return l;
      e = newExpr(p, r.e==CYPH_KW_STARTS ? CYPH_EXPR_STARTS : CYPH_EXPR_ENDS);
      if( e ){ e->pLeft = l; e->pRight = parseAdd(p); }
    }else if( r.e == CYPH_KW_CONTAINS || r.e == CYPH_TK_REGEX || r.e == CYPH_KW_IN ){
      next(p);
      e = newExpr(p, r.e==CYPH_KW_CONTAINS ? CYPH_EXPR_CONTAINS
                   : r.e==CYPH_TK_REGEX ? CYPH_EXPR_REGEX : CYPH_EXPR_IN);
      if( e ){ e->pLeft = l; e->pRight = parseAdd(p); }
    }else if( r.e == CYPH_KW_IS ){
      int notted;
      next(p);
      notted = accept(p, CYPH_KW_NOT);
      if( peek(p).e==CYPH_TK_COLON || isWord(peek(p), "TYPED") ){
        /* x IS [NOT] :: TYPE, x IS [NOT] TYPED TYPE */
        CypherStr spec;
        CypherExpr *pSpec;
        if( next(p).e==CYPH_TK_COLON && !expect(p, CYPH_TK_COLON, "'::'") ) return l;
        cypherStrInit(&spec);
        parseTypeSpec(p, &spec);
        e = newExpr(p, CYPH_EXPR_FUNC);
        pSpec = newExpr(p, CYPH_EXPR_STRING);
        if( e && pSpec ){
          pSpec->zStr = cypherStrDup(p, spec.z ? spec.z : "", spec.n);
          e->zStr = cypherStrDup(p, "cypher_istype", -1);
          e->pList = newExprList(p);
          exprListAppend(p, e->pList, l);
          exprListAppend(p, e->pList, pSpec);
        }
        cypherStrFree(&spec);
        if( notted && e ){
          CypherExpr *ne = newExpr(p, CYPH_EXPR_NOT);
          if( ne ) ne->pLeft = e;
          e = ne;
        }
        l = e;
        continue;
      }
      if( isWord(peek(p), "LABELED") ){
        CypherExpr *pTree;
        next(p);
        pTree = parseLabelOr(p, 1);
        if( pTree==0 ) return l;
        e = newExpr(p, CYPH_EXPR_LABEL_TEST);
        if( e ){ e->pLeft = l; e->pRight = pTree; }
        if( notted && e ){
          CypherExpr *ne = newExpr(p, CYPH_EXPR_NOT);
          if( ne ) ne->pLeft = e;
          e = ne;
        }
        l = e;
        continue;
      }
      if( !expect(p, CYPH_KW_NULL, "NULL") ) return l;
      e = newExpr(p, notted ? CYPH_EXPR_IS_NOT_NULL : CYPH_EXPR_IS_NULL);
      if( e ) e->pLeft = l;
    }else{
      return l;
    }
    l = e;
  }
}

static int comparisonOp(int e){
  switch( e ){
    case CYPH_TK_EQ: return '=';
    case CYPH_TK_NE: return 1;   /* '<>' / '!=' */
    case CYPH_TK_LT: return '<';
    case CYPH_TK_LE: return 2;
    case CYPH_TK_GT: return '>';
    case CYPH_TK_GE: return 3;
  }
  return 0;
}

/* Join the operands a[0..n) of a run of one associative operator (AND,
** OR or XOR) into a tree, keeping them in order. Up to 16 operands make a
** left-deep chain as written; longer runs, such as the OR lists that
** query builders write, are split in halves so that the tree is about
** log2(n) deep rather than n. AND, OR and XOR are associative in
** three-valued logic, so the result is the same. Which operands SQLite
** evaluates can change for a long run, since it may evaluate a cheaper
** right side first; that only matters when an operand raises an error,
** and openCypher does not define the order. */
static CypherExpr *joinTerms(CypherParse *p, int eOp, CypherExpr **a, int n){
  CypherExpr *l;
  int i;
  if( n<=0 ) return 0;
  if( n>16 ){
    CypherExpr *e = newExpr(p, eOp);
    if( e ){
      e->pLeft = joinTerms(p, eOp, a, n/2);
      e->pRight = joinTerms(p, eOp, a+n/2, n-n/2);
    }
    return e;
  }
  l = a[0];
  for(i=1; i<n; i++){
    CypherExpr *e = newExpr(p, eOp);
    if( e ){ e->pLeft = l; e->pRight = a[i]; }
    l = e;
  }
  return l;
}

/* a < b <= c means a < b AND b <= c. */
static CypherExpr *parseComparison(CypherParse *p){
  CypherExpr *pPrev = parsePredicate(p);
  CypherExprList *pList = 0;
  int op;
  while( (op = comparisonOp(peek(p).e))!=0 ){
    CypherExpr *r, *e;
    next(p);
    r = parsePredicate(p);
    e = newExpr(p, CYPH_EXPR_BINOP);
    if( e==0 ) break;
    e->iOp = op;
    e->pLeft = pPrev;
    e->pRight = r;
    if( pList==0 && (pList = newExprList(p))==0 ) return e;
    exprListAppend(p, pList, e);
    pPrev = r;
  }
  if( pList==0 ) return pPrev;
  return joinTerms(p, CYPH_EXPR_AND, pList->apExpr, pList->nExpr);
}

static CypherExpr *parseNot(CypherParse *p){
  if( peek(p).e == CYPH_KW_NOT ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_NOT);
    if( parseEnter(p) && e ) e->pLeft = parseNot(p);
    p->nDepth--;
    return e;
  }
  return parseComparison(p);
}

/* x op y op ...: a run of the operator token eTok (AND, XOR, OR) between
** operands read with xOperand, joined into a tree of eOp nodes. */
static CypherExpr *parseRun(CypherParse *p, int eTok, int eOp,
                            CypherExpr *(*xOperand)(CypherParse*)){
  CypherExpr *l = xOperand(p);
  CypherExprList *pList;
  if( peek(p).e!=eTok ) return l;
  pList = newExprList(p);
  if( pList==0 ) return l;
  exprListAppend(p, pList, l);
  while( peek(p).e==eTok ){
    next(p);
    exprListAppend(p, pList, xOperand(p));
  }
  return joinTerms(p, eOp, pList->apExpr, pList->nExpr);
}

static CypherExpr *parseAnd(CypherParse *p){
  return parseRun(p, CYPH_KW_AND, CYPH_EXPR_AND, parseNot);
}

static CypherExpr *parseXor(CypherParse *p){
  return parseRun(p, CYPH_KW_XOR, CYPH_EXPR_XOR, parseAnd);
}

static CypherExpr *parseOr(CypherParse *p){
  return parseRun(p, CYPH_KW_OR, CYPH_EXPR_OR, parseXor);
}

static CypherExpr *parseExpr(CypherParse *p){
  CypherExpr *e = 0;
  if( parseEnter(p) ) e = parseOr(p);
  p->nDepth--;
  return e;
}

static CypherExprList *parseExprList(CypherParse *p){
  CypherExprList *pList = newExprList(p);
  if( pList==0 ) return 0;
  for(;;){
    CypherExpr *e = parseExpr(p);
    if( e==0 ) break;
    exprListAppend(p, pList, e);
    if( !accept(p, CYPH_TK_COMMA) ) break;
  }
  return pList;
}

/* ---- pattern parser ---- */

static CypherNodePat *parseNodePattern(CypherParse *p){
  if( !expect(p, CYPH_TK_LP, "'('") ) return 0;
  CypherNodePat *n = (CypherNodePat*)cypherAlloc(p, sizeof(CypherNodePat));
  if( n==0 ) return 0;
  Tok r = peek(p);
  if( isPatternVarKw(p, r) ){
    next(p);
    if( !nameOk(r) ){
      cypherParseError(p, "invalid variable '%.*s'", r.t.n, r.t.z);
      return 0;
    }
    n->zVar = cypherStrDup(p, r.t.z, r.t.n);
  }
  if( accept(p, CYPH_TK_COLON) ){
    CypherExpr *pTree = parseLabelOr(p, 0);
    if( pTree==0 ) return n;
    if( !labelConjunction(p, pTree, n, 1) ) n->pLabelExpr = pTree;
  }
  if( peek(p).e == CYPH_TK_LC || peek(p).e == CYPH_TK_PARAM ){
    n->pProps = parseAtom(p); /* map literal or $parameter */
  }
  if( accept(p, CYPH_KW_WHERE) ){
    n->pWhere = parseExpr(p);
  }
  expect(p, CYPH_TK_RP, "')'");
  return n;
}

static int isRelStart(int e){
  return e==CYPH_TK_DASH || e==CYPH_TK_ARROW_L;
}

static CypherRelPat *parseRelPattern(CypherParse *p){
  Tok r = next(p);
  int leftArrow = 0, rightArrow = 0;
  if( r.e == CYPH_TK_ARROW_L ){
    leftArrow = 1;       /* '<-' consumed; expect detail then '-' or '->' */
  } else if( r.e == CYPH_TK_DASH ){
    /* '-' consumed; expect detail then '-' or '->' */
  } else {
    cypherParseError(p, "expected relationship pattern");
    return 0;
  }

  CypherRelPat *rel = (CypherRelPat*)cypherAlloc(p, sizeof(CypherRelPat));
  if( rel==0 ) return 0;
  rel->iMax = -1;

  if( peek(p).e == CYPH_TK_LB ){
    next(p);
    /* optional variable */
    if( isPatternVarKw(p, peek(p)) ){
      Tok v = next(p);
      if( !nameOk(v) ){
        cypherParseError(p, "invalid relationship variable '%.*s'", v.t.n, v.t.z);
      } else {
        rel->zVar = cypherStrDup(p, v.t.z, v.t.n);
      }
    }
    /* optional types: :T1 | :T2 ... or :T1 | T2 */
    if( accept(p, CYPH_TK_COLON) ){
      for(;;){
        Tok tt = next(p);
        if( !isName(tt) ){
          cypherParseError(p, "expected relationship type after ':'");
          break;
        }
        appendStr(p, &rel->azTypes, &rel->nType, tt.t.z, tt.t.n);
        if( !accept(p, CYPH_TK_PIPE) ) break;
        accept(p, CYPH_TK_COLON);
      }
    }
    /* optional variable length *min..max */
    if( accept(p, CYPH_TK_STAR) ){
      rel->bVarLen = 1;
      rel->iMin = 1;
      rel->iMax = -1;
      Tok t1 = peek(p);
      if( t1.e == CYPH_TK_INT ){
        next(p);
        char buf[32]; int n = t1.t.n<31?t1.t.n:31;
        memcpy(buf,t1.t.z,n); buf[n]=0;
        rel->iMin = atoi(buf);
        rel->iMax = rel->iMin;
      }
      if( accept(p, CYPH_TK_DOTDOT) ){
        rel->iMax = -1;
        Tok t2 = peek(p);
        if( t2.e == CYPH_TK_INT ){
          next(p);
          char buf[32]; int n = t2.t.n<31?t2.t.n:31;
          memcpy(buf,t2.t.z,n); buf[n]=0;
          rel->iMax = atoi(buf);
        }
        if( t1.e != CYPH_TK_INT ) rel->iMin = 1;
      }
    }
    /* optional property map */
    if( peek(p).e == CYPH_TK_LC || peek(p).e == CYPH_TK_PARAM ){
      rel->pProps = parseAtom(p);
    }
    if( accept(p, CYPH_KW_WHERE) ){
      rel->pWhere = parseExpr(p);
    }
    expect(p, CYPH_TK_RB, "']'");
  }

  /* closing side: '-' or '->' */
  Tok t = next(p);
  if( t.e == CYPH_TK_DASH ){
    rel->eDir = leftArrow ? -1 : 0;
  } else if( t.e == CYPH_TK_ARROW_R ){
    /* <--> means either direction, like -- */
    rel->eDir = leftArrow ? 0 : 1;
    (void)rightArrow;
  } else {
    cypherParseError(p, "expected '-' or '->' to close relationship at line %d col %d",
                     t.t.iLine, t.t.iCol);
  }
  return rel;
}

static CypherPattern *parsePattern(CypherParse *p){
  CypherPattern *pat = (CypherPattern*)cypherAlloc(p, sizeof(CypherPattern));
  if( pat==0 ) return 0;
  if( peek(p).e == CYPH_TK_ID ){
    Tok v = peek(p);
    if( !(v.t.n==12 && sqlite3_strnicmp(v.t.z, "shortestPath", 12)==0)
     && !(v.t.n==16 && sqlite3_strnicmp(v.t.z, "allShortestPaths", 16)==0) ){
      /* p = (a)-->(b) */
      next(p);
      if( !expect(p, CYPH_TK_EQ, "'(' or '='") ) return pat;
      pat->zPathVar = cypherStrDup(p, v.t.z, v.t.n);
    }
  }
  if( peek(p).e == CYPH_TK_ID ){
    /* shortestPath((a)-[*]-(b)), allShortestPaths(...) */
    Tok f = next(p);
    CypherPattern *inner;
    if( !(f.t.n==12 && sqlite3_strnicmp(f.t.z, "shortestPath", 12)==0)
     && !(f.t.n==16 && sqlite3_strnicmp(f.t.z, "allShortestPaths", 16)==0) ){
      cypherParseError(p, "expected a pattern at line %d col %d", f.t.iLine, f.t.iCol);
      return pat;
    }
    if( !expect(p, CYPH_TK_LP, "'('") ) return pat;
    inner = parseEnter(p) ? parsePattern(p) : 0;
    p->nDepth--;
    expect(p, CYPH_TK_RP, "')'");
    if( inner ){
      inner->zPathVar = pat->zPathVar;
      inner->eShortest = f.t.n==12 ? 1 : 2;
    }
    return inner;
  }
  CypherNodePat *first = parseNodePattern(p);
  if( first==0 ) return pat;
  /* Allocate growing arrays. */
  int nAlloc = 4;
  pat->apNode = (CypherNodePat**)cypherAlloc(p, sizeof(void*) * nAlloc);
  pat->apRel  = (CypherRelPat**)cypherAlloc(p, sizeof(void*) * (nAlloc-1));
  pat->apNode[0] = first;
  pat->nNode = 1;
  while( isRelStart(peek(p).e) ){
    if( pat->nNode+1 > nAlloc ){
      int newAlloc = nAlloc*2;
      CypherNodePat **n2 = (CypherNodePat**)cypherAlloc(p, sizeof(void*) * newAlloc);
      CypherRelPat **r2 = (CypherRelPat**)cypherAlloc(p, sizeof(void*) * (newAlloc-1));
      memcpy(n2, pat->apNode, sizeof(void*) * pat->nNode);
      memcpy(r2, pat->apRel,  sizeof(void*) * (pat->nNode-1));
      pat->apNode = n2; pat->apRel = r2;
      nAlloc = newAlloc;
    }
    CypherRelPat *rel = parseRelPattern(p);
    if( rel && !rel->bVarLen && (peek(p).e==CYPH_TK_LC || peek(p).e==CYPH_TK_PLUS
                                 || peek(p).e==CYPH_TK_STAR) ){
      /* a quantified relationship: -[r]->{2,4}, -->+, -->* */
      Tok q = next(p);
      rel->bVarLen = 1;
      rel->iMin = q.e==CYPH_TK_STAR ? 0 : 1;
      rel->iMax = -1;
      if( q.e==CYPH_TK_LC ){
        Tok a = peek(p);
        rel->iMin = 0;
        if( a.e==CYPH_TK_INT ){ next(p); rel->iMin = atoi(cypherStrDup(p, a.t.z, a.t.n)); }
        if( accept(p, CYPH_TK_COMMA) ){
          Tok b = peek(p);
          if( b.e==CYPH_TK_INT ){ next(p); rel->iMax = atoi(cypherStrDup(p, b.t.z, b.t.n)); }
        }else{
          rel->iMax = rel->iMin;
        }
        expect(p, CYPH_TK_RC, "'}'");
      }
    }
    CypherNodePat *node = parseNodePattern(p);
    if( rel==0 || node==0 ) break;
    pat->apRel[pat->nNode-1] = rel;
    pat->apNode[pat->nNode] = node;
    pat->nNode++;
  }
  return pat;
}

/* ---- projection / order / skip / limit ---- */

static CypherProjList *parseProjList(CypherParse *p, int bAllowWhere){
  CypherProjList *pj = (CypherProjList*)cypherAlloc(p, sizeof(CypherProjList));
  if( pj==0 ) return 0;
  if( accept(p, CYPH_KW_DISTINCT) ) pj->bDistinct = 1;
  if( accept(p, CYPH_TK_STAR) ){
    pj->bStar = 1;
    if( !accept(p, CYPH_TK_COMMA) ) goto modifiers;
  }
  for(;;){
    Tok s0 = peek(p);
    const char *zStart = s0.t.z - (s0.t.bQuoted ? 1 : 0);   /* keep a `quote` */
    CypherExpr *e = parseExpr(p);
    if( e==0 ) break;
    CypherProj *item = (CypherProj*)cypherAlloc(p, sizeof(CypherProj));
    if( item==0 ) break;
    item->pExpr = e;
    if( p->zPrevEnd > zStart ){
      item->zText = cypherStrDup(p, zStart, (int)(p->zPrevEnd - zStart));
    }
    if( accept(p, CYPH_KW_AS) ){
      Tok a = next(p);
      if( !isName(a) ){
        cypherParseError(p, "expected alias after AS");
        break;
      }
      item->zAlias = cypherStrDup(p, a.t.z, a.t.n);
    }
    /* grow apItem */
    if( pj->nItem+1 > pj->nAlloc ){
      int n = pj->nAlloc ? pj->nAlloc*2 : 4;
      CypherProj **a = (CypherProj**)cypherAlloc(p, sizeof(void*) * n);
      if( pj->apItem ) memcpy(a, pj->apItem, sizeof(void*) * pj->nItem);
      pj->apItem = a;
      pj->nAlloc = n;
    }
    pj->apItem[pj->nItem++] = item;
    if( !accept(p, CYPH_TK_COMMA) ) break;
  }
modifiers:
  /* WITH supports a trailing WHERE; RETURN does not. */
  if( bAllowWhere && peek(p).e == CYPH_KW_WHERE ){
    next(p);
    pj->pWhere = parseExpr(p);
  }
  /* ORDER BY ... */
  if( peek(p).e == CYPH_KW_ORDER ){
    next(p);
    if( !expect(p, CYPH_KW_BY, "BY") ) return pj;
    pj->pOrderBy = newExprList(p);
    int nDirAlloc = 0;
    for(;;){
      CypherExpr *e = parseExpr(p);
      if( e==0 ) break;
      exprListAppend(p, pj->pOrderBy, e);
      int dir = 1;
      if( accept(p, CYPH_KW_DESC) || accept(p, CYPH_KW_DESCENDING) ) dir = -1;
      else if( !accept(p, CYPH_KW_ASC) ) accept(p, CYPH_KW_ASCENDING);
      if( pj->pOrderBy->nExpr > nDirAlloc ){
        int n = nDirAlloc ? nDirAlloc*2 : 4;
        int *a = (int*)cypherAlloc(p, sizeof(int) * n);
        if( pj->aOrderDir ) memcpy(a, pj->aOrderDir, sizeof(int) * (pj->pOrderBy->nExpr-1));
        pj->aOrderDir = a;
        nDirAlloc = n;
      }
      pj->aOrderDir[pj->pOrderBy->nExpr-1] = dir;
      if( !accept(p, CYPH_TK_COMMA) ) break;
    }
  }
  if( accept(p, CYPH_KW_SKIP) || acceptWord(p, "OFFSET") ){
    pj->pSkip = parseExpr(p);
  }
  if( accept(p, CYPH_KW_LIMIT) ){
    pj->pLimit = parseExpr(p);
  }
  /* openCypher puts WITH's WHERE after ORDER BY/SKIP/LIMIT. */
  if( bAllowWhere && pj->pWhere==0 && accept(p, CYPH_KW_WHERE) ){
    pj->pWhere = parseExpr(p);
  }
  return pj;
}

/* ---- clauses ---- */

/* AND of two conditions, either of which may be NULL. */
static CypherExpr *andExpr(CypherParse *p, CypherExpr *a, CypherExpr *b){
  CypherExpr *e;
  if( a==0 ) return b;
  if( b==0 ) return a;
  e = newExpr(p, CYPH_EXPR_AND);
  if( e ){ e->pLeft = a; e->pRight = b; }
  return e;
}

/* Move the WHERE conditions written inside the node and relationship
** patterns of pat, as in (n:Person WHERE n.age > 30), to pWhere. */
static CypherExpr *patternWhere(CypherParse *p, CypherPattern *pat, CypherExpr *pWhere){
  int i;
  if( pat==0 ) return pWhere;
  for(i=0; i<pat->nNode; i++){
    if( pat->apNode[i] && pat->apNode[i]->pWhere ){
      pWhere = andExpr(p, pWhere, pat->apNode[i]->pWhere);
      pat->apNode[i]->pWhere = 0;
    }
    if( i<pat->nNode-1 && pat->apRel[i] && pat->apRel[i]->pWhere ){
      if( pat->apRel[i]->bVarLen ){
        cypherParseError(p, "WHERE is not allowed inside a variable-length relationship");
        return pWhere;
      }
      pWhere = andExpr(p, pWhere, pat->apRel[i]->pWhere);
      pat->apRel[i]->pWhere = 0;
    }
  }
  return pWhere;
}

/* CREATE and MERGE patterns take plain labels and no WHERE. */
static void noPatternExtras(CypherParse *p, CypherPattern *pat, const char *zClause){
  int i;
  if( pat==0 ) return;
  for(i=0; i<pat->nNode; i++){
    if( pat->apNode[i] && (pat->apNode[i]->pWhere || pat->apNode[i]->pLabelExpr) ){
      cypherParseError(p, "%s cannot use %s in a node pattern", zClause,
                       pat->apNode[i]->pWhere ? "WHERE" : "a label expression");
      return;
    }
    if( i<pat->nNode-1 && pat->apRel[i] && pat->apRel[i]->pWhere ){
      cypherParseError(p, "%s cannot use WHERE in a relationship pattern", zClause);
      return;
    }
  }
}

/* Planner hints (USING INDEX n:L(p), USING SCAN n:L, USING JOIN ON n):
** accepted and ignored, since SQLite plans the query. */
static void skipHints(CypherParse *p){
  while( p->rc==0 && isWord(peek(p), "USING") ){
    int depth = 0;
    next(p);
    for(;;){
      Tok t = peek(p);
      if( t.e==CYPH_TK_EOF || t.e==CYPH_TK_SEMI || p->rc ) return;
      if( depth==0 && (isWord(t, "USING") || (t.e>=100 && t.e!=CYPH_KW_ON
                       && t.e!=CYPH_KW_ALL && t.e!=CYPH_KW_IN)) ) break;
      if( t.e==CYPH_TK_LP ) depth++;
      if( t.e==CYPH_TK_RP ){ if( depth==0 ) return; depth--; }
      next(p);
    }
  }
}

static void appendPatternList(CypherParse *p, CypherClause *c){
  int nAlloc = 4;
  c->apPattern = (CypherPattern**)cypherAlloc(p, sizeof(void*) * nAlloc);
  c->nPattern = 0;
  for(;;){
    if( c->nPattern+1 > nAlloc ){
      int newAlloc = nAlloc*2;
      CypherPattern **a = (CypherPattern**)cypherAlloc(p, sizeof(void*) * newAlloc);
      memcpy(a, c->apPattern, sizeof(void*) * c->nPattern);
      c->apPattern = a; nAlloc = newAlloc;
    }
    CypherPattern *pat = parsePattern(p);
    if( pat==0 ) break;
    c->apPattern[c->nPattern++] = pat;
    if( !accept(p, CYPH_TK_COMMA) ) break;
  }
}

static CypherClause *parseMatch(CypherParse *p, int bOptional){
  if( bOptional ){
    if( !expect(p, CYPH_KW_MATCH, "MATCH") ) return 0;
  }
  CypherClause *c = newClause(p, bOptional ? CYPH_CLAUSE_OPTIONAL_MATCH : CYPH_CLAUSE_MATCH);
  int i;
  if( c==0 ) return 0;
  appendPatternList(p, c);
  skipHints(p);
  if( accept(p, CYPH_KW_WHERE) ){
    c->pWhere = parseExpr(p);
  }
  for(i=0; i<c->nPattern; i++){
    c->pWhere = patternWhere(p, c->apPattern[i], c->pWhere);
  }
  return c;
}

static CypherClause *parseReturn(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_RETURN);
  if( c==0 ) return 0;
  c->pProj = parseProjList(p, 0);
  return c;
}
static CypherClause *parseWith(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_WITH);
  if( c==0 ) return 0;
  c->pProj = parseProjList(p, 1);
  return c;
}
static CypherClause *parseUnwind(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_UNWIND);
  if( c==0 ) return 0;
  c->pUnwindExpr = parseExpr(p);
  if( !expect(p, CYPH_KW_AS, "AS") ) return c;
  Tok a = next(p);
  if( !isName(a) ){
    cypherParseError(p, "expected alias after UNWIND ... AS");
    return c;
  }
  c->zUnwindAlias = cypherStrDup(p, a.t.z, a.t.n);
  return c;
}
/*
** LOAD CSV [WITH HEADERS] FROM url AS row [FIELDTERMINATOR 'c'], after
** LOAD. LOAD, CSV, HEADERS and FIELDTERMINATOR are not reserved words, so
** variables with these names keep working.
*/
static CypherClause *parseLoadCsv(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_LOAD_CSV);
  Tok a;
  if( c==0 ) return 0;
  c->cCsvDelim = ',';
  if( !acceptWord(p, "CSV") ){
    cypherParseError(p, "expected CSV after LOAD");
    return c;
  }
  if( accept(p, CYPH_KW_WITH) ){
    if( !acceptWord(p, "HEADERS") ){
      cypherParseError(p, "expected HEADERS after LOAD CSV WITH");
      return c;
    }
    c->bCsvHeaders = 1;
  }
  if( !acceptWord(p, "FROM") ){
    cypherParseError(p, "expected FROM after LOAD CSV");
    return c;
  }
  c->pUnwindExpr = parseExpr(p);
  if( !expect(p, CYPH_KW_AS, "AS") ) return c;
  a = next(p);
  if( !isName(a) ){
    cypherParseError(p, "expected a variable after LOAD CSV ... AS");
    return c;
  }
  c->zUnwindAlias = cypherStrDup(p, a.t.z, a.t.n);
  if( acceptWord(p, "FIELDTERMINATOR") ){
    CypherExpr *e = peek(p).e==CYPH_TK_STRING ? parseExpr(p) : 0;
    /* One byte: the reader splits bytes, and a quote or line break cannot
    ** separate fields. */
    if( e==0 || e->eOp!=CYPH_EXPR_STRING || e->zStr==0 || strlen(e->zStr)!=1
     || e->zStr[0]=='"' || e->zStr[0]=='\n' || e->zStr[0]=='\r'
     || (e->zStr[0] & 0x80)!=0 ){
      if( p->rc==0 ){
        cypherParseError(p, "FIELDTERMINATOR must be a single ASCII character other"
                            " than a quote or a line break");
      }
      return c;
    }
    c->cCsvDelim = e->zStr[0];
  }
  return c;
}

static CypherClause *parseCreate(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_CREATE);
  int i;
  if( c==0 ) return 0;
  appendPatternList(p, c);
  for(i=0; i<c->nPattern && p->rc==0; i++) noPatternExtras(p, c->apPattern[i], "CREATE");
  return c;
}
static CypherClause *parseMerge(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_MERGE);
  if( c==0 ) return 0;
  c->apPattern = (CypherPattern**)cypherAlloc(p, sizeof(void*));
  c->nPattern = 1;
  c->apPattern[0] = parsePattern(p);
  noPatternExtras(p, c->apPattern[0], "MERGE");
  /* ON CREATE SET ... / ON MATCH SET ..., in any order and number */
  while( peek(p).e == CYPH_KW_ON ){
    next(p);
    Tok w = next(p);
    if( w.e != CYPH_KW_CREATE && w.e != CYPH_KW_MATCH ){
      cypherParseError(p, "expected CREATE or MATCH after ON");
      return c;
    }
    if( !expect(p, CYPH_KW_SET, "SET") ) return c;
    if( w.e == CYPH_KW_CREATE ){
      parseSetItems(p, 0, &c->apOnCreate, &c->nOnCreate);
    }else{
      parseSetItems(p, 0, &c->apOnMatch, &c->nOnMatch);
    }
    if( p->rc ) return c;
  }
  return c;
}
/* Append si to a growable CypherSetItem array. */
static void setItemAppend(CypherParse *p, CypherSetItem ***pa, int *pn, CypherSetItem *si){
  CypherSetItem **a = (CypherSetItem**)cypherAlloc(p, sizeof(void*) * (*pn + 1));
  if( a==0 ) return;
  if( *pa ) memcpy(a, *pa, sizeof(void*) * (*pn));
  a[*pn] = si;
  *pa = a;
  (*pn)++;
}

/*
** Parse the items of SET (bRemove==0) or REMOVE (bRemove==1) into *pa.
*/
static void parseSetItems(CypherParse *p, int bRemove, CypherSetItem ***pa, int *pn){
  const char *zWhat = bRemove ? "REMOVE" : "SET";
  for(;;){
    int nParen = 0, i;
    while( accept(p, CYPH_TK_LP) ){
      if( ++nParen > CYPHER_MAX_DEPTH-p->nDepth ){
        cypherParseError(p, "expression nested too deeply");
        return;
      }
    }
    Tok v = next(p);
    if( v.e != CYPH_TK_ID || !nameOk(v) ){
      cypherParseError(p, "expected variable in %s", zWhat);
      return;
    }
    char *zVar = cypherStrDup(p, v.t.z, v.t.n);
    for(i=0; i<nParen; i++){
      if( !expect(p, CYPH_TK_RP, "')'") ) return;
    }
    if( nParen && peek(p).e!=CYPH_TK_DOT ){
      cypherParseError(p, "expected property after parenthesized variable in %s", zWhat);
      return;
    }
    Tok op = peek(p);
    if( op.e == CYPH_TK_DOT ){
      next(p);
      Tok pr = next(p);
      if( !isName(pr) ){
        cypherParseError(p, "expected property name in %s", zWhat);
        return;
      }
      CypherSetItem *si = (CypherSetItem*)cypherAlloc(p, sizeof(CypherSetItem));
      if( si==0 ) return;
      si->zVar = zVar;
      si->zProp = cypherStrDup(p, pr.t.z, pr.t.n);
      if( bRemove ){
        si->eKind = 4;
      }else{
        if( !expect(p, CYPH_TK_EQ, "'='") ) return;
        si->eKind = 0;
        si->pValue = parseExpr(p);
      }
      setItemAppend(p, pa, pn, si);
    } else if( !bRemove && (op.e == CYPH_TK_EQ || op.e == CYPH_TK_PLUSEQ) ){
      next(p);
      CypherSetItem *si = (CypherSetItem*)cypherAlloc(p, sizeof(CypherSetItem));
      if( si==0 ) return;
      si->zVar = zVar;
      si->eKind = op.e==CYPH_TK_EQ ? 1 : 3;
      si->pValue = parseExpr(p);
      setItemAppend(p, pa, pn, si);
    } else if( op.e == CYPH_TK_COLON ){
      while( accept(p, CYPH_TK_COLON) ){
        Tok lab = next(p);
        if( lab.e==CYPH_TK_PARAM ){
          /* SET n:$label */
          CypherSetItem *si = (CypherSetItem*)cypherAlloc(p, sizeof(CypherSetItem));
          CypherExpr *pe = newExpr(p, CYPH_EXPR_PARAM);
          if( si==0 || pe==0 ) return;
          pe->zStr = cypherStrDup(p, lab.t.z+1, lab.t.n-1);
          si->zVar = zVar;
          si->eKind = bRemove ? 5 : 2;
          si->pValue = pe;
          setItemAppend(p, pa, pn, si);
          continue;
        }
        if( !isName(lab) ){
          cypherParseError(p, "expected label in %s", zWhat);
          return;
        }
        CypherSetItem *si = (CypherSetItem*)cypherAlloc(p, sizeof(CypherSetItem));
        if( si==0 ) return;
        si->zVar = zVar;
        si->eKind = bRemove ? 5 : 2;
        si->zLabel = cypherStrDup(p, lab.t.z, lab.t.n);
        setItemAppend(p, pa, pn, si);
      }
    } else {
      cypherParseError(p, "unexpected '%.*s' in %s at line %d col %d",
          op.t.n, op.t.z, zWhat, op.t.iLine, op.t.iCol);
      return;
    }
    if( p->rc ) return;
    if( !accept(p, CYPH_TK_COMMA) ) break;
  }
}

static CypherClause *parseSet(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_SET);
  if( c==0 ) return 0;
  parseSetItems(p, 0, &c->apSet, &c->nSet);
  return c;
}
static CypherClause *parseRemove(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_REMOVE);
  if( c==0 ) return 0;
  parseSetItems(p, 1, &c->apSet, &c->nSet);
  return c;
}
static CypherClause *parseDelete(CypherParse *p, int bDetach){
  CypherClause *c = newClause(p, bDetach ? CYPH_CLAUSE_DETACH_DELETE : CYPH_CLAUSE_DELETE);
  if( c==0 ) return 0;
  c->pDelTargets = parseExprList(p);
  return c;
}

/* Clauses up to (not including) the token eEnd. */
static CypherClause *parseClauseList(CypherParse *p, int eEnd){
  CypherClause *pFirst = 0, *pLast = 0;
  if( !parseEnter(p) ){
    p->nDepth--;
    return 0;
  }
  while( peek(p).e!=eEnd && peek(p).e!=CYPH_TK_EOF && p->rc==0 ){
    CypherClause *c = parseClause(p);
    if( c==0 ) break;
    if( pLast ) pLast->pNext = c; else pFirst = c;
    pLast = c;
  }
  p->nDepth--;
  if( pFirst==0 && p->rc==0 ) cypherParseError(p, "expected clauses");
  return pFirst;
}

static CypherClause *parseClauseBody(CypherParse *p);

/* One clause, remembering where it starts in the query text. */
static CypherClause *parseClause(CypherParse *p){
  const char *z = peek(p).t.z;
  CypherClause *c = parseClauseBody(p);
  if( c && c->zSrc==0 ) c->zSrc = z;
  return c;
}

static CypherClause *parseClauseBody(CypherParse *p){
  Tok r = peek(p);
  switch( r.e ){
    case CYPH_KW_MATCH:    next(p); return parseMatch(p, 0);
    case CYPH_KW_OPTIONAL: next(p); return parseMatch(p, 1);
    case CYPH_KW_WITH:     next(p); return parseWith(p);
    case CYPH_KW_UNWIND:   next(p); return parseUnwind(p);
    case CYPH_KW_RETURN:   next(p); return parseReturn(p);
    case CYPH_KW_CREATE:   next(p); return parseCreate(p);
    case CYPH_KW_MERGE:    next(p); return parseMerge(p);
    case CYPH_KW_SET:      next(p); return parseSet(p);
    case CYPH_KW_REMOVE:   next(p); return parseRemove(p);
    case CYPH_TK_ID:
      if( isWord(r, "NODETACH") ){
        next(p);
        if( !expect(p, CYPH_KW_DELETE, "DELETE after NODETACH") ) return 0;
        return parseDelete(p, 0);
      }
      if( isWord(r, "FILTER") ){
        CypherClause *c = newClause(p, CYPH_CLAUSE_FILTER);
        next(p);
        accept(p, CYPH_KW_WHERE);
        if( c ) c->pWhere = parseExpr(p);
        return c;
      }
      if( isWord(r, "INSERT") ){ next(p); return parseCreate(p); }
      if( isWord(r, "LOAD") ){ next(p); return parseLoadCsv(p); }
      if( isWord(r, "MANDATORY") ){
        CypherClause *c;
        next(p);
        if( !expect(p, CYPH_KW_MATCH, "MATCH") ) return 0;
        c = parseMatch(p, 0);
        if( c ) c->eClause = CYPH_CLAUSE_MANDATORY_MATCH;
        return c;
      }
      if( isWord(r, "CALL") ){
        CypherClause *c = newClause(p, CYPH_CLAUSE_CALL);
        next(p);
        if( c==0 ) return 0;
        if( peek(p).e==CYPH_TK_LP ){
          /* CALL (a, b) { ... }, CALL (*) { ... }, CALL () { ... }: the same as
          ** CALL { WITH a, b ... } in each part of the subquery */
          CypherProjList *pj = (CypherProjList*)cypherAlloc(p, sizeof(CypherProjList));
          CypherClause *x, *pPrev = 0;
          int bAny = 0;
          next(p);
          if( pj==0 ) return c;
          if( accept(p, CYPH_TK_STAR) ){
            pj->bStar = 1;
            bAny = 1;
          }else{
            while( peek(p).e!=CYPH_TK_RP && p->rc==0 ){
              Tok v = next(p);
              CypherProj *it = (CypherProj*)cypherAlloc(p, sizeof(CypherProj));
              CypherProj **a = (CypherProj**)cypherAlloc(p, sizeof(void*)*(pj->nItem+1));
              if( !isName(v) ){ cypherParseError(p, "expected a variable in CALL ( )"); return c; }
              if( it==0 || a==0 ) return c;
              it->pExpr = newExpr(p, CYPH_EXPR_VAR);
              if( it->pExpr ) it->pExpr->zStr = cypherStrDup(p, v.t.z, v.t.n);
              it->zText = cypherStrDup(p, v.t.z, v.t.n);
              if( pj->apItem ) memcpy(a, pj->apItem, sizeof(void*)*pj->nItem);
              a[pj->nItem++] = it;
              pj->apItem = a;
              bAny = 1;
              if( !accept(p, CYPH_TK_COMMA) ) break;
            }
          }
          if( !expect(p, CYPH_TK_RP, "')'") || !expect(p, CYPH_TK_LC, "'{'") ) return c;
          c->pSub = parseClauseList(p, CYPH_TK_RC);
          expect(p, CYPH_TK_RC, "'}'");
          /* insert WITH <vars> at the start of each part */
          for(x=c->pSub; bAny && p->rc==0; x=x ? x->pNext : 0){
            if( x==c->pSub || (pPrev && pPrev->eClause==CYPH_CLAUSE_UNION) ){
              CypherClause *w = newClause(p, CYPH_CLAUSE_WITH);
              if( w==0 ) break;
              w->pProj = pj;
              w->pNext = x;
              if( pPrev ) pPrev->pNext = w; else c->pSub = w;
            }
            pPrev = x;
            if( x==0 ) break;
          }
        }else if( accept(p, CYPH_TK_LC) ){
          c->pSub = parseClauseList(p, CYPH_TK_RC);
          expect(p, CYPH_TK_RC, "'}'");
        }else{
          /* CALL ns.name [(args)] [YIELD * | YIELD field [AS v], ... [WHERE pred]] */
          CypherStr nm;
          Tok part = next(p);
          cypherStrInit(&nm);
          for(;;){
            if( !isName(part) ){
              cypherParseError(p, "expected a procedure name after CALL");
              cypherStrFree(&nm);
              return c;
            }
            cypherStrAppend(&nm, part.t.z, part.t.n);
            if( !accept(p, CYPH_TK_DOT) ) break;
            cypherStrAppend(&nm, ".", 1);
            part = next(p);
          }
          c->zProc = cypherStrDup(p, nm.z ? nm.z : "", nm.n);
          cypherStrFree(&nm);
          if( accept(p, CYPH_TK_LP) ){
            c->bProcArgs = 1;
            c->pProcArgs = newExprList(p);
            if( peek(p).e!=CYPH_TK_RP ){
              for(;;){
                CypherExpr *a = parseExpr(p);
                if( a==0 || c->pProcArgs==0 ) break;
                exprListAppend(p, c->pProcArgs, a);
                if( !accept(p, CYPH_TK_COMMA) ) break;
              }
            }
            expect(p, CYPH_TK_RP, "')'");
          }
          if( acceptWord(p, "YIELD") ){
            CypherProjList *pj = (CypherProjList*)cypherAlloc(p, sizeof(CypherProjList));
            if( pj==0 ) return c;
            c->pProj = pj;
            if( accept(p, CYPH_TK_STAR) ){
              pj->bStar = 1;
            }else{
              for(;;){
                Tok f = next(p);
                CypherProj *it = (CypherProj*)cypherAlloc(p, sizeof(CypherProj));
                CypherProj **a = (CypherProj**)cypherAlloc(p, sizeof(void*)*(pj->nItem+1));
                if( !isName(f) ){ cypherParseError(p, "expected a field name after YIELD"); return c; }
                if( it==0 || a==0 ) return c;
                it->pExpr = newExpr(p, CYPH_EXPR_VAR);
                if( it->pExpr ) it->pExpr->zStr = cypherStrDup(p, f.t.z, f.t.n);
                if( accept(p, CYPH_KW_AS) ){
                  Tok v = next(p);
                  if( !isName(v) ){ cypherParseError(p, "expected a variable after AS"); return c; }
                  it->zAlias = cypherStrDup(p, v.t.z, v.t.n);
                }
                if( pj->apItem ) memcpy(a, pj->apItem, sizeof(void*)*pj->nItem);
                a[pj->nItem++] = it;
                pj->apItem = a;
                if( !accept(p, CYPH_TK_COMMA) ) break;
              }
            }
            if( accept(p, CYPH_KW_WHERE) ) c->pWhere = parseExpr(p);
          }
        }
        return c;
      }
      if( isWord(r, "FOREACH") ){
        CypherClause *c = newClause(p, CYPH_CLAUSE_FOREACH);
        Tok v;
        next(p);
        if( c==0 ) return 0;
        if( !expect(p, CYPH_TK_LP, "'('") ) return c;
        v = next(p);
        if( !isName(v) ){ cypherParseError(p, "expected a variable after FOREACH ("); return c; }
        c->zUnwindAlias = cypherStrDup(p, v.t.z, v.t.n);
        if( !expect(p, CYPH_KW_IN, "IN") ) return c;
        c->pUnwindExpr = parseExpr(p);
        if( !expect(p, CYPH_TK_PIPE, "'|'") ) return c;
        c->pSub = parseClauseList(p, CYPH_TK_RP);
        expect(p, CYPH_TK_RP, "')'");
        return c;
      }
      break;
    case CYPH_KW_UNION: {
      next(p);
      CypherClause *c = newClause(p, CYPH_CLAUSE_UNION);
      if( c && accept(p, CYPH_KW_ALL) ) c->bAll = 1;
      return c;
    }
    case CYPH_KW_DELETE:   next(p); return parseDelete(p, 0);
    case CYPH_KW_DETACH:
      next(p);
      if( !expect(p, CYPH_KW_DELETE, "DELETE after DETACH") ) return 0;
      return parseDelete(p, 1);
  }
  cypherParseError(p, "expected Cypher clause at line %d col %d (got '%.*s')",
                   r.t.iLine, r.t.iCol, r.t.n, r.t.z);
  return 0;
}

static const char *strZ0(CypherStr *s){ return s->z ? s->z : ""; }

/* ---- schema commands: CREATE/DROP INDEX and CONSTRAINT ---- */

static int isWord(Tok r, const char *zWord){
  int n = (int)strlen(zWord);
  return (r.e==CYPH_TK_ID || r.e>=100) && r.t.n==n && sqlite3_strnicmp(r.t.z, zWord, n)==0;
}
static int acceptWord(CypherParse *p, const char *zWord){
  if( isWord(peek(p), zWord) ){ next(p); return 1; }
  return 0;
}

/* [name] [IF NOT EXISTS] */
static void schemaName(CypherParse *p, char **pzName, int *pbIfNotExists){
  Tok r = peek(p);
  if( (r.e==CYPH_TK_ID) && !isWord(r, "IF") && !isWord(r, "FOR") && !isWord(r, "ON") ){
    next(p);
    *pzName = cypherStrDup(p, r.t.z, r.t.n);
  }
  if( acceptWord(p, "IF") ){
    if( !acceptWord(p, "NOT") || !acceptWord(p, "EXISTS") ){
      cypherParseError(p, "expected IF NOT EXISTS");
      return;
    }
    *pbIfNotExists = 1;
    r = peek(p);
    if( *pzName==0 && r.e==CYPH_TK_ID && !isWord(r, "FOR") && !isWord(r, "ON") ){
      next(p);
      *pzName = cypherStrDup(p, r.t.z, r.t.n);
    }
  }
}

/* (v:Label) or ()-[v:TYPE]-(): sets *pbRel, *peDir (0/-1/1), the variable and the label/type */
static void schemaTarget(CypherParse *p, int *pbRel, int *peDir, char **pzVar, char **pzName){
  CypherPattern *pat = parsePattern(p);
  *peDir = 0;
  if( p->rc ) return;
  if( pat->nNode==1 && pat->apNode[0]->nLabel==1 && pat->apNode[0]->zVar ){
    *pbRel = 0;
    *pzVar = pat->apNode[0]->zVar;
    *pzName = pat->apNode[0]->azLabels[0];
  }else if( pat->nNode==2 && pat->apRel[0]->nType==1 && pat->apRel[0]->zVar ){
    *pbRel = 1;
    *peDir = pat->apRel[0]->eDir;
    *pzVar = pat->apRel[0]->zVar;
    *pzName = pat->apRel[0]->azTypes[0];
  }else{
    cypherParseError(p, "expected (n:Label) or ()-[r:TYPE]-() in an index or constraint");
  }
  if( p->rc==0 && *pzName && !cypherIdentSafe(*pzName, (int)strlen(*pzName)) ){
    cypherParseError(p, "an index or constraint needs a label or type without special characters");
  }
}

/* Does the table that zSuffix's index is for have a prop_<key> column?
** zSuffix starts with "n" (cypher_nodes) or "r" (cypher_edges). */
static int schemaHasColumn(sqlite3 *db, CypherStr *zSuffix, Tok k){
  sqlite3_stmt *pStmt = 0;
  int bFound = 0;
  char *zSql = sqlite3_mprintf(
      "SELECT 1 FROM pragma_table_xinfo('%s') WHERE name = 'prop_%.*q'",
      zSuffix->z && zSuffix->z[0]=='r' ? "cypher_edges" : "cypher_nodes", k.t.n, k.t.z);
  if( zSql && sqlite3_prepare_v2(db, zSql, -1, &pStmt, 0)==SQLITE_OK ){
    bFound = sqlite3_step(pStmt)==SQLITE_ROW;
  }
  sqlite3_finalize(pStmt);
  sqlite3_free(zSql);
  return bFound;
}

/* v.p or (v.p, v.q, ...): appends cypher_get(properties,'p'),... to o,
** coalesce(cypher_orderkey(...),X'7f'),... to pOrd (if non-NULL), and "_p_q"
** to zSuffix */
static void schemaProps(CypherParse *p, const char *zVar, CypherStr *o,
                        CypherStr *pOrd, CypherStr *zSuffix){
  int bParen = accept(p, CYPH_TK_LP);
  int n = 0;
  for(;;){
    Tok v = next(p), k;
    int bCol;
    if( v.e!=CYPH_TK_ID || (int)strlen(zVar)!=v.t.n || strncmp(v.t.z, zVar, v.t.n)!=0 ){
      cypherParseError(p, "expected %s.property", zVar);
      return;
    }
    if( !expect(p, CYPH_TK_DOT, "'.'") ) return;
    k = next(p);
    if( !isPlainName(k) ){
      cypherParseError(p, "expected a property name");
      return;
    }
    bCol = p->db && schemaHasColumn(p->db, zSuffix, k);
    if( bCol ){
      cypherStrAppendf(o, "%s\"prop_%.*s\"", n ? "," : "", k.t.n, k.t.z);
      if( pOrd ){
        cypherStrAppendf(pOrd, "%scoalesce(cypher_orderkey(\"prop_%.*s\"),X'7f')", n ? "," : "", k.t.n, k.t.z);
      }
    }else{
      cypherStrAppendf(o, "%scypher_get(properties,'%.*s')", n ? "," : "", k.t.n, k.t.z);
      if( pOrd ){
        cypherStrAppendf(pOrd, "%scoalesce(cypher_orderkey(cypher_get(properties,'%.*s')),X'7f')",
                         n ? "," : "", k.t.n, k.t.z);
      }
    }
    n++;
    cypherStrAppendf(zSuffix, "_%.*s", k.t.n, k.t.z);
    if( !bParen || !accept(p, CYPH_TK_COMMA) ) break;
  }
  if( bParen ) expect(p, CYPH_TK_RP, "')'");
}

/*
** If the statement is a schema command, compile it to SQL in pOut and
** return 1 (or set an error); otherwise return 0 without consuming input.
**
**   CREATE INDEX [name] [IF NOT EXISTS] FOR (n:Label) ON (n.p [, n.q ...])
**   CREATE INDEX [name] [IF NOT EXISTS] FOR ()-[r:TYPE]-() ON (r.p ...)
**   CREATE CONSTRAINT [name] [IF NOT EXISTS] FOR (n:Label) REQUIRE n.p IS UNIQUE
**   CREATE CONSTRAINT [name] ON (n:Label) ASSERT n.p IS UNIQUE
**   DROP INDEX name [IF EXISTS]
**   DROP CONSTRAINT name [IF EXISTS]
**
** An index is an SQL expression index on the property, the expression
** that property reads compile to. A uniqueness constraint is a unique
** index limited to the nodes with the label (relationships with the type).
*/
/* CREATE|DROP PROPERTY COLUMN FOR (n) ON (n.key), or ()-[r]-() */
static int propertyColumn(CypherParse *p, int bDrop, CypherStr *pOut){
  CypherPattern *pat;
  const char *zVar;
  int bRel;
  Tok v, k;
  if( !acceptWord(p, "FOR") ){ cypherParseError(p, "expected FOR"); return 1; }
  pat = parsePattern(p);
  if( p->rc ) return 1;
  bRel = pat->nNode==2;
  zVar = bRel ? pat->apRel[0]->zVar : pat->apNode[0]->zVar;
  if( zVar==0 || pat->nNode>2 ){
    cypherParseError(p, "expected (n) or ()-[r]-() with a variable");
    return 1;
  }
  if( !acceptWord(p, "ON") ){ cypherParseError(p, "expected ON"); return 1; }
  accept(p, CYPH_TK_LP);
  v = next(p);
  if( v.e!=CYPH_TK_ID || (int)strlen(zVar)!=v.t.n || strncmp(v.t.z, zVar, v.t.n)!=0
   || !expect(p, CYPH_TK_DOT, "'.'") ){
    cypherParseError(p, "expected %s.property", zVar);
    return 1;
  }
  k = next(p);
  if( !isPlainName(k) ){ cypherParseError(p, "expected a property name"); return 1; }
  accept(p, CYPH_TK_RP);
  if( bDrop ){
    cypherStrAppendf(pOut, "ALTER TABLE %s DROP COLUMN \"prop_%.*s\"",
                     bRel ? "cypher_edges" : "cypher_nodes", k.t.n, k.t.z);
  }else{
    cypherStrAppendf(pOut,
      "ALTER TABLE %s ADD COLUMN \"prop_%.*s\" GENERATED ALWAYS AS (cypher_get(properties,'%.*s')) VIRTUAL",
      bRel ? "cypher_edges" : "cypher_nodes", k.t.n, k.t.z, k.t.n, k.t.z);
  }
  return 1;
}

int cypherParseSchema(CypherParse *p, CypherStr *pOut){
  ParseMark m = markPos(p);
  Tok r = next(p);
  if( (r.e==CYPH_KW_CREATE || isWord(r, "DROP")) && isWord(peek(p), "PROPERTY") ){
    next(p);
    if( !acceptWord(p, "COLUMN") ){ cypherParseError(p, "expected PROPERTY COLUMN"); return 1; }
    return propertyColumn(p, r.e!=CYPH_KW_CREATE, pOut);
  }
  if( r.e==CYPH_KW_CREATE ){
    int bIndex;
    /* RANGE and TEXT indexes are ordinary B-tree indexes here */
    if( isWord(peek(p), "RANGE") || isWord(peek(p), "TEXT") || isWord(peek(p), "BTREE") ){
      ParseMark m2 = markPos(p);
      next(p);
      if( !isWord(peek(p), "INDEX") ) rewindPos(p, m2);
    }
    bIndex = acceptWord(p, "INDEX");
    int bConstraint = !bIndex && acceptWord(p, "CONSTRAINT");
    char *zName = 0, *zVar = 0, *zLabel = 0;
    int bIfNot = 0, bRel = 0, eDir = 0, bOld = 0;
    CypherStr cols, ordCols, suffix;
    if( !bIndex && !bConstraint ){ rewindPos(p, m); return 0; }
    schemaName(p, &zName, &bIfNot);
    if( acceptWord(p, "FOR") ){
      /* current syntax */
    }else if( bConstraint && acceptWord(p, "ON") ){
      bOld = 1;
    }else if( p->rc==0 ){
      if( bIndex ){ rewindPos(p, m); return 0; }   /* SQL's CREATE INDEX name ON t(...) */
      cypherParseError(p, "expected FOR after CREATE CONSTRAINT");
    }
    if( p->rc ) return 1;
    schemaTarget(p, &bRel, &eDir, &zVar, &zLabel);
    if( p->rc ) return 1;
    cypherStrInit(&cols);
    cypherStrInit(&ordCols);
    cypherStrInit(&suffix);
    cypherStrAppend(&suffix, bRel ? "r" : "n", 1);   /* table marker, removed below */
    if( bIndex ){
      if( !acceptWord(p, "ON") ) cypherParseError(p, "expected ON after FOR (...)");
    }else if( !acceptWord(p, bOld ? "ASSERT" : "REQUIRE") ){
      cypherParseError(p, "expected %s", bOld ? "ASSERT" : "REQUIRE");
    }
    if( p->rc==0 ){
      schemaProps(p, zVar, &cols, (bIndex && bRel && eDir!=0) ? &ordCols : 0, &suffix);
    }
    if( p->rc==0 && bConstraint ){
      if( !acceptWord(p, "IS") || !acceptWord(p, "UNIQUE") ){
        cypherParseError(p, "only IS UNIQUE constraints are supported");
      }
    }
    if( p->rc==0 && acceptWord(p, "OPTIONS") ){
      /* index provider and configuration options: nothing to configure */
      if( peek(p).e==CYPH_TK_LC ) parseAtom(p);
    }
    if( p->rc==0 && peek(p).e!=CYPH_TK_EOF && peek(p).e!=CYPH_TK_SEMI ){
      Tok x = peek(p);
      cypherParseError(p, "unexpected '%.*s'", x.t.n, x.t.z);
    }
    if( p->rc==0 ){
      char *zQ;
      if( zName==0 ){
        /* a directed relationship index is a different index from the
        ** undirected one, and from the other direction's */
        zName = sqlite3_mprintf("%s_%s%s%s", bIndex ? "index" : "constraint", zLabel,
                                strZ0(&suffix)+1,
                                !bIndex || !bRel || eDir==0 ? "" : eDir>0 ? "_out" : "_in");
      }else{
        zName = sqlite3_mprintf("%s", zName);
      }
      zQ = sqlite3_mprintf("%w", zName ? zName : "");
      if( bIndex && bRel && eDir!=0 ){
        /* Directed relationship index: a covering index keyed by (start
        ** node, sort key of each property, other node, properties), for the
        ** relationship type only. It serves ORDER BY on the property for the
        ** relationships of one node in index order, without sorting them.
        ** The sort key is the one ORDER BY uses, coalesce(cypher_orderkey(p),
        ** X'7f'): null-safe outside cypher_orderkey() so that every release
        ** computes the same key for a missing property. */
        const char *zA = eDir>0 ? "src" : "dst";
        const char *zB = eDir>0 ? "dst" : "src";
        cypherStrAppendf(pOut,
            "CREATE INDEX %s\"%s\" ON cypher_edges(%s,%s,%s,%s) WHERE type = '%q'",
            bIfNot ? "IF NOT EXISTS " : "", zQ ? zQ : "",
            zA, strZ0(&ordCols), zB, strZ0(&cols), zLabel);
      }else{
        cypherStrAppendf(pOut, "CREATE %sINDEX %s\"%s\" ON %s(%s)", bConstraint ? "UNIQUE " : "",
            bIfNot ? "IF NOT EXISTS " : "", zQ ? zQ : "", bRel ? "cypher_edges" : "cypher_nodes",
            strZ0(&cols));
        if( bRel ){
          cypherStrAppendf(pOut, " WHERE type = '%q'", zLabel);
        }else{
          cypherStrAppendf(pOut, " WHERE cypher_has_label(labels,'%q')", zLabel);
        }
      }
      sqlite3_free(zQ);
      sqlite3_free(zName);
    }
    cypherStrFree(&cols);
    cypherStrFree(&ordCols);
    cypherStrFree(&suffix);
    return 1;
  }
  if( isWord(r, "DROP") ){
    Tok k = next(p), nm;
    int bConstraint = isWord(k, "CONSTRAINT");
    int bIfExists = 0;
    char *zQ;
    if( !bConstraint && !isWord(k, "INDEX") ){ rewindPos(p, m); return 0; }
    nm = next(p);
    if( !bConstraint && isWord(nm, "IF") ){ rewindPos(p, m); return 0; }  /* SQL */
    if( nm.e!=CYPH_TK_ID ){
      cypherParseError(p, "expected a name after DROP %s", bConstraint ? "CONSTRAINT" : "INDEX");
      return 1;
    }
    if( acceptWord(p, "IF") ){
      if( !acceptWord(p, "EXISTS") ){ cypherParseError(p, "expected IF EXISTS"); return 1; }
      bIfExists = 1;
    }
    {
      char *zN = cypherStrDup(p, nm.t.z, nm.t.n);
      zQ = sqlite3_mprintf("%w", zN ? zN : "");
    }
    cypherStrAppendf(pOut, "DROP INDEX %s\"%s\"", bIfExists ? "IF EXISTS " : "", zQ ? zQ : "");
    sqlite3_free(zQ);
    return 1;
  }
  rewindPos(p, m);
  return 0;
}

/* ---- nesting limit ---- */

/* Is any expression under pat, e, pList, pProj or c nested deeper than
** CYPHER_MAX_EXPR_DEPTH? Loops such as 1+1+...+1 and n:A&B&... build
** trees deeper than the parser's own recursion, and the translator walks
** those trees recursively, so they are measured once after parsing. The
** walk stops at the limit, so it recurses at most that many times. A
** CALL { } or FOREACH body, and x IS [NOT] NULL, count as two levels:
** SQLite compiles them to a nested subquery or two levels of SQL, which
** cost it about twice the stack of other levels. */
static int exprTooDeep(CypherExpr *e, int iDepth);
static int patternTooDeep(CypherPattern *pat, int iDepth){
  int i;
  if( pat==0 ) return 0;
  for(i=0; i<pat->nNode; i++){
    CypherNodePat *n = pat->apNode[i];
    CypherRelPat *r = i<pat->nNode-1 ? pat->apRel[i] : 0;
    if( n && (exprTooDeep(n->pProps, iDepth) || exprTooDeep(n->pLabelExpr, iDepth)
           || exprTooDeep(n->pWhere, iDepth)) ) return 1;
    if( r && (exprTooDeep(r->pProps, iDepth) || exprTooDeep(r->pWhere, iDepth)) ) return 1;
  }
  return 0;
}
static int listTooDeep(CypherExprList *pList, int iDepth){
  int i;
  for(i=0; pList && i<pList->nExpr; i++){
    if( exprTooDeep(pList->apExpr[i], iDepth) ) return 1;
  }
  return 0;
}
static int clauseTooDeep(CypherClause *c, int iDepth);
static int exprTooDeep(CypherExpr *e, int iDepth){
  if( e==0 ) return 0;
  if( e->eOp==CYPH_EXPR_IS_NULL || e->eOp==CYPH_EXPR_IS_NOT_NULL ){
    iDepth++;   /* compiled to two levels of SQL, see emitPred() */
  }
  if( iDepth>CYPHER_MAX_EXPR_DEPTH ) return 1;
  return exprTooDeep(e->pLeft, iDepth+1) || exprTooDeep(e->pRight, iDepth+1)
      || listTooDeep(e->pList, iDepth+1) || patternTooDeep(e->pPattern, iDepth+1)
      || clauseTooDeep(e->pSub, iDepth+2);
}
static int projTooDeep(CypherProjList *pj, int iDepth){
  int i;
  if( pj==0 ) return 0;
  for(i=0; i<pj->nItem; i++){
    if( pj->apItem[i] && exprTooDeep(pj->apItem[i]->pExpr, iDepth) ) return 1;
  }
  return listTooDeep(pj->pOrderBy, iDepth) || exprTooDeep(pj->pSkip, iDepth)
      || exprTooDeep(pj->pLimit, iDepth) || exprTooDeep(pj->pWhere, iDepth);
}
static int setTooDeep(CypherSetItem **a, int n, int iDepth){
  int i;
  for(i=0; i<n; i++){
    if( a[i] && exprTooDeep(a[i]->pValue, iDepth) ) return 1;
  }
  return 0;
}
static int clauseTooDeep(CypherClause *c, int iDepth){
  for(; c; c=c->pNext){
    int i;
    if( iDepth>CYPHER_MAX_EXPR_DEPTH ) return 1;
    for(i=0; i<c->nPattern; i++){
      if( patternTooDeep(c->apPattern[i], iDepth) ) return 1;
    }
    if( exprTooDeep(c->pWhere, iDepth) || exprTooDeep(c->pUnwindExpr, iDepth)
     || projTooDeep(c->pProj, iDepth)
     || setTooDeep(c->apSet, c->nSet, iDepth)
     || setTooDeep(c->apOnCreate, c->nOnCreate, iDepth)
     || setTooDeep(c->apOnMatch, c->nOnMatch, iDepth)
     || listTooDeep(c->pProcArgs, iDepth) || listTooDeep(c->pDelTargets, iDepth)
     || clauseTooDeep(c->pSub, iDepth+2) ) return 1;
  }
  return 0;
}
static void checkDepth(CypherParse *p){
  if( clauseTooDeep(p->pAst->pFirst, 1) ){
    cypherParseError(p, "expression nested too deeply");
  }
}

int cypherParse(CypherParse *p){
  p->pAst = (CypherAst*)cypherAlloc(p, sizeof(CypherAst));
  if( p->pAst==0 ) return SQLITE_NOMEM;

  /* CYPHER [version] [option=value ...]: the language version and planner
  ** options. Cypherlite implements one version of the language. PROFILE
  ** runs the query and returns its rows (there is no plan to show; EXPLAIN
  ** before Cypher shows the SQL's plan). */
  for(;;){
    if( isWord(peek(p), "PROFILE") ){
      next(p);
      continue;
    }
    if( isWord(peek(p), "CYPHER") ){
      next(p);
      if( peek(p).e==CYPH_TK_INT || peek(p).e==CYPH_TK_FLOAT ) next(p);
      while( peek(p).e==CYPH_TK_ID && p->rc==0 ){
        ParseMark m = markPos(p);
        next(p);
        if( !accept(p, CYPH_TK_EQ) ){ rewindPos(p, m); break; }
        next(p);
      }
      continue;
    }
    break;
  }

  for(;;){
    Tok r = peek(p);
    if( r.e == CYPH_TK_EOF ) break;
    if( accept(p, CYPH_TK_SEMI) ) continue;
    CypherClause *c = parseClause(p);
    if( c==0 || p->rc!=0 ) break;
    if( p->pAst->pLast ) p->pAst->pLast->pNext = c;
    else p->pAst->pFirst = c;
    p->pAst->pLast = c;
  }
  if( p->rc==0 && p->pAst->pFirst==0 ){
    cypherParseError(p, "empty Cypher statement");
    return SQLITE_ERROR;
  }
  if( p->rc==0 ) checkDepth(p);
  return p->rc ? p->rc : SQLITE_OK;
}
