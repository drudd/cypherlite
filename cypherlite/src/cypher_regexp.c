/*
** Cypherlite: the regexp() SQL function, used for Cypher's =~ operator.
**
** This compiles SQLite's own regexp extension, sqlite/ext/misc/regexp.c,
** unchanged, as part of the library. Its entry point is renamed so that it
** does not clash with the copy that the SQLite shell includes.
*/
#define SQLITE_CORE 1
#include "sqlite3.h"
#define sqlite3_regexp_init cypherliteRegexpInit
#include "../../sqlite/ext/misc/regexp.c"
