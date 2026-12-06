/*
** Cypherlite: SQL functions used by the translated SQL.
**
** Graph values:
**   cypher_node(id, labels, properties)        node as a JSON object
**   cypher_rel(id, type, src, dst, properties) relationship as a JSON object
**
** Cypher semantics that SQL does not have:
**   cypher_add(a, b)          Cypher '+': numbers, strings, lists
**   cypher_starts_with(a, b), cypher_ends_with(a, b), cypher_contains(a, b)
**   cypher_list(x)            x as a JSON list (a scalar becomes [x])
**   cypher_size(x)            length of a string or a list
**   cypher_split, cypher_reverse, cypher_tostring, cypher_tointeger,
**   cypher_tofloat, cypher_toboolean, cypher_range
**   cypher_nonneg(x, what)    x, or an error unless x is an integer >= 0
**   cypher_raise(msg)         raises msg as an error
**
** cypherlite_version()       the version of Cypherlite, e.g. "0.1.0"
**
** Internal:
**   cypher_exec(token, script, final, names, params...)  see fnExec
**
** User-defined procedures: CREATE VIRTUAL TABLE "my.proc" USING
** cypher_procedure(signature, select), see procConnect.
**
** The openCypher 9 reference's example user-defined functions:
**   org.opencypher.function.example.join(list [, delimiter])
**   org.opencypher.function.example.longestString(string)   an aggregate
**
** Older names kept for compatibility: cypher_prop, cypher_labels,
** cypher_type, cypher_id.
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <errno.h>
#include <string.h>
#include <stdlib.h>
#include <ctype.h>

#define JSON_SUBTYPE 74   /* 'J', the subtype SQLite's JSON functions use */

int cypherliteRegexpInit(sqlite3 *db, char **pzErr, const void *pApi);
int cypherValuesRegister(sqlite3 *db);

/* ------------------------------------------------------------------ */
/* JSON text helpers                                                    */
/* ------------------------------------------------------------------ */

/* A JSON string, escaped as SQLite's JSON functions escape it. */
static void jsonString(sqlite3_str *s, const char *z, int n){
  int i;
  sqlite3_str_appendchar(s, 1, '"');
  for(i=0; i<n; i++){
    unsigned char c = (unsigned char)z[i];
    if( c=='"' || c=='\\' ){
      sqlite3_str_appendchar(s, 1, '\\');
      sqlite3_str_appendchar(s, 1, (char)c);
    }else if( c<0x20 ){
      switch( c ){
        case '\b': sqlite3_str_appendall(s, "\\b"); break;
        case '\f': sqlite3_str_appendall(s, "\\f"); break;
        case '\n': sqlite3_str_appendall(s, "\\n"); break;
        case '\r': sqlite3_str_appendall(s, "\\r"); break;
        case '\t': sqlite3_str_appendall(s, "\\t"); break;
        default:   sqlite3_str_appendf(s, "\\u%04x", c); break;
      }
    }else{
      sqlite3_str_appendchar(s, 1, (char)c);
    }
  }
  sqlite3_str_appendchar(s, 1, '"');
}

/* A JSON number, formatted as SQLite's JSON functions format it: the 0
** flag writes an infinity as 9.0e+999, which JSON can hold. */
static void appendReal(sqlite3_str *s, double r){
  int n0 = sqlite3_str_length(s), n;
  const char *z;
  sqlite3_str_appendf(s, "%!0.15g", r);
  z = sqlite3_str_value(s);
  n = sqlite3_str_length(s);
  if( z && n>n0 && memchr(z+n0, '.', n-n0)==0 && memchr(z+n0, 'e', n-n0)==0 ){
    sqlite3_str_append(s, ".0", 2);
  }
}

static void appendInt(sqlite3_str *s, sqlite3_int64 i){
  char buf[24];
  int k = (int)sizeof(buf);
  sqlite3_uint64 u = i<0 ? (sqlite3_uint64)0 - (sqlite3_uint64)i : (sqlite3_uint64)i;
  do{ buf[--k] = (char)('0' + (int)(u%10)); u /= 10; }while( u );
  if( i<0 ) buf[--k] = '-';
  sqlite3_str_append(s, buf+k, (int)sizeof(buf)-k);
}

static int isJson(sqlite3_value *v){
  return sqlite3_value_type(v)==SQLITE_TEXT && sqlite3_value_subtype(v)==JSON_SUBTYPE;
}

/* A Cypher boolean: 'true' or 'false' with the JSON subtype. */
static int isBool(sqlite3_value *v){
  const char *z;
  if( !isJson(v) ) return 0;
  z = (const char*)sqlite3_value_text(v);
  return strcmp(z,"true")==0 || strcmp(z,"false")==0;
}

static const char *skipWs(const char *z){
  while( *z==' ' || *z=='\t' || *z=='\n' || *z=='\r' ) z++;
  return z;
}

/* True if v is a list: JSON text that is an array. Text without the JSON
** subtype counts too when it starts with '[', since lists lose the
** subtype when they pass through a table or subquery. */
static int isList(sqlite3_value *v){
  const char *z;
  if( sqlite3_value_type(v)!=SQLITE_TEXT ) return 0;
  z = skipWs((const char*)sqlite3_value_text(v));
  return z[0]=='[';
}

/* Append v as a JSON value. */
static void jsonValue(sqlite3_str *s, sqlite3_value *v){
  if( cypherIsNaN(v) ){
    sqlite3_str_appendall(s, "{\"_nan\":1}");
    return;
  }
  switch( sqlite3_value_type(v) ){
    case SQLITE_NULL:    sqlite3_str_appendall(s, "null"); break;
    case SQLITE_INTEGER: appendInt(s, sqlite3_value_int64(v)); break;
    case SQLITE_FLOAT:   appendReal(s, sqlite3_value_double(v)); break;
    case SQLITE_TEXT:
      if( isJson(v) ){
        sqlite3_str_append(s, (const char*)sqlite3_value_text(v), sqlite3_value_bytes(v));
      }else{
        jsonString(s, (const char*)sqlite3_value_text(v), sqlite3_value_bytes(v));
      }
      break;
    default:
      jsonString(s, (const char*)sqlite3_value_text(v), sqlite3_value_bytes(v));
  }
}

/*
** cypher_jarray(v, ...) and cypher_jobject(key, v, ...): list and map
** literals. They write what json_array() and json_object() write, and also
** keep a NaN as {"_nan":1}. Literals are short and built on every row, so
** they are written into a buffer on the stack, as json_array() does, and
** copied once into the result.
*/
typedef struct JOut JOut;
struct JOut {
  char *z;                /* aSpace, or memory from sqlite3_malloc64() */
  sqlite3_int64 n, nAlloc;
  int bOom;
  char aSpace[256];
};
static void joInit(JOut *p){
  p->z = p->aSpace; p->n = 0; p->nAlloc = (sqlite3_int64)sizeof(p->aSpace); p->bOom = 0;
}
static int joGrow(JOut *p, sqlite3_int64 need){
  sqlite3_int64 nNew;
  char *zNew;
  if( p->bOom ) return 1;
  if( p->n+need<=p->nAlloc ) return 0;
  nNew = (p->nAlloc + need)*2;
  if( p->z==p->aSpace ){
    zNew = (char*)sqlite3_malloc64(nNew);
    if( zNew ) memcpy(zNew, p->z, (size_t)p->n);
  }else{
    zNew = (char*)sqlite3_realloc64(p->z, nNew);
  }
  if( zNew==0 ){ p->bOom = 1; return 1; }
  p->z = zNew; p->nAlloc = nNew;
  return 0;
}
static void joAppend(JOut *p, const char *z, sqlite3_int64 n){
  if( n>0 && z && joGrow(p, n)==0 ){ memcpy(p->z+p->n, z, (size_t)n); p->n += n; }
}
static void joChar(JOut *p, char c){
  if( joGrow(p, 1)==0 ) p->z[p->n++] = c;
}
/* Escaped as jsonString() escapes it. */
static void joString(JOut *p, const unsigned char *z, int n){
  int i, k = 0;
  joChar(p, '"');
  for(i=0; i<n; i++){
    unsigned char c = z[i];
    if( c>=0x20 && c!='"' && c!='\\' ) continue;
    joAppend(p, (const char*)z+k, i-k);
    k = i+1;
    switch( c ){
      case '"':  joAppend(p, "\\\"", 2); break;
      case '\\': joAppend(p, "\\\\", 2); break;
      case '\b': joAppend(p, "\\b", 2); break;
      case '\f': joAppend(p, "\\f", 2); break;
      case '\n': joAppend(p, "\\n", 2); break;
      case '\r': joAppend(p, "\\r", 2); break;
      case '\t': joAppend(p, "\\t", 2); break;
      default: {
        char buf[8];
        sqlite3_snprintf(sizeof(buf), buf, "\\u%04x", c);
        joAppend(p, buf, 6);
      }
    }
  }
  joAppend(p, (const char*)z+k, n-k);
  joChar(p, '"');
}
/* As jsonValue() writes v. */
static void joValue(JOut *p, sqlite3_value *v){
  char buf[48];
  switch( sqlite3_value_type(v) ){
    case SQLITE_NULL:
      joAppend(p, "null", 4);
      break;
    case SQLITE_INTEGER: {
      sqlite3_int64 i = sqlite3_value_int64(v);
      sqlite3_uint64 u = i<0 ? (sqlite3_uint64)0 - (sqlite3_uint64)i : (sqlite3_uint64)i;
      int k = 24;
      do{ buf[--k] = (char)('0' + (int)(u%10)); u /= 10; }while( u );
      if( i<0 ) buf[--k] = '-';
      joAppend(p, buf+k, 24-k);
      break;
    }
    case SQLITE_FLOAT: {
      int n;
      sqlite3_snprintf(sizeof(buf), buf, "%!0.15g", sqlite3_value_double(v));
      n = (int)strlen(buf);
      joAppend(p, buf, n);
      if( memchr(buf, '.', n)==0 && memchr(buf, 'e', n)==0 ) joAppend(p, ".0", 2);
      break;
    }
    case SQLITE_TEXT:
      if( cypherIsNaN(v) ){
        joAppend(p, "{\"_nan\":1}", 10);
      }else if( isJson(v) ){
        joAppend(p, (const char*)sqlite3_value_text(v), sqlite3_value_bytes(v));
      }else{
        joString(p, sqlite3_value_text(v), sqlite3_value_bytes(v));
      }
      break;
    default:
      joString(p, sqlite3_value_text(v), sqlite3_value_bytes(v));
  }
}
static void joResult(sqlite3_context *ctx, JOut *p){
  if( p->bOom ){
    sqlite3_result_error_nomem(ctx);
  }else if( p->z==p->aSpace ){
    sqlite3_result_text64(ctx, p->z, (sqlite3_uint64)p->n, SQLITE_TRANSIENT, SQLITE_UTF8);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }else{
    sqlite3_result_text64(ctx, p->z, (sqlite3_uint64)p->n, sqlite3_free, SQLITE_UTF8);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  if( p->z!=p->aSpace ) sqlite3_free(p->z);
}

/* cypher_listelem(x): x as it reads back from a list that joValue() wrote,
** for quantifiers that evaluate a short list without building it. A float
** keeps 15 significant digits, as JSON stores it, and any other string but
** a NaN or JSON (a temporal, say) becomes a plain string. */
static void fnListElem(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_value *v = argv[0];
  (void)argc;
  switch( sqlite3_value_type(v) ){
    case SQLITE_FLOAT: {
      char buf[48];
      sqlite3_snprintf(sizeof(buf), buf, "%!0.15g", sqlite3_value_double(v));
      sqlite3_result_double(ctx, strtod(buf, 0));
      break;
    }
    case SQLITE_TEXT:
      if( cypherIsNaN(v) ){
        cypherResultNaN(ctx);
      }else if( isJson(v) ){
        sqlite3_result_value(ctx, v);
        sqlite3_result_subtype(ctx, JSON_SUBTYPE);
      }else{
        sqlite3_result_text(ctx, (const char*)sqlite3_value_text(v),
                            sqlite3_value_bytes(v), SQLITE_TRANSIENT);
      }
      break;
    case SQLITE_BLOB:
      sqlite3_result_text(ctx, (const char*)sqlite3_value_text(v),
                          sqlite3_value_bytes(v), SQLITE_TRANSIENT);
      break;
    default:
      sqlite3_result_value(ctx, v);
  }
}

static void fnJArray(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  JOut o;
  int i;
  joInit(&o);
  joChar(&o, '[');
  for(i=0; i<argc; i++){
    if( i ) joChar(&o, ',');
    joValue(&o, argv[i]);
  }
  joChar(&o, ']');
  joResult(ctx, &o);
}
static void fnJObject(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  JOut o;
  int i;
  joInit(&o);
  joChar(&o, '{');
  for(i=0; i+1<argc; i+=2){
    if( i ) joChar(&o, ',');
    joString(&o, sqlite3_value_text(argv[i]), sqlite3_value_bytes(argv[i]));
    joChar(&o, ':');
    joValue(&o, argv[i+1]);
  }
  joChar(&o, '}');
  joResult(ctx, &o);
}

/* Call x(z, n) for each top-level element of the JSON array z. */
static int jsonEach(const char *z, void (*x)(void*, const char*, int), void *pArg){
  int depth = 0, n = 0;
  const char *zStart = 0;
  z = skipWs(z);
  if( *z!='[' ) return -1;
  z++;
  for(; *z; z++){
    char c = *z;
    if( zStart==0 ){
      if( c==' ' || c=='\t' || c=='\n' || c=='\r' ) continue;
      if( c==']' && depth==0 ) return n;
      zStart = z;
    }
    if( c=='"' ){
      z++;
      while( *z && *z!='"' ){ if( *z=='\\' && z[1] ) z++; z++; }
      if( *z==0 ) return -1;
      continue;
    }
    if( c=='[' || c=='{' ){ depth++; continue; }
    if( (c==']' || c=='}') && depth>0 ){ depth--; continue; }
    if( depth==0 && (c==',' || c==']') ){
      const char *zEnd = z;
      while( zEnd>zStart && (zEnd[-1]==' ' || zEnd[-1]=='\n' || zEnd[-1]=='\t' || zEnd[-1]=='\r') ) zEnd--;
      if( x ) x(pArg, zStart, (int)(zEnd-zStart));
      n++;
      zStart = 0;
      if( c==']' ) return n;
    }
  }
  return -1;
}

static void resultJson(sqlite3_context *ctx, sqlite3_str *s){
  int n = sqlite3_str_length(s);
  char *z = sqlite3_str_finish(s);
  if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
  sqlite3_result_text(ctx, z, n, sqlite3_free);
  sqlite3_result_subtype(ctx, JSON_SUBTYPE);
}

/* ------------------------------------------------------------------ */
/* Graph values                                                         */
/* ------------------------------------------------------------------ */

static void fnNode(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  char zHead[48];
  const char *zLab, *zProp;
  int nHead, nLab, nProp;
  sqlite3_uint64 nTot;
  char *zOut, *p;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( sqlite3_value_type(argv[1])==SQLITE_NULL ){
    zLab = "[]"; nLab = 2;
  }else{
    zLab = (const char*)sqlite3_value_text(argv[1]);
    if( zLab==0 ){ sqlite3_result_error_nomem(ctx); return; }
    nLab = sqlite3_value_bytes(argv[1]);
  }
  if( sqlite3_value_type(argv[2])==SQLITE_NULL ){
    zProp = "{}"; nProp = 2;
  }else{
    zProp = (const char*)sqlite3_value_text(argv[2]);
    if( zProp==0 ){ sqlite3_result_error_nomem(ctx); return; }
    nProp = sqlite3_value_bytes(argv[2]);
  }
  sqlite3_snprintf(sizeof(zHead), zHead, "{\"_id\":%lld,\"_labels\":",
                   sqlite3_value_int64(argv[0]));
  nHead = (int)strlen(zHead);
  nTot = (sqlite3_uint64)nHead + (sqlite3_uint64)nLab + 10 + (sqlite3_uint64)nProp + 1;
  zOut = (char*)sqlite3_malloc64(nTot + 1);
  if( zOut==0 ){ sqlite3_result_error_nomem(ctx); return; }
  p = zOut;
  memcpy(p, zHead, (size_t)nHead); p += nHead;
  memcpy(p, zLab, (size_t)nLab); p += nLab;
  memcpy(p, ",\"_props\":", 10); p += 10;
  memcpy(p, zProp, (size_t)nProp); p += nProp;
  *p++ = '}';
  *p = 0;
  sqlite3_result_text64(ctx, zOut, nTot, sqlite3_free, SQLITE_UTF8);
  sqlite3_result_subtype(ctx, JSON_SUBTYPE);
}

static void fnRel(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_str *s;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( cypherIsNaN(argv[0]) ){
    sqlite3_result_error(ctx, "TypeError: reverse() expects a string or a list", -1);
    return;
  }
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  sqlite3_str_appendf(s, "{\"_id\":%lld,\"_type\":", sqlite3_value_int64(argv[0]));
  jsonValue(s, argv[1]);
  sqlite3_str_appendf(s, ",\"_src\":%lld,\"_dst\":%lld,\"_props\":%s}",
      sqlite3_value_int64(argv[2]), sqlite3_value_int64(argv[3]),
      sqlite3_value_type(argv[4])==SQLITE_NULL ? "{}" : (const char*)sqlite3_value_text(argv[4]));
  resultJson(ctx, s);
}

/* ------------------------------------------------------------------ */
/* Operators                                                            */
/* ------------------------------------------------------------------ */

static void appendAsString(sqlite3_str *s, sqlite3_value *v){
  if( sqlite3_value_type(v)==SQLITE_FLOAT ){
    char *z = sqlite3_mprintf("%!.15g", sqlite3_value_double(v));
    if( z ){
      sqlite3_str_appendall(s, z);
      if( strchr(z,'.')==0 && strchr(z,'e')==0 && strchr(z,'n')==0 && strchr(z,'I')==0 ){
        sqlite3_str_appendall(s, ".0");
      }
      sqlite3_free(z);
    }
  }else{
    sqlite3_str_append(s, (const char*)sqlite3_value_text(v), sqlite3_value_bytes(v));
  }
}

typedef struct ListBuild ListBuild;
struct ListBuild { sqlite3_str *s; int n; };
static void listAppendRaw(void *p, const char *z, int n){
  ListBuild *b = (ListBuild*)p;
  if( b->n++ ) sqlite3_str_appendchar(b->s, 1, ',');
  sqlite3_str_append(b->s, z, n);
}

static void fnAdd(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t0 = sqlite3_value_type(argv[0]);
  int t1 = sqlite3_value_type(argv[1]);
  int l0, l1;
  (void)argc;
  if( t0==SQLITE_INTEGER && t1==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]);
    sqlite3_int64 b = sqlite3_value_int64(argv[1]);
    if( (b>0 && a>0x7fffffffffffffffLL-b) || (b<0 && a<(-0x7fffffffffffffffLL-1)-b) ){
      sqlite3_result_error(ctx, "ArithmeticError: integer overflow", -1);
      return;
    }
    sqlite3_result_int64(ctx, a+b);
    return;
  }
  if( t0==SQLITE_NULL || t1==SQLITE_NULL ) return;
  if( (t0==SQLITE_INTEGER || t0==SQLITE_FLOAT) && (t1==SQLITE_INTEGER || t1==SQLITE_FLOAT) ){
    cypherResultDouble(ctx, sqlite3_value_double(argv[0]) + sqlite3_value_double(argv[1]));
    return;
  }
  if( (t0==SQLITE_TEXT || t1==SQLITE_TEXT)
   && cypherTemporalArith(ctx, '+', argv[0], argv[1]) ) return;
  l0 = isList(argv[0]);
  l1 = isList(argv[1]);
  if( !l0 && !l1 && (isBool(argv[0]) || isBool(argv[1])) ){
    sqlite3_result_error(ctx, "TypeError: cannot add a boolean", -1);
    return;
  }
  if( l0 || l1 ){
    ListBuild b;
    b.s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
    b.n = 0;
    sqlite3_str_appendchar(b.s, 1, '[');
    if( l0 ){
      jsonEach((const char*)sqlite3_value_text(argv[0]), listAppendRaw, &b);
    }else{
      if( b.n++ ) sqlite3_str_appendchar(b.s, 1, ',');
      jsonValue(b.s, argv[0]);
    }
    if( l1 ){
      jsonEach((const char*)sqlite3_value_text(argv[1]), listAppendRaw, &b);
    }else{
      if( b.n++ ) sqlite3_str_appendchar(b.s, 1, ',');
      jsonValue(b.s, argv[1]);
    }
    sqlite3_str_appendchar(b.s, 1, ']');
    resultJson(ctx, b.s);
    return;
  }
  if( (t0==SQLITE_INTEGER || t0==SQLITE_FLOAT || cypherIsNaN(argv[0]))
   && (t1==SQLITE_INTEGER || t1==SQLITE_FLOAT || cypherIsNaN(argv[1])) ){
    cypherResultNaN(ctx);
    return;
  }
  if( t0==SQLITE_TEXT || t1==SQLITE_TEXT ){
    sqlite3_str *s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
    int n;
    char *z;
    appendAsString(s, argv[0]);
    appendAsString(s, argv[1]);
    n = sqlite3_str_length(s);
    z = sqlite3_str_finish(s);
    if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
    sqlite3_result_text(ctx, z, n, sqlite3_free);
    return;
  }
  sqlite3_result_error(ctx, "TypeError: cannot add these values", -1);
}

/* For STARTS WITH, ENDS WITH, CONTAINS: NULL unless both are strings. */
static int bothText(sqlite3_value **argv){
  return sqlite3_value_type(argv[0])==SQLITE_TEXT && sqlite3_value_type(argv[1])==SQLITE_TEXT
      && !isJson(argv[0]) && !isJson(argv[1])
      && !cypherIsNaN(argv[0]) && !cypherIsNaN(argv[1])
      && !cypherIsTemporal(argv[0]) && !cypherIsTemporal(argv[1]);
}
static void fnStartsWith(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int n0, n1;
  (void)argc;
  if( !bothText(argv) ) return;
  n0 = sqlite3_value_bytes(argv[0]);
  n1 = sqlite3_value_bytes(argv[1]);
  sqlite3_result_int(ctx, n1<=n0 && memcmp(sqlite3_value_text(argv[0]),
                                           sqlite3_value_text(argv[1]), n1)==0);
}
static void fnEndsWith(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int n0, n1;
  (void)argc;
  if( !bothText(argv) ) return;
  n0 = sqlite3_value_bytes(argv[0]);
  n1 = sqlite3_value_bytes(argv[1]);
  sqlite3_result_int(ctx, n1<=n0 && memcmp(sqlite3_value_text(argv[0])+n0-n1,
                                           sqlite3_value_text(argv[1]), n1)==0);
}
static void fnContains(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  if( !bothText(argv) ) return;
  sqlite3_result_int(ctx, strstr((const char*)sqlite3_value_text(argv[0]),
                                 (const char*)sqlite3_value_text(argv[1]))!=0);
}

/* ------------------------------------------------------------------ */
/* Lists and strings                                                    */
/* ------------------------------------------------------------------ */

static void fnList(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_str *s;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( isList(argv[0]) ){
    sqlite3_result_value(ctx, argv[0]);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  sqlite3_str_appendchar(s, 1, '[');
  jsonValue(s, argv[0]);
  sqlite3_str_appendchar(s, 1, ']');
  resultJson(ctx, s);
}

static int utf8Len(const unsigned char *z, int n){
  int i, len = 0;
  for(i=0; i<n; i++) if( (z[i]&0xc0)!=0x80 ) len++;
  return len;
}

static void fnRight(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const unsigned char *z;
  int nb, len, skip, i = 0;
  sqlite3_int64 n;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL
   || sqlite3_value_type(argv[1])==SQLITE_NULL ) return;
  z = sqlite3_value_text(argv[0]);
  if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
  nb = sqlite3_value_bytes(argv[0]);
  n = sqlite3_value_int64(argv[1]);
  if( n<=0 ){ sqlite3_result_text(ctx, "", 0, SQLITE_STATIC); return; }
  len = utf8Len(z, nb);
  if( n>=len ){ sqlite3_result_text(ctx, (const char*)z, nb, SQLITE_TRANSIENT); return; }
  skip = len - (int)n;
  while( i<nb && skip>0 ){
    i++;
    while( i<nb && (z[i]&0xc0)==0x80 ) i++;
    skip--;
  }
  sqlite3_result_text(ctx, (const char*)z + i, nb - i, SQLITE_TRANSIENT);
}

typedef struct CollectCtx CollectCtx;
struct CollectCtx {
  sqlite3_str *s;
  int n;
};
static void collectStep(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CollectCtx *c;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  c = (CollectCtx*)sqlite3_aggregate_context(ctx, (int)sizeof(CollectCtx));
  if( c==0 ) return;
  if( c->s==0 ){
    c->s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
    if( c->s==0 ){ sqlite3_result_error_nomem(ctx); return; }
    sqlite3_str_appendchar(c->s, 1, '[');
  }
  if( c->n++ ) sqlite3_str_appendchar(c->s, 1, ',');
  jsonValue(c->s, argv[0]);
}
static void collectFinal(sqlite3_context *ctx){
  CollectCtx *c = (CollectCtx*)sqlite3_aggregate_context(ctx, 0);
  if( c==0 || c->s==0 ){
    sqlite3_result_text(ctx, "[]", 2, SQLITE_STATIC);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  sqlite3_str_appendchar(c->s, 1, ']');
  resultJson(ctx, c->s);
}

static void fnSize(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  switch( sqlite3_value_type(argv[0]) ){
    case SQLITE_NULL: return;
    case SQLITE_TEXT:
      if( isList(argv[0]) ){
        int n = jsonEach((const char*)sqlite3_value_text(argv[0]), 0, 0);
        if( n>=0 ){ sqlite3_result_int(ctx, n); return; }
      }
      if( isJson(argv[0]) || cypherIsNaN(argv[0]) ) break;
      sqlite3_result_int(ctx, utf8Len(sqlite3_value_text(argv[0]), sqlite3_value_bytes(argv[0])));
      return;
    default: break;
  }
  sqlite3_result_error(ctx, "TypeError: size() expects a string or a list", -1);
}

static void fnSplit(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *z, *zDelim;
  int nDelim;
  sqlite3_str *s;
  int n = 0;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL || sqlite3_value_type(argv[1])==SQLITE_NULL ) return;
  z = (const char*)sqlite3_value_text(argv[0]);
  zDelim = (const char*)sqlite3_value_text(argv[1]);
  nDelim = (int)strlen(zDelim);
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  sqlite3_str_appendchar(s, 1, '[');
  if( nDelim==0 ){
    /* split into characters */
    while( *z ){
      int k = 1;
      while( (((unsigned char)z[k])&0xc0)==0x80 ) k++;
      if( n++ ) sqlite3_str_appendchar(s, 1, ',');
      jsonString(s, z, k);
      z += k;
    }
  }else{
    for(;;){
      const char *zHit = strstr(z, zDelim);
      int k = zHit ? (int)(zHit - z) : (int)strlen(z);
      if( n++ ) sqlite3_str_appendchar(s, 1, ',');
      jsonString(s, z, k);
      if( zHit==0 ) break;
      z = zHit + nDelim;
    }
  }
  sqlite3_str_appendchar(s, 1, ']');
  resultJson(ctx, s);
}

typedef struct Piece Piece;
struct Piece { const char *z; int n; };
typedef struct PieceList PieceList;
struct PieceList { Piece *a; int n; int nAlloc; };
static void pieceAppend(void *p, const char *z, int n){
  PieceList *l = (PieceList*)p;
  if( l->n>=l->nAlloc ){
    int nNew = l->nAlloc ? l->nAlloc*2 : 16;
    Piece *a = (Piece*)sqlite3_realloc(l->a, (int)sizeof(Piece)*nNew);
    if( a==0 ) return;
    l->a = a;
    l->nAlloc = nNew;
  }
  l->a[l->n].z = z;
  l->a[l->n].n = n;
  l->n++;
}

static void fnReverse(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_str *s;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( cypherIsNaN(argv[0]) ){
    sqlite3_result_error(ctx, "TypeError: reverse() expects a string or a list", -1);
    return;
  }
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  if( isList(argv[0]) ){
    PieceList l;
    int i;
    memset(&l, 0, sizeof(l));
    jsonEach((const char*)sqlite3_value_text(argv[0]), pieceAppend, &l);
    sqlite3_str_appendchar(s, 1, '[');
    for(i=l.n-1; i>=0; i--){
      if( i<l.n-1 ) sqlite3_str_appendchar(s, 1, ',');
      sqlite3_str_append(s, l.a[i].z, l.a[i].n);
    }
    sqlite3_str_appendchar(s, 1, ']');
    sqlite3_free(l.a);
    resultJson(ctx, s);
  }else{
    const unsigned char *z = sqlite3_value_text(argv[0]);
    int n = sqlite3_value_bytes(argv[0]);
    int i = n;
    char *zOut;
    while( i>0 ){
      int k = i-1;
      while( k>0 && (z[k]&0xc0)==0x80 ) k--;
      sqlite3_str_append(s, (const char*)z+k, i-k);
      i = k;
    }
    n = sqlite3_str_length(s);
    zOut = sqlite3_str_finish(s);
    if( zOut==0 ){ sqlite3_result_error_nomem(ctx); return; }
    sqlite3_result_text(ctx, zOut, n, sqlite3_free);
  }
}

static void fnToString(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_str *s;
  char *z;
  int n;
  (void)argc;
  switch( sqlite3_value_type(argv[0]) ){
    case SQLITE_NULL: return;
    case SQLITE_TEXT:
      if( isJson(argv[0]) && !isBool(argv[0]) ){
        sqlite3_result_error(ctx, "TypeError: toString() cannot convert a list or map", -1);
        return;
      }
      /* plain text, also for booleans: drop the subtype */
      sqlite3_result_text(ctx, (const char*)sqlite3_value_text(argv[0]),
                          sqlite3_value_bytes(argv[0]), SQLITE_TRANSIENT);
      return;
    case SQLITE_INTEGER:
    case SQLITE_FLOAT:
      s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
      appendAsString(s, argv[0]);
      n = sqlite3_str_length(s);
      z = sqlite3_str_finish(s);
      if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
      sqlite3_result_text(ctx, z, n, sqlite3_free);
      return;
    default:
      sqlite3_result_error(ctx, "Type mismatch: toString() cannot convert this value", -1);
  }
}

/* Parse z as a number. Return 1 for an integer, 2 for a float, 3 for
** integer text outside the signed range (available as a float), or 0. */
static int parseNumber(const char *z, sqlite3_int64 *pi, double *pr){
  char *zEnd;
  z = skipWs(z);
  if( *z==0 ) return 0;
  {
    long long v;
    errno = 0;
    v = strtoll(z, &zEnd, 10);
    if( zEnd!=z && *skipWs(zEnd)==0 ){
      if( errno==ERANGE ){ *pr = strtod(z, 0); return 3; }
      *pi = v;
      return 1;
    }
  }
  {
    double r = strtod(z, &zEnd);
    if( zEnd!=z && *skipWs(zEnd)==0 ){ *pr = r; return 2; }
  }
  return 0;
}

static void fnToInteger(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_int64 i;
  double r;
  (void)argc;
  switch( sqlite3_value_type(argv[0]) ){
    case SQLITE_INTEGER: sqlite3_result_value(ctx, argv[0]); return;
    case SQLITE_FLOAT: r = sqlite3_value_double(argv[0]); break;
    case SQLITE_TEXT:
      if( cypherIsNaN(argv[0]) ) return;
      if( isBool(argv[0]) ){
        sqlite3_result_int(ctx, sqlite3_value_text(argv[0])[0]=='t');
        return;
      }
      if( isJson(argv[0]) ){
        sqlite3_result_error(ctx, "TypeError: toInteger() expects a number, string or boolean", -1);
        return;
      }
      switch( parseNumber((const char*)sqlite3_value_text(argv[0]), &i, &r) ){
        case 1: sqlite3_result_int64(ctx, i); return;
        case 2: break;
        default: return;
      }
      break;
    default: return;
  }
  /* 2^63 is exactly representable as a double; LLONG_MAX rounds up to it. */
  if( r>=-9223372036854775808.0 && r<9223372036854775808.0 ){
    sqlite3_result_int64(ctx, (sqlite3_int64)r);
  }
}

static void fnToFloat(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_int64 i;
  double r;
  (void)argc;
  switch( sqlite3_value_type(argv[0]) ){
    case SQLITE_INTEGER:
    case SQLITE_FLOAT: cypherResultDouble(ctx, sqlite3_value_double(argv[0])); return;
    case SQLITE_TEXT:
      if( cypherIsNaN(argv[0]) ){
        cypherResultNaN(ctx);
        return;
      }
      if( isJson(argv[0]) ){
        sqlite3_result_error(ctx, "TypeError: toFloat() expects a number or string", -1);
        return;
      }
      switch( parseNumber((const char*)sqlite3_value_text(argv[0]), &i, &r) ){
        case 1: cypherResultDouble(ctx, (double)i); return;
        case 2: case 3: cypherResultDouble(ctx, r); return;
      }
      return;
  }
}

static void resultBool(sqlite3_context *ctx, int b){
  sqlite3_result_text(ctx, b ? "true" : "false", -1, SQLITE_STATIC);
  sqlite3_result_subtype(ctx, JSON_SUBTYPE);
}

static void fnToBoolean(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  switch( sqlite3_value_type(argv[0]) ){
    case SQLITE_INTEGER: resultBool(ctx, sqlite3_value_int64(argv[0])!=0); return;
    case SQLITE_TEXT: {
      const char *z = (const char*)sqlite3_value_text(argv[0]);
      if( cypherIsNaN(argv[0]) ){
        sqlite3_result_error(ctx, "TypeError: toBoolean() cannot convert a float", -1);
        return;
      }
      if( isJson(argv[0]) && !isBool(argv[0]) ){
        sqlite3_result_error(ctx, "TypeError: toBoolean() cannot convert a list or map", -1);
        return;
      }
      if( sqlite3_stricmp(z, "true")==0 ) resultBool(ctx, 1);
      else if( sqlite3_stricmp(z, "false")==0 ) resultBool(ctx, 0);
      return;
    }
    case SQLITE_FLOAT:
      sqlite3_result_error(ctx, "TypeError: toBoolean() cannot convert a float", -1);
      return;
  }
}

/* toIntegerOrNull() and friends: like the conversions, but null for a
** value of a type they cannot convert, instead of an error. */
static void fnToIntegerOrNull(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( isJson(argv[0]) && !isBool(argv[0]) ) return;
  fnToInteger(ctx, argc, argv);
}
static void fnToFloatOrNull(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( sqlite3_value_type(argv[0])==SQLITE_TEXT && isJson(argv[0]) ) return;
  fnToFloat(ctx, argc, argv);
}
static void fnToBooleanOrNull(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( sqlite3_value_type(argv[0])==SQLITE_FLOAT || cypherIsNaN(argv[0]) ) return;
  if( sqlite3_value_type(argv[0])==SQLITE_TEXT && isJson(argv[0]) && !isBool(argv[0]) ) return;
  fnToBoolean(ctx, argc, argv);
}
static void fnToStringOrNull(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( sqlite3_value_type(argv[0])==SQLITE_TEXT && isJson(argv[0]) && !isBool(argv[0]) ) return;
  fnToString(ctx, argc, argv);
}

/* Fast signed 64-bit integer to ASCII without printf overhead. */
static int fmtInt64(char *buf, sqlite3_int64 v){
  char tmp[24];
  int i = 0, j = 0;
  sqlite3_uint64 u;
  if( v<0 ){
    buf[j++] = '-';
    u = 0 - (sqlite3_uint64)v;
  }else{
    u = (sqlite3_uint64)v;
  }
  do {
    tmp[i++] = (char)('0' + (u % 10));
    u /= 10;
  } while( u );
  while( i>0 ) buf[j++] = tmp[--i];
  return j;
}

typedef struct {
  sqlite3_int64 first, last, step;
  int count;
} CypherRange;

/* Shared by range() and UNWIND range(). Calculate the count before
** iterating, including when the endpoints span the entire signed domain. */
static const char *readRange(int argc, sqlite3_value **argv, CypherRange *r){
  int k;
  for(k=0; k<argc; k++){
    if( sqlite3_value_type(argv[k])!=SQLITE_INTEGER )
      return "ArgumentError: range() expects integer arguments";
  }
  r->first = sqlite3_value_int64(argv[0]);
  r->last = sqlite3_value_int64(argv[1]);
  r->step = argc==3 ? sqlite3_value_int64(argv[2]) : 1;
  r->count = 0;
  if( !r->step ) return "ArgumentError: range() step must not be 0";
  if( r->step>0 ? r->first<=r->last : r->first>=r->last ){
    sqlite3_uint64 a = (sqlite3_uint64)r->first, b = (sqlite3_uint64)r->last;
    sqlite3_uint64 step = (sqlite3_uint64)r->step;
    sqlite3_uint64 steps = r->step>0 ? (b-a)/step : (a-b)/(0-step);
    if( steps>=10000000 ) return "ArgumentError: range() is too large";
    r->count = (int)steps+1;
  }
  return 0;
}

static void fnRange(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CypherRange r;
  const char *err = readRange(argc, argv, &r);
  sqlite3_int64 a;
  sqlite3_str *s;
  int k;
  char buf[32];
  if( err ){ sqlite3_result_error(ctx, err, -1); return; }
  a = r.first;
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  sqlite3_str_appendchar(s, 1, '[');
  for(k=0; k<r.count; k++){
    int len;
    if( k ){
      a += r.step;
      buf[0] = ',';
      len = 1 + fmtInt64(buf+1, a);
    }else{
      len = fmtInt64(buf, a);
    }
    sqlite3_str_append(s, buf, len);
  }
  sqlite3_str_appendchar(s, 1, ']');
  resultJson(ctx, s);
}

/* ------------------------------------------------------------------ */
/* Eponymous virtual table: cypher_range_each(start, stop [, step])     */
/* Yields native INTEGER rows for UNWIND range(...) without JSON.       */
/* ------------------------------------------------------------------ */
typedef struct RangeCursor RangeCursor;
struct RangeCursor {
  sqlite3_vtab_cursor base;
  sqlite3_int64 cur;
  CypherRange range;
  sqlite3_int64 stride;
  int rem;
  int reverse;
};

static int rangeConnect(sqlite3 *db, void *pAux, int argc, const char *const *argv,
                        sqlite3_vtab **ppVtab, char **pzErr){
  sqlite3_vtab *v;
  int rc;
  (void)pAux; (void)argc; (void)argv; (void)pzErr;
  sqlite3_vtab_config(db, SQLITE_VTAB_INNOCUOUS);
  rc = sqlite3_declare_vtab(db, "CREATE TABLE x(value INTEGER, _a HIDDEN, _b HIDDEN, _s HIDDEN)");
  if( rc!=SQLITE_OK ) return rc;
  v = (sqlite3_vtab*)sqlite3_malloc(sizeof(*v));
  if( v==0 ) return SQLITE_NOMEM;
  memset(v, 0, sizeof(*v));
  *ppVtab = v;
  return SQLITE_OK;
}
static int rangeDisconnect(sqlite3_vtab *pVtab){
  sqlite3_free(pVtab);
  return SQLITE_OK;
}
static int rangeBestIndex(sqlite3_vtab *pVtab, sqlite3_index_info *p){
  int aCol[3] = {-1, -1, -1}, i, n = 0, mask = 0, supplied = 0;
  (void)pVtab;
  for(i=0; i<p->nConstraint; i++){
    const struct sqlite3_index_constraint *c = &p->aConstraint[i];
    int k = c->iColumn - 1;
    if( k<0 || k>=3 || c->op!=SQLITE_INDEX_CONSTRAINT_EQ ) continue;
    supplied |= 1<<k;
    if( c->usable ) aCol[k] = i;
  }
  if( aCol[0]<0 || aCol[1]<0 ) return SQLITE_CONSTRAINT;
  for(i=0; i<3; i++){
    if( aCol[i]<0 ) continue;
    p->aConstraintUsage[aCol[i]].argvIndex = ++n;
    p->aConstraintUsage[aCol[i]].omit = 1;
    mask |= 1<<i;
  }
  if( mask!=supplied ) return SQLITE_CONSTRAINT;
  if( mask==3 && p->nOrderBy==1 && p->aOrderBy[0].iColumn==0 ){
    p->orderByConsumed = 1;
    if( p->aOrderBy[0].desc ) mask |= 8;
  }
  p->idxNum = mask;
  p->estimatedCost = 10.0;
  p->estimatedRows = 100;
  return SQLITE_OK;
}
static int rangeOpen(sqlite3_vtab *pVtab, sqlite3_vtab_cursor **ppCur){
  RangeCursor *c = (RangeCursor*)sqlite3_malloc(sizeof(*c));
  (void)pVtab;
  if( c==0 ) return SQLITE_NOMEM;
  memset(c, 0, sizeof(*c));
  *ppCur = &c->base;
  return SQLITE_OK;
}
static int rangeClose(sqlite3_vtab_cursor *pCur){
  sqlite3_free(pCur);
  return SQLITE_OK;
}
static int rangeFilter(sqlite3_vtab_cursor *pCur, int idxNum, const char *idxStr,
                       int argc, sqlite3_value **argv){
  RangeCursor *c = (RangeCursor*)pCur;
  sqlite3_vtab *v = pCur->pVtab;
  const char *err = readRange(argc, argv, &c->range);
  (void)idxStr;
  if( err ){
    sqlite3_free(v->zErrMsg);
    v->zErrMsg = sqlite3_mprintf("%s", err);
    return v->zErrMsg ? SQLITE_ERROR : SQLITE_NOMEM;
  }
  c->reverse = (idxNum & 8)!=0;
  c->rem = c->range.count;
  c->cur = c->reverse ? c->range.last : c->range.first;
  c->stride = c->reverse ? -1 : c->range.step;
  return SQLITE_OK;
}
static int rangeNext(sqlite3_vtab_cursor *pCur){
  RangeCursor *c = (RangeCursor*)pCur;
  if( --c->rem>0 ) c->cur += c->stride;
  return SQLITE_OK;
}
static int rangeEof(sqlite3_vtab_cursor *pCur){
  return ((RangeCursor*)pCur)->rem <= 0;
}
static int rangeColumn(sqlite3_vtab_cursor *pCur, sqlite3_context *ctx, int i){
  RangeCursor *c = (RangeCursor*)pCur;
  switch( i ){
    case 0: sqlite3_result_int64(ctx, c->cur); break;
    case 1: sqlite3_result_int64(ctx, c->range.first); break;
    case 2: sqlite3_result_int64(ctx, c->range.last); break;
    case 3: sqlite3_result_int64(ctx, c->range.step); break;
  }
  return SQLITE_OK;
}
static int rangeRowid(sqlite3_vtab_cursor *pCur, sqlite3_int64 *pRowid){
  RangeCursor *c = (RangeCursor*)pCur;
  *pRowid = c->reverse ? c->rem : c->range.count-c->rem+1;
  return SQLITE_OK;
}
static const sqlite3_module rangeModule = {
  0, 0, rangeConnect, rangeBestIndex, rangeDisconnect, 0,
  rangeOpen, rangeClose, rangeFilter, rangeNext, rangeEof,
  rangeColumn, rangeRowid,
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
};

/* ------------------------------------------------------------------ */
/* Checks and errors                                                    */
/* ------------------------------------------------------------------ */

static void fnNonNeg(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *zWhat = argc>1 ? (const char*)sqlite3_value_text(argv[1]) : "value";
  int t = sqlite3_value_type(argv[0]);
  if( t!=SQLITE_INTEGER || sqlite3_value_int64(argv[0])<0 ){
    char *z = sqlite3_mprintf("SyntaxError: Invalid input for %s: expected a non-negative integer",
                              zWhat ? zWhat : "value");
    sqlite3_result_error(ctx, z ? z : "Invalid input", -1);
    sqlite3_free(z);
    return;
  }
  sqlite3_result_int64(ctx, sqlite3_value_int64(argv[0]));
}

static void fnRaise(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *z = argc>0 ? (const char*)sqlite3_value_text(argv[0]) : 0;
  sqlite3_result_error(ctx, z ? z : "error", -1);
  sqlite3_result_error_code(ctx, SQLITE_CONSTRAINT);
}

/* ------------------------------------------------------------------ */
/* Compatibility                                                        */
/* ------------------------------------------------------------------ */

static void fnProp(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3 *db = sqlite3_context_db_handle(ctx);
  sqlite3_stmt *pStmt = 0;
  (void)argc;
  if( sqlite3_prepare_v2(db, "SELECT json_extract(?1, ?2)", -1, &pStmt, 0)!=SQLITE_OK ){
    sqlite3_result_null(ctx);
    return;
  }
  sqlite3_bind_value(pStmt, 1, argv[0]);
  sqlite3_bind_value(pStmt, 2, argv[1]);
  if( sqlite3_step(pStmt)==SQLITE_ROW ){
    sqlite3_result_value(ctx, sqlite3_column_value(pStmt, 0));
  }
  sqlite3_finalize(pStmt);
}

/* ------------------------------------------------------------------ */
/* The openCypher 9 reference's example user-defined functions. Any SQL */
/* function with a dotted name can be called from Cypher this way.      */
/* ------------------------------------------------------------------ */

/* org.opencypher.function.example.join(list [, delimiter = ',']) */
static void fnExampleJoin(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3 *db = sqlite3_context_db_handle(ctx);
  sqlite3_stmt *pStmt = 0;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( sqlite3_prepare_v2(db,
        "SELECT group_concat(CAST(value AS TEXT), ?2) FROM json_each(?1)", -1, &pStmt, 0)!=SQLITE_OK ){
    sqlite3_result_error(ctx, sqlite3_errmsg(db), -1);
    return;
  }
  sqlite3_bind_value(pStmt, 1, argv[0]);
  if( argc>1 ) sqlite3_bind_value(pStmt, 2, argv[1]);
  else sqlite3_bind_text(pStmt, 2, ",", 1, SQLITE_STATIC);
  if( sqlite3_step(pStmt)==SQLITE_ROW ){
    sqlite3_result_value(ctx, sqlite3_column_value(pStmt, 0));
  }else{
    sqlite3_result_error(ctx, "TypeError: join() expects a list", -1);
  }
  sqlite3_finalize(pStmt);
}

/* org.opencypher.function.example.longestString(string): an aggregate */
typedef struct LongestCtx LongestCtx;
struct LongestCtx { char *z; int n; };
static void longestStep(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  LongestCtx *p = (LongestCtx*)sqlite3_aggregate_context(ctx, sizeof(LongestCtx));
  const char *z;
  int n;
  (void)argc;
  if( p==0 || sqlite3_value_type(argv[0])!=SQLITE_TEXT ) return;
  z = (const char*)sqlite3_value_text(argv[0]);
  n = sqlite3_value_bytes(argv[0]);
  if( p->z && n<=p->n ) return;
  sqlite3_free(p->z);
  p->z = sqlite3_mprintf("%.*s", n, z);
  p->n = p->z ? n : 0;
}
static void longestFinal(sqlite3_context *ctx){
  LongestCtx *p = (LongestCtx*)sqlite3_aggregate_context(ctx, 0);
  if( p==0 || p->z==0 ) return;
  sqlite3_result_text(ctx, p->z, p->n, sqlite3_free);
  p->z = 0;
}

/* ------------------------------------------------------------------ */
/* User-defined procedures: the cypher_procedure virtual table module    */
/* ------------------------------------------------------------------ */
/*
**   CREATE VIRTUAL TABLE "my.proc" USING cypher_procedure(
**     '(name :: STRING?, id :: INTEGER?) :: (city :: STRING?, code :: INTEGER?)',
**     'SELECT city, code FROM cities WHERE name = :name AND id = :id');
**
** defines a procedure for CALL my.proc(...): its SELECT, with the
** parameters :name and :id (or ?1, ?2) bound to the arguments, gives the
** output rows. The signature may start with the procedure's name, and ends
** with :: VOID or :: () for a procedure without outputs.
**
** The outputs are the table's columns and the inputs are HIDDEN columns,
** so the table is a table-valued function: "my.proc"('Stefan', 1). Each
** column's declared type is its Cypher type, which the translator reads
** with pragma_table_xinfo() to check arguments and to read outputs.
*/
#define PROC_MAX_IN 32

typedef struct ProcVtab ProcVtab;
struct ProcVtab {
  sqlite3_vtab base;
  sqlite3 *db;
  char *zBody;        /* the SELECT */
  int nOut, nIn;
  char **azIn;        /* input names, for binding :name */
};

typedef struct ProcCursor ProcCursor;
struct ProcCursor {
  sqlite3_vtab_cursor base;
  sqlite3_stmt *pStmt;
  sqlite3_value *apIn[PROC_MAX_IN];
  int bEof;
  sqlite3_int64 iRow;
};

/* A module argument as written, without its quotes: 'it''s' -> it's */
static char *procDequote(const char *z){
  int n = (int)strlen(z), i, j;
  char *zOut, q;
  while( n>0 && isspace((unsigned char)z[0]) ){ z++; n--; }
  while( n>0 && isspace((unsigned char)z[n-1]) ) n--;
  zOut = sqlite3_malloc(n+1);
  if( zOut==0 ) return 0;
  q = n>=2 ? z[0] : 0;
  if( (q=='\'' || q=='"') && z[n-1]==q ){
    for(i=1, j=0; i<n-1; i++){
      zOut[j++] = z[i];
      if( z[i]==q && z[i+1]==q ) i++;
    }
    zOut[j] = 0;
  }else{
    memcpy(zOut, z, n);
    zOut[n] = 0;
  }
  return zOut;
}

/*
** Parse "name :: TYPE, name :: TYPE = default, ..." from z[0..n) and append
** "name" 'TYPE'[ HIDDEN], to pCols. Returns the number of entries, or -1.
*/
static int procParams(const char *z, int n, int bHidden, sqlite3_str *pCols,
                      char **azName, int nMax, char **pzErr){
  int i = 0, nItem = 0;
  while( i<n ){
    int s, e, ts, te, depth = 0;
    while( i<n && (isspace((unsigned char)z[i]) || z[i]==',') ) i++;
    if( i>=n ) break;
    if( z[i]=='`' ){
      s = ++i;
      while( i<n && z[i]!='`' ) i++;
      e = i;
      if( i<n ) i++;
    }else{
      s = i;
      while( i<n && (isalnum((unsigned char)z[i]) || z[i]=='_') ) i++;
      e = i;
    }
    while( i<n && isspace((unsigned char)z[i]) ) i++;
    if( e==s || i+1>=n || z[i]!=':' || z[i+1]!=':' ){
      *pzErr = sqlite3_mprintf("expected name :: TYPE in a procedure signature");
      return -1;
    }
    i += 2;
    while( i<n && isspace((unsigned char)z[i]) ) i++;
    ts = i;
    while( i<n && !(depth==0 && (z[i]==',' || z[i]=='=')) ){
      if( z[i]=='<' || z[i]=='(' ) depth++;
      if( z[i]=='>' || z[i]==')' ) depth--;
      i++;
    }
    te = i;
    while( te>ts && isspace((unsigned char)z[te-1]) ) te--;
    if( i<n && z[i]=='=' ){          /* a default: not used, skip it */
      while( i<n && z[i]!=',' ) i++;
    }
    if( nItem>=nMax ){
      *pzErr = sqlite3_mprintf("a procedure may have at most %d inputs", nMax);
      return -1;
    }
    {
      char *zN = sqlite3_mprintf("%.*s", e-s, z+s);
      char *zT = sqlite3_mprintf("%.*s", te-ts, z+ts);
      if( zN==0 || zT==0 ){
        sqlite3_free(zN);
        sqlite3_free(zT);
        *pzErr = sqlite3_mprintf("out of memory");
        return -1;
      }
      /* HIDDEN before the type: SQLite dequotes a whole declared type, so
      ** 'INTEGER?' HIDDEN would lose the HIDDEN */
      sqlite3_str_appendf(pCols, "%s\"%w\" %s'%q'", sqlite3_str_length(pCols)>0 ? ", " : "",
                          zN, bHidden ? "HIDDEN " : "", zT);
      if( azName ) azName[nItem] = zN; else sqlite3_free(zN);
      sqlite3_free(zT);
    }
    nItem++;
  }
  return nItem;
}

static int procConnect(sqlite3 *db, void *pAux, int argc, const char *const *argv,
                       sqlite3_vtab **ppVtab, char **pzErr){
  ProcVtab *v = 0;
  char *zSig = 0, *zSql = 0;
  const char *p, *pInEnd, *pOut;
  sqlite3_str *pOutCols = 0, *pInCols = 0;
  sqlite3_stmt *pStmt = 0;
  int rc = SQLITE_OK, nIn, nOut;
  (void)pAux;
  if( argc!=5 ){
    *pzErr = sqlite3_mprintf("cypher_procedure(signature, select): expected 2 arguments");
    return SQLITE_ERROR;
  }
  v = (ProcVtab*)sqlite3_malloc(sizeof(*v));
  if( v==0 ) return SQLITE_NOMEM;
  memset(v, 0, sizeof(*v));
  v->db = db;
  v->azIn = (char**)sqlite3_malloc(sizeof(char*)*PROC_MAX_IN);
  zSig = procDequote(argv[3]);
  v->zBody = procDequote(argv[4]);
  if( v->azIn==0 || zSig==0 || v->zBody==0 ){ rc = SQLITE_NOMEM; goto proc_fail; }
  memset(v->azIn, 0, sizeof(char*)*PROC_MAX_IN);

  /* [name] ( inputs ) :: ( outputs ) | :: VOID */
  p = strchr(zSig, '(');
  pInEnd = p ? strchr(p, ')') : 0;
  pOut = pInEnd ? strstr(pInEnd, "::") : 0;
  if( p==0 || pInEnd==0 || pOut==0 ){
    *pzErr = sqlite3_mprintf("expected a signature like (in :: INTEGER?) :: (out :: STRING?)");
    rc = SQLITE_ERROR;
    goto proc_fail;
  }
  pOutCols = sqlite3_str_new(db);
  pInCols = sqlite3_str_new(db);
  nIn = procParams(p+1, (int)(pInEnd-p-1), 1, pInCols, v->azIn, PROC_MAX_IN, pzErr);
  pOut += 2;
  while( isspace((unsigned char)*pOut) ) pOut++;
  if( sqlite3_strnicmp(pOut, "VOID", 4)==0 ){
    nOut = 0;
  }else if( *pOut=='(' && strrchr(pOut, ')') ){
    nOut = procParams(pOut+1, (int)(strrchr(pOut, ')')-pOut-1), 0, pOutCols, 0, 1000, pzErr);
  }else{
    *pzErr = sqlite3_mprintf("expected :: (outputs) or :: VOID in the signature");
    nOut = -1;
  }
  if( nIn<0 || nOut<0 ){ rc = SQLITE_ERROR; goto proc_fail; }
  v->nIn = nIn;
  v->nOut = nOut;

  /* The SELECT must compile, with as many columns as there are outputs. */
  if( sqlite3_prepare_v2(db, v->zBody, -1, &pStmt, 0)!=SQLITE_OK ){
    *pzErr = sqlite3_mprintf("procedure body: %s", sqlite3_errmsg(db));
    rc = SQLITE_ERROR;
    goto proc_fail;
  }
  if( nOut>0 && sqlite3_column_count(pStmt)<nOut ){
    *pzErr = sqlite3_mprintf("the procedure body returns %d columns for %d outputs",
                             sqlite3_column_count(pStmt), nOut);
    rc = SQLITE_ERROR;
    goto proc_fail;
  }

  zSql = sqlite3_mprintf("CREATE TABLE x(%s%s%s%s)",
      sqlite3_str_value(pOutCols) ? sqlite3_str_value(pOutCols) : "",
      sqlite3_str_length(pOutCols) && sqlite3_str_length(pInCols) ? ", " : "",
      sqlite3_str_value(pInCols) ? sqlite3_str_value(pInCols) : "",
      nIn+nOut==0 ? "\"_\" HIDDEN" : "");
  if( zSql==0 ){ rc = SQLITE_NOMEM; goto proc_fail; }
  rc = sqlite3_declare_vtab(db, zSql);
  if( rc!=SQLITE_OK ){
    *pzErr = sqlite3_mprintf("procedure signature: %s", sqlite3_errmsg(db));
    goto proc_fail;
  }
  /* Not from triggers or views: the body runs with the caller's rights. */
  sqlite3_vtab_config(db, SQLITE_VTAB_DIRECTONLY);
  sqlite3_finalize(pStmt);
  sqlite3_free(zSql);
  sqlite3_free(zSig);
  sqlite3_free(sqlite3_str_finish(pOutCols));
  sqlite3_free(sqlite3_str_finish(pInCols));
  *ppVtab = &v->base;
  return SQLITE_OK;

proc_fail:
  sqlite3_finalize(pStmt);
  sqlite3_free(zSql);
  sqlite3_free(zSig);
  if( pOutCols ) sqlite3_free(sqlite3_str_finish(pOutCols));
  if( pInCols ) sqlite3_free(sqlite3_str_finish(pInCols));
  if( v ){
    int i;
    for(i=0; v->azIn && i<PROC_MAX_IN; i++) sqlite3_free(v->azIn[i]);
    sqlite3_free(v->azIn);
    sqlite3_free(v->zBody);
    sqlite3_free(v);
  }
  return rc;
}

static int procDisconnect(sqlite3_vtab *pVtab){
  ProcVtab *v = (ProcVtab*)pVtab;
  int i;
  for(i=0; i<PROC_MAX_IN; i++) sqlite3_free(v->azIn[i]);
  sqlite3_free(v->azIn);
  sqlite3_free(v->zBody);
  sqlite3_free(v);
  return SQLITE_OK;
}

/* Every input given as an argument is an equality constraint on its
** hidden column; an input that is not given is NULL. */
static int procBestIndex(sqlite3_vtab *pVtab, sqlite3_index_info *p){
  ProcVtab *v = (ProcVtab*)pVtab;
  int aCons[PROC_MAX_IN], i, k, n = 0, mask = 0;
  for(k=0; k<v->nIn; k++) aCons[k] = -1;
  for(i=0; i<p->nConstraint; i++){
    const struct sqlite3_index_constraint *c = &p->aConstraint[i];
    k = c->iColumn - v->nOut;
    if( k<0 || k>=v->nIn || c->op!=SQLITE_INDEX_CONSTRAINT_EQ ) continue;
    if( !c->usable ) return SQLITE_CONSTRAINT;
    aCons[k] = i;
  }
  for(k=0; k<v->nIn; k++){
    if( aCons[k]<0 ) continue;
    p->aConstraintUsage[aCons[k]].argvIndex = ++n;
    p->aConstraintUsage[aCons[k]].omit = 1;
    mask |= 1<<k;
  }
  p->idxNum = mask;
  p->estimatedCost = 1000.0;
  p->estimatedRows = 100;
  return SQLITE_OK;
}

static int procOpen(sqlite3_vtab *pVtab, sqlite3_vtab_cursor **ppCur){
  ProcCursor *c = (ProcCursor*)sqlite3_malloc(sizeof(*c));
  (void)pVtab;
  if( c==0 ) return SQLITE_NOMEM;
  memset(c, 0, sizeof(*c));
  *ppCur = &c->base;
  return SQLITE_OK;
}

static void procClearInputs(ProcCursor *c){
  int k;
  for(k=0; k<PROC_MAX_IN; k++){
    sqlite3_value_free(c->apIn[k]);
    c->apIn[k] = 0;
  }
}

static int procClose(sqlite3_vtab_cursor *pCur){
  ProcCursor *c = (ProcCursor*)pCur;
  sqlite3_finalize(c->pStmt);
  procClearInputs(c);
  sqlite3_free(c);
  return SQLITE_OK;
}

static int procNext(sqlite3_vtab_cursor *pCur){
  ProcCursor *c = (ProcCursor*)pCur;
  int rc = sqlite3_step(c->pStmt);
  c->iRow++;
  if( rc==SQLITE_ROW ) return SQLITE_OK;
  c->bEof = 1;
  if( rc==SQLITE_DONE ) return SQLITE_OK;
  {
    ProcVtab *v = (ProcVtab*)pCur->pVtab;
    sqlite3_free(v->base.zErrMsg);
    v->base.zErrMsg = sqlite3_mprintf("%s", sqlite3_errmsg(v->db));
  }
  return rc;
}

static int procFilter(sqlite3_vtab_cursor *pCur, int idxNum, const char *idxStr,
                      int argc, sqlite3_value **argv){
  ProcCursor *c = (ProcCursor*)pCur;
  ProcVtab *v = (ProcVtab*)pCur->pVtab;
  int k, j = 0, nParam;
  (void)idxStr;
  procClearInputs(c);
  for(k=0; k<v->nIn; k++){
    if( (idxNum & (1<<k)) && j<argc ) c->apIn[k] = sqlite3_value_dup(argv[j++]);
  }
  if( c->pStmt ){
    sqlite3_reset(c->pStmt);
    sqlite3_clear_bindings(c->pStmt);
  }else if( sqlite3_prepare_v2(v->db, v->zBody, -1, &c->pStmt, 0)!=SQLITE_OK ){
    sqlite3_free(v->base.zErrMsg);
    v->base.zErrMsg = sqlite3_mprintf("procedure body: %s", sqlite3_errmsg(v->db));
    return SQLITE_ERROR;
  }
  /* :name, $name or @name binds the input of that name; ?N binds input N */
  nParam = sqlite3_bind_parameter_count(c->pStmt);
  for(j=1; j<=nParam; j++){
    const char *zP = sqlite3_bind_parameter_name(c->pStmt, j);
    int iIn = -1;
    if( zP==0 || zP[0]=='?' ){
      iIn = (zP && zP[1] ? atoi(zP+1) : j) - 1;
    }else{
      for(k=0; k<v->nIn; k++){
        if( sqlite3_stricmp(zP+1, v->azIn[k])==0 ){ iIn = k; break; }
      }
    }
    if( iIn>=0 && iIn<v->nIn && c->apIn[iIn] ){
      sqlite3_bind_value(c->pStmt, j, c->apIn[iIn]);
    }
  }
  c->bEof = 0;
  c->iRow = 0;
  return procNext(pCur);
}

static int procEof(sqlite3_vtab_cursor *pCur){
  return ((ProcCursor*)pCur)->bEof;
}

static int procColumn(sqlite3_vtab_cursor *pCur, sqlite3_context *ctx, int i){
  ProcCursor *c = (ProcCursor*)pCur;
  ProcVtab *v = (ProcVtab*)pCur->pVtab;
  if( i<v->nOut ){
    if( i<sqlite3_column_count(c->pStmt) ){
      sqlite3_result_value(ctx, sqlite3_column_value(c->pStmt, i));
    }
  }else if( i-v->nOut<v->nIn && c->apIn[i-v->nOut] ){
    sqlite3_result_value(ctx, c->apIn[i-v->nOut]);
  }
  return SQLITE_OK;
}

static int procRowid(sqlite3_vtab_cursor *pCur, sqlite3_int64 *pRowid){
  *pRowid = ((ProcCursor*)pCur)->iRow;
  return SQLITE_OK;
}

static const sqlite3_module procModule = {
  0,               /* iVersion */
  procConnect,     /* xCreate */
  procConnect,     /* xConnect */
  procBestIndex,
  procDisconnect,  /* xDisconnect */
  procDisconnect,  /* xDestroy */
  procOpen,
  procClose,
  procFilter,
  procNext,
  procEof,
  procColumn,
  procRowid,
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
};

/* cypherlite_version(): the version of Cypherlite, e.g. "0.1.0". */
static void fnVersion(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc; (void)argv;
  sqlite3_result_text(ctx, CYPHERLITE_VERSION, -1, SQLITE_STATIC);
}

/* cypher_sql(TEXT): the SQL that Cypherlite compiles the Cypher TEXT to. */
static void fnSql(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *z = (const char*)sqlite3_value_text(argv[0]);
  char *zSql = 0, *zErr = 0;
  int rc;
  (void)argc;
  if( z==0 ) return;
  rc = sqlite3CypherTranslate(sqlite3_context_db_handle(ctx), z, &zSql, &zErr);
  if( rc!=SQLITE_OK ){
    sqlite3_result_error(ctx, zErr ? zErr : "cannot translate", -1);
  }else{
    /* Do not reveal the connection's cypher_exec() token. */
    CypherConn *pConn = cypherConnGet(sqlite3_context_db_handle(ctx));
    char *zTok = pConn && zSql ? strstr(zSql, pConn->zExecToken) : 0;
    while( zTok ){
      memset(zTok, 'x', 32);
      zTok = strstr(zTok+32, pConn->zExecToken);
    }
    sqlite3_result_text(ctx, zSql, -1, SQLITE_TRANSIENT);
  }
  sqlite3_free(zSql);
  sqlite3_free(zErr);
}

/*
** cypher_check(TEXT): NULL if Cypherlite accepts the Cypher TEXT (it
** translates, and SQLite can prepare the SQL it translates to), otherwise
** the error message. The statement is not run.
**
** cypher_check(TEXT, 'parse') only checks the syntax: it does not look for
** undefined variables, unknown functions and other semantic errors.
*/
static void fnCheck(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3 *db = sqlite3_context_db_handle(ctx);
  const char *z = (const char*)sqlite3_value_text(argv[0]);
  char *zSql = 0, *zErr = 0;
  int rc;
  if( z==0 ) return;
  if( argc>1 ){
    const char *zMode = (const char*)sqlite3_value_text(argv[1]);
    if( zMode==0 || sqlite3_stricmp(zMode, "parse")!=0 ){
      sqlite3_result_error(ctx, "ArgumentError: cypher_check() mode must be 'parse'", -1);
      return;
    }
    if( sqlite3CypherParseOnly(db, z, &zErr)!=SQLITE_OK ){
      sqlite3_result_text(ctx, zErr ? zErr : "cannot parse", -1, SQLITE_TRANSIENT);
    }
    sqlite3_free(zErr);
    return;
  }
  rc = sqlite3CypherTranslate(db, z, &zSql, &zErr);
  if( rc!=SQLITE_OK ){
    sqlite3_result_text(ctx, zErr ? zErr : "cannot translate", -1, SQLITE_TRANSIENT);
  }else if( zSql ){
    const char *zTail = zSql;
    while( zTail && *zTail ){
      sqlite3_stmt *pStmt = 0;
      const char *zNext = 0;
      if( sqlite3_prepare_v2(db, zTail, -1, &pStmt, &zNext)!=SQLITE_OK ){
        sqlite3_result_text(ctx, sqlite3_errmsg(db), -1, SQLITE_TRANSIENT);
        break;
      }
      sqlite3_finalize(pStmt);
      if( zNext==zTail ) break;
      zTail = zNext;
    }
  }
  sqlite3_free(zSql);
  sqlite3_free(zErr);
}

static void fnPassthrough(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  sqlite3_result_value(ctx, argv[0]);
}

/* ------------------------------------------------------------------ */
/* cypher_exec                                                          */
/* ------------------------------------------------------------------ */

/* Bind the parameters of pStmt by name from names/values. */
static void bindParams(sqlite3_stmt *pStmt, const char *zNames, int nVal, sqlite3_value **aVal){
  int i, n = sqlite3_bind_parameter_count(pStmt);
  for(i=1; i<=n; i++){
    const char *zName = sqlite3_bind_parameter_name(pStmt, i);
    const char *z = zNames;
    int k = 0;
    if( zName==0 || z==0 ) continue;
    while( *z && k<nVal ){
      const char *zEnd = strchr(z, ' ');
      int len = zEnd ? (int)(zEnd - z) : (int)strlen(z);
      if( (int)strlen(zName)==len && strncmp(zName, z, len)==0 ){
        sqlite3_bind_value(pStmt, i, aVal[k]);
        break;
      }
      k++;
      if( zEnd==0 ) break;
      z = zEnd + 1;
    }
  }
}

/*
** cypher_exec(TOKEN, SCRIPT [, FINAL [, NAMES, PARAM...]])
**
** Runs SCRIPT, the SQL statements that the translator generated for one
** Cypher write, then FINAL, if not NULL, a query that returns one value
** (the rows of the RETURN clause as a JSON array), which becomes the
** result. NAMES lists the Cypher parameters ("$a $b") whose values follow,
** so that the statements of the script can use them.
**
** Only the translator can call it: TOKEN must equal this connection's
** random exec token, and SQLITE_DIRECTONLY keeps it out of triggers and
** views.
**
** The translator calls it from an INSERT statement, so the script runs
** while that statement is executing. If any statement in the script fails,
** the error aborts the INSERT, and SQLite rolls back everything done since
** the INSERT started, including the script's earlier statements. (A
** SAVEPOINT cannot be used here: SQLite does not allow one to be opened
** while a write statement is running.)
*/
static void execScript(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3 *db = sqlite3_context_db_handle(ctx);
  CypherConn *pConn = cypherConnGet(db);
  const char *zToken = argc>0 ? (const char*)sqlite3_value_text(argv[0]) : 0;
  const char *zSql = argc>1 ? (const char*)sqlite3_value_text(argv[1]) : 0;
  const char *zFinal = argc>2 ? (const char*)sqlite3_value_text(argv[2]) : 0;
  const char *zNames = argc>3 ? (const char*)sqlite3_value_text(argv[3]) : 0;
  int nVal = argc>4 ? argc-4 : 0;
  sqlite3_value **aVal = argv+4;
  int rc = SQLITE_OK;

  if( pConn==0 || zToken==0 || strcmp(zToken, pConn->zExecToken)!=0 ){
    sqlite3_result_error(ctx, "cypher_exec() is internal to Cypherlite", -1);
    return;
  }
  while( zSql && zSql[0] && rc==SQLITE_OK ){
    sqlite3_stmt *pStmt = 0;
    const char *zTail = 0;
    rc = sqlite3_prepare_v2(db, zSql, -1, &pStmt, &zTail);
    if( rc!=SQLITE_OK ) break;
    if( pStmt ){
      bindParams(pStmt, zNames, nVal, aVal);
      while( (rc = sqlite3_step(pStmt))==SQLITE_ROW ){}
      if( rc==SQLITE_DONE ) rc = SQLITE_OK;
      if( rc!=SQLITE_OK ){
        /* keep the statement's message; a broken uniqueness constraint is
        ** a ConstraintVerificationFailed error in Cypher's terms */
        int bUnique = sqlite3_extended_errcode(db)==SQLITE_CONSTRAINT_UNIQUE;
        char *zErr = sqlite3_mprintf("%s%s", bUnique ? "ConstraintVerificationFailed: " : "",
                                     sqlite3_errmsg(db));
        sqlite3_finalize(pStmt);
        sqlite3_result_error(ctx, zErr ? zErr : sqlite3_errstr(rc), -1);
        sqlite3_result_error_code(ctx, rc);
        sqlite3_free(zErr);
        return;
      }
      sqlite3_finalize(pStmt);
    }
    zSql = zTail;
  }
  if( rc==SQLITE_OK && zFinal ){
    sqlite3_stmt *pStmt = 0;
    rc = sqlite3_prepare_v2(db, zFinal, -1, &pStmt, 0);
    if( rc==SQLITE_OK ){
      bindParams(pStmt, zNames, nVal, aVal);
      rc = sqlite3_step(pStmt);
      if( rc==SQLITE_ROW ){
        sqlite3_result_value(ctx, sqlite3_column_value(pStmt, 0));
        rc = SQLITE_OK;
      }else if( rc==SQLITE_DONE ){
        rc = SQLITE_OK;
      }
    }
    if( rc!=SQLITE_OK ){
      char *zErr = sqlite3_mprintf("%s", sqlite3_errmsg(db));
      sqlite3_finalize(pStmt);
      sqlite3_result_error(ctx, zErr ? zErr : sqlite3_errstr(rc), -1);
      sqlite3_result_error_code(ctx, rc);
      sqlite3_free(zErr);
      return;
    }
    sqlite3_finalize(pStmt);
    return;
  }
  if( rc!=SQLITE_OK ){
    sqlite3_result_error(ctx, sqlite3_errmsg(db), -1);
    sqlite3_result_error_code(ctx, rc);
    return;
  }
  sqlite3_result_int(ctx, 0);
}

/* cypher_exec(token, script, final, names, params...): runs the script that
** a query which writes compiles to (see cypher_translate.c). Its statements
** share the outer statement's clock, so that datetime() and timestamp()
** give one value for the whole Cypher statement. */
static void fnExec(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CypherConn *pConn = cypherConnGet(sqlite3_context_db_handle(ctx));
  sqlite3_int64 iSaved;
  if( pConn==0 ){
    sqlite3_result_error(ctx, "cypher_exec() is internal to Cypherlite", -1);
    return;
  }
  iSaved = pConn->iExecTime;
  if( iSaved==0 ) pConn->iExecTime = cypherClockMillis(ctx, 0);
  execScript(ctx, argc, argv);
  pConn->iExecTime = iSaved;
}

/* ------------------------------------------------------------------ */
/* Registration                                                         */
/* ------------------------------------------------------------------ */

int cypherFuncsRegister(sqlite3 *db){
  static const struct {
    const char *zName;
    int nArg;
    int flags;
    void (*x)(sqlite3_context*, int, sqlite3_value**);
  } aFunc[] = {
#define DET (SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS)
#define SUB (SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE)
    { "cypher_exec",         -1, SQLITE_UTF8|SQLITE_DIRECTONLY|SUB, fnExec },
    { "cypher_node",          3, DET|SQLITE_RESULT_SUBTYPE, fnNode },
    { "cypher_rel",           5, DET|SUB, fnRel },
    { "cypher_add",           2, DET|SUB, fnAdd },
    { "cypher_starts_with",   2, DET|SQLITE_SUBTYPE, fnStartsWith },
    { "cypher_ends_with",     2, DET|SQLITE_SUBTYPE, fnEndsWith },
    { "cypher_contains",      2, DET|SQLITE_SUBTYPE, fnContains },
    { "cypher_list",          1, DET|SUB, fnList },
    { "cypher_jarray",       -1, DET|SUB, fnJArray },
    { "cypher_listelem",      1, DET|SUB, fnListElem },
    { "cypher_jobject",      -1, DET|SUB, fnJObject },
    { "cypher_size",          1, DET|SQLITE_SUBTYPE, fnSize },
    { "cypher_right",         2, DET, fnRight },
    { "cypher_split",         2, DET|SQLITE_RESULT_SUBTYPE, fnSplit },
    { "cypher_reverse",       1, DET|SUB, fnReverse },
    { "cypher_tostring",      1, DET|SQLITE_SUBTYPE, fnToString },
    { "cypher_tointeger",     1, DET|SQLITE_SUBTYPE, fnToInteger },
    { "cypher_tofloat",       1, DET|SUB, fnToFloat },
    { "cypher_toboolean",     1, DET|SUB, fnToBoolean },
    { "cypher_tointegerornull", 1, DET|SQLITE_SUBTYPE, fnToIntegerOrNull },
    { "cypher_tofloatornull",   1, DET|SUB, fnToFloatOrNull },
    { "cypher_tobooleanornull", 1, DET|SUB, fnToBooleanOrNull },
    { "cypher_tostringornull",  1, DET|SQLITE_SUBTYPE, fnToStringOrNull },
    { "cypher_range",         2, DET|SQLITE_RESULT_SUBTYPE, fnRange },
    { "cypher_range",         3, DET|SQLITE_RESULT_SUBTYPE, fnRange },
    { "cypher_nonneg",        2, DET, fnNonNeg },
    { "cypher_raise",         1, SQLITE_UTF8|SQLITE_INNOCUOUS, fnRaise },
    { "cypherlite_version",   0, DET, fnVersion },
    { "cypher_sql",           1, SQLITE_UTF8|SQLITE_DIRECTONLY, fnSql },
    { "cypher_check",         1, SQLITE_UTF8|SQLITE_DIRECTONLY, fnCheck },
    { "cypher_check",         2, SQLITE_UTF8|SQLITE_DIRECTONLY, fnCheck },
    { "cypher_prop",          2, DET, fnProp },
    { "cypher_labels",        1, DET, fnPassthrough },
    { "cypher_type",          1, DET, fnPassthrough },
    { "cypher_id",            1, DET, fnPassthrough },
    { "org.opencypher.function.example.join", 1, DET, fnExampleJoin },
    { "org.opencypher.function.example.join", 2, DET, fnExampleJoin },
#undef DET
#undef SUB
  };
  int i, rc;
  for(i=0; i<(int)(sizeof(aFunc)/sizeof(aFunc[0])); i++){
    rc = sqlite3_create_function(db, aFunc[i].zName, aFunc[i].nArg, aFunc[i].flags,
                                 0, aFunc[i].x, 0, 0);
    if( rc!=SQLITE_OK ) return rc;
  }
  rc = sqlite3_create_function(db, "org.opencypher.function.example.longestString", 1,
                               SQLITE_UTF8|SQLITE_INNOCUOUS, 0, 0, longestStep, longestFinal);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_function(db, "cypher_collect", 1,
                               SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE,
                               0, 0, collectStep, collectFinal);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_module(db, "cypher_procedure", &procModule, 0);
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_module(db, "cypher_range_each", &rangeModule, 0);
  if( rc!=SQLITE_OK ) return rc;
  rc = cypherValuesRegister(db);
  if( rc!=SQLITE_OK ) return rc;
  rc = cypherTemporalRegister(db);
  if( rc!=SQLITE_OK ) return rc;
  rc = cypherCsvRegister(db);
  if( rc!=SQLITE_OK ) return rc;
  /* regexp(), used for =~. */
  return cypherliteRegexpInit(db, 0, 0);
}
