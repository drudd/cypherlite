/*
** 2026 May 13
**
** Cypherlite: openCypher 9 query support for SQLite.
**
** Public API surface used by cypher_hook.c, the glue that the build
** appends to the SQLite amalgamation. Only sqlite3CypherInit() and
** sqlite3CypherSniffDialect()/Translate() are referenced outside the
** cypher_*.c files.
*/
#ifndef SQLITE_CYPHER_H
#define SQLITE_CYPHER_H

#include "sqlite3.h"

#ifdef __cplusplus
extern "C" {
#endif

/*
** Cypherlite's version, as in the VERSION file at the top of the repository
** (Semantic Versioning). SQL can read it with cypherlite_version().
*/
#define CYPHERLITE_VERSION "0.4.0"

/*
** Module entry point. Registers helper SQL functions used by translated
** Cypher queries. Called for every new connection through an
** auto-extension that cypher_hook.c registers at sqlite3_initialize().
*/
int sqlite3CypherInit(sqlite3 *db);

/*
** Returns 1 if zSql looks like an openCypher statement, 0 if it looks
** like SQL. Used by the sqlite3RunParser() replacement in cypher_hook.c
** to decide whether to invoke the translator before handing the text to
** SQLite's own parser.
**
** The check is intentionally conservative: ambiguous heads such as
** "CREATE TABLE", "CREATE INDEX", "CREATE VIEW", "CREATE TRIGGER" and
** "CREATE VIRTUAL" remain SQL; "CREATE (" or "CREATE :Label" is Cypher.
*/
int sqlite3CypherSniffDialect(const char *zSql);

/*
** Translate a Cypher statement to equivalent SQL. On success returns
** SQLITE_OK and stores a malloc'd SQL string in *pzSqlOut (caller frees
** with sqlite3_free). On failure returns an error code and (optionally)
** an error message in *pzErrOut allocated via sqlite3MPrintf (caller
** frees with sqlite3DbFree(db, ...)).
*/
int sqlite3CypherTranslate(
  sqlite3 *db,
  const char *zCypher,
  char **pzSqlOut,
  char **pzErrOut
);

/*
** Length in bytes of the first Cypher statement in zCypher: up to and
** including the first ';' that is not inside a string, a quoted name or
** a comment, or the whole text if there is none.
*/
int sqlite3CypherStatementLength(const char *zCypher);

/*
** If zSql is "EXPLAIN [QUERY PLAN]" followed by a Cypher statement, return
** the length of that prefix (so zSql+n is the Cypher text); else 0.
*/
int sqlite3CypherExplainPrefix(const char *zSql);

/*
** Let Cypher's LOAD CSV on connection db read the files in directory zDir
** (as file:///name URLs), or turn LOAD CSV off if zDir is NULL. LOAD CSV
** is off on every new connection. Returns SQLITE_OK, or an error code with
** the message in sqlite3_errmsg(db) if zDir is not a directory; LOAD CSV
** is then off, whatever directory was set before. (The cypherlite shell
** calls this for the environment variable CYPHERLITE_IMPORT_DIR; the
** library itself never reads the environment.)
**
** There is deliberately no SQL or Cypher way to do this: applications may
** run queries that contain untrusted input, and such a query must not be
** able to choose which files it can read.
*/
SQLITE_API int cypherlite_set_import_dir(sqlite3 *db, const char *zDir);

#ifdef __cplusplus
}
#endif

#endif /* SQLITE_CYPHER_H */
