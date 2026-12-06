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

/* Use the same locale-independent conversion as an SQL floating literal. */
int cypherFiniteFloatLiteral(const char *z){
  double value;
  return sqlite3AtoF(z, &value)>0 && !sqlite3IsOverflow(value);
}

/* A JSON number ends at a delimiter, whitespace, or the SQL text's NUL.
** Keep integers exact and use SQLite's real conversion for all other values. */
int cypherJsonNumber(const char *z, int n, sqlite3_int64 *pInt, double *pReal){
  if( sqlite3Atoi64(z, pInt, n, SQLITE_UTF8)==0 ) return 1;
  sqlite3AtoF(z, pReal);
  return 0;
}

int cypherIntFloatCompare(sqlite3_int64 i, double r){
  return sqlite3IntFloatCompare(i, r);
}

/* Read this connection's VFS clock. Ordinary constructors share SQLite's
** timestamp within a step, while .realtime() requests a fresh reading. */
sqlite3_int64 cypherClockMillis(sqlite3_context *ctx, int realtime){
  sqlite3_int64 ms = 0;
  if( !realtime ) return sqlite3StmtCurrentTime(ctx);
  if( sqlite3OsCurrentTimeInt64(sqlite3_context_db_handle(ctx)->pVfs, &ms)!=SQLITE_OK ) return 0;
  return ms;
}

/*
** Replacement for SQLite's parser entry point. Plain SQL goes straight
** to the original parser. Cypher is translated first. As with SQL, one
** call compiles one statement, up to the first ';', and pParse->zTail
** points at the rest, so sqlite3_exec() and the shell can run several
** Cypher statements given in one string.
*/
SQLITE_PRIVATE int sqlite3RunParser(Parse *pParse, const char *zSql){
  char *zXlate = 0;
  char *zErr = 0;
  char *zStmt;
  int rc, n, nExplain;

  /* EXPLAIN [QUERY PLAN] <cypher> explains the translated SQL. */
  nExplain = sqlite3CypherExplainPrefix(zSql);
  if( nExplain==0 && !sqlite3CypherSniffDialect(zSql) ){
    return cypherliteSqlRunParser(pParse, zSql);
  }

  n = nExplain + sqlite3CypherStatementLength(zSql + nExplain);
  zStmt = sqlite3_mprintf("%.*s", n - nExplain, zSql + nExplain);
  if( zStmt==0 ){
    sqlite3OomFault(pParse->db);
    pParse->rc = SQLITE_NOMEM;
    pParse->zTail = zSql + n;
    return 1;
  }
  rc = sqlite3CypherTranslate(pParse->db, zStmt, &zXlate, &zErr);
  sqlite3_free(zStmt);
  if( rc!=SQLITE_OK ){
    sqlite3ErrorMsg(pParse, "%s", zErr ? zErr : "cypher translation failed");
    pParse->rc = rc;
    pParse->zTail = zSql + n;
    sqlite3_free(zErr);
    sqlite3_free(zXlate);
    return 1;
  }
  sqlite3_free(zErr);

  if( nExplain ){
    char *z = sqlite3_mprintf("%.*s%s", nExplain, zSql, zXlate);
    sqlite3_free(zXlate);
    zXlate = z;
    if( z==0 ){
      sqlite3OomFault(pParse->db);
      pParse->rc = SQLITE_NOMEM;
      pParse->zTail = zSql + n;
      return 1;
    }
  }
  rc = cypherliteSqlRunParser(pParse, zXlate);
  sqlite3_free(zXlate);
  pParse->zTail = zSql + n;
  return rc;
}

/* See cypher.h. Defined here, in the amalgamation, so that the library
** exports it as it does the sqlite3_ functions. */
int cypherCsvSetImportDir(sqlite3*, const char*, char**);  /* cypher_csv.c */
SQLITE_API int cypherlite_set_import_dir(sqlite3 *db, const char *zDir){
  char *zErr = 0;
  int rc;
  if( db==0 ) return SQLITE_MISUSE_BKPT;
#ifdef SQLITE_ENABLE_API_ARMOR
  if( !sqlite3SafetyCheckOk(db) ) return SQLITE_MISUSE_BKPT;
#endif
  sqlite3_mutex_enter(db->mutex);
  rc = cypherCsvSetImportDir(db, zDir, &zErr);
  if( rc==SQLITE_OK ){
    sqlite3Error(db, SQLITE_OK);
  }else{
    sqlite3ErrorWithMsg(db, rc, "%s", zErr ? zErr : "cypherlite_set_import_dir() failed");
  }
  sqlite3_free(zErr);
  sqlite3_mutex_leave(db->mutex);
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
