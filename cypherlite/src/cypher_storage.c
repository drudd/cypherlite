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

  "CREATE INDEX IF NOT EXISTS cypher_edges_src ON cypher_edges(src, type, id, dst)",
  "CREATE INDEX IF NOT EXISTS cypher_edges_dst ON cypher_edges(dst, type, id, src)",
  "CREATE INDEX IF NOT EXISTS cypher_edges_type ON cypher_edges(type, src, id, dst)",

  "CREATE TABLE IF NOT EXISTS cypher_meta("
    "key TEXT PRIMARY KEY,"
    "value TEXT"
  ")",

  "INSERT INTO cypher_meta(key,value) VALUES('schema_version','1')"
  " ON CONFLICT(key) DO UPDATE SET value='1' WHERE CAST(value AS INTEGER)<=3",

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

/* Read the integer returned by a single-row query. */
static int queryInt(sqlite3 *db, const char *zSql, int *pValue){
  sqlite3_stmt *pStmt = 0;
  int rc = sqlite3_prepare_v2(db, zSql, -1, &pStmt, 0);
  if( rc==SQLITE_OK ){
    rc = sqlite3_step(pStmt);
    if( rc==SQLITE_ROW ){
      *pValue = sqlite3_column_int(pStmt, 0);
      rc = SQLITE_OK;
    }
  }
  sqlite3_finalize(pStmt);
  return rc;
}

int cypherEnsureSchema(sqlite3 *db){
  CypherConn *pConn = cypherConnGet(db);
  sqlite3_stmt *pStmt;
  int rc, i, n, ready = 0, outerWrite = 0, bGraph, iOldVer = 0, bHaveLabels = 0;
  if( pConn==0 ) return SQLITE_ERROR;   /* not initialized: see sqlite3CypherTranslate() */
  if( pConn->bSchemaReady ) return SQLITE_OK;
  /* cypher_check() and cypher_sql() may be called by an INSERT or UPDATE.
  ** SQLite forbids opening a savepoint inside an active write statement.
  ** Its transaction owns the upgrade, and may still roll it back. */
  for(pStmt=sqlite3_next_stmt(db, 0); pStmt; pStmt=sqlite3_next_stmt(db, pStmt)){
    if( sqlite3_stmt_busy(pStmt) && !sqlite3_stmt_readonly(pStmt) ){
      outerWrite = 1;
      break;
    }
  }

  /* Everything already there (for example, a read-only database that
  ** holds a graph): nothing to write. */
  rc = queryInt(db,
        "SELECT count(*) FROM main.sqlite_schema WHERE name IN"
        " ('cypher_nodes','cypher_edges','cypher_meta',"
        "  'cypher_edges_src','cypher_edges_dst','cypher_edges_type',"
        "  'cypher_node_labels','cypher_node_labels_node',"
        "  'cypher_nodes_labels_ins','cypher_nodes_labels_upd',"
        "  'cypher_nodes_labels_del')", &n);
  if( rc!=SQLITE_OK ) return rc;
  if( n==11 ){
    rc = queryInt(db, "SELECT EXISTS(SELECT 1 FROM cypher_meta"
        " WHERE key='schema_version' AND CAST(value AS INTEGER)>=3)", &ready);
    if( rc!=SQLITE_OK ) return rc;
  }
  if( ready ){
    pConn->bSchemaReady = sqlite3_get_autocommit(db) && !outerWrite;
    pConn->bLabelTable = 1;
    return SQLITE_OK;
  }

  rc = queryInt(db, "SELECT count(*) FROM main.sqlite_schema WHERE name IN"
      " ('cypher_nodes','cypher_edges')", &n);
  if( rc!=SQLITE_OK ) return rc;
  bGraph = n==2;
  if( bGraph ){
    if( queryInt(db, "SELECT EXISTS(SELECT 1 FROM main.sqlite_schema WHERE name='cypher_meta')",
                 &iOldVer)==SQLITE_OK && iOldVer ){
      iOldVer = 0;
      queryInt(db, "SELECT CAST(value AS INTEGER) FROM cypher_meta WHERE key='schema_version'",
               &iOldVer);
    }
    if( iOldVer>=2 ){
      int nLblObj = 0;
      if( queryInt(db,
            "SELECT count(*) FROM main.sqlite_schema WHERE name IN"
            " ('cypher_node_labels','cypher_node_labels_node',"
            "  'cypher_nodes_labels_ins','cypher_nodes_labels_upd',"
            "  'cypher_nodes_labels_del')", &nLblObj)==SQLITE_OK && nLblObj==5 ){
        bHaveLabels = 1;
      }
    }
    /* A graph written by an older release reads and writes correctly with
    ** the indexes it has; only the wider relationship indexes of version 3
    ** are missing. Inside another statement's write the upgrade would
    ** belong to that statement, so it waits for a later one. */
    if( outerWrite ){
      pConn->bLabelTable = bHaveLabels;
      return SQLITE_OK;
    }
  }

  /* Publish the schema objects and backfills together. */
  if( !outerWrite ){
    rc = sqlite3_exec(db, "SAVEPOINT cypherlite_schema", 0, 0, 0);
    if( rc!=SQLITE_OK ) goto upgrade_failed;
  }
  if( rc==SQLITE_OK && bGraph && iOldVer<3 ){
    /* Version 3 indexes end in id and the other endpoint, so that a scan
    ** of a node's relationships needs no table lookup. */
    rc = sqlite3_exec(db,
      "DROP INDEX IF EXISTS cypher_edges_src;"
      "DROP INDEX IF EXISTS cypher_edges_dst;", 0, 0, 0);
  }
  for(i=0; rc==SQLITE_OK && kBootstrap[i]; i++){
    rc = sqlite3_exec(db, kBootstrap[i], 0, 0, 0);
  }
  for(i=0; rc==SQLITE_OK && kLabels[i]; i++){
    rc = sqlite3_exec(db, kLabels[i], 0, 0, 0);
  }
  if( rc==SQLITE_OK && !bHaveLabels ){
    rc = sqlite3_exec(db,
      "DELETE FROM cypher_node_labels;"
      "INSERT OR IGNORE INTO cypher_node_labels(label, node_id)"
      " SELECT j.value, n.id FROM cypher_nodes n, json_each(n.labels) j;", 0, 0, 0);
  }
  if( rc==SQLITE_OK ){
    rc = sqlite3_exec(db,
      "UPDATE cypher_meta SET value='3' WHERE key='schema_version'"
      " AND CAST(value AS INTEGER)<3", 0, 0, 0);
  }
  if( rc==SQLITE_OK && !outerWrite ){
    rc = sqlite3_exec(db, "RELEASE cypherlite_schema", 0, 0, 0);
  }
  if( rc==SQLITE_OK ){
    pConn->bSchemaReady = sqlite3_get_autocommit(db) && !outerWrite;
    pConn->bLabelTable = 1;
    return SQLITE_OK;
  }
  if( !outerWrite ){
    sqlite3_exec(db, "ROLLBACK TO cypherlite_schema; RELEASE cypherlite_schema", 0, 0, 0);
  }
upgrade_failed:
  /* A new database must be created; an existing graph is used as it is
  ** when the upgrade cannot run now: the database is read-only, another
  ** statement on this connection is reading (SQLITE_LOCKED), or another
  ** process holds the write lock (SQLITE_BUSY). The upgrade is tried
  ** again by a later statement, except on a read-only database. */
  if( !bGraph ) return rc;
  pConn->bLabelTable = bHaveLabels;
  pConn->bSchemaReady = sqlite3_get_autocommit(db) && !outerWrite
                     && sqlite3_db_readonly(db, "main")==1;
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
  char zLast[24];
  char *zSql;
  int rc, nHave, i;
  /* These tables have contiguous value columns. Checking SQLite's current
  ** metadata also handles tables created or widened in a rolled-back write. */
  sqlite3_snprintf(sizeof(zLast), zLast, "c%d", nCol-1);
  rc = sqlite3_table_column_metadata(db, "temp", zTable, zLast, 0, 0, 0, 0, 0);
  if( rc!=SQLITE_ERROR ) return rc;
  zSql = sqlite3_mprintf(
      "SELECT count(*) FROM pragma_table_info(%Q,'temp') WHERE name GLOB 'c[0-9]*'", zTable);
  if( zSql==0 ) return SQLITE_NOMEM;
  rc = queryInt(db, zSql, &nHave);
  sqlite3_free(zSql);
  if( rc!=SQLITE_OK ) return rc;
  if( nHave==0 ){
    sqlite3_str *s = sqlite3_str_new(db);
    sqlite3_str_appendf(s, "CREATE TEMP TABLE %s(%s", zTable, zKeyCols);
    for(i=0; i<nCol; i++) sqlite3_str_appendf(s, ", c%d", i);
    sqlite3_str_appendchar(s, 1, ')');
    rc = sqlite3_str_errcode(s);
    zSql = sqlite3_str_finish(s);
    if( rc==SQLITE_OK ) rc = sqlite3_exec(db, zSql, 0, 0, 0);
    sqlite3_free(zSql);
    return rc;
  }
  for(; nHave<nCol && rc==SQLITE_OK; nHave++){
    zSql = sqlite3_mprintf("ALTER TABLE temp.%s ADD COLUMN c%d", zTable, nHave);
    if( zSql==0 ) return SQLITE_NOMEM;
    rc = sqlite3_exec(db, zSql, 0, 0, 0);
    sqlite3_free(zSql);
  }
  return rc;
}

int cypherEnsureScratch(sqlite3 *db, int nRowCols, int nOutCols, int nSave, int bNeedDel){
  int i;
  int rc = ensureTable(db, "cypher_rows", "rid INTEGER PRIMARY KEY, g INTEGER",
                       nRowCols<16 ? 16 : nRowCols);
  if( rc==SQLITE_OK ){
    rc = ensureTable(db, "cypher_out", "rid INTEGER PRIMARY KEY", nOutCols<16 ? 16 : nOutCols);
  }
  /* temp.cypher_keys: the stored row that sets each target of a SET item,
  ** looked up by the target's id (see setItems in cypher_translate.c).
  ** WITHOUT ROWID, so that the key is not the rowid: a slot can hold an id
  ** that is not an integer (a map shaped like a node, {_labels: [], _id:
  ** 'x'}), which must match no target rather than fail the query. */
  if( rc==SQLITE_OK ){
    rc = sqlite3_exec(db, "CREATE TEMP TABLE IF NOT EXISTS cypher_keys("
                          "id INTEGER PRIMARY KEY, rid INTEGER) WITHOUT ROWID", 0, 0, 0);
  }
  /* temp.cypher_del: distinct (kind, id) targets extracted in one pass for
  ** DELETE / DETACH DELETE of value expressions (kind 1 = node, 2 = rel). */
  if( rc==SQLITE_OK && bNeedDel ){
    rc = sqlite3_exec(db, "CREATE TEMP TABLE IF NOT EXISTS cypher_del("
                          "kind INTEGER, id INTEGER, PRIMARY KEY(kind, id)) WITHOUT ROWID", 0, 0, 0);
  }
  /* temp.cypher_save1, 2, ...: rows set aside by FOREACH and CALL { } */
  for(i=1; i<=nSave && rc==SQLITE_OK; i++){
    char zName[32];
    sqlite3_snprintf(sizeof(zName), zName, "cypher_save%d", i);
    rc = ensureTable(db, zName, "rid INTEGER PRIMARY KEY, g INTEGER", nRowCols<16 ? 16 : nRowCols);
  }
  return rc;
}
