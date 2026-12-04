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
static void parseSetItems(CypherParse*, int bRemove, CypherSetItem ***pa, int *pn);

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
  if( r.e!=CYPH_TK_EOF ) p->zPrevEnd = r.t.z + r.t.n;
  return r;
}

/* Labels, relationship types, property keys and map keys may be any
** identifier, including one that is spelled like a keyword (n.end). */
static int isName(Tok r){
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

static CypherExpr *parseAtom(CypherParse *p){
  Tok r = peek(p);
  if( r.e==CYPH_TK_INT ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_INT);
    if( e ){
      char buf[32];
      int n = r.t.n < (int)sizeof(buf)-1 ? r.t.n : (int)sizeof(buf)-1;
      memcpy(buf, r.t.z, n); buf[n] = 0;
      {
        /* decimal, 0x hexadecimal or 0o octal; reject bad digits and
        ** values that do not fit in 64 bits */
        int base = 10, i = 0, bad = 0;
        unsigned long long v = 0;
        if( buf[0]=='0' && (buf[1]=='x' || buf[1]=='X') ){ base = 16; i = 2; }
        else if( buf[0]=='0' && (buf[1]=='o' || buf[1]=='O') ){ base = 8; i = 2; }
        if( buf[i]==0 ) bad = 1;
        for(; buf[i] && !bad; i++){
          int d;
          char c = buf[i];
          if( c>='0' && c<='9' ) d = c-'0';
          else if( c>='a' && c<='f' ) d = c-'a'+10;
          else if( c>='A' && c<='F' ) d = c-'A'+10;
          else { bad = 1; break; }
          if( d>=base ){ bad = 1; break; }
          if( v > (0x7fffffffffffffffULL - (unsigned)d)/(unsigned)base ){
            cypherParseError(p, "integer literal is too large: %.*s", r.t.n, r.t.z);
            return 0;
          }
          v = v*base + d;
        }
        if( bad ){
          cypherParseError(p, "invalid number literal: %.*s", r.t.n, r.t.z);
          return 0;
        }
        e->iVal = (long long)v;
      }
    }
    return e;
  }
  if( r.e==CYPH_TK_FLOAT ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_FLOAT);
    if( e ){
      char buf[64];
      int n = r.t.n < (int)sizeof(buf)-1 ? r.t.n : (int)sizeof(buf)-1;
      memcpy(buf, r.t.z, n); buf[n] = 0;
      e->rVal = strtod(buf, 0);
    }
    return e;
  }
  if( r.e==CYPH_TK_STRING ){
    next(p);
    /* Strip surrounding quotes; do not decode escapes (kept literal). */
    CypherExpr *e = newExpr(p, CYPH_EXPR_STRING);
    if( e && r.t.n>=2 ){
      const char *zRaw = r.t.z + 1;
      int nRaw = r.t.n - 2;
      /* Process \" \\ \n \t \r common escapes. */
      char *zOut = (char*)cypherAlloc(p, (size_t)nRaw + 1);
      int iIn=0, iOut=0;
      while( iIn < nRaw ){
        if( zRaw[iIn]=='\\' && iIn+1<nRaw ){
          char c = zRaw[iIn+1];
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
    if( !cypherIdentSafe(r.t.z, r.t.n) ){
      cypherParseError(p, "invalid identifier '%.*s'", r.t.n, r.t.z);
      return 0;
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
      return e;
    }
    CypherExpr *e = newExpr(p, CYPH_EXPR_VAR);
    if( e ) e->zStr = cypherStrDup(p, r.t.z, r.t.n);
    return e;
  }

  cypherParseError(p, "unexpected token '%.*s' at line %d col %d",
                   r.t.n, r.t.z, r.t.iLine, r.t.iCol);
  next(p);
  return 0;
}

static CypherExpr *parsePostfix(CypherParse *p){
  CypherExpr *e = parseAtom(p);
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
      /* label test e:Label -- but careful: COLON also delimits in MERGE.
      ** In expression context this is unambiguous because label tests
      ** are only valid on a variable. */
      next(p);
      Tok k = next(p);
      if( !isName(k) ){
        cypherParseError(p, "expected label after ':'");
        return e;
      }
      CypherExpr *le = newExpr(p, CYPH_EXPR_LABEL_TEST);
      if( le ){
        le->pLeft = e;
        le->zStr = cypherStrDup(p, k.t.z, k.t.n);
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
    CypherExpr *e = newExpr(p, CYPH_EXPR_UNARYOP);
    if( e ){
      e->iOp = '-';
      e->pLeft = parseUnary(p);
    }
    return e;
  }
  if( r.e == CYPH_TK_PLUS ){
    next(p);
    return parseUnary(p);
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
    if( r.e == CYPH_TK_PLUS ) op = '+';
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

/* a < b <= c means a < b AND b <= c. */
static CypherExpr *parseComparison(CypherParse *p){
  CypherExpr *l = parsePredicate(p);
  CypherExpr *pResult = l;
  CypherExpr *pPrev = l;
  int op;
  while( (op = comparisonOp(peek(p).e))!=0 ){
    CypherExpr *r, *e;
    next(p);
    r = parsePredicate(p);
    e = newExpr(p, CYPH_EXPR_BINOP);
    if( e==0 ) return pResult;
    e->iOp = op;
    e->pLeft = pPrev;
    e->pRight = r;
    if( pResult==l ){
      pResult = e;
    }else{
      CypherExpr *a = newExpr(p, CYPH_EXPR_AND);
      if( a==0 ) return pResult;
      a->pLeft = pResult;
      a->pRight = e;
      pResult = a;
    }
    pPrev = r;
  }
  return pResult;
}

static CypherExpr *parseNot(CypherParse *p){
  if( peek(p).e == CYPH_KW_NOT ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_NOT);
    if( e ) e->pLeft = parseNot(p);
    return e;
  }
  return parseComparison(p);
}

static CypherExpr *parseAnd(CypherParse *p){
  CypherExpr *l = parseNot(p);
  while( peek(p).e == CYPH_KW_AND ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_AND);
    if( e ){ e->pLeft = l; e->pRight = parseNot(p); }
    l = e;
  }
  return l;
}

static CypherExpr *parseXor(CypherParse *p){
  CypherExpr *l = parseAnd(p);
  while( peek(p).e == CYPH_KW_XOR ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_XOR);
    if( e ){ e->pLeft = l; e->pRight = parseAnd(p); }
    l = e;
  }
  return l;
}

static CypherExpr *parseOr(CypherParse *p){
  CypherExpr *l = parseXor(p);
  while( peek(p).e == CYPH_KW_OR ){
    next(p);
    CypherExpr *e = newExpr(p, CYPH_EXPR_OR);
    if( e ){ e->pLeft = l; e->pRight = parseXor(p); }
    l = e;
  }
  return l;
}

static CypherExpr *parseExpr(CypherParse *p){
  return parseOr(p);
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
  if( r.e == CYPH_TK_ID ){
    next(p);
    if( !cypherIdentSafe(r.t.z, r.t.n) ){
      cypherParseError(p, "invalid variable '%.*s'", r.t.n, r.t.z);
      return 0;
    }
    n->zVar = cypherStrDup(p, r.t.z, r.t.n);
  }
  while( accept(p, CYPH_TK_COLON) ){
    Tok l = next(p);
    if( !isName(l) ){
      cypherParseError(p, "expected label after ':' at line %d col %d", l.t.iLine, l.t.iCol);
      return n;
    }
    appendStr(p, &n->azLabels, &n->nLabel, l.t.z, l.t.n);
  }
  if( peek(p).e == CYPH_TK_LC ){
    n->pProps = parseAtom(p); /* map literal */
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
    if( peek(p).e == CYPH_TK_ID ){
      Tok v = next(p);
      if( !cypherIdentSafe(v.t.z, v.t.n) ){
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
    if( peek(p).e == CYPH_TK_LC ){
      rel->pProps = parseAtom(p);
    }
    expect(p, CYPH_TK_RB, "']'");
  }

  /* closing side: '-' or '->' */
  Tok t = next(p);
  if( t.e == CYPH_TK_DASH ){
    rel->eDir = leftArrow ? -1 : 0;
  } else if( t.e == CYPH_TK_ARROW_R ){
    if( leftArrow ){
      cypherParseError(p, "relationship cannot have both '<' and '>'");
      return rel;
    }
    rel->eDir = 1;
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
    /* p = (a)-->(b) */
    Tok v = next(p);
    if( !expect(p, CYPH_TK_EQ, "'(' or '='") ) return pat;
    pat->zPathVar = cypherStrDup(p, v.t.z, v.t.n);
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
    const char *zStart = peek(p).t.z;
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
      if( a.e != CYPH_TK_ID || !cypherIdentSafe(a.t.z, a.t.n) ){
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
  if( accept(p, CYPH_KW_SKIP) ){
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
  if( c==0 ) return 0;
  appendPatternList(p, c);
  if( accept(p, CYPH_KW_WHERE) ){
    c->pWhere = parseExpr(p);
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
  if( a.e != CYPH_TK_ID || !cypherIdentSafe(a.t.z, a.t.n) ){
    cypherParseError(p, "expected alias after UNWIND ... AS");
    return c;
  }
  c->zUnwindAlias = cypherStrDup(p, a.t.z, a.t.n);
  return c;
}
static CypherClause *parseCreate(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_CREATE);
  if( c==0 ) return 0;
  appendPatternList(p, c);
  return c;
}
static CypherClause *parseMerge(CypherParse *p){
  CypherClause *c = newClause(p, CYPH_CLAUSE_MERGE);
  if( c==0 ) return 0;
  c->apPattern = (CypherPattern**)cypherAlloc(p, sizeof(void*));
  c->nPattern = 1;
  c->apPattern[0] = parsePattern(p);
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
    Tok v = next(p);
    if( v.e != CYPH_TK_ID || !cypherIdentSafe(v.t.z, v.t.n) ){
      cypherParseError(p, "expected variable in %s", zWhat);
      return;
    }
    char *zVar = cypherStrDup(p, v.t.z, v.t.n);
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

static CypherClause *parseClause(CypherParse *p){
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

int cypherParse(CypherParse *p){
  p->pAst = (CypherAst*)cypherAlloc(p, sizeof(CypherAst));
  if( p->pAst==0 ) return SQLITE_NOMEM;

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
  return p->rc ? p->rc : SQLITE_OK;
}
