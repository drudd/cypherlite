# Changelog

All notable changes to Cypherlite are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Cypherlite uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html): until 1.0.0, a
minor version (0.x.0) may change the storage format or behaviour, and a
patch version (0.x.y) only fixes bugs.

Each release's binaries for Windows and Linux are on the
[releases page](https://github.com/faridani/cypherlite/releases).

## [Unreleased]

### Added

- `AGENTS.md`, the notes for coding agents: the goals (100% openCypher
  compatibility, as fast as SQLite), how every pull request is judged on
  the compatibility and speed metrics, and the charts and documents each
  step updates. `CLAUDE.md` loads it for Claude Code.

## [0.5.0] - 2026-12-06

Indexed lookups, relationship scans by type, shortest paths and lookups by
`id()` are much faster on large graphs (see Changed and Fixed), and writing
a relationship costs more. The graph schema moves to version 3, hence a
minor version: the first Cypher statement that can write a graph made by an
earlier version adds the new relationship indexes, and earlier versions
still read and write the graph afterwards. Official M23 compatibility stays
at 3,878 of 3,897 scenarios (99.5%).

### Added

- A relationship index with a direction, `CREATE INDEX FOR ()-[r:T]->() ON
  (r.p)`, keeps each node's outgoing `T` relationships in `p` order
  (`()<-[r:T]-()` the incoming ones), so a query that starts from one node
  reads them already sorted. Earlier versions ignored the direction. Unnamed
  ones are named `index_T_p_out` and `index_T_p_in`, and `()-[r:T]-()` still
  indexes the property alone, now of `T` relationships only.
- `cypherlite/tool/bench-scale.py` times indexed lookups, relationship
  scans, counts, shortest paths and relationship writes on a graph of
  10,000 nodes. `cypherlite/tool/bench-history.py` times a fixed set of
  graph, expression and write workloads that every release can run, and the
  README charts how much faster each release runs them than v0.1.0
  (`cypherlite/tool/plot-performance.py`).

### Changed

- `shortestPath()` and `allShortestPaths()` search breadth-first in C (the
  `cypher_bfs` table), from both ends when both nodes are known, instead of
  walking every path up to the length bound with a recursive CTE. On a graph
  of 600 nodes with six relationships each, a 6-hop `shortestPath()` takes
  0.14 ms instead of 250 ms and `allShortestPaths()` 2.1 ms instead of
  229 ms; without a length bound, `shortestPath()` takes 0.14 ms, where
  0.4.0 had not answered after 20 minutes. A minimum length above 1,
  properties in the relationship pattern, or a `WHERE` that names the path
  or its relationships still walk the paths, because they decide which
  paths count.
- `CREATE INDEX FOR (n:L) ON (n.p)` indexes only nodes with label `L`, and a
  lookup by the property searches the index before reading
  `cypher_node_labels`: finding one of 9,000 nodes by an indexed property
  takes 0.039 ms instead of 3.9 ms. Indexes made by earlier versions still
  serve lookups.
- `UNWIND $ids AS x MATCH (n:L {p: x})`, and the same with `MERGE`, search a
  declared index on `p` instead of building a temporary index over every
  node with the label: three ids among 9,000 nodes take 0.16 ms instead of
  18 ms to match and 0.40 ms instead of 36 ms to merge.
- The relationship indexes cover the columns a pattern reads: `(src, type,
  id, dst)`, `(dst, type, id, src)`, and the new `(type, src, id, dst)`, so
  `MATCH ()-[r:T]->()` reads only `T` relationships. Counting 500 of 53,606
  relationships takes 0.22 ms instead of 7.3 ms.
- `MATCH (n) RETURN count(n)` and `MATCH (n:L) RETURN count(*)` count rows
  of `cypher_nodes` or `cypher_node_labels` without loading the nodes:
  9,000 labelled nodes take 1.1 ms instead of 4.5 ms.
- Writing a relationship updates three indexes of four columns instead of
  two of two: inserting 200,000 relationships with SQL takes 943 ms instead
  of 620 ms, and `DETACH DELETE` of 200 nodes with 68,400 relationships
  195 ms instead of 144 ms. Creating relationships through Cypher, where
  finding the nodes costs more, takes the same time as before.

### Fixed

- An aggregate inside a list comprehension, `reduce()` or a list,
  `[x IN [count(*)] | x]` or `reduce(s = 0, x IN [count(*), sum(1)] | s +
  x)`, failed with `misuse of aggregate`, and each level of nesting made the
  SQL longer: eight nested comprehensions compiled to 42,655 characters,
  now 1,746.
- `id(n) = expression` scanned every node or relationship for each row,
  unless the expression was a literal or a parameter, and with two such
  patterns it scanned every pair of nodes. It now finds the row by its id:
  over 1,000 nodes, `UNWIND range(0, 199) AS i MATCH (a), (b) WHERE id(a) =
  i % 1000 + 1 AND id(b) = (i * 7) % 1000 + 1` takes 0.14 ms instead of
  12 s, and over 100,000 nodes, `UNWIND` of 1,000 ids with `MATCH (n) WHERE
  id(n) = x` takes 0.31 ms instead of 3.7 s. `id(a) = id(b)` compares the
  two ids directly.

## [0.4.0] - 2026-12-06

Official M23 compatibility increases from 3,861 to 3,878 of 3,897 scenarios
(99.5%). The Neo4j manual suite reproduces the results of 804 of 1,369
examples (58.7%). Temporal properties are stored in a new form (see
Changed); a database written by an earlier version still reads as before.

### Added

- The README charts the share of official openCypher TCK scenarios that pass
  at each commit on main, drawn by `cypherlite/tool/plot-compliance.py`.

### Changed

- A quantifier over a literal list of up to 8 elements, also one named in
  `WITH`, tests each element directly instead of building the list as JSON
  and reading it back with `json_each()`, with the same answer as for a
  longer list. A quantifier over `range(...)` streams its integers, and
  arithmetic on two integers skips the checks for other types. `any()`
  over 100,000 three-element lists takes 58 ms instead of 200 ms, `any()`
  over a literal list on 100,000 rows 51 ms instead of 167 ms, and `any()`
  over `range(1, 100000)` 20 ms instead of 33 ms.
- In the JSON of properties, lists and maps a temporal is stored as
  `{"_temporal":"2026-12-04"}`, as a NaN is `{"_nan":1}`, and a float with
  as many digits as it needs. A query's result still shows a temporal as its
  text, and the Python and Node.js bindings decode the tag. Temporal
  properties written by earlier versions are plain text and still read back
  as text.

### Fixed

- A temporal in a property, list or map came back as a string. A stored
  `date()` did not equal the same date, `WHERE n.d > date(...)` found
  nothing, times sorted as text rather than by instant, and two durations
  read from properties were joined as strings instead of added (TCK
  Temporal8 [6], WithOrderBy1 [37], [38] and [41]).
- A float in a property, list or map kept only 15 significant digits:
  `CREATE (n {f: 0.1 + 0.2}) RETURN n.f = 0.1 + 0.2` was false. Lists now
  print the fewest digits that read back as the same float, so `[1.0 / 3]`
  shows `[0.3333333333333333]` and `[0.1]` still shows `[0.1]`.
- A string literal in a pattern, `(n {b: 'true'})`, matched a boolean or a
  temporal with the same text, and so did `n.d = '2026-12-04'` when an index
  on a property column served it.

- In `WITH ... WHERE`, a quantifier, list comprehension or `reduce()`
  variable with the same name as an alias of that `WITH` refers to the list
  element: `WITH 99 AS x, [1, 2, 3] AS l WHERE any(x IN l WHERE x = 2)`
  returned no rows.

## [0.3.1] - 2026-12-06

### Fixed

- A name in backticks may contain a double quote, as in `` n.`a"b` ``; it
  raised a syntax error. A map projection or `REMOVE` of a property whose
  name contains a double quote or a backslash now works: the backslash case
  removed nothing.
- `CREATE INDEX` and `DROP INDEX ... IF EXISTS` accept an index name in
  backticks; they were read as SQL and failed.

## [0.3.0] - 2026-12-06

Official M23 compatibility increases from 3,784 to 3,861 of 3,897 scenarios
(99.1%). The Neo4j manual suite reproduces the results of 793 of 1,369
examples (57.9%).

### Added

- Floating-point `NaN`, such as `0.0 / 0.0`, `sqrt(-1)` or
  `toFloat('NaN')`, stays `NaN` instead of becoming null. It equals nothing,
  and ordering it against a number is false; `ORDER BY` sorts it after every
  number; `min()` and `max()` treat it as the largest number; `sum()`,
  `avg()`, `stDev()`, `stDevP()`, `percentileCont()` and `percentileDisc()`
  return `NaN` when they meet it; and properties, lists and maps hold it.
  The Python and Node.js bindings return it as a native `NaN`. `MERGE` with
  a `NaN` property value raises `SemanticError: MergeReadOwnWrites`, as
  with null.
- `EXISTS { }`, `COUNT { }` and `COLLECT { }` take full read subqueries,
  with `WITH`, `UNWIND`, `OPTIONAL MATCH`, `UNION`, `ORDER BY`, `SKIP`,
  `LIMIT` and aggregation. An update clause inside one is an
  `InvalidClauseComposition` error, and its `WITH` cannot redeclare a
  variable of the enclosing query.
- `MERGE p = (a)-[:R]->(b)` binds a path on both a match and a creation.
  Its nodes and relationships follow the order in the pattern. Repeating
  a node variable in a new pattern creates one node with all its labels
  and properties.
- Queries can bind numbered parameters such as `$1` and `$12`, including
  through the Node.js binding. Property updates accept grouped variables
  such as `SET (n).name = 'Ada'` and `REMOVE (r).weight`.
- `LOAD CSV [WITH HEADERS] FROM url AS row [FIELDTERMINATOR 'c']` reads CSV
  files (RFC 4180 quoting) as lists or maps of strings. It is off by
  default, and no query can turn it on: the application names a directory
  with the C function `cypherlite_set_import_dir()` or Python's
  `Connection.set_import_dir()` (the `cypherlite` shell, and so the Node.js
  binding, reads the environment variable `CYPHERLITE_IMPORT_DIR`), and
  queries may then read `file:` URLs inside that directory only.
- `DELETE` and `DETACH DELETE` accept any expression that holds a node, a
  relationship or a path, such as `DELETE friends[0]`, `DELETE m.key` or
  `DELETE nodes(p)[1]`. Deleting a path deletes its nodes and relationships.

### Fixed

- The SQL of a query grew exponentially with its nesting, because list
  comprehensions, quantifiers, `reduce()`, simple `CASE`, map projections
  and list conversions repeated their operand: 16 nested list
  comprehensions translated to 9.6 MB of SQL, and 12 nested `any()` to
  92 MB. A long operand is now computed once, so these take 2 to 6 KB, and
  a translation longer than SQLite's `SQLITE_LIMIT_SQL_LENGTH` stops with
  `statement too long`.
- `reduce()` over an aggregate, as in
  `reduce(a = 0, y IN collect(x) | a + y)`, raised `misuse of aggregate`.
- Quantifiers count their predicate with small aggregates, `=~` compiles its
  pattern once, and `collect()`, map projections and list literals build
  their JSON in one call: `any()` over 100,000 three-element lists takes
  234 ms instead of 580 ms, `=~` on 200,000 strings 77 ms instead of 154 ms,
  and `collect()` of 200,000 strings 69 ms instead of 115 ms.
- A string parameter, or a list of string literals after `IN`, no longer
  matches a boolean, a temporal or a `NaN` with the same spelling:
  `n.flag = $p` with `$p = 'true'` matched `true`.
- A relationship is matched at most once in one `MATCH`, also when a pattern
  is variable-length: reusing a relationship variable within a pattern raises
  `RelationshipUniquenessViolation`, and a variable-length walk never reuses
  a relationship that another pattern of the same `MATCH` matched.
- A list of relationships bound earlier can be matched again as a
  variable-length pattern (`MATCH (x)-[rs*]->(y)`).
- `keys()` of a node or relationship leaves out null properties; a map keeps
  its null entries.
- `WITH DISTINCT ... WHERE` can filter on the projected aliases.
- `type(r)` of a relationship that the query deleted returns its type
  instead of null.
- `CREATE` accepts a node held in a value variable
  (`WITH [a][0] AS na CREATE (na)-[:R]->(b)`), and raises `TypeError` for a
  value that is not a node.
- List slices and `tail()` read only as much of the list as they return:
  200 three-element slices of a 10,000-element list take 0.65 ms instead of
  12.2 ms. Slicing a value that is not a list raises `TypeError`, where it
  used to wrap the value in a list (`'abc'[0..1]` gave `["abc"]`).
- `DELETE` of nodes, relationships or paths held in values, such as the
  elements of a collected list, checks their types and gathers their ids in
  one pass instead of re-reading each value: deleting 2,000 nodes through a
  collected list takes 11.9 ms instead of 31.9 ms.
- When several input rows merge the same new pattern, only its first row
  runs `ON CREATE`. The other rows run `ON MATCH`. Relationship merges
  find the first row for every distinct pattern in one pass over sorted
  keys, eliminating a separate scan for each input row.
- `SET` refreshes the properties and labels of a node or relationship held
  in a value variable. `keys(null)` returns null, and `keys({})` returns
  an empty list.
- `UNWIND` preserves the types of computed elements in a literal list,
  including times and durations alongside strings with the same spelling.
- Matching or merging a node by a value that changes from row to row, as in
  `UNWIND $rows AS row MERGE (n:Person {id: row.id})`, compared every row
  with every candidate node, and `MERGE` also read every node in the
  database once per row to find the missing ones: merging 8,000 nodes took
  55 s. Each row now looks its node up by key, so 8,000 rows take 0.09 s and
  32,000 rows 0.26 s. The same holds for `MATCH` (8,000 rows: 26 s, now
  0.03 s), `OPTIONAL MATCH` and `EXISTS { MATCH ... }` with such a node.
  Two such nodes per row, as in
  `UNWIND $rows AS r MATCH (a {id: r.a}), (b {id: r.b})`, took time cubic
  in the rows (400 rows: 30 s) and now take 12 ms.
- Type errors for a list of maps, nodes or relationships set as a property
  (`SET n.key = [{...}]`; `CREATE` and `SET n = {...}` / `SET n += {...}`
  still accept one), a node or relationship as a predicate (`WHERE n`), and
  a property of a path.
- An expression that aggregates may use outside its aggregating functions only
  grouping keys that are variables or property accesses
  (`AmbiguousAggregationExpression`), and `ORDER BY` after `DISTINCT` or
  aggregation may not use variables the projection removed
  (`UndefinedVariable`).
- String literals decode `\uXXXX` and `\UXXXXXXXX` escapes and reject invalid ones.
- A quantifier or list comprehension that applies `%` to a variable over a
  literal list of strings and booleans raises
  `SyntaxError: InvalidArgumentType` at compile time, as openCypher requires,
  also where that `%` would never be evaluated.
- Setting properties (`SET n.p = ...`, `SET n = ...`, `SET n += ...`) on many
  nodes or relationships took time quadratic in their number, because each
  target's row was found by scanning every row of the query. It is now found by
  key: setting a property on 16,000 nodes takes 0.02 s instead of 2 s.
- `DELETE p` on a path variable, a list or a map deleted nothing and raised no
  error. A path is now deleted, and any value that is not a node, a
  relationship, a path or null raises a `TypeError`.
- A write no longer stores values that the rest of the query does not use.
  Deleting or updating nodes through a collected list that is not used after
  `UNWIND` copied the whole list into every row, which took time and space
  quadratic in its length: deleting 2,000 nodes that way took about a second,
  and now takes a few milliseconds.
- Reading the properties or labels of a node or relationship that the same
  query deleted raises `EntityNotFound: DeletedEntityAccess` instead of
  returning null, and `MERGE` with a null property value raises
  `SemanticError: MergeReadOwnWrites` instead of creating a duplicate each
  run.

### Security

- A Cypher query can no longer call SQL functions that reach outside the
  database. Cypher passes unknown function names to SQL, so through the
  `cypherlite` shell, which the Node.js binding runs, a query could read and
  write files (`readfile()`, `writefile()`), run a program (`edit()`) or load
  native code (`load_extension()`), and through any connection it could run
  arbitrary SQL with `cypher_exec()` and the token that `EXPLAIN` shows.
  Functions registered `SQLITE_DIRECTONLY` are refused as well.
- The Node.js binding rejects parameter names that are not identifiers (a
  quote in a name could run SQL in the shell), no longer lets query text
  run as a shell dot-command or script, and runs the shell in safe mode, so
  plain SQL text cannot call `writefile()` and the like either. Safe mode
  also refuses `ATTACH` and `DETACH` through the binding.
- Deeply nested queries, such as `RETURN ((((...1))))` or `1+1+...+1` with
  thousands of terms, no longer overflow the stack and crash the host
  process. The parser accepts 200 levels of nesting and expression trees
  500 levels (a `CALL { }` or `FOREACH` body, or `IS NULL`, counts as
  two); deeper queries fail with
  `SyntaxError: expression nested too deeply`. Runs of `AND`, `OR` and
  `XOR` and chained comparisons are built as balanced trees, so `OR`
  lists of any length work.
- Comparing, sorting or typing a stored list or map nested more than 1000
  levels deep (for example, written with SQL) no longer overflows the
  stack. Past that depth `=` and `<` return null, `ORDER BY`, `min()` and
  `max()` treat the remainder as equal, and `valueType()` reports
  `LIST<ANY>`.
- Durations with months, days or seconds beyond about ±2^63 are errors
  instead of wrapping around: `duration('P1e300Y')` and
  `duration('PnanY')` are invalid, `duration({days: 1e300})` is out of
  range, and arithmetic such as `duration('P1D') * 1e300`, or adding a
  duration that moves a date far outside the supported range, raises
  `ArithmeticError: duration overflow`.

## [0.2.0] - 2026-12-05

All 245 openCypher 9 reference examples pass. Official M23 compatibility
increases from 3,656 to 3,784 of 3,897 scenarios (97.1%). The Neo4j manual
suite now reproduces the results of 778 of 1,369 examples (56.8%).

### Added

- Cypher accepts standalone `FILTER`, the `OFFSET` synonym for `SKIP`,
  `IS LABELED`, `NODETACH DELETE`, and `INSERT (pattern)`.
- `UNWIND range(...)` streams integer rows. A query with `LIMIT` can stop
  before constructing the full range.

### Fixed

- Named time zones use the embedded IANA 2026f database for historical offsets,
  daylight-saving transitions and future rules. Calendar-day arithmetic preserves
  local time across clock changes. Epoch conversions retain subsecond precision
  for dates centuries from 1970.
- The README query flowchart and the tutorial’s book-club graph render as
  SVG images on GitHub Pages and in the downloadable releases.
- Two paths through the same nodes compare equal only when they traverse the
  same relationships in the same order. Nodes and relationships with matching
  numeric IDs compare unequal.
- Sorting lists preserves 64-bit integer precision and handles strings with
  embedded NULs. Equal lists defer to the next `ORDER BY` expression.
  If you created an expression index on `cypher_sortkey()`, rebuild it with
  `REINDEX index_name` after upgrading.
- `labels()`, `type()`, `length()` and `size()` report type errors for
  incompatible graph entities, including in queries that match no rows.
- Label predicates such as `r:TRACK` match relationship types, recognize
  quoted label names and return null for missing entities in an optional match.
- Dates, times and durations keep their types across `WITH`, `CALL` subqueries
  and `reduce()`. A date and an identical-looking string remain distinct.
- Comparisons and sorting preserve nanosecond precision. Changing a datetime's
  UTC offset works for dates centuries from the epoch. Selecting only the date
  from a zoned datetime leaves the supplied local time intact.
- Undirected variable-length paths count a self-loop once at each hop. Parallel
  relationships between two nodes still produce distinct paths.
- List slices propagate an explicit null bound and evaluate each bound once.
  Slices copy the selected JSON elements directly. Positive indexes skip the
  initial pass that counted every element in the list.
- Numeric literals retain their full precision up to the limits of SQLite's integer
  and real types. Multiplication and `range()` handle the signed 64-bit endpoints.
  Numeric conversions handle booleans, unsupported types and overflow consistently.
- Numeric JSON properties and list elements use SQLite's number conversion.
  Run `REINDEX index_name` on existing property indexes that contain numbers
  longer than 63 characters, integers outside the signed 64-bit range, or
  high-precision decimals that round differently under SQLite.
- A rolled-back first graph write can be retried on the same connection. Upgrading
  a legacy graph rebuilds its label index before marking it ready, so label matches
  include existing nodes.
- Repeated temporal constructors in a result row share SQLite's timestamp.
  The explicit `.realtime()` form reads the connection's clock on each call.
- `datetime()`, the other temporal constructors and `timestamp()` give one value
  for a whole Cypher statement, also in a query that writes, which runs as several
  SQL statements. `.realtime()` keeps its meaning when it is given an argument.
- A map with only a time zone, such as `datetime({timezone: '+01:00'})`, gives the
  current time in that time zone instead of failing with "year is required".
- A connection on which Cypherlite was not initialized (for example after
  `sqlite3_reset_auto_extension()`) reports that instead of a schema error.
- Queries with writes inside aggregating `CALL` subqueries work after a wider query
  has used the same connection. Graph state belongs to its SQLite connection, so
  opening and closing independent connections is safe across threads.

### Changed

- The README shows CI pass rates for the openCypher 9 reference examples and
  the official M23 compatibility scenarios. The published project page picks
  up changes to those scores.
- List comparisons stop when the result is known. Reading `length(p)` directly
  after matching or creating `p` uses its known hop count.
- Windows and Linux release archives include the illustrated tutorial alongside
  the README.
- `shortestPath()` and `allShortestPaths()` rank one set of candidate paths
  per endpoint pair. Searches skip repeated-node detours when the minimum
  length permits and retain tied paths through parallel relationships.
- Numeric values pass between query clauses in their native SQLite types.
- The first graph write creates its temporary tables with all required columns in
  one step. Later writes reuse those tables.
- The Windows release archive includes the DLL import library for C applications.
  The release workflow links and runs a C application against both platform archives.

## [0.1.0] - 2026-12-05

The first release: SQLite 3.54.0 with openCypher queries.

### Added

- **Cypher in SQLite.** A statement that starts with a Cypher clause
  (`MATCH`, `CREATE`, `RETURN`, ...) is translated to SQL and run by SQLite,
  so SQL and Cypher work on the same database file and share its
  transactions. The graph is stored in the tables `cypher_nodes` and
  `cypher_edges`. `sqlite/` is an unmodified copy of upstream SQLite.
- **openCypher 9.** Every example query in the openCypher 9 reference passes
  (245 of 245), and 3,570 of the 3,897 scenarios of the openCypher TCK:
  - every clause, including `OPTIONAL MATCH`, `MANDATORY MATCH`, `UNION`
    (also of queries that write), `CALL { }`, `MERGE` with `ON CREATE` and
    `ON MATCH`, `FOREACH` and `DETACH DELETE`;
  - named, variable-length and shortest paths, list and pattern
    comprehensions, pattern expressions as lists of paths, map projections,
    quantifiers, `reduce`, `EXISTS { }`;
  - temporal values and durations, and the string, list, number,
    statistics and conversion functions;
  - `PROFILE` and the `CYPHER` version prefix.
- **Procedures.** `CALL ... YIELD` with the built-in `db.labels()`,
  `db.relationshipTypes()`, `db.propertyKeys()` and `dbms.procedures()`,
  and your own procedures, each defined by an SQL `SELECT`:
  `CREATE VIRTUAL TABLE "my.proc" USING cypher_procedure(signature, select)`.
- **User-defined functions.** Any SQL function with a dotted name, such as
  `org.example.join()`, can be called from Cypher, aggregates included.
- **Parts of Neo4j 5's Cypher** that are common in practice: label
  expressions (`:A|B`, `:!A`), `WHERE` inside patterns, quantified
  relationships (`-[:R]->{1,3}`), `COUNT { }`, `COLLECT { }`, `CALL (x) { }`,
  type predicates (`IS :: INTEGER`) and `valueType()`.
- **Schema commands:** `CREATE INDEX ... FOR (n:Label) ON (n.prop)`,
  `CREATE CONSTRAINT ... REQUIRE n.prop IS UNIQUE` and
  `CREATE PROPERTY COLUMN`.
- **SQL functions:** `cypher_sql(query)` shows the SQL a query compiles to,
  `cypher_check(query)` checks a query without running it, and
  `cypherlite_version()` returns the version.
- **Bindings** for Python (ctypes) and Node.js, and a bulk loader,
  `cypherlite/tool/cypher-import.py`.
- **Tests:** Cypherlite's own tests, every example of the tutorial and the
  README, the openCypher 9 examples, the openCypher TCK, and a corpus of
  about 16,000 queries from 15 other projects, reported by query category.

[Unreleased]: https://github.com/faridani/cypherlite/compare/v0.5.0...HEAD
[0.5.0]: https://github.com/faridani/cypherlite/releases/tag/v0.5.0
[0.4.0]: https://github.com/faridani/cypherlite/releases/tag/v0.4.0
[0.3.1]: https://github.com/faridani/cypherlite/releases/tag/v0.3.1
[0.3.0]: https://github.com/faridani/cypherlite/releases/tag/v0.3.0
[0.2.0]: https://github.com/faridani/cypherlite/releases/tag/v0.2.0
[0.1.0]: https://github.com/faridani/cypherlite/releases/tag/v0.1.0
