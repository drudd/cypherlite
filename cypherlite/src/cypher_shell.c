/*
** Cypherlite: start-up code for the cypherlite shell only.
**
** The shell is built from SQLite's shell.c with
** -DSQLITE_SHELL_INIT_PROC=cypherliteShellInit, so that it calls this
** function instead of sqlite3_initialize(). It is linked into the shell
** and nothing else: the library never reads the environment.
**
** It lets the person who starts the shell (or a program that runs it,
** such as the Node.js binding) enable LOAD CSV with the environment
** variable CYPHERLITE_IMPORT_DIR, the shell's counterpart of the C
** function cypherlite_set_import_dir().
*/
#include "sqlite3.h"
#include "cypher.h"

#include <stdlib.h>
#ifdef _WIN32
# include <windows.h>
#endif

/* The value of CYPHERLITE_IMPORT_DIR as UTF-8, from sqlite3_malloc(), or
** NULL if it is not set or empty. */
static char *shellImportDir(void){
#ifdef _WIN32
  const wchar_t *w = _wgetenv(L"CYPHERLITE_IMPORT_DIR");
  char *z;
  int n;
  if( w==0 || w[0]==0 ) return 0;
  n = WideCharToMultiByte(CP_UTF8, 0, w, -1, 0, 0, 0, 0);
  if( n<=0 ) return 0;
  z = (char*)sqlite3_malloc(n);
  if( z && WideCharToMultiByte(CP_UTF8, 0, w, -1, z, n, 0, 0)!=n ){
    sqlite3_free(z);
    z = 0;
  }
  return z;
#else
  const char *z = getenv("CYPHERLITE_IMPORT_DIR");
  if( z==0 || z[0]==0 ) return 0;
  return sqlite3_mprintf("%s", z);
#endif
}

/* Auto-extension: set the import directory on each connection the shell
** opens. A value that is not a directory makes opening fail, so that the
** mistake is seen. */
static int shellImportDirExt(sqlite3 *db, char **pzErrMsg,
                             const sqlite3_api_routines *pApi){
  char *zDir = shellImportDir();
  int rc = SQLITE_OK;
  (void)pApi;
  if( zDir ){
    rc = cypherlite_set_import_dir(db, zDir);
    if( rc!=SQLITE_OK ){
      *pzErrMsg = sqlite3_mprintf("CYPHERLITE_IMPORT_DIR: %s", sqlite3_errmsg(db));
    }
    sqlite3_free(zDir);
  }
  return rc;
}

void cypherliteShellInit(void){
  /* sqlite3_initialize() registers Cypherlite's own per-connection setup
  ** (cypher_hook.c). Auto-extensions run in the order registered, so the
  ** connection is set up before shellImportDirExt() runs. */
  sqlite3_initialize();
  sqlite3_auto_extension((void(*)(void))shellImportDirExt);
}
