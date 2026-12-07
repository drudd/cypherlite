"""Time indexed lookups, relationship scans, counts and shortest paths on a
graph of 10,000 nodes and 53,606 relationships, then three relationship
writes.

Run with Python 3. Set CYPHERLITE_LIB to select a different shared library.
Pass --unbounded to add a shortestPath() without a length bound, which
Cypherlite 0.4.0 did not answer in 20 minutes.
"""

import sys
from pathlib import Path
from statistics import median
from time import perf_counter_ns

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "bindings" / "python"))
import cypherlite


def build(db):
    # Node ids are 1 to 10,000: 9,000 :Doc nodes, then 1,000 :Topic nodes.
    db.execute("UNWIND range(1, 9000) AS i "
               "CREATE (:Doc {externalId: 'doc-' + toString(i), num: i})")
    db.execute("UNWIND range(1, 1000) AS i CREATE (:Topic {name: 'topic-' + toString(i)})")
    db.execute("CREATE INDEX doc_ext FOR (d:Doc) ON (d.externalId)")
    # 500 :CITES relationships, a chain from doc-1 to doc-501.
    db.execute("""UNWIND range(1, 500) AS i
                  MATCH (a:Doc {externalId: 'doc-' + toString(i)}),
                        (b:Doc {externalId: 'doc-' + toString(i + 1)})
                  CREATE (a)-[:CITES {ts: i}]->(b)""")
    # 2,000 :RECENT relationships out of doc-1, with ts from 1 to 2,000.
    db.execute("""UNWIND range(1, 2000) AS i
                  MATCH (a:Doc {externalId: 'doc-1'}),
                        (b:Doc {externalId: 'doc-' + toString(i + 1)})
                  CREATE (a)-[:RECENT {ts: i}]->(b)""")
    # 47,500 :LINKS relationships among nodes 1 to 2,000.
    db.execute("""WITH RECURSIVE seq(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM seq WHERE i < 47500)
                  INSERT INTO cypher_edges(src, dst, type, properties)
                  SELECT (i - 1) % 2000 + 1,
                         ((i - 1) % 2000 + 1 + (i / 2000) * 13 + 1) % 2000 + 1,
                         'LINKS', '{"w":' || (i % 100) || '}'
                  FROM seq""")
    # 3,606 :GRID relationships, six out of each of nodes 3,001 to 3,601.
    db.execute("""WITH RECURSIVE seq(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM seq WHERE i < 600)
                  INSERT INTO cypher_edges(src, dst, type, properties)
                  SELECT 3001 + i, 3001 + (i + d) % 600, 'GRID', '{}'
                  FROM seq, (SELECT 1 AS d UNION ALL SELECT 7 UNION ALL SELECT 19
                             UNION ALL SELECT 41 UNION ALL SELECT 97 UNION ALL SELECT 151)""")
    db.execute("ANALYZE")


QUERIES = [
    ("Look up one of 9,000 nodes by an indexed property",
     "MATCH (d:Doc {externalId: 'doc-4500'}) RETURN d.num", None, [(4500,)]),
    ("MATCH three ids through UNWIND",
     "UNWIND $ids AS x MATCH (d:Doc {externalId: x}) RETURN d.num ORDER BY d.num",
     {"ids": ["doc-10", "doc-4500", "doc-8999"]}, [(10,), (4500,), (8999,)]),
    ("MERGE three ids through UNWIND",
     "UNWIND $ids AS x MERGE (d:Doc {externalId: x}) RETURN count(d)",
     {"ids": ["doc-10", "doc-4500", "doc-8999"]}, [(3,)]),
    ("Count 500 of 53,606 relationships by type",
     "MATCH ()-[r:CITES]->() RETURN count(r)", None, [(500,)]),
    ("Count 9,000 nodes with a label",
     "MATCH (d:Doc) RETURN count(d)", None, [(9000,)]),
    ("Count two-hop neighbours",
     "MATCH (:Doc {externalId: 'doc-1'})-[:LINKS]->()-[:LINKS]->(c) RETURN count(c)",
     None, [(576,)]),
    ("Ten latest of 2,000 relationships of one node",
     "MATCH (:Doc {externalId: 'doc-1'})-[r:RECENT]->(b) "
     "RETURN r.ts ORDER BY r.ts DESC LIMIT 10", None, [(i,) for i in range(2000, 1990, -1)]),
    ("shortestPath() up to 6 hops",
     "MATCH p = shortestPath((:Doc {externalId: 'doc-3001'})-[:GRID*..6]->"
     "(:Doc {externalId: 'doc-3350'})) RETURN length(p)", None, [(5,)]),
    ("allShortestPaths() up to 6 hops",
     "MATCH p = allShortestPaths((:Doc {externalId: 'doc-3001'})-[:GRID*..6]->"
     "(:Doc {externalId: 'doc-3350'})) RETURN count(p)", None, [(60,)]),
]

UNBOUNDED = ("shortestPath() without a bound",
             "MATCH p = shortestPath((:Doc {externalId: 'doc-3001'})-[:GRID*]->"
             "(:Doc {externalId: 'doc-3350'})) RETURN length(p)", None, [(5,)])


def sample(db, query, params, expected):
    start = perf_counter_ns()
    rows = db.execute(query, params)
    elapsed = (perf_counter_ns() - start) / 1_000_000
    if [tuple(r) for r in rows] != expected:
        raise RuntimeError(f"Unexpected result for {query}: {rows!r}")
    return elapsed


INSERT_RELS = """WITH RECURSIVE seq(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM seq WHERE i < 199999)
                 INSERT INTO cypher_edges(src, dst, type)
                 SELECT i % 1000 + 1, i * 7 % 1000 + 1, 'T' || (i % 5) FROM seq"""

# Each write starts from 1,000 nodes, and the last two from 200,000
# relationships of five types as well, in a fresh in-memory graph.
WRITES = [
    ("Insert 200,000 relationships with SQL", False, INSERT_RELS, 200_000),
    ("Delete 40,000 relationships of one type", True,
     "MATCH ()-[r:T0]->() DELETE r", 160_000),
    ("DETACH DELETE 200 nodes with 68,400 relationships", True,
     "MATCH (n:N) WHERE n.k <= 200 DETACH DELETE n", 131_600),
]


def benchmark_writes():
    for label, with_rels, query, left in WRITES:
        samples = []
        for _ in range(4):
            with cypherlite.connect(":memory:") as db:
                db.execute("UNWIND range(1, 1000) AS i CREATE (:N {k: i})")
                if with_rels:
                    db.execute(INSERT_RELS)
                start = perf_counter_ns()
                db.execute(query)
                samples.append((perf_counter_ns() - start) / 1_000_000)
                rows = db.execute("MATCH ()-[r]->() RETURN count(r)")
                if rows[0][0] != left:
                    raise RuntimeError(f"Unexpected count after {query}: {rows!r}")
        print(f"{label}: {median(samples[1:]):.3f} ms", flush=True)


def main():
    queries = QUERIES + ([UNBOUNDED] if "--unbounded" in sys.argv else [])
    with cypherlite.connect(":memory:") as db:
        build(db)
        for label, query, params, expected in queries:
            samples = [sample(db, query, params, expected) for _ in range(8)]
            print(f"{label}: {median(samples[1:]):.3f} ms", flush=True)
    benchmark_writes()


if __name__ == "__main__":
    main()
