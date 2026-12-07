# <img src="cypherlite-icon.png" alt="A SQL table joined to three graph nodes" width="80" align="middle"> Cypherlite

[![Tests](https://github.com/faridani/cypherlite/actions/workflows/tests.yml/badge.svg)](https://github.com/faridani/cypherlite/actions/workflows/tests.yml) <!-- BEGIN CI conformance -->
[![openCypher 9 reference examples passing (100%)](https://img.shields.io/badge/openCypher%209%20reference%20examples-100%25-brightgreen)](https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf)
[![openCypher 9 compatibility passing (99.5%)](https://img.shields.io/badge/openCypher%209%20compatibility-99.5%25-blue)](https://github.com/opencypher/openCypher/tree/1.0.0-M23/tck)

> **Cypherlite passes 100% of openCypher 9 reference-example tests and 99.5% of the official openCypher 9 compatibility scenarios.**
>
> [245/245 reference examples](https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf) · [3,878/3,897 compatibility scenarios (M23)](https://github.com/opencypher/openCypher/tree/1.0.0-M23/tck) · [All test suites](#tests)

<!-- END CI conformance -->

Cypherlite adds the Cypher graph query language to SQLite. Store your graph
and SQL tables in one database file, traverse relationships with Cypher, and
join graph data to tables with SQL. Both languages share SQLite's transactions.

**[Read the full tutorial](docs/tutorial.md)**. It builds a book-club graph
step by step: patterns, filtering, sorting, paths of any length and shortest
paths, grouping, subqueries, dates and times, updates, transactions,
parameters, joins with SQL tables, views, recursive queries, full-text
search, indexes and constraints, and using Cypherlite from C, Python and
Node.js. Every example in it (and in this README) is run by the test suite,
so the outputs you see are real.

To learn more about how Cypherlite works and why it is built this way, read
the design notes in [`plans/`](plans/).

[![openCypher 9 compatibility by commit on main: 20% of the official TCK scenarios pass when the TCK is added at commit 102, 91.6% at v0.1.0, 97.1% at v0.2.0, 99.1% at v0.3.0 and v0.3.1, and 99.5% at commit 150, v0.4.0 and v0.5.0. A dashed line marks the 100% target.](docs/diagrams/opencypher-compliance.svg)](docs/diagrams/opencypher-compliance.svg)

The chart shows the share of official openCypher TCK scenarios that pass at
each commit on main since the TCK was added; the first 101 commits built the
engine before it. [`plot-compliance.py`](cypherlite/tool/plot-compliance.py)
draws it from the [recorded results](docs/diagrams/opencypher-compliance.csv).

[![Speed of each release against v0.1.0, as the geometric mean of three groups of workloads: graph queries 2.6× at v0.2.0, 2.4× at v0.3.0, 2.4× at v0.3.1, 2.3× at v0.4.0, 99× at v0.5.0; expressions 2.8× at v0.2.0, 4.9× at v0.3.0, 5.0× at v0.3.1, 6.1× at v0.4.0, 6.5× at v0.5.0; writes 1.0× at v0.2.0, 4.1× at v0.3.0, 4.0× at v0.3.1, 4.0× at v0.4.0, 4.1× at v0.5.0.](docs/diagrams/performance.svg)](docs/diagrams/performance.svg)

The second chart shows how many times faster each release runs a fixed set
of workloads than v0.1.0, all measured on one machine (Windows x64, MSVC
`/O2`). There are three groups: nine graph queries on a graph of 10,000
nodes and 53,606 relationships, ten expressions over in-memory rows, and
four writes. Each point is the geometric mean of the group.
[`bench-history.py`](cypherlite/tool/bench-history.py) runs the workloads,
and [`plot-performance.py`](cypherlite/tool/plot-performance.py) draws the
chart from the [recorded times](docs/diagrams/performance.csv).

<details>
<summary>The chart's numbers</summary>

The big steps come from a few workloads: `shortestPath()` and
`allShortestPaths()` took 7.1 s and 5.1 s in v0.1.0, 0.21 s and 0.22 s in
v0.2.0, and 0.14 ms and 2.2 ms in v0.5.0; setting a property on 20,000 nodes
took 29 s to 30 s in v0.1.0 and v0.2.0 and 0.1 s since; 200 slices of a
long list took 2.4 s in v0.1.0 and 0.56 ms since v0.3.0.

| Release | Graph queries | Expressions | Writes |
|---|---:|---:|---:|
| v0.1.0 | 1.0× | 1.0× | 1.0× |
| v0.2.0 | 2.6× | 2.8× | 1.0× |
| v0.3.0 | 2.4× | 4.9× | 4.1× |
| v0.3.1 | 2.4× | 5.0× | 4.0× |
| v0.4.0 | 2.3× | 6.1× | 4.0× |
| v0.5.0 | 99× | 6.5× | 4.1× |

</details>

## Download

Prebuilt binaries for Windows (x64) and Linux (x86_64) are on the
[releases page](https://github.com/faridani/cypherlite/releases). Each
archive holds the `cypherlite` shell, the library (`cypherlite.dll` with its
import library `cypherlite.lib` and the static `libcypherlite.lib`, or
`libcypherlite.so` and `libcypherlite.a`),
`sqlite3.h`, the tutorial, and the Python and Node.js bindings, which find the
library next to them. What changed in each version is in
[`CHANGELOG.md`](CHANGELOG.md); `SELECT cypherlite_version();` tells you
which one you have. To build from source, see [Building](#building).

## Repository layout

| Path | What it is |
|------|------------|
| `sqlite/` | An unmodified copy of upstream SQLite (currently 3.54.0). Never edit it; see [Updating SQLite](#updating-sqlite). |
| `cypherlite/src/` | The Cypher front-end: tokenizer, parser, Cypher-to-SQL translator, helper SQL functions, and `cypher_hook.c`, the glue that plugs it into SQLite. |
| `cypherlite/tool/` | Build and maintenance scripts (`mkcypherlite.tcl`, `update-sqlite.tcl`, `update-tck.tcl`, `extract-opencypher9.py`, `plot-compliance.py`, `plot-performance.py`), the benchmarks `bench-*.py` and the bulk loader `cypher-import.py`. |
| `cypherlite/test/` | Test suites and the test runner, including the vendored openCypher TCK. |
| `bindings/` | Python (`bindings/python/cypherlite.py`) and Node.js (`bindings/node/cypherlite.js`) bindings. |
| `docs/` | The [tutorial](docs/tutorial.md). |
| `plans/` | Design notes. |
| `Makefile`, `Makefile.msc` | Build files for Linux/macOS (GNU make) and Windows (MSVC nmake). |
| `VERSION`, [`CHANGELOG.md`](CHANGELOG.md) | The version (Semantic Versioning) and what changed in each release. |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | How to build, test and propose changes, and how releases are made. |

## Building

You need a C compiler and Tcl (`tclsh`), the same as for building SQLite
itself. Everything is built in `build/`; `sqlite/` is only read.

**Linux / macOS**

```sh
make              # vanilla SQLite and Cypherlite
make sqlite       # only vanilla SQLite      -> build/sqlite/sqlite3
make cypherlite   # only Cypherlite          -> build/cypherlite/cypherlite
make test         # build Cypherlite and run all tests
```

**Windows** (from an "x64 Native Tools Command Prompt for VS", with `tclsh`
on `PATH`; Git for Windows ships one in `C:\Program Files\Git\mingw64\bin`)

```bat
nmake /f Makefile.msc              & rem vanilla SQLite and Cypherlite
nmake /f Makefile.msc sqlite       & rem only vanilla SQLite -> build\sqlite\sqlite3.exe
nmake /f Makefile.msc cypherlite   & rem only Cypherlite     -> build\cypherlite\cypherlite.exe
nmake /f Makefile.msc test         & rem build Cypherlite and run all tests
```

The Cypherlite build produces:

| File | Contents |
|------|----------|
| `cypherlite` / `cypherlite.exe` | The SQLite command-line shell with Cypher support. |
| `cypherlite.c` + `sqlite3.h` | SQLite's amalgamation with the Cypher hook. Compile it like `sqlite3.c`, together with `cypherlite/src/cypher_*.c`. |
| `libcypherlite.a` / `libcypherlite.lib` | Static library: SQLite plus Cypher. |
| `libcypherlite.so` / `.dylib` / `cypherlite.dll` | Shared library with the full SQLite C API. |
| `cypherlite.lib` | MSVC import library for applications that link to `cypherlite.dll`. |

### How the two builds relate

The vanilla build is SQLite's own build, run unchanged in `build/sqlite`. It
also produces the SQLite amalgamation, `sqlite3.c`. The Cypherlite build makes a
copy of that amalgamation (`build/cypherlite/cypherlite.c`) in which exactly
one function is renamed. SQLite's parser entry point, `sqlite3RunParser()`,
becomes `cypherliteSqlRunParser()`, and `cypher_hook.c` supplies a new
`sqlite3RunParser()` that does this:

[![SQL goes directly to SQLite’s parser. Cypher is translated into SQL first. Both paths use SQLite’s query planner and the same database file.](docs/diagrams/query-routing.svg)](docs/diagrams/query-routing.svg)

The Cypher helper functions are registered on every connection through
SQLite's documented `SQLITE_EXTRA_INIT` hook. Nothing in `sqlite/` is patched.

A Cypher read becomes one SQL `SELECT`. A Cypher write usually needs several
SQL statements: `DETACH DELETE`, for example, deletes the relationships and
then the node, and a `MATCH ... CREATE` first records the matched rows in a
temporary table and then inserts the new nodes for each row. A prepared
statement holds only one SQL statement, so Cypherlite compiles a write into a
single `INSERT` that calls the internal `cypher_exec()` function, which runs
the whole script when the statement is stepped. If any part fails, SQLite
rolls back the entire write. When the write ends with `RETURN`, the same
`INSERT` returns the rows (with SQLite's `RETURNING`). Because it is an
`INSERT`, `sqlite3_stmt_readonly()`, read-only connections and authorizers
all treat it as the write it is.

## Quick start

Open a database with the `cypherlite` shell (it is the SQLite shell, so all
its dot-commands work), then mix SQL and Cypher freely:

```sh
./build/cypherlite/cypherlite social.db
```

```sql
.headers on
.mode box
CREATE TABLE cities(name TEXT PRIMARY KEY, country TEXT);
INSERT INTO cities VALUES ('Berlin', 'DE'), ('Lisbon', 'PT');
```

```cypher
CREATE (a:Person {name: 'Alice', age: 34, city: 'Berlin'}),
       (b:Person {name: 'Bob',   age: 29, city: 'Lisbon'}),
       (c:Person {name: 'Carol', age: 41, city: 'Berlin'}),
       (a)-[:KNOWS {since: 2019}]->(b),
       (b)-[:KNOWS {since: 2021}]->(c);

MATCH (a:Person)-[k:KNOWS]->(b:Person)
RETURN a.name AS person, k.since AS since, b.name AS knows
ORDER BY k.since;
```

```text
╭────────┬───────┬───────╮
│ person │ since │ knows │
╞════════╪═══════╪═══════╡
│ Alice  │  2019 │ Bob   │
│ Bob    │  2021 │ Carol │
╰────────┴───────┴───────╯
```

The graph lives in ordinary tables, so SQL can join it with your own:

```sql
SELECT c.country, count(*) AS people
FROM cypher_nodes n
JOIN cities c ON c.name = json_extract(n.properties, '$.city')
WHERE cypher_has_label(n.labels, 'Person')
GROUP BY c.country;
```

```text
╭─────────┬────────╮
│ country │ people │
╞═════════╪════════╡
│ DE      │      2 │
│ PT      │      1 │
╰─────────┴────────╯
```

`EXPLAIN QUERY PLAN` works in front of Cypher, and `cypher_sql()` shows
the SQL that a Cypher statement compiles to:

```sql
.mode list
SELECT cypher_sql('MATCH (p:Person {name: $who}) RETURN p.age') AS sql;
.mode box
```

```text
sql
SELECT cypher_get(n1.properties,'age',1) AS "p.age" FROM cypher_nodes n1 WHERE 1 AND (n1.id IN (SELECT node_id FROM cypher_node_labels WHERE label='Person')) AND (cypher_get(n1.properties,'name') = $who)
```

### From Python, Node.js and the command line

```python
import cypherlite                       # bindings/python/cypherlite.py
db = cypherlite.connect("social.db")
rows = db.execute("MATCH (p:Person) WHERE p.age > $min RETURN p.name AS name", {"min": 30})
```

```js
const db = require('./bindings/node/cypherlite').open('social.db');
const rows = db.query("MATCH (p:Person) RETURN p.name AS name");
```

```sh
# Bulk-load CSV, JSON or JSON-lines files with UNWIND $rows
python3 cypherlite/tool/cypher-import.py social.db nodes people.csv --label Person
python3 cypherlite/tool/cypher-import.py social.db relationships knows.csv \
        --type KNOWS --from Person:id --to Person:id
```

The Python binding loads the Cypherlite library with `ctypes` (no other
dependencies); the Node binding runs the `cypherlite` shell, so it needs only
Node itself. Heavy users of Node can load `libcypherlite` through an FFI
package instead, as the Python binding does.

## Query performance

`shortestPath()` and `allShortestPaths()` search breadth-first in C, from
both ends when both nodes are known. A property index covers only the nodes
with its label and is searched before the label table. `UNWIND ... MATCH`
and `MERGE` search a declared index instead of building a temporary one. The
relationship indexes cover every column a pattern reads, and a new one finds
relationships by type. These timings come from
[`bench-scale.py`](cypherlite/tool/bench-scale.py) on a graph of 10,000
nodes and 53,606 relationships; each write starts from a fresh graph. Each
entry is the median of three alternating process runs, each the median of
seven samples after a warm-up, on Windows x64 with MSVC `/O2`:

| Workload | Before (0.4.0) | After | Speedup |
|---|---:|---:|---:|
| Look up one of 9,000 nodes by an indexed property | 3.85 ms | 0.039 ms | 99× |
| `MATCH` three ids through `UNWIND` | 18.4 ms | 0.159 ms | 116× |
| `MERGE` three ids through `UNWIND` | 36.1 ms | 0.398 ms | 91× |
| Count 500 of 53,606 relationships by type | 7.32 ms | 0.220 ms | 33× |
| Count 9,000 nodes with a label | 4.48 ms | 1.06 ms | 4.2× |
| Count two-hop neighbours | 4.26 ms | 0.429 ms | 9.9× |
| Ten latest of 2,000 relationships of one node | 5.95 ms | 2.31 ms | 2.6× |
| `shortestPath()` up to 6 hops | 250 ms | 0.140 ms | 1,786× |
| `allShortestPaths()` up to 6 hops | 229 ms | 2.07 ms | 111× |
| Insert 200,000 relationships with SQL | 620 ms | 943 ms | 0.66× |
| Delete 40,000 relationships of one type | 187 ms | 183 ms | 1.02× |
| `DETACH DELETE` 200 nodes with 68,400 relationships | 144 ms | 195 ms | 0.74× |

Without a length bound, `shortestPath()` takes 0.14 ms; 0.4.0 had not
answered after 20 minutes (`bench-scale.py --unbounded`). Writing a
relationship costs more, because it updates three indexes of four columns
instead of two of two. Creating nodes, setting properties, adding labels and
creating relationships through Cypher, where finding the nodes costs more,
take the same time as in 0.4.0.

A quantifier (`all()`, `any()`, `none()`, `single()`) over a literal list of
up to 8 elements, also one named in `WITH`, tests each element directly
instead of building the list as JSON and reading it back with `json_each()`;
lists keep every value exactly, so a short list gives the same answer as a
long one. A quantifier
over `range(...)` streams its integers, and arithmetic on two integers skips
the checks for temporal, list and string operands. These timings are medians
of six alternating runs of [`bench-query.py`](cypherlite/tool/bench-query.py)
on Windows x64 with MSVC `/O2`:

| In-memory workload | Before (0.3.1) | After | Speedup |
|---|---:|---:|---:|
| `any()` over 100,000 three-element lists | 200 ms | 58 ms | 3.5× |
| `any()` over a literal list on 100,000 rows | 167 ms | 51 ms | 3.3× |
| `any()` over `range(1, 100000)` | 33 ms | 20 ms | 1.7× |
| Integer arithmetic on 300,000 rows | 102 ms | 91 ms | 1.1× |

Before that, quantifiers counted their predicate with small aggregates, `=~`
compiled its pattern once, and `collect()`, map projections and list literals
built their JSON in one call. These timings are medians of six alternating runs
of [`bench-query.py`](cypherlite/tool/bench-query.py) on Windows x64 with MSVC
`/O2`:

| In-memory workload | Before (`08aefe4`) | After | Speedup |
|---|---:|---:|---:|
| `any()` over 100,000 three-element lists | 580 ms | 234 ms | 2.5× |
| `=~` on 200,000 strings | 154 ms | 77 ms | 2.0× |
| `collect()` of 200,000 strings | 115 ms | 69 ms | 1.7× |
| Map projection of 100,000 maps | 145 ms | 113 ms | 1.3× |
| 200,000 three-element list literals | 78 ms | 66 ms | 1.2× |

List slices (`xs[a..b]`) and `tail(xs)` read the list where it is, instead of
re-parsing all of it through `json()` first, and a slice stops reading at its
upper bound. `DELETE` of nodes, relationships or paths held in values, such as
the elements of a collected list, checks their types and gathers their ids in
one pass. These timings are medians of three alternating runs of
[`bench-query.py`](cypherlite/tool/bench-query.py) on Windows x64 with MSVC
`/O2`:

| In-memory workload | Before (`4734761`) | After | Speedup |
|---|---:|---:|---:|
| 200 three-element slices of a 10,000-element list | 12.2 ms | 0.65 ms | 19× |
| Delete 2,000 nodes through a collected list | 31.9 ms | 11.9 ms | 2.7× |

Batched `MERGE` finds the first input row for each distinct relationship in
one pass over the sorted keys. These timings come from inserting relationships
between two existing nodes on Windows x64 with MSVC `/O2`. Each entry is the
median of six process runs. Every sample starts with a fresh in-memory graph.
After each merge, the benchmark checks the stored relationship count and the
sum of its keys.

| Distinct relationships | Before (`39a4a87`) | Grouped `MERGE` | Speedup |
|---:|---:|---:|---:|
| 500 | 34.0 ms | 12.1 ms | 2.8× |
| 2,000 | 445.1 ms | 46.7 ms | 9.5× |

`UNWIND range(...)` emits integers as the query consumes them. A `LIMIT`
can stop the cursor after the first row. List comparisons skip matching integer
prefixes and stop at the first decisive element.

| In-memory workload | Before, `7e9cf31` (ms) | 0.2.0 (ms) | Speedup |
|---|---:|---:|---:|
| 200 indexed reads | 0.575 | 0.591 | 0.97× |
| 200 three-element slices | 10.903 | 11.376 | 0.96× |
| Sum of 100,000 range elements | 22.169 | 10.006 | 2.22× |
| First of 100,000 range elements | 2.670 | 0.012 | 222.50× |
| 10,000 distinct integers through WITH | 5.675 | 4.508 | 1.26× |
| Equality, first element differs (32 pairs) | 0.905 | 0.403 | 2.25× |
| Ordering, first element differs (32 pairs) | 0.902 | 0.366 | 2.46× |
| Equality, last element differs (32 pairs) | 2.184 | 0.574 | 3.80× |
| Path lengths on 5x5 grid | 2.078 | 1.459 | 1.42× |
| shortestPath on 5x5 grid | 2.989 | 2.433 | 1.23× |
| allShortestPaths on 5x5 grid | 3.066 | 2.530 | 1.21× |
| allShortestPaths on three cycles | 0.511 | 0.522 | 0.98× |
| First CREATE | 0.415 | 0.509 | 0.82× |

Both Windows x64 builds used MSVC `/O2` on the same machine. Each entry is
the median of five paired process runs, alternating which build ran first.
Queries ran nine times after one warm-up and every result was checked. The
first-write test used 50 fresh databases after five warm-ups. The list pairs
contained 2,048 integers each. [Benchmark script](cypherlite/tool/bench-query.py)

## Tests

```sh
make test          # Windows: nmake /f Makefile.msc test
```

There are five suites. Each prints one PASS/FAIL line per test and writes a
Markdown report to `build/cypherlite/test-report.md`.
`make test-bindings` tests the Python and Node.js bindings and the bulk
loader.

The core suite passes **967/967 tests on Linux** and **965/965 on Windows**.
Its multigraph cases cross-check Cypher against SQL joins over parallel tracks,
self-loops and an isolated stop. They also check path identity, traversal depth
and nullable label predicates.
[Multigraph tests](cypherlite/test/cypher_multigraph.test)

A separate time-zone test passes 43,018 checks across all 598 IANA zone
names, using Python's `zoneinfo` as an independent implementation.
[Time-zone checks](cypherlite/test/check_timezones.py)

The Python binding passes **19/19 tests (100%)**, including 100 slice-bound
pairs, 169 integer products and two tests of snapshot visibility between a
Cypherlite connection and Python's standard SQLite connection. [Binding tests](bindings/python/test_cypherlite.py)

| Suite | What it checks | Fails the build? |
|-------|----------------|------------------|
| **core** (`cypherlite/test/*.test`) | Cypherlite's own regression tests, in SQLite's Tcl test style. | Yes |
| **tutorial** | Every `cypher`/`sql` example in [`docs/tutorial.md`](docs/tutorial.md) and this README, run in order and compared with the output shown. | Yes |
| **opencypher9** (`cypherlite/test/opencypher9/`) | Every example query in the [openCypher 9 language reference](https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf), run on the reference's example graphs. | Only if fewer pass than in `baseline.txt` |
| **tck** (`cypherlite/test/tck/`) | The [openCypher Technology Compatibility Kit](https://github.com/opencypher/openCypher/tree/master/tck), the official conformance suite: about 3,900 scenarios checking results, error types and side effects. | Only if fewer pass than in `baseline.txt` |
| **corpus** (`cypherlite/test/corpus/`) | About 16,000 Cypher queries collected from 15 other projects: parser test suites, graph databases, benchmarks, the Neo4j Cypher Manual and a Text2Cypher dataset. See [Query corpus](#query-corpus). | Only if fewer pass than in `baseline.txt` |

Run one suite with `make test-core`, `make test-tutorial`,
`make test-opencypher9`, `make test-tck` or `make test-corpus`
(`nmake /f Makefile.msc ...` on Windows). GitHub Actions runs all suites on Linux and the core and tutorial
suites on Windows on every push, and puts the per-test report on the run's
summary page.

The opencypher9, tck and corpus suites are a ratchet: `cypherlite/test/baseline.txt`
records how many of their tests pass, and a run fails if fewer pass, so
support can grow but not shrink. After an improvement, record the new counts
with `tclsh cypherlite/test/all.tcl -update-baseline SHELL` and commit the
file.

Cypherlite's error messages start with the error's type, as in openCypher
(``SyntaxError: Variable `x` not defined``, `TypeError: ...`,
`ConstraintVerificationFailed: ...`), and the tck suite checks that a scenario
that expects an error gets one of the right type. The TCK is vendored
unchanged from upstream; refresh it with `tclsh cypherlite/tool/update-tck.tcl`.

### Query corpus

To see how much of the Cypher people actually write Cypherlite handles, the
corpus suite runs queries taken from other projects. Only projects whose
license allows copying them (Apache 2.0, MIT, BSD) are used; each folder in
[`cypherlite/test/corpus/`](cypherlite/test/corpus/) keeps the project's
license and the commit the queries came from.

The queries are checked without running them, with the new SQL function
`cypher_check(query)`, which returns NULL if Cypherlite accepts the query or
the error otherwise. Two numbers are given for each project:

- **Parses**: Cypherlite reads the query's syntax (`cypher_check(q, 'parse')`).
- **Compiles**: Cypherlite also resolves its variables and functions and
  translates it to SQL that SQLite accepts, which is what running it needs.

Parser test suites contain many queries that are well formed but not valid
(`RETURN x` with nothing called `x`), which every database rejects, so for
them "parses" is the fairer number. The Neo4j Cypher Manual's examples are
run against the manual's example graphs instead, and must produce the
results the manual shows. Results as of this commit:

| Project | Queries | Parses | Compiles |
|---|---:|---:|---:|
| [Neo4j Text2Cypher 2024v1](https://huggingface.co/datasets/neo4j/text2cypher-2024v1), test split | 4,675 | 100% | 99.9% |
| [LDBC SNB Interactive v1](https://github.com/ldbc/ldbc_snb_interactive_v1_impls) | 29 | 100% | 100% |
| [LDBC SNB Interactive v2](https://github.com/ldbc/ldbc_snb_interactive_v2_impls) | 37 | 100% | 97.3% |
| [LDBC SNB BI](https://github.com/ldbc/ldbc_snb_bi) | 54 | 100% | 85.2% |
| [pycypher](https://github.com/Mizzlr/pycypher) tests | 109 | 100% | 91.7% |
| [Shopify cypher-parser](https://github.com/Shopify/cypher-parser) tests | 96 | 91.7% | 90.6% |
| [Microsoft openCypherTranspiler](https://github.com/microsoft/openCypherTranspiler) tests | 79 | 98.7% | 88.6% |
| [Apache AGE](https://github.com/apache/age) regression tests | 2,560 | 88.2% | 83.6% |
| [Neo4j Cypher-DSL](https://github.com/neo4j/cypher-dsl) parser tests | 297 | 91.9% | 80.8% |
| [Kuzu](https://github.com/kuzudb/kuzu) tests | 6,182 | 85.4% | 57.3% |
| [ANTLR grammars-v4](https://github.com/antlr/grammars-v4/tree/master/cypher) examples | 63 | 81.0% | 66.7% |
| [libcypher-parser](https://github.com/cleishm/libcypher-parser) tests | 101 | 89.1% | 52.5% |
| [Neo4j Cypher language support](https://github.com/neo4j/cypher-language-support) formatter tests | 246 | 73.6% | 47.6% |
| [openCypher front-end](https://github.com/opencypher/front-end) parser tests | 108 | 57.4% | 22.2% |
| **All of the above** | **14,636** | **90.6%** | **76.5%** |

| Project | Examples | Give the manual's result |
|---|---:|---:|
| [Neo4j Cypher Manual](https://github.com/neo4j/docs-cypher) | 1,369 | 57.9% |

Cypherlite compiles 3,541 of the 6,182 Kuzu queries. One dialect difference
is `labels(r)` for a relationship. Cypher uses `type(r)` to return its type
and `r:TRACK` to test a particular type.

Most failures are features of one product rather than of Cypher itself:
Kuzu's and AGE's own functions, types and operators (`CAST`, `list_sort`,
`::agtype`, `LOAD FROM`), procedures such as APOC and graph algorithms
(most of the remaining LDBC BI queries), and Neo4j's newest syntax (quantified path patterns
`((a)-->(b)){1,3}`, `CALL { } IN TRANSACTIONS`, `LET`, `SEARCH`).
In the manual, most failures are vectors and points (`vector()`,
`point()`), `LOAD CSV` (the suite provides no CSV files to read) and Neo4j
5's newest clauses
(`CALL { } IN TRANSACTIONS`, `LET`, `SEARCH`, `WHEN`, `NEXT`). The TCK measures
conformance; the corpus measures how much real-world Cypher runs.

#### By query category

Every query is also put in one category: the most specific feature it uses,
taken in the order of the table, so a query with a procedure call and a
`LIMIT` counts as a procedure call, and one whose most advanced feature is
`LIMIT` counts under `ORDER BY, SKIP and LIMIT`
([`category.tcl`](cypherlite/test/category.tcl)). The last two columns are
the Neo4j Cypher Manual's examples, run for their results.

| Category | Queries | Parses | Compiles | Manual examples | Give the manual's result |
|---|---:|---:|---:|---:|---:|
| Schema and administration | 56 | 1.8% | 0% | 3 | 0% |
| Data import (`LOAD CSV`, `LOAD FROM`) | 224 | 14.7% | 14.3% | 40 | 0% |
| Procedure calls | 188 | 68.1% | 1.1% | 1 | 0% |
| Subqueries (`CALL { }`, `EXISTS { }`, `COUNT { }`) | 292 | 90.4% | 78.1% | 97 | 46.4% |
| `UNION` | 187 | 70.1% | 59.9% | 8 | 50.0% |
| `MERGE` | 184 | 96.7% | 96.7% | 35 | 88.6% |
| `DELETE` and `REMOVE` | 223 | 95.5% | 91.9% | 16 | 75.0% |
| `SET` and `FOREACH` | 317 | 91.2% | 84.9% | 58 | 74.1% |
| `CREATE` | 1,870 | 97.9% | 94.6% | 45 | 82.2% |
| Paths and variable-length patterns | 983 | 83.1% | 79.0% | 78 | 43.6% |
| List and pattern comprehensions | 373 | 95.4% | 91.4% | 35 | 62.9% |
| `UNWIND` | 130 | 90.8% | 68.5% | 51 | 72.5% |
| Aggregation | 2,099 | 99.1% | 95.8% | 86 | 62.8% |
| `WITH` (multi-part queries) | 517 | 90.3% | 83.4% | 154 | 59.7% |
| `OPTIONAL MATCH` | 63 | 96.8% | 88.9% | 17 | 64.7% |
| Temporal and spatial values | 209 | 96.2% | 42.1% | 98 | 16.3% |
| `CASE` expressions | 68 | 97.1% | 85.3% | 9 | 55.6% |
| `ORDER BY`, `SKIP` and `LIMIT` | 1,088 | 99.0% | 96.8% | 50 | 48.0% |
| Filtering (`WHERE`) | 1,710 | 94.4% | 89.2% | 109 | 88.1% |
| Basic `MATCH ... RETURN` | 1,966 | 88.5% | 66.7% | 143 | 70.6% |
| Expressions (`RETURN` only) | 1,871 | 84.7% | 34.5% | 177 | 51.4% |
| Other | 3 | 33.3% | 0% | 1 | 100% |
| Invalid queries (must be rejected) | 15 | 86.7% | 93.3% | 58 | 62.1% |
| **All** | **14,636** | **90.6%** | **76.5%** | **1,369** | **57.9%** |

#### By query category and source

Queries that compile, as a percentage of the source's queries in that
category (for the Neo4j manual: examples that give the manual's result).
The number of queries is in brackets; a blank cell means the source has no
queries in that category.

| Category | Text2Cypher | Kuzu | Apache AGE | Cypher-DSL | Language support | pycypher | Shopify | Transpiler | libcypher-parser | front-end | ANTLR | LDBC Int. v1 | LDBC Int. v2 | LDBC BI | Neo4j manual |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Schema and administration | | 0% (42) | | | 0% (1) | | | | 0% (1) | 0% (12) | | | | | 0% (3) |
| Data import | | 0% (189) | | | | | | | 33% (3) | 0% (1) | | | | 100% (31) | 0% (40) |
| Procedure calls | | 0% (157) | 10% (10) | 0% (4) | 100% (1) | | | | | 0% (5) | 0% (3) | | 0% (1) | 0% (7) | 0% (1) |
| Subqueries | 99% (78) | 85% (39) | 96% (46) | 74% (61) | 48% (27) | 100% (3) | 100% (8) | | | 14% (28) | | | | 50% (2) | 46% (97) |
| `UNION` | 100% (95) | 2% (65) | 41% (17) | | 100% (1) | 100% (2) | | | 50% (2) | 100% (2) | 100% (3) | | | | 50% (8) |
| `MERGE` | | 94% (63) | 98.1% (103) | 100% (1) | 100% (8) | 100% (4) | | | 100% (4) | 100% (1) | | | | | 89% (35) |
| `DELETE` and `REMOVE` | | 94% (107) | 100% (86) | 75% (4) | | 100% (4) | | 100% (1) | 0% (4) | 20% (5) | 50% (4) | | 100% (8) | | 75.0% (16) |
| `SET` and `FOREACH` | | 84% (179) | 95% (106) | 67% (3) | 67% (3) | 100% (4) | | | 0% (6) | 46% (11) | 80% (5) | | | | 74.1% (58) |
| `CREATE` | | 94% (1419) | 97% (410) | 100% (5) | 86% (7) | 100% (5) | | | 100% (1) | 100% (2) | 80% (5) | 100% (8) | 100% (8) | | 82% (45) |
| Paths and variable length | 100% (342) | 49% (362) | 99% (200) | 40% (15) | 36% (14) | 100% (7) | 100% (4) | | 86% (7) | 0% (2) | 100% (3) | 100% (12) | 100% (11) | 100% (4) | 43.6% (78) |
| List and pattern comprehensions | 100% (94) | 88% (16) | 96% (218) | 86% (7) | 17% (12) | 100% (8) | | | 13% (8) | 50% (2) | 71% (7) | | | 100% (1) | 63% (35) |
| `UNWIND` | 92.9% (14) | 57% (82) | 100% (12) | 33% (3) | 100% (1) | 100% (1) | 85% (13) | | 100% (1) | 0% (1) | 100% (1) | | | 100% (1) | 72.5% (51) |
| Aggregation | 99.9% (1370) | 89% (574) | 96% (70) | 89% (37) | 11% (9) | 63% (8) | 86% (7) | 73% (11) | 0% (1) | | | 100% (2) | 100% (2) | 100% (8) | 63% (86) |
| `WITH` | 99.6% (250) | 86.0% (86) | 58% (103) | 88% (8) | 30% (23) | 67% (3) | 100% (4) | 88% (25) | 38% (8) | 20% (5) | 100% (2) | | | | 59.7% (154) |
| `OPTIONAL MATCH` | 100% (2) | 87% (38) | 100% (6) | | 100% (1) | 100% (1) | 67% (3) | 89% (9) | 100% (1) | | | 100% (1) | 100% (1) | | 65% (17) |
| Temporal and spatial | 100% (75) | 8% (127) | | 50% (4) | 33% (3) | | | | | | | | | | 16.3% (98) |
| `CASE` | | 89% (26) | 100% (23) | 100% (3) | 57% (7) | 100% (2) | 100% (3) | | 0% (4) | | | | | | 56% (9) |
| `ORDER BY`, `SKIP`, `LIMIT` | 100% (844) | 91% (124) | 79% (85) | | 50% (10) | 100% (5) | 100% (2) | 100% (7) | 67% (3) | | 100% (2) | 100% (3) | 100% (3) | | 48% (50) |
| Filtering (`WHERE`) | 100% (1004) | 69.4% (434) | 85% (121) | 98% (58) | 48.5% (33) | 100% (15) | 95% (20) | 100% (7) | 50% (2) | 0% (12) | 75% (4) | | | | 88% (109) |
| Basic `MATCH ... RETURN` | 100% (507) | 46% (874) | 65% (352) | 86% (73) | 70.0% (50) | 86% (22) | 89% (26) | 90% (19) | 82% (11) | 23% (13) | 23% (13) | 100% (3) | 100% (3) | | 70.6% (143) |
| Expressions (`RETURN` only) | | 14% (1177) | 72% (592) | 55% (11) | 23% (35) | 85% (13) | | | 58% (26) | 67% (6) | 91% (11) | | | | 51% (177) |
| Other | | 0% (2) | | | | | | | 0% (1) | | | | | | 100.0% (1) |
| Invalid queries | | | | | | 100% (2) | 83% (6) | | 100% (7) | | | | | | 62% (58) |
| **All** | **99.9%** | **57.3%** | **83.6%** | **80.8%** | **47.6%** | **91.7%** | **90.6%** | **88.6%** | **52.5%** | **22.2%** | **66.7%** | **100%** | **97.3%** | **85.2%** | **57.9%** |

What the categories show:

- Procedure calls fail almost everywhere: Cypherlite has only a few
  built-in procedures (`db.labels()` and the like), while the corpus calls
  APOC, graph algorithms and Kuzu's own procedures. Data import is mostly
  Kuzu's `LOAD FROM`, which Cypherlite does not read; `LOAD CSV` compiles,
  but the manual's examples of it fail because the suite has no CSV files.
- Kuzu's low numbers are its own dialect: most of its "RETURN only" queries
  test its functions (`CAST(x AS type)`, `list_sort`, `array_slice`), its
  temporal queries use `timestamp` and `interval`, and its `UNION` queries
  use `CAST` or give the two sides different column names, which openCypher
  rejects. Text2Cypher parses 100% (4,675/4,675) and compiles 4,670 of its 4,675 queries (99.9%).
- The weakest categories in standard Cypher are temporal and spatial values
  (including points) and the manual's path examples (quantified path
  patterns, `SHORTEST`).

The same tables, generated, are in
[`cypherlite/test/corpus/METRICS.md`](cypherlite/test/corpus/METRICS.md),
and every run's report (`test-report.md`, and the GitHub Actions summary)
includes them along with each query's category.

[`cypherlite/test/corpus/README.md`](cypherlite/test/corpus/README.md)
lists the projects and what was left out (schema and admin commands,
procedure calls, projects without a suitable license, such as Neo4j itself
and FalkorDB), and how to refresh the queries with
`cypherlite/tool/extract-corpus.py`.

## Updating SQLite

`sqlite/` stays byte-for-byte identical to an upstream SQLite check-in. To
move to a new release:

```sh
tclsh cypherlite/tool/update-sqlite.tcl version-3.55.0   # any tag, branch or commit
make clean test                                          # Windows: nmake /f Makefile.msc clean test
git commit -m "Update SQLite to 3.55.0"
```

The script fetches that version from https://github.com/sqlite/sqlite and
replaces `sqlite/` with git's copy of upstream's tree, so contents, line
endings and file modes match exactly. The change is staged for you to review.
If a future SQLite release changes the one line the Cypherlite build renames,
`mkcypherlite.tcl` stops with a clear error instead of building something
broken.

## Status

Cypherlite runs every example of the openCypher 9 reference: every clause
(`MATCH`, `OPTIONAL MATCH`, `MANDATORY MATCH`, `WITH`, `UNWIND`, `RETURN`,
`UNION`, also of queries that write, `CALL { }`, `CREATE`, `MERGE` with
`ON CREATE`/`ON MATCH`, `SET`, `REMOVE`, `DELETE`, `FOREACH`), named and
shortest paths, list and pattern comprehensions, pattern expressions as
lists of paths, map projections, quantifiers, `reduce`, `EXISTS { }`, real
booleans, typed comparisons, IANA named time zones, durations, and the string, list,
number, statistics and conversion functions. `CALL` runs procedures: the
built-in `db.labels()`, `db.relationshipTypes()`, `db.propertyKeys()`,
`dbms.procedures()` and the reference's example
`org.opencypher.procedure.example.addNodeToIndex()`, and your own, each
defined by an SQL `SELECT` with `CREATE VIRTUAL TABLE "my.proc" USING
cypher_procedure(signature, select)` (see the tutorial's
[chapter 16](docs/tutorial.md#your-own-procedures)). Any SQL function
with a dotted name can be called as a user-defined function (the
reference's examples `org.opencypher.function.example.join()` and
`longestString()` are built in). SQL functions that reach outside the
database, such as `load_extension()` and the shell's `readfile()`,
`writefile()` and `edit()`, cannot be called from Cypher. A query may
start with `PROFILE`, which
runs it and returns its rows. It adds schema commands: `CREATE INDEX ... FOR (n:Label) ON
(n.prop)`, `CREATE CONSTRAINT ... REQUIRE n.prop IS UNIQUE`, and `CREATE
PROPERTY COLUMN`. See
[`plans/001-cypher-query-engine.md`](plans/001-cypher-query-engine.md) for
the design. The opencypher9 and tck suites measure exactly how much works, and
the tutorial's
[chapter 19](docs/tutorial.md#19-what-cypherlite-does-not-support-yet)
covers remaining gaps. A floating-point `NaN`, such as `0.0 / 0.0` or
`sqrt(-1)`, stays `NaN` where SQLite would make it null: it equals nothing,
ordering it against a number is false, `ORDER BY` puts it after every
number, an aggregate that meets it returns `NaN`, and properties, lists and
maps can hold it. `MERGE` refuses a `NaN` property value, as it refuses
null. The Python and Node.js bindings return it as a native `NaN` (they
also decode the string `'NaN'`, as they decode `'true'`). Properties, lists
and maps keep every other value as it was too: a float keeps all its
digits (`0.1 + 0.2` stays `0.30000000000000004`, where SQLite's JSON keeps
15), and a temporal stays a date, time or duration, so a stored `date()`
compares and sorts as a date. In the JSON that holds them, a temporal is
`{"_temporal":"2026-12-04"}` as a `NaN` is `{"_nan":1}`; a query's result
shows it as its text, and the bindings decode both. A database written by
an earlier version holds temporal properties as plain text, which still
reads back as text. One openCypher 9
rule is kept over the newer TCK: a pattern
used as a value, `RETURN (a)-->()`, is the list of its paths, as the
reference says, where the TCK expects an error (scenarios Pattern1 [22] and
[23]). Beyond openCypher 9 it also reads the parts of Neo4j
5's Cypher that the query corpus showed in common use: label expressions
(`:A|B`, `:!A`, `:%`), `WHERE` inside patterns, quantified relationships
(`-[:R]->{1,3}`), `||`, full read subqueries in `EXISTS { }`, `COUNT { }` and `COLLECT { }` (including `WITH`, `UNWIND`, `OPTIONAL MATCH`, `UNION`, `ORDER BY`/`SKIP`/`LIMIT` and aggregation), `CALL (x) { }`, type
predicates (`IS :: INTEGER`), `valueType()`, `isEmpty()`, the list
conversions, `elementId()`, planner hints (ignored) and `RANGE`/`TEXT`
indexes. It also accepts `FILTER [WHERE]`, `OFFSET`, `IS [NOT] LABELED`,
`NODETACH DELETE` and `INSERT (pattern)`. `LOAD CSV [WITH HEADERS] FROM
'file:///...' AS row [FIELDTERMINATOR 'c']` reads CSV files, but only from a
directory the application names with the C function
`cypherlite_set_import_dir()` (Python: `set_import_dir()`; in the
`cypherlite` shell, and so the Node.js binding, the environment variable
`CYPHERLITE_IMPORT_DIR`). It is off until then, and no query can turn
it on, because queries may contain untrusted input (see the tutorial's
[chapter 18](docs/tutorial.md#loading-csv-files-with-load-csv)).

Every query compiles to plain SQL over the graph tables, so SQLite's planner
does the work: a property read is `cypher_get(properties, 'key')` on the
node's row, which `CREATE INDEX FOR` indexes; a label is found through the
`cypher_node_labels` table; a variable-length pattern walks only from the
nodes it can start at; and `shortestPath()` searches breadth-first in the
`cypher_bfs` table (see the tutorial's
[chapter 17](docs/tutorial.md#17-making-queries-fast)). The SQL grows
linearly with the nesting of the query: an operand used twice, such as the
list of a comprehension, is repeated only when it is short and otherwise
computed once. A translation longer than SQLite's `SQLITE_LIMIT_SQL_LENGTH`
stops with `statement too long` (`SQLITE_TOOBIG`). A query that writes runs
as one statement, so it is atomic; it can end with `RETURN`.

## Contributing

Issues and pull requests are welcome; [`CONTRIBUTING.md`](CONTRIBUTING.md)
explains how to build and test, the rules the code follows, and how
releases are made. Coding agents should read [`AGENTS.md`](AGENTS.md)
first: the goals, how each change is judged on the metrics, and the charts
to update.

## License

Cypherlite's own code is licensed under the Apache License 2.0 (see
[`LICENSE`](LICENSE)). The SQLite source in `sqlite/` is in the public domain.
The openCypher 9 examples in `cypherlite/test/opencypher9/` and the TCK in
`cypherlite/test/tck/` come from the openCypher project, also Apache 2.0; see
[`cypherlite/test/opencypher9/NOTICE`](cypherlite/test/opencypher9/NOTICE)
and [`cypherlite/test/tck/NOTICE`](cypherlite/test/tck/NOTICE).
