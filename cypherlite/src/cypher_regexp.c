/*
** Cypherlite: the regexp() SQL function, used for Cypher's =~ operator.
**
** This compiles SQLite's own regexp extension, sqlite/ext/misc/regexp.c,
** unchanged, as part of the library. Its entry point is renamed so that it
** does not clash with the copy that the SQLite shell includes.
*/
#define SQLITE_CORE 1
#include "cypherInt.h"
#include "sqlite3.h"
#define sqlite3_regexp_init cypherliteRegexpCoreInit
#include "../../sqlite/ext/misc/regexp.c"

static int reIsCypherStr(sqlite3_value *v){
  return sqlite3_value_type(v)==SQLITE_TEXT
      && sqlite3_value_subtype(v)!=74
      && !cypherIsTemporal(v)
      && !cypherIsNaN(v);
}

/* cypher_regex(str, pattern): whole-string Cypher =~ matching. Returns NULL
** unless both operands are plain strings, and caches the compiled NFA. */
static void fnCypherRegex(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  ReCompiled *pRe;
  const unsigned char *zStr;
  int setAux = 0;
  (void)argc;
  if( !reIsCypherStr(argv[0]) || !reIsCypherStr(argv[1]) ) return;
  pRe = sqlite3_get_auxdata(ctx, 1);
  if( pRe==0 ){
    int mxLen = re_maxlen(ctx);
    const char *zPat = (const char*)sqlite3_value_text(argv[1]);
    int nPat = sqlite3_value_bytes(argv[1]);
    const char *zErr;
    if( zPat==0 ) return;
    if( nPat>mxLen || nPat+4>mxLen ){
      zErr = "REGEXP pattern too big";
    }else{
      char *zWrap = (char*)sqlite3_malloc(nPat + 5);
      if( zWrap==0 ){ sqlite3_result_error_nomem(ctx); return; }
      zWrap[0] = '^'; zWrap[1] = '(';
      memcpy(zWrap+2, zPat, (size_t)nPat);
      zWrap[nPat+2] = ')'; zWrap[nPat+3] = '$'; zWrap[nPat+4] = 0;
      zErr = re_compile(&pRe, zWrap, re_maxnfa(mxLen), 0);
      sqlite3_free(zWrap);
    }
    if( zErr ){
      re_free(pRe);
      sqlite3_result_error(ctx, zErr, -1);
      return;
    }
    if( pRe==0 ){ sqlite3_result_error_nomem(ctx); return; }
    setAux = 1;
  }
  zStr = (const unsigned char*)sqlite3_value_text(argv[0]);
  if( zStr!=0 ){
    sqlite3_result_int(ctx, re_match(pRe, zStr, -1));
  }
  if( setAux ){
    sqlite3_set_auxdata(ctx, 1, pRe, re_free_voidptr);
  }
}

int cypherliteRegexpInit(sqlite3 *db, char **pzErr, const sqlite3_api_routines *pApi){
  int rc = cypherliteRegexpCoreInit(db, pzErr, pApi);
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_regex", 2,
            SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_DETERMINISTIC|SQLITE_SUBTYPE,
            0, fnCypherRegex, 0, 0);
  }
  return rc;
}
