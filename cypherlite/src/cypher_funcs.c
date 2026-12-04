/*
** Cypherlite: scalar SQL helper functions emitted into translated SQL.
**
** Keeping the JSON manipulation behind named functions makes generated
** SQL easier to read in EXPLAIN output and decouples the translator
** from the exact JSON1 surface.
**
**   cypher_has_label(labels_json, 'Label')  -> 1 if Label is in the array
**   cypher_prop(properties_json, '$.key')   -> property value (NULL if missing)
**   cypher_labels(labels_json)              -> the labels array (passthrough)
**   cypher_type(rel_type)                   -> the relationship type string
**   cypher_id(id)                           -> identity (passthrough; kept
**                                              as a separate name so the
**                                              translator can swap it if
**                                              storage changes)
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <string.h>

static void fnHasLabel(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( argc!=2 ){
    sqlite3_result_error(ctx, "cypher_has_label(labels, name) takes 2 args", -1);
    return;
  }
  const char *zLabels = (const char*)sqlite3_value_text(argv[0]);
  const char *zName   = (const char*)sqlite3_value_text(argv[1]);
  if( zLabels==0 || zName==0 ){
    sqlite3_result_int(ctx, 0);
    return;
  }
  /* Defer to JSON1 via sqlite3_exec for correctness.
  ** A simple substring search would misfire on labels that are prefixes
  ** of each other (e.g. "Person" vs "PersonGroup"). Use a sub-statement. */
  sqlite3 *db = sqlite3_context_db_handle(ctx);
  sqlite3_stmt *pStmt = 0;
  const char *zSql =
    "SELECT 1 FROM json_each(?1) WHERE value = ?2 LIMIT 1";
  if( sqlite3_prepare_v2(db, zSql, -1, &pStmt, 0)!=SQLITE_OK ){
    sqlite3_result_int(ctx, 0);
    return;
  }
  sqlite3_bind_text(pStmt, 1, zLabels, -1, SQLITE_STATIC);
  sqlite3_bind_text(pStmt, 2, zName, -1, SQLITE_STATIC);
  int found = 0;
  if( sqlite3_step(pStmt)==SQLITE_ROW ) found = 1;
  sqlite3_finalize(pStmt);
  sqlite3_result_int(ctx, found);
}

static void fnProp(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( argc!=2 ){
    sqlite3_result_error(ctx, "cypher_prop(json, path) takes 2 args", -1);
    return;
  }
  sqlite3 *db = sqlite3_context_db_handle(ctx);
  sqlite3_stmt *pStmt = 0;
  if( sqlite3_prepare_v2(db, "SELECT json_extract(?1, ?2)", -1, &pStmt, 0)!=SQLITE_OK ){
    sqlite3_result_null(ctx);
    return;
  }
  sqlite3_bind_value(pStmt, 1, argv[0]);
  sqlite3_bind_value(pStmt, 2, argv[1]);
  if( sqlite3_step(pStmt)==SQLITE_ROW ){
    sqlite3_result_value(ctx, sqlite3_column_value(pStmt, 0));
  } else {
    sqlite3_result_null(ctx);
  }
  sqlite3_finalize(pStmt);
}

static void fnPassthroughText(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( argc!=1 ){
    sqlite3_result_null(ctx);
    return;
  }
  sqlite3_result_value(ctx, argv[0]);
}

/*
** cypher_exec(TOKEN, SCRIPT): run SCRIPT, a sequence of SQL statements that
** the translator generated for one Cypher write, as a single unit.
**
** Only the translator can call it: TOKEN must equal this connection's
** random exec token, and SQLITE_DIRECTONLY keeps it out of triggers and
** views. Returns 0.
**
** The translator calls it from the WHERE clause of an INSERT statement, so
** the script runs while that statement is executing. If any statement in
** the script fails, the error aborts the INSERT, and SQLite rolls back
** everything done since the INSERT started, including the script's earlier
** statements. (A SAVEPOINT cannot be used here: SQLite does not allow one
** to be opened while a write statement is running.)
*/
static void fnExec(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3 *db = sqlite3_context_db_handle(ctx);
  CypherConn *pConn = cypherConnGet(db);
  const char *zToken = (const char*)sqlite3_value_text(argv[0]);
  const char *zScript = (const char*)sqlite3_value_text(argv[1]);
  char *zErr = 0;
  int rc;
  (void)argc;
  if( pConn==0 || zToken==0 || strcmp(zToken, pConn->zExecToken)!=0 ){
    sqlite3_result_error(ctx, "cypher_exec() is internal to Cypherlite", -1);
    return;
  }
  if( zScript==0 ){
    sqlite3_result_int(ctx, 0);
    return;
  }
  rc = sqlite3_exec(db, zScript, 0, 0, &zErr);
  if( rc!=SQLITE_OK ){
    sqlite3_result_error(ctx, zErr ? zErr : sqlite3_errstr(rc), -1);
    sqlite3_result_error_code(ctx, rc);
    sqlite3_free(zErr);
    return;
  }
  sqlite3_result_int(ctx, 0);
}

int cypherFuncsRegister(sqlite3 *db){
  int rc;
  rc = sqlite3_create_function(db, "cypher_exec", 2,
        SQLITE_UTF8|SQLITE_DIRECTONLY, 0, fnExec, 0, 0);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_function(db, "cypher_has_label", 2,
        SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS, 0, fnHasLabel, 0, 0);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_function(db, "cypher_prop", 2,
        SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS, 0, fnProp, 0, 0);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_function(db, "cypher_labels", 1,
        SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS, 0, fnPassthroughText, 0, 0);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_function(db, "cypher_type", 1,
        SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS, 0, fnPassthroughText, 0, 0);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_function(db, "cypher_id", 1,
        SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS, 0, fnPassthroughText, 0, 0);
  return rc;
}
