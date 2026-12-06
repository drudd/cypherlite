/*
** Cypherlite: LOAD CSV.
**
**   LOAD CSV [WITH HEADERS] FROM url AS row [FIELDTERMINATOR 'c']
**
** compiles to a join with the table-valued function
**
**   cypher_csv_rows(url, headers, delimiter)
**
** which reads the file and yields one row per CSV record: a JSON array of
** the fields or, with headers, a JSON object keyed by the first record.
** Fields are strings. An empty field is null and a quoted empty field ("")
** is the empty string. Quoting follows RFC 4180: a quoted field may hold
** the delimiter, line breaks and doubled quotes. A UTF-8 byte order mark at
** the start of the file is skipped, and empty lines are skipped.
**
** Reading files from a query is off until the application names a
** directory with the SQL function cypher_import_dir(path), because a query
** may be built from untrusted input. Only file: URLs are read, as paths
** relative to that directory (file:///a.csv is <dir>/a.csv), and the file
** must resolve, after symbolic links, to a regular file inside it. The
** translator refuses to call cypher_import_dir() from a query, and both
** the function and the table are SQLITE_DIRECTONLY so that a trigger or a
** view in a database file cannot use them.
*/
#include "cypherInt.h"
#include "sqlite3.h"

#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <sys/stat.h>
#ifdef _WIN32
# include <windows.h>
#endif

/* Neo4j reports a file that LOAD CSV cannot read with the status
** Neo.ClientError.Statement.ExternalResourceFailed. */
#define CSV_ERR "ExternalResourceFailed: "

#ifdef _WIN32
# define CSV_SEP '\\'
#else
# define CSV_SEP '/'
#endif

/* ------------------------------------------------------------------ */
/* Paths                                                                */
/* ------------------------------------------------------------------ */

/*
** The canonical absolute path of zPath, with every symbolic link (or, on
** Windows, junction) resolved, in memory from sqlite3_malloc(). NULL if
** the path does not exist.
*/
static char *csvRealpath(const char *zPath){
#ifdef _WIN32
  const DWORD f = FILE_NAME_NORMALIZED|VOLUME_NAME_DOS;
  HANDLE h;
  DWORD n;
  char *z = 0;
  h = CreateFileA(zPath, 0, FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE, 0,
                  OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if( h==INVALID_HANDLE_VALUE ) return 0;
  n = GetFinalPathNameByHandleA(h, 0, 0, f);
  if( n>0 ) z = (char*)sqlite3_malloc((int)n + 1);
  if( z && GetFinalPathNameByHandleA(h, z, n + 1, f)>n ){
    sqlite3_free(z);
    z = 0;
  }
  CloseHandle(h);
  /* Drop the \\?\ prefix, so that the path compares with a plain one. */
  if( z && strncmp(z, "\\\\?\\UNC\\", 8)==0 ){
    memmove(z + 2, z + 8, strlen(z + 8) + 1);
  }else if( z && strncmp(z, "\\\\?\\", 4)==0 ){
    memmove(z, z + 4, strlen(z + 4) + 1);
  }
  return z;
#else
  char *zReal = realpath(zPath, 0);
  char *z;
  if( zReal==0 ) return 0;
  z = sqlite3_mprintf("%s", zReal);
  free(zReal);
  return z;
#endif
}

/* 1 if zPath is a directory (bDir) or a regular file (!bDir). */
static int csvIsKind(const char *zPath, int bDir){
  struct stat st;
  if( stat(zPath, &st)!=0 ) return 0;
  return (st.st_mode & S_IFMT)==(bDir ? S_IFDIR : S_IFREG);
}

static int csvHex(int c){
  if( c>='0' && c<='9' ) return c - '0';
  if( c>='a' && c<='f' ) return c - 'a' + 10;
  if( c>='A' && c<='F' ) return c - 'A' + 10;
  return -1;
}

/*
** The file that zUrl names in the import directory zDir, as a canonical
** path in memory from sqlite3_malloc(). On failure returns NULL and sets
** *pzErr to a message from sqlite3_mprintf().
*/
static char *csvResolve(const char *zDir, const char *zUrl, char **pzErr){
  const char *z = zUrl;
  char *zRel, *zJoin, *zReal;
  int i, n, nDir;

  /* scheme ":" */
  for(i=0; (z[i]>='a' && z[i]<='z') || (z[i]>='A' && z[i]<='Z')
           || (i>0 && ((z[i]>='0' && z[i]<='9') || z[i]=='+' || z[i]=='-' || z[i]=='.')); i++){}
  if( i==0 || z[i]!=':' ){
    *pzErr = sqlite3_mprintf(CSV_ERR "Invalid URL '%s': LOAD CSV reads file:/// URLs", zUrl);
    return 0;
  }
  if( i!=4 || sqlite3_strnicmp(z, "file", 4)!=0 ){
    *pzErr = sqlite3_mprintf(CSV_ERR "Cannot load from URL '%s': LOAD CSV reads only file: URLs",
                             zUrl);
    return 0;
  }
  z += 5;
  if( z[0]=='/' && z[1]=='/' ){
    z += 2;
    if( z[0]!='/' ){
      *pzErr = sqlite3_mprintf(CSV_ERR "Cannot load from URL '%s': a file URL cannot name a host",
                               zUrl);
      return 0;
    }
  }

  /* The path, percent-decoded, without its leading slashes: it is
  ** relative to the import directory. */
  while( z[0]=='/' ) z++;
  n = (int)strlen(z);
  zRel = (char*)sqlite3_malloc(n + 1);
  if( zRel==0 ) return 0;
  for(i=0, n=0; z[i]; i++){
    int c = (unsigned char)z[i];
    if( c=='%' ){
      int hi = csvHex(z[i+1]), lo = hi<0 ? -1 : csvHex(z[i+2]);
      if( lo<0 || (hi|lo)==0 ){
        sqlite3_free(zRel);
        *pzErr = sqlite3_mprintf(CSV_ERR "Invalid URL '%s': bad percent-encoding", zUrl);
        return 0;
      }
      c = hi*16 + lo;
      i += 2;
    }
    zRel[n++] = (char)c;
  }
  zRel[n] = 0;

  /* No ".." segment, and no backslash, which Windows reads as a separator
  ** (nor, there, a colon, which can name a drive or a stream). The check
  ** after resolving the path below would catch an escape too; this gives
  ** a clearer message. */
  for(i=0; i<=n; i++){
    int bSeg = (i==0 || zRel[i-1]=='/');
    if( zRel[i]=='\\'
#ifdef _WIN32
     || zRel[i]==':'
#endif
     || (bSeg && zRel[i]=='.' && zRel[i+1]=='.' && (zRel[i+2]=='/' || zRel[i+2]==0)) ){
      sqlite3_free(zRel);
      *pzErr = sqlite3_mprintf(CSV_ERR "Cannot load from URL '%s': the path must stay inside"
                               " the import directory", zUrl);
      return 0;
    }
  }
  if( n==0 ){
    sqlite3_free(zRel);
    *pzErr = sqlite3_mprintf(CSV_ERR "Cannot load from URL '%s': no file name", zUrl);
    return 0;
  }

  zJoin = sqlite3_mprintf("%s/%s", zDir, zRel);
  sqlite3_free(zRel);
  if( zJoin==0 ) return 0;
  zReal = csvRealpath(zJoin);
  sqlite3_free(zJoin);
  if( zReal==0 ){
    *pzErr = sqlite3_mprintf(CSV_ERR "Couldn't load the external resource at: %s"
                             " (no such file in the import directory)", zUrl);
    return 0;
  }

  /* The resolved file must be inside the directory: a symbolic link must
  ** not lead out of it. */
  nDir = (int)strlen(zDir);
  if( strncmp(zReal, zDir, nDir)!=0
   || (nDir>0 && zDir[nDir-1]!=CSV_SEP && zReal[nDir]!=CSV_SEP) ){
    sqlite3_free(zReal);
    *pzErr = sqlite3_mprintf(CSV_ERR "Cannot load from URL '%s': the path must stay inside"
                             " the import directory", zUrl);
    return 0;
  }
  if( !csvIsKind(zReal, 0) ){
    sqlite3_free(zReal);
    *pzErr = sqlite3_mprintf(CSV_ERR "Couldn't load the external resource at: %s"
                             " (not a regular file)", zUrl);
    return 0;
  }
  return zReal;
}

/*
** cypher_import_dir(path): lets LOAD CSV read the files in directory path
** on this connection; NULL turns LOAD CSV off again. Returns the directory
** as a canonical path, or NULL. cypher_import_dir() returns the current
** setting.
*/
static void fnImportDir(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CypherConn *pConn = cypherConnGet(sqlite3_context_db_handle(ctx));
  if( pConn==0 ){
    sqlite3_result_error(ctx, "cypher_import_dir(): Cypherlite is not initialized", -1);
    return;
  }
  if( argc==1 ){
    char *zDir = 0;
    if( sqlite3_value_type(argv[0])!=SQLITE_NULL ){
      const char *zArg = (const char*)sqlite3_value_text(argv[0]);
      if( zArg==0 ){ sqlite3_result_error_nomem(ctx); return; }
      zDir = csvRealpath(zArg);
      if( zDir==0 || !csvIsKind(zDir, 1) ){
        char *zErr = sqlite3_mprintf("cypher_import_dir(): not a directory: %s", zArg);
        sqlite3_result_error(ctx, zErr ? zErr : "cypher_import_dir(): not a directory", -1);
        sqlite3_free(zErr);
        sqlite3_free(zDir);
        return;
      }
    }
    sqlite3_free(pConn->zImportDir);
    pConn->zImportDir = zDir;
  }
  if( pConn->zImportDir ){
    sqlite3_result_text(ctx, pConn->zImportDir, -1, SQLITE_TRANSIENT);
  }
}

/* ------------------------------------------------------------------ */
/* Reading records                                                      */
/* ------------------------------------------------------------------ */

#define CSV_BUFSZ 65536
/* Most fields in one record. A record of empty fields grows the field
** arrays but not the text, so the length limit alone would not bound it. */
#define CSV_MAX_FIELDS 1000000

typedef struct CsvRecord CsvRecord;
struct CsvRecord {
  char *z;            /* the fields' bytes, one after another */
  sqlite3_int64 n, nAlloc;
  int nField, nFieldAlloc;
  sqlite3_int64 *aOff;   /* field i is z[aOff[i] .. aOff[i]+aLen[i]) */
  sqlite3_int64 *aLen;
  unsigned char *aNull;  /* field i was empty and not quoted: null */
};

typedef struct CsvCursor CsvCursor;
struct CsvCursor {
  sqlite3_vtab_cursor base;
  FILE *in;
  char *zUrl;         /* for messages */
  unsigned char *aBuf;
  int nBuf, iBuf;
  int cPushed;        /* a byte read ahead and put back, or -1 */
  int iLine;          /* line number of the next byte */
  int iRecLine;       /* line number where the current record starts */
  int cDelim;
  sqlite3_int64 mxLen;  /* SQLITE_LIMIT_LENGTH */
  CsvRecord rec;
  int nHdr;           /* WITH HEADERS: the header fields */
  char **azHdr;
  unsigned char *aDup;  /* header i is repeated later; the later one wins */
  char *zRow;         /* the current record as JSON */
  sqlite3_int64 iRow;
  int bEof;
};

typedef struct CsvVtab CsvVtab;
struct CsvVtab {
  sqlite3_vtab base;
  sqlite3 *db;
};

static int csvError(CsvCursor *c, const char *zFmt, ...){
  sqlite3_vtab *v = c->base.pVtab;
  va_list ap;
  sqlite3_free(v->zErrMsg);
  va_start(ap, zFmt);
  v->zErrMsg = sqlite3_vmprintf(zFmt, ap);
  va_end(ap);
  return v->zErrMsg ? SQLITE_ERROR : SQLITE_NOMEM;
}

/* The next byte of the file, or -1 at its end. */
static int csvGetc(CsvCursor *c){
  int ch;
  if( c->cPushed>=0 ){
    ch = c->cPushed;
    c->cPushed = -1;
  }else{
    if( c->iBuf>=c->nBuf ){
      c->nBuf = (int)fread(c->aBuf, 1, CSV_BUFSZ, c->in);
      c->iBuf = 0;
      if( c->nBuf<=0 ){ c->nBuf = 0; return -1; }
    }
    ch = c->aBuf[c->iBuf++];
  }
  if( ch=='\n' ) c->iLine++;
  return ch;
}
static void csvUngetc(CsvCursor *c, int ch){
  if( ch<0 ) return;
  if( ch=='\n' ) c->iLine--;
  c->cPushed = ch;
}

static int csvAppend(CsvCursor *c, int ch){
  CsvRecord *r = &c->rec;
  if( r->n>=r->nAlloc ){
    sqlite3_int64 nNew = r->nAlloc ? r->nAlloc*2 : 256;
    char *zNew;
    if( r->n>=c->mxLen ){
      return csvError(c, CSV_ERR "%s line %d: record too long", c->zUrl, c->iRecLine);
    }
    zNew = (char*)sqlite3_realloc64(r->z, nNew);
    if( zNew==0 ) return SQLITE_NOMEM;
    r->z = zNew;
    r->nAlloc = nNew;
  }
  r->z[r->n++] = (char)ch;
  return SQLITE_OK;
}

static int csvStartField(CsvCursor *c){
  CsvRecord *r = &c->rec;
  if( r->nField>=CSV_MAX_FIELDS ){
    return csvError(c, CSV_ERR "%s line %d: more than %d fields", c->zUrl, c->iRecLine,
                    CSV_MAX_FIELDS);
  }
  if( r->nField>=r->nFieldAlloc ){
    int nNew = r->nFieldAlloc ? r->nFieldAlloc*2 : 16;
    sqlite3_int64 *aOff, *aLen;
    unsigned char *aNull;
    aOff = (sqlite3_int64*)sqlite3_realloc64(r->aOff, nNew*sizeof(sqlite3_int64));
    if( aOff==0 ) return SQLITE_NOMEM;
    r->aOff = aOff;
    aLen = (sqlite3_int64*)sqlite3_realloc64(r->aLen, nNew*sizeof(sqlite3_int64));
    if( aLen==0 ) return SQLITE_NOMEM;
    r->aLen = aLen;
    aNull = (unsigned char*)sqlite3_realloc64(r->aNull, nNew);
    if( aNull==0 ) return SQLITE_NOMEM;
    r->aNull = aNull;
    r->nFieldAlloc = nNew;
  }
  r->aOff[r->nField] = r->n;
  return SQLITE_OK;
}

/* 1 if z[0..n) is well-formed UTF-8. */
static int csvUtf8(const unsigned char *z, sqlite3_int64 n){
  sqlite3_int64 i = 0;
  while( i<n ){
    unsigned char ch = z[i];
    int k = ch<0x80 ? 0 : (ch&0xE0)==0xC0 && ch>=0xC2 ? 1 : (ch&0xF0)==0xE0 ? 2
          : (ch&0xF8)==0xF0 && ch<=0xF4 ? 3 : -1;
    if( k<0 || n-i<=k ) return 0;
    for(i++; k>0; k--, i++) if( (z[i]&0xC0)!=0x80 ) return 0;
  }
  return 1;
}

/*
** Read the next record into c->rec. Returns SQLITE_OK, or SQLITE_DONE at
** the end of the file, or an error.
*/
static int csvReadRecord(CsvCursor *c){
  CsvRecord *r = &c->rec;
  int ch, rc;
  r->n = 0;
  r->nField = 0;
  /* Skip empty lines. */
  do{
    ch = csvGetc(c);
    if( ch=='\r' ){
      int nx = csvGetc(c);
      if( nx!='\n' ){ csvUngetc(c, nx); c->iLine++; }
    }
  }while( ch=='\n' || ch=='\r' );
  if( ch<0 ){
    if( ferror(c->in) ) return csvError(c, CSV_ERR "%s: read error", c->zUrl);
    return SQLITE_DONE;
  }
  c->iRecLine = c->iLine;
  for(;;){
    if( (rc = csvStartField(c))!=SQLITE_OK ) return rc;
    r->aNull[r->nField] = 0;
    if( ch=='"' ){
      int iQuote = c->iLine;
      for(;;){
        ch = csvGetc(c);
        if( ch<0 ){
          return csvError(c, CSV_ERR "%s line %d: quoted field is not closed",
                          c->zUrl, iQuote);
        }
        if( ch=='"' ){
          ch = csvGetc(c);
          if( ch!='"' ) break;
        }
        if( (rc = csvAppend(c, ch))!=SQLITE_OK ) return rc;
      }
      if( ch!=c->cDelim && ch!='\n' && ch!='\r' && ch>=0 ){
        return csvError(c, CSV_ERR "%s line %d: unexpected character after a quoted field",
                        c->zUrl, c->iLine);
      }
    }else{
      while( ch!=c->cDelim && ch!='\n' && ch!='\r' && ch>=0 ){
        if( (rc = csvAppend(c, ch))!=SQLITE_OK ) return rc;
        ch = csvGetc(c);
      }
      if( r->n==r->aOff[r->nField] ) r->aNull[r->nField] = 1;
    }
    r->aLen[r->nField] = r->n - r->aOff[r->nField];
    r->nField++;
    if( ch!=c->cDelim ) break;
    ch = csvGetc(c);
  }
  if( ch=='\r' ){
    int nx = csvGetc(c);
    if( nx!='\n' ){ csvUngetc(c, nx); c->iLine++; }
  }
  if( ch<0 && ferror(c->in) ) return csvError(c, CSV_ERR "%s: read error", c->zUrl);
  if( !csvUtf8((const unsigned char*)r->z, r->n) ){
    return csvError(c, CSV_ERR "%s line %d: not valid UTF-8", c->zUrl, c->iRecLine);
  }
  return SQLITE_OK;
}

static void csvJsonString(sqlite3_str *s, const char *z, sqlite3_int64 n){
  sqlite3_int64 i, iDone = 0;
  sqlite3_str_appendchar(s, 1, '"');
  for(i=0; i<n; i++){
    unsigned char ch = (unsigned char)z[i];
    if( ch>=0x20 && ch!='"' && ch!='\\' ) continue;
    sqlite3_str_append(s, z + iDone, (int)(i - iDone));
    iDone = i + 1;
    switch( ch ){
      case '"':  sqlite3_str_append(s, "\\\"", 2); break;
      case '\\': sqlite3_str_append(s, "\\\\", 2); break;
      case '\n': sqlite3_str_append(s, "\\n", 2); break;
      case '\r': sqlite3_str_append(s, "\\r", 2); break;
      case '\t': sqlite3_str_append(s, "\\t", 2); break;
      default:   sqlite3_str_appendf(s, "\\u%04x", ch); break;
    }
  }
  sqlite3_str_append(s, z + iDone, (int)(n - iDone));
  sqlite3_str_appendchar(s, 1, '"');
}

/* c->zRow = the current record as JSON. */
static int csvRowJson(CsvCursor *c){
  CsvVtab *v = (CsvVtab*)c->base.pVtab;
  CsvRecord *r = &c->rec;
  sqlite3_str *s = sqlite3_str_new(v->db);
  int i, bFirst = 1, rc;
  if( c->azHdr ){
    sqlite3_str_appendchar(s, 1, '{');
    for(i=0; i<c->nHdr; i++){
      if( c->aDup[i] ) continue;
      if( !bFirst ) sqlite3_str_appendchar(s, 1, ',');
      bFirst = 0;
      csvJsonString(s, c->azHdr[i], (sqlite3_int64)strlen(c->azHdr[i]));
      sqlite3_str_appendchar(s, 1, ':');
      if( i>=r->nField || r->aNull[i] ){
        sqlite3_str_append(s, "null", 4);
      }else{
        csvJsonString(s, r->z + r->aOff[i], r->aLen[i]);
      }
    }
    sqlite3_str_appendchar(s, 1, '}');
  }else{
    sqlite3_str_appendchar(s, 1, '[');
    for(i=0; i<r->nField; i++){
      if( i ) sqlite3_str_appendchar(s, 1, ',');
      if( r->aNull[i] ){
        sqlite3_str_append(s, "null", 4);
      }else{
        csvJsonString(s, r->z + r->aOff[i], r->aLen[i]);
      }
    }
    sqlite3_str_appendchar(s, 1, ']');
  }
  sqlite3_free(c->zRow);
  rc = sqlite3_str_errcode(s);
  c->zRow = sqlite3_str_finish(s);
  if( rc==SQLITE_TOOBIG ){
    return csvError(c, CSV_ERR "%s line %d: record too long", c->zUrl, c->iRecLine);
  }
  return rc;
}

/* ------------------------------------------------------------------ */
/* The table-valued function cypher_csv_rows(url, headers, delimiter)  */
/* ------------------------------------------------------------------ */

#define CSV_COL_VALUE   0
#define CSV_COL_URL     1
#define CSV_COL_HEADERS 2
#define CSV_COL_DELIM   3

static int csvConnect(sqlite3 *db, void *pAux, int argc, const char *const *argv,
                      sqlite3_vtab **ppVtab, char **pzErr){
  CsvVtab *v;
  int rc;
  (void)pAux; (void)argc; (void)argv; (void)pzErr;
  rc = sqlite3_declare_vtab(db,
         "CREATE TABLE x(value TEXT, _url HIDDEN, _headers HIDDEN, _delim HIDDEN)");
  if( rc!=SQLITE_OK ) return rc;
  sqlite3_vtab_config(db, SQLITE_VTAB_DIRECTONLY);
  v = (CsvVtab*)sqlite3_malloc(sizeof(*v));
  if( v==0 ) return SQLITE_NOMEM;
  memset(v, 0, sizeof(*v));
  v->db = db;
  *ppVtab = &v->base;
  return SQLITE_OK;
}
static int csvDisconnect(sqlite3_vtab *pVtab){
  sqlite3_free(pVtab);
  return SQLITE_OK;
}

/* All three arguments are required. Reading the file is costly, so ask
** the planner to read it once, in an outer loop, where it can. */
static int csvBestIndex(sqlite3_vtab *pVtab, sqlite3_index_info *p){
  int aCon[3] = {-1, -1, -1}, i;
  (void)pVtab;
  for(i=0; i<p->nConstraint; i++){
    const struct sqlite3_index_constraint *c = &p->aConstraint[i];
    int k = c->iColumn - CSV_COL_URL;
    if( k<0 || k>2 || c->op!=SQLITE_INDEX_CONSTRAINT_EQ ) continue;
    if( !c->usable ) return SQLITE_CONSTRAINT;
    aCon[k] = i;
  }
  for(i=0; i<3; i++){
    if( aCon[i]<0 ) return SQLITE_CONSTRAINT;
    p->aConstraintUsage[aCon[i]].argvIndex = i + 1;
    p->aConstraintUsage[aCon[i]].omit = 1;
  }
  p->estimatedCost = 1e6;
  p->estimatedRows = 1000;
  return SQLITE_OK;
}

static void csvReset(CsvCursor *c){
  int i;
  if( c->in ) fclose(c->in);
  c->in = 0;
  sqlite3_free(c->zUrl);
  c->zUrl = 0;
  for(i=0; i<c->nHdr; i++) sqlite3_free(c->azHdr[i]);
  sqlite3_free(c->azHdr);
  c->azHdr = 0;
  sqlite3_free(c->aDup);
  c->aDup = 0;
  c->nHdr = 0;
  sqlite3_free(c->zRow);
  c->zRow = 0;
  c->nBuf = c->iBuf = 0;
  c->cPushed = -1;
  c->iLine = 1;
  c->iRow = 0;
  c->bEof = 1;
}

static int csvOpen(sqlite3_vtab *pVtab, sqlite3_vtab_cursor **ppCur){
  CsvCursor *c = (CsvCursor*)sqlite3_malloc(sizeof(*c));
  (void)pVtab;
  if( c==0 ) return SQLITE_NOMEM;
  memset(c, 0, sizeof(*c));
  c->aBuf = (unsigned char*)sqlite3_malloc(CSV_BUFSZ);
  if( c->aBuf==0 ){ sqlite3_free(c); return SQLITE_NOMEM; }
  c->cPushed = -1;
  c->bEof = 1;
  *ppCur = &c->base;
  return SQLITE_OK;
}
static int csvClose(sqlite3_vtab_cursor *pCur){
  CsvCursor *c = (CsvCursor*)pCur;
  csvReset(c);
  sqlite3_free(c->rec.z);
  sqlite3_free(c->rec.aOff);
  sqlite3_free(c->rec.aLen);
  sqlite3_free(c->rec.aNull);
  sqlite3_free(c->aBuf);
  sqlite3_free(c);
  return SQLITE_OK;
}

static int csvNext(sqlite3_vtab_cursor *pCur){
  CsvCursor *c = (CsvCursor*)pCur;
  int rc = csvReadRecord(c);
  if( rc==SQLITE_DONE ){
    c->bEof = 1;
    return SQLITE_OK;
  }
  if( rc!=SQLITE_OK ) return rc;
  c->iRow++;
  return csvRowJson(c);
}

/* The first record, as the header names. */
static int csvReadHeaders(CsvCursor *c){
  CsvRecord *r = &c->rec;
  int rc = csvReadRecord(c), i, j;
  if( rc==SQLITE_DONE ){ c->bEof = 1; return SQLITE_OK; }
  if( rc!=SQLITE_OK ) return rc;
  c->azHdr = (char**)sqlite3_malloc64(sizeof(char*)*(r->nField));
  c->aDup = (unsigned char*)sqlite3_malloc64(r->nField);
  if( c->azHdr==0 || c->aDup==0 ) return SQLITE_NOMEM;
  for(i=0; i<r->nField; i++){
    c->azHdr[i] = sqlite3_mprintf("%.*s", (int)r->aLen[i], r->z + r->aOff[i]);
    if( c->azHdr[i]==0 ) return SQLITE_NOMEM;
    c->nHdr++;
  }
  for(i=0; i<c->nHdr; i++){
    c->aDup[i] = 0;
    for(j=i+1; j<c->nHdr && !c->aDup[i]; j++){
      if( strcmp(c->azHdr[i], c->azHdr[j])==0 ) c->aDup[i] = 1;
    }
  }
  return SQLITE_OK;
}

static int csvFilter(sqlite3_vtab_cursor *pCur, int idxNum, const char *idxStr,
                     int argc, sqlite3_value **argv){
  CsvCursor *c = (CsvCursor*)pCur;
  CsvVtab *v = (CsvVtab*)pCur->pVtab;
  CypherConn *pConn = cypherConnGet(v->db);
  const char *zUrl, *zDelim;
  char *zPath, *zErr = 0;
  int rc;
  (void)idxNum; (void)idxStr;
  csvReset(c);
  if( argc!=3 ) return csvError(c, "cypher_csv_rows(): expected 3 arguments");
  if( pConn==0 || pConn->zImportDir==0 ){
    return csvError(c, CSV_ERR "LOAD CSV is disabled on this connection. To let it read"
                    " the files in a directory, run the SQL SELECT cypher_import_dir('/path')");
  }
  if( sqlite3_value_type(argv[0])!=SQLITE_TEXT ){
    return csvError(c, "TypeError: LOAD CSV FROM expects a string URL");
  }
  zUrl = (const char*)sqlite3_value_text(argv[0]);
  zDelim = (const char*)sqlite3_value_text(argv[2]);
  if( zUrl==0 || zDelim==0 ) return SQLITE_NOMEM;
  if( strlen(zUrl)!=(size_t)sqlite3_value_bytes(argv[0]) ){
    return csvError(c, CSV_ERR "Invalid URL: it contains a NUL character");
  }
  c->zUrl = sqlite3_mprintf("%s", zUrl);
  if( c->zUrl==0 ) return SQLITE_NOMEM;
  zPath = csvResolve(pConn->zImportDir, zUrl, &zErr);
  if( zPath==0 ){
    if( zErr==0 ) return SQLITE_NOMEM;
    rc = csvError(c, "%s", zErr);
    sqlite3_free(zErr);
    return rc;
  }
  c->in = fopen(zPath, "rb");
  sqlite3_free(zPath);
  if( c->in==0 ){
    return csvError(c, CSV_ERR "Couldn't load the external resource at: %s", zUrl);
  }
  c->cDelim = (unsigned char)zDelim[0];
  c->mxLen = sqlite3_limit(v->db, SQLITE_LIMIT_LENGTH, -1);
  c->bEof = 0;

  /* Skip a UTF-8 byte order mark. */
  c->nBuf = (int)fread(c->aBuf, 1, CSV_BUFSZ, c->in);
  if( c->nBuf<0 ) c->nBuf = 0;
  if( c->nBuf>=3 && memcmp(c->aBuf, "\xEF\xBB\xBF", 3)==0 ) c->iBuf = 3;

  if( sqlite3_value_int(argv[1]) ){
    rc = csvReadHeaders(c);
    if( rc!=SQLITE_OK || c->bEof ) return rc;
  }
  return csvNext(pCur);
}

static int csvEof(sqlite3_vtab_cursor *pCur){
  return ((CsvCursor*)pCur)->bEof;
}
static int csvColumn(sqlite3_vtab_cursor *pCur, sqlite3_context *ctx, int i){
  CsvCursor *c = (CsvCursor*)pCur;
  if( i==CSV_COL_VALUE && c->zRow ){
    sqlite3_result_text(ctx, c->zRow, -1, SQLITE_TRANSIENT);
  }
  return SQLITE_OK;
}
static int csvRowid(sqlite3_vtab_cursor *pCur, sqlite3_int64 *pRowid){
  *pRowid = ((CsvCursor*)pCur)->iRow;
  return SQLITE_OK;
}

static const sqlite3_module csvModule = {
  0, 0, csvConnect, csvBestIndex, csvDisconnect, 0,
  csvOpen, csvClose, csvFilter, csvNext, csvEof,
  csvColumn, csvRowid,
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
};

int cypherCsvRegister(sqlite3 *db){
  int rc = sqlite3_create_function(db, "cypher_import_dir", 1, SQLITE_UTF8|SQLITE_DIRECTONLY,
                                   0, fnImportDir, 0, 0);
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_import_dir", 0, SQLITE_UTF8|SQLITE_DIRECTONLY,
                                 0, fnImportDir, 0, 0);
  }
  if( rc==SQLITE_OK ) rc = sqlite3_create_module(db, "cypher_csv_rows", &csvModule, 0);
  return rc;
}
