# Cypherlite — Implementing a Cypher Query Engine for SQLite

> **Implementation note (December 2026).** The integration described below
> originally patched `sqlite/src/prepare.c`, `sqlite/src/main.c` and SQLite's
> makefiles, with the Cypher sources under `sqlite/ext/cypher/`. Since then
> `sqlite/` is kept identical to upstream SQLite. The Cypher sources live in
> `cypherlite/src/`. The build generates `cypherlite.c` from SQLite's
> amalgamation, renaming `sqlite3RunParser()` and adding `cypher_hook.c`, which
> dispatches Cypher text to the translator (the same role as the `prepare.c`
> hook below). Helper functions are registered through `SQLITE_EXTRA_INIT`
> instead of the built-in extension list. See the README and
> `cypherlite/tool/mkcypherlite.tcl`.
>
> The translator was later generalized from fixed clause shapes to a
> pipeline: each clause transforms the current rows, and clauses such as
> `WITH` and `OPTIONAL MATCH` close the current SQL block into a subquery
> whose columns carry the variables. Writes compile to a script over a
> per-connection scratch table, `temp.cypher_rows`, run by `cypher_exec()`
> inside one `INSERT` statement, which also returns the rows of a final
> `RETURN`. The header comment of `cypherlite/src/cypher_translate.c`
> describes the current design.

## Context

This repository contains a vanilla SQLite source tree under `sqlite/` and a one-line README declaring the goal: a graph engine on top of SQLite that supports both SQL and openCypher queries against the same database. There is no existing Cypher or graph code in the tree — this is greenfield.

The end-user experience we are building toward: a user opens a `.db` file with the standard `sqlite3` shell or via `sqlite3_prepare_v2`, and can fluidly mix statements like `SELECT * FROM customers` and `MATCH (p:Person)-[:KNOWS]->(f) RETURN p.name, f.name`. Graph storage lives in the same database file as the user's regular SQL tables, so SQL and Cypher operate on a single source of truth and inherit SQLite's transactions, durability, and tooling.

**Decisions locked with the user:**
- **Dispatch**: bare Cypher recognized inside `sqlite3_prepare_v2` (small hook in `prepare.c`).
- **v1 scope**: read clauses (MATCH / OPTIONAL MATCH / WHERE / WITH / RETURN / ORDER BY / SKIP / LIMIT / DISTINCT / UNWIND) **plus** basic writes (CREATE, MERGE, SET, DETACH DELETE).
- **Execution**: translate Cypher AST to SQL against two backing tables (the "Apache AGE on Postgres" approach), reusing SQLite's optimizer, indexes, and transaction model.
- **Schema**: auto-bootstrap `cypher_nodes` and `cypher_edges` on first Cypher statement.

## Architecture overview

```
   SQL or Cypher text
          │
          ▼
   sqlite3_prepare_v2  ──►  cypherSniffDialect()  ──┐
          │                                          │ "looks like Cypher"
          │ "SQL"                                    ▼
          │                              cypherTranslate(zSql) → SQL text
          ▼                                          │
   sqlite3RunParser  ◄──────────────────────────────┘
          │
          ▼
        VDBE
          │
          ▼
  cypher_nodes(id, labels JSON, properties JSON)
  cypher_edges(id, src INTEGER, dst INTEGER, type TEXT, properties JSON)
  (plus user's regular tables)
```

The translator emits ordinary SQL targeting the two graph tables. SQLite's existing planner, B-tree, indexes, and JSON1 functions do all the heavy lifting. We add a **parser + translator**; we do **not** add a new executor, VDBE opcodes, or storage layer.

## File layout (new code)

Mirror `ext/fts5/` — which already has its own Lemon grammar and clean module boundaries — under a new `ext/cypher/` directory:

```
sqlite/ext/cypher/
  cypher.h              public API: sqlite3CypherInit, sqlite3CypherSniffDialect, sqlite3CypherTranslate
  cypherInt.h           internal AST node types, parser/translator structs
  cypher_main.c         module init, hook registration, error plumbing
  cypher_tokenize.c     Cypher lexer (keywords, identifiers, numeric/string literals, operators)
  cypherparse.y         Lemon grammar for openCypher (produces cypherparse.c/.h at build time)
  cypher_ast.c          AST allocation, walking, and pretty-print helpers (for debugging)
  cypher_translate.c    AST → SQL text (the heart of v1)
  cypher_storage.c      auto-bootstrap of cypher_nodes / cypher_edges + indexes; helper SQL functions
  cypher_funcs.c        scalar functions: cypher_label(), cypher_type(), cypher_id(), cypher_prop(), cypher_labels()
  test/                 .test files driven by SQLite's existing TCL test harness
```

Reference precedents inside the existing tree:
- **`ext/fts5/fts5parse.y` + `ext/fts5/fts5_main.c`** — exact template for an extension that ships its own Lemon parser and registers itself as a built-in.
- **`ext/misc/closure.c`** — minimal example of a graph-traversal virtual table; informs our recursive-CTE approach for variable-length patterns.
- **`src/json.c`** — native JSON functions (`json_extract`, `json_set`, `json_array`, `json_object`, `json_each`) we will lean on for property bags.

## Implementation phases

### Phase 1 — Storage and skeleton

1. Create `ext/cypher/cypher.h`, `cypherInt.h`, `cypher_main.c` with `sqlite3CypherInit(sqlite3*)`.
2. In `cypher_storage.c`, implement `cypherEnsureSchema(sqlite3*)`:
   - `CREATE TABLE IF NOT EXISTS cypher_nodes(id INTEGER PRIMARY KEY, labels TEXT NOT NULL DEFAULT '[]', properties TEXT NOT NULL DEFAULT '{}')`
   - `CREATE TABLE IF NOT EXISTS cypher_edges(id INTEGER PRIMARY KEY, src INTEGER NOT NULL REFERENCES cypher_nodes(id), dst INTEGER NOT NULL REFERENCES cypher_nodes(id), type TEXT NOT NULL, properties TEXT NOT NULL DEFAULT '{}')`
   - `CREATE INDEX IF NOT EXISTS cypher_edges_src ON cypher_edges(src, type)`
   - `CREATE INDEX IF NOT EXISTS cypher_edges_dst ON cypher_edges(dst, type)`
   - Schema-stable; tracked by a `cypher_meta(key, value)` row so we can migrate later.
3. Register scalar helpers via `sqlite3_create_function`:
   - `cypher_has_label(labels_json, 'Person')` — used in WHERE pushdowns.
   - `cypher_prop(json, '$.name')` — thin wrapper around `json_extract` so generated SQL stays readable.
4. Wire build: append a `CYPHER_SRC` block to `main.mk` mirroring `FTS5_SRC` (lines 1735–1759), add a `cypherparse.c` rule running `lemon` on `cypherparse.y`, gate everything on `SQLITE_ENABLE_CYPHER`. Mirror in `Makefile.msc` and `Makefile.in`.
5. Register the extension as a built-in by adding to `sqlite3BuiltinExtensions[]` in `src/main.c:57` under `#ifdef SQLITE_ENABLE_CYPHER` (mirror the `sqlite3Fts5Init` entry at `src/main.c:62`).

### Phase 2 — Lexer, parser, and AST

6. Cypher tokens in `cypher_tokenize.c`: keywords (case-insensitive: MATCH, OPTIONAL, WHERE, WITH, RETURN, CREATE, MERGE, SET, DELETE, DETACH, UNWIND, ORDER, BY, SKIP, LIMIT, DISTINCT, AS, AND, OR, NOT, IN, IS, NULL, TRUE, FALSE), identifiers, integer/float/string literals, operators (`=`, `<>`, `<`, `<=`, `>`, `>=`, `+`, `-`, `*`, `/`), punctuation (`(`, `)`, `[`, `]`, `{`, `}`, `,`, `:`, `.`, `;`), and the relationship arrows `-`, `->`, `<-`, `[`, `]`, `*` (variable length).
7. `cypherparse.y` (Lemon grammar) covering:
   - `Query → ReadingClause* (UpdatingClause | Return)?`
   - `ReadingClause → Match | OptionalMatch | With | Unwind`
   - `UpdatingClause → Create | Merge | Set | Delete | DetachDelete`
   - `Match → MATCH PatternList (WHERE Expr)?`
   - `PatternList → Pattern (',' Pattern)*`
   - `Pattern → NodePattern (Rel NodePattern)*`
   - `NodePattern → '(' Var? (':' Label)* PropMap? ')'`
   - `Rel → '-' '[' Var? (':' RelType ('|' RelType)*)? VarLength? PropMap? ']' '-' | similar with arrows`
   - `VarLength → '*' Int? ('..' Int?)?`
   - `PropMap → '{' (Key ':' Expr (',' Key ':' Expr)*)? '}'`
   - `Expr` covers `.`-access, label tests, comparisons, AND/OR/NOT, IS NULL, IN, arithmetic, function calls, list literals, parameter `$name`.
   - `Return → RETURN DISTINCT? ProjList (ORDER BY ...)? (SKIP Expr)? (LIMIT Expr)?`
8. AST node types in `cypherInt.h`: `CypherAst`, `CypherPattern`, `CypherNodePat`, `CypherRelPat`, `CypherExpr`, `CypherReturn`, etc. Use a single tagged union with an arena allocator anchored to a `CypherParse` context (same pattern as `Parse` in `src/sqliteInt.h:3875`) so cleanup is one free.

### Phase 3 — Dispatcher hook in `prepare.c`

9. Add `cypherSniffDialect(const char *zSql)` to `cypher_main.c`. It skips leading whitespace and SQL/Cypher comments (`--`, `//`, `/* … */`), then case-insensitively matches the first identifier against `{MATCH, OPTIONAL, CREATE, MERGE, WITH, UNWIND, RETURN, DETACH}`. Returns `1` for Cypher, `0` for SQL. Conservative: anything ambiguous (e.g. bare `CREATE TABLE`) is detected by looking at the *second* token — `CREATE TABLE/INDEX/VIEW/TRIGGER/VIRTUAL` stays SQL; `CREATE (` is Cypher.
10. Edit `src/prepare.c` around lines **777–787** (the `sqlite3RunParser` calls in `sqlite3Prepare`). Add a guarded block:
    ```c
    #ifdef SQLITE_ENABLE_CYPHER
        if( sqlite3CypherSniffDialect(zSqlCopy) ){
          char *zXlate = 0;
          rc = sqlite3CypherTranslate(db, zSqlCopy, &zXlate, &sParse.zErrMsg);
          if( rc==SQLITE_OK ){
            sqlite3DbFree(db, zSqlCopy);
            zSqlCopy = zXlate;   /* fall through to RunParser with translated SQL */
          } else {
            sParse.rc = rc;
            goto skip_runparser;
          }
        }
    #endif
        sqlite3RunParser(&sParse, zSqlCopy);
    skip_runparser: ;
    ```
    Apply the same logic to the no-copy branch at line 786. This is the **only** edit to core SQLite source.
11. Bootstrap call: the first time `cypherSniffDialect()` returns true on a given connection, the translator calls `cypherEnsureSchema(db)` before producing SQL. Cache the "schema ready" bit on the connection via `sqlite3_set_auxdata` on the connection (or a small hash keyed on `db`).

### Phase 4 — Translator (`cypher_translate.c`)

This is the largest module. Translate each AST shape to SQL text using a string builder.

12. **MATCH compilation** — assign each node and relationship variable a unique row alias (`n0`, `r0`, `n1`, …) and emit:
    - `FROM cypher_nodes n0` for each node variable; pin label predicates as `WHERE cypher_has_label(n0.labels,'Person')`.
    - `JOIN cypher_edges r0 ON r0.src = n0.id` and `JOIN cypher_nodes n1 ON n1.id = r0.dst` for each `-[r]->` step; flip src/dst for `<-`; OR-of-both for undirected `--`.
    - Inline property-map filters from `{key: val}` as `cypher_prop(n0.properties,'$.key') = val`.
    - **Variable-length** `-[*1..3]->`: emit a recursive CTE
      ```sql
      WITH RECURSIVE walk(src, dst, depth) AS (
        SELECT src, dst, 1 FROM cypher_edges WHERE type = 'KNOWS'
        UNION ALL
        SELECT walk.src, e.dst, depth+1
        FROM walk JOIN cypher_edges e ON e.src = walk.dst
        WHERE depth < 3 AND e.type = 'KNOWS'
      )
      ```
      and join the outer query to `walk`. Lower bound 0 means we add an identity row.
    - **OPTIONAL MATCH** → `LEFT JOIN` on the relationship/node steps; the rest of the predicate moves into the `ON` clause.
13. **WHERE compilation** — recursive walk over `CypherExpr`. Property access `n.prop` becomes `cypher_prop(n.properties, '$.prop')`. Label test `n:Person` becomes `cypher_has_label(n.labels,'Person')`. Other operators map 1:1 to SQL operators. Parameters `$name` become SQL bind parameters `?N`.
14. **RETURN compilation** — `RETURN n.name AS x, count(*)` becomes `SELECT cypher_prop(n.properties,'$.name') AS x, count(*) FROM …`. `RETURN n` (whole node) becomes `SELECT json_object('id',n.id,'labels',n.labels,'properties',n.properties)`. Aggregates trigger automatic `GROUP BY` over non-aggregated projections (Cypher semantics, not SQL). DISTINCT, ORDER BY, SKIP, LIMIT pass through directly.
15. **WITH compilation** — emit as a CTE; subsequent clauses reference its columns by alias. Aggregations in WITH work the same as in RETURN.
16. **UNWIND** — `UNWIND list AS x` becomes `, json_each(list_expr) AS x`. The translator references `x.value` for the bound variable.
17. **CREATE** — for each `(n:Label {props})`, emit `INSERT INTO cypher_nodes(labels, properties) VALUES (json_array('Label'), json('{…}')) RETURNING id`. Carry the returned ids in a CTE so later relationship inserts can reference them. For `(a)-[:T {p}]->(b)` with already-bound `a` and `b`, emit `INSERT INTO cypher_edges(src, dst, type, properties) SELECT a.id, b.id, 'T', json('{…}') FROM …`.
18. **MERGE** — emit a `SELECT` for the match, branching: if a row exists, bind it; else execute the equivalent CREATE. v1 implementation: `INSERT … SELECT … WHERE NOT EXISTS (SELECT 1 FROM …)` for the typical "merge a single node" case. Multi-pattern MERGE deferred to v1.1; reject with a clear error.
19. **SET** — `SET n.prop = expr` becomes `UPDATE cypher_nodes SET properties = json_set(properties, '$.prop', expr) WHERE id IN (… match query …)`. `SET n = {…}` (full property replace) becomes `UPDATE … SET properties = json(…)`. `SET n :NewLabel` appends to the labels array via `json_insert`.
20. **DETACH DELETE** — `DELETE FROM cypher_edges WHERE src IN (matched) OR dst IN (matched); DELETE FROM cypher_nodes WHERE id IN (matched);` emitted as a multi-statement compound and executed inside a savepoint.
21. **Error formatting** — every translator error returns a useful message with the offending token's source position; `sParse.zErrMsg` carries it back through `sqlite3_prepare_v2` so the CLI prints it cleanly.

### Phase 5 — Verification

22. **Unit tests** (`ext/cypher/test/*.test` using SQLite's existing TCL harness):
    - `cypher_basic.test` — open in-memory db, run `MATCH (n) RETURN count(*)` on empty graph → 0; `CREATE (:Person {name:'Alice'})` then `MATCH (n) RETURN n.name` → `Alice`.
    - `cypher_patterns.test` — 2-hop and 3-hop joins; undirected matches; multiple labels; property-map filters.
    - `cypher_varlen.test` — `-[*1..3]->` on a chain of 5 nodes; assert depth bounds.
    - `cypher_writes.test` — CREATE / MERGE-as-create / MERGE-as-match / SET / DETACH DELETE.
    - `cypher_optional.test` — OPTIONAL MATCH returns nulls.
    - `cypher_aggregates.test` — count, collect, implicit GROUP BY.
    - `cypher_errors.test` — malformed queries surface readable errors.
    - `cypher_dialect.test` — confirm `CREATE TABLE` and `SELECT …` still go through the SQL parser unchanged (no regression for the SQL side).
23. **Build verification**:
    - `make CFLAGS="-DSQLITE_ENABLE_CYPHER"` on Linux/macOS; `nmake /f Makefile.msc CYPHER=1` on Windows.
    - Confirm the amalgamation still builds with and without the flag.
    - Run the **full existing SQLite test suite** (`make test`) with `SQLITE_ENABLE_CYPHER` enabled to prove the `prepare.c` hook has no SQL-side regression.
24. **Interactive smoke test**: build the `sqlite3` shell, open `:memory:`, run:
    ```
    CREATE (:Person {name:'Alice', age:30});
    CREATE (:Person {name:'Bob', age:25});
    MATCH (a:Person), (b:Person) WHERE a.name='Alice' AND b.name='Bob' CREATE (a)-[:KNOWS {since:2020}]->(b);
    MATCH (a)-[r:KNOWS]->(b) RETURN a.name, r.since, b.name;
    .tables
    SELECT * FROM cypher_nodes;
    ```
    Confirm: each line works, Cypher and SQL coexist on the same connection, graph tables are visible to plain SQL.

## Critical files modified or created

**Edited (one file in core SQLite, minimal change):**
- `sqlite/src/prepare.c` — add ~10-line guarded dispatcher block around lines 777–787 (Phase 3, step 10).
- `sqlite/src/main.c` — add `sqlite3CypherInit` to `sqlite3BuiltinExtensions[]` around line 62 (Phase 1, step 5).
- `sqlite/main.mk`, `sqlite/Makefile.msc`, `sqlite/Makefile.in` — add `CYPHER_SRC` block and `cypherparse.c` lemon rule (Phase 1, step 4).

**Created (all under `sqlite/ext/cypher/`):**
- `cypher.h`, `cypherInt.h`
- `cypher_main.c`, `cypher_tokenize.c`, `cypherparse.y`, `cypher_ast.c`, `cypher_translate.c`, `cypher_storage.c`, `cypher_funcs.c`
- `test/cypher_*.test` per Phase 5.

## What is deferred (out of v1, documented for v1.1)

- `REMOVE` clause (emulate via `SET prop = NULL`).
- List comprehensions and pattern comprehensions (`UNWIND` is the v1 workaround).
- `CALL` and procedures.
- Multi-pattern `MERGE` with `ON CREATE` / `ON MATCH` setters.
- String/math/date function libraries beyond the minimum.
- `EXPLAIN` for Cypher.
- Named graphs (single global graph in v1).
- Cypher-side schema constraints (uniqueness, existence).

## Reused existing functionality

- `src/json.c` JSON1 functions for property bags, label arrays, list values.
- `tool/lemon.c` — same parser generator used for `parse.y` and `fts5parse.y`.
- SQLite recursive CTEs for variable-length paths (no new traversal code needed).
- SQLite transactions, indexes, B-tree, planner — all free, all reused.
- The `Parse` / `Token` / arena-allocation idiom from `src/sqliteInt.h` for the Cypher parser.
- Existing `ext/fts5/` build wiring as the literal template for our Makefile additions.
