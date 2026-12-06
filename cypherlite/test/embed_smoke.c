/* Exercise a release package as a C application using its public SQLite API. */
#include "sqlite3.h"
#include <stdio.h>
#include <string.h>

static int checkRow(void *count, int n, char **values, char **names){
  (void)names;
  if( n!=1 || !values[0] || strcmp(values[0], "42")!=0 ) return 1;
  ++*(int*)count;
  return 0;
}

int main(void){
  sqlite3 *db = 0;
  int rows = 0;
  int rc = sqlite3_open(":memory:", &db);
  if( rc==SQLITE_OK ){
    rc = sqlite3_exec(db, "CREATE (:Item {x: 42});"
                          "MATCH (n:Item) RETURN n.x",
                      checkRow, &rows, 0);
  }
  if( rc!=SQLITE_OK || rows!=1 ){
    fprintf(stderr, "Expected one row containing 42, got %d rows (%s)\n",
            rows, sqlite3_errmsg(db));
  }
  sqlite3_close(db);
  return rc!=SQLITE_OK || rows!=1;
}
