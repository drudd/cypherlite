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
| `cypherlite/tool/` | Build and maintenance scripts (`mkcypherlite.tcl`, `update-sqlite.tcl`, `update-tck.tcl`, `extract-opencypher9.py`). |
| `cypherlite/test/` | Test suites and the test runner, including the vendored openCypher TCK. |
| `docs/` | The [tutorial](docs/tutorial.md). |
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

**[Read the full tutorial](docs/tutorial.md)**. It builds a book-club graph
step by step: patterns, filtering, sorting, paths of any length, grouping,
updates, transactions, parameters, joins with SQL tables, views, recursive
queries, full-text search, indexes and the C API. Every example in it (and
in this README) is run by the test suite, so the outputs you see are real.

## Tests

```sh
make test          # Windows: nmake /f Makefile.msc test
```

There are four suites. Each prints one PASS/FAIL line per test and writes a
Markdown report listing every test to `build/cypherlite/test-report.md`.

| Suite | What it checks | Fails the build? |
|-------|----------------|------------------|
| **core** (`cypherlite/test/*.test`) | Cypherlite's own regression tests, in SQLite's Tcl test style. | Yes |
| **tutorial** | Every `cypher`/`sql` example in [`docs/tutorial.md`](docs/tutorial.md) and this README, run in order and compared with the output shown. | Yes |
| **opencypher9** (`cypherlite/test/opencypher9/`) | Every example query in the [openCypher 9 language reference](https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf), run on the reference's example graphs. | No: tracks progress |
| **tck** (`cypherlite/test/tck/`) | The [openCypher Technology Compatibility Kit](https://github.com/opencypher/openCypher/tree/master/tck), the official conformance suite: about 3,900 scenarios checking results, errors and side effects. | No: tracks progress |

Run one suite with `make test-core`, `make test-tutorial`,
`make test-opencypher9` or `make test-tck` (`nmake /f Makefile.msc ...` on
Windows). GitHub Actions runs all suites on Linux and the core and tutorial
suites on Windows on every push, and puts the per-test report on the run's
summary page.

In the tck suite, a scenario that expects an error passes if Cypherlite
raises any error, since Cypherlite does not classify errors the way the TCK
does. The TCK is vendored unchanged from upstream; refresh it with
`tclsh cypherlite/tool/update-tck.tcl`.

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

Cypherlite implements most of openCypher 9's clauses and expressions:
`MATCH`, `OPTIONAL MATCH`, `WITH`, `UNWIND`, `RETURN`, `UNION`, `CREATE`,
`MERGE` (with `ON CREATE`/`ON MATCH`), `SET`, `REMOVE`, `DELETE`, `CASE`,
list comprehensions, quantifiers, pattern predicates, and the common string,
list, number and conversion functions (see
[`plans/001-cypher-query-engine.md`](plans/001-cypher-query-engine.md) for
the design). The opencypher9 and tck suites measure exactly how much, and the
tutorial's
[chapter 19](docs/tutorial.md#19-what-cypherlite-does-not-support-yet)
lists the main gaps: named paths, `CALL`, temporal types and a number of the
type errors openCypher requires.

Every query compiles to plain SQL over the two graph tables, so SQLite's
planner does the work: a property read is `json_extract(...)` on the node's
row, and an index on that expression speeds it up (see the tutorial's
[chapter 17](docs/tutorial.md#17-making-queries-fast)). A query that writes
runs as one statement, so it is atomic; it can end with `RETURN`.

## License

Cypherlite's own code is licensed under the Apache License 2.0 (see
[`LICENSE`](LICENSE)). The SQLite source in `sqlite/` is in the public domain.
The openCypher 9 examples in `cypherlite/test/opencypher9/` and the TCK in
`cypherlite/test/tck/` come from the openCypher project, also Apache 2.0; see
[`cypherlite/test/opencypher9/NOTICE`](cypherlite/test/opencypher9/NOTICE)
and [`cypherlite/test/tck/NOTICE`](cypherlite/test/tck/NOTICE).
