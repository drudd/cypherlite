/*
** Cypherlite: module init, dialect sniffer, arena allocator, and the
** small string buffer used everywhere in the extension.
*/
#include "cypherInt.h"
#include "sqlite3.h"

#include <ctype.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Forward decls from sister translation units. */
int cypherFuncsRegister(sqlite3 *db);

/* ----------------------------------------------------------------- */
/* Arena allocator. All AST nodes live in chunks chained off the      */
/* CypherParse and are released together by cypherParseFree.           */
/* ----------------------------------------------------------------- */

#define CYPHER_ARENA_CHUNK 4096

struct CypherArena {
  CypherArena *pNext;
  size_t used;
  size_t cap;
  char *base;
};
