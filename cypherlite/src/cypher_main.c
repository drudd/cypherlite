/*
** Cypherlite: module init, dialect sniffer, arena allocator, and the
** small string buffer used everywhere in the extension.
*/
#include "cypherInt.h"
#include "sqlite3.h"

#include <ctype.h>
#include <limits.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Forward decls from sister translation units. */
int cypherFuncsRegister(sqlite3 *db);

/* ----------------------------------------------------------------- */
/* Arena allocator. All AST nodes live in chunks chained off the      */
/* CypherParse and are released together by cypherParseFree.           */
/* ----------------------------------------------------------------- */

#define CYPHER_ARENA_CHUNK 4096

struct CypherArena {
  CypherArena *pNext;
  size_t used;
  size_t cap;
  char *base;
};

void *cypherAlloc(CypherParse *p, size_t n){
  CypherArena *pA = p->pArena;
  /* Align to 8 bytes. */
  n = (n + 7u) & ~(size_t)7u;
  if( pA==0 || pA->used + n > pA->cap ){
    size_t cap = CYPHER_ARENA_CHUNK;
    if( n + sizeof(CypherArena) > cap ) cap = n + sizeof(CypherArena);
    CypherArena *pNew = (CypherArena*)sqlite3_malloc((int)(cap + sizeof(CypherArena)));
    if( pNew==0 ){
      p->rc = SQLITE_NOMEM;
      return 0;
    }
    pNew->pNext = p->pArena;
    pNew->cap = cap;
    pNew->used = 0;
    pNew->base = (char*)(pNew+1);
    p->pArena = pNew;
    pA = pNew;
  }
  void *ret = pA->base + pA->used;
  pA->used += n;
  memset(ret, 0, n);
  return ret;
}

char *cypherStrDup(CypherParse *p, const char *z, int n){
  if( z==0 ) return 0;
  if( n<0 ) n = (int)strlen(z);
  char *out = (char*)cypherAlloc(p, (size_t)n + 1);
  if( out==0 ) return 0;
  memcpy(out, z, n);
  out[n] = 0;
  return out;
}

void cypherParseInit(CypherParse *p, sqlite3 *db, const char *zSrc){
  memset(p, 0, sizeof(*p));
  p->db = db;
  p->zSrc = zSrc;
  p->zCursor = zSrc;
  p->iLine = 1;
  p->iCol = 1;
}

void cypherParseFree(CypherParse *p){
  CypherArena *pA = p->pArena;
  while( pA ){
    CypherArena *pNext = pA->pNext;
    sqlite3_free(pA);
    pA = pNext;
  }
  p->pArena = 0;
  if( p->zErrMsg ){
    sqlite3_free(p->zErrMsg);
    p->zErrMsg = 0;
  }
}

/* Error categories, as in openCypher's TCK. A message that does not start
** with one of them is a SyntaxError (a compile-time error). */
static const char *const azErrType[] = {
  "SyntaxError", "SemanticError", "TypeError", "ArgumentError", "ArithmeticError",
  "EntityNotFound", "ConstraintVerificationFailed", "ParameterMissing",
  "ProcedureError", 0
};

void cypherParseError(CypherParse *p, const char *zFmt, ...){
  char *zMsg;
  int i, bTyped = 0;
  if( p->zErrMsg ) return; /* keep first error */
  va_list ap;
  va_start(ap, zFmt);
  zMsg = sqlite3_vmprintf(zFmt, ap);
  va_end(ap);
  for(i=0; zMsg && azErrType[i]; i++){
    int n = (int)strlen(azErrType[i]);
    if( strncmp(zMsg, azErrType[i], n)==0 && zMsg[n]==':' ) bTyped = 1;
  }
  if( zMsg && !bTyped ){
    p->zErrMsg = sqlite3_mprintf("SyntaxError: %s", zMsg);
    sqlite3_free(zMsg);
  }else{
    p->zErrMsg = zMsg;
  }
  if( p->rc==0 ) p->rc = SQLITE_ERROR;
  p->nErr++;
}

/* ----------------------------------------------------------------- */
/* String builder used by the translator output and by error msgs.    */
/* ----------------------------------------------------------------- */

void cypherStrInit(CypherStr *p){
  memset(p, 0, sizeof(*p));
}

static int cypherStrGrow(CypherStr *p, int need){
  size_t req, nNew, cap;
  char *zNew;
  if( p->oom ) return 1;
  if( need<0 ) return 1;
  if( p->nMax>0 && (need>p->nMax || p->n>p->nMax-need) ){
    p->oom = 2;
    return 1;
  }
  req = (size_t)p->n + (size_t)need + 1;
  if( req<=(size_t)p->nAlloc ) return 0;
  cap = p->nMax>0 ? (size_t)p->nMax + 1 : (size_t)INT_MAX;
  if( req>cap ){ p->oom = p->nMax>0 ? 2 : 1; return 1; }
  nNew = p->nAlloc ? (size_t)p->nAlloc : 128;
  while( nNew<req ){
    if( nNew >= cap/2 ){ nNew = cap; break; }
    nNew *= 2;
  }
  zNew = (char*)sqlite3_realloc(p->z, (int)nNew);
  if( zNew==0 ){ p->oom = 1; return 1; }
  p->z = zNew;
  p->nAlloc = (int)nNew;
  return 0;
}

void cypherStrAppend(CypherStr *p, const char *z, int n){
  if( z==0 || p->oom ) return;
  if( n<0 ){
    size_t len = strlen(z);
    if( len>(size_t)INT_MAX ){ p->oom = p->nMax>0 ? 2 : 1; return; }
    n = (int)len;
  }
  if( n==0 ) return;
  if( cypherStrGrow(p, n) ) return;
  memcpy(p->z + p->n, z, (size_t)n);
  p->n += n;
  p->z[p->n] = 0;
}

void cypherStrAppendf(CypherStr *p, const char *zFmt, ...){
  va_list ap;
  char *z;
  if( p->oom ) return;
  va_start(ap, zFmt);
  z = sqlite3_vmprintf(zFmt, ap);
  va_end(ap);
  if( z==0 ){ p->oom = 1; return; }
  cypherStrAppend(p, z, -1);
  sqlite3_free(z);
}

/*
** Append an SQL string literal, doubling embedded single quotes.
*/
void cypherStrAppendQuoted(CypherStr *p, const char *z, int n){
  if( n<0 ) n = (int)strlen(z);
  cypherStrAppend(p, "'", 1);
  int i;
  for(i=0; i<n; i++){
    if( z[i]=='\'' ) cypherStrAppend(p, "'", 1);
    cypherStrAppend(p, z+i, 1);
  }
  cypherStrAppend(p, "'", 1);
}

char *cypherStrTake(CypherStr *p){
  char *z = p->z;
  p->z = 0;
  p->n = p->nAlloc = 0;
  return z;
}

void cypherStrFree(CypherStr *p){
  sqlite3_free(p->z);
  p->z = 0;
  p->n = p->nAlloc = 0;
  p->oom = 0;
}

/* ----------------------------------------------------------------- */
/* Identifier safety: only [A-Za-z_][A-Za-z0-9_]* are accepted as     */
/* labels, types, variables, and property keys. The translator inlines */
/* these into SQL text, so this check is also our defense against     */
/* SQL injection coming from inside Cypher source.                    */
/* ----------------------------------------------------------------- */
int cypherIdentSafe(const char *z, int n){
  if( z==0 || n<=0 ) return 0;
  if( !(isalpha((unsigned char)z[0]) || z[0]=='_') ) return 0;
  int i;
  for(i=1; i<n; i++){
    unsigned char c = (unsigned char)z[i];
    if( !isalnum(c) && c!='_' ) return 0;
  }
  return 1;
}

/* ----------------------------------------------------------------- */
/* Dialect sniffer. Look at the leading non-whitespace, non-comment   */
/* token. If it matches a Cypher reserved word, route to the          */
/* translator. Be careful with CREATE which is shared between SQL and  */
/* Cypher: we look at the next non-trivial token to disambiguate.     */
/* ----------------------------------------------------------------- */

static int isWS(int c){ return c==' '||c=='\t'||c=='\r'||c=='\n'; }

static const char *skipTriviaForward(const char *z){
  for(;;){
    while( z[0] && isWS((unsigned char)z[0]) ) z++;
    if( z[0]=='-' && z[1]=='-' ){
      while( z[0] && z[0]!='\n' ) z++;
      continue;
    }
    if( z[0]=='/' && z[1]=='/' ){
      while( z[0] && z[0]!='\n' ) z++;
      continue;
    }
    if( z[0]=='/' && z[1]=='*' ){
      z += 2;
      while( z[0] && !(z[0]=='*' && z[1]=='/') ) z++;
      if( z[0] ) z += 2;
      continue;
    }
    break;
  }
  return z;
}

static int icmp(const char *z, int n, const char *kw){
  int i;
  int klen = (int)strlen(kw);
  if( n != klen ) return 0;
  for(i=0; i<n; i++){
    unsigned char a = (unsigned char)z[i];
    unsigned char b = (unsigned char)kw[i];
    if( a>='a' && a<='z' ) a -= 32;
    if( a != b ) return 0;
  }
  return 1;
}

static const char *readIdent(const char *z, int *pn){
  const char *zStart = z;
  if( !(isalpha((unsigned char)z[0]) || z[0]=='_') ){
    *pn = 0;
    return zStart;
  }
  while( isalnum((unsigned char)z[0]) || z[0]=='_' ) z++;
  *pn = (int)(z - zStart);
  return zStart;
}

/* Like readIdent(), but a `quoted` name is read whole, backticks
** included, so it never matches a keyword. */
static const char *readName(const char *z, int *pn){
  if( z[0]=='`' ){
    const char *zEnd = strchr(z+1, '`');
    *pn = zEnd ? (int)(zEnd + 1 - z) : 0;
    return z;
  }
  return readIdent(z, pn);
}

/*
** z points just after a leading WITH. Return 1 if what follows is an SQL
** common table expression, "WITH [RECURSIVE] name [(columns)] AS
** [[NOT] MATERIALIZED] (", which Cypher's "WITH expr AS alias" never is.
*/
static int looksLikeSqlCte(const char *z){
  int n;
  const char *id;
  z = skipTriviaForward(z);
  id = readIdent(z, &n);
  if( n>0 && icmp(id,n,"RECURSIVE") ) return 1;
  /* CTE name: identifier or quoted identifier */
  if( z[0]=='"' || z[0]=='[' || z[0]=='`' ){
    char cEnd = z[0]=='[' ? ']' : z[0];
    z++;
    while( z[0] && z[0]!=cEnd ) z++;
    if( z[0]==0 ) return 0;
    z++;
  }else{
    if( n==0 ) return 0;
    z += n;
  }
  z = skipTriviaForward(z);
  if( z[0]=='(' ){
    /* column list */
    while( z[0] && z[0]!=')' ) z++;
    if( z[0]==0 ) return 0;
    z = skipTriviaForward(z+1);
  }
  id = readIdent(z, &n);
  if( n==0 || !icmp(id,n,"AS") ) return 0;
  z = skipTriviaForward(z+n);
  id = readIdent(z, &n);
  if( n>0 && icmp(id,n,"NOT") ){
    z = skipTriviaForward(z+n);
    id = readIdent(z, &n);
  }
  if( n>0 && icmp(id,n,"MATERIALIZED") ){
    z = skipTriviaForward(z+n);
  }
  return z[0]=='(';
}

int sqlite3CypherSniffDialect(const char *zSql){
  if( zSql==0 ) return 0;
  const char *z = skipTriviaForward(zSql);
  int n;
  const char *id = readIdent(z, &n);
  if( n==0 ) return 0;

  /* WITH starts both Cypher queries and SQL common table expressions. */
  if( icmp(id,n,"WITH") ){
    return !looksLikeSqlCte(z + n);
  }

  /* DROP CONSTRAINT, and Cypher's DROP INDEX name IF EXISTS. */
  if( icmp(id,n,"DROP") ){
    const char *z2 = skipTriviaForward(z + n);
    int n2;
    const char *id2 = readIdent(z2, &n2);
    if( n2>0 && (icmp(id2,n2,"CONSTRAINT") || icmp(id2,n2,"PROPERTY")) ) return 1;
    if( n2>0 && icmp(id2,n2,"INDEX") ){
      const char *z3 = skipTriviaForward(z2 + n2);
      int n3;
      const char *id3 = readName(z3, &n3);
      if( n3==0 || icmp(id3,n3,"IF") ) return 0;
      z3 = skipTriviaForward(z3 + n3);
      id3 = readIdent(z3, &n3);
      return n3>0 && icmp(id3,n3,"IF");
    }
    return 0;
  }

  /* Unconditionally-Cypher leaders. */
  if( icmp(id,n,"MATCH")
   || icmp(id,n,"CALL")
   || icmp(id,n,"FOREACH")
   || icmp(id,n,"OPTIONAL")
   || icmp(id,n,"MANDATORY")
   || icmp(id,n,"CYPHER")
   || icmp(id,n,"PROFILE")
   || icmp(id,n,"MERGE")
   || icmp(id,n,"UNWIND")
   || icmp(id,n,"RETURN")
   || icmp(id,n,"DETACH")
   || icmp(id,n,"NODETACH")
   || icmp(id,n,"FILTER")
   || icmp(id,n,"REMOVE")
  ){
    return 1;
  }

  /* LOAD CSV. SQL has no LOAD statement. */
  if( icmp(id,n,"LOAD") ){
    const char *z2 = skipTriviaForward(z + n);
    int n2;
    const char *id2 = readIdent(z2, &n2);
    return n2>0 && icmp(id2,n2,"CSV");
  }

  /* SQL INSERT INTO and INSERT OR stay with SQLite. */
  if( icmp(id,n,"INSERT") ) return skipTriviaForward(z+n)[0]=='(';

  /* CREATE is ambiguous. Peek at the next token. */
  if( icmp(id,n,"CREATE") ){
    const char *z2 = skipTriviaForward(z + n);
    int n2;
    const char *id2 = readIdent(z2, &n2);
    if( n2>0 ){
      /* Cypher's CREATE CONSTRAINT, and CREATE INDEX ... FOR (...). */
      if( icmp(id2,n2,"CONSTRAINT") || icmp(id2,n2,"PROPERTY") ) return 1;
      if( icmp(id2,n2,"INDEX") ){
        const char *z3 = z2 + n2;
        int k, n3;
        for(k=0; k<6; k++){
          const char *id3;
          z3 = skipTriviaForward(z3);
          id3 = readName(z3, &n3);
          if( n3==0 ) return 0;
          if( icmp(id3,n3,"FOR") ) return 1;
          if( icmp(id3,n3,"ON") ) return 0;
          z3 += n3;
        }
        return 0;
      }
      /* SQL DDL keywords keep us in SQL land. */
      if( icmp(id2,n2,"TABLE")
       || icmp(id2,n2,"UNIQUE")
       || icmp(id2,n2,"VIEW")
       || icmp(id2,n2,"TRIGGER")
       || icmp(id2,n2,"VIRTUAL")
       || icmp(id2,n2,"TEMP")
       || icmp(id2,n2,"TEMPORARY")
       || icmp(id2,n2,"IF")
      ){
        return 0;
      }
      /* Anything else after CREATE (a bare label, a variable) is Cypher. */
      return 1;
    }
    /* CREATE ( ... ) is Cypher. */
    if( z2[0]=='(' || z2[0]==':' ) return 1;
    return 0;
  }

  /* SET is ambiguous (SET in SQLite is for "PRAGMA-like" but actually SQLite
  ** has no SET statement at top level; still, be safe and only call SET
  ** Cypher when followed by an identifier-with-dot-or-equals pattern that
  ** smells like Cypher. For now: top-level SET is always Cypher because
  ** SQLite has no SET statement. */
  if( icmp(id,n,"SET") ) return 1;

  /* DELETE is ambiguous with SQL DELETE. SQL DELETE always uses FROM next;
  ** Cypher DELETE takes an expression directly. */
  if( icmp(id,n,"DELETE") ){
    const char *z2 = skipTriviaForward(z + n);
    int n2;
    const char *id2 = readIdent(z2, &n2);
    if( n2>0 && icmp(id2,n2,"FROM") ) return 0;
    return 1;
  }

  return 0;
}

/* Equivalent identifier table for the lexer/parser. */
int cypherKeywordCode(const char *z, int n){
  unsigned char c0;
  if( n<2 || n>10 ) return 0;
  c0 = (unsigned char)z[0];
  if( c0>='a' && c0<='z' ) c0 -= 32;
  switch( n ){
    case 2:
      if( c0=='A' && icmp(z,2,"AS") ) return CYPH_KW_AS;
      if( c0=='B' && icmp(z,2,"BY") ) return CYPH_KW_BY;
      if( c0=='I' ){
        if( icmp(z,2,"IN") ) return CYPH_KW_IN;
        if( icmp(z,2,"IS") ) return CYPH_KW_IS;
      }
      if( c0=='O' ){
        if( icmp(z,2,"OR") ) return CYPH_KW_OR;
        if( icmp(z,2,"ON") ) return CYPH_KW_ON;
      }
      return 0;
    case 3:
      if( c0=='A' ){
        if( icmp(z,3,"AND") ) return CYPH_KW_AND;
        if( icmp(z,3,"ASC") ) return CYPH_KW_ASC;
        if( icmp(z,3,"ALL") ) return CYPH_KW_ALL;
      }
      if( c0=='E' && icmp(z,3,"END") ) return CYPH_KW_END;
      if( c0=='N' && icmp(z,3,"NOT") ) return CYPH_KW_NOT;
      if( c0=='S' && icmp(z,3,"SET") ) return CYPH_KW_SET;
      if( c0=='X' && icmp(z,3,"XOR") ) return CYPH_KW_XOR;
      return 0;
    case 4:
      if( c0=='C' && icmp(z,4,"CASE") ) return CYPH_KW_CASE;
      if( c0=='D' && icmp(z,4,"DESC") ) return CYPH_KW_DESC;
      if( c0=='E' ){
        if( icmp(z,4,"ELSE") ) return CYPH_KW_ELSE;
        if( icmp(z,4,"ENDS") ) return CYPH_KW_ENDS;
      }
      if( c0=='N' && icmp(z,4,"NULL") ) return CYPH_KW_NULL;
      if( c0=='S' && icmp(z,4,"SKIP") ) return CYPH_KW_SKIP;
      if( c0=='T' ){
        if( icmp(z,4,"TRUE") ) return CYPH_KW_TRUE;
        if( icmp(z,4,"THEN") ) return CYPH_KW_THEN;
      }
      if( c0=='W' ){
        if( icmp(z,4,"WITH") ) return CYPH_KW_WITH;
        if( icmp(z,4,"WHEN") ) return CYPH_KW_WHEN;
      }
      return 0;
    case 5:
      if( c0=='F' && icmp(z,5,"FALSE") ) return CYPH_KW_FALSE;
      if( c0=='L' && icmp(z,5,"LIMIT") ) return CYPH_KW_LIMIT;
      if( c0=='M' ){
        if( icmp(z,5,"MATCH") ) return CYPH_KW_MATCH;
        if( icmp(z,5,"MERGE") ) return CYPH_KW_MERGE;
      }
      if( c0=='O' && icmp(z,5,"ORDER") ) return CYPH_KW_ORDER;
      if( c0=='U' && icmp(z,5,"UNION") ) return CYPH_KW_UNION;
      if( c0=='W' && icmp(z,5,"WHERE") ) return CYPH_KW_WHERE;
      return 0;
    case 6:
      if( c0=='C' && icmp(z,6,"CREATE") ) return CYPH_KW_CREATE;
      if( c0=='D' ){
        if( icmp(z,6,"DELETE") ) return CYPH_KW_DELETE;
        if( icmp(z,6,"DETACH") ) return CYPH_KW_DETACH;
      }
      if( c0=='R' ){
        if( icmp(z,6,"RETURN") ) return CYPH_KW_RETURN;
        if( icmp(z,6,"REMOVE") ) return CYPH_KW_REMOVE;
      }
      if( c0=='S' && icmp(z,6,"STARTS") ) return CYPH_KW_STARTS;
      if( c0=='U' && icmp(z,6,"UNWIND") ) return CYPH_KW_UNWIND;
      return 0;
    case 8:
      if( c0=='C' && icmp(z,8,"CONTAINS") ) return CYPH_KW_CONTAINS;
      if( c0=='D' && icmp(z,8,"DISTINCT") ) return CYPH_KW_DISTINCT;
      if( c0=='O' && icmp(z,8,"OPTIONAL") ) return CYPH_KW_OPTIONAL;
      return 0;
    case 9:
      if( c0=='A' && icmp(z,9,"ASCENDING") ) return CYPH_KW_ASCENDING;
      return 0;
    case 10:
      if( c0=='D' && icmp(z,10,"DESCENDING") ) return CYPH_KW_DESCENDING;
      return 0;
  }
  return 0;
}

int cypherIsCypherKeyword(const char *z, int n){
  return cypherKeywordCode(z, n) != 0;
}

/* ----------------------------------------------------------------- */
/* Per-connection state.                                              */
/* ----------------------------------------------------------------- */

static const char zConnKey[] = "org.cypherlite.connection";

void cypherConnClearIdx(CypherConn *pConn){
  int i;
  if( pConn==0 ) return;
  for(i=0; i<pConn->nIdx; i++){
    sqlite3_free(pConn->aIdx[i].zName);
    sqlite3_free(pConn->aIdx[i].zScope);
    sqlite3_free(pConn->aIdx[i].zProp);
  }
  sqlite3_free(pConn->aIdx);
  pConn->aIdx = 0;
  pConn->nIdx = 0;
}

static void freeConn(void *p){
  CypherConn *pConn = (CypherConn*)p;
  sqlite3_free(pConn->zPropCols);
  sqlite3_free(pConn->zSchemaSig);
  cypherConnClearIdx(pConn);
  sqlite3_free(pConn->zImportDir);
  sqlite3_free(pConn);
}

CypherConn *cypherConnGet(sqlite3 *db){
  return (CypherConn*)sqlite3_get_clientdata(db, zConnKey);
}

static int initConn(sqlite3 *db){
  static const char hex[] = "0123456789abcdef";
  unsigned char aRand[16];
  int i;
  CypherConn *p;
  if( cypherConnGet(db) ) return SQLITE_OK;
  p = (CypherConn*)sqlite3_malloc(sizeof(*p));
  if( p==0 ) return SQLITE_NOMEM;
  memset(p, 0, sizeof(*p));
  sqlite3_randomness(sizeof(aRand), aRand);
  for(i=0; i<(int)sizeof(aRand); i++){
    p->zExecToken[i*2]   = hex[aRand[i]>>4];
    p->zExecToken[i*2+1] = hex[aRand[i]&0xf];
  }
  return sqlite3_set_clientdata(db, zConnKey, p, freeConn);
}

int sqlite3CypherExplainPrefix(const char *zSql){
  const char *z, *id;
  int n;
  if( zSql==0 ) return 0;
  z = skipTriviaForward(zSql);
  id = readIdent(z, &n);
  if( n==0 || !icmp(id,n,"EXPLAIN") ) return 0;
  z = skipTriviaForward(z+n);
  id = readIdent(z, &n);
  if( n>0 && icmp(id,n,"QUERY") ){
    const char *z2 = skipTriviaForward(z+n);
    id = readIdent(z2, &n);
    if( n==0 || !icmp(id,n,"PLAN") ) return 0;
    z = skipTriviaForward(z2+n);
  }
  if( !sqlite3CypherSniffDialect(z) ) return 0;
  return (int)(z - zSql);
}

int sqlite3CypherStatementLength(const char *zCypher){
  const char *z = zCypher;
  while( z && *z ){
    char c = *z;
    if( c=='\'' || c=='"' || c=='`' ){
      /* string or quoted name; backslash escapes in strings */
      z++;
      while( *z && *z!=c ){
        if( *z=='\\' && c!='`' && z[1] ) z++;
        z++;
      }
      if( *z ) z++;
      continue;
    }
    if( c=='/' && z[1]=='/' ){
      while( *z && *z!='\n' ) z++;
      continue;
    }
    if( c=='/' && z[1]=='*' ){
      z += 2;
      while( *z && !(z[0]=='*' && z[1]=='/') ) z++;
      if( *z ) z += 2;
      continue;
    }
    if( c==';' ) return (int)(z - zCypher) + 1;
    z++;
  }
  return z ? (int)(z - zCypher) : 0;
}

int cypherCountStatements(const char *zSql){
  int n = 0;
  int bPending = 0;   /* non-space text since the last ';' */
  const char *z = zSql;
  while( z && *z ){
    char c = *z;
    if( c=='\'' || c=='"' || c=='`' || c=='[' ){
      char cEnd = c=='[' ? ']' : c;
      bPending = 1;
      z++;
      while( *z ){
        if( *z==cEnd ){
          if( cEnd!=']' && z[1]==cEnd ){ z += 2; continue; }
          break;
        }
        z++;
      }
      if( *z ) z++;
      continue;
    }
    if( c==';' ){
      if( bPending ) n++;
      bPending = 0;
    }else if( !isspace((unsigned char)c) ){
      bPending = 1;
    }
    z++;
  }
  if( bPending ) n++;
  return n;
}

/* ----------------------------------------------------------------- */
/* Top-level translate entry point used from cypher_hook.c.            */
/* ----------------------------------------------------------------- */

int sqlite3CypherTranslate(
  sqlite3 *db,
  const char *zCypher,
  char **pzSqlOut,
  char **pzErrOut
){
  *pzSqlOut = 0;
  if( pzErrOut ) *pzErrOut = 0;

  int rc = cypherEnsureSchema(db);
  if( rc!=SQLITE_OK ){
    if( pzErrOut ){
      if( cypherConnGet(db)==0 ){
        /* sqlite3CypherInit() did not run for this connection, for example
        ** because the application called sqlite3_reset_auto_extension() */
        *pzErrOut = sqlite3_mprintf("Cypherlite is not initialized on this connection"
            " (its auto-extension did not run; call sqlite3CypherInit())");
      }else{
        *pzErrOut = sqlite3_mprintf("cypher: cannot bootstrap graph schema (rc=%d)", rc);
      }
    }
    return rc;
  }

  CypherParse parse;
  cypherParseInit(&parse, db, zCypher);

  {
    CypherStr schemaSql;
    cypherStrInit(&schemaSql);
    if( cypherParseSchema(&parse, &schemaSql) ){
      if( parse.rc==0 && !schemaSql.oom ){
        *pzSqlOut = cypherStrTake(&schemaSql);
        rc = SQLITE_OK;
      }else{
        rc = parse.rc ? parse.rc : SQLITE_NOMEM;
        if( pzErrOut && parse.zErrMsg ) *pzErrOut = sqlite3_mprintf("%s", parse.zErrMsg);
      }
      cypherStrFree(&schemaSql);
      cypherParseFree(&parse);
      return rc;
    }
  }
  rc = cypherParse(&parse);
  if( rc==SQLITE_OK ){
    CypherStr out;
    cypherStrInit(&out);
    rc = cypherTranslate(&parse, &out);
    if( rc==SQLITE_OK && !out.oom ){
      *pzSqlOut = cypherStrTake(&out);
      /* The translator returns exactly one SQL statement: a SELECT for a
      ** read, or for a write a statement that runs the generated script
      ** through cypher_exec() (see cypher_translate.c). */
      if( *pzSqlOut==0 ){
        /* empty translation -- emit a no-op SELECT so prepare succeeds */
        *pzSqlOut = sqlite3_mprintf("SELECT 1 WHERE 0");
      }
    } else {
      cypherStrFree(&out);
      if( parse.zErrMsg && pzErrOut ){
        *pzErrOut = sqlite3_mprintf("%s", parse.zErrMsg);
      }
    }
  } else if( pzErrOut && parse.zErrMsg ){
    *pzErrOut = sqlite3_mprintf("%s", parse.zErrMsg);
  }

  cypherParseFree(&parse);
  return rc;
}

/*
** Parse zCypher without translating it: SQLITE_OK if it is valid Cypher
** syntax that Cypherlite understands, else an error with *pzErrOut set.
*/
int sqlite3CypherParseOnly(sqlite3 *db, const char *zCypher, char **pzErrOut){
  CypherParse parse;
  CypherStr schemaSql;
  int rc;
  *pzErrOut = 0;
  cypherParseInit(&parse, db, zCypher);
  cypherStrInit(&schemaSql);
  if( cypherParseSchema(&parse, &schemaSql) ){
    rc = parse.rc;
  }else{
    rc = cypherParse(&parse);
  }
  if( rc!=SQLITE_OK && parse.zErrMsg ){
    *pzErrOut = sqlite3_mprintf("%s", parse.zErrMsg);
  }
  cypherStrFree(&schemaSql);
  cypherParseFree(&parse);
  return rc;
}

/* ----------------------------------------------------------------- */
/* Module init. Registers helper SQL functions and ensures the graph  */
/* schema is reachable. Called from sqlite3BuiltinExtensions[].        */
/* ----------------------------------------------------------------- */

int sqlite3CypherInit(sqlite3 *db){
  int rc = cypherFuncsRegister(db);
  if( rc==SQLITE_OK ) rc = initConn(db);
  return rc;
}
