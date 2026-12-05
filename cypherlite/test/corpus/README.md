# Query corpus

Cypher queries collected from other projects (parser test suites, graph
databases, benchmarks, documentation and a dataset), used to measure how
much real-world Cypher Cypherlite handles. `cypherlite/test/corpus.tcl` runs
them as the `corpus` suite of `cypherlite/test/all.tcl`; the README's
"Query corpus" section has the latest results.

Each folder holds the queries from one project, with that project's
`LICENSE` (and `NOTICE`, if it has one) and a `SOURCE` file naming the
repository and commit they were taken from. Nothing here is edited by hand:
`cypherlite/tool/extract-corpus.py` writes it.

## What is checked

Most folders hold a `queries.txt`. Each case is one query (or a few
statements), marked `ok` if it is valid or `error` if the project's own
tests expect it to be rejected. Cypherlite checks each without running it,
with `cypher_check()`, and reports two suites per project:

- **`corpus/<project>`**: the case compiles. Cypherlite parses it, resolves
  its variables and functions, and translates it to SQL that SQLite accepts.
  This is what running the query needs.
- **`parse/<project>`**: the case parses (`cypher_check(q, 'parse')`). Parser
  test suites contain many queries that are well formed but not valid, such
  as `RETURN x` with no `x` defined, which every database rejects; for them
  this is the fairer measure.

An `error` case passes if Cypherlite rejects it.

`neo4j-manual/` instead holds Gherkin scenarios built from the Neo4j Cypher
Manual: each example's setup queries, the query, and the result table the
manual shows. They run like the openCypher TCK, so they check results, not
just compilation. Examples marked to fail in the manual must raise an error;
examples whose results the manual does not show, or skips in its own tests,
must run without error.

## What is left out

- Schema and administration commands (`CREATE INDEX`, `SHOW`, `GRANT`,
  `CREATE DATABASE`, Kuzu's `CREATE NODE TABLE` and `COPY`), and stand-alone
  procedure calls (`CALL db.labels()`): they belong to each product, not to
  the query language.
- Queries that the project's own tests expect to fail because of a
  limitation of that product (Apache AGE, Kuzu), rather than because they
  are invalid.
- Duplicates within a project.
- Projects whose license does not allow redistribution, or that have no
  license: Neo4j itself (GPL-3.0), FalkorDB (SSPL/AGPL), the Neo4j Movies
  and Northwind examples, and community cheat sheets. The openCypher TCK is
  already its own suite (`cypherlite/test/tck/`).

Many queries use features of one product: Neo4j's newer syntax (quantified
path patterns, `CALL { } IN TRANSACTIONS`, `LET`, `FILTER`, `SEARCH`),
procedures, APOC, Kuzu's and AGE's own functions and operators. Their
failures are expected; the numbers measure coverage of the Cypher in use, not
conformance. The TCK measures conformance.

## Projects

| Folder | Project | License | What |
|---|---|---|---|
| `antlr-grammars` | [ANTLR grammars-v4](https://github.com/antlr/grammars-v4/tree/master/cypher) | BSD | example queries for the Cypher grammar |
| `apache-age` | [Apache AGE](https://github.com/apache/age) | Apache-2.0 | Cypher in the regression tests (`regress/sql`) |
| `cypher-dsl` | [Neo4j Cypher-DSL](https://github.com/neo4j/cypher-dsl) | Apache-2.0 | parser test resources and tests |
| `cypher-language-support` | [Neo4j Cypher language support](https://github.com/neo4j/cypher-language-support) | Apache-2.0 | inputs of the formatter tests |
| `kuzu` | [Kuzu](https://github.com/kuzudb/kuzu) | MIT | `-STATEMENT` queries of the end-to-end tests |
| `ldbc-snb-bi` | [LDBC SNB BI](https://github.com/ldbc/ldbc_snb_bi) | Apache-2.0 | Business Intelligence queries and updates (Neo4j) |
| `ldbc-snb-interactive-v1` | [LDBC SNB Interactive v1](https://github.com/ldbc/ldbc_snb_interactive_v1_impls) | Apache-2.0 | Interactive workload queries (Cypher) |
| `ldbc-snb-interactive-v2` | [LDBC SNB Interactive v2](https://github.com/ldbc/ldbc_snb_interactive_v2_impls) | Apache-2.0 | Interactive workload queries (Cypher) |
| `libcypher-parser` | [libcypher-parser](https://github.com/cleishm/libcypher-parser) | Apache-2.0 | queries in the C unit tests |
| `neo4j-manual` | [Neo4j Cypher Manual](https://github.com/neo4j/docs-cypher) | Apache-2.0 | examples with setup and expected results |
| `opencypher-front-end` | [openCypher front-end](https://github.com/opencypher/front-end) | Apache-2.0 | whole queries in the parser tests |
| `opencypher-transpiler` | [Microsoft openCypherTranspiler](https://github.com/microsoft/openCypherTranspiler) | MIT | queries in the tests |
| `pycypher` | [pycypher](https://github.com/Mizzlr/pycypher) | MIT | queries in the parser tests |
| `shopify-cypher-parser` | [Shopify cypher-parser](https://github.com/Shopify/cypher-parser) | MIT | queries in the tests |
| `text2cypher` | [Neo4j Text2Cypher 2024v1](https://huggingface.co/datasets/neo4j/text2cypher-2024v1) | Apache-2.0 | the test split's Cypher queries |

## Refreshing

Check out each project into a folder named as in the table. The Text2Cypher
folder holds `test.json`: a JSON list of the test split's rows, each with
`instance_id` and `cypher`, as the Hugging Face datasets server returns them
(`https://datasets-server.huggingface.co/rows?dataset=neo4j/text2cypher-2024v1&config=default&split=test`).
Then run:

```sh
python3 cypherlite/tool/extract-corpus.py SRCDIR
tclsh cypherlite/test/all.tcl -suite corpus -metrics cypherlite/test/corpus/METRICS.md build/cypherlite/cypherlite
```

`-metrics` rewrites [`METRICS.md`](METRICS.md): the results by query
category (cypherlite/test/category.tcl), for all sources together and for
each source. Copy its tables into the README's "By query category" section.

The counts are ratcheted like the TCK's: `cypherlite/test/baseline.txt`
records them, and a run that passes fewer fails. Record new counts with
`-update-baseline`.
