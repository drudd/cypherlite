# Notes for agents working on Cypherlite

Read this before you change anything. It says what the project is aiming
for, how every change is judged, and the steps each change goes through.
[CONTRIBUTING.md](CONTRIBUTING.md) has the build and test details;
[CHANGELOG.md](CHANGELOG.md) has what each release did.

## The goal

Cypherlite is SQLite with openCypher: Cypher compiles to one SQL statement
over the graph tables, and SQLite's planner runs it. Two targets:

1. **100% openCypher compatibility.** The measure is the official
   openCypher TCK (M23, vendored in `cypherlite/test/tck/`): 3,878 of 3,897
   scenarios pass at 0.5.0 (99.5%). The openCypher 9 reference examples pass
   245 of 245, and the Neo4j manual examples 804 of 1,369.
2. **As fast as SQLite.** A Cypher query should cost what the same work
   costs written as SQL by hand on the same tables. `cypher_sql('...')`
   shows the SQL a query compiles to, and `EXPLAIN QUERY PLAN` works on
   Cypher. A scan where a hand-written query would search an index is a bug.
   Writes count too.

## How the work is done: hill climbing on the metrics

Every pull request is one step uphill. It must improve at least one metric,
compatibility or speed, and it must not make any other one worse without
saying so. The metrics:

| Metric | How to measure | Rule |
|---|---|---|
| core tests | `make test-core` | 100% always |
| tutorial and README examples | `make test-tutorial` | 100% always |
| openCypher 9, TCK, corpus suites | `make test-opencypher9`, `test-tck`, `test-corpus` | never fewer than `cypherlite/test/baseline.txt`; raise the baseline when more pass |
| query speed at scale | `cypherlite/tool/bench-scale.py` | compare with main |
| speed across releases | `cypherlite/tool/bench-history.py` | goes on the performance chart |
| expression and list speed | `cypherlite/tool/bench-query.py` | compare with main |

Judge every pull request on these numbers, your own and anyone else's. That
includes work from other AIs: review it, check every claim, and measure it.
Fix it or leave it out.

- **Measure, don't estimate.** Build main and the branch, then run both on
  the same quiet machine, alternating which goes first, and take medians.
  A build or test run in the background distorts timings: one slow query
  read 12 s alone and 59 s next to a build.
- **Weigh every regression.** Put it in the pull request with its numbers,
  say why it is worth it, and leave the decision to the user. In 0.5.0, for
  example, relationship inserts got about 1.5 times slower; the same change
  made indexed lookups about 100 times and shortest paths about 1,800 times
  faster. The CHANGELOG, the README and the pull request all said so.
- **Same answers.** A faster plan must give the same results as before,
  null included: Cypher comparisons are true, false or null. Check against
  the previous release on many value types, and under `NOT`, `OR` and
  `OPTIONAL MATCH`.
- **Numbers anyone can reproduce.** Every number in the CHANGELOG, the README
  or a pull request comes from a script in the repository that checks its
  results. Say what was measured, on what, and how many runs.

## Each change, step by step

1. Branch from main. Never push to main.
2. Make the change and add tests to `cypherlite/test/*.test`. Each test runs
   in a fresh shell on the test file's database, so a test that needs its
   own graph starts with `.open :memory:`.
3. Run every suite on Windows (`nmake /f Makefile.msc test`) and on Linux
   (`make test` and `make test-bindings`). Build with `gcc -Wall -Wextra`
   and keep it free of warnings. Compare the TCK, Neo4j manual and corpus
   failures with main's, not only the totals.
4. Benchmark the branch against main (see above).
5. Update the documents in the same pull request:
   - `CHANGELOG.md`: a line under **[Unreleased]**, with measured numbers.
   - `README.md`: the performance section, and the core test counts
     ("The core suite passes ...").
   - `docs/tutorial.md`, if users see the change. Every example in it runs
     as a test, with its output.
   - `cypherlite/test/baseline.txt`, when more tests pass.
   - The charts (next section).
6. Commit as Mark Faridani <faridani@gmail.com>. Add no Co-Authored-By line
   and no AI attribution, in commits or in pull requests.
7. Push the branch and open the pull request. `gh` is not installed, so use
   the GitHub web page. Wait for CI to pass, and merge only when the user
   says so.

## The charts: update them at every step

The README shows two hand-drawn charts. Keep them current.

- **openCypher compliance by commit**
  - Data: `docs/diagrams/opencypher-compliance.csv`. Script:
    `cypherlite/tool/plot-compliance.py`.
  - Add a row in any pull request that changes the TCK count, and in every
    release.
  - `number` is the commit's position on main
    (`git rev-list --first-parent --count`). Leave `commit` empty for the
    merge of the pull request that adds the row.
  - Widen `X1` and move labels in `LABEL_AT` when needed.
- **Speed by release**
  - Data: `docs/diagrams/performance.csv`. Scripts:
    `cypherlite/tool/bench-history.py` and
    `cypherlite/tool/plot-performance.py`.
  - Add each release. Every release is measured on the same machine: build
    the tag (`git worktree add --detach DIR vX.Y.Z`, then build it there).
  - Run `bench-history.py` with that release's library in `CYPHERLITE_LIB`
    and its own binding (`--bindings DIR/bindings/python`): today's
    binding calls functions older libraries don't have.
  - Do three alternating runs and take the median of each workload.
  - On a new machine, measure all the releases again: times from
    different machines don't compare.
  - In a pull request that changes speed, put the before-and-after numbers
    in the README performance section; the chart gets the release.

Render each chart and look at it before committing; labels collide easily.
Headless Edge or Chrome can save an SVG as a PNG:
`msedge --headless=new --screenshot=out.png --window-size=760,440 file:///...svg`.

## Releases

A minor version (0.x.0) may change the storage format or behaviour; a patch
(0.x.y) only fixes bugs. In a pull request:

- set `VERSION` and `CYPHERLITE_VERSION` in `cypherlite/src/cypher.h`;
- turn **[Unreleased]** into the version, date and a summary, and update
  the links at the bottom of `CHANGELOG.md`;
- add the release to both charts.

After the merge, tag the merge commit (`git tag -a vX.Y.Z -m "Cypherlite
X.Y.Z"`) and push the tag. `.github/workflows/release.yml` publishes the
Windows and Linux archives.

## Where things are

| Path | What it is |
|---|---|
| `sqlite/` | Upstream SQLite, byte for byte. Never edit it. |
| `cypherlite/src/cypher_translate.c` | Cypher to SQL; its header comment describes the design |
| `cypherlite/src/cypher_parse.c` | parser, `CREATE INDEX` and constraints |
| `cypherlite/src/cypher_values.c` | value semantics: `cypher_eq`, `cypher_cmp`, ordering keys, JSON tags |
| `cypherlite/src/cypher_storage.c` | graph schema (version 3) and its upgrade |
| `cypherlite/src/cypher_bfs.c` | breadth-first `shortestPath()` / `allShortestPaths()` |
| `cypherlite/test/` | tests, `all.tcl`, `baseline.txt`, the TCK, openCypher 9 and corpus suites |
| `cypherlite/tool/` | benchmarks, chart scripts, build and import tools |

## Lessons learned

- **Line endings.** Windows checkouts use CRLF, and `sed -i` in Git Bash
  drops the CR. Restore it with `unix2dos`, or edit with Python using
  `newline=""`.
- **No `INDEXED BY` and no count tables kept by triggers.** A hint can
  force a worse plan or name an index that doesn't exist. A count table
  drifted under `INSERT OR REPLACE` and slowed every write.
- **The schema cache is keyed by the schema text.** `PRAGMA schema_version`
  moves back on `ROLLBACK`, so it can't tell two schemas apart.
- **Early releases have slow plans.** In v0.1.0, a `MATCH` of two nodes
  found by computed property values scans every pair of nodes. That is why
  `bench-history.py` builds its relationships with SQL.
- **Check other AIs' work line by line.** The 0.5.0 work arrived with lost
  results past 100,000 rows, a stack overflow, a failing schema upgrade
  and corrupt indexes in older builds.

## Open work, roughly by value

- **The 19 TCK scenarios that fail:**
  - `List6-06.1` to `.8`: `size()` of a pattern predicate must be an error.
  - `Pattern1-22` to `-24`: a pattern in `RETURN`, `WITH` or `SET` must be
    an error.
  - `String8-05`, `String9-05`, `String10-05`: strings with a newline in
    `STARTS WITH`, `ENDS WITH` and `CONTAINS`.
  - `List1-02`: indexing into nested literal lists.
  - `List1-09.1`: indexing with a non-integer parameter must fail.
  - `Literals6-04`: a single-quoted string with an escaped quote.
  - `Call1-11`: a standalone call with a missing implicit argument must
    fail.
  - `Create4-01`: the large movie-graph `CREATE`.
- **Neo4j manual: 565 examples don't give the manual's result.** Some use
  features beyond openCypher; the rest are worth sorting by cause.
- **`id(n) IN $ids` scans every node.** Making it a lookup needs care with
  a null list: Cypher gives null, while an SQL `IN` over an empty set gives
  false.
- **Writing a relationship updates three wide indexes.** See whether
  narrower indexes keep the read speed.
- **"As fast as SQLite" has no harness yet.** Write one that times each
  `bench-scale.py` query against the hand-written SQL for it, and track
  the ratio.
