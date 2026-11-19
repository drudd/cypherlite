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

void *cypherAlloc(CypherParse *p, size_t n){
  CypherArena *pA = p->pArena;
  /* Align to 8 bytes. */
  n = (n + 7u) & ~(size_t)7u;
  if( pA==0 || pA->used + n > pA->cap ){
    size_t cap = CYPHER_ARENA_CHUNK;
    if( n + sizeof(CypherArena) > cap ) cap = n + sizeof(CypherArena);
    CypherArena *pNew = (CypherArena*)sqlite3_malloc((int)(cap + sizeof(CypherArena)));
    if( pNew==0 ){
      p->rc = SQLITE_NOMEM;
      return 0;
    }
    pNew->pNext = p->pArena;
    pNew->cap = cap;
    pNew->used = 0;
    pNew->base = (char*)(pNew+1);
    p->pArena = pNew;
    pA = pNew;
  }
  void *ret = pA->base + pA->used;
  pA->used += n;
  memset(ret, 0, n);
  return ret;
}
