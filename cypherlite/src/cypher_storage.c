/*
** Cypherlite: graph schema bootstrap.
**
** The first time a Cypher statement is compiled on a connection, make sure
** the backing tables and their indexes exist. If they already exist,
** nothing is written, so Cypher reads work on read-only databases.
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

/*
** cypher_node_labels lists every (label, node) pair, so that MATCH
** (n:Label) can find the nodes with a label through an index instead of
** reading every node. Triggers keep it in step with cypher_nodes.labels,
** whichever way the nodes are written (Cypher or plain SQL).
*/
static const char *const kLabels[] = {
  "CREATE TABLE IF NOT EXISTS cypher_node_labels("
    "label TEXT NOT NULL,"
    "node_id INTEGER NOT NULL,"
    "PRIMARY KEY(label, node_id)"
  ") WITHOUT ROWID",

  "CREATE INDEX IF NOT EXISTS cypher_node_labels_node ON cypher_node_labels(node_id)",

  "CREATE TRIGGER IF NOT EXISTS cypher_nodes_labels_ins AFTER INSERT ON cypher_nodes BEGIN"
    " INSERT OR IGNORE INTO cypher_node_labels(label, node_id)"
    " SELECT value, NEW.id FROM json_each(NEW.labels);"
  " END",

  "CREATE TRIGGER IF NOT EXISTS cypher_nodes_labels_upd AFTER UPDATE OF labels, id ON cypher_nodes BEGIN"
    " DELETE FROM cypher_node_labels WHERE node_id = OLD.id;"
    " INSERT OR IGNORE INTO cypher_node_labels(label, node_id)"
    " SELECT value, NEW.id FROM json_each(NEW.labels);"
  " END",

  "CREATE TRIGGER IF NOT EXISTS cypher_nodes_labels_del AFTER DELETE ON cypher_nodes BEGIN"
    " DELETE FROM cypher_node_labels WHERE node_id = OLD.id;"
  " END",

  0
};

/* Number of rows of zSql's single-column, single-row result, or -1. */
static int queryInt(sqlite3 *db, const char *zSql){
  sqlite3_stmt *pStmt = 0;
  int n = -1;
  if( sqlite3_prepare_v2(db, zSql, -1, &pStmt, 0)==SQLITE_OK
   && sqlite3_step(pStmt)==SQLITE_ROW ){
    n = sqlite3_column_int(pStmt, 0);
  }
  sqlite3_finalize(pStmt);
  return n;
}

int cypherEnsureSchema(sqlite3 *db){
  CypherConn *pConn = cypherConnGet(db);
  int i;
  if( pConn==0 ) return SQLITE_NOMEM;
  if( pConn->bSchemaReady ) return SQLITE_OK;

  /* Everything already there (for example, a read-only database that
  ** holds a graph): nothing to write. */
  if( queryInt(db,
        "SELECT count(*) FROM main.sqlite_schema WHERE name IN"
        " ('cypher_nodes','cypher_edges','cypher_meta',"
        "  'cypher_edges_src','cypher_edges_dst','cypher_node_labels',"
        "  'cypher_node_labels_node','cypher_nodes_labels_ins',"
        "  'cypher_nodes_labels_upd','cypher_nodes_labels_del')")==10 ){
    pConn->bSchemaReady = 1;
    pConn->bLabelTable = 1;
    return SQLITE_OK;
  }

  for(i=0; kBootstrap[i]; i++){
    char *zErr = 0;
    int rc = sqlite3_exec(db, kBootstrap[i], 0, 0, &zErr);
    if( rc!=SQLITE_OK ){
      sqlite3_free(zErr);
      /* A read-only database with an older graph schema still works,
      ** without the label table. */
      if( (rc&0xff)==SQLITE_READONLY && queryInt(db,
            "SELECT count(*) FROM main.sqlite_schema WHERE name IN"
            " ('cypher_nodes','cypher_edges')")==2 ){
        pConn->bSchemaReady = 1;
        return SQLITE_OK;
      }
      return rc;
    }
  }

  /* The label table: create it and, the first time, fill it from the
  ** nodes already in the database (a database from an older Cypherlite). */
  {
    int bNew = queryInt(db,
        "SELECT count(*) FROM main.sqlite_schema WHERE name='cypher_node_labels'")==0;
    for(i=0; kLabels[i]; i++){
      int rc = sqlite3_exec(db, kLabels[i], 0, 0, 0);
      if( rc!=SQLITE_OK ){
        if( (rc&0xff)==SQLITE_READONLY ){ pConn->bSchemaReady = 1; return SQLITE_OK; }
        return rc;
      }
    }
    if( bNew ){
      int rc = sqlite3_exec(db,
        "INSERT OR IGNORE INTO cypher_node_labels(label, node_id)"
        " SELECT j.value, n.id FROM cypher_nodes n, json_each(n.labels) j;"
        "INSERT OR REPLACE INTO cypher_meta(key,value) VALUES('schema_version','2');",
        0, 0, 0);
      if( rc!=SQLITE_OK ) return rc;
    }
  }
  pConn->bSchemaReady = 1;
  pConn->bLabelTable = 1;
  return SQLITE_OK;
}

/*
** Scratch tables for Cypher writes, private to the connection:
**   temp.cypher_rows  the rows a write is working on (see cypher_translate.c)
**   temp.cypher_out   the rows a write returns
** Each has value columns c0, c1, ...; make sure there are at least
** nRowCols and nOutCols of them.
*/
static int ensureTable(sqlite3 *db, const char *zTable, const char *zKeyCols, int nCol){
  char *zSql;
  int rc, nHave, nKey;
  zSql = sqlite3_mprintf("CREATE TEMP TABLE IF NOT EXISTS %s(%s, c0)", zTable, zKeyCols);
  if( zSql==0 ) return SQLITE_NOMEM;
  rc = sqlite3_exec(db, zSql, 0, 0, 0);
  sqlite3_free(zSql);
  if( rc!=SQLITE_OK ) return rc;
  zSql = sqlite3_mprintf(
      "SELECT count(*), sum(name NOT GLOB 'c[0-9]*') FROM pragma_table_info(%Q,'temp')", zTable);
  if( zSql==0 ) return SQLITE_NOMEM;
  {
    sqlite3_stmt *pStmt = 0;
    nHave = nKey = 0;
    rc = sqlite3_prepare_v2(db, zSql, -1, &pStmt, 0);
    if( rc==SQLITE_OK && sqlite3_step(pStmt)==SQLITE_ROW ){
      nHave = sqlite3_column_int(pStmt, 0);
      nKey = sqlite3_column_int(pStmt, 1);
    }
    sqlite3_finalize(pStmt);
  }
  sqlite3_free(zSql);
  if( rc!=SQLITE_OK ) return rc;
  for(nHave-=nKey; nHave<nCol && rc==SQLITE_OK; nHave++){
    zSql = sqlite3_mprintf("ALTER TABLE temp.%s ADD COLUMN c%d", zTable, nHave);
    if( zSql==0 ) return SQLITE_NOMEM;
    rc = sqlite3_exec(db, zSql, 0, 0, 0);
    sqlite3_free(zSql);
  }
  return rc;
}

int cypherEnsureScratch(sqlite3 *db, int nRowCols, int nOutCols, int nSave){
  int i;
  int rc = ensureTable(db, "cypher_rows", "rid INTEGER PRIMARY KEY, g INTEGER",
                       nRowCols<16 ? 16 : nRowCols);
  if( rc==SQLITE_OK ){
    rc = ensureTable(db, "cypher_out", "rid INTEGER PRIMARY KEY", nOutCols<16 ? 16 : nOutCols);
  }
  /* temp.cypher_save1, 2, ...: rows set aside by FOREACH and CALL { } */
  for(i=1; i<=nSave && rc==SQLITE_OK; i++){
    char zName[32];
    sqlite3_snprintf(sizeof(zName), zName, "cypher_save%d", i);
    rc = ensureTable(db, zName, "rid INTEGER PRIMARY KEY, g INTEGER", nRowCols<16 ? 16 : nRowCols);
  }
  return rc;
}
