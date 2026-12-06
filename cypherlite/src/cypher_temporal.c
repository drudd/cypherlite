/*
** Cypherlite: Cypher's temporal types.
**
** A temporal value is its canonical ISO 8601 text, as openCypher prints it,
** with the SQL subtype 'T' while it is passed between functions:
**
**   date           2015-07-21
**   localtime      21:40:32.142
**   time           21:40:32.142+01:00
**   localdatetime  2015-07-21T21:40:32.142
**   datetime       2015-07-21T21:40:32.142+01:00   (optionally [Zone/Name])
**   duration       P1Y2M10DT12H45M30.5S
**
** The type follows from the text, so a temporal value read back from a
** property (where it is stored as a string) or from a subquery column is
** still understood by the functions here, by component access (d.year) and
** by arithmetic. Times and datetimes keep a fixed UTC offset; a named time
** zone is kept and printed when the text gives its offset, but zone rules
** are not available, so a zone name without an offset is an error.
**
** SQL functions (registered by cypherTemporalRegister):
**   cypher_temporal(type [, x])            constructors: date(x), time(x), ...
**   cypher_truncate(type, unit, x [, map]) date.truncate(...) etc.
**   cypher_temporal_between(kind, a, b)    duration.between/inMonths/inDays/inSeconds
**   cypher_temporal_epoch(seconds, nanos)  datetime.fromepoch(); millis: fromepochmillis
*/
#include "cypherInt.h"
#include "sqlite3.h"
#include <string.h>
#include <stdlib.h>
#include <ctype.h>
#include <math.h>

#define NANOS_PER_DAY 86400000000000LL

#define T_DATE  1
#define T_LTIME 2
#define T_TIME  3
#define T_LDT   4
#define T_DT    5
#define T_DUR   6

typedef sqlite3_int64 i64;

typedef struct TV TV;
struct TV {
  int eType;
  i64 days;          /* date part: days since 1970-01-01 */
  i64 nanos;         /* time part: nanoseconds since midnight (local) */
  int offset;        /* TIME, DT: seconds east of UTC */
  char zZone[64];    /* DT: zone name, or "" */
  /* T_DUR */
  i64 months, ddays, secs;
  i64 nsec;          /* same sign as secs once normalized */
};

/* ------------------------------------------------------------------ */
/* Calendar                                                             */
/* ------------------------------------------------------------------ */

static i64 daysFromCivil(i64 y, int m, int d){
  i64 era, doe;
  unsigned yoe, doy;
  y -= m<=2;
  era = (y>=0 ? y : y-399) / 400;
  yoe = (unsigned)(y - era*400);
  doy = (unsigned)((153*(m + (m>2 ? -3 : 9)) + 2)/5 + d-1);
  doe = (i64)yoe*365 + yoe/4 - yoe/100 + doy;
  return era*146097 + doe - 719468;
}

static void civilFromDays(i64 z, i64 *py, int *pm, int *pd){
  i64 era, y;
  unsigned doe, yoe, doy, mp, d, m;
  z += 719468;
  era = (z>=0 ? z : z-146096) / 146097;
  doe = (unsigned)(z - era*146097);
  yoe = (doe - doe/1460 + doe/36524 - doe/146096) / 365;
  y = (i64)yoe + era*400;
  doy = doe - (365*yoe + yoe/4 - yoe/100);
  mp = (5*doy + 2)/153;
  d = doy - (153*mp + 2)/5 + 1;
  m = mp<10 ? mp+3 : mp-9;
  *py = y + (m<=2);
  *pm = (int)m;
  *pd = (int)d;
}

static int isLeap(i64 y){ return (y%4==0 && y%100!=0) || y%400==0; }
static int daysInMonth(i64 y, int m){
  static const int a[] = {31,28,31,30,31,30,31,31,30,31,30,31};
  return m==2 && isLeap(y) ? 29 : a[m-1];
}
/* ISO day of week, Monday = 1 */
static int dayOfWeek(i64 days){ return (int)(((days % 7) + 7 + 3) % 7) + 1; }

static void isoWeek(i64 days, i64 *pWeekYear, int *pWeek){
  i64 thu = days - (dayOfWeek(days)-1) + 3;
  i64 y; int m, d;
  civilFromDays(thu, &y, &m, &d);
  *pWeekYear = y;
  *pWeek = (int)((thu - daysFromCivil(y, 1, 1)) / 7) + 1;
}
static i64 weekStart(i64 weekYear){
  i64 jan4 = daysFromCivil(weekYear, 1, 4);
  return jan4 - (dayOfWeek(jan4)-1);
}

static i64 floorDiv(i64 a, i64 b){ i64 q = a/b; if( (a%b!=0) && ((a<0)!=(b<0)) ) q--; return q; }
static i64 floorMod(i64 a, i64 b){ return a - floorDiv(a,b)*b; }

/* Shift local time by a UTC offset without flattening the date into
** nanoseconds. Even year 0001 is outside a signed 64-bit nanosecond epoch. */
static void shiftTime(TV *t, int seconds){
  i64 nanos = t->nanos + (i64)seconds*1000000000LL;
  t->days += floorDiv(nanos, NANOS_PER_DAY);
  t->nanos = floorMod(nanos, NANOS_PER_DAY);
}

/* ------------------------------------------------------------------ */
/* Formatting                                                           */
/* ------------------------------------------------------------------ */

static void fmtDate(sqlite3_str *s, i64 days){
  i64 y; int m, d;
  civilFromDays(days, &y, &m, &d);
  if( y>9999 ) sqlite3_str_appendf(s, "+%lld", y);
  else if( y<0 ) sqlite3_str_appendf(s, "-%04lld", -y);
  else sqlite3_str_appendf(s, "%04lld", y);
  sqlite3_str_appendf(s, "-%02d-%02d", m, d);
}

/* Java's LocalTime.toString(): seconds only when not zero, fractions in
** groups of three digits. */
static void fmtTime(sqlite3_str *s, i64 nanos){
  int h = (int)(nanos / 3600000000000LL);
  int mi = (int)(nanos / 60000000000LL % 60);
  int se = (int)(nanos / 1000000000LL % 60);
  int ns = (int)(nanos % 1000000000LL);
  sqlite3_str_appendf(s, "%02d:%02d", h, mi);
  if( se || ns ){
    sqlite3_str_appendf(s, ":%02d", se);
    if( ns ){
      if( ns%1000000==0 ) sqlite3_str_appendf(s, ".%03d", ns/1000000);
      else if( ns%1000==0 ) sqlite3_str_appendf(s, ".%06d", ns/1000);
      else sqlite3_str_appendf(s, ".%09d", ns);
    }
  }
}

static void fmtOffset(sqlite3_str *s, int off){
  int a = off<0 ? -off : off;
  if( off==0 ){ sqlite3_str_appendchar(s, 1, 'Z'); return; }
  sqlite3_str_appendf(s, "%c%02d:%02d", off<0 ? '-' : '+', a/3600, a/60%60);
  if( a%60 ) sqlite3_str_appendf(s, ":%02d", a%60);
}

static void normDuration(TV *t){
  /* seconds and nanoseconds with the same sign */
  i64 total_s = t->secs + t->nsec/1000000000LL;
  i64 ns = t->nsec % 1000000000LL;
  if( total_s>0 && ns<0 ){ total_s--; ns += 1000000000LL; }
  if( total_s<0 && ns>0 ){ total_s++; ns -= 1000000000LL; }
  t->secs = total_s;
  t->nsec = ns;
}

static void fmtDuration(sqlite3_str *s, TV *t){
  i64 y = t->months/12, mo = t->months%12;
  i64 h, mi, se;
  int bTime;
  normDuration(t);
  h = t->secs/3600; mi = t->secs/60%60; se = t->secs%60;
  sqlite3_str_appendchar(s, 1, 'P');
  if( y ) sqlite3_str_appendf(s, "%lldY", y);
  if( mo ) sqlite3_str_appendf(s, "%lldM", mo);
  if( t->ddays ) sqlite3_str_appendf(s, "%lldD", t->ddays);
  bTime = h || mi || se || t->nsec;
  if( bTime || (!y && !mo && !t->ddays) ){
    sqlite3_str_appendchar(s, 1, 'T');
    if( h ) sqlite3_str_appendf(s, "%lldH", h);
    if( mi ) sqlite3_str_appendf(s, "%lldM", mi);
    if( se || t->nsec || !bTime ){
      if( t->nsec ){
        char buf[16];
        i64 ans = t->nsec<0 ? -t->nsec : t->nsec;
        int k;
        sqlite3_snprintf(sizeof(buf), buf, "%09lld", ans);
        for(k=8; k>0 && buf[k]=='0'; k--) buf[k] = 0;
        if( se==0 && t->nsec<0 ) sqlite3_str_appendall(s, "-0");
        else sqlite3_str_appendf(s, "%lld", se);
        sqlite3_str_appendf(s, ".%sS", buf);
      }else{
        sqlite3_str_appendf(s, "%lldS", se);
      }
    }
  }
}

static char *tvToText(TV *t){
  sqlite3_str *s = sqlite3_str_new(0);
  switch( t->eType ){
    case T_DATE:  fmtDate(s, t->days); break;
    case T_LTIME: fmtTime(s, t->nanos); break;
    case T_TIME:  fmtTime(s, t->nanos); fmtOffset(s, t->offset); break;
    case T_LDT:   fmtDate(s, t->days); sqlite3_str_appendchar(s, 1, 'T'); fmtTime(s, t->nanos); break;
    case T_DT:
      fmtDate(s, t->days); sqlite3_str_appendchar(s, 1, 'T'); fmtTime(s, t->nanos);
      fmtOffset(s, t->offset);
      if( t->zZone[0] ) sqlite3_str_appendf(s, "[%s]", t->zZone);
      break;
    case T_DUR: fmtDuration(s, t); break;
  }
  return sqlite3_str_finish(s);
}

static void resultTv(sqlite3_context *ctx, TV *t){
  char *z = tvToText(t);
  if( z==0 ){ sqlite3_result_error_nomem(ctx); return; }
  sqlite3_result_text(ctx, z, -1, sqlite3_free);
  sqlite3_result_subtype(ctx, CYPHER_TEMPORAL_SUBTYPE);
}

/* ------------------------------------------------------------------ */
/* Parsing text                                                         */
/* ------------------------------------------------------------------ */

static int digits(const char **pz, int nMin, int nMax, i64 *pv){
  const char *z = *pz;
  int n = 0;
  i64 v = 0;
  while( n<nMax && isdigit((unsigned char)z[n]) ){ v = v*10 + (z[n]-'0'); n++; }
  if( n<nMin ) return 0;
  *pz = z+n;
  *pv = v;
  return n;
}

/* date: YYYY-MM-DD, YYYYMMDD, YYYY-MM, YYYYMM, YYYY-Www-D, YYYYWwwD,
** YYYY-Www, YYYY-DDD, YYYYDDD, YYYY (with an optional sign for big years) */
static int parseDatePart(const char **pz, i64 *pDays){
  const char *z = *pz;
  i64 y, a, b;
  int neg = 0, n;
  if( *z=='+' || *z=='-' ){ neg = *z=='-'; z++; n = digits(&z, 4, 9, &y); }
  else n = digits(&z, 4, 4, &y);
  if( n==0 ) return 0;
  if( neg ) y = -y;
  if( *z=='-' && z[1]=='W' ){ z += 2; goto week; }
  if( *z=='W' ){ z++; goto week; }
  if( *z=='-' ){
    const char *z2 = z+1;
    int k = digits(&z2, 2, 3, &a);
    if( k==3 ){                       /* ordinal */
      if( a<1 || a>(isLeap(y)?366:365) ) return 0;
      *pDays = daysFromCivil(y,1,1) + a - 1;
      *pz = z2;
      return 1;
    }
    if( k!=2 || a<1 || a>12 ) return 0;
    z = z2;
    if( *z=='-' ){
      z++;
      if( digits(&z, 2, 2, &b)==0 || b<1 || b>daysInMonth(y,(int)a) ) return 0;
    }else b = 1;
    *pDays = daysFromCivil(y, (int)a, (int)b);
    *pz = z;
    return 1;
  }
  if( isdigit((unsigned char)*z) ){
    const char *z2 = z;
    int k = digits(&z2, 2, 4, &a);
    if( k==3 ){
      if( a<1 || a>(isLeap(y)?366:365) ) return 0;
      *pDays = daysFromCivil(y,1,1) + a - 1;
      *pz = z2;
      return 1;
    }
    if( k==4 ){
      b = a%100; a = a/100;
      if( a<1 || a>12 || b<1 || b>daysInMonth(y,(int)a) ) return 0;
      *pDays = daysFromCivil(y,(int)a,(int)b);
      *pz = z2;
      return 1;
    }
    if( k==2 ){
      if( a<1 || a>12 ) return 0;
      *pDays = daysFromCivil(y,(int)a,1);
      *pz = z2;
      return 1;
    }
    return 0;
  }
  *pDays = daysFromCivil(y,1,1);
  *pz = z;
  return 1;
week:
  if( digits(&z, 2, 2, &a)==0 || a<1 || a>53 ) return 0;
  b = 1;
  if( *z=='-' ){ z++; if( digits(&z,1,1,&b)==0 ) return 0; }
  else if( isdigit((unsigned char)*z) ){ if( digits(&z,1,1,&b)==0 ) return 0; }
  if( b<1 || b>7 ) return 0;
  *pDays = weekStart(y) + (a-1)*7 + (b-1);
  *pz = z;
  return 1;
}

/* time: HH[:MM[:SS[.fff]]] or HH[MM[SS[.fff]]] */
static int parseTimePart(const char **pz, i64 *pNanos){
  const char *z = *pz;
  i64 h, m = 0, s = 0, ns = 0;
  int bColon;
  if( digits(&z, 2, 2, &h)==0 || h>23 ) return 0;
  bColon = *z==':';
  if( bColon ) z++;
  if( digits(&z, 2, 2, &m) ){
    if( m>59 ) return 0;
    if( bColon ? *z==':' : isdigit((unsigned char)*z) ){
      if( bColon ) z++;
      if( digits(&z, 2, 2, &s)==0 || s>59 ) return 0;
      if( *z=='.' || *z==',' ){
        int k = 0;
        z++;
        while( isdigit((unsigned char)*z) ){
          if( k<9 ){ ns = ns*10 + (*z-'0'); k++; }
          z++;
        }
        if( k==0 ) return 0;
        while( k<9 ){ ns *= 10; k++; }
      }
    }
  }else if( bColon ) return 0;
  *pNanos = ((h*60 + m)*60 + s)*1000000000LL + ns;
  *pz = z;
  return 1;
}

/* Z, +HH, +HHMM, +HH:MM; returns 1 and the offset, 0 if none */
static int parseOffset(const char **pz, int *pOff){
  const char *z = *pz;
  i64 h, m = 0;
  int sign;
  if( *z=='Z' ){ *pOff = 0; *pz = z+1; return 1; }
  if( *z!='+' && *z!='-' ) return 0;
  sign = *z=='-' ? -1 : 1;
  z++;
  if( digits(&z, 2, 2, &h)==0 ) return -1;
  if( *z==':' ) z++;
  digits(&z, 2, 2, &m);
  if( h>18 || m>59 ) return -1;
  *pOff = sign * (int)(h*3600 + m*60);
  *pz = z;
  return 1;
}

static int zoneOffset(const char *zZone, int *pOff){
  if( sqlite3_stricmp(zZone, "UTC")==0 || sqlite3_stricmp(zZone, "GMT")==0
   || strcmp(zZone, "Z")==0 || sqlite3_stricmp(zZone, "Etc/UTC")==0 ){
    *pOff = 0;
    return 1;
  }
  {
    const char *z = zZone;
    if( parseOffset(&z, pOff)==1 && *z==0 ) return 1;
  }
  return 0;
}

static char *parseDuration(const char *z, TV *t);

/* Parse the text of any temporal value; eHint = the type wanted (0: any).
** Returns 0 on success, else an error message (static). */
static const char *parseText(const char *zIn, int eHint, TV *t){
  const char *z = zIn;
  i64 days = 0, nanos = 0;
  int off = 0, bOff = 0, bDate = 0, bTime = 0;
  memset(t, 0, sizeof(*t));
  while( isspace((unsigned char)*z) ) z++;
  if( *z=='P' || (*z=='-' && z[1]=='P') ){
    if( parseDuration(z, t) ) return "invalid duration";
    t->eType = T_DUR;
    return eHint==0 || eHint==T_DUR ? 0 : "a duration is not a point in time";
  }
  if( eHint==T_DUR ) return "invalid duration";
  /* time only? HH:MM... (a date starts with 4 digits and no ':' at [2]) */
  if( isdigit((unsigned char)z[0]) && isdigit((unsigned char)z[1])
   && (z[2]==':' || (eHint==T_LTIME || eHint==T_TIME)) ){
    if( !parseTimePart(&z, &nanos) ) return "invalid time";
    bTime = 1;
  }else{
    if( !parseDatePart(&z, &days) ) return "invalid date";
    bDate = 1;
    if( *z=='T' ){
      z++;
      if( !parseTimePart(&z, &nanos) ) return "invalid time";
      bTime = 1;
    }
  }
  if( bTime ){
    int r = parseOffset(&z, &off);
    if( r<0 ) return "invalid time zone offset";
    bOff = r==1;
  }
  if( *z=='[' ){
    const char *zEnd = strchr(z, ']');
    int n;
    if( zEnd==0 ) return "invalid time zone";
    n = (int)(zEnd - z - 1);
    if( n>=(int)sizeof(t->zZone) ) return "invalid time zone";
    memcpy(t->zZone, z+1, n);
    t->zZone[n] = 0;
    if( !bOff ){
      if( !zoneOffset(t->zZone, &off) ){
        return "named time zones are not supported; give the offset, e.g. +01:00";
      }
      bOff = 1;
      if( strcmp(t->zZone,"Z")==0 ) t->zZone[0] = 0;
    }
    z = zEnd+1;
  }
  while( isspace((unsigned char)*z) ) z++;
  if( *z ) return "invalid temporal text";
  t->days = days;
  t->nanos = nanos;
  t->offset = off;
  if( bDate && bTime ) t->eType = bOff ? T_DT : T_LDT;
  else if( bDate ) t->eType = T_DATE;
  else t->eType = bOff ? T_TIME : T_LTIME;
  return 0;
}

static char *parseDuration(const char *zIn, TV *t){
  const char *z = zIn;
  int neg = 0, bTimePart = 0, bAny = 0;
  double fMonths = 0, fDays = 0, fSecs = 0;
  if( *z=='-' ){ neg = 1; z++; }
  if( *z!='P' ) return "x";
  z++;
  /* alternative format PYYYY-MM-DDThh:mm:ss */
  if( isdigit((unsigned char)z[0]) && strlen(z)>=10 && z[4]=='-' ){
    i64 y, mo, d, h = 0, mi = 0, se = 0;
    const char *z2 = z;
    if( digits(&z2,4,4,&y) && *z2++=='-' && digits(&z2,2,2,&mo) && *z2++=='-' && digits(&z2,2,2,&d) ){
      fMonths = (double)(y*12 + mo);
      fDays = (double)d;
      if( *z2=='T' ){
        i64 ns;
        z2++;
        if( !parseTimePart(&z2, &ns) ) return "x";
        fSecs = ns / 1e9;
        (void)h; (void)mi; (void)se;
      }
      if( *z2 ) return "x";
      goto done;
    }
  }
  while( *z ){
    char *zEnd;
    double v;
    if( *z=='T' ){ bTimePart = 1; z++; continue; }
    v = strtod(z, &zEnd);
    if( zEnd==z ) return "x";
    z = zEnd;
    bAny = 1;
    switch( *z ){
      case 'Y': if( bTimePart ) return "x"; fMonths += v*12; break;
      case 'M': if( bTimePart ) fSecs += v*60; else fMonths += v; break;
      case 'W': if( bTimePart ) return "x"; fDays += v*7; break;
      case 'D': if( bTimePart ) return "x"; fDays += v; break;
      case 'H': if( !bTimePart ) return "x"; fSecs += v*3600; break;
      case 'S': if( !bTimePart ) return "x"; fSecs += v; break;
      default: return "x";
    }
    z++;
  }
  if( !bAny ) return "x";
done:
  if( neg ){ fMonths = -fMonths; fDays = -fDays; fSecs = -fSecs; }
  {
    /* fractions cascade: a month is 30.436875 days, a day 86400 s */
    i64 mo = (i64)fMonths;
    double fd = fDays + (fMonths - mo) * 30.436875;
    i64 d = (i64)fd;
    double fs = fSecs + (fd - d) * 86400.0;
    i64 s = (i64)fs;
    i64 ns = (i64)llround((fs - s) * 1e9);
    t->months = mo; t->ddays = d; t->secs = s; t->nsec = ns;
    normDuration(t);
  }
  return 0;
}

/* ------------------------------------------------------------------ */
/* Values from SQL                                                      */
/* ------------------------------------------------------------------ */

/* Is v a temporal value? It is if it has the subtype, or (bAnyText) if it
** is text that parses as one. Fills *t. */
static int tvFromValue(sqlite3_value *v, TV *t, int bAnyText){
  const char *z;
  if( sqlite3_value_type(v)!=SQLITE_TEXT ) return 0;
  if( !bAnyText && !cypherIsTemporal(v) ) return 0;
  z = (const char*)sqlite3_value_text(v);
  if( z==0 || parseText(z, 0, t)!=0 ) return 0;
  return 1;
}

int cypherIsTemporal(sqlite3_value *v){
  return sqlite3_value_type(v)==SQLITE_TEXT && sqlite3_value_subtype(v)==CYPHER_TEMPORAL_SUBTYPE;
}

/* Rank of the temporal types in ORDER BY (DateTime < LocalDateTime < Date
** < Time < LocalTime < Duration). */
static int temporalRank(int eType){
  switch( eType ){
    case T_DT: return 1; case T_LDT: return 2; case T_DATE: return 3;
    case T_TIME: return 4; case T_LTIME: return 5; default: return 6;
  }
}

int cypherTemporalRank(sqlite3_value *v){
  TV t;
  return tvFromValue(v, &t, 0) ? temporalRank(t.eType) : 0;
}

/* -1, 0, 1, or -2 if not comparable (different types, durations). */
int cypherTemporalCmp(sqlite3_value *a, sqlite3_value *b, int bEq){
  TV x, y;
  if( !tvFromValue(a, &x, 0) || !tvFromValue(b, &y, 0) ) return -2;
  if( x.eType!=y.eType ) return bEq ? 1 : -2;    /* "1" = not equal */
  if( x.eType==T_DUR ){
    if( !bEq ) return -2;
    return (x.months==y.months && x.ddays==y.ddays && x.secs==y.secs && x.nsec==y.nsec) ? 0 : 1;
  }
  shiftTime(&x, -x.offset);
  shiftTime(&y, -y.offset);
  if( x.days!=y.days ) return x.days<y.days ? -1 : 1;
  return x.nanos<y.nanos ? -1 : x.nanos>y.nanos ? 1 : 0;
}

/* Type rank, then an exact UTC instant. Flipping the sign bit orders
** pre-epoch days first; fixed-width hexadecimal preserves integer order. */
void cypherTemporalSortKey(sqlite3_value *v, sqlite3_str *s){
  TV t;
  if( !tvFromValue(v, &t, 0) ) return;
  sqlite3_str_appendchar(s, 1, (char)('0' + temporalRank(t.eType)));
  if( t.eType==T_DUR ){
    sqlite3_str_appendall(s, (const char*)sqlite3_value_text(v));
  }else{
    shiftTime(&t, -t.offset);
    sqlite3_str_appendf(s, "%016llx%016llx",
        (sqlite3_uint64)t.days ^ ((sqlite3_uint64)1<<63), (sqlite3_uint64)t.nanos);
  }
}

/* ------------------------------------------------------------------ */
/* Maps                                                                 */
/* ------------------------------------------------------------------ */

/* Read field zKey (a number) of the JSON map z; returns 1 if present. */
typedef struct MapArg MapArg;
struct MapArg { const char *z; int n; };

static int mapGet(MapArg *m, const char *zKey, char **pzText, double *pr, int *pbNum){
  sqlite3_stmt *pStmt = 0;
  (void)pStmt;
  {
    /* scan the object for "key": value (keys are plain identifiers) */
    const char *z = m->z, *zEnd = m->z + m->n;
    int nKey = (int)strlen(zKey);
    while( z<zEnd ){
      const char *q = strchr(z, '"');
      if( q==0 || q>=zEnd ) return 0;
      if( (int)(zEnd-q)>nKey+2 && strncmp(q+1, zKey, nKey)==0 && q[1+nKey]=='"' ){
        const char *v = q + 2 + nKey;
        while( *v==' ' ) v++;
        if( *v!=':' ){ z = q+1; continue; }
        v++;
        while( *v==' ' ) v++;
        if( *v=='"' ){
          const char *e = v+1;
          while( *e && *e!='"' ){ if( *e=='\\' && e[1] ) e++; e++; }
          if( pzText ) *pzText = sqlite3_mprintf("%.*s", (int)(e-v-1), v+1);
          if( pbNum ) *pbNum = 0;
          return 1;
        }
        if( strncmp(v, "null", 4)==0 ) return 0;
        if( pr ) *pr = strtod(v, 0);
        if( pbNum ) *pbNum = 1;
        if( pzText ){
          const char *e = v;
          while( *e && *e!=',' && *e!='}' ) e++;
          *pzText = sqlite3_mprintf("%.*s", (int)(e-v), v);
        }
        return 1;
      }
      /* skip this string */
      q++;
      while( q<zEnd && *q!='"' ){ if( *q=='\\' ) q++; q++; }
      z = q+1;
    }
  }
  return 0;
}

static int mapNum(MapArg *m, const char *zKey, double *pr){
  int bNum = 0;
  return mapGet(m, zKey, 0, pr, &bNum) && bNum;
}

static int mapHasAny(MapArg *m, const char *const *az){
  int i;
  for(i=0; az[i]; i++){
    double r;
    if( mapNum(m, az[i], &r) ) return 1;
  }
  return 0;
}
/* Does m have a value of any type (number, string, temporal) for a key of az? */
static int mapHasAnyKey(MapArg *m, const char *const *az){
  int i;
  for(i=0; az[i]; i++){
    if( mapGet(m, az[i], 0, 0, 0) ) return 1;
  }
  return 0;
}

/* ------------------------------------------------------------------ */
/* Construction                                                         */
/* ------------------------------------------------------------------ */

static int typeFromName(const char *z){
  if( sqlite3_stricmp(z,"date")==0 ) return T_DATE;
  if( sqlite3_stricmp(z,"localtime")==0 ) return T_LTIME;
  if( sqlite3_stricmp(z,"time")==0 ) return T_TIME;
  if( sqlite3_stricmp(z,"localdatetime")==0 ) return T_LDT;
  if( sqlite3_stricmp(z,"datetime")==0 ) return T_DT;
  if( sqlite3_stricmp(z,"duration")==0 ) return T_DUR;
  return 0;
}
static int hasDate(int e){ return e==T_DATE || e==T_LDT || e==T_DT; }
static int hasTime(int e){ return e==T_LTIME || e==T_TIME || e==T_LDT || e==T_DT; }
static int hasZone(int e){ return e==T_TIME || e==T_DT; }

/* Convert t (any point-in-time type) to type eWant. */
static void convertTo(TV *t, int eWant){
  if( !hasDate(eWant) ) t->days = 0;
  if( !hasTime(eWant) ) t->nanos = 0;
  if( hasZone(eWant) && !hasZone(t->eType) ){ t->offset = 0; t->zZone[0] = 0; }
  if( !hasZone(eWant) ){ t->offset = 0; t->zZone[0] = 0; }
  t->eType = eWant;
}

/* Build from a map; returns an error message or 0. */
static const char *fromMap(MapArg *m, int eType, TV *t, int bBase, int bKeepLocal){
  double r;
  char *zText = 0;
  int bNum;
  static const char *const azDateKeys[] = {"year","month","day","week","dayOfWeek","quarter",
    "dayOfQuarter","ordinalDay",0};
  static const char *const azTimeKeys[] = {"hour","minute","second","millisecond","microsecond",
    "nanosecond",0};
  if( eType==T_DUR ){
    double fMonths = 0, fDays = 0, fSecs = 0;
    i64 nsec = 0;
    if( mapNum(m,"years",&r) ) fMonths += r*12;
    if( mapNum(m,"quarters",&r) ) fMonths += r*3;
    if( mapNum(m,"months",&r) ) fMonths += r;
    if( mapNum(m,"weeks",&r) ) fDays += r*7;
    if( mapNum(m,"days",&r) ) fDays += r;
    if( mapNum(m,"hours",&r) ) fSecs += r*3600;
    if( mapNum(m,"minutes",&r) ) fSecs += r*60;
    if( mapNum(m,"seconds",&r) ) fSecs += r;
    if( mapNum(m,"milliseconds",&r) ) nsec += (i64)llround(r*1e6);
    if( mapNum(m,"microseconds",&r) ) nsec += (i64)llround(r*1e3);
    if( mapNum(m,"nanoseconds",&r) ) nsec += (i64)llround(r);
    memset(t, 0, sizeof(*t));
    t->eType = T_DUR;
    {
      i64 mo = (i64)fMonths;
      double fd = fDays + (fMonths - mo) * 30.436875;
      i64 d = (i64)fd;
      double fs = fSecs + (fd - d) * 86400.0;
      i64 s = (i64)fs;
      t->months = mo; t->ddays = d; t->secs = s;
      t->nsec = (i64)llround((fs - s)*1e9) + nsec;
      normDuration(t);
    }
    return 0;
  }
  if( !bBase ){
    memset(t, 0, sizeof(*t));
    t->eType = eType;
  }
  /* datetime from the epoch */
  if( mapNum(m,"epochSeconds",&r) || mapNum(m,"epochMillis",&r) ){
    double ms = 0, ns = 0;
    i64 total;
    if( mapNum(m,"epochMillis",&ms) ){
      total = (i64)ms * 1000000LL;
    }else{
      mapNum(m,"epochSeconds",&r);
      total = (i64)r * 1000000000LL;
    }
    if( mapNum(m,"nanosecond",&ns) ) total += (i64)ns;
    t->days = floorDiv(total, NANOS_PER_DAY);
    t->nanos = floorMod(total, NANOS_PER_DAY);
    t->offset = 0;
    t->eType = eType;
    return 0;
  }
  /* date fields */
  if( hasDate(eType) && mapHasAny(m, azDateKeys) ){
    double y = 1970, mo = 1, d = 1, w, dw = 1, q, dq, od;
    i64 yy, cur_y; int cur_m, cur_d;
    civilFromDays(t->days, &cur_y, &cur_m, &cur_d);
    if( bBase ){ y = (double)cur_y; mo = cur_m; d = cur_d; }
    if( !mapNum(m,"year",&y) && !bBase ){
      if( !(mapNum(m,"week",&w) && 0) ) return "year is required";
    }
    yy = (i64)y;
    if( mapNum(m,"week",&w) || (bBase && mapNum(m,"dayOfWeek",&dw)) ){
      i64 wy; int curWeek;
      if( bBase ){
        isoWeek(t->days, &wy, &curWeek);
        dw = dayOfWeek(t->days);
        if( !mapNum(m,"week",&w) ) w = curWeek;
        if( !mapNum(m,"year",&y) ) yy = wy;
      }
      mapNum(m,"dayOfWeek",&dw);
      if( w<1 || w>53 || dw<1 || dw>7 ) return "invalid week date";
      t->days = weekStart(yy) + ((i64)w-1)*7 + ((i64)dw-1);
    }else if( mapNum(m,"quarter",&q) ){
      dq = 1;
      mapNum(m,"dayOfQuarter",&dq);
      if( q<1 || q>4 || dq<1 || dq>92 ) return "invalid quarter date";
      t->days = daysFromCivil(yy, ((int)q-1)*3+1, 1) + (i64)dq - 1;
    }else if( mapNum(m,"ordinalDay",&od) ){
      if( od<1 || od>(isLeap(yy)?366:365) ) return "invalid ordinal day";
      t->days = daysFromCivil(yy,1,1) + (i64)od - 1;
    }else{
      mapNum(m,"month",&mo);
      mapNum(m,"day",&d);
      if( mo<1 || mo>12 || d<1 || d>daysInMonth(yy,(int)mo) ) return "invalid date";
      t->days = daysFromCivil(yy, (int)mo, (int)d);
    }
  }else if( hasDate(eType) && !bBase && !mapNum(m,"year",&r) ){
    if( !(mapGet(m,"date",0,0,0) || mapGet(m,"datetime",0,0,0)) ) return "year is required";
  }
  /* time fields */
  if( hasTime(eType) && mapHasAny(m, azTimeKeys) ){
    double h = 0, mi = 0, s = 0, ms, us, ns;
    i64 cur = t->nanos;
    i64 sub = 0;
    if( bBase ){
      h = (double)(cur / 3600000000000LL);
      mi = (double)(cur / 60000000000LL % 60);
      s = (double)(cur / 1000000000LL % 60);
      sub = cur % 1000000000LL;
    }
    mapNum(m,"hour",&h); mapNum(m,"minute",&mi); mapNum(m,"second",&s);
    {
      /* Sub-second fields: a field not given keeps the base value's part
      ** unless a coarser one was given. */
      int bMs = mapNum(m,"millisecond",&ms), bUs = mapNum(m,"microsecond",&us);
      int bNs = mapNum(m,"nanosecond",&ns);
      if( bMs || bUs || bNs ){
        i64 pms = bMs ? (i64)ms : (bBase ? sub/1000000LL : 0);
        i64 pus = bUs ? (i64)us : (bBase && !bMs ? sub/1000LL%1000 : 0);
        i64 pns = bNs ? (i64)ns : (bBase && !bMs && !bUs ? sub%1000 : 0);
        sub = pms*1000000LL + pus*1000LL + pns;
      }
    }
    if( h<0 || h>23 || mi<0 || mi>59 || s<0 || s>59 || sub<0 || sub>=1000000000LL ){
      return "invalid time";
    }
    t->nanos = (((i64)h*60 + (i64)mi)*60 + (i64)s)*1000000000LL + sub;
  }
  /* time zone */
  if( hasZone(eType) && mapGet(m,"timezone",&zText,&r,&bNum) ){
    int off;
    if( zText && zoneOffset(zText, &off) ){
      if( bBase && hasZone(t->eType) && !bKeepLocal ){
        /* change zone, keeping the instant */
        shiftTime(t, off - t->offset);
      }
      t->offset = off;
      t->zZone[0] = 0;
      if( zText[0]!='+' && zText[0]!='-' && strcmp(zText,"Z")!=0 ){
        sqlite3_snprintf(sizeof(t->zZone), t->zZone, "%s", zText);
      }
    }else{
      sqlite3_free(zText);
      return "named time zones are not supported; give the offset, e.g. +01:00";
    }
    sqlite3_free(zText);
  }
  t->eType = eType;
  if( !hasDate(eType) ) t->days = 0;
  return 0;
}

/*
** The current time in Unix milliseconds, or 0 if the clock cannot be read.
** Every call in one Cypher statement sees the same time: SQLite's time for
** the statement, or while cypher_exec() runs a write's script, the time of
** the statement that runs it. With bRealtime, the clock is read each call.
*/
static sqlite3_int64 nowMillis(sqlite3_context *ctx, int bRealtime){
  CypherConn *pConn = cypherConnGet(sqlite3_context_db_handle(ctx));
  sqlite3_int64 ms = 0;
  if( !bRealtime && pConn && pConn->iExecTime ) ms = pConn->iExecTime;
  if( ms==0 ) ms = cypherClockMillis(ctx, bRealtime);
  return ms ? ms - 210866760000000LL : 0;   /* Julian to Unix milliseconds */
}

/* Set *t to the current instant as a T_DT at UTC offset off, and convert it
** to eType (keeping the wall-clock time for local types). */
static const char *nowTv(sqlite3_context *ctx, int bRealtime, int off, int eType, TV *t){
  sqlite3_int64 ms = nowMillis(ctx, bRealtime);
  i64 total;
  if( ms==0 ) return "cannot read the current time";
  total = ms*1000000LL + (i64)off*1000000000LL;
  memset(t, 0, sizeof(*t));
  t->days = floorDiv(total, NANOS_PER_DAY);
  t->nanos = floorMod(total, NANOS_PER_DAY);
  t->offset = off;
  t->eType = T_DT;
  convertTo(t, eType);
  return 0;
}

/* timestamp(): milliseconds since the Unix epoch, the statement's time. */
static void fnTimestamp(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  sqlite3_int64 ms = nowMillis(ctx, 0);
  (void)argc; (void)argv;
  if( ms==0 ){ sqlite3_result_error(ctx, "cannot read the current time", -1); return; }
  sqlite3_result_int64(ctx, ms);
}

/* cypher_temporal(type [, x]); cypher_temporal_realtime() reads the clock */
static const char *const azNotOnlyZone[] = {"year","month","day","week","dayOfWeek",
  "quarter","dayOfQuarter","ordinalDay","hour","minute","second","millisecond",
  "microsecond","nanosecond","epochSeconds","epochMillis","date","time","datetime",
  "localdatetime","localtime",0};
static void fnTemporal(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int eType = typeFromName((const char*)sqlite3_value_text(argv[0]));
  TV t;
  const char *zErr = 0;
  if( eType==0 ){ sqlite3_result_error(ctx, "unknown temporal type", -1); return; }
  if( argc<2 ){
    if( eType==T_DUR ){ sqlite3_result_error(ctx, "SyntaxError: duration() needs an argument", -1); return; }
    zErr = nowTv(ctx, sqlite3_user_data(ctx)!=0, 0, eType, &t);
    if( zErr ){ sqlite3_result_error(ctx, zErr, -1); return; }
    resultTv(ctx, &t);
    return;
  }
  switch( sqlite3_value_type(argv[1]) ){
    case SQLITE_NULL: return;
    case SQLITE_TEXT: {
      const char *z = (const char*)sqlite3_value_text(argv[1]);
      int bJson = sqlite3_value_subtype(argv[1])==74;
      if( bJson && z[0]=='{' ){
        MapArg m;
        char *zBase = 0;
        int bBase = 0;
        m.z = z; m.n = sqlite3_value_bytes(argv[1]);
        memset(&t, 0, sizeof(t));
        if( eType!=T_DUR && mapGet(&m, "timezone", 0, 0, 0) && !mapHasAnyKey(&m, azNotOnlyZone) ){
          /* {timezone: tz} alone: the current time in that time zone */
          char *zZone = 0;
          double r;
          int bNum, off = 0;
          mapGet(&m, "timezone", &zZone, &r, &bNum);
          if( zZone==0 || !zoneOffset(zZone, &off) ){
            sqlite3_free(zZone);
            sqlite3_result_error(ctx, "ArgumentError: named time zones are not supported; give the offset, e.g. +01:00", -1);
            return;
          }
          zErr = nowTv(ctx, sqlite3_user_data(ctx)!=0, off, eType, &t);
          if( zErr==0 && t.eType==T_DT && zZone[0]!='+' && zZone[0]!='-' && strcmp(zZone, "Z")!=0 ){
            sqlite3_snprintf(sizeof(t.zZone), t.zZone, "%s", zZone);
          }
          sqlite3_free(zZone);
          if( zErr ){ sqlite3_result_error(ctx, zErr, -1); return; }
          resultTv(ctx, &t);
          return;
        }
        /* a base value: {date: d, time: t, datetime: dt, ...} */
        {
          static const char *const azBase[] = {"datetime","localdatetime","date","time","localtime",0};
          int i;
          for(i=0; azBase[i]; i++){
            if( mapGet(&m, azBase[i], &zBase, 0, 0) && zBase ){
              TV b;
              if( parseText(zBase, 0, &b)==0 ){
                if( i<=1 ){
                  t = b;
                }else if( i==2 ){
                  t.days = b.days;
                }else{
                  t.nanos = b.nanos;
                  t.offset = b.offset;
                  memcpy(t.zZone, b.zZone, sizeof(t.zZone));
                  t.eType = b.eType;
                }
                bBase = 1;
              }
              sqlite3_free(zBase);
              zBase = 0;
            }
          }
          if( bBase ){
            int eFrom = t.eType;
            if( !hasZone(eFrom) && hasZone(eType) ){ t.offset = 0; }
            t.eType = hasZone(eFrom) ? T_DT : T_LDT;
          }
        }
        zErr = fromMap(&m, eType, &t, bBase, 0);
        if( zErr==0 && bBase ) convertTo(&t, eType);
      }else{
        TV src;
        int hint = cypherIsTemporal(argv[1]) && eType!=T_DUR ? 0 : eType;
        zErr = parseText(z, hint, &src);
        if( zErr==0 ){
          if( eType==T_DUR ){
            t = src;
          }else if( src.eType==T_DUR ){
            zErr = "a duration is not a point in time";
          }else{
            t = src;
            if( eType==T_DT && !hasZone(src.eType) ){ t.offset = 0; }
            convertTo(&t, eType);
            if( eType==T_TIME && src.eType==T_LTIME ) t.offset = 0;
          }
        }
      }
      break;
    }
    default:
      zErr = "expected a string or a map";
  }
  if( zErr ){
    char *zMsg = sqlite3_mprintf("ArgumentError: %s", zErr);
    sqlite3_result_error(ctx, zMsg ? zMsg : zErr, -1);
    sqlite3_free(zMsg);
    return;
  }
  resultTv(ctx, &t);
}

/* ------------------------------------------------------------------ */
/* Arithmetic                                                           */
/* ------------------------------------------------------------------ */

static void plusMonths(TV *t, i64 n){
  i64 y; int m, d, dim;
  i64 tot;
  civilFromDays(t->days, &y, &m, &d);
  tot = y*12 + (m-1) + n;
  y = floorDiv(tot, 12);
  m = (int)floorMod(tot, 12) + 1;
  dim = daysInMonth(y, m);
  if( d>dim ) d = dim;
  t->days = daysFromCivil(y, m, d);
}

static void addDuration(TV *t, TV *d, int sign){
  if( hasDate(t->eType) ){
    plusMonths(t, sign*d->months);
    t->days += sign*d->ddays;
  }
  if( hasTime(t->eType) ){
    i64 total = t->nanos + sign*(d->secs*1000000000LL + d->nsec);
    if( hasDate(t->eType) ){
      t->days += floorDiv(total, NANOS_PER_DAY);
    }
    t->nanos = floorMod(total, NANOS_PER_DAY);
  }else if( t->eType==T_DATE ){
    /* whole days of the time part */
    t->days += sign*(d->secs / 86400);
  }
}

/* Called for + - * / with two values. Returns 1 if it handled them. */
int cypherTemporalArith(sqlite3_context *ctx, int op, sqlite3_value *a, sqlite3_value *b){
  TV x, y;
  int bx = tvFromValue(a, &x, 0), by = tvFromValue(b, &y, 0);
  if( !bx && !by ){
    /* Two strings that are temporal values, e.g. read from properties:
    ** '-' and duration arithmetic (but '+' of two strings concatenates). */
    if( op=='+' ) return 0;
    if( !tvFromValue(a, &x, 1) ) return 0;
    bx = 1;
    by = tvFromValue(b, &y, 1);
    if( !by && (op=='-' ) ) return 0;
  }
  if( !bx ){ bx = tvFromValue(a, &x, 1); }
  if( !by ){ by = tvFromValue(b, &y, 1); }
  if( op=='+' || op=='-' ){
    if( bx && by && x.eType!=T_DUR && y.eType==T_DUR ){
      addDuration(&x, &y, op=='+' ? 1 : -1);
      resultTv(ctx, &x);
      return 1;
    }
    if( op=='+' && bx && by && x.eType==T_DUR && y.eType!=T_DUR ){
      addDuration(&y, &x, 1);
      resultTv(ctx, &y);
      return 1;
    }
    if( bx && by && x.eType==T_DUR && y.eType==T_DUR ){
      int s = op=='+' ? 1 : -1;
      x.months += s*y.months; x.ddays += s*y.ddays;
      x.secs += s*y.secs; x.nsec += s*y.nsec;
      normDuration(&x);
      resultTv(ctx, &x);
      return 1;
    }
  }
  if( (op=='*' || op=='/') && bx && x.eType==T_DUR
   && (sqlite3_value_type(b)==SQLITE_INTEGER || sqlite3_value_type(b)==SQLITE_FLOAT) ){
    double f = sqlite3_value_double(b);
    double fm, fd, fs;
    i64 mo, d, s;
    if( op=='/' ){
      if( f==0.0 ){ sqlite3_result_error(ctx, "ArithmeticError: / by zero", -1); return 1; }
      f = 1.0/f;
    }
    fm = x.months*f;
    mo = (i64)fm;
    fd = x.ddays*f + (fm - mo)*30.436875;
    d = (i64)fd;
    fs = (x.secs + x.nsec/1e9)*f + (fd - d)*86400.0;
    s = (i64)fs;
    x.months = mo; x.ddays = d; x.secs = s; x.nsec = (i64)llround((fs - s)*1e9);
    normDuration(&x);
    resultTv(ctx, &x);
    return 1;
  }
  if( op=='*' && by && y.eType==T_DUR
   && (sqlite3_value_type(a)==SQLITE_INTEGER || sqlite3_value_type(a)==SQLITE_FLOAT) ){
    return cypherTemporalArith(ctx, '*', b, a);
  }
  sqlite3_result_error(ctx, "TypeError: unsupported operation on temporal values", -1);
  return 1;
}

/* ------------------------------------------------------------------ */
/* Components                                                           */
/* ------------------------------------------------------------------ */

/* x.key for a temporal value; returns 1 if handled (result set). */
int cypherTemporalComponent(sqlite3_context *ctx, sqlite3_value *v, const char *zKey){
  TV t;
  if( !tvFromValue(v, &t, 1) ) return 0;
  if( t.eType==T_DUR ){
    i64 nanosTotal;
    normDuration(&t);
    nanosTotal = t.secs*1000000000LL + t.nsec;
#define DK(name, val) if( sqlite3_stricmp(zKey, name)==0 ){ sqlite3_result_int64(ctx, (val)); return 1; }
    DK("years", t.months/12) DK("quarters", t.months/3) DK("months", t.months)
    DK("weeks", t.ddays/7) DK("days", t.ddays)
    DK("hours", t.secs/3600) DK("minutes", t.secs/60) DK("seconds", t.secs)
    DK("milliseconds", nanosTotal/1000000) DK("microseconds", nanosTotal/1000)
    DK("nanoseconds", nanosTotal)
    DK("quartersOfYear", (t.months/3)%4) DK("monthsOfQuarter", t.months%3)
    DK("monthsOfYear", t.months%12) DK("daysOfWeek", t.ddays%7)
    DK("minutesOfHour", (t.secs/60)%60) DK("secondsOfMinute", t.secs%60)
    DK("millisecondsOfSecond", t.nsec/1000000) DK("microsecondsOfSecond", t.nsec/1000)
    DK("nanosecondsOfSecond", t.nsec)
#undef DK
    return 0;
  }
  if( hasDate(t.eType) ){
    i64 y, wy; int m, d, w;
    civilFromDays(t.days, &y, &m, &d);
    isoWeek(t.days, &wy, &w);
#define DK(name, val) if( sqlite3_stricmp(zKey, name)==0 ){ sqlite3_result_int64(ctx, (val)); return 1; }
    DK("year", y) DK("quarter", (m-1)/3+1) DK("month", m) DK("week", w) DK("weekYear", wy)
    DK("day", d) DK("ordinalDay", t.days - daysFromCivil(y,1,1) + 1)
    DK("dayOfWeek", dayOfWeek(t.days)) DK("weekDay", dayOfWeek(t.days))
    DK("dayOfQuarter", t.days - daysFromCivil(y, ((m-1)/3)*3+1, 1) + 1)
#undef DK
  }
  if( hasTime(t.eType) ){
#define DK(name, val) if( sqlite3_stricmp(zKey, name)==0 ){ sqlite3_result_int64(ctx, (val)); return 1; }
    DK("hour", t.nanos/3600000000000LL) DK("minute", t.nanos/60000000000LL%60)
    DK("second", t.nanos/1000000000LL%60) DK("millisecond", t.nanos%1000000000LL/1000000)
    DK("microsecond", t.nanos%1000000000LL/1000) DK("nanosecond", t.nanos%1000000000LL)
#undef DK
  }
  if( hasZone(t.eType) ){
    if( sqlite3_stricmp(zKey,"timezone")==0 || sqlite3_stricmp(zKey,"offset")==0 ){
      sqlite3_str *s = sqlite3_str_new(0);
      char *z;
      if( sqlite3_stricmp(zKey,"timezone")==0 && t.zZone[0] ){
        sqlite3_str_appendall(s, t.zZone);
      }else if( t.offset==0 && sqlite3_stricmp(zKey,"offset")==0 ){
        sqlite3_str_appendall(s, "+00:00");
      }else{
        fmtOffset(s, t.offset);
      }
      z = sqlite3_str_finish(s);
      sqlite3_result_text(ctx, z ? z : "", -1, z ? sqlite3_free : SQLITE_STATIC);
      return 1;
    }
    if( sqlite3_stricmp(zKey,"offsetMinutes")==0 ){ sqlite3_result_int(ctx, t.offset/60); return 1; }
    if( sqlite3_stricmp(zKey,"offsetSeconds")==0 ){ sqlite3_result_int(ctx, t.offset); return 1; }
  }
  if( t.eType==T_DT || t.eType==T_LDT ){
    i64 utcNs = t.days*NANOS_PER_DAY + t.nanos - (i64)t.offset*1000000000LL;
    if( sqlite3_stricmp(zKey,"epochSeconds")==0 ){ sqlite3_result_int64(ctx, floorDiv(utcNs,1000000000LL)); return 1; }
    if( sqlite3_stricmp(zKey,"epochMillis")==0 ){ sqlite3_result_int64(ctx, floorDiv(utcNs,1000000LL)); return 1; }
  }
  return 0;
}

/* ------------------------------------------------------------------ */
/* truncate, between, epoch                                             */
/* ------------------------------------------------------------------ */

/* cypher_truncate(type, unit, x [, map]) */
static void fnTruncate(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  int eType = typeFromName((const char*)sqlite3_value_text(argv[0]));
  const char *zUnit = (const char*)sqlite3_value_text(argv[1]);
  TV t;
  i64 y; int m, d;
  if( sqlite3_value_type(argv[2])==SQLITE_NULL ) return;
  if( zUnit==0 || !tvFromValue(argv[2], &t, 1) || t.eType==T_DUR ){
    sqlite3_result_error(ctx, "ArgumentError: truncate() expects a unit and a temporal value", -1);
    return;
  }
  civilFromDays(t.days, &y, &m, &d);
  if( sqlite3_stricmp(zUnit,"millennium")==0 ){ t.days = daysFromCivil(floorDiv(y,1000)*1000,1,1); t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"century")==0 ){ t.days = daysFromCivil(floorDiv(y,100)*100,1,1); t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"decade")==0 ){ t.days = daysFromCivil(floorDiv(y,10)*10,1,1); t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"year")==0 ){ t.days = daysFromCivil(y,1,1); t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"weekYear")==0 ){ i64 wy; int w; isoWeek(t.days,&wy,&w); t.days = weekStart(wy); t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"quarter")==0 ){ t.days = daysFromCivil(y,((m-1)/3)*3+1,1); t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"month")==0 ){ t.days = daysFromCivil(y,m,1); t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"week")==0 ){ t.days -= dayOfWeek(t.days)-1; t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"day")==0 ){ t.nanos = 0; }
  else if( sqlite3_stricmp(zUnit,"hour")==0 ){ t.nanos -= t.nanos % 3600000000000LL; }
  else if( sqlite3_stricmp(zUnit,"minute")==0 ){ t.nanos -= t.nanos % 60000000000LL; }
  else if( sqlite3_stricmp(zUnit,"second")==0 ){ t.nanos -= t.nanos % 1000000000LL; }
  else if( sqlite3_stricmp(zUnit,"millisecond")==0 ){ t.nanos -= t.nanos % 1000000LL; }
  else if( sqlite3_stricmp(zUnit,"microsecond")==0 ){ t.nanos -= t.nanos % 1000LL; }
  else {
    sqlite3_result_error(ctx, "ArgumentError: unknown truncation unit", -1);
    return;
  }
  if( hasZone(eType) && !hasZone(t.eType) ){ t.offset = 0; t.zZone[0] = 0; }
  t.eType = hasZone(t.eType) ? T_DT : T_LDT;
  if( argc>3 && sqlite3_value_type(argv[3])==SQLITE_TEXT ){
    MapArg mm;
    const char *zErr;
    mm.z = (const char*)sqlite3_value_text(argv[3]);
    mm.n = sqlite3_value_bytes(argv[3]);
    zErr = fromMap(&mm, t.eType, &t, 1, 1);
    if( zErr ){
      char *zMsg = sqlite3_mprintf("ArgumentError: %s", zErr);
      sqlite3_result_error(ctx, zMsg, -1);
      sqlite3_free(zMsg);
      return;
    }
  }
  convertTo(&t, eType);
  resultTv(ctx, &t);
}

/* cypher_temporal_between(kind, a, b): kind is between, inMonths, inDays
** or inSeconds. */
static void fnBetween(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  const char *zKind = (const char*)sqlite3_value_text(argv[0]);
  TV a, b, r;
  i64 months = 0, days = 0, rest;
  int bDates;
  (void)argc;
  if( sqlite3_value_type(argv[1])==SQLITE_NULL || sqlite3_value_type(argv[2])==SQLITE_NULL ) return;
  if( !tvFromValue(argv[1], &a, 1) || !tvFromValue(argv[2], &b, 1)
   || a.eType==T_DUR || b.eType==T_DUR ){
    sqlite3_result_error(ctx, "TypeError: duration functions expect temporal values", -1);
    return;
  }
  /* compare b in a's offset when both have one */
  if( hasZone(a.eType) && hasZone(b.eType) ){
    i64 total = b.days*NANOS_PER_DAY + b.nanos + (i64)(a.offset - b.offset)*1000000000LL;
    b.days = floorDiv(total, NANOS_PER_DAY);
    b.nanos = floorMod(total, NANOS_PER_DAY);
  }
  bDates = hasDate(a.eType) && hasDate(b.eType);
  if( !bDates ){ a.days = b.days = 0; }
  if( !hasTime(a.eType) || !hasTime(b.eType) ){
    if( !hasTime(a.eType) ) a.nanos = hasTime(b.eType) && bDates ? 0 : a.nanos;
    if( !hasTime(b.eType) ) b.nanos = hasTime(a.eType) && bDates ? 0 : b.nanos;
  }
  memset(&r, 0, sizeof(r));
  r.eType = T_DUR;
  if( bDates && sqlite3_stricmp(zKind,"inSeconds")!=0 && sqlite3_stricmp(zKind,"inDays")!=0 ){
    i64 ya, yb; int ma, mb, da, db;
    TV mid;
    civilFromDays(a.days, &ya, &ma, &da);
    civilFromDays(b.days, &yb, &mb, &db);
    months = (yb*12 + mb) - (ya*12 + ma);
    mid = a; plusMonths(&mid, months);
    if( months>0 && (mid.days > b.days || (mid.days==b.days && mid.nanos > b.nanos)) ) months--;
    if( months<0 && (mid.days < b.days || (mid.days==b.days && mid.nanos < b.nanos)) ) months++;
    mid = a; plusMonths(&mid, months);
    a = mid;
  }
  rest = (b.days - a.days)*NANOS_PER_DAY + (b.nanos - a.nanos);
  if( sqlite3_stricmp(zKind,"inMonths")==0 ){
    r.months = months;
  }else if( sqlite3_stricmp(zKind,"inDays")==0 ){
    r.ddays = rest / NANOS_PER_DAY;
  }else if( sqlite3_stricmp(zKind,"inSeconds")==0 ){
    r.secs = rest / 1000000000LL;
    r.nsec = rest % 1000000000LL;
  }else{
    r.months = months;
    days = bDates ? rest / NANOS_PER_DAY : 0;
    rest -= days*NANOS_PER_DAY;
    r.ddays = days;
    r.secs = rest / 1000000000LL;
    r.nsec = rest % 1000000000LL;
  }
  normDuration(&r);
  resultTv(ctx, &r);
}

/* cypher_temporal_epoch(seconds, nanos, bMillis) */
static void fnEpoch(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  TV t;
  i64 total;
  int bMillis = argc>2 && sqlite3_value_int(argv[2]);
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( bMillis ){
    total = sqlite3_value_int64(argv[0]) * 1000000LL;
  }else{
    total = sqlite3_value_int64(argv[0]) * 1000000000LL;
    if( argc>1 && sqlite3_value_type(argv[1])!=SQLITE_NULL ) total += sqlite3_value_int64(argv[1]);
  }
  memset(&t, 0, sizeof(t));
  t.eType = T_DT;
  t.days = floorDiv(total, NANOS_PER_DAY);
  t.nanos = floorMod(total, NANOS_PER_DAY);
  resultTv(ctx, &t);
}

int cypherTemporalRegister(sqlite3 *db){
  int rc;
  int f = SQLITE_UTF8|SQLITE_SUBTYPE|SQLITE_RESULT_SUBTYPE;
  rc = sqlite3_create_function(db, "cypher_temporal", 1, f, 0, fnTemporal, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_temporal_realtime", 1,
                                                  f, (void*)1, fnTemporal, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_temporal_realtime", 2,
                                                  f, (void*)1, fnTemporal, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_timestamp", 0,
                                                  SQLITE_UTF8, 0, fnTimestamp, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_temporal", 2,
                                                  f|SQLITE_DETERMINISTIC, 0, fnTemporal, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_truncate", 3,
                                                  f|SQLITE_DETERMINISTIC, 0, fnTruncate, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_truncate", 4,
                                                  f|SQLITE_DETERMINISTIC, 0, fnTruncate, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_temporal_between", 3,
                                                  f|SQLITE_DETERMINISTIC, 0, fnBetween, 0, 0);
  if( rc==SQLITE_OK ) rc = sqlite3_create_function(db, "cypher_temporal_epoch", 3,
                                                  f|SQLITE_DETERMINISTIC, 0, fnEpoch, 0, 0);
  return rc;
}
