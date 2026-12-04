# Cypherlite

[![Tests](https://github.com/faridani/cypherlite/actions/workflows/tests.yml/badge.svg)](https://github.com/faridani/cypherlite/actions/workflows/tests.yml)

Cypherlite is a graph engine on top of SQLite that supports both SQL and Cypher queries. Users can enjoy the traditional SQLite features as well as using Cypher graph language in addition to SQL langauge to extract records and update them (https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf)

The same database file holds your SQL tables and your graph, so SQL and
Cypher work on one source of truth and share SQLite's transactions,
durability and tooling.

To learn more about how Cypherlite works and why it is built this way, read
the design notes in [`plans/`](plans/).

## Repository layout

| Path | What it is |
|------|------------|
| `sqlite/` | An unmodified copy of upstream SQLite (currently 3.54.0). Never edit it; see [Updating SQLite](#updating-sqlite). |
| `cypherlite/src/` | The Cypher front-end: tokenizer, parser, Cypher-to-SQL translator, helper SQL functions, and `cypher_hook.c`, the glue that plugs it into SQLite. |
| `cypherlite/tool/` | Build and maintenance scripts (`mkcypherlite.tcl`, `update-sqlite.tcl`, `extract-opencypher9.py`). |
| `cypherlite/test/` | Test suites and the test runner. |
| `plans/` | Design notes. |
| `Makefile`, `Makefile.msc` | Build files for Linux/macOS (GNU make) and Windows (MSVC nmake). |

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

### How the two builds relate

The vanilla build is SQLite's own build, run unchanged in `build/sqlite`. It
also produces the SQLite amalgamation, `sqlite3.c`. The Cypherlite build makes a
copy of that amalgamation (`build/cypherlite/cypherlite.c`) in which exactly
one function is renamed. SQLite's parser entry point, `sqlite3RunParser()`,
becomes `cypherliteSqlRunParser()`, and `cypher_hook.c` supplies a new
`sqlite3RunParser()` that does this:

```mermaid
flowchart TD
    A["SQL or Cypher text<br/>(sqlite3_prepare_v2, sqlite3_exec, shell)"] --> B{"sqlite3RunParser()<br/>cypher_hook.c:<br/>does it look like Cypher?"}
    B -- "no: SQL" --> D["cypherliteSqlRunParser()<br/>SQLite's original parser"]
    B -- "yes: Cypher" --> C["Cypher parser and translator<br/>cypherlite/src"]
    C -- "generated SQL" --> D
    D --> E["SQLite query planner and VDBE"]
    E --> F[("One database file:<br/>cypher_nodes, cypher_edges<br/>and your own tables")]
```

The Cypher helper functions are registered on every connection through
SQLite's documented `SQLITE_EXTRA_INIT` hook. Nothing in `sqlite/` is patched.

Some Cypher writes need several SQL statements. `DETACH DELETE`, for
example, deletes the relationships and then the node. A prepared statement
holds only one SQL statement, so Cypherlite compiles such a write into a
single `INSERT` that inserts nothing. Its `WHERE` clause calls the internal
`cypher_exec()` function, which runs the whole script when the statement is
stepped. If any part fails, SQLite rolls back the entire write. Because the
wrapper is an `INSERT`, `sqlite3_stmt_readonly()`, read-only connections and
authorizers all treat it as the write it is.

## Tutorial

This walk-through uses the `cypherlite` shell. Everything works the same
through the C API (`sqlite3_prepare_v2`, `sqlite3_exec`, and so on) when you
link against Cypherlite instead of SQLite.

### 1. Open a database

```sh
./build/cypherlite/cypherlite social.db
```

It is a normal SQLite database. Turn on readable output:

```sql
.headers on
.mode box
```

### 2. Use plain SQL as usual

```sql
CREATE TABLE cities(name TEXT PRIMARY KEY, country TEXT);
INSERT INTO cities VALUES ('Berlin','DE'), ('Lisbon','PT');
```

### 3. Create graph nodes with Cypher

Type Cypher straight into the same prompt. Cypherlite recognizes it and
creates its graph tables the first time you use Cypher.

```cypher
CREATE (:Person {name: 'Alice', age: 34, city: 'Berlin'});
CREATE (:Person {name: 'Bob',   age: 29, city: 'Lisbon'});
CREATE (:Person {name: 'Carol', age: 41, city: 'Berlin'});
```

### 4. Query nodes

```cypher
MATCH (n:Person) RETURN n.name AS name, n.age AS age ORDER BY n.age;
```

```
╭───────┬─────╮
│ name  │ age │
╞═══════╪═════╡
│ Bob   │  29 │
│ Alice │  34 │
│ Carol │  41 │
╰───────┴─────╯
```

Use `AS` to name result columns. Without it, Cypherlite currently shows the
SQL expression it generated as the column name (see [Status](#status)).

### 5. Connect nodes with relationships

Match the two endpoints, then `CREATE` the relationship between them:

```cypher
MATCH (a:Person), (b:Person) WHERE a.name = 'Alice' AND b.name = 'Bob'
CREATE (a)-[:KNOWS {since: 2019}]->(b);

MATCH (a:Person), (b:Person) WHERE a.name = 'Bob' AND b.name = 'Carol'
CREATE (a)-[:KNOWS {since: 2021}]->(b);
```

### 6. Traverse the graph

```cypher
MATCH (a:Person)-[k:KNOWS]->(b:Person)
RETURN a.name AS person, k.since AS since, b.name AS knows;
```

```
╭────────┬───────┬───────╮
│ person │ since │ knows │
╞════════╪═══════╪═══════╡
│ Alice  │  2019 │ Bob   │
│ Bob    │  2021 │ Carol │
╰────────┴───────┴───────╯
```

Variable-length paths find friends of friends:

```cypher
MATCH (a:Person)-[:KNOWS*1..2]->(b:Person) WHERE a.name = 'Alice'
RETURN b.name AS reachable;
```

```
╭───────────╮
│ reachable │
╞═══════════╡
│ Bob       │
│ Carol     │
╰───────────╯
```

### 7. Aggregate, update and merge

```cypher
MATCH (p:Person) WHERE p.age > 30 RETURN count(*) AS over_30;   -- 2

MATCH (p:Person) WHERE p.name = 'Bob' SET p.age = 30;

MERGE (:Person {name: 'Dave'});   -- creates Dave
MERGE (:Person {name: 'Dave'});   -- finds him; no duplicate
MATCH (p:Person) RETURN count(*) AS people;                     -- 4
```

### 8. Mix SQL and the graph

The graph lives in two ordinary tables, `cypher_nodes(id, labels, properties)`
and `cypher_edges(id, src, dst, type, properties)`, with labels and properties
stored as JSON. Helper functions such as `cypher_prop()` and
`cypher_has_label()` make them easy to join with your own tables:

```sql
SELECT c.country, count(*) AS people
FROM cypher_nodes n
JOIN cities c ON c.name = cypher_prop(n.properties, '$.city')
WHERE cypher_has_label(n.labels, 'Person')
GROUP BY c.country;
```

```
╭─────────┬────────╮
│ country │ people │
╞═════════╪════════╡
│ DE      │      2 │
│ PT      │      1 │
╰─────────┴────────╯
```

Because it is all one SQLite database, `BEGIN` / `COMMIT` / `ROLLBACK`,
backups, `.dump` and every other SQLite tool cover the graph too.

### 9. Use it from C

```c
#include "sqlite3.h"   /* the unchanged SQLite header */

sqlite3 *db;
sqlite3_stmt *stmt;
sqlite3_open("social.db", &db);
sqlite3_prepare_v2(db,
    "MATCH (p:Person) WHERE p.age > 30 RETURN p.name AS name", -1, &stmt, 0);
while (sqlite3_step(stmt) == SQLITE_ROW) {
  printf("%s\n", sqlite3_column_text(stmt, 0));
}
sqlite3_finalize(stmt);
sqlite3_close(db);
```

Link with `libcypherlite.a` (or `libcypherlite.lib` / `cypherlite.dll` on
Windows) instead of SQLite.

## Tests

```sh
make test          # Windows: nmake /f Makefile.msc test
```

There are two suites. Each prints one PASS/FAIL line per test and writes a
Markdown report listing every test to `build/cypherlite/test-report.md`.

- **core** (`cypherlite/test/*.test`): Cypherlite's own regression tests,
  written in SQLite's Tcl test style. The build fails if any of them fail.
- **opencypher9** (`cypherlite/test/opencypher9/`): every example query in the
  [openCypher 9 language reference](https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf),
  run against the reference's example graphs and checked against its printed
  results. This suite measures how much of openCypher 9 Cypherlite supports.
  Its failures are reported but do not fail the build; see its
  [README](cypherlite/test/opencypher9/README.md).

`make test-core` and `make test-opencypher9` run one suite. GitHub Actions
runs the tests on every push, on Linux (both suites) and Windows (core), and
puts the full per-test report in the run's summary page.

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

Cypherlite implements a first subset of openCypher 9 (see
[`plans/001-cypher-query-engine.md`](plans/001-cypher-query-engine.md)). The
openCypher 9 suite shows exactly which reference examples work today. Known
gaps it exposes include:

- Result columns are named after the generated SQL instead of the Cypher
  expression (`n.name`) unless you use `AS`.
- Inline property maps in `MATCH` patterns, as in `MATCH (n {name: 'A'})`,
  produce invalid SQL. Filter with `WHERE` instead.
- `RETURN count(*)` over a `MATCH` that finds nothing returns no row instead
  of `0`.
- Cypher statements fail on a read-only connection, even reads, because
  Cypherlite tries to create its graph tables first.
- Deleting a node that still has relationships (plain `DELETE`, not
  `DETACH DELETE`) succeeds and leaves those relationships behind; openCypher
  requires an error.
- Not yet supported: `CALL` procedures, `UNION`, `shortestPath`, list
  comprehensions, temporal and spatial functions, and parameters (`$name`) in
  most positions.

## License

Cypherlite's own code is licensed under the Apache License 2.0 (see
[`LICENSE`](LICENSE)). The SQLite source in `sqlite/` is in the public domain.
The openCypher 9 examples in `cypherlite/test/opencypher9/` come from the
openCypher reference, also Apache 2.0; see its [`NOTICE`](cypherlite/test/opencypher9/NOTICE).
