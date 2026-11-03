/*
** Cypherlite: graph schema bootstrap.
**
** First time a Cypher statement runs on a connection, ensure the two
** backing tables and their indexes exist. Idempotent and cheap on the
** second call thanks to per-connection caching.
*/
#include "cypherInt.h"
#include "sqlite3.h"

#include <string.h>

static const char *const kBootstrap[] = {
  "CREATE TABLE IF NOT EXISTS cypher_nodes("
    "id INTEGER PRIMARY KEY AUTOINCREMENT,"
    "labels TEXT NOT NULL DEFAULT '[]',"
    "properties TEXT NOT NULL DEFAULT '{}'"
  ")",

  "CREATE TABLE IF NOT EXISTS cypher_edges("
    "id INTEGER PRIMARY KEY AUTOINCREMENT,"
    "src INTEGER NOT NULL REFERENCES cypher_nodes(id),"
    "dst INTEGER NOT NULL REFERENCES cypher_nodes(id),"
    "type TEXT NOT NULL,"
    "properties TEXT NOT NULL DEFAULT '{}'"
  ")",

  "CREATE INDEX IF NOT EXISTS cypher_edges_src ON cypher_edges(src, type)",
  "CREATE INDEX IF NOT EXISTS cypher_edges_dst ON cypher_edges(dst, type)",

  "CREATE TABLE IF NOT EXISTS cypher_meta("
    "key TEXT PRIMARY KEY,"
    "value TEXT"
  ")",

  "INSERT OR IGNORE INTO cypher_meta(key,value) VALUES('schema_version','1')",

  0
};

int cypherEnsureSchema(sqlite3 *db){
  CypherConn *pConn = cypherConnGet(db);
  if( pConn==0 ) return SQLITE_NOMEM;
  if( pConn->bSchemaReady ) return SQLITE_OK;

  int i;
  for(i=0; kBootstrap[i]; i++){
    char *zErr = 0;
    int rc = sqlite3_exec(db, kBootstrap[i], 0, 0, &zErr);
    if( rc!=SQLITE_OK ){
      sqlite3_free(zErr);
      return rc;
    }
  }
  pConn->bSchemaReady = 1;
  return SQLITE_OK;
}
