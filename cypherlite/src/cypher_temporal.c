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
** by arithmetic. Datetimes can use an explicit UTC offset or the embedded
** IANA time zone database, including historical and recurring transitions.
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
#include <errno.h>
#include <stdint.h>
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
static i64 floorMod(i64 a, i64 b){ i64 r = a%b; return r<0 ? r+b : r; }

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

/* Durations hold 64-bit fields. Like the integer operators, arithmetic
** that does not fit reports an error instead of wrapping around. */
#define DURATION_OVERFLOW "ArithmeticError: duration overflow"

/* Does r convert to an i64 without overflow? False for NaN and infinity. */
static int fitsI64(double r){
  return r>=-9223372036854775808.0 && r<9223372036854775808.0;
}

/* *pA += sign*b. Returns 1, leaving *pA unchanged, if the result does not
** fit in 64 bits. */
static int addI64(i64 *pA, i64 b, int sign){
  i64 a = *pA;
  if( sign>=0 ){
    if( (b>0 && a>INT64_MAX-b) || (b<0 && a<INT64_MIN-b) ) return 1;
    *pA = a+b;
  }else{
    if( (b<0 && a>INT64_MAX+b) || (b>0 && a<INT64_MIN+b) ) return 1;
    *pA = a-b;
  }
  return 0;
}

/* Give seconds and nanoseconds the same sign. Returns 1 on overflow. */
static int normDuration(TV *t){
  i64 total_s = t->secs;
  i64 ns = t->nsec % 1000000000LL;
  if( addI64(&total_s, t->nsec/1000000000LL, 1) ) return 1;
  if( total_s>0 && ns<0 ){ total_s--; ns += 1000000000LL; }
  if( total_s<0 && ns>0 ){ total_s++; ns -= 1000000000LL; }
  t->secs = total_s;
  t->nsec = ns;
  return 0;
}

/* Add r units of which perSec make a second (1e3 for milliseconds) to the
** nanoseconds *pNsec. If that does not fit, add the whole seconds of r to
** *pSecs instead and only the rest to *pNsec. Returns 1 on overflow. */
static int addSubsecond(i64 *pNsec, double *pSecs, double r, double perSec){
  double ns = r*(1e9/perSec), whole;
  if( fitsI64(ns) && addI64(pNsec, llround(ns), 1)==0 ) return 0;
  whole = trunc(r/perSec);
  *pSecs += whole;
  ns = (r - whole*perSec)*(1e9/perSec);
  return !fitsI64(ns) || addI64(pNsec, llround(ns), 1);
}

/* Set the duration fields of t from fractional months, days and seconds
** plus whole nanoseconds. Fractions cascade: a month is 30.436875 days, a
** day 86400 s. Returns 1 if a part is not finite or does not fit. */
static int durationFromParts(TV *t, double fMonths, double fDays, double fSecs, i64 nsec){
  i64 mo, d, s;
  double fd, fs;
  if( !fitsI64(fMonths) ) return 1;
  mo = (i64)fMonths;
  fd = fDays + (fMonths - mo) * 30.436875;
  if( !fitsI64(fd) ) return 1;
  d = (i64)fd;
  fs = fSecs + (fd - d) * 86400.0;
  if( !fitsI64(fs) ) return 1;
  s = (i64)fs;
  t->months = mo; t->ddays = d; t->secs = s;
  t->nsec = (i64)llround((fs - s) * 1e9);
  if( addI64(&t->nsec, nsec, 1) ) return 1;
  return normDuration(t);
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

/* Z, +HH, +HHMM, +HH:MM, +HHMMSS, +HH:MM:SS; returns 1 and the offset, 0 if none */
static int parseOffset(const char **pz, int *pOff){
  const char *z = *pz;
  i64 h, m = 0, s = 0;
  int sign, bColon = 0;
  if( *z=='Z' ){ *pOff = 0; *pz = z+1; return 1; }
  if( *z!='+' && *z!='-' ) return 0;
  sign = *z=='-' ? -1 : 1;
  z++;
  if( digits(&z, 2, 2, &h)==0 ) return -1;
  if( *z==':' ){ bColon = 1; z++; }
  if( digits(&z, 2, 2, &m) ){
    if( *z==':' ){
      z++;
      if( digits(&z, 2, 2, &s)==0 ) return -1;
    }else if( !bColon && isdigit((unsigned char)*z) ){
      if( digits(&z, 2, 2, &s)==0 ) return -1;
    }
  }else if( bColon ){
    return -1;
  }
  if( h>18 || m>59 || s>59 || (h==18 && (m>0 || s>0)) ) return -1;
  *pOff = sign * (int)(h*3600 + m*60 + s);
  *pz = z;
  return 1;
}

/* Zone names share transition histories. The POSIX footer of each TZif
** supplies recurring transitions beyond the last recorded instant. */
typedef struct { int month, week, weekday, seconds; } TzRule;
typedef struct { int standard, summer; TzRule start, end; } TzTail;
typedef struct { int first, count, initial, tail, firstOffset, nOffset; } TzHistory;
typedef struct { const char *name; int history; } TzName;
#include "cypher_tzdata.h"

static const TzHistory *findZone(const char *name){
  char key[64];
  int lo = 0, hi = (int)(sizeof(tzNames)/sizeof(tzNames[0]));
  size_t i, n = strlen(name);
  if( n>=sizeof(key) ) return 0;
  for(i=0; i<=n; i++) key[i] = name[i]==' ' ? '_' : name[i];
  while( lo<hi ){
    int mid = lo + (hi-lo)/2;
    int cmp = strcmp(key, tzNames[mid].name);
    if( cmp==0 ) return &tzHistories[tzNames[mid].history];
    if( cmp<0 ) hi = mid;
    else lo = mid+1;
  }
  return 0;
}

static i64 transitionUtc(i64 year, const TzRule *r, int before){
  i64 first = daysFromCivil(year, r->month, 1);
  int day = (r->weekday - dayOfWeek(first) + 7)%7 + 7*(r->week-1);
  /* Week five means the last occurrence in the month. */
  if( day>=daysInMonth(year,r->month) ) day -= 7;
  return (first+day)*86400 + r->seconds - before;
}

static int offsetAtUtc(const TzHistory *h, i64 utc){
  const TzTail *tail = &tzTails[h->tail];
  int lo = h->first, hi = lo + h->count;
  if( h->count && utc<=tzEpoch[hi-1] ){
    while( lo<hi ){
      int mid = lo+(hi-lo)/2;
      if( tzEpoch[mid]<=utc ) lo = mid+1;
      else hi = mid;
    }
    return lo==h->first ? h->initial : tzOffset[lo-1];
  }
  if( tail->standard!=tail->summer ){
    i64 year, start, end;
    int month, day;
    civilFromDays(floorDiv(utc+tail->standard, 86400), &year, &month, &day);
    start = transitionUtc(year, &tail->start, tail->standard);
    end = transitionUtc(year, &tail->end, tail->summer);
    if( start<end ? utc>=start && utc<end : utc>=start || utc<end ) return tail->summer;
  }
  return tail->standard;
}

static int fixedOffset(const char *z, int *off){
  return parseOffset(&z, off)==1 && *z==0;
}

static int zoneOffsetAtUtc(const char *name, i64 days, i64 nanos, int *off){
  const TzHistory *h;
  if( fixedOffset(name, off) ) return 1;
  h = findZone(name);
  if( h==0 ) return 0;
  *off = offsetAtUtc(h, days*86400 + nanos/1000000000);
  return 1;
}

/* Choose the earlier instant in an overlap, preserving a valid preferred
** offset when editing an existing datetime. In a gap, advance the clock
** by the transition width, which need not be a whole hour. */
static int resolveLocal(const char *name, TV *t, int preferOffset){
  const TzHistory *h;
  i64 wall;
  int i, off, prior, gap = 0, after = 0;
  if( fixedOffset(name, &off) ){ t->offset = off; return 1; }
  h = findZone(name);
  if( h==0 ) return 0;
  wall = t->days*86400 + t->nanos/1000000000;
  if( preferOffset && offsetAtUtc(h, wall-t->offset)==t->offset ) return 1;
  /* Offsets are stored in descending order, so the first match is earliest. */
  for(i=0; i<h->nOffset; i++){
    prior = tzCandidates[h->firstOffset+i];
    off = offsetAtUtc(h, wall-prior);
    if( off==prior ){ t->offset = off; return 1; }
    if( off>prior && offsetAtUtc(h, wall-off)==prior ){
      gap = off-prior;
      after = off;
    }
  }
  if( !gap ) return 0;
  shiftTime(t, gap);
  t->offset = after;
  return 1;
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
      t->days = days;
      t->nanos = nanos;
      if( !resolveLocal(t->zZone, t, 0) ) return "unknown time zone";
      days = t->days;
      nanos = t->nanos;
      off = t->offset;
      bOff = 1;
    }else{
      int unused;
      if( !fixedOffset(t->zZone, &unused) && !findZone(t->zZone) ) return "unknown time zone";
    }
    if( strcmp(t->zZone,"Z")==0 ) t->zZone[0] = 0;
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
  if( durationFromParts(t, fMonths, fDays, fSecs, 0) ) return "x";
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

int cypherTemporalTextRank(const char *z){
  TV t;
  return (z && parseText(z, 0, &t)==0) ? temporalRank(t.eType) : 0;
}

/* Parse the temporal text z[0..n), which need not end with a nul, such as
** the text of a temporal kept in a JSON list or map. */
static int tvFromText(const char *z, int n, TV *t){
  char buf[256];
  if( z==0 || n<=0 || n>=(int)sizeof(buf) ) return 0;
  memcpy(buf, z, (size_t)n);
  buf[n] = 0;
  return parseText(buf, 0, t)==0;
}

int cypherTemporalTextRankN(const char *z, int n){
  TV t;
  return tvFromText(z, n, &t) ? temporalRank(t.eType) : 0;
}

/* -1, 0, 1, or -2 if not comparable (different types, durations). */
static int tvCmp(TV *x, TV *y, int bEq){
  if( x->eType!=y->eType ) return bEq ? 1 : -2;    /* "1" = not equal */
  if( x->eType==T_DUR ){
    if( !bEq ) return -2;
    return (x->months==y->months && x->ddays==y->ddays
         && x->secs==y->secs && x->nsec==y->nsec) ? 0 : 1;
  }
  shiftTime(x, -x->offset);
  shiftTime(y, -y->offset);
  if( x->days!=y->days ) return x->days<y->days ? -1 : 1;
  return x->nanos<y->nanos ? -1 : x->nanos>y->nanos ? 1 : 0;
}

int cypherTemporalCmp(sqlite3_value *a, sqlite3_value *b, int bEq){
  TV x, y;
  if( !tvFromValue(a, &x, 0) || !tvFromValue(b, &y, 0) ) return -2;
  return tvCmp(&x, &y, bEq);
}

/* cypherTemporalCmp() for the texts za[0..na) and zb[0..nb). */
int cypherTemporalCmpText(const char *za, int na, const char *zb, int nb, int bEq){
  TV x, y;
  if( !tvFromText(za, na, &x) || !tvFromText(zb, nb, &y) ) return -2;
  return tvCmp(&x, &y, bEq);
}

/* Type rank, then an exact UTC instant. Flipping the sign bit orders
** pre-epoch days first; fixed-width hexadecimal preserves integer order.
** z[0..n) is the text t was parsed from. */
static void tvSortKey(TV *t, const char *z, int n, sqlite3_str *s){
  sqlite3_str_appendchar(s, 1, (char)('0' + temporalRank(t->eType)));
  if( t->eType==T_DUR ){
    sqlite3_str_append(s, z, n);
  }else{
    shiftTime(t, -t->offset);
    sqlite3_str_appendf(s, "%016llx%016llx",
        (sqlite3_uint64)t->days ^ ((sqlite3_uint64)1<<63), (sqlite3_uint64)t->nanos);
  }
}

void cypherTemporalSortKey(sqlite3_value *v, sqlite3_str *s){
  TV t;
  if( !tvFromValue(v, &t, 0) ) return;
  tvSortKey(&t, (const char*)sqlite3_value_text(v), sqlite3_value_bytes(v), s);
}

/* cypherTemporalSortKey() for the text z[0..n). */
void cypherTemporalSortKeyText(const char *z, int n, sqlite3_str *s){
  TV t;
  if( !tvFromText(z, n, &t) ) return;
  tvSortKey(&t, z, n, s);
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
        if( strncmp(v, "{\"_temporal\":\"", 14)==0 ){
          /* a temporal kept in the map: its text */
          const char *e = v+14;
          while( e<zEnd && *e!='"' ) e++;
          if( e+1<zEnd && e[1]=='}' ){
            if( pzText ) *pzText = sqlite3_mprintf("%.*s", (int)(e-v-14), v+14);
            if( pbNum ) *pbNum = 0;
            return 1;
          }
        }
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

/* Split whole days before scaling seconds or milliseconds to nanoseconds.
** Keep the result in the same nine-digit year range as the text parser. */
static int fromEpoch(TV *t, i64 value, i64 extraNanos, int millis){
  i64 perDay = millis ? 86400000 : 86400;
  i64 nanos = floorMod(value, perDay)*(millis ? 1000000 : 1000000000)
            + extraNanos%NANOS_PER_DAY;
  memset(t, 0, sizeof(*t));
  t->days = floorDiv(value, perDay) + extraNanos/NANOS_PER_DAY + floorDiv(nanos, NANOS_PER_DAY);
  t->nanos = floorMod(nanos, NANOS_PER_DAY);
  t->eType = T_DT;
  return t->days>=daysFromCivil(-999999999,1,1) && t->days<=daysFromCivil(999999999,12,31);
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
    if( (mapNum(m,"milliseconds",&r) && addSubsecond(&nsec, &fSecs, r, 1e3))
     || (mapNum(m,"microseconds",&r) && addSubsecond(&nsec, &fSecs, r, 1e6))
     || (mapNum(m,"nanoseconds",&r) && addSubsecond(&nsec, &fSecs, r, 1e9)) ){
      return "duration out of range";
    }
    memset(t, 0, sizeof(*t));
    t->eType = T_DUR;
    if( durationFromParts(t, fMonths, fDays, fSecs, nsec) ) return "duration out of range";
    return 0;
  }
  if( !bBase ){
    memset(t, 0, sizeof(*t));
    t->eType = eType;
  }
  /* datetime from the epoch */
  if( mapNum(m,"epochSeconds",&r) || mapNum(m,"epochMillis",&r) ){
    char *text = 0, *end = 0;
    double ns = 0;
    i64 value;
    int millis = mapGet(m, "epochMillis", &text, 0, 0);
    if( !millis ) mapGet(m, "epochSeconds", &text, 0, 0);
    if( !text ) return "invalid epoch";
    errno = 0;
    value = strtoll(text, &end, 10);
    if( errno==ERANGE || end==text || *end ){
      sqlite3_free(text);
      return "invalid epoch";
    }
    sqlite3_free(text);
    mapNum(m,"nanosecond",&ns);
    if( ns<0 || ns>=1000000000 || !fromEpoch(t, value, (i64)ns, millis) ) return "epoch out of range";
    convertTo(t, eType);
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
    if( y < -999999999 || y > 999999999 ) return "year out of range";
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
    }else if( mapNum(m,"quarter",&q) || (bBase && mapNum(m,"dayOfQuarter",&dq)) ){
      i64 qStart = daysFromCivil(cur_y, ((cur_m-1)/3)*3+1, 1);
      int curQ = (cur_m-1)/3 + 1;
      dq = bBase ? (double)(t->days - qStart + 1) : 1.0;
      if( bBase && !mapNum(m,"quarter",&q) ) q = curQ;
      mapNum(m,"dayOfQuarter",&dq);
      if( q<1 || q>4 || dq<1 || dq>92 ) return "invalid quarter date";
      {
        i64 targetStart = daysFromCivil(yy, ((int)q-1)*3+1, 1);
        i64 nextStart = (int)q==4 ? daysFromCivil(yy+1, 1, 1) : daysFromCivil(yy, (int)q*3+1, 1);
        if( (i64)dq > nextStart - targetStart ) return "invalid quarter date";
        t->days = targetStart + (i64)dq - 1;
      }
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
    int off = 0, bOk = 0;
    if( zText ){
      if( bBase && hasZone(t->eType) && !bKeepLocal ){
        TV utc;
        if( t->zZone[0] && (mapHasAny(m, azDateKeys) || mapHasAny(m, azTimeKeys)) ){
          resolveLocal(t->zZone, t, 1);
        }
        utc = *t;
        shiftTime(&utc, -t->offset);
        bOk = zoneOffsetAtUtc(zText, utc.days, utc.nanos, &off);
        if( bOk ) shiftTime(t, off - t->offset);
      }else{
        bOk = resolveLocal(zText, t, 0);
        off = t->offset;
      }
    }
    if( bOk ){
      t->offset = off;
      t->zZone[0] = 0;
      if( zText[0]!='+' && zText[0]!='-' && strcmp(zText,"Z")!=0 ){
        int zi;
        sqlite3_snprintf(sizeof(t->zZone), t->zZone, "%s", zText);
        for(zi=0; t->zZone[zi]; zi++) if( t->zZone[zi]==' ' ) t->zZone[zi] = '_';
      }
    }else{
      sqlite3_free(zText);
      return "unknown time zone";
    }
    sqlite3_free(zText);
  }else if( hasZone(eType) && t->zZone[0] ){
    /* Recompute DST offset if date/time changed while keeping named zone. */
    resolveLocal(t->zZone, t, 1);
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
static void tvAtMillis(i64 ms, int off, int eType, TV *t){
  memset(t, 0, sizeof(*t));
  t->days = floorDiv(ms, 86400000);
  t->nanos = floorMod(ms, 86400000)*1000000;
  shiftTime(t, off);
  t->offset = off;
  t->eType = T_DT;
  convertTo(t, eType);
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
    i64 ms = nowMillis(ctx, sqlite3_user_data(ctx)!=0);
    if( ms ) tvAtMillis(ms, 0, eType, &t);
    else zErr = "cannot read the current time";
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
          int bNum, off = 0, bRealtime = sqlite3_user_data(ctx)!=0;
          i64 ms, utcDays, utcNanos;
          mapGet(&m, "timezone", &zZone, &r, &bNum);
          ms = nowMillis(ctx, bRealtime);
          if( ms==0 ){
            sqlite3_free(zZone);
            sqlite3_result_error(ctx, "cannot read the current time", -1);
            return;
          }
          utcDays = floorDiv(ms, 86400000);
          utcNanos = floorMod(ms, 86400000)*1000000;
          if( zZone==0 || !zoneOffsetAtUtc(zZone, utcDays, utcNanos, &off) ){
            sqlite3_free(zZone);
            sqlite3_result_error(ctx, "ArgumentError: unknown time zone", -1);
            return;
          }
          tvAtMillis(ms, off, eType, &t);
          if( t.eType==T_DT && zZone[0]!='+' && zZone[0]!='-' && strcmp(zZone, "Z")!=0 ){
            int zi;
            sqlite3_snprintf(sizeof(t.zZone), t.zZone, "%s", zZone);
            for(zi=0; t.zZone[zi]; zi++) if( t.zZone[zi]==' ' ) t.zZone[zi] = '_';
          }
          sqlite3_free(zZone);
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

/* Add sign*d to the point in time t. Returns 1, without changing t, if
** the arithmetic on a date could overflow 64 bits, here or later when the
** result's days are converted to seconds (days*86400). The bounds are far
** beyond any representable date (at most 3.7*10^11 days from 1970) yet
** keep the result within 6*10^13 days. A time without a date uses only
** d's seconds modulo one day, which cannot overflow. */
static int addDuration(TV *t, TV *d, int sign){
  if( hasDate(t->eType)
   && (t->days>(1LL<<44) || t->days<-(1LL<<44)
    || d->months>(1LL<<38) || d->months<-(1LL<<38)
    || d->ddays>(1LL<<44) || d->ddays<-(1LL<<44)
    || d->secs>(1LL<<60) || d->secs<-(1LL<<60)) ){
    return 1;
  }
  if( hasDate(t->eType) ){
    plusMonths(t, sign*d->months);
    t->days += sign*d->ddays;
    if( t->eType==T_DT && t->zZone[0] && (d->months || d->ddays) ){
      resolveLocal(t->zZone, t, 1);
    }
  }
  if( hasTime(t->eType) ){
    int zoned = t->eType==T_DT && t->zZone[0] && (d->secs || d->nsec);
    i64 total;
    if( zoned ) shiftTime(t, -t->offset);
    total = t->nanos + sign*((d->secs%86400)*1000000000LL + d->nsec);
    if( hasDate(t->eType) ) t->days += sign*(d->secs/86400) + floorDiv(total, NANOS_PER_DAY);
    t->nanos = floorMod(total, NANOS_PER_DAY);
    if( zoned ){
      zoneOffsetAtUtc(t->zZone, t->days, t->nanos, &t->offset);
      shiftTime(t, t->offset);
    }
  }else if( t->eType==T_DATE ){
    /* whole days of the time part */
    t->days += sign*(d->secs / 86400);
  }
  return 0;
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
      if( addDuration(&x, &y, op=='+' ? 1 : -1) ) goto overflow;
      resultTv(ctx, &x);
      return 1;
    }
    if( op=='+' && bx && by && x.eType==T_DUR && y.eType!=T_DUR ){
      if( addDuration(&y, &x, 1) ) goto overflow;
      resultTv(ctx, &y);
      return 1;
    }
    if( bx && by && x.eType==T_DUR && y.eType==T_DUR ){
      int s = op=='+' ? 1 : -1;
      if( addI64(&x.months, y.months, s) || addI64(&x.ddays, y.ddays, s)
       || addI64(&x.secs, y.secs, s) || addI64(&x.nsec, y.nsec, s)
       || normDuration(&x) ){
        goto overflow;
      }
      resultTv(ctx, &x);
      return 1;
    }
  }
  if( (op=='*' || op=='/') && bx && x.eType==T_DUR
   && (sqlite3_value_type(b)==SQLITE_INTEGER || sqlite3_value_type(b)==SQLITE_FLOAT) ){
    double f = sqlite3_value_double(b);
    double fm, fd, fsWhole, fNs;
    i64 mo, d, s, ns;
    if( op=='/' ){
      if( f==0.0 ){ sqlite3_result_error(ctx, "ArithmeticError: / by zero", -1); return 1; }
      f = 1.0/f;
    }
    fm = x.months*f;
    if( !fitsI64(fm) ) goto overflow;
    mo = (i64)fm;
    fd = x.ddays*f + (fm - mo)*30.436875;
    if( !fitsI64(fd) ) goto overflow;
    d = (i64)fd;
    fsWhole = (double)x.secs*f + (fd - d)*86400.0;
    if( !fitsI64(fsWhole) ) goto overflow;
    s = (i64)fsWhole;
    fNs = (fsWhole - (double)s)*1e9 + (double)x.nsec*f;
    fNs += fNs>=0.0 ? 1e-6 : -1e-6;
    if( !fitsI64(fNs) ){
      /* carry whole seconds out of a nanosecond count too big for 64 bits */
      double fCarry = trunc(fNs/1e9);
      if( !fitsI64(fCarry) || addI64(&s, (i64)fCarry, 1) ) goto overflow;
      fNs -= fCarry*1e9;
    }
    ns = (i64)fNs;
    x.months = mo; x.ddays = d; x.secs = s; x.nsec = ns;
    if( normDuration(&x) ) goto overflow;
    resultTv(ctx, &x);
    return 1;
  }
  if( op=='*' && by && y.eType==T_DUR
   && (sqlite3_value_type(a)==SQLITE_INTEGER || sqlite3_value_type(a)==SQLITE_FLOAT) ){
    return cypherTemporalArith(ctx, '*', b, a);
  }
  sqlite3_result_error(ctx, "TypeError: unsupported operation on temporal values", -1);
  return 1;
overflow:
  sqlite3_result_error(ctx, DURATION_OVERFLOW, -1);
  return 1;
}

/* ------------------------------------------------------------------ */
/* Components                                                           */
/* ------------------------------------------------------------------ */

/* Multiply whole seconds and add a fractional unit. Align their signs
** before checking INT64 bounds, including the first millisecond of INT64_MIN. */
static void resultScaled(sqlite3_context *ctx, i64 whole, int units, i64 sub,
                         const char *zError){
  i64 base;
  if( whole<0 && sub>0 ){ whole++; sub -= units; }
  if( whole>0 && sub<0 ){ whole--; sub += units; }
  if( whole<=INT64_MAX/units && whole>=INT64_MIN/units ){
    base = whole*units;
    if( (sub<=0 || base<=INT64_MAX-sub) && (sub>=0 || base>=INT64_MIN-sub) ){
      sqlite3_result_int64(ctx, base+sub);
      return;
    }
  }
  sqlite3_result_error(ctx, zError, -1);
}

/* x.key for a temporal value; returns 1 if handled (result set). */
int cypherTemporalComponent(sqlite3_context *ctx, sqlite3_value *v, const char *zKey){
  TV t;
  if( !tvFromValue(v, &t, 1) ) return 0;
  if( t.eType==T_DUR ){
    i64 compSecs, compNsec;
    normDuration(&t);
    /* Component accessors follow openCypher/java.time.Duration: nanosecondsOfSecond
    ** is non-negative [0, 999999999], with seconds floored accordingly. */
    compSecs = t.secs;
    compNsec = t.nsec;
    if( compNsec<0 ){
      if( compSecs==INT64_MIN ){
        sqlite3_result_error(ctx, "ArgumentError: duration out of range", -1);
        return 1;
      }
      compSecs--;
      compNsec += 1000000000LL;
    }
#define DK(name, val) if( sqlite3_stricmp(zKey, name)==0 ){ sqlite3_result_int64(ctx, (val)); return 1; }
    DK("years", t.months/12) DK("quarters", t.months/3) DK("months", t.months)
    DK("weeks", t.ddays/7) DK("days", t.ddays)
    DK("hours", compSecs/3600) DK("minutes", compSecs/60) DK("seconds", compSecs)
    if( sqlite3_stricmp(zKey,"milliseconds")==0 ){
      resultScaled(ctx, t.secs, 1000, t.nsec/1000000, "ArgumentError: duration milliseconds out of range");
      return 1;
    }
    if( sqlite3_stricmp(zKey,"microseconds")==0 ){
      resultScaled(ctx, t.secs, 1000000, t.nsec/1000, "ArgumentError: duration microseconds out of range");
      return 1;
    }
    if( sqlite3_stricmp(zKey,"nanoseconds")==0 ){
      resultScaled(ctx, t.secs, 1000000000, t.nsec, "ArgumentError: duration nanoseconds out of range");
      return 1;
    }
    DK("quartersOfYear", (t.months/3)%4) DK("monthsOfQuarter", t.months%3)
    DK("monthsOfYear", t.months%12) DK("daysOfWeek", t.ddays%7)
    DK("minutesOfHour", (compSecs/60)%60) DK("secondsOfMinute", compSecs%60)
    DK("millisecondsOfSecond", compNsec/1000000) DK("microsecondsOfSecond", compNsec/1000)
    DK("nanosecondsOfSecond", compNsec)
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
    i64 utcSec = t.days*86400LL - (i64)t.offset + floorDiv(t.nanos, 1000000000LL);
    i64 remNs = floorMod(t.nanos, 1000000000LL);
    if( sqlite3_stricmp(zKey,"epochSeconds")==0 ){ sqlite3_result_int64(ctx, utcSec); return 1; }
    if( sqlite3_stricmp(zKey,"epochMillis")==0 ){
      resultScaled(ctx, utcSec, 1000, remNs/1000000, "ArgumentError: epochMillis out of range");
      return 1;
    }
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
  t.eType = (hasZone(t.eType) || hasZone(eType)) ? T_DT : T_LDT;
  if( t.zZone[0] ){
    resolveLocal(t.zZone, &t, 1);
  }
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
  i64 months = 0, days = 0, dDays, dNanos, dSecs, dNs;
  int bDates, bHasZoneBoth;
  (void)argc;
  if( sqlite3_value_type(argv[1])==SQLITE_NULL || sqlite3_value_type(argv[2])==SQLITE_NULL ) return;
  if( !tvFromValue(argv[1], &a, 1) || !tvFromValue(argv[2], &b, 1)
   || a.eType==T_DUR || b.eType==T_DUR ){
    sqlite3_result_error(ctx, "TypeError: duration functions expect temporal values", -1);
    return;
  }
  /* When one side has a named zone and the other is local (date/localtime/localdatetime),
  ** resolve the local operand in the named zone (inheriting date if localtime). */
  if( a.eType==T_DT && a.zZone[0] && !hasZone(b.eType) ){
    if( !hasDate(b.eType) ) b.days = a.days;
    if( !hasTime(b.eType) ) b.nanos = 0;
    memcpy(b.zZone, a.zZone, sizeof(b.zZone));
    resolveLocal(b.zZone, &b, 0);
    b.eType = T_DT;
  }else if( b.eType==T_DT && b.zZone[0] && !hasZone(a.eType) ){
    if( !hasDate(a.eType) ) a.days = b.days;
    if( !hasTime(a.eType) ) a.nanos = 0;
    memcpy(a.zZone, b.zZone, sizeof(a.zZone));
    resolveLocal(a.zZone, &a, 0);
    a.eType = T_DT;
  }
  bHasZoneBoth = hasZone(a.eType) && hasZone(b.eType);
  if( bHasZoneBoth ){
    shiftTime(&b, a.offset - b.offset);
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
  /* Compute difference in (seconds, nanoseconds) without overflowing 64-bit nanoseconds. */
  dDays = b.days - a.days;
  dNanos = b.nanos - a.nanos;
  dSecs = dDays * 86400LL + dNanos / 1000000000LL;
  dNs = dNanos % 1000000000LL;
  if( dSecs>0 && dNs<0 ){ dSecs--; dNs += 1000000000LL; }
  if( dSecs<0 && dNs>0 ){ dSecs++; dNs -= 1000000000LL; }
  if( sqlite3_stricmp(zKind,"inMonths")==0 ){
    r.months = months;
  }else if( sqlite3_stricmp(zKind,"inDays")==0 ){
    r.ddays = dSecs / 86400LL;
  }else if( sqlite3_stricmp(zKind,"inSeconds")==0 ){
    r.secs = dSecs;
    r.nsec = dNs;
  }else{
    r.months = months;
    days = bDates ? dSecs / 86400LL : 0;
    r.ddays = days;
    r.secs = dSecs - days * 86400LL;
    r.nsec = dNs;
  }
  normDuration(&r);
  resultTv(ctx, &r);
}

/* cypher_temporal_epoch(seconds, nanos, bMillis) */
static void fnEpoch(sqlite3_context *ctx, int argc, sqlite3_value **argv){
  TV t;
  i64 extra = 0;
  int bMillis = argc>2 && sqlite3_value_int(argv[2]);
  if( sqlite3_value_type(argv[0])==SQLITE_NULL ) return;
  if( !bMillis && argc>1 ) extra = sqlite3_value_int64(argv[1]);
  if( !fromEpoch(&t, sqlite3_value_int64(argv[0]), extra, bMillis) ){
    sqlite3_result_error(ctx, "ArgumentError: epoch out of range", -1);
    return;
  }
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
