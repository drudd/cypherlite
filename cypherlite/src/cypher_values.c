/*
** Cypherlite: Cypher values inside SQL.
**
** SQLite has no boolean, list or map type, so translated SQL represents
** Cypher values like this:
**
**   null      SQL NULL
**   integer   SQL INTEGER          float   SQL REAL
**   string    SQL TEXT
**   boolean   SQL TEXT 'true' or 'false' with the JSON subtype, so that it
**             prints as true/false and is stored as a JSON boolean
**   list, map, node, relationship, path
**             SQL TEXT holding JSON, with the JSON subtype
**
** SQLite drops subtypes at a table or subquery boundary. cypher_pack() and
** cypher_unpack() carry typed values between clauses. Graph properties
** remain JSON and are read with cypher_get() to preserve booleans.
**
** Functions (all deterministic):
**   cypher_get(json, key)     property `key` of a JSON object
**   cypher_value(json)        the value that a JSON text holds
**   cypher_elem(type, value)  an element read with json_each(), as a value
**   cypher_getv(x, key)       x.key for a map, node or relationship value
**   cypher_has_label(xs, s)   membership in a JSON array of node labels
**   cypher_labels_of(x), cypher_type_of(x)   typed graph accessors
**   cypher_match_labels(x)    labels or relationship type for a label predicate
**   cypher_index(x, i)        x[i] for a list (integer i) or map (string i)
**   cypher_bool(x)            SQL truth value -> Cypher boolean
**   cypher_truthy(x)          Cypher value -> SQL truth value (for WHERE)
**   cypher_eq(a, b)           Cypher a = b  (1, 0 or NULL)
**   cypher_eqkey(x)           a lookup key, equal whenever cypher_eq() is 1
**   cypher_cmp(a, b)          -1, 0, 1, or NULL if a and b are not comparable
**   cypher_isnum(x), cypher_isstr(x)   1, 0, or NULL for NULL
**   cypher_in(x, list)        Cypher x IN list
**   cypher_typerank(x)        rank of x's type in Cypher's ORDER BY order
**   cypher_sub/mul/div/mod(a, b), cypher_neg(a)   arithmetic with errors
**   cypher_propvalue(x)       x, or a TypeError for a list that holds maps
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <limits.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>

#define JSON_SUBTYPE 74

double cypherQuietNaN(void){
  return nan("");
}

int cypherIsNaN(sqlite3_value *v){
  return sqlite3_value_type(v)==SQLITE_TEXT
      && sqlite3_value_subtype(v)==CYPHER_NAN_SUBTYPE;
}

void cypherResultNaN(sqlite3_context *ctx){
  sqlite3_result_text(ctx, "NaN", 3, SQLITE_STATIC);
  sqlite3_result_subtype(ctx, CYPHER_NAN_SUBTYPE);
}

void cypherResultDouble(sqlite3_context *ctx, double r){
  if( r!=r ) cypherResultNaN(ctx);
  else sqlite3_result_double(ctx, r);
}

static double argDouble(sqlite3_value *v){
  return cypherIsNaN(v) ? cypherQuietNaN() : sqlite3_value_double(v);
}

/* ------------------------------------------------------------------ */
/* JSON scanning                                                        */
/* ------------------------------------------------------------------ */

static const char *jWs(const char *z, const char *zEnd){
  while( z<zEnd && (*z==' ' || *z=='\t' || *z=='\n' || *z=='\r') ) z++;
  return z;
}

/* Lookup table for fast jSkip scanning of arrays/objects:
** 0 = plain byte, 1 = '"', 2 = '[' or '{', 3 = ']' or '}' */
static const unsigned char aJSkipCls[256] = {
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
  0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,2,0,3,0,0,
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,2,0,3,0,0,
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
  0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
};

/* Return the end of the JSON value starting at z, or 0 if malformed.
** Iterative implementation to avoid recursion overhead on nested JSON. */
static const char *jSkip(const char *z, const char *zEnd){
  int depth = 0;
  z = jWs(z, zEnd);
  if( z>=zEnd ) return 0;
  switch( *z ){
    case '"':
      for(z++; z<zEnd; z++){
        if( *z=='\\' ){ z++; continue; }
        if( *z=='"' ) return z+1;
      }
      return 0;
    case '[': case '{':
      depth = 1;
      for(z++; z<zEnd; z++){
        unsigned char cls = aJSkipCls[(unsigned char)*z];
        if( cls==0 ) continue;
        if( cls==1 ){
          for(z++; z<zEnd; z++){
            if( *z=='\\' ){ z++; continue; }
            if( *z=='"' ) break;
          }
          if( z>=zEnd ) return 0;
        }else if( cls==2 ){
          depth++;
        }else{
          if( --depth==0 ) return z+1;
        }
      }
      return 0;
    default:
      while( z<zEnd ){
        unsigned char c = (unsigned char)*z;
        if( c==',' || c==']' || c=='}' || c<=' ' || c==':' ) break;
        z++;
      }
      return z;
  }
}

/* Append a JSON string's decoded bytes. In a sort key, encode an embedded
** NUL as 00 ff to distinguish it from the 00 00 end marker. */
static void jAppendString(sqlite3_str *s, const char *z, int n, int sortKey){
  int i;
  if( n>=2 && memchr(z+1, '\\', n-2)==0 ){
    sqlite3_str_append(s, z+1, n-2);
    return;
  }
  for(i=1; i<n-1; i++){
    char c = z[i];
    if( c!='\\' ){ sqlite3_str_appendchar(s, 1, c); continue; }
    c = z[++i];
    switch( c ){
      case 'n': sqlite3_str_appendchar(s, 1, '\n'); break;
      case 't': sqlite3_str_appendchar(s, 1, '\t'); break;
      case 'r': sqlite3_str_appendchar(s, 1, '\r'); break;
      case 'b': sqlite3_str_appendchar(s, 1, '\b'); break;
      case 'f': sqlite3_str_appendchar(s, 1, '\f'); break;
      case 'u': {
        unsigned v = 0;
        int k;
        for(k=0; k<4 && i+1<n-1; k++){
          char h = z[++i];
          v = v*16 + (h>='0'&&h<='9' ? h-'0' : h>='a'&&h<='f' ? h-'a'+10 : h>='A'&&h<='F' ? h-'A'+10 : 0);
        }
        if( v>=0xd800 && v<0xdc00 && i+6<n-1 && z[i+1]=='\\' && z[i+2]=='u' ){
          unsigned lo = 0;
          for(k=0; k<4; k++){
            char h = z[i+3+k];
            lo = lo*16 + (h>='0'&&h<='9' ? h-'0' : h>='a'&&h<='f' ? h-'a'+10 : h>='A'&&h<='F' ? h-'A'+10 : 0);
          }
          v = 0x10000 + ((v-0xd800)<<10) + (lo-0xdc00);
          i += 6;
        }
        if( v<0x80 ){
          sqlite3_str_appendchar(s, 1, (char)v);
          if( sortKey && v==0 ) sqlite3_str_append(s, "\xff", 1);
        }else if( v<0x800 ){
          sqlite3_str_appendchar(s, 1, (char)(0xc0|(v>>6)));
          sqlite3_str_appendchar(s, 1, (char)(0x80|(v&0x3f)));
        }else if( v<0x10000 ){
          sqlite3_str_appendchar(s, 1, (char)(0xe0|(v>>12)));
          sqlite3_str_appendchar(s, 1, (char)(0x80|((v>>6)&0x3f)));
          sqlite3_str_appendchar(s, 1, (char)(0x80|(v&0x3f)));
        }else{
          sqlite3_str_appendchar(s, 1, (char)(0xf0|(v>>18)));
          sqlite3_str_appendchar(s, 1, (char)(0x80|((v>>12)&0x3f)));
          sqlite3_str_appendchar(s, 1, (char)(0x80|((v>>6)&0x3f)));
          sqlite3_str_appendchar(s, 1, (char)(0x80|(v&0x3f)));
        }
        break;
      }
      default: sqlite3_str_appendchar(s, 1, c); break;
    }
  }
}

static void jDecodeString(sqlite3_str *s, const char *z, int n){
  jAppendString(s, z, n, 0);
}

/* Does the JSON string literal z[0..n) equal the plain string zKey? */
static int jKeyIs(const char *z, int n, const char *zKey, int nKey){
  if( memchr(z, '\\', n)==0 ){
    return n-2==nKey && memcmp(z+1, zKey, nKey)==0;
  }else{
    sqlite3_str *s = sqlite3_str_new(0);
    int eq;
    char *zDec;
    jDecodeString(s, z, n);
    eq = sqlite3_str_length(s)==nKey;
    zDec = sqlite3_str_finish(s);
    eq = eq && zDec && memcmp(zDec, zKey, nKey)==0;
    sqlite3_free(zDec);
    return eq;
  }
}

/* Find member zKey of the JSON object z..zEnd. Returns 1 and sets
** *pzVal and *pnVal to the member's value, or 0. */
static int jObjectGet(const char *z, const char *zEnd, const char *zKey, int nKey,
                      const char **pzVal, int *pnVal){
  z = jWs(z, zEnd);
  if( z>=zEnd || *z!='{' ) return 0;
  z = jWs(z+1, zEnd);
  while( z<zEnd && *z=='"' ){
    const char *zK = z, *zV, *zVEnd;
    int bEsc = 0, bMatch;
    for(z++; z<zEnd; z++){
      if( *z=='\\' ){ bEsc = 1; z++; continue; }
      if( *z=='"' ){ z++; break; }
    }
    if( z>zEnd || z[-1]!='"' ) return 0;
    {
      int nK = (int)(z - zK);
      bMatch = bEsc ? jKeyIs(zK, nK, zKey, nKey)
                    : (nK-2==nKey && memcmp(zK+1, zKey, nKey)==0);
      z = jWs(z, zEnd);
      if( z>=zEnd || *z!=':' ) return 0;
      zV = jWs(z+1, zEnd);
      zVEnd = jSkip(zV, zEnd);
      if( zVEnd==0 ) return 0;
      if( bMatch ){
        *pzVal = zV;
        *pnVal = (int)(zVEnd - zV);
        return 1;
      }
    }
    z = jWs(zVEnd, zEnd);
    if( z<zEnd && *z==',' ) z = jWs(z+1, zEnd);
  }
  return 0;
}

/* Advance from the first byte of an element to the next one or the closing ].
** Return 1 for an element, 0 at the end, or -1 for an invalid delimiter. */
static int jArrayNext(const char **pz, const char *zEnd, const char **pzElem, int *pn){
  const char *z = *pz, *zNext;
  if( z>=zEnd ) return -1;
  if( *z==']' ) return 0;
  zNext = jSkip(z, zEnd);
  if( zNext==0 || zNext==z ) return -1;
  *pzElem = z;
  *pn = (int)(zNext-z);
  zNext = jWs(zNext, zEnd);
  if( zNext>=zEnd ) return -1;
  if( *zNext==',' ) zNext = jWs(zNext+1, zEnd);
  else if( *zNext!=']' ) return -1;
  *pz = zNext;
  return 1;
}

/* Call x(pArg, zElem, nElem) for each element of the JSON array z. Returns
** the number of elements, or -1 if z is not an array. */
static int jArrayEach(const char *z, const char *zEnd,
                      int (*x)(void*, const char*, int), void *pArg){
  int n = 0, rc, nElem;
  const char *zElem;
  z = jWs(z, zEnd);
  if( z>=zEnd || *z!='[' ) return -1;
  z = jWs(z+1, zEnd);
  while( (rc=jArrayNext(&z, zEnd, &zElem, &nElem))>0 ){
    if( x && x(pArg, zElem, nElem) ) return n;
    n++;
  }
  return rc<0 ? -1 : n;
}

/* ------------------------------------------------------------------ */
/* Values                                                               */
/* ------------------------------------------------------------------ */

/* Kinds of Cypher values, in ORDER BY order. */
#define K_NULL   0
#define K_MAP    1
#define K_NODE   2
#define K_REL    3
#define K_LIST   4
#define K_PATH   5
#define K_TEMPORAL 6
#define K_STRING 7
#define K_BOOL   8
#define K_NUM    9

typedef struct CVal CVal;
struct CVal {
  int k;               /* K_* */
  int bInt;            /* K_NUM: integer */
  sqlite3_int64 i;
  double r;
  const char *z;       /* K_STRING (decoded if bOwn), K_BOOL, JSON kinds: text */
  int n;
  int bJsonStr;        /* K_STRING: z..n is a JSON string literal, still quoted */
  sqlite3_value *pVal; /* K_TEMPORAL from SQL: the value (z..n is its text) */
  int iDepth;          /* nesting inside the value being compared, sorted or typed */
};

/* The functions below recurse once per level of a nested list or map. A
** value is stored as JSON text, which may be nested arbitrarily deep if it
** was written with SQL, so they do not look inside a list or map nested
** more than this many levels down (SQLite's JSON_MAX_DEPTH): = and < give
** null, as for incomparable values, ORDER BY, min() and max() treat such
** lists as equal, valueType() calls them LIST<ANY> and IS :: LIST<...>
** does not match them. */
#ifndef CYPHER_JSON_MAX_DEPTH
# define CYPHER_JSON_MAX_DEPTH 1000
#endif

/* Is v a list or map nested too deeply to look inside? */
static int cvTooDeep(CVal *v){
  return v->iDepth>=CYPHER_JSON_MAX_DEPTH && (v->k==K_LIST || v->k==K_MAP || v->k==K_PATH);
}

/* True iff the JSON object z[0..n) is Cypherlite's NaN sentinel {"_nan":1}. */
static int jsonIsNaN(const char *z, int n){
  const char *p, *zEnd, *zVal;
  int nVal;
  if( n==10 && memcmp(z, "{\"_nan\":1}", 10)==0 ) return 1;
  if( n<10 || z[0]!='{' ) return 0;
  zEnd = z + n;
  p = jWs(z+1, zEnd);
  if( p>=zEnd || *p!='"' ) return 0;
  if( !jObjectGet(z, zEnd, "_nan", 4, &zVal, &nVal) || nVal!=1 || zVal[0]!='1' ) return 0;
  /* Must be the only key so a user map {_nan: 1, other: 2} stays a MAP. */
  p = jSkip(p, zEnd);
  if( p==0 ) return 0;
  p = jWs(p, zEnd);
  if( p>=zEnd || *p!=':' ) return 0;
  p = jSkip(jWs(p+1, zEnd), zEnd);
  if( p==0 ) return 0;
  p = jWs(p, zEnd);
  return p<zEnd && *p=='}';
}

/* Is the JSON object z[0..n) a temporal, {"_temporal":"text"}? Then set
** *pz, *pn to the text, without its quotes. Like the NaN sentinel it must
** be the only key, so a map {_temporal: 'x', other: 2} stays a map; the
** text of a temporal has no characters that JSON escapes. */
int cypherJsonIsTemporal(const char *z, int n, const char **pz, int *pn){
  const char *zEnd = z + n, *p, *q;
  while( z<zEnd && (*z==' '||*z=='\n'||*z=='\t'||*z=='\r') ) z++;
  if( zEnd-z<16 || *z!='{' ) return 0;
  p = jWs(z+1, zEnd);
  if( zEnd-p<14 || memcmp(p, "\"_temporal\"", 11)!=0 ) return 0;
  p = jWs(p+11, zEnd);
  if( p>=zEnd || *p!=':' ) return 0;
  p = jWs(p+1, zEnd);
  if( p>=zEnd || *p!='"' ) return 0;
  for(q=p+1; q<zEnd && *q!='"'; q++){
    if( *q=='\\' ) return 0;
  }
  if( q>=zEnd || q==p+1 ) return 0;
  if( pz ){ *pz = p+1; *pn = (int)(q-(p+1)); }
  q = jWs(q+1, zEnd);
  return q<zEnd && *q=='}' && jWs(q+1, zEnd)==zEnd;
}

static int jsonObjectKind(const char *z, int n){
  const char *v; int nv;
  if( jObjectGet(z, z+n, "_id", 3, &v, &nv) ){
    if( jObjectGet(z, z+n, "_labels", 7, &v, &nv) ) return K_NODE;
    if( jObjectGet(z, z+n, "_type", 5, &v, &nv) ) return K_REL;
  }
  if( jObjectGet(z, z+n, "_nodes", 6, &v, &nv) && jObjectGet(z, z+n, "_rels", 5, &v, &nv) ){
    return K_PATH;
  }
  return K_MAP;
}

/* CVal for the JSON value z[0..n). */
static void cvFromJson(CVal *p, const char *z, int n){
  memset(p, 0, sizeof(*p));
  while( n>0 && (z[0]==' '||z[0]=='\n'||z[0]=='\t'||z[0]=='\r') ){ z++; n--; }
  p->z = z; p->n = n;
  if( n==0 ){ p->k = K_NULL; return; }
  switch( z[0] ){
    case 'n': p->k = K_NULL; return;
    case 't': case 'f': p->k = K_BOOL; return;
    case '"': p->k = K_STRING; p->bJsonStr = 1; return;
    case '[': p->k = K_LIST; return;
    case '{':
      if( jsonIsNaN(z, n) ){
        p->k = K_NUM; p->bInt = 0; p->r = cypherQuietNaN();
        return;
      }
      if( cypherJsonIsTemporal(z, n, &p->z, &p->n) ){
        p->k = K_TEMPORAL;   /* z..n is the text; no pVal */
        return;
      }
      p->k = jsonObjectKind(z, n);
      return;
    default:
      p->k = K_NUM;
      p->bInt = cypherJsonNumber(z, n, &p->i, &p->r);
  }
}

/* CVal for an SQL value. */
static void cvFromValue(CVal *p, sqlite3_value *v){
  memset(p, 0, sizeof(*p));
  switch( sqlite3_value_type(v) ){
    case SQLITE_NULL: p->k = K_NULL; return;
    case SQLITE_INTEGER:
      p->k = K_NUM; p->bInt = 1; p->i = sqlite3_value_int64(v); p->r = (double)p->i; return;
    case SQLITE_FLOAT:
      p->k = K_NUM; p->r = sqlite3_value_double(v); return;
    default: {
      const char *z = (const char*)sqlite3_value_text(v);
      int n = sqlite3_value_bytes(v);
      p->z = z; p->n = n;
      if( sqlite3_value_subtype(v)==JSON_SUBTYPE ){
        cvFromJson(p, z, n);
        return;
      }
      if( cypherIsNaN(v) ){
        p->k = K_NUM; p->bInt = 0; p->r = cypherQuietNaN();
        return;
      }
      if( cypherIsTemporal(v) ){
        p->k = K_TEMPORAL;
        p->pVal = v;
        return;
      }
      p->k = K_STRING;
    }
  }
}

static int cvEq(CVal *a, CVal *b);

/* A single pass over two lists. A definite mismatch decides equality even
** after an unknown element. For ordering, the first nonzero comparison
** (including an incomparable pair) decides the result. */
static int listCompare(CVal *a, CVal *b, int (*xCmp)(CVal*, CVal*)){
  const char *endA = a->z+a->n, *endB = b->z+b->n;
  const char *pa = jWs(a->z+1, endA), *pb = jWs(b->z+1, endB);
  int equality = xCmp==cvEq, equal = 1;
  /* Fast path: skip a shared prefix of plain integer elements (digits, '-', ',')
  ** in one tight scan without per-element jArrayNext/jSkip dispatch. An integer
  ** token is never null or NaN and always compares equal to itself. */
  if( pa<endA && pb<endB && *pa==*pb && ((*pa>='0' && *pa<='9') || *pa=='-') ){
    const char *da = pa, *db = pb;
    const char *lastA = 0, *lastB = 0;
    int prevDigit = 0;
    while( da<endA && db<endB && *da==*db ){
      unsigned char ch = (unsigned char)*da;
      if( ch>='0' && ch<='9' ){
        prevDigit = 1;
      }else if( ch==',' ){
        if( !prevDigit ) break;
        lastA = da; lastB = db;
        prevDigit = 0;
      }else if( ch=='-' ){
        if( prevDigit ) break;
      }else{
        break;
      }
      da++; db++;
    }
    if( lastA ){
      pa = jWs(lastA+1, endA);
      pb = jWs(lastB+1, endB);
    }
  }
  for(;;){
    const char *za, *zb;
    int na, nb, c;
    int hasA = jArrayNext(&pa, endA, &za, &na);
    int hasB = jArrayNext(&pb, endB, &zb, &nb);
    CVal va, vb;
    if( hasA<0 || hasB<0 ) return equality ? 0 : -2;
    if( hasA!=hasB ) return equality ? 0 : hasA-hasB;
    if( !hasA ) return equality ? equal : 0;
    /* Identical JSON scalars compare equal without converting them.
    ** Lists and maps can contain null, so they still need a deep comparison. */
    if( na==nb && (*za=='"' || *za=='-' || (*za>='0' && *za<='9')
                    || *za=='t' || *za=='f') && memcmp(za, zb, na)==0 ) continue;
    cvFromJson(&va, za, na);
    cvFromJson(&vb, zb, nb);
    va.iDepth = a->iDepth+1;
    vb.iDepth = b->iDepth+1;
    c = xCmp(&va, &vb);
    if( equality ){
      if( c==0 ) return 0;
      if( c<0 ) equal = -1;
    }else if( c!=0 ){
      return c;
    }
  }
}

static int pathPartEq(CVal *a, CVal *b, const char *key, int nKey){
  CVal va, vb;
  const char *za, *zb;
  int na, nb;
  if( !jObjectGet(a->z, a->z+a->n, key, nKey, &za, &na)
   || !jObjectGet(b->z, b->z+b->n, key, nKey, &zb, &nb) ) return 0;
  cvFromJson(&va, za, na);
  cvFromJson(&vb, zb, nb);
  va.iDepth = a->iDepth+1;
  vb.iDepth = b->iDepth+1;
  return va.k==K_LIST && vb.k==K_LIST ? listCompare(&va, &vb, cvEq) : 0;
}

/* Compare two string CVals by their decoded text. */
static int cvStrCmp(CVal *a, CVal *b){
  sqlite3_str *sa = 0, *sb = 0;
  const char *za = a->z, *zb = b->z;
  int na = a->n, nb = b->n, c;
  char *fa = 0, *fb = 0;
  if( a->bJsonStr ){
    if( a->n>=2 && memchr(a->z+1, '\\', a->n-2)==0 ){
      za = a->z+1; na = a->n-2;
    }else{
      sa = sqlite3_str_new(0); jDecodeString(sa, a->z, a->n);
      na = sqlite3_str_length(sa); za = fa = sqlite3_str_finish(sa);
    }
  }
  if( b->bJsonStr ){
    if( b->n>=2 && memchr(b->z+1, '\\', b->n-2)==0 ){
      zb = b->z+1; nb = b->n-2;
    }else{
      sb = sqlite3_str_new(0); jDecodeString(sb, b->z, b->n);
      nb = sqlite3_str_length(sb); zb = fb = sqlite3_str_finish(sb);
    }
  }
  if( za==0 ) za = "";
  if( zb==0 ) zb = "";
  c = memcmp(za, zb, na<nb ? na : nb);
  if( c==0 ) c = na<nb ? -1 : na>nb ? 1 : 0;
  sqlite3_free(fa);
  sqlite3_free(fb);
  return c<0 ? -1 : c>0 ? 1 : 0;
}

static int cvNumCmp(CVal *a, CVal *b){
  if( a->bInt && b->bInt ) return a->i<b->i ? -1 : a->i>b->i ? 1 : 0;
  if( a->bInt ) return cypherIntFloatCompare(a->i, b->r);
  if( b->bInt ) return -cypherIntFloatCompare(b->i, a->r);
  return a->r<b->r ? -1 : a->r>b->r ? 1 : 0;
}

/* Cypher equality: 1, 0 or -1 for null. */
static int cvEq(CVal *a, CVal *b){
  if( a->k==K_NULL || b->k==K_NULL ) return -1;
  if( a->k!=b->k ) return 0;
  if( cvTooDeep(a) ) return -1;
  switch( a->k ){
    case K_TEMPORAL:
      return cypherTemporalCmpText(a->z, a->n, b->z, b->n, 1)==0;
    case K_NUM:
      if( (!a->bInt && a->r!=a->r) || (!b->bInt && b->r!=b->r) ) return 0;
      return cvNumCmp(a, b)==0;
    case K_BOOL: return a->z[0]==b->z[0];
    case K_STRING: return cvStrCmp(a, b)==0;
    case K_NODE: case K_REL: {
      const char *za, *zb; int na, nb;
      if( jObjectGet(a->z, a->z+a->n, "_id", 3, &za, &na)
       && jObjectGet(b->z, b->z+b->n, "_id", 3, &zb, &nb) ){
        return na==nb && memcmp(za, zb, na)==0;
      }
      return 0;
    }
    case K_LIST: return listCompare(a, b, cvEq);
    case K_PATH: {
      int nodes = pathPartEq(a, b, "_nodes", 6);
      int rels;
      if( nodes==0 ) return 0;
      rels = pathPartEq(a, b, "_rels", 5);
      return rels==1 ? nodes : rels;
    }
    case K_MAP: {
      /* same keys, equal values */
      int r = 1, nA = 0, nB = 0;
      const char *z = jWs(a->z+1, a->z+a->n), *zEnd = a->z+a->n;
      while( z<zEnd && *z=='"' ){
        const char *zK = z, *zV, *zVEnd, *zOther; int nOther;
        z = jSkip(z, zEnd);
        if( z==0 ) return 0;
        {
          int nK = (int)(z - zK);
          sqlite3_str *s = sqlite3_str_new(0);
          char *zKey; int nKey;
          z = jWs(z, zEnd);
          zV = jWs(z+1, zEnd);
          zVEnd = jSkip(zV, zEnd);
          if( zVEnd==0 ){ sqlite3_str_free(s); return 0; }
          jDecodeString(s, zK, nK);
          nKey = sqlite3_str_length(s);
          zKey = sqlite3_str_finish(s);
          nA++;
          if( !jObjectGet(b->z, b->z+b->n, zKey ? zKey : "", nKey, &zOther, &nOther) ){
            sqlite3_free(zKey);
            return 0;
          }
          sqlite3_free(zKey);
          {
            CVal va, vb;
            int e;
            cvFromJson(&va, zV, (int)(zVEnd-zV));
            cvFromJson(&vb, zOther, nOther);
            va.iDepth = a->iDepth+1;
            vb.iDepth = b->iDepth+1;
            e = cvEq(&va, &vb);
            if( e==0 ) return 0;
            if( e<0 ) r = -1;
          }
        }
        z = jWs(zVEnd, zEnd);
        if( z<zEnd && *z==',' ) z = jWs(z+1, zEnd);
      }
      /* count b's keys */
      z = jWs(b->z+1, b->z+b->n); zEnd = b->z+b->n;
      while( z<zEnd && *z=='"' ){
        z = jSkip(z, zEnd); if( z==0 ) return 0;
        z = jWs(z, zEnd); z = jSkip(jWs(z+1, zEnd), zEnd); if( z==0 ) return 0;
        nB++;
        z = jWs(z, zEnd);
        if( z<zEnd && *z==',' ) z = jWs(z+1, zEnd);
      }
      return nA==nB ? r : 0;
    }
  }
  return 0;
}

/* Ordering comparison: -1, 0, 1, -3 for NaN vs number (all <,<=,>,>= false),
** or -2 if not comparable (null). */
static int cvCmp(CVal *a, CVal *b){
  if( a->k==K_NULL || b->k==K_NULL ) return -2;
  if( a->k!=b->k ) return -2;
  if( cvTooDeep(a) ) return -2;
  switch( a->k ){
    case K_TEMPORAL:
      return cypherTemporalCmpText(a->z, a->n, b->z, b->n, 0);
    case K_NUM:
      if( (!a->bInt && a->r!=a->r) || (!b->bInt && b->r!=b->r) ) return -3;  /* NaN */
      return cvNumCmp(a, b);
    case K_STRING: return cvStrCmp(a, b);
    case K_BOOL: return a->z[0]==b->z[0] ? 0 : a->z[0]=='f' ? -1 : 1;
    case K_LIST: return listCompare(a, b, cvCmp);
  }
  return -2;
}

/* A temporal kept in JSON, {"_temporal":"text"}, as a temporal value. */
static int resultTemporal(sqlite3_context *ctx, const char *z, int n){
  const char *zt; int nt;
  if( !cypherJsonIsTemporal(z, n, &zt, &nt) ) return 0;
  sqlite3_result_text(ctx, zt, nt, SQLITE_TRANSIENT);
  sqlite3_result_subtype(ctx, CYPHER_TEMPORAL_SUBTYPE);
  return 1;
}

/* Set the result of ctx to the JSON value z[0..n). */
static void resultFromJson(sqlite3_context *ctx, const char *z, int n){
  CVal v;
  while( n>0 && (z[0]==' '||z[0]=='\n'||z[0]=='\t'||z[0]=='\r') ){ z++; n--; }
  if( n>0 && z[0]=='{' && jsonIsNaN(z, n) ){
    cypherResultNaN(ctx);
    return;
  }
  if( n>0 && z[0]=='{' && resultTemporal(ctx, z, n) ) return;
  if( n>0 && (z[0]=='[' || z[0]=='{') ){
    sqlite3_result_text(ctx, z, n, SQLITE_TRANSIENT);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  cvFromJson(&v, z, n);
  switch( v.k ){
    case K_NULL: sqlite3_result_null(ctx); return;
    case K_NUM:
      if( v.bInt ) sqlite3_result_int64(ctx, v.i); else sqlite3_result_double(ctx, v.r);
      return;
    case K_BOOL:
      sqlite3_result_text(ctx, v.z[0]=='t' ? "true" : "false", -1, SQLITE_STATIC);
      sqlite3_result_subtype(ctx, JSON_SUBTYPE);
      return;
    case K_STRING: {
      if( v.n>=2 && memchr(v.z+1, '\\', v.n-2)==0 ){
        sqlite3_result_text(ctx, v.z+1, v.n-2, SQLITE_TRANSIENT);
        return;
      }
      sqlite3_str *s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
      int len;
      char *zOut;
      jDecodeString(s, v.z, v.n);
      len = sqlite3_str_length(s);
      zOut = sqlite3_str_finish(s);
      if( zOut==0 && len>0 ){ sqlite3_result_error_nomem(ctx); return; }
      sqlite3_result_text(ctx, zOut ? zOut : "", len, zOut ? sqlite3_free : SQLITE_STATIC);
      return;
    }
    default:
      sqlite3_result_text(ctx, v.z, v.n, SQLITE_TRANSIENT);
      sqlite3_result_subtype(ctx, JSON_SUBTYPE);
  }
}

static void resultBool(sqlite3_context *ctx, int b){
  sqlite3_result_text(ctx, b ? "true" : "false", -1, SQLITE_STATIC);
  sqlite3_result_subtype(ctx, JSON_SUBTYPE);
}

static void typeError(sqlite3_context *ctx, const char *zMsg){
  char *z = sqlite3_mprintf("TypeError: %s", zMsg);
  sqlite3_result_error(ctx, z ? z : zMsg, -1);
  sqlite3_free(z);
}

static const char *kindName(int k){
  static const char *const az[] = {"null","map","node","relationship","list","path",
                                   "temporal value","string","boolean","number"};
  return k>=0 && k<=K_NUM ? az[k] : "value";
}

/* ------------------------------------------------------------------ */
/* SQL functions                                                        */
/* ------------------------------------------------------------------ */

enum EntityField { NODE_LABELS, REL_TYPE, MATCH_LABELS };

static void entityField(sqlite3_context *ctx, sqlite3_value *value, enum EntityField field){
  CVal v;
  const char *z;
  int n;
  cvFromValue(&v, value);
  if( v.k==K_NULL ) return;
  if( v.k==K_NODE && field!=REL_TYPE ){
    if( jObjectGet(v.z, v.z+v.n, "_labels", 7, &z, &n) ) resultFromJson(ctx, z, n);
    return;
  }
  if( v.k==K_REL && field!=NODE_LABELS ){
    if( jObjectGet(v.z, v.z+v.n, "_type", 5, &z, &n) ){
      if( field==MATCH_LABELS ){
        /* The relationship type is already a quoted JSON string. */
        char *list = sqlite3_mprintf("[%.*s]", n, z);
        if( !list ){ sqlite3_result_error_nomem(ctx); return; }
        sqlite3_result_text(ctx, list, -1, sqlite3_free);
        sqlite3_result_subtype(ctx, JSON_SUBTYPE);
      }else{
        resultFromJson(ctx, z, n);
      }
    }
    return;
  }
  typeError(ctx, field==NODE_LABELS ? "labels() expects a node" :
                 field==REL_TYPE ? "type() expects a relationship" :
                 "a label predicate expects a node or relationship");
}

static void fnNodeLabels(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  entityField(ctx, argv[0], NODE_LABELS);
}

static void fnRelType(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  entityField(ctx, argv[0], REL_TYPE);
}

static void fnMatchLabels(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  entityField(ctx, argv[0], MATCH_LABELS);
}

static void fnHasLabel(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *p = (const char*)sqlite3_value_text(argv[0]);
  const char *label = (const char*)sqlite3_value_text(argv[1]);
  const char *end, *z;
  int n, nLabel = sqlite3_value_bytes(argv[1]);
  (void)argc;
  if( !p || !label ) return;
  end = p+sqlite3_value_bytes(argv[0]);
  p = jWs(p, end);
  if( p<end && *p=='[' ){
    p = jWs(p+1, end);
    while( jArrayNext(&p, end, &z, &n)>0 ){
      if( *z=='"' && jKeyIs(z, n, label, nLabel) ){
        sqlite3_result_int(ctx, 1);
        return;
      }
    }
  }
  sqlite3_result_int(ctx, 0);
}

static void resultOut(sqlite3_context *ctx, const char *z, int n);

static void fnGet(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *z = (const char*)sqlite3_value_text(argv[0]);
  const char *zKey = (const char*)sqlite3_value_text(argv[1]);
  const char *zV; int nV;
  (void)argc;
  if( z==0 || zKey==0 ) return;
  if( jObjectGet(z, z+sqlite3_value_bytes(argv[0]), zKey, sqlite3_value_bytes(argv[1]), &zV, &nV) ){
    if( argc==3 && nV>0 && (zV[0]=='[' || zV[0]=='{') && !jsonIsNaN(zV, nV) ){
      resultOut(ctx, zV, nV);   /* cypher_get(p, k, 1): a query's result */
      return;
    }
    resultFromJson(ctx, zV, nV);
  }
}

static void fnValue(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  if( sqlite3_value_type(argv[0])!=SQLITE_TEXT ){
    sqlite3_result_value(ctx, argv[0]);
  }else{
    const char *z = (const char*)sqlite3_value_text(argv[0]);
    if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
    resultFromJson(ctx, z, sqlite3_value_bytes(argv[0]));
  }
}

/* Scratch columns carry native numbers and nulls, or JSON for compound
** values and booleans. Prefix strings and temporals with distinct bytes
** that cannot start a JSON value, and encode NaN as 'N'. */
static void fnPack(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_value *v = argv[0];
  const char *z;
  char *out;
  int n;
  (void)argc;
  if( cypherIsNaN(v) ){
    sqlite3_result_text(ctx, "N", 1, SQLITE_STATIC);
    return;
  }
  if( sqlite3_value_type(v)!=SQLITE_TEXT || sqlite3_value_subtype(v)==JSON_SUBTYPE ){
    sqlite3_result_value(ctx, v);
    return;
  }
  z = (const char*)sqlite3_value_text(v);
  if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
  n = sqlite3_value_bytes(v);
  out = (char*)sqlite3_malloc64((sqlite3_uint64)n+2);
  if( out==0 ){ sqlite3_result_error_nomem(ctx); return; }
  out[0] = cypherIsTemporal(v) ? 'T' : 'S';
  memcpy(out+1, z, n);
  out[n+1] = 0;
  sqlite3_result_text64(ctx, out, (sqlite3_uint64)n+1, sqlite3_free, SQLITE_UTF8);
}

static void fnUnpack(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  if( sqlite3_value_type(argv[0])==SQLITE_TEXT ){
    const char *z = (const char*)sqlite3_value_text(argv[0]);
    int n = sqlite3_value_bytes(argv[0]);
    if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
    if( n==1 && z[0]=='N' ){
      cypherResultNaN(ctx);
      return;
    }
    if( n>0 && (z[0]=='[' || z[0]=='{') ){
      sqlite3_result_value(ctx, argv[0]);
      sqlite3_result_subtype(ctx, JSON_SUBTYPE);
      return;
    }
    if( n>0 && (z[0]=='S' || z[0]=='T') ){
      sqlite3_result_text(ctx, z+1, n-1, SQLITE_TRANSIENT);
      if( z[0]=='T' ) sqlite3_result_subtype(ctx, CYPHER_TEMPORAL_SUBTYPE);
      return;
    }
    if( n==4 && memcmp(z, "true", 4)==0 ){ resultBool(ctx, 1); return; }
    if( n==5 && memcmp(z, "false", 5)==0 ){ resultBool(ctx, 0); return; }
  }
  fnValue(ctx, argc, argv);
}

/* Encode NaN as JSON sentinel {"_nan":1} for json_array/json_object/json_group_array,
** passing every other value and its subtype through unchanged. */
/* If v is a NaN, a float or a temporal, set the result to JSON that keeps
** it exactly, with the JSON subtype, so that SQLite's JSON functions copy
** it as it is: on their own they write a NaN as null, a float with 15
** significant digits and a temporal as a plain string. Returns 1 if so. */
static int resultJsonExact(sqlite3_context *ctx, sqlite3_value *v){
  if( cypherIsNaN(v) ){
    sqlite3_result_text(ctx, "{\"_nan\":1}", 10, SQLITE_STATIC);
  }else if( sqlite3_value_type(v)==SQLITE_FLOAT ){
    char buf[48];
    int n = cypherJsonReal(sqlite3_value_double(v), buf, (int)sizeof(buf));
    sqlite3_result_text(ctx, buf, n, SQLITE_TRANSIENT);
  }else if( cypherIsTemporal(v) ){
    char *z = sqlite3_mprintf("{\"_temporal\":\"%s\"}", (const char*)sqlite3_value_text(v));
    if( z==0 ){ sqlite3_result_error_nomem(ctx); return 1; }
    sqlite3_result_text(ctx, z, -1, sqlite3_free);
  }else{
    return 0;
  }
  sqlite3_result_subtype(ctx, JSON_SUBTYPE);
  return 1;
}

static void fnJval(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  unsigned int sub;
  (void)argc;
  if( resultJsonExact(ctx, argv[0]) ) return;
  sqlite3_result_value(ctx, argv[0]);
  sub = sqlite3_value_subtype(argv[0]);
  if( sub ) sqlite3_result_subtype(ctx, sub);
}

static int jValidValue(const char *z, const char *zEnd, int depth);

/* A list or map holds a temporal as {"_temporal":"text"}; a query's result
** shows it as the string "text", as it always has, so the shell, the
** bindings and SQL that reads a result see no tags. If the JSON z[0..n)
** holds a temporal, return a copy (from sqlite3_malloc) with each one
** written as its string, and its length in *pn; else return 0. String
** literals are copied as they are. */
char *cypherJsonOut(const char *z, int n, int *pn){
  const char *zEnd = z + n, *p = jWs(z, zEnd), *zt;
  sqlite3_str *s;
  int nt;
  if( p>=zEnd || (*p!='[' && *p!='{') ) return 0;
  {
    /* the tag is rare: look for it before copying anything */
    const char *q = p;
    for(;;){
      q = memchr(q, '"', (size_t)(zEnd-q));
      if( q==0 || zEnd-q<11 ) return 0;
      if( memcmp(q, "\"_temporal\"", 11)==0 ) break;
      q++;
    }
  }
  s = sqlite3_str_new(0);
  while( p<zEnd ){
    const char *q;
    if( *p=='"' ){
      q = jSkip(p, zEnd);
      if( q==0 ) q = zEnd;
      sqlite3_str_append(s, p, (int)(q-p));
      p = q;
    }else if( *p=='{' && (q = jSkip(p, zEnd))!=0
           && cypherJsonIsTemporal(p, (int)(q-p), &zt, &nt) ){
      sqlite3_str_appendchar(s, 1, '"');
      sqlite3_str_append(s, zt, nt);
      sqlite3_str_appendchar(s, 1, '"');
      p = q;
    }else{
      sqlite3_str_appendchar(s, 1, *p);
      p++;
    }
  }
  *pn = sqlite3_str_length(s);
  return sqlite3_str_finish(s);
}

/* The result of ctx is the JSON z[0..n) as a query returns it. */
static void resultOut(sqlite3_context *ctx, const char *z, int n){
  const char *zt; int nt;
  char *zOut;
  if( cypherJsonIsTemporal(z, n, &zt, &nt) ){
    sqlite3_result_text(ctx, zt, nt, SQLITE_TRANSIENT);
    return;
  }
  zOut = cypherJsonOut(z, n, &nt);
  if( zOut ){
    sqlite3_result_text(ctx, zOut, nt, sqlite3_free);
  }else{
    sqlite3_result_text(ctx, z, n, SQLITE_TRANSIENT);
  }
  sqlite3_result_subtype(ctx, JSON_SUBTYPE);
}

/* cypher_out(x): x as a query returns it (see cypherJsonOut()). Values
** other than lists and maps pass through unchanged. */
static void fnOut(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_value *v = argv[0];
  const char *z, *p;
  int n;
  (void)argc;
  if( sqlite3_value_type(v)==SQLITE_TEXT ){
    z = (const char*)sqlite3_value_text(v);
    n = sqlite3_value_bytes(v);
    if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
    p = jWs(z, z+n);
    if( p<z+n && (*p=='[' || *p=='{')
     && (sqlite3_value_subtype(v)==JSON_SUBTYPE || jValidValue(p, z+n, 0)) ){
      resultOut(ctx, p, (int)(z+n-p));
      return;
    }
  }
  sqlite3_result_value(ctx, v);
  if( sqlite3_value_subtype(v) ) sqlite3_result_subtype(ctx, sqlite3_value_subtype(v));
}

/* cypher_elem(type, value): a json_each() element as a Cypher value.
** cypher_jelem() is the same but leaves a NaN as {"_nan":1}, for an element
** that goes straight into another JSON list. */
static void elemResult(sqlite3_context *ctx, sqlite3_value **argv, int bJson){
  const char *zType = (const char*)sqlite3_value_text(argv[0]);
  if( zType && strcmp(zType,"true")==0 ){ resultBool(ctx, 1); return; }
  if( zType && strcmp(zType,"false")==0 ){ resultBool(ctx, 0); return; }
  if( !bJson && zType && strcmp(zType,"object")==0 && sqlite3_value_type(argv[1])==SQLITE_TEXT ){
    const char *z = (const char*)sqlite3_value_text(argv[1]);
    int n = sqlite3_value_bytes(argv[1]);
    if( z && jsonIsNaN(z, n) ){
      cypherResultNaN(ctx);
      return;
    }
    if( z && resultTemporal(ctx, z, n) ) return;
  }
  sqlite3_result_value(ctx, argv[1]);
  if( zType && (strcmp(zType,"array")==0 || strcmp(zType,"object")==0) ){
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
  }
}
static void fnElem(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  elemResult(ctx, argv, 0);
}
static void fnJElem(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  elemResult(ctx, argv, 1);
}

static void fnGetv(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  const char *zKey = (const char*)sqlite3_value_text(argv[1]);
  const char *zV; int nV;
  const char *z;
  int n;
  (void)argc;
  cvFromValue(&v, argv[0]);
  if( v.k==K_NULL || zKey==0 ) return;
  if( v.k==K_STRING && v.n>0 && v.z[0]=='{' ){
    /* a map that lost its subtype on the way */
    cvFromJson(&v, v.z, v.n);
  }
  z = v.z; n = v.n;
  if( (v.k==K_STRING || v.k==K_TEMPORAL)
   && cypherTemporalComponent(ctx, argv[0], zKey) ){
    return;   /* d.year and friends */
  }
  if( v.k==K_NODE || v.k==K_REL ){
    if( !jObjectGet(z, z+n, "_props", 6, &z, &n) ) return;
  }else if( v.k!=K_MAP ){
    char *zMsg = sqlite3_mprintf("cannot read property `%s` of a %s", zKey, kindName(v.k));
    typeError(ctx, zMsg ? zMsg : "property access on a non-map");
    sqlite3_free(zMsg);
    return;
  }
  if( jObjectGet(z, z+n, zKey, sqlite3_value_bytes(argv[1]), &zV, &nV) ){
    resultFromJson(ctx, zV, nV);
  }
}

typedef struct NthArg NthArg;
struct NthArg { int iWant; int i; const char *z; int n; };
static int nthElem(void *pArg, const char *z, int n){
  NthArg *p = (NthArg*)pArg;
  if( p->i++==p->iWant ){ p->z = z; p->n = n; return 1; }
  return 0;
}

static void fnIndex(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v, ix;
  (void)argc;
  cvFromValue(&v, argv[0]);
  cvFromValue(&ix, argv[1]);
  if( v.k==K_NULL || ix.k==K_NULL ) return;
  if( v.k==K_STRING && v.n>0 && (v.z[0]=='[' || v.z[0]=='{') ) cvFromJson(&v, v.z, v.n);
  if( v.k==K_LIST ){
    NthArg a;
    sqlite3_int64 i;
    if( ix.k!=K_NUM || !ix.bInt ){ typeError(ctx, "a list index must be an integer"); return; }
    i = ix.i;
    /* A JSON array cannot have more elements than bytes. Check before
    ** narrowing the index, and scan only as far as the requested element. */
    if( i < -(sqlite3_int64)v.n || i>=v.n ) return;
    if( i<0 ) i += jArrayEach(v.z, v.z+v.n, 0, 0);
    if( i<0 ) return;
    memset(&a, 0, sizeof(a));
    a.iWant = (int)i;
    jArrayEach(v.z, v.z+v.n, nthElem, &a);
    if( a.z ) resultFromJson(ctx, a.z, a.n);
    return;
  }
  if( v.k==K_MAP || v.k==K_NODE || v.k==K_REL || v.k==K_PATH ){
    const char *z = v.z, *zV; int n = v.n, nV;
    if( ix.k!=K_STRING ){ typeError(ctx, "a map key must be a string"); return; }
    if( (v.k==K_NODE || v.k==K_REL) && !jObjectGet(z, z+n, "_props", 6, &z, &n) ) return;
    if( jObjectGet(z, z+n, (const char*)sqlite3_value_text(argv[1]),
                   sqlite3_value_bytes(argv[1]), &zV, &nV) ){
      resultFromJson(ctx, zV, nV);
    }
    return;
  }
  typeError(ctx, "only lists and maps can be indexed");
}

static int isHexDigit(unsigned char c){
  return (c>='0' && c<='9') || (c>='a' && c<='f') || (c>='A' && c<='F');
}

static int jIsWs(char c){
  return c==' ' || c=='\t' || c=='\n' || c=='\r';
}

/* Validate one RFC 8259 JSON value spanning z..zEnd (no outer whitespace).
** Depth-bounded by CYPHER_JSON_MAX_DEPTH to match the rest of this file. */
static int jValidValue(const char *z, const char *zEnd, int depth){
  const char *p;
  if( z>=zEnd || depth>CYPHER_JSON_MAX_DEPTH ) return 0;
  switch( *z ){
    case 't': return (zEnd-z)==4 && memcmp(z, "true", 4)==0;
    case 'f': return (zEnd-z)==5 && memcmp(z, "false", 5)==0;
    case 'n': return (zEnd-z)==4 && memcmp(z, "null", 4)==0;
    case '"':
      if( (zEnd-z)<2 || zEnd[-1]!='"' ) return 0;
      for(p=z+1; p<zEnd-1; p++){
        unsigned char c = (unsigned char)*p;
        if( c<0x20 || c=='"' ) return 0;
        if( c=='\\' ){
          p++;
          if( p>=zEnd-1 ) return 0;
          switch( *p ){
            case '"': case '\\': case '/': case 'b':
            case 'f': case 'n':  case 'r': case 't':
              break;
            case 'u':
              if( p+4>=zEnd-1 ) return 0;
              if( !isHexDigit((unsigned char)p[1]) || !isHexDigit((unsigned char)p[2])
               || !isHexDigit((unsigned char)p[3]) || !isHexDigit((unsigned char)p[4]) ){
                return 0;
              }
              p += 4;
              break;
            default:
              return 0;
          }
        }
      }
      return 1;
    case '[':
      if( (zEnd-z)<2 || zEnd[-1]!=']' ) return 0;
      p = jWs(z+1, zEnd-1);
      if( p==zEnd-1 ) return 1;
      for(;;){
        const char *q = jSkip(p, zEnd-1);
        if( q==0 || q==p || !jValidValue(p, q, depth+1) ) return 0;
        p = jWs(q, zEnd-1);
        if( p==zEnd-1 ) return 1;
        if( *p!=',' ) return 0;
        p = jWs(p+1, zEnd-1);
        if( p>=zEnd-1 ) return 0;
      }
    case '{':
      if( (zEnd-z)<2 || zEnd[-1]!='}' ) return 0;
      p = jWs(z+1, zEnd-1);
      if( p==zEnd-1 ) return 1;
      for(;;){
        const char *q;
        if( *p!='"' ) return 0;
        q = jSkip(p, zEnd-1);
        if( q==0 || q==p || !jValidValue(p, q, depth+1) ) return 0;
        p = jWs(q, zEnd-1);
        if( p>=zEnd-1 || *p!=':' ) return 0;
        p = jWs(p+1, zEnd-1);
        q = jSkip(p, zEnd-1);
        if( q==0 || q==p || !jValidValue(p, q, depth+1) ) return 0;
        p = jWs(q, zEnd-1);
        if( p==zEnd-1 ) return 1;
        if( *p!=',' ) return 0;
        p = jWs(p+1, zEnd-1);
        if( p>=zEnd-1 ) return 0;
      }
    default:
      p = z;
      if( *p=='-' ){
        p++;
        if( p>=zEnd ) return 0;
      }
      if( *p=='0' ){
        p++;
      }else if( *p>='1' && *p<='9' ){
        p++;
        while( p<zEnd && *p>='0' && *p<='9' ) p++;
      }else{
        return 0;
      }
      if( p<zEnd && *p=='.' ){
        p++;
        if( p>=zEnd || *p<'0' || *p>'9' ) return 0;
        while( p<zEnd && *p>='0' && *p<='9' ) p++;
      }
      if( p<zEnd && (*p=='e' || *p=='E') ){
        p++;
        if( p<zEnd && (*p=='+' || *p=='-') ) p++;
        if( p>=zEnd || *p<'0' || *p>'9' ) return 0;
        while( p<zEnd && *p>='0' && *p<='9' ) p++;
      }
      return p==zEnd;
  }
}

/* Emit '[' + zFirst..zLast + ']' as a JSON array without printf overhead. */
static void sliceEmitSpan(sqlite3_context *ctx, const char *zFirst, const char *zLast){
  sqlite3_int64 nSpan = (sqlite3_int64)(zLast - zFirst);
  if( nSpan<=0 ){
    sqlite3_result_text(ctx, "[]", 2, SQLITE_STATIC);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  if( nSpan<=254 ){
    char aBuf[256];
    aBuf[0] = '[';
    memcpy(aBuf+1, zFirst, (size_t)nSpan);
    aBuf[nSpan+1] = ']';
    sqlite3_result_text(ctx, aBuf, (int)nSpan+2, SQLITE_TRANSIENT);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  {
    char *zOut = (char*)sqlite3_malloc64((sqlite3_uint64)nSpan + 3);
    if( zOut==0 ){ sqlite3_result_error_nomem(ctx); return; }
    zOut[0] = '[';
    memcpy(zOut+1, zFirst, (size_t)nSpan);
    zOut[nSpan+1] = ']';
    zOut[nSpan+2] = 0;
    sqlite3_result_text64(ctx, zOut, (sqlite3_uint64)nSpan + 2, sqlite3_free, SQLITE_UTF8);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
  }
}

/* Slice a JSON array [first..end). A missing upper bound omits the third
** argument, while an explicitly null bound yields null. Accepts both
** JSON-typed lists and JSON-array text parameters directly, scanning only
** as far as needed instead of re-parsing the whole array through json(). */
static void fnSlice(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *zRaw, *z, *zEnd, *p;
  const char *zSliceFirst = 0, *zSliceEnd = 0;
  int i, nRaw, bOrigJson, bValidated, bHasEnd = (argc==3), bCompact = 1, idx = 0;
  sqlite3_int64 first, end;
  sqlite3_str *s = 0;
  for(i=0; i<argc; i++){
    if( sqlite3_value_type(argv[i])==SQLITE_NULL ) return;
  }
  if( sqlite3_value_type(argv[0])!=SQLITE_TEXT ){
    typeError(ctx, "list slicing expects a list");
    return;
  }
  zRaw = (const char*)sqlite3_value_text(argv[0]);
  if( zRaw==0 ){ sqlite3_result_error_nomem(ctx); return; }
  nRaw = sqlite3_value_bytes(argv[0]);
  bOrigJson = (sqlite3_value_subtype(argv[0])==JSON_SUBTYPE);
  bValidated = bOrigJson;
  z = jWs(zRaw, zRaw+nRaw);
  zEnd = zRaw+nRaw;
  while( zEnd>z && jIsWs(zEnd[-1]) ) zEnd--;
  if( z>=zEnd || *z!='[' || zEnd[-1]!=']' ){
    typeError(ctx, "list slicing expects a list");
    return;
  }
  for(i=1; i<argc; i++){
    if( sqlite3_value_type(argv[i])!=SQLITE_INTEGER ){
      typeError(ctx, "list slice bounds must be integers");
      return;
    }
  }
  first = sqlite3_value_int64(argv[1]);
  end = bHasEnd ? sqlite3_value_int64(argv[2]) : (sqlite3_int64)(zEnd - z);
  if( first<0 || end<0 ){
    int len = 0;
    p = jWs(z+1, zEnd);
    if( p<zEnd && *p==']' ){
      if( p!=zEnd-1 ){ typeError(ctx, "list slicing expects a list"); return; }
    }else{
      for(;;){
        const char *q = jSkip(p, zEnd);
        if( q==0 || q==p ){ typeError(ctx, "list slicing expects a list"); return; }
        if( !bValidated && !jValidValue(p, q, 0) ){
          typeError(ctx, "list slicing expects a list");
          return;
        }
        len++;
        p = jWs(q, zEnd);
        if( p>=zEnd ){ typeError(ctx, "list slicing expects a list"); return; }
        if( *p==']' ){
          if( p!=zEnd-1 ){ typeError(ctx, "list slicing expects a list"); return; }
          break;
        }
        if( *p!=',' ){ typeError(ctx, "list slicing expects a list"); return; }
        p = jWs(p+1, zEnd);
        if( p>=zEnd || *p==']' ){ typeError(ctx, "list slicing expects a list"); return; }
      }
    }
    bValidated = 1;
    if( first<0 ) first += len;
    if( end<0 ) end += len;
  }
  if( first<0 ) first = 0;
  if( end<=0 || first>=end || first>=(sqlite3_int64)(zEnd - z) ){
    sqlite3_result_text(ctx, "[]", 2, SQLITE_STATIC);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  /* Fast path for implicit upper bound (tail(xs), xs[k..]) on an already
  ** validated JSON list: skip `first` elements and copy straight to ']'. */
  if( !bHasEnd && bOrigJson ){
    if( first==0 ){
      if( z==zRaw && zEnd==zRaw+nRaw ){
        sqlite3_result_value(ctx, argv[0]);
      }else{
        sqlite3_result_text(ctx, z, (int)(zEnd-z), SQLITE_TRANSIENT);
      }
      sqlite3_result_subtype(ctx, JSON_SUBTYPE);
      return;
    }
    p = jWs(z+1, zEnd);
    while( p<zEnd && *p!=']' ){
      const char *q;
      if( (sqlite3_int64)idx==first ){
        const char *zLast = zEnd - 1;
        while( zLast>p && jIsWs(zLast[-1]) ) zLast--;
        sliceEmitSpan(ctx, p, zLast);
        return;
      }
      q = jSkip(p, zEnd);
      if( q==0 || q==p ) break;
      idx++;
      p = jWs(q, zEnd);
      if( p<zEnd && *p==',' ) p = jWs(p+1, zEnd);
    }
    sqlite3_result_text(ctx, "[]", 2, SQLITE_STATIC);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  p = jWs(z+1, zEnd);
  if( p<zEnd && *p==']' ){
    if( p!=zEnd-1 ){ typeError(ctx, "list slicing expects a list"); return; }
  }else{
    for(;;){
      const char *q = jSkip(p, zEnd);
      if( q==0 || q==p ){
        if( s ) sqlite3_str_free(s);
        typeError(ctx, "list slicing expects a list");
        return;
      }
      if( !bValidated && !jValidValue(p, q, 0) ){
        if( s ) sqlite3_str_free(s);
        typeError(ctx, "list slicing expects a list");
        return;
      }
      if( (sqlite3_int64)idx>=first ){
        if( bCompact ){
          if( zSliceFirst==0 ){
            zSliceFirst = p;
          }else if( p!=zSliceEnd+1 || zSliceEnd[0]!=',' ){
            bCompact = 0;
            s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
            sqlite3_str_appendchar(s, 1, '[');
            sqlite3_str_append(s, zSliceFirst, (int)(zSliceEnd-zSliceFirst));
            sqlite3_str_appendchar(s, 1, ',');
            sqlite3_str_append(s, p, (int)(q-p));
          }
          zSliceEnd = q;
        }else{
          sqlite3_str_appendchar(s, 1, ',');
          sqlite3_str_append(s, p, (int)(q-p));
        }
      }
      idx++;
      p = jWs(q, zEnd);
      if( p>=zEnd ){
        if( s ) sqlite3_str_free(s);
        typeError(ctx, "list slicing expects a list");
        return;
      }
      if( *p==']' ){
        if( p!=zEnd-1 ){
          if( s ) sqlite3_str_free(s);
          typeError(ctx, "list slicing expects a list");
          return;
        }
        break;
      }
      if( *p!=',' ){
        if( s ) sqlite3_str_free(s);
        typeError(ctx, "list slicing expects a list");
        return;
      }
      p = jWs(p+1, zEnd);
      if( p>=zEnd || *p==']' ){
        if( s ) sqlite3_str_free(s);
        typeError(ctx, "list slicing expects a list");
        return;
      }
      if( (sqlite3_int64)idx>=end ) break;
    }
  }
  if( !bCompact ){
    int nOut;
    char *zOut;
    sqlite3_str_appendchar(s, 1, ']');
    nOut = sqlite3_str_length(s);
    zOut = sqlite3_str_finish(s);
    if( zOut==0 ){ sqlite3_result_error_nomem(ctx); return; }
    sqlite3_result_text(ctx, zOut, nOut, sqlite3_free);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
  }else if( zSliceFirst ){
    sliceEmitSpan(ctx, zSliceFirst, zSliceEnd);
  }else{
    sqlite3_result_text(ctx, "[]", 2, SQLITE_STATIC);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
  }
}

/* SQL truth value (1, 0, NULL) -> Cypher boolean. */
static void fnBool(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  switch( sqlite3_value_type(argv[0]) ){
    case SQLITE_NULL: return;
    case SQLITE_TEXT: {
      const char *z = (const char*)sqlite3_value_text(argv[0]);
      if( strcmp(z,"true")==0 ){ resultBool(ctx, 1); return; }
      if( strcmp(z,"false")==0 ){ resultBool(ctx, 0); return; }
      resultBool(ctx, sqlite3_value_double(argv[0])!=0.0);
      return;
    }
    default:
      resultBool(ctx, sqlite3_value_double(argv[0])!=0.0);
  }
}

/* Cypher boolean -> SQL truth value. Integers count (0 is false) so that
** applications can bind booleans as integers. */
static void fnTruthy(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  switch( sqlite3_value_type(argv[0]) ){
    case SQLITE_NULL: return;
    case SQLITE_INTEGER: sqlite3_result_int(ctx, sqlite3_value_int64(argv[0])!=0); return;
    case SQLITE_TEXT: {
      const char *z = (const char*)sqlite3_value_text(argv[0]);
      if( strcmp(z,"true")==0 ){ sqlite3_result_int(ctx, 1); return; }
      if( strcmp(z,"false")==0 ){ sqlite3_result_int(ctx, 0); return; }
    }
    /* fall through */
    default:
      typeError(ctx, "expected a boolean");
  }
}

static void fnEq(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal a, b;
  int r;
  (void)argc;
  cvFromValue(&a, argv[0]);
  cvFromValue(&b, argv[1]);
  r = cvEq(&a, &b);
  if( r>=0 ) sqlite3_result_int(ctx, r);
}

/* cypher_idkey(X): the key that id(n) = X compares with n.id, so that
** SQLite can find the row by its rowid. An integer or a float (1.0 equals
** id 1) stays as it is and null stays null; anything else, NaN included,
** becomes 0.5, which equals no id. n.id = cypher_idkey(X) is therefore
** true, false or null exactly when cypher_eq(n.id, X) is. */
static void fnIdKey(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal a;
  (void)argc;
  cvFromValue(&a, argv[0]);
  if( a.k==K_NULL ) return;
  if( a.k==K_NUM && a.bInt ){
    sqlite3_result_int64(ctx, a.i);
  }else if( a.k==K_NUM && a.r==a.r ){
    sqlite3_result_double(ctx, a.r);
  }else{
    sqlite3_result_double(ctx, 0.5);
  }
}

static void fnCmp(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal a, b;
  int r;
  cvFromValue(&a, argv[0]);
  cvFromValue(&b, argv[1]);
  r = cvCmp(&a, &b);
  if( argc==3 ){
    const char *zOp = (const char*)sqlite3_value_text(argv[2]);
    if( r==-2 || zOp==0 ) return;
    if( r==-3 ){ sqlite3_result_int(ctx, 0); return; }
    if( zOp[0]=='<' ){
      sqlite3_result_int(ctx, zOp[1]=='=' ? r<=0 : r<0);
    }else if( zOp[0]=='>' ){
      sqlite3_result_int(ctx, zOp[1]=='=' ? r>=0 : r>0);
    }
    return;
  }
  if( r>=-1 ) sqlite3_result_int(ctx, r);
}

static void fnIsNum(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t = sqlite3_value_type(argv[0]);
  if( t==SQLITE_NULL ) return;
  if( t==SQLITE_INTEGER || t==SQLITE_FLOAT ){ sqlite3_result_int(ctx, 1); return; }
  sqlite3_result_int(ctx, (argc==2 && cypherIsNaN(argv[0])) ? 2 : 0);
}

static void fnIsStr(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t = sqlite3_value_type(argv[0]);
  (void)argc;
  if( t==SQLITE_NULL ) return;
  sqlite3_result_int(ctx, t==SQLITE_TEXT && sqlite3_value_subtype(argv[0])!=JSON_SUBTYPE
                          && !cypherIsTemporal(argv[0]) && !cypherIsNaN(argv[0]));
}

typedef struct InArg InArg;
struct InArg { CVal *pX; int bFound; int bNull; };
static int inElem(void *pArg, const char *z, int n){
  InArg *p = (InArg*)pArg;
  CVal e;
  int r;
  cvFromJson(&e, z, n);
  r = cvEq(p->pX, &e);
  if( r>0 ){ p->bFound = 1; return 1; }
  if( r<0 ) p->bNull = 1;
  return 0;
}

static void fnIn(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal x;
  InArg a;
  const char *z;
  int n;
  (void)argc;
  if( sqlite3_value_type(argv[1])==SQLITE_NULL ) return;
  z = (const char*)sqlite3_value_text(argv[1]);
  cvFromValue(&x, argv[0]);
  memset(&a, 0, sizeof(a));
  a.pX = &x;
  n = jArrayEach(z, z+sqlite3_value_bytes(argv[1]), inElem, &a);
  if( n<0 ){ typeError(ctx, "IN expects a list"); return; }
  if( a.bFound ){ sqlite3_result_int(ctx, 1); return; }
  if( a.bNull ) return;
  sqlite3_result_int(ctx, 0);
}

static void fnTypeRank(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  (void)argc;
  cvFromValue(&v, argv[0]);
  if( v.k==K_NULL ) return;
  if( v.k==K_NUM && !v.bInt && v.r!=v.r ){
    sqlite3_result_int(ctx, K_NUM + 1);
    return;
  }
  sqlite3_result_int(ctx, v.k);
}

/*
** cypher_eqkey(x): a key that is equal (SQL =) for any two values that
** Cypher's = calls equal, so that the translator can look values up in an
** index and leave the exact test to cypher_eq(). A number gives its value
** as a real (1 and 1.0 meet; an integer equal to a float converts to that
** float exactly), a string its decoded text, a boolean one byte. Every other
** kind gives one key per kind: coarse, but never wrong. Null gives null.
*/
static void fnEqKey(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  unsigned char c;
  (void)argc;
  cvFromValue(&v, argv[0]);
  switch( v.k ){
    case K_NULL:
      return;
    case K_NUM:
      sqlite3_result_double(ctx, v.bInt ? (double)v.i : v.r);
      return;
    case K_STRING:
      if( !v.bJsonStr ){
        sqlite3_result_text(ctx, v.z ? v.z : "", v.n, SQLITE_TRANSIENT);
      }else if( v.n>=2 && memchr(v.z+1, '\\', v.n-2)==0 ){
        sqlite3_result_text(ctx, v.z+1, v.n-2, SQLITE_TRANSIENT);
      }else{
        sqlite3_str *s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
        int n;
        char *z;
        jDecodeString(s, v.z, v.n);
        n = sqlite3_str_length(s);
        z = sqlite3_str_finish(s);
        if( z==0 ){
          if( n==0 ) sqlite3_result_text(ctx, "", 0, SQLITE_STATIC);
          else sqlite3_result_error_nomem(ctx);
          return;
        }
        sqlite3_result_text(ctx, z, n, sqlite3_free);
      }
      return;
    case K_BOOL:
      c = v.z[0]=='t';
      sqlite3_result_blob(ctx, &c, 1, SQLITE_TRANSIENT);
      return;
    default:
      c = (unsigned char)(0x10 + v.k);
      sqlite3_result_blob(ctx, &c, 1, SQLITE_TRANSIENT);
  }
}

/*
** An order-preserving byte key for x, for sorting lists element by element
** (other values sort correctly by type rank and their SQL value).
** Element keys are self-delimiting: a rank byte, then a big-endian number,
** a NUL-escaped string, a boolean byte, or a nested list.
*/
static void sortKey(sqlite3_str *s, CVal *v){
  if( v->k==K_NUM && !v->bInt && v->r!=v->r ){
    sqlite3_str_appendchar(s, 1, (char)(0x10 + K_NUM + 1));
    return;
  }
  sqlite3_str_appendchar(s, 1, (char)(v->k==K_NULL ? 0x7f : 0x10+v->k));
  switch( v->k ){
    case K_NUM: {
      double r = v->bInt ? (double)v->i : v->r;
      unsigned char a[10];
      sqlite3_uint64 u;
      int i, delta = 0;
      /* Integers that round to one double still have a defined order.
      ** Store their exact distance from that double after the primary key.
      ** At +2^63 the double itself is outside the signed integer range. */
      if( v->bInt ){
        if( r>=9223372036854775808.0 ) delta = (int)(v->i-LLONG_MAX)-1;
        else delta = (int)(v->i-(sqlite3_int64)r);
      }
      if( r==0.0 ) r = 0.0;  /* -0.0 and +0.0 compare equal */
      memcpy(&u, &r, 8);
      u = (u>>63) ? ~u : (u | ((sqlite3_uint64)1<<63));
      for(i=0; i<8; i++) a[i] = (unsigned char)(u>>(56-8*i));
      a[8] = (unsigned char)((32768+delta)>>8);
      a[9] = (unsigned char)(32768+delta);
      sqlite3_str_append(s, (const char*)a, sizeof(a));
      break;
    }
    case K_STRING:
      if( v->bJsonStr ){
        jAppendString(s, v->z, v->n, 1);
      }else{
        int i;
        for(i=0; i<v->n; i++){
          sqlite3_str_appendchar(s, 1, v->z[i]);
          if( v->z[i]==0 ) sqlite3_str_append(s, "\xff", 1);
        }
      }
      sqlite3_str_appendchar(s, 2, 0);
      break;
    case K_TEMPORAL:
      cypherTemporalSortKeyText(v->z, v->n, s);
      sqlite3_str_appendchar(s, 1, 0);
      break;
    case K_BOOL:
      sqlite3_str_appendchar(s, 1, v->z[0]=='t' ? 1 : 0);
      break;
    case K_LIST: {
      const char *end = v->z+v->n, *p = jWs(v->z+1, end), *z;
      int n;
      while( !cvTooDeep(v) && jArrayNext(&p, end, &z, &n)>0 ){
        CVal item;
        cvFromJson(&item, z, n);
        item.iDepth = v->iDepth+1;
        sqlite3_str_appendchar(s, 1, 1);
        sortKey(s, &item);
      }
      sqlite3_str_appendchar(s, 1, 0);
      break;
    }
    default:
      sqlite3_str_append(s, v->z, v->n);
      sqlite3_str_appendchar(s, 1, 0);
  }
}

static void fnSortKey(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  sqlite3_str *s;
  int n;
  char *z;
  (void)argc;
  cvFromValue(&v, argv[0]);
  if( v.k==K_TEMPORAL ){
    s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
    cypherTemporalSortKeyText(v.z, v.n, s);
    n = sqlite3_str_length(s);
    z = sqlite3_str_finish(s);
    if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
    sqlite3_result_blob(ctx, z, n, sqlite3_free);
    return;
  }
  if( v.k!=K_LIST ) return;
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  sortKey(s, &v);
  n = sqlite3_str_length(s);
  z = sqlite3_str_finish(s);
  if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
  sqlite3_result_blob(ctx, z, n, sqlite3_free);
}

static void fnOrderKey(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  sqlite3_str *s;
  int n;
  char *z;
  (void)argc;
  cvFromValue(&v, argv[0]);
  if( v.k==K_NULL ) return;
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  sortKey(s, &v);
  n = sqlite3_str_length(s);
  z = sqlite3_str_finish(s);
  if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
  sqlite3_result_blob(ctx, z, n, sqlite3_free);
}

static void fnProperties(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  (void)argc;
  cvFromValue(&v, argv[0]);
  if( v.k==K_NULL ) return;
  if( v.k==K_STRING ){
    const char *zEnd = v.z + v.n;
    const char *z = jWs(v.z, zEnd);
    if( z<zEnd && *z=='{' && jValidValue(z, zEnd, 0) && !jsonIsNaN(z, (int)(zEnd - z))
     && !cypherJsonIsTemporal(z, (int)(zEnd - z), 0, 0) ){
      v.z = z; v.n = (int)(zEnd - z);
      v.k = jsonObjectKind(v.z, v.n);
    }
  }
  if( v.k==K_NODE || v.k==K_REL ){
    const char *z; int n;
    if( jObjectGet(v.z, v.z+v.n, "_props", 6, &z, &n) ){
      sqlite3_result_text(ctx, z, n, SQLITE_TRANSIENT);
    }else{
      sqlite3_result_text(ctx, "{}", 2, SQLITE_STATIC);
    }
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  if( v.k==K_MAP ){
    sqlite3_result_text(ctx, v.z, v.n, SQLITE_TRANSIENT);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
    return;
  }
  typeError(ctx, "properties() expects a node, relationship or map");
}

/* cypher_paths_disjoint(p1, p2): 1 if two ',id1,id2,' edge-id paths share
** no edge id (0-hop ',' is disjoint from every path), 0 otherwise. */
static void fnPathsDisjoint(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *zA, *zB, *p;
  int nA, nB;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL || sqlite3_value_type(argv[1])==SQLITE_NULL ){
    sqlite3_result_int(ctx, 1);
    return;
  }
  zA = (const char*)sqlite3_value_text(argv[0]);
  zB = (const char*)sqlite3_value_text(argv[1]);
  if( zA==0 || zB==0 ){ sqlite3_result_error_nomem(ctx); return; }
  nA = sqlite3_value_bytes(argv[0]);
  nB = sqlite3_value_bytes(argv[1]);
  if( nA<=1 || nB<=1 ){ sqlite3_result_int(ctx, 1); return; }
  if( nA>nB ){
    const char *zt = zA; int nt = nA;
    zA = zB; nA = nB; zB = zt; nB = nt;
  }
  p = zA;
  while( p < zA + nA ){
    const char *q;
    int nTok;
    if( *p!=',' ){ p++; continue; }
    q = p + 1;
    while( q < zA + nA && *q!=',' ) q++;
    if( q >= zA + nA ) break;
    nTok = (int)(q - p + 1);
    if( nTok>2 && nTok<=nB ){
      const char *s = zB, *sEnd = zB + nB - nTok + 1;
      while( s < sEnd ){
        const char *hit = (const char*)memchr(s, ',', (size_t)(sEnd - s));
        if( hit==0 ) break;
        if( memcmp(hit, p, (size_t)nTok)==0 ){
          sqlite3_result_int(ctx, 0);
          return;
        }
        s = hit + 1;
      }
    }
    p = q;
  }
  sqlite3_result_int(ctx, 1);
}

/* cypher_idlist(',1,5,9,', skipFirst): the JSON list [1,5,9] (or [5,9]). */
static void fnIdList(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *z = (const char*)sqlite3_value_text(argv[0]);
  int bSkip = argc>1 && sqlite3_value_int(argv[1]);
  sqlite3_str *s;
  int n = 0;
  if( z==0 ) return;
  s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  sqlite3_str_appendchar(s, 1, '[');
  while( *z ){
    const char *zEnd;
    while( *z==',' ) z++;
    if( *z==0 ) break;
    zEnd = z;
    while( *zEnd && *zEnd!=',' ) zEnd++;
    if( bSkip ){
      bSkip = 0;
    }else{
      if( n++ ) sqlite3_str_appendchar(s, 1, ',');
      sqlite3_str_append(s, z, (int)(zEnd - z));
    }
    z = zEnd;
  }
  sqlite3_str_appendchar(s, 1, ']');
  n = sqlite3_str_length(s);
  {
    char *zOut = sqlite3_str_finish(s);
    if( zOut==0 ){ sqlite3_result_error_nomem(ctx); return; }
    sqlite3_result_text(ctx, zOut, n, sqlite3_free);
    sqlite3_result_subtype(ctx, JSON_SUBTYPE);
  }
}

/* length(x): relationships in a path, elements of a list, characters of a
** string. */
static void fnLength(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  (void)argc;
  cvFromValue(&v, argv[0]);
  switch( v.k ){
    case K_NULL: return;
    case K_PATH: {
      const char *z; int n;
      if( jObjectGet(v.z, v.z+v.n, "_rels", 5, &z, &n) ){
        sqlite3_result_int(ctx, jArrayEach(z, z+n, 0, 0));
      }
      return;
    }
    case K_LIST:
      sqlite3_result_int(ctx, jArrayEach(v.z, v.z+v.n, 0, 0));
      return;
    case K_STRING: {
      int i, len = 0;
      const unsigned char *z = sqlite3_value_text(argv[0]);
      int nb = sqlite3_value_bytes(argv[0]);
      if( nb>0 && z[0]=='[' ){
        int k = jArrayEach((const char*)z, (const char*)z+nb, 0, 0);
        if( k>=0 ){ sqlite3_result_int(ctx, k); return; }
      }
      for(i=0; i<nb; i++) if( (z[i]&0xc0)!=0x80 ) len++;
      sqlite3_result_int(ctx, len);
      return;
    }
    default:
      typeError(ctx, "length() expects a path, a list or a string");
  }
}

typedef struct QuantCtx QuantCtx;
struct QuantCtx {
  int t;
  int f;
  int n;
};
static void quantStep(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  QuantCtx *c = (QuantCtx*)sqlite3_aggregate_context(ctx, (int)sizeof(QuantCtx));
  (void)argc;
  if( c==0 ) return;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ){
    c->n++;
  }else if( sqlite3_value_int(argv[0]) ){
    c->t++;
  }else{
    c->f++;
  }
}
static void quantResult(sqlite3_context *ctx, int t, int f, int n){
  switch( (int)(size_t)sqlite3_user_data(ctx) ){
    case 0: /* all */
      if( f>0 ) sqlite3_result_int(ctx, 0);
      else if( n==0 ) sqlite3_result_int(ctx, 1);
      break;
    case 1: /* any */
      if( t>0 ) sqlite3_result_int(ctx, 1);
      else if( n==0 ) sqlite3_result_int(ctx, 0);
      break;
    case 2: /* none */
      if( t>0 ) sqlite3_result_int(ctx, 0);
      else if( n==0 ) sqlite3_result_int(ctx, 1);
      break;
    default: /* single */
      if( t>1 ) sqlite3_result_int(ctx, 0);
      else if( n==0 ) sqlite3_result_int(ctx, t==1);
      break;
  }
}
static void quantFinal(sqlite3_context *ctx){
  QuantCtx *c = (QuantCtx*)sqlite3_aggregate_context(ctx, 0);
  quantResult(ctx, c ? c->t : 0, c ? c->f : 0, c ? c->n : 0);
}
static void fnQuantArgs(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int i, t = 0, f = 0, n = 0;
  for(i=0; i<argc; i++){
    if( sqlite3_value_type(argv[i])==SQLITE_NULL ) n++;
    else if( sqlite3_value_int(argv[i]) ) t++;
    else f++;
  }
  quantResult(ctx, t, f, n);
}

/* A percentile must be a number from 0 to 1. */
static void fnFraction(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t = sqlite3_value_type(argv[0]);
  double r = sqlite3_value_double(argv[0]);
  (void)argc;
  if( t==SQLITE_NULL ) return;
  if( (t!=SQLITE_INTEGER && t!=SQLITE_FLOAT) || cypherIsNaN(argv[0]) || r<0.0 || r>1.0 ){
    sqlite3_result_error(ctx, "ArgumentError: the percentile must be a number from 0.0 to 1.0", -1);
    return;
  }
  sqlite3_result_double(ctx, r);
}

/* min() and max() in Cypher's orderability: values of different types
** order by type (... string < boolean < number), NaN above every number. */
static int orderCmp(CVal *a, CVal *b){
  int c;
  if( a->k==K_NULL || b->k==K_NULL ) return a->k==b->k ? 0 : a->k==K_NULL ? 1 : -1;
  if( a->k!=b->k ) return a->k<b->k ? -1 : 1;
  if( cvTooDeep(a) ) return 0;
  if( a->k==K_LIST ) return listCompare(a, b, orderCmp);
  if( a->k==K_NUM ){
    int na = !a->bInt && a->r!=a->r, nb = !b->bInt && b->r!=b->r;
    if( na || nb ) return na==nb ? 0 : na ? 1 : -1;
  }
  c = cvCmp(a, b);
  return c<=-2 ? 0 : c;
}
typedef struct MinMaxCtx MinMaxCtx;
struct MinMaxCtx { sqlite3_value *pBest; unsigned int iSub; };
static void minMaxStep(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  MinMaxCtx *p = (MinMaxCtx*)sqlite3_aggregate_context(ctx, sizeof(MinMaxCtx));
  int bMax = sqlite3_user_data(ctx)!=0;
  CVal a, b;
  (void)argc;
  if( p==0 ) return;
  cvFromValue(&a, argv[0]);
  if( a.k==K_NULL ) return;
  if( p->pBest ){
    int c;
    if( p->iSub==CYPHER_NAN_SUBTYPE ){
      memset(&b, 0, sizeof(b));
      b.k = K_NUM; b.r = cypherQuietNaN();
    }else{
      cvFromValue(&b, p->pBest);
      if( p->iSub==CYPHER_TEMPORAL_SUBTYPE ){ b.k = K_TEMPORAL; b.pVal = p->pBest; }
    }
    c = orderCmp(&a, &b);
    if( bMax ? c<=0 : c>=0 ) return;
    sqlite3_value_free(p->pBest);
  }
  p->pBest = sqlite3_value_dup(argv[0]);
  p->iSub = sqlite3_value_subtype(argv[0]);
  if( p->pBest==0 ) sqlite3_result_error_nomem(ctx);
}
static void minMaxFinal(sqlite3_context *ctx){
  MinMaxCtx *p = (MinMaxCtx*)sqlite3_aggregate_context(ctx, 0);
  if( p==0 || p->pBest==0 ) return;
  sqlite3_result_value(ctx, p->pBest);
  if( p->iSub ) sqlite3_result_subtype(ctx, p->iSub);
  sqlite3_value_free(p->pBest);
  p->pBest = 0;
  p->iSub = 0;
}

/* stDev (sample) and stDevP (population), with Welford's algorithm. */
typedef struct StdevCtx StdevCtx;
struct StdevCtx { sqlite3_int64 n; double mean; double m2; int bNaN; };
static void stdevStep(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  StdevCtx *p = (StdevCtx*)sqlite3_aggregate_context(ctx, sizeof(StdevCtx));
  int t = sqlite3_value_type(argv[0]);
  double x, d;
  (void)argc;
  if( p==0 || t==SQLITE_NULL ) return;
  if( cypherIsNaN(argv[0]) ){ p->n++; p->bNaN = 1; return; }
  if( t!=SQLITE_INTEGER && t!=SQLITE_FLOAT ){
    typeError(ctx, "stDev() expects numbers");
    return;
  }
  x = sqlite3_value_double(argv[0]);
  p->n++;
  d = x - p->mean;
  p->mean += d / (double)p->n;
  p->m2 += d * (x - p->mean);
}
static void stdevFinal(sqlite3_context *ctx){
  StdevCtx *p = (StdevCtx*)sqlite3_aggregate_context(ctx, 0);
  int bPop = sqlite3_user_data(ctx)!=0;
  if( p==0 || p->n==0 || (!bPop && p->n<2) ){ sqlite3_result_double(ctx, 0.0); return; }
  if( p->bNaN ){ cypherResultNaN(ctx); return; }
  cypherResultDouble(ctx, sqrt(p->m2 / (double)(bPop ? p->n : p->n-1)));
}

/* sum() and avg() compute exactly what SQLite's sum() and avg() do, with
** integer sums that report overflow and Kahan-Babuska-Neumaier float sums,
** except that a NaN input makes the result NaN (SQLite reads the tagged
** NaN as the string 'NaN', which it would add as 0.0). sum() of no rows
** is 0, as Cypher requires. */
typedef struct CySum CySum;
struct CySum {
  double rSum, rErr;
  sqlite3_int64 iSum, cnt;
  unsigned char approx, ovrfl, bNaN;
};
static void cySumAdd(volatile CySum *p, volatile double r){
  volatile double s = p->rSum;
  volatile double t = s + r;
  if( fabs(s)>fabs(r) ) p->rErr += (s - t) + r;
  else p->rErr += (r - t) + s;
  p->rSum = t;
}
static void cySumAddInt(volatile CySum *p, sqlite3_int64 i){
  if( i<=-4503599627370496LL || i>=4503599627370496LL ){
    sqlite3_int64 iSm = i % 16384;
    cySumAdd(p, (double)(i - iSm));
    cySumAdd(p, (double)iSm);
  }else{
    cySumAdd(p, (double)i);
  }
}
static void cySumInit(volatile CySum *p, sqlite3_int64 i){
  if( i<=-4503599627370496LL || i>=4503599627370496LL ){
    sqlite3_int64 iSm = i % 16384;
    p->rSum = (double)(i - iSm);
    p->rErr = (double)iSm;
  }else{
    p->rSum = (double)i;
    p->rErr = 0.0;
  }
}
static void cySumStep(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CySum *p = (CySum*)sqlite3_aggregate_context(ctx, sizeof(CySum));
  int t;
  (void)argc;
  if( p==0 ) return;
  if( cypherIsNaN(argv[0]) ){ p->cnt++; p->bNaN = 1; return; }
  t = sqlite3_value_numeric_type(argv[0]);
  if( t==SQLITE_NULL ) return;
  p->cnt++;
  if( !p->approx ){
    if( t!=SQLITE_INTEGER ){
      cySumInit(p, p->iSum);
      p->approx = 1;
      cySumAdd(p, sqlite3_value_double(argv[0]));
    }else{
      sqlite3_int64 a = p->iSum, b = sqlite3_value_int64(argv[0]);
      if( (b>0 && a>LLONG_MAX-b) || (b<0 && a<LLONG_MIN-b) ){
        p->ovrfl = 1;
        cySumInit(p, p->iSum);
        p->approx = 1;
        cySumAddInt(p, b);
      }else{
        p->iSum = a + b;
      }
    }
  }else if( t==SQLITE_INTEGER ){
    cySumAddInt(p, sqlite3_value_int64(argv[0]));
  }else{
    p->ovrfl = 0;
    cySumAdd(p, sqlite3_value_double(argv[0]));
  }
}
/* The approximate sum, leaving out an error term that overflowed. */
static double cySumValue(CySum *p){
  return p->rErr - p->rErr==0.0 ? p->rSum + p->rErr : p->rSum;
}
static void cySumFinal(sqlite3_context *ctx){
  CySum *p = (CySum*)sqlite3_aggregate_context(ctx, 0);
  if( p==0 || p->cnt==0 ){ sqlite3_result_int(ctx, 0); return; }
  if( p->bNaN ){ cypherResultNaN(ctx); return; }
  if( !p->approx ){ sqlite3_result_int64(ctx, p->iSum); return; }
  if( p->ovrfl ){ sqlite3_result_error(ctx, "integer overflow", -1); return; }
  sqlite3_result_double(ctx, cySumValue(p));
}
static void cyAvgFinal(sqlite3_context *ctx){
  CySum *p = (CySum*)sqlite3_aggregate_context(ctx, 0);
  if( p==0 || p->cnt==0 ) return;
  if( p->bNaN ){ cypherResultNaN(ctx); return; }
  sqlite3_result_double(ctx, (p->approx ? cySumValue(p) : (double)p->iSum) / (double)p->cnt);
}

/* percentileDisc(x, p): the input value at rank ceil(p*n) (nearest rank),
** keeping its type. */
typedef struct PctCtx PctCtx;
struct PctCtx { sqlite3_value **a; int n, nAlloc; double p; int bBad; int nNaN; };
static void pctStep(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  PctCtx *c = (PctCtx*)sqlite3_aggregate_context(ctx, sizeof(PctCtx));
  int t = sqlite3_value_type(argv[0]);
  double p = sqlite3_value_double(argv[1]);
  (void)argc;
  if( c==0 ) return;
  if( sqlite3_value_type(argv[1])==SQLITE_NULL || cypherIsNaN(argv[1]) || p<0.0 || p>1.0 ){
    c->bBad = 1;
    return;
  }
  c->p = p;
  if( t==SQLITE_NULL ) return;
  if( cypherIsNaN(argv[0]) ){ c->nNaN++; return; }
  if( t!=SQLITE_INTEGER && t!=SQLITE_FLOAT ){ c->bBad = 2; return; }
  if( c->n>=c->nAlloc ){
    int nNew = c->nAlloc ? c->nAlloc*2 : 16;
    sqlite3_value **a = (sqlite3_value**)sqlite3_realloc(c->a, (int)sizeof(void*)*nNew);
    if( a==0 ){ sqlite3_result_error_nomem(ctx); return; }
    c->a = a; c->nAlloc = nNew;
  }
  c->a[c->n] = sqlite3_value_dup(argv[0]);
  if( c->a[c->n] ) c->n++;
}
static int pctCmp(const void *x, const void *y){
  double a = sqlite3_value_double(*(sqlite3_value*const*)x);
  double b = sqlite3_value_double(*(sqlite3_value*const*)y);
  return a<b ? -1 : a>b ? 1 : 0;
}
static void pctFinal(sqlite3_context *ctx){
  PctCtx *c = (PctCtx*)sqlite3_aggregate_context(ctx, 0);
  int i, nTot;
  if( c==0 ) return;
  nTot = c->n + c->nNaN;
  if( c->bBad==1 ){
    sqlite3_result_error(ctx, "ArgumentError: the percentile must be a number from 0.0 to 1.0", -1);
  }else if( c->bBad==2 ){
    typeError(ctx, "percentileDisc() expects numbers");
  }else if( nTot>0 ){
    int k = (int)ceil(c->p * nTot) - 1;
    if( k<0 ) k = 0;
    if( k>=c->n ){
      cypherResultNaN(ctx);
    }else{
      qsort(c->a, c->n, sizeof(void*), pctCmp);
      sqlite3_result_value(ctx, c->a[k]);
    }
  }
  for(i=0; i<c->n; i++) sqlite3_value_free(c->a[i]);
  sqlite3_free(c->a);
}

/* percentileCont(x, p): linear interpolation between the two nearest ranks,
** as SQLite's percentile_cont() computes it, with NaN sorted after every
** number (an interpolation that reaches a NaN gives NaN). */
static void pctContFinal(sqlite3_context *ctx){
  PctCtx *c = (PctCtx*)sqlite3_aggregate_context(ctx, 0);
  int i, nTot;
  if( c==0 ) return;
  nTot = c->n + c->nNaN;
  if( c->bBad==1 ){
    sqlite3_result_error(ctx, "ArgumentError: the percentile must be a number from 0.0 to 1.0", -1);
  }else if( c->bBad==2 ){
    typeError(ctx, "percentileCont() expects numbers");
  }else if( nTot>0 ){
    double ix = c->p * (nTot-1);
    int i1 = (int)ix;
    int i2 = ix==(double)i1 || i1==nTot-1 ? i1 : i1+1;
    if( i2>=c->n ){
      cypherResultNaN(ctx);
    }else{
      double v1, v2;
      qsort(c->a, c->n, sizeof(void*), pctCmp);
      v1 = sqlite3_value_double(c->a[i1]);
      v2 = sqlite3_value_double(c->a[i2]);
      sqlite3_result_double(ctx, v1 + (v2-v1)*(ix-i1));
    }
  }
  for(i=0; i<c->n; i++) sqlite3_value_free(c->a[i]);
  sqlite3_free(c->a);
}

/* ---- arithmetic ---- */

static int numArgs(sqlite3_context *ctx, sqlite3_value **argv, int n, const char *zOp){
  int i;
  for(i=0; i<n; i++){
    int t = sqlite3_value_type(argv[i]);
    if( t==SQLITE_NULL ) return 0;
    if( t!=SQLITE_INTEGER && t!=SQLITE_FLOAT && !cypherIsNaN(argv[i]) ){
      char *z = sqlite3_mprintf("%s expects numbers", zOp);
      typeError(ctx, z ? z : "expected a number");
      sqlite3_free(z);
      return 0;
    }
  }
  return 1;
}
static void overflow(sqlite3_context *ctx){
  sqlite3_result_error(ctx, "ArithmeticError: integer overflow", -1);
}

static void fnSub(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t0 = sqlite3_value_type(argv[0]);
  int t1 = sqlite3_value_type(argv[1]);
  (void)argc;
  if( t0==SQLITE_INTEGER && t1==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]), b = sqlite3_value_int64(argv[1]);
    if( (b<0 && a>0x7fffffffffffffffLL+b) || (b>0 && a<(-0x7fffffffffffffffLL-1)+b) ){
      overflow(ctx); return;
    }
    sqlite3_result_int64(ctx, a-b);
    return;
  }
  if( (t0==SQLITE_TEXT || t1==SQLITE_TEXT)
   && cypherTemporalArith(ctx, '-', argv[0], argv[1]) ) return;
  if( !numArgs(ctx, argv, 2, "-") ) return;
  cypherResultDouble(ctx, argDouble(argv[0]) - argDouble(argv[1]));
}

static void fnMul(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t0 = sqlite3_value_type(argv[0]);
  int t1 = sqlite3_value_type(argv[1]);
  (void)argc;
  if( t0==SQLITE_INTEGER && t1==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]), b = sqlite3_value_int64(argv[1]);
    if( (a>0 && (b>LLONG_MAX/a || b<LLONG_MIN/a))
     || (a<0 && ((b>0 && a<LLONG_MIN/b) || (b<0 && a<LLONG_MAX/b))) ){
      overflow(ctx); return;
    }
    sqlite3_result_int64(ctx, a*b);
    return;
  }
  if( (t0==SQLITE_TEXT || t1==SQLITE_TEXT)
   && cypherTemporalArith(ctx, '*', argv[0], argv[1]) ) return;
  if( !numArgs(ctx, argv, 2, "*") ) return;
  cypherResultDouble(ctx, argDouble(argv[0]) * argDouble(argv[1]));
}

static void fnDiv(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t0 = sqlite3_value_type(argv[0]);
  int t1 = sqlite3_value_type(argv[1]);
  (void)argc;
  if( t0==SQLITE_INTEGER && t1==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]), b = sqlite3_value_int64(argv[1]);
    if( b==0 ){ sqlite3_result_error(ctx, "ArithmeticError: / by zero", -1); return; }
    if( b==-1 && a==(-0x7fffffffffffffffLL-1) ){ overflow(ctx); return; }
    sqlite3_result_int64(ctx, a/b);
    return;
  }
  if( (t0==SQLITE_TEXT || t1==SQLITE_TEXT)
   && cypherTemporalArith(ctx, '/', argv[0], argv[1]) ) return;
  if( !numArgs(ctx, argv, 2, "/") ) return;
  {
    double b = argDouble(argv[1]);
    cypherResultDouble(ctx, argDouble(argv[0]) / b);
  }
}

static void fnMod(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int t0 = sqlite3_value_type(argv[0]);
  int t1 = sqlite3_value_type(argv[1]);
  (void)argc;
  if( t0==SQLITE_INTEGER && t1==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]), b = sqlite3_value_int64(argv[1]);
    if( b==0 ){ sqlite3_result_error(ctx, "ArithmeticError: / by zero", -1); return; }
    if( b==-1 ){ sqlite3_result_int64(ctx, 0); return; }
    sqlite3_result_int64(ctx, a%b);
    return;
  }
  if( !numArgs(ctx, argv, 2, "%") ) return;
  cypherResultDouble(ctx, fmod(argDouble(argv[0]), argDouble(argv[1])));
}

static void fnNeg(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  if( !numArgs(ctx, argv, 1, "unary -") ) return;
  if( sqlite3_value_type(argv[0])==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]);
    if( a==(-0x7fffffffffffffffLL-1) ){ overflow(ctx); return; }
    sqlite3_result_int64(ctx, -a);
  }else{
    cypherResultDouble(ctx, -argDouble(argv[0]));
  }
}

/* NaN-preserving math wrappers. Non-numeric arguments yield NULL, matching
** SQLite's built-in math functions. */
static int isMathNum(sqlite3_value *v){
  int t = sqlite3_value_type(v);
  return t==SQLITE_INTEGER || t==SQLITE_FLOAT || cypherIsNaN(v);
}

static void fnAbs(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  if( !isMathNum(argv[0]) ) return;
  if( sqlite3_value_type(argv[0])==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]);
    if( a==(-0x7fffffffffffffffLL-1) ){ overflow(ctx); return; }
    sqlite3_result_int64(ctx, a<0 ? -a : a);
  }else{
    cypherResultDouble(ctx, fabs(argDouble(argv[0])));
  }
}

static void fnSign(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  if( !isMathNum(argv[0]) ) return;
  if( cypherIsNaN(argv[0]) ){ cypherResultNaN(ctx); return; }
  if( sqlite3_value_type(argv[0])==SQLITE_INTEGER ){
    sqlite3_int64 a = sqlite3_value_int64(argv[0]);
    sqlite3_result_int64(ctx, a<0 ? -1 : a>0 ? 1 : 0);
  }else{
    double r = sqlite3_value_double(argv[0]);
    sqlite3_result_int64(ctx, r<0.0 ? -1 : r>0.0 ? 1 : 0);
  }
}

static void fnPow(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  if( !isMathNum(argv[0]) || !isMathNum(argv[1]) ) return;
  cypherResultDouble(ctx, pow(argDouble(argv[0]), argDouble(argv[1])));
}

static void fnAtan2(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  (void)argc;
  if( !isMathNum(argv[0]) || !isMathNum(argv[1]) ) return;
  cypherResultDouble(ctx, atan2(argDouble(argv[0]), argDouble(argv[1])));
}

static void fnRound(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  double r;
  if( !isMathNum(argv[0]) || (argc==2 && !isMathNum(argv[1])) ) return;
  r = argDouble(argv[0]);
  if( r!=r ){ cypherResultNaN(ctx); return; }
  if( argc==2 ){
    double p = argDouble(argv[1]);
    if( p!=p ){ cypherResultNaN(ctx); return; }
    if( p!=0.0 ){
      double s = pow(10.0, p);
      cypherResultDouble(ctx, round(r * s) / s);
      return;
    }
  }
  cypherResultDouble(ctx, round(r));
}

static void fnMath1(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int op = (int)(size_t)sqlite3_user_data(ctx);
  double r;
  (void)argc;
  if( !isMathNum(argv[0]) ) return;
  r = argDouble(argv[0]);
  if( r!=r ){ cypherResultNaN(ctx); return; }
  switch( op ){
    case 1: r = sqrt(r); break;
    case 2: r = exp(r); break;
    case 3: r = log(r); break;
    case 4: r = log10(r); break;
    case 5: r = sin(r); break;
    case 6: r = cos(r); break;
    case 7: r = tan(r); break;
    case 8: r = asin(r); break;
    case 9: r = acos(r); break;
    case 10: r = atan(r); break;
    case 11: r = r * (180.0 / 3.14159265358979323846); break;
    case 12: r = r * (3.14159265358979323846 / 180.0); break;
    case 13: r = ceil(r); break;
    case 14: r = floor(r); break;
  }
  cypherResultDouble(ctx, r);
}

/* ------------------------------------------------------------------ */
/* Types: valueType() and x IS :: TYPE                                  */
/* ------------------------------------------------------------------ */

/* The type name of a non-null value (without NOT NULL), in a fixed order
** used for unions: see aTypeOrder. */
static const char *const aTypeOrder[] = {
  "BOOLEAN", "STRING", "INTEGER", "FLOAT", "DATE", "LOCAL TIME", "ZONED TIME",
  "LOCAL DATETIME", "ZONED DATETIME", "DURATION", "POINT", "NODE", "RELATIONSHIP",
  "MAP", "LIST", "PATH", 0
};

static int typeIndex(CVal *v){
  switch( v->k ){
    case K_BOOL: return 0;
    case K_STRING: return 1;
    case K_NUM: return v->bInt ? 2 : 3;
    case K_TEMPORAL:
      switch( cypherTemporalTextRankN(v->z, v->n) ){
        case 1: return 8; case 2: return 7; case 3: return 4;
        case 4: return 6; case 5: return 5; default: return 9;
      }
    case K_NODE: return 11;
    case K_REL: return 12;
    case K_MAP: return 13;
    case K_LIST: return 14;
    case K_PATH: return 15;
  }
  return -1;
}

static void typeName(sqlite3_str *s, CVal *v, int bNotNull);

typedef struct TypeAcc TypeAcc;
struct TypeAcc { sqlite3_str *aSub[16]; int bNull; int nElem; int iDepth; };

static int typeAccElem(void *pArg, const char *z, int n){
  TypeAcc *a = (TypeAcc*)pArg;
  CVal e;
  int k;
  cvFromJson(&e, z, n);
  e.iDepth = a->iDepth+1;
  a->nElem++;
  if( e.k==K_NULL ){ a->bNull = 1; return 0; }
  k = typeIndex(&e);
  if( k<0 ) return 0;
  if( a->aSub[k]==0 ){
    a->aSub[k] = sqlite3_str_new(0);
    typeName(a->aSub[k], &e, 0);
  }
  return 0;
}

/* Append the type of v as valueType() names it; with bNotNull, followed
** by NOT NULL (an element's NOT NULL is decided by its list). */
static void typeName(sqlite3_str *s, CVal *v, int bNotNull){
  int k = typeIndex(v);
  if( v->k==K_NULL ){ sqlite3_str_appendall(s, "NULL"); return; }
  if( v->k==K_LIST && cvTooDeep(v) ){
    sqlite3_str_appendall(s, bNotNull ? "LIST<ANY> NOT NULL" : "LIST<ANY>");
    return;
  }
  if( v->k==K_LIST ){
    TypeAcc a;
    int i, nSub = 0;
    memset(&a, 0, sizeof(a));
    a.iDepth = v->iDepth;
    jArrayEach(v->z, v->z+v->n, typeAccElem, &a);
    sqlite3_str_appendall(s, "LIST<");
    for(i=0; i<16; i++){
      if( a.aSub[i] ){
        char *z = sqlite3_str_finish(a.aSub[i]);
        if( nSub++ ) sqlite3_str_appendall(s, " | ");
        sqlite3_str_appendall(s, z ? z : "");
        sqlite3_free(z);
      }
    }
    if( nSub==0 ) sqlite3_str_appendall(s, a.bNull ? "NULL" : "NOTHING");
    else if( !a.bNull ) sqlite3_str_appendall(s, " NOT NULL");
    sqlite3_str_appendall(s, bNotNull ? "> NOT NULL" : ">");
    return;
  }
  sqlite3_str_appendall(s, k>=0 ? aTypeOrder[k] : "ANY");
  if( bNotNull ) sqlite3_str_appendall(s, " NOT NULL");
}

static void fnValueType(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  sqlite3_str *s = sqlite3_str_new(sqlite3_context_db_handle(ctx));
  char *z;
  (void)argc;
  cvFromValue(&v, argv[0]);
  typeName(s, &v, 1);
  z = sqlite3_str_finish(s);
  if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
  sqlite3_result_text(ctx, z, -1, sqlite3_free);
}

/* Does v match the type spec z[0..n)? The spec, written by the parser, is
** a '|'-separated list of names from aTypeOrder (or ANY, NOTHING, NULL,
** PROPERTY VALUE, LIST<spec>), each followed by '!' if NOT NULL. */
static int typeMatch(CVal *v, const char *z, int n);

typedef struct ElemMatch ElemMatch;
struct ElemMatch { const char *z; int n; int bOk; int iDepth; };
static int elemMatch(void *pArg, const char *z, int n){
  ElemMatch *m = (ElemMatch*)pArg;
  CVal e;
  cvFromJson(&e, z, n);
  e.iDepth = m->iDepth+1;
  if( !typeMatch(&e, m->z, m->n) ){ m->bOk = 0; return 1; }
  return 0;
}

static int isPropertyValue(CVal *v){
  if( v->k==K_BOOL || v->k==K_STRING || v->k==K_NUM || v->k==K_TEMPORAL ) return 1;
  if( v->k==K_LIST ){
    TypeAcc a;
    int i, nSub = 0, bOk = 1;
    memset(&a, 0, sizeof(a));
    a.iDepth = v->iDepth;
    jArrayEach(v->z, v->z+v->n, typeAccElem, &a);
    for(i=0; i<16; i++){
      if( a.aSub[i] ){
        nSub++;
        if( i>9 ) bOk = 0;
        sqlite3_free(sqlite3_str_finish(a.aSub[i]));
      }
    }
    return bOk && nSub<=1 && !a.bNull;
  }
  return 0;
}

static int typeMatch(CVal *v, const char *z, int n){
  int i = 0;
  while( i<n ){
    int j = i, depth = 0, bNotNull, m;
    const char *zA;
    while( j<n && (depth>0 || z[j]!='|') ){
      if( z[j]=='<' ) depth++;
      if( z[j]=='>' ) depth--;
      j++;
    }
    zA = z+i; m = j-i;
    bNotNull = m>0 && zA[m-1]=='!';
    if( bNotNull ) m--;
    if( v->k==K_NULL ){
      if( !bNotNull && !(m==7 && memcmp(zA, "NOTHING", 7)==0) ) return 1;
    }else if( m==3 && memcmp(zA, "ANY", 3)==0 ){
      return 1;
    }else if( m==14 && memcmp(zA, "PROPERTY VALUE", 14)==0 ){
      if( isPropertyValue(v) ) return 1;
    }else if( m>5 && memcmp(zA, "LIST<", 5)==0 ){
      if( v->k==K_LIST && !cvTooDeep(v) ){
        ElemMatch em;
        em.z = zA+5; em.n = m-6; em.bOk = 1; em.iDepth = v->iDepth;
        jArrayEach(v->z, v->z+v->n, elemMatch, &em);
        if( em.bOk ) return 1;
      }
    }else{
      int k = typeIndex(v);
      if( k>=0 && (int)strlen(aTypeOrder[k])==m && memcmp(zA, aTypeOrder[k], m)==0 ) return 1;
    }
    i = j+1;
  }
  return 0;
}

static void fnIsType(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  const char *z = (const char*)sqlite3_value_text(argv[1]);
  (void)argc;
  if( z==0 ) return;
  cvFromValue(&v, argv[0]);
  resultBool(ctx, typeMatch(&v, z, (int)strlen(z)));
}

/* jArrayEach() callback: stop at, and count, an element that is a JSON
** object (a map, node, relationship or path). */
static int isJsonObject(void *pArg, const char *z, int n){
  const char *zEnd = z+n;
  z = jWs(z, zEnd);
  if( z<zEnd && *z=='{' && !jsonIsNaN(z, (int)(zEnd - z))
   && !cypherJsonIsTemporal(z, (int)(zEnd - z), 0, 0) ){ (*(int*)pArg)++; return 1; }
  return 0;
}

/* x as the value of SET n.key = x. A list of maps (or of nodes,
** relationships or paths) can never be a property value. */
static void fnPropValue(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  int nObj = 0;
  (void)argc;
  if( resultJsonExact(ctx, argv[0]) ) return;
  cvFromValue(&v, argv[0]);
  if( v.k==K_LIST ) jArrayEach(v.z, v.z+v.n, isJsonObject, &nObj);
  if( nObj ){
    typeError(ctx, "a property value cannot be a list of maps, nodes, relationships or paths");
    return;
  }
  sqlite3_result_value(ctx, argv[0]);
  if( sqlite3_value_subtype(argv[0]) ){
    sqlite3_result_subtype(ctx, sqlite3_value_subtype(argv[0]));
  }
}

/* isEmpty(list | map | string) */
static void fnIsEmpty(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  CVal v;
  (void)argc;
  cvFromValue(&v, argv[0]);
  switch( v.k ){
    case K_NULL: return;
    case K_LIST: resultBool(ctx, jArrayEach(v.z, v.z+v.n, 0, 0)==0); return;
    case K_MAP: {
      const char *p = jWs(v.z+1, v.z+v.n);
      resultBool(ctx, p<v.z+v.n && *p=='}');
      return;
    }
    case K_STRING:
      resultBool(ctx, v.bJsonStr ? v.n<=2 : v.n==0);
      return;
  }
  typeError(ctx, "isEmpty() expects a list, a map or a string");
}

static void fnCot(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  double r;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( !numArgs(ctx, argv, 1, "cot()") ) return;
  r = argDouble(argv[0]);
  cypherResultDouble(ctx, cos(r)/sin(r));
}

static void fnIsNaN(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  double r;
  (void)argc;
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( cypherIsNaN(argv[0]) ){ resultBool(ctx, 1); return; }
  if( !numArgs(ctx, argv, 1, "isNaN()") ) return;
  r = sqlite3_value_double(argv[0]);
  resultBool(ctx, r!=r);
}

/* ------------------------------------------------------------------ */
/* cypher_del_each(packed_val): single-pass DELETE target extractor     */
/* ------------------------------------------------------------------ */

typedef struct DelItem DelItem;
struct DelItem {
  int kind;          /* 1 = node, 2 = relationship */
  sqlite3_int64 id;
};

typedef struct DelCursor DelCursor;
struct DelCursor {
  sqlite3_vtab_cursor base;
  DelItem aSmall[8]; /* inline buffer: zero malloc for nodes, rels, short paths */
  DelItem *aItem;
  int nItem;
  int nAlloc;
  int iCur;
  int bOom;
};

static void delAppend(DelCursor *c, int kind, sqlite3_int64 id){
  if( c->bOom ) return;
  if( c->nItem>=c->nAlloc ){
    int nNew = c->nAlloc*2;
    DelItem *a;
    if( c->aItem==c->aSmall ){
      a = (DelItem*)sqlite3_malloc64((sqlite3_uint64)nNew * sizeof(DelItem));
      if( a ) memcpy(a, c->aSmall, (size_t)c->nItem * sizeof(DelItem));
    }else{
      a = (DelItem*)sqlite3_realloc64(c->aItem, (sqlite3_uint64)nNew * sizeof(DelItem));
    }
    if( a==0 ){ c->bOom = 1; return; }
    c->aItem = a;
    c->nAlloc = nNew;
  }
  c->aItem[c->nItem].kind = kind;
  c->aItem[c->nItem].id = id;
  c->nItem++;
}

typedef struct DelPathArg DelPathArg;
struct DelPathArg { DelCursor *c; int kind; };

static int delPathElem(void *pArg, const char *z, int n){
  DelPathArg *pa = (DelPathArg*)pArg;
  const char *zv; int nv;
  if( jObjectGet(z, z+n, "_id", 3, &zv, &nv) ){
    sqlite3_int64 id; double r;
    if( cypherJsonNumber(zv, nv, &id, &r) ){
      delAppend(pa->c, pa->kind, id);
    }
  }
  return pa->c->bOom;
}

static int delTypeError(sqlite3_vtab *v, const char *zType){
  sqlite3_free(v->zErrMsg);
  v->zErrMsg = sqlite3_mprintf(
    "TypeError: DELETE expects a node, relationship or path, but got %s", zType);
  return v->zErrMsg ? SQLITE_ERROR : SQLITE_NOMEM;
}

static int delConnect(sqlite3 *db, void *pAux, int argc, const char *const *argv,
                      sqlite3_vtab **ppVtab, char **pzErr){
  sqlite3_vtab *v;
  int rc;
  (void)pAux; (void)argc; (void)argv; (void)pzErr;
  sqlite3_vtab_config(db, SQLITE_VTAB_INNOCUOUS);
  rc = sqlite3_declare_vtab(db, "CREATE TABLE x(kind INTEGER, id INTEGER, _v HIDDEN)");
  if( rc!=SQLITE_OK ) return rc;
  v = (sqlite3_vtab*)sqlite3_malloc(sizeof(*v));
  if( v==0 ) return SQLITE_NOMEM;
  memset(v, 0, sizeof(*v));
  *ppVtab = v;
  return SQLITE_OK;
}

static int delDisconnect(sqlite3_vtab *pVtab){
  sqlite3_free(pVtab);
  return SQLITE_OK;
}

static int delBestIndex(sqlite3_vtab *pVtab, sqlite3_index_info *p){
  int i, iCol = -1;
  (void)pVtab;
  for(i=0; i<p->nConstraint; i++){
    const struct sqlite3_index_constraint *c = &p->aConstraint[i];
    if( c->iColumn==2 && c->op==SQLITE_INDEX_CONSTRAINT_EQ ){
      if( !c->usable ) return SQLITE_CONSTRAINT;
      iCol = i;
    }
  }
  if( iCol<0 ) return SQLITE_CONSTRAINT;
  p->aConstraintUsage[iCol].argvIndex = 1;
  p->aConstraintUsage[iCol].omit = 1;
  p->estimatedCost = 2.0;
  p->estimatedRows = 1;
  return SQLITE_OK;
}

static int delOpen(sqlite3_vtab *pVtab, sqlite3_vtab_cursor **ppCur){
  DelCursor *c = (DelCursor*)sqlite3_malloc(sizeof(*c));
  (void)pVtab;
  if( c==0 ) return SQLITE_NOMEM;
  memset(c, 0, sizeof(*c));
  c->aItem = c->aSmall;
  c->nAlloc = (int)(sizeof(c->aSmall)/sizeof(c->aSmall[0]));
  *ppCur = &c->base;
  return SQLITE_OK;
}

static int delClose(sqlite3_vtab_cursor *pCur){
  DelCursor *c = (DelCursor*)pCur;
  if( c->aItem && c->aItem!=c->aSmall ) sqlite3_free(c->aItem);
  sqlite3_free(c);
  return SQLITE_OK;
}

static int delFilter(sqlite3_vtab_cursor *pCur, int idxNum, const char *idxStr,
                     int argc, sqlite3_value **argv){
  DelCursor *c = (DelCursor*)pCur;
  sqlite3_vtab *v = pCur->pVtab;
  int vtype;
  (void)idxNum; (void)idxStr;
  c->nItem = 0;
  c->iCur = 0;
  c->bOom = 0;
  if( argc<1 ) return SQLITE_OK;
  vtype = sqlite3_value_type(argv[0]);
  if( vtype==SQLITE_NULL ) return SQLITE_OK;
  if( vtype==SQLITE_TEXT ){
    const char *z = (const char*)sqlite3_value_text(argv[0]);
    int n = sqlite3_value_bytes(argv[0]);
    const char *zs;
    int ns;
    if( z==0 ) return SQLITE_NOMEM;
    if( n==1 && z[0]=='N' ) return delTypeError(v, "FLOAT NOT NULL");
    if( n>0 && z[0]=='S' ) return delTypeError(v, "STRING NOT NULL");
    static const char *const azTRank[] = {
      "DURATION NOT NULL", "ZONED DATETIME NOT NULL", "LOCAL DATETIME NOT NULL",
      "DATE NOT NULL", "ZONED TIME NOT NULL", "LOCAL TIME NOT NULL", "DURATION NOT NULL"
    };
    if( n>0 && z[0]=='T' ){
      int rk = cypherTemporalTextRank(z+1);
      return delTypeError(v, (rk>=1 && rk<=6) ? azTRank[rk] : "DURATION NOT NULL");
    }
    zs = z; ns = n;
    while( ns>0 && (zs[0]==' '||zs[0]=='\n'||zs[0]=='\t'||zs[0]=='\r') ){ zs++; ns--; }
    if( ns>0 && zs[0]=='{' ){
      int k;
      const char *zt; int nt;
      if( cypherJsonIsTemporal(zs, ns, &zt, &nt) ){
        int rk = cypherTemporalTextRankN(zt, nt);
        return delTypeError(v, (rk>=1 && rk<=6) ? azTRank[rk] : "DURATION NOT NULL");
      }
      if( jsonIsNaN(zs, ns) ) return delTypeError(v, "FLOAT NOT NULL");
      k = jsonObjectKind(zs, ns);
      if( k==K_NODE || k==K_REL ){
        const char *zv; int nv;
        if( jObjectGet(zs, zs+ns, "_id", 3, &zv, &nv) ){
          sqlite3_int64 id; double r;
          if( cypherJsonNumber(zv, nv, &id, &r) ){
            delAppend(c, k==K_NODE ? 1 : 2, id);
          }
        }
        return c->bOom ? SQLITE_NOMEM : SQLITE_OK;
      }
      if( k==K_PATH ){
        const char *zv; int nv;
        if( jObjectGet(zs, zs+ns, "_nodes", 6, &zv, &nv) ){
          DelPathArg pa;
          pa.c = c; pa.kind = 1;
          jArrayEach(zv, zv+nv, delPathElem, &pa);
        }
        if( !c->bOom && jObjectGet(zs, zs+ns, "_rels", 5, &zv, &nv) ){
          DelPathArg pa;
          pa.c = c; pa.kind = 2;
          jArrayEach(zv, zv+nv, delPathElem, &pa);
        }
        return c->bOom ? SQLITE_NOMEM : SQLITE_OK;
      }
      return delTypeError(v, "MAP NOT NULL");
    }
    if( ns==4 && memcmp(zs, "null", 4)==0 ) return SQLITE_OK;
    if( (ns==4 && memcmp(zs, "true", 4)==0) || (ns==5 && memcmp(zs, "false", 5)==0) ){
      return delTypeError(v, "BOOLEAN NOT NULL");
    }
    if( ns>0 && zs[0]=='[' ){
      CVal cv;
      sqlite3_str *s = sqlite3_str_new(0);
      char *zType;
      int rc;
      cvFromJson(&cv, zs, ns);
      typeName(s, &cv, 1);
      zType = sqlite3_str_finish(s);
      if( zType==0 ) return SQLITE_NOMEM;
      rc = delTypeError(v, zType);
      sqlite3_free(zType);
      return rc;
    }
    if( ns>0 ){
      CVal cv;
      cvFromJson(&cv, zs, ns);
      if( cv.k==K_NUM ) return delTypeError(v, cv.bInt ? "INTEGER NOT NULL" : "FLOAT NOT NULL");
    }
    return delTypeError(v, "STRING NOT NULL");
  }
  if( vtype==SQLITE_INTEGER ) return delTypeError(v, "INTEGER NOT NULL");
  if( vtype==SQLITE_FLOAT ) return delTypeError(v, "FLOAT NOT NULL");
  return delTypeError(v, "ANY NOT NULL");
}

static int delNext(sqlite3_vtab_cursor *pCur){
  ((DelCursor*)pCur)->iCur++;
  return SQLITE_OK;
}

static int delEof(sqlite3_vtab_cursor *pCur){
  DelCursor *c = (DelCursor*)pCur;
  return c->iCur >= c->nItem;
}

static int delColumn(sqlite3_vtab_cursor *pCur, sqlite3_context *ctx, int i){
  DelCursor *c = (DelCursor*)pCur;
  if( i==0 ) sqlite3_result_int(ctx, c->aItem[c->iCur].kind);
  else if( i==1 ) sqlite3_result_int64(ctx, c->aItem[c->iCur].id);
  return SQLITE_OK;
}

static int delRowid(sqlite3_vtab_cursor *pCur, sqlite3_int64 *pRowid){
  *pRowid = ((DelCursor*)pCur)->iCur + 1;
  return SQLITE_OK;
}

static const sqlite3_module delModule = {
  0, 0, delConnect, delBestIndex, delDisconnect, 0,
  delOpen, delClose, delFilter, delNext, delEof,
  delColumn, delRowid,
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
};

int cypherValuesRegister(sqlite3 *db){
  static const struct {
    const char *zName;
    int nArg;
    int flags;
    void (*x)(sqlite3_context*, int, sqlite3_value**);
  } aFunc[] = {
#define DET (SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS)
#define SUB (SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE)
    { "cypher_get",      2, DET|SQLITE_RESULT_SUBTYPE, fnGet },
    { "cypher_get",      3, DET|SQLITE_RESULT_SUBTYPE, fnGet },
    { "cypher_value",    1, DET|SQLITE_RESULT_SUBTYPE, fnValue },
    { "cypher_pack",     1, DET|SQLITE_SUBTYPE, fnPack },
    { "cypher_unpack",   1, DET|SQLITE_RESULT_SUBTYPE, fnUnpack },
    { "cypher_jval",     1, DET|SUB, fnJval },
    { "cypher_out",      1, DET|SUB, fnOut },
    { "cypher_elem",     2, DET|SUB, fnElem },
    { "cypher_jelem",    2, DET|SUB, fnJElem },
    { "cypher_getv",     2, DET|SUB, fnGetv },
    { "cypher_labels_of", 1, DET|SUB, fnNodeLabels },
    { "cypher_type_of",   1, DET|SUB, fnRelType },
    { "cypher_match_labels", 1, DET|SUB, fnMatchLabels },
    { "cypher_has_label", 2, DET, fnHasLabel },
    { "cypher_index",    2, DET|SUB, fnIndex },
    { "cypher_slice",    2, DET|SUB, fnSlice },
    { "cypher_slice",    3, DET|SUB, fnSlice },
    { "cypher_bool",     1, DET|SQLITE_RESULT_SUBTYPE, fnBool },
    { "cypher_truthy",   1, DET, fnTruthy },
    { "cypher_eq",       2, DET|SQLITE_SUBTYPE, fnEq },
    { "cypher_idkey",    1, DET|SQLITE_SUBTYPE, fnIdKey },
    { "cypher_cmp",      2, DET|SQLITE_SUBTYPE, fnCmp },
    { "cypher_cmp",      3, DET|SQLITE_SUBTYPE, fnCmp },
    { "cypher_isnum",    1, DET|SQLITE_SUBTYPE, fnIsNum },
    { "cypher_isnum",    2, DET|SQLITE_SUBTYPE, fnIsNum },
    { "cypher_isstr",    1, DET|SQLITE_SUBTYPE, fnIsStr },
    { "cypher_in",       2, DET|SQLITE_SUBTYPE, fnIn },
    { "cypher_typerank", 1, DET|SQLITE_SUBTYPE, fnTypeRank },
    { "cypher_eqkey",    1, DET|SQLITE_SUBTYPE, fnEqKey },
    { "cypher_sortkey",  1, DET|SQLITE_SUBTYPE, fnSortKey },
    { "cypher_orderkey", 1, DET|SQLITE_SUBTYPE, fnOrderKey },
    { "cypher_properties", 1, DET|SUB, fnProperties },
    { "cypher_idlist",   2, DET|SQLITE_RESULT_SUBTYPE, fnIdList },
    { "cypher_paths_disjoint", 2, DET, fnPathsDisjoint },
    { "cypher_length",   1, DET|SQLITE_SUBTYPE, fnLength },
    { "cypher_fraction", 1, DET|SQLITE_SUBTYPE, fnFraction },
    { "cypher_sub",      2, DET|SUB, fnSub },
    { "cypher_mul",      2, DET|SUB, fnMul },
    { "cypher_div",      2, DET|SUB, fnDiv },
    { "cypher_mod",      2, DET|SUB, fnMod },
    { "cypher_neg",      1, DET|SUB, fnNeg },
    { "cypher_abs",      1, DET|SUB, fnAbs },
    { "cypher_sign",     1, DET|SUB, fnSign },
    { "cypher_pow",      2, DET|SUB, fnPow },
    { "cypher_atan2",    2, DET|SUB, fnAtan2 },
    { "cypher_round",    1, DET|SUB, fnRound },
    { "cypher_round",    2, DET|SUB, fnRound },
    { "cypher_valuetype", 1, DET|SQLITE_SUBTYPE, fnValueType },
    { "cypher_istype",   2, DET|SUB, fnIsType },
    { "cypher_isempty",  1, DET|SUB, fnIsEmpty },
    { "cypher_propvalue", 1, DET|SUB, fnPropValue },
    { "cypher_cot",      1, DET|SUB, fnCot },
    { "cypher_isnan",    1, DET|SUB, fnIsNaN },
#undef DET
#undef SUB
  };
  static const struct {
    const char *zName;
    int op;
  } aMath1[] = {
    { "cypher_sqrt",    1 }, { "cypher_exp",     2 }, { "cypher_ln",      3 },
    { "cypher_log10",   4 }, { "cypher_sin",     5 }, { "cypher_cos",     6 },
    { "cypher_tan",     7 }, { "cypher_asin",    8 }, { "cypher_acos",    9 },
    { "cypher_atan",   10 }, { "cypher_degrees", 11 }, { "cypher_radians", 12 },
    { "cypher_ceil",   13 }, { "cypher_floor",  14 },
  };
  int i, rc;
  for(i=0; i<(int)(sizeof(aFunc)/sizeof(aFunc[0])); i++){
    rc = sqlite3_create_function(db, aFunc[i].zName, aFunc[i].nArg, aFunc[i].flags,
                                 0, aFunc[i].x, 0, 0);
    if( rc!=SQLITE_OK ) return rc;
  }
  for(i=0; i<(int)(sizeof(aMath1)/sizeof(aMath1[0])); i++){
    rc = sqlite3_create_function(db, aMath1[i].zName, 1,
            SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE,
            (void*)(size_t)aMath1[i].op, fnMath1, 0, 0);
    if( rc!=SQLITE_OK ) return rc;
  }
  rc = sqlite3_create_function(db, "cypher_min", 1,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, 0, 0, minMaxStep, minMaxFinal);
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_max", 1,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, (void*)1, 0, minMaxStep, minMaxFinal);
  }
  if( rc!=SQLITE_OK ) return rc;
  rc = sqlite3_create_function(db, "cypher_stdev", 1,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, 0, 0, stdevStep, stdevFinal);
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_stdevp", 1,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, (void*)1, 0, stdevStep, stdevFinal);
  }
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_percentile_disc", 2,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, 0, 0, pctStep, pctFinal);
  }
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_percentile_cont", 2,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, 0, 0, pctStep, pctContFinal);
  }
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_sum", 1,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, 0, 0, cySumStep, cySumFinal);
  }
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_function(db, "cypher_avg", 1,
          SQLITE_UTF8|SQLITE_INNOCUOUS|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE, 0, 0, cySumStep, cyAvgFinal);
  }
  if( rc==SQLITE_OK ){
    static const char *const azQuant[] = {
      "cypher_all", "cypher_any", "cypher_none", "cypher_single"
    };
    static const char *const azQuantV[] = {
      "cypher_all_v", "cypher_any_v", "cypher_none_v", "cypher_single_v"
    };
    for(i=0; i<4 && rc==SQLITE_OK; i++){
      rc = sqlite3_create_function(db, azQuant[i], 1,
              SQLITE_UTF8|SQLITE_INNOCUOUS, (void*)(size_t)i, 0, quantStep, quantFinal);
      if( rc==SQLITE_OK ){
        rc = sqlite3_create_function(db, azQuantV[i], -1,
                SQLITE_UTF8|SQLITE_DETERMINISTIC|SQLITE_INNOCUOUS,
                (void*)(size_t)i, fnQuantArgs, 0, 0);
      }
    }
  }
  if( rc==SQLITE_OK ){
    rc = sqlite3_create_module(db, "cypher_del_each", &delModule, 0);
  }
  return rc;
}
