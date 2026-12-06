/*
** Cypherlite internal definitions: AST node types, parser context,
** and the string builder used by the translator.
*/
#ifndef SQLITE_CYPHER_INT_H
#define SQLITE_CYPHER_INT_H

#include "cypher.h"
#include <stddef.h>

typedef struct CypherStr CypherStr;
typedef struct CypherParse CypherParse;
typedef struct CypherToken CypherToken;
typedef struct CypherAst CypherAst;
typedef struct CypherExpr CypherExpr;
typedef struct CypherExprList CypherExprList;
typedef struct CypherNodePat CypherNodePat;
typedef struct CypherRelPat CypherRelPat;
typedef struct CypherPattern CypherPattern;
typedef struct CypherProj CypherProj;
typedef struct CypherProjList CypherProjList;
typedef struct CypherSetItem CypherSetItem;
typedef struct CypherClause CypherClause;
typedef struct CypherTranslator CypherTranslator;

/*
** Token: a slice of the source text. Not null-terminated.
*/
struct CypherToken {
  const char *z;
  int n;
  int iLine;
  int iCol;
  int bQuoted;        /* a `quoted` name */
};

/*
** Growable string buffer used by both the translator output and error
** messages.
*/
struct CypherStr {
  char *z;
  int n;
  int nAlloc;
  int nMax;           /* maximum byte length (0 = unlimited) */
  int oom;            /* 1 = OOM, 2 = exceeded nMax */
};

void cypherStrInit(CypherStr*);
void cypherStrAppend(CypherStr*, const char *z, int n);
void cypherStrAppendf(CypherStr*, const char *zFormat, ...);
void cypherStrAppendQuoted(CypherStr*, const char *z, int n);
char *cypherStrTake(CypherStr*);
void cypherStrFree(CypherStr*);

/*
** AST node kinds (clauses).
*/
#define CYPH_CLAUSE_MATCH         1
#define CYPH_CLAUSE_OPTIONAL_MATCH 2
#define CYPH_CLAUSE_WHERE         3   /* sub-clause of MATCH */
#define CYPH_CLAUSE_WITH          4
#define CYPH_CLAUSE_UNWIND        5
#define CYPH_CLAUSE_RETURN        6
#define CYPH_CLAUSE_CREATE        7
#define CYPH_CLAUSE_MERGE         8
#define CYPH_CLAUSE_SET           9
#define CYPH_CLAUSE_DELETE        10
#define CYPH_CLAUSE_DETACH_DELETE 11
#define CYPH_CLAUSE_REMOVE        12
#define CYPH_CLAUSE_UNION         13  /* separator: UNION [ALL] */
#define CYPH_CLAUSE_CALL          14  /* CALL { pSub } */
#define CYPH_CLAUSE_FOREACH       15  /* FOREACH (zUnwindAlias IN pUnwindExpr | pSub) */
#define CYPH_CLAUSE_MANDATORY_MATCH 16 /* MANDATORY MATCH: MATCH that fails when a row has no match */
#define CYPH_CLAUSE_FILTER       17  /* FILTER [WHERE] expression */
#define CYPH_CLAUSE_LOAD_CSV     18  /* LOAD CSV [WITH HEADERS] FROM pUnwindExpr AS zUnwindAlias */

/*
** Expression kinds.
*/
#define CYPH_EXPR_NULL       1
#define CYPH_EXPR_TRUE       2
#define CYPH_EXPR_FALSE      3
#define CYPH_EXPR_INT        4
#define CYPH_EXPR_FLOAT      5
#define CYPH_EXPR_STRING     6
#define CYPH_EXPR_PARAM      7   /* $name */
#define CYPH_EXPR_VAR        8   /* bare identifier */
#define CYPH_EXPR_PROP       9   /* expr.name */
#define CYPH_EXPR_LABEL_TEST 10  /* expr:Label */
#define CYPH_EXPR_LIST       11
#define CYPH_EXPR_MAP        12
#define CYPH_EXPR_FUNC       13  /* name(args) */
#define CYPH_EXPR_BINOP      14
#define CYPH_EXPR_UNARYOP    15
#define CYPH_EXPR_IN         16
#define CYPH_EXPR_IS_NULL    17
#define CYPH_EXPR_IS_NOT_NULL 18
#define CYPH_EXPR_AND        19
#define CYPH_EXPR_OR         20
#define CYPH_EXPR_NOT        21
#define CYPH_EXPR_STAR       22  /* RETURN count(*) */
#define CYPH_EXPR_CASE       23  /* pLeft = test (or NULL), pList = when,then,...; pRight = else */
#define CYPH_EXPR_STARTS     24  /* pLeft STARTS WITH pRight */
#define CYPH_EXPR_ENDS       25
#define CYPH_EXPR_CONTAINS   26
#define CYPH_EXPR_REGEX      27  /* pLeft =~ pRight */
#define CYPH_EXPR_XOR        28
#define CYPH_EXPR_INDEX      29  /* pLeft[pRight] */
#define CYPH_EXPR_SLICE      30  /* pLeft[pList->apExpr[0] .. pList->apExpr[1]] (either may be NULL) */
#define CYPH_EXPR_PATTERN    31  /* pattern predicate; pPattern */
#define CYPH_EXPR_POW        32  /* pLeft ^ pRight */
#define CYPH_EXPR_LISTCOMP   33  /* [zStr IN pLeft WHERE pRight | pList[0]] */
#define CYPH_EXPR_QUANT      34  /* all/any/none/single (iOp 0..3) (zStr IN pLeft WHERE pRight) */
#define CYPH_EXPR_REDUCE     35  /* reduce(zStr = pLeft, azKeys[0] IN pList[0] | pList[1]) */
#define CYPH_EXPR_MAPPROJ    36  /* pLeft {items}: azKeys[i] (".*" for all) and pList */
#define CYPH_EXPR_PATCOMP    37  /* [pPattern WHERE pRight | pList[0]]; iOp 1: EXISTS { },
                                 ** 2: COUNT { }, 3: COLLECT { } (patterns in pPattern or
                                 ** pList, WHERE in pRight, COLLECT's value in pLeft) */
/* A label expression (n:A|B, (n:!A), n:%) is a tree of CYPH_EXPR_AND, OR
** and NOT over CYPH_EXPR_LABEL_TEST leaves (zStr, no pLeft) and
** CYPH_EXPR_STAR (any label). n:<expr> in an expression is a LABEL_TEST
** with pLeft = n, zStr = NULL and the tree in pRight. */

struct CypherExpr {
  int eOp;
  int iOp;            /* sub-operator for BINOP/UNARYOP: '=','<','>','+'... */
  char *zStr;         /* string or float literal, identifier, function, key or parameter */
  long long iVal;     /* integer literal */
  CypherExpr *pLeft;
  CypherExpr *pRight;
  CypherExprList *pList;  /* function args, list elements, map values */
  char **azKeys;          /* for MAP: keys aligned with pList entries */
  CypherPattern *pPattern;/* for PATTERN */
  CypherClause *pSub;     /* for full EXISTS / COUNT / COLLECT { ... } subqueries */
};

struct CypherExprList {
  int nExpr;
  int nAlloc;
  CypherExpr **apExpr;
};

/*
** Node pattern: (var :Label1 :Label2 {props})
*/
struct CypherNodePat {
  char *zVar;          /* may be NULL for anonymous */
  int nLabel;
  char **azLabels;
  CypherExpr *pProps;  /* MAP expression, or NULL */
  CypherExpr *pLabelExpr; /* label expression other than :A:B, or NULL */
  CypherExpr *pWhere;  /* (n WHERE ...), until moved to the clause */
};

/*
** Relationship pattern: -[var :T1 |T2 *min..max {props}]->
** Direction: 0 = undirected, 1 = left->right, -1 = right->left
*/
struct CypherRelPat {
  char *zVar;
  int nType;
  char **azTypes;
  int eDir;
  int iMin;
  int iMax;           /* -1 for unbounded */
  int bVarLen;        /* 1 if * was given */
  CypherExpr *pProps;
  CypherExpr *pWhere;  /* -[r WHERE ...]-, until moved to the clause */
};

/*
** Pattern: alternating nodes and relationships.
** apNode has nNode entries; apRel has nNode-1 entries (each connects
** apNode[i] to apNode[i+1]).
*/
struct CypherPattern {
  char *zPathVar;     /* p in "p = (a)-->(b)", or NULL */
  int eShortest;      /* 1: shortestPath(...), 2: allShortestPaths(...) */
  int nNode;
  CypherNodePat **apNode;
  CypherRelPat **apRel;
};

/*
** RETURN / WITH projection item.
*/
struct CypherProj {
  CypherExpr *pExpr;
  char *zAlias;       /* may be NULL */
  char *zText;        /* the expression as written, used as the column name */
};

struct CypherProjList {
  int nItem;
  int nAlloc;
  CypherProj **apItem;
  int bDistinct;
  int bStar;          /* RETURN * / WITH * */
  /* Trailing modifiers */
  CypherExprList *pOrderBy;
  int *aOrderDir;     /* 1 = ASC, -1 = DESC */
  CypherExpr *pSkip;
  CypherExpr *pLimit;
  CypherExpr *pWhere; /* WITH-only post-filter */
};

/*
** SET item: kind = 0 (n.prop = expr), 1 (n = map / replace),
** 2 (n :Label add), 3 (n += map / merge).
** REMOVE item: kind = 4 (n.prop), 5 (n:Label).
*/
struct CypherSetItem {
  int eKind;
  char *zVar;
  char *zProp;        /* kind 0 */
  char *zLabel;       /* kind 2 */
  CypherExpr *pValue; /* kind 0/1/3 */
};

/*
** Generic clause node.
*/
struct CypherClause {
  int eClause;
  /* MATCH / OPTIONAL MATCH */
  int nPattern;
  CypherPattern **apPattern;
  CypherExpr *pWhere;
  /* RETURN / WITH */
  CypherProjList *pProj;
  /* UNWIND (also FOREACH, and LOAD CSV: the URL and the row variable) */
  CypherExpr *pUnwindExpr;
  char *zUnwindAlias;
  /* LOAD CSV */
  int bCsvHeaders;    /* WITH HEADERS was given */
  char cCsvDelim;     /* FIELDTERMINATOR, ',' by default */
  /* CREATE / MERGE */
  /* (reuses apPattern + nPattern) */
  /* SET */
  int nSet;
  CypherSetItem **apSet;
  /* MERGE: ON CREATE SET / ON MATCH SET items */
  int nOnCreate;
  CypherSetItem **apOnCreate;
  int nOnMatch;
  CypherSetItem **apOnMatch;
  /* UNION */
  int bAll;
  /* CALL { ... } and FOREACH: the clauses inside */
  CypherClause *pSub;
  char *zProc;        /* CALL name(...): the procedure (db.labels), see pProj for YIELD */
  CypherExprList *pProcArgs;  /* its arguments, if given in ( ) */
  int bProcArgs;      /* ( ) was given (else arguments come from parameters) */
  /* DELETE / DETACH DELETE */
  CypherExprList *pDelTargets;
  /* where the clause starts in the query text, or NULL */
  const char *zSrc;
  /* link */
  CypherClause *pNext;
};

/*
** Whole query AST root.
*/
struct CypherAst {
  CypherClause *pFirst;
  CypherClause *pLast;
};

/*
** Arena-allocated parse context. All allocations made during parsing
** are chained on pArena and freed in one shot by cypherParseFree().
*/
typedef struct CypherArena CypherArena;
struct CypherParse {
  sqlite3 *db;
  const char *zSrc;
  const char *zCursor;
  int iLine;
  int iCol;
  CypherAst *pAst;
  char *zErrMsg;
  int rc;
  int nErr;
  CypherArena *pArena;
  CypherToken sNext;       /* one-token lookahead from the lexer */
  int bHaveNext;
  const char *zPrevEnd;    /* end of the last token consumed */
  int nDepth;              /* current nesting, limited to CYPHER_MAX_DEPTH */
  int bTooDeep;            /* nDepth went past the limit */
  int nMaxSql;             /* SQLITE_LIMIT_SQL_LENGTH cap for translated SQL */
};

/*
** Nesting limits. The parser recurses once or more per level of nested
** parentheses, lists, maps, function calls, CASE, label expressions,
** types and subqueries, using about 1.5 KB of stack per level; past
** CYPHER_MAX_DEPTH levels a query fails with "SyntaxError: expression
** nested too deeply" instead of overflowing the stack.
**
** Loops such as 1+1+...+1, x IS NULL IS NULL ... and x[0][0]... nest the
** expression tree without nesting the parser. (Runs of AND, OR and XOR,
** and comparison chains, are built as balanced trees, so they stay
** shallow however long they are.) The translator walks the tree
** recursively and SQLite then compiles SQL nested about as deeply, so a
** tree may be at most CYPHER_MAX_EXPR_DEPTH deep, a CALL { } or FOREACH
** body or an IS [NOT] NULL test counting as two levels.
**
** Measured on arm64 at -O2, no query within these limits used more than
** about 350 KB of stack to prepare (parse, translate and compile in
** SQLite), within the 512 KB that macOS gives secondary threads. That
** does not cover SQLite's own work on long chains of WITH clauses, which
** it limits itself (to a few hundred) and which can need more.
*/
#ifndef CYPHER_MAX_DEPTH
# define CYPHER_MAX_DEPTH 200
#endif
#ifndef CYPHER_MAX_EXPR_DEPTH
# define CYPHER_MAX_EXPR_DEPTH 500
#endif

void *cypherAlloc(CypherParse*, size_t);
char *cypherStrDup(CypherParse*, const char *z, int n);
void cypherParseInit(CypherParse*, sqlite3 *db, const char *zSrc);
void cypherParseFree(CypherParse*);
void cypherParseError(CypherParse*, const char *zFmt, ...);

/*
** Lexer.
*/
#define CYPH_TK_EOF        0
#define CYPH_TK_ID         1
#define CYPH_TK_INT        2
#define CYPH_TK_FLOAT      3
#define CYPH_TK_STRING     4
#define CYPH_TK_PARAM      5
#define CYPH_TK_LP         6   /* ( */
#define CYPH_TK_RP         7
#define CYPH_TK_LB         8   /* [ */
#define CYPH_TK_RB         9
#define CYPH_TK_LC         10  /* { */
#define CYPH_TK_RC         11
#define CYPH_TK_COMMA      12
#define CYPH_TK_COLON      13
#define CYPH_TK_SEMI       14
#define CYPH_TK_DOT        15
#define CYPH_TK_DOTDOT     16
#define CYPH_TK_PIPE       17
#define CYPH_TK_DASH       18  /* - */
#define CYPH_TK_ARROW_R    19  /* -> */
#define CYPH_TK_ARROW_L    20  /* <- */
#define CYPH_TK_STAR       21
#define CYPH_TK_PLUS       22
#define CYPH_TK_SLASH      23
#define CYPH_TK_PERCENT    24
#define CYPH_TK_EQ         25
#define CYPH_TK_NE         26
#define CYPH_TK_LT         27
#define CYPH_TK_LE         28
#define CYPH_TK_GT         29
#define CYPH_TK_GE         30
#define CYPH_TK_PLUSEQ     31  /* += */
#define CYPH_TK_REGEX      32  /* =~ */
#define CYPH_TK_CARET      33  /* ^ */
#define CYPH_TK_BANG       34  /* ! (label negation) */
#define CYPH_TK_AMP        35  /* & (label conjunction) */
#define CYPH_TK_CONCAT     36  /* || */

/* keywords -- shared range; the lexer maps a known identifier to one of these */
#define CYPH_KW_MATCH      100
#define CYPH_KW_OPTIONAL   101
#define CYPH_KW_WHERE      102
#define CYPH_KW_WITH       103
#define CYPH_KW_RETURN     104
#define CYPH_KW_CREATE     105
#define CYPH_KW_MERGE      106
#define CYPH_KW_SET        107
#define CYPH_KW_DELETE     108
#define CYPH_KW_DETACH     109
#define CYPH_KW_UNWIND     110
#define CYPH_KW_ORDER      111
#define CYPH_KW_BY         112
#define CYPH_KW_SKIP       113
#define CYPH_KW_LIMIT      114
#define CYPH_KW_DISTINCT   115
#define CYPH_KW_AS         116
#define CYPH_KW_AND        117
#define CYPH_KW_OR         118
#define CYPH_KW_NOT        119
#define CYPH_KW_IN         120
#define CYPH_KW_IS         121
#define CYPH_KW_NULL       122
#define CYPH_KW_TRUE       123
#define CYPH_KW_FALSE      124
#define CYPH_KW_ASC        125
#define CYPH_KW_DESC       126
#define CYPH_KW_CASE       127
#define CYPH_KW_WHEN       128
#define CYPH_KW_THEN       129
#define CYPH_KW_ELSE       130
#define CYPH_KW_END        131
#define CYPH_KW_STARTS     132
#define CYPH_KW_ENDS       133
#define CYPH_KW_CONTAINS   134
#define CYPH_KW_XOR        135
#define CYPH_KW_REMOVE     136
#define CYPH_KW_UNION      137
#define CYPH_KW_ALL        138
#define CYPH_KW_ON         139
#define CYPH_KW_ASCENDING  140
#define CYPH_KW_DESCENDING 141

int cypherLexerNext(CypherParse *p, CypherToken *pOut, int *peTok);
int cypherLexerPeek(CypherParse *p, CypherToken *pOut, int *peTok);
int cypherKeywordCode(const char *z, int n);
int cypherIsCypherKeyword(const char *z, int n);

/*
** Parser entry: build the AST from the tokens. Returns SQLITE_OK on
** success; on error sets p->zErrMsg and returns a non-zero code.
*/
int cypherParse(CypherParse *p);
int cypherIsAggName(const char *zName);
int cypherFiniteFloatLiteral(const char *z);
int cypherJsonNumber(const char *z, int n, sqlite3_int64 *pInt, double *pReal);
int cypherIntFloatCompare(sqlite3_int64 i, double r);
int sqlite3CypherParseOnly(sqlite3*, const char *zCypher, char **pzErrOut);

/*
** Schema commands (CREATE/DROP INDEX and CONSTRAINT). Returns 1 and writes
** the SQL to pOut if the statement is one, else 0.
*/
int cypherParseSchema(CypherParse *p, CypherStr *pOut);

/*
** Translator: walk the AST and produce SQL. Bootstraps the graph
** schema on the connection the first time it is invoked.
*/
int cypherTranslate(CypherParse *p, CypherStr *pOut);
int cypherEnsureSchema(sqlite3 *db);
int cypherEnsureScratch(sqlite3 *db, int nRowCols, int nOutCols, int nSave, int bNeedDel);

/* Most value columns (c0..) a write may use in temp.cypher_rows and
** temp.cypher_out; the tables grow as needed (SQLite allows 2000). */
#define CYPHER_NSLOT 1900

/*
** Cached metadata for a user-defined index on cypher_nodes or cypher_edges.
** Refreshed lazily whenever PRAGMA main.schema_version changes.
*/
#define CYPHER_IDX_NODE_PARTIAL 1  /* ON cypher_nodes(prop) WHERE cypher_has_label(labels,'L') */
#define CYPHER_IDX_NODE_GLOBAL  2  /* ON cypher_nodes(prop) without WHERE */
#define CYPHER_IDX_EDGE_VC_OUT  3  /* ON cypher_edges(src,cypher_orderkey(prop),...) WHERE type='T' */
#define CYPHER_IDX_EDGE_VC_IN   4  /* ON cypher_edges(dst,cypher_orderkey(prop),...) WHERE type='T' */

typedef struct CypherIdx CypherIdx;
struct CypherIdx {
  int eKind;
  char *zName;
  char *zScope;       /* label (node partial), type (edge vc), or NULL */
  char *zProp;        /* first indexed property key */
  int bPropCol;       /* 1 if indexed expression is "prop_<zProp>" */
  int bUnique;        /* 1 if UNIQUE index */
};

/*
** Per-connection state. Tracks whether the schema has already been
** bootstrapped on this connection so we do not re-check on every query.
*/
typedef struct CypherConn CypherConn;
struct CypherConn {
  int bSchemaReady;
  int bLabelTable;    /* cypher_node_labels exists (see cypher_storage.c) */
  int bCountsTable;   /* cypher_counts exists and is populated */
  int iSchemaCookie;  /* schema version that zPropCols and aIdx were read at */
  char *zPropCols;    /* ",n:key,r:key," for each prop_<key> generated column */
  CypherIdx *aIdx;    /* cached indexes on cypher_nodes and cypher_edges */
  int nIdx;
  /* Random per-connection token that cypher_exec() requires, so that only
  ** SQL generated by the translator can run a multi-statement write. */
  char zExecToken[33];
  /* While cypher_exec() runs a query's script: the outer statement's time
  ** (Julian day milliseconds), so that every statement of the script reads
  ** the same clock, as one Cypher statement should. 0 otherwise. */
  sqlite3_int64 iExecTime;
  /* The directory LOAD CSV may read files from, as a canonical absolute
  ** path, or NULL while LOAD CSV is disabled (see cypher_csv.c). */
  char *zImportDir;
};

void cypherConnClearIdx(CypherConn *pConn);

/*
** Number of SQL statements in zSql, counting ';' terminators outside
** string literals and quoted identifiers (a final statement without ';'
** counts too).
*/
int cypherCountStatements(const char *zSql);

CypherConn *cypherConnGet(sqlite3 *db);

/* Temporal values (cypher_temporal.c). */
#define CYPHER_TEMPORAL_SUBTYPE 84  /* 'T' */
#define CYPHER_NAN_SUBTYPE      78  /* 'N' */
int cypherIsNaN(sqlite3_value *v);
void cypherResultNaN(sqlite3_context *ctx);
void cypherResultDouble(sqlite3_context *ctx, double r);
double cypherQuietNaN(void);
int cypherTemporalRegister(sqlite3 *db);
sqlite3_int64 cypherClockMillis(sqlite3_context *ctx, int realtime);
int cypherIsTemporal(sqlite3_value *v);
int cypherTemporalRank(sqlite3_value *v);
int cypherTemporalTextRank(const char *z);
int cypherTemporalTextRankN(const char *z, int n);
int cypherTemporalCmp(sqlite3_value *a, sqlite3_value *b, int bEq);
int cypherTemporalCmpText(const char *za, int na, const char *zb, int nb, int bEq);
void cypherTemporalSortKey(sqlite3_value *v, sqlite3_str *s);
void cypherTemporalSortKeyText(const char *z, int n, sqlite3_str *s);
int cypherTemporalArith(sqlite3_context *ctx, int op, sqlite3_value *a, sqlite3_value *b);
int cypherTemporalComponent(sqlite3_context *ctx, sqlite3_value *v, const char *zKey);

/* JSON lists and maps keep every value as it was. A float is written with
** the fewest digits that read back as the same double (cypher_hook.c), and
** a temporal as {"_temporal":"text"}, as a NaN is {"_nan":1}
** (cypher_values.c). */
int cypherJsonReal(double r, char *buf, int nBuf);
int cypherJsonIsTemporal(const char *z, int n, const char **pz, int *pn);
char *cypherJsonOut(const char *z, int n, int *pn);

/* LOAD CSV (cypher_csv.c). */
int cypherCsvRegister(sqlite3 *db);
int cypherCsvSetImportDir(sqlite3 *db, const char *zDir, char **pzErr);

/* Native bidirectional BFS (cypher_bfs.c). */
int cypherBfsRegister(sqlite3 *db);

/*
** Identifier validator. Cypher allows letters, digits, and underscores
** in identifiers but we additionally enforce that translated SQL is
** injection-safe by rejecting backticks, quotes, and semicolons.
*/
int cypherIdentSafe(const char *z, int n);

#endif /* SQLITE_CYPHER_INT_H */
