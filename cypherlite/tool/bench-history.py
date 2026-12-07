"""Time a fixed set of workloads in a way every release can run, to compare
releases: graph queries on the graph of bench-scale.py, expressions over
in-memory rows, and writes. It prints one line of JSON: for each workload
its group and median time in milliseconds, or null if the result was wrong.
Each result is also printed to stderr as it is measured.

Run it with Python 3, once per release, with that release's library in
CYPHERLITE_LIB and its Python binding in --bindings (by default, this
checkout's bindings/python). plot-performance.py draws the README's
performance chart from the recorded results in
docs/diagrams/performance.csv. The queries use no parameters and no
features newer than 0.1.0.
"""

import json
import os
import sys
from pathlib import Path
from statistics import median
from time import perf_counter_ns

ROOT = Path(__file__).resolve().parents[2]
args = sys.argv[1:]
BINDINGS = args[args.index("--bindings") + 1] if "--bindings" in args else str(ROOT / "bindings" / "python")
sys.path.insert(0, BINDINGS)
import cypherlite  # noqa: E402

DOC = "MATCH (a:Doc {externalId: 'doc-1'})"
GRID = "(:Doc {externalId: 'doc-3001'})-[:GRID*..6]->(:Doc {externalId: 'doc-3350'})"

GRAPH = [
    ("Look up a node by an indexed property",
     "MATCH (d:Doc {externalId: 'doc-4500'}) RETURN d.num", [(4500,)]),
    ("MATCH three ids through UNWIND",
     "UNWIND ['doc-10', 'doc-4500', 'doc-8999'] AS x MATCH (d:Doc {externalId: x}) "
     "RETURN d.num ORDER BY d.num", [(10,), (4500,), (8999,)]),
    ("MERGE three ids through UNWIND",
     "UNWIND ['doc-10', 'doc-4500', 'doc-8999'] AS x MERGE (d:Doc {externalId: x}) "
     "RETURN count(d)", [(3,)]),
    ("Count relationships of one type", "MATCH ()-[r:CITES]->() RETURN count(r)", [(500,)]),
    ("Count nodes with a label", "MATCH (d:Doc) RETURN count(d)", [(9000,)]),
    ("Count two-hop neighbours",
     DOC + "-[:LINKS]->()-[:LINKS]->(c) RETURN count(c)", [(576,)]),
    ("Ten latest relationships of one node",
     DOC + "-[r:RECENT]->(b) RETURN r.ts ORDER BY r.ts DESC LIMIT 10",
     [(i,) for i in range(2000, 1990, -1)]),
    ("shortestPath() up to 6 hops",
     f"MATCH p = shortestPath({GRID}) RETURN length(p)", [(5,)]),
    ("allShortestPaths() up to 6 hops",
     f"MATCH p = allShortestPaths({GRID}) RETURN count(p)", [(60,)]),
]

EXPRESSIONS = [
    ("any() over 100,000 three-element lists",
     "UNWIND range(1,100000) AS i WITH [i, i+1, i+2] AS l "
     "WHERE any(x IN l WHERE x % 5 = 0) RETURN count(*)", [(60000,)]),
    ("any() over a literal list on 100,000 rows",
     "UNWIND range(1,100000) AS i WITH i WHERE any(x IN [3, 5, 7] WHERE i % x = 0) "
     "RETURN count(*)", [(54286,)]),
    ("Integer arithmetic on 300,000 rows",
     "UNWIND range(1,300000) AS i RETURN sum(i * 2 - i % 7 + i / 3)", [(104999350002,)]),
    ("=~ on 200,000 strings",
     "UNWIND range(1,200000) AS i WITH toString(i) AS s WHERE s =~ '1.*9' RETURN count(*)",
     [(11111,)]),
    ("collect() of 200,000 strings",
     "UNWIND range(1,200000) AS i RETURN size(collect(toString(i)))", [(200000,)]),
    ("Map projection of 100,000 maps",
     "UNWIND range(1,100000) AS i WITH {a: i, b: 2} AS m RETURN count(m {.*, c: 1})",
     [(100000,)]),
    ("200,000 three-element list literals",
     "UNWIND range(1,200000) AS i RETURN count([i, i * 0.5, 'x'])", [(200000,)]),
    ("Sum of 100,000 range elements",
     "UNWIND range(1,100000) AS i RETURN sum(i)", [(5000050000,)]),
    ("10,000 distinct integers through WITH",
     "UNWIND range(1,10000) AS i WITH DISTINCT i RETURN sum(i)", [(50005000,)]),
    ("200 slices of a 10,000-element list",
     "WITH range(0, 9999) AS xs UNWIND range(0, 199) AS i "
     "RETURN sum(size(xs[i % 5..i % 5 + 3]))", [(600,)]),
]

# Each write starts from the graph its first query makes, in a fresh
# in-memory database; the check counts what the write left.
WRITES = [
    ("Create 20,000 nodes", None,
     "UNWIND range(1,20000) AS i CREATE (:N {k: i, s: 'x' + toString(i)})",
     "MATCH (n:N) RETURN count(n)", 20000),
    ("Create 10,000 relationships with their nodes", None,
     "UNWIND range(1,10000) AS i CREATE (:N {k: i})-[:R {w: i}]->(:M {k: i})",
     "MATCH ()-[r:R]->() RETURN count(r)", 10000),
    ("Set 20,000 properties",
     "UNWIND range(1,20000) AS i CREATE (:N {k: i})",
     "MATCH (n:N) SET n.v = n.k * 2", "MATCH (n:N) RETURN sum(n.v)", 400020000),
    ("DETACH DELETE 5,000 nodes",
     "UNWIND range(1,5000) AS i CREATE (:N {k: i})-[:R]->(:M {k: i})",
     "MATCH (n:N) DETACH DELETE n", "MATCH (n) RETURN count(n)", 5000),
]


def build(db):
    # The graph of bench-scale.py: 9,000 :Doc and 1,000 :Topic nodes and
    # 53,606 relationships, with an index on Doc.externalId.
    db.execute("UNWIND range(1, 9000) AS i "
               "CREATE (:Doc {externalId: 'doc-' + toString(i), num: i})")
    db.execute("UNWIND range(1, 1000) AS i CREATE (:Topic {name: 'topic-' + toString(i)})")
    db.execute("CREATE INDEX doc_ext FOR (d:Doc) ON (d.externalId)")
    # Node i is doc-i. The relationships are inserted with SQL because
    # early releases scan every pair of nodes for a MATCH of two nodes by
    # computed property values.
    db.execute("""WITH RECURSIVE seq(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM seq WHERE i < 500)
                  INSERT INTO cypher_edges(src, dst, type, properties)
                  SELECT i, i + 1, 'CITES', '{"ts":' || i || '}' FROM seq""")
    db.execute("""WITH RECURSIVE seq(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM seq WHERE i < 2000)
                  INSERT INTO cypher_edges(src, dst, type, properties)
                  SELECT 1, i + 1, 'RECENT', '{"ts":' || i || '}' FROM seq""")
    db.execute("""WITH RECURSIVE seq(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM seq WHERE i < 47500)
                  INSERT INTO cypher_edges(src, dst, type, properties)
                  SELECT (i - 1) % 2000 + 1,
                         ((i - 1) % 2000 + 1 + (i / 2000) * 13 + 1) % 2000 + 1,
                         'LINKS', '{"w":' || (i % 100) || '}'
                  FROM seq""")
    db.execute("""WITH RECURSIVE seq(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM seq WHERE i < 600)
                  INSERT INTO cypher_edges(src, dst, type, properties)
                  SELECT 3001 + i, 3001 + (i + d) % 600, 'GRID', '{}'
                  FROM seq, (SELECT 1 AS d UNION ALL SELECT 7 UNION ALL SELECT 19
                             UNION ALL SELECT 41 UNION ALL SELECT 97 UNION ALL SELECT 151)""")
    db.execute("ANALYZE")


def timed(db, query):
    start = perf_counter_ns()
    rows = db.execute(query)
    return (perf_counter_ns() - start) / 1_000_000, [tuple(r) for r in rows]


def run_queries(db, group, workloads, out):
    for label, query, expected in workloads:
        try:
            samples = []
            for _ in range(6):
                ms, rows = timed(db, query)
                if rows != expected:
                    raise ValueError(rows)
                samples.append(ms)
            out[label] = [group, round(median(samples[1:]), 4)]
        except Exception:
            out[label] = [group, None]
        print(f"# {label}: {out[label][1]}", file=sys.stderr, flush=True)


def run_writes(out):
    for label, prep, query, check, expected in WRITES:
        try:
            samples = []
            for _ in range(4):
                db = cypherlite.connect(":memory:")
                if prep:
                    db.execute(prep)
                ms, _ = timed(db, query)
                if db.execute(check)[0][0] != expected:
                    raise ValueError(label)
                db.close()
                samples.append(ms)
            out[label] = ["writes", round(median(samples[1:]), 4)]
        except Exception:
            out[label] = ["writes", None]
        print(f"# {label}: {out[label][1]}", file=sys.stderr, flush=True)


def main():
    out = {}
    db = cypherlite.connect(":memory:")
    build(db)
    run_queries(db, "graph", GRAPH, out)
    db.close()
    db = cypherlite.connect(":memory:")
    db.execute("RETURN 1")
    run_queries(db, "expressions", EXPRESSIONS, out)
    db.close()
    run_writes(out)
    print(json.dumps(out))


if __name__ == "__main__":
    main()
