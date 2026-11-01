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
