/*
** 2026 December 4
**
** Cypherlite glue between the SQLite amalgamation and the Cypher
** front-end.
**
** This file is NOT compiled on its own. tool/mkcypherlite.tcl appends it
** to a copy of the SQLite amalgamation (sqlite3.c) after renaming the
** amalgamation's definition of sqlite3RunParser() to
** cypherliteSqlRunParser(). Because the amalgamation is a single
** translation unit, every internal caller of sqlite3RunParser() then
** reaches the function below, which recognizes Cypher text, translates
** it to SQL, and hands the SQL to SQLite's own parser.
**
** This keeps the sqlite/ directory an unmodified copy of upstream SQLite:
** all Cypherlite integration happens on the generated amalgamation.
*/

/*
** Replacement for SQLite's parser entry point. Plain SQL goes straight
** to the original parser. Cypher is translated first; since a Cypher
** statement consumes the whole input, pParse->zTail is moved to the end
** of the original text.
*/
SQLITE_PRIVATE int sqlite3RunParser(Parse *pParse, const char *zSql){
  char *zXlate = 0;
  char *zErr = 0;
  int rc;

  if( !sqlite3CypherSniffDialect(zSql) ){
    return cypherliteSqlRunParser(pParse, zSql);
  }

  rc = sqlite3CypherTranslate(pParse->db, zSql, &zXlate, &zErr);
  if( rc!=SQLITE_OK ){
    sqlite3ErrorMsg(pParse, "%s", zErr ? zErr : "cypher translation failed");
    pParse->rc = rc;
    pParse->zTail = zSql + strlen(zSql);
    sqlite3_free(zErr);
    sqlite3_free(zXlate);
    return 1;
  }
  sqlite3_free(zErr);

  rc = cypherliteSqlRunParser(pParse, zXlate);
  sqlite3_free(zXlate);
  pParse->zTail = zSql + strlen(zSql);
  return rc;
}

/*
** Auto-extension entry point: registers the Cypher helper functions on
** every new database connection.
*/
static int cypherliteAutoExt(
  sqlite3 *db,
  char **pzErrMsg,
  const sqlite3_api_routines *pApi
){
  (void)pzErrMsg;
  (void)pApi;
  return sqlite3CypherInit(db);
}

/*
** Called by sqlite3_initialize() through the SQLITE_EXTRA_INIT hook that
** tool/mkcypherlite.tcl defines at the top of cypherlite.c. To run your
** own extra initialization as well, compile with
** -DCYPHERLITE_EXTRA_INIT=yourFunction.
*/
int cypherliteExtraInit(const char *zUnused){
  int rc;
#ifdef CYPHERLITE_EXTRA_INIT
  {
    int CYPHERLITE_EXTRA_INIT(const char*);
    rc = CYPHERLITE_EXTRA_INIT(zUnused);
    if( rc!=SQLITE_OK ) return rc;
  }
#endif
  (void)zUnused;
  rc = sqlite3_auto_extension((void(*)(void))cypherliteAutoExt);
  return rc;
}
