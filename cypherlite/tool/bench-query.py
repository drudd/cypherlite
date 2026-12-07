"""Time list reads and comparisons, projections, per-row expressions, paths,
collected deletes, batched relationship merges and the first graph write.

Run with Python 3. Set CYPHERLITE_LIB to select a different shared library.
"""

import json
import sys
from math import comb
from pathlib import Path
from statistics import median
from time import perf_counter_ns

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "bindings" / "python"))
import cypherlite


def sample(db, query, params, expected):
    start = perf_counter_ns()
    rows = db.execute(query, params)
    elapsed = (perf_counter_ns() - start) / 1_000_000
    if len(rows) != 1 or rows[0][0] != expected:
        raise RuntimeError(f"Unexpected result for {query}: {rows!r}")
    return elapsed


def benchmark_paths(db):
    # Every grid route moves east or south. An express edge replaces the
    # longer routes to the opposite corner, leaving all other ties intact.
    side = 5
    last = side * side - 1
    db.execute(f"UNWIND range(0,{last}) AS i CREATE (:Stop {{i:i}})")
    db.execute(f"""MATCH (a:Stop), (b:Stop)
                   WHERE (a.i % {side} < {side-1} AND b.i = a.i + 1)
                      OR b.i = a.i + {side} OR (a.i = 0 AND b.i = {last})
                   CREATE (a)-[:ROUTE]->(b)""")
    total = sum(comb(x + y, x) for x in range(side) for y in range(side))
    hops = 1 + sum((x + y) * comb(x + y, x) for x in range(side) for y in range(side))
    query = (f"MATCH p=(:Stop {{i:0}})-[:ROUTE*1..{2 * side - 2}]->(:Stop) "
             "RETURN sum(length(p))")
    samples = [sample(db, query, None, hops) for _ in range(10)]
    print(f"Path lengths on {side}x{side} grid: {median(samples[1:]):.3f} ms", flush=True)
    for fn, expected in (("shortestPath", last),
                         ("allShortestPaths", total - comb(2 * side - 2, side - 1))):
        query = (f"MATCH p={fn}((:Stop {{i:0}})-[:ROUTE*1..{2 * side - 2}]->(:Stop)) "
                 "RETURN count(*)")
        samples = [sample(db, query, None, expected) for _ in range(10)]
        print(f"{fn} on {side}x{side} grid: {median(samples[1:]):.3f} ms", flush=True)

    # Three triangles meet at a hub. Each of six neighbors is one hop away,
    # and each triangle gives two shortest positive-length cycles to the hub.
    db.execute("CREATE (:Hub)")
    for _ in range(3):
        db.execute("MATCH (h:Hub) CREATE (h)-[:LINK]->()-[:LINK]->()-[:LINK]->(h)")
    query = "MATCH p=allShortestPaths((:Hub)-[:LINK*]-()) RETURN count(*)"
    samples = [sample(db, query, None, 12) for _ in range(10)]
    print(f"allShortestPaths on three cycles: {median(samples[1:]):.3f} ms", flush=True)


def benchmark_comparisons(db):
    # Each pair contains two 2,048-element lists. The first differing
    # element determines how much of each list the comparator needs to read.
    db.execute("""UNWIND range(1,32) AS i CREATE (:Pair {
                  xs:range(i,i+2047), early:range(i+1,i+2048),
                  late:range(i,i+2046)+[i+2048]})""")
    for label, predicate in (
        ("Equality, first element differs", "p.xs <> p.early"),
        ("Ordering, first element differs", "p.xs < p.early"),
        ("Equality, last element differs", "p.xs <> p.late"),
    ):
        query = f"MATCH (p:Pair) WHERE {predicate} RETURN count(*)"
        samples = [sample(db, query, None, 32) for _ in range(10)]
        print(f"{label} (32 pairs): {median(samples[1:]):.3f} ms", flush=True)


def benchmark_collected_delete():
    # The collected list is not used after UNWIND. Each sample gets a fresh
    # database, and creating its nodes is not timed.
    count = 2000
    query = ("MATCH (y:Item) WITH collect(y) AS ys UNWIND ys AS y "
             "DETACH DELETE y RETURN count(*)")
    samples = []
    for _ in range(10):
        with cypherlite.connect(":memory:") as db:
            db.execute(f"UNWIND range(1,{count}) AS i CREATE (:Item {{i:i}})")
            samples.append(sample(db, query, None, count))
    print(f"Delete {count:,} nodes through a collected list: "
          f"{median(samples[1:]):.3f} ms", flush=True)


def benchmark_relationship_merge():
    for n in (500, 2000):
        times = []
        for _ in range(5):
            with cypherlite.connect(":memory:") as db:
                db.execute("CREATE (:A), (:B)")
                times.append(sample(db, """
                    MATCH (a:A), (b:B) UNWIND range(1, $n) AS i
                    MERGE (a)-[r:R {k:i}]->(b) RETURN count(r)
                """, {"n": n}, n))
                rows = db.execute("MATCH ()-[r:R]->() RETURN count(r), sum(r.k)")
                if tuple(rows[0]) != (n, n * (n + 1) // 2):
                    raise RuntimeError(f"Unexpected stored relationships: {rows!r}")
        print(f"MERGE {n:,} distinct relationships: {median(times[1:]):.3f} ms", flush=True)


def main():
    # Encode once so changes in Python's JSON encoder do not affect the timing.
    params = {"items": json.dumps(list(range(10_000)), separators=(",", ":"))}
    with cypherlite.connect(":memory:") as db:
        for label, expr, expected in (
            ("200 indexed reads", "xs[i % 5]", 400),
            ("200 three-element slices", "size(xs[i % 5..i % 5 + 3])", 600),
        ):
            query = f"WITH $items AS xs UNWIND range(0,199) AS i RETURN sum({expr})"
            samples = [sample(db, query, params, expected) for _ in range(10)]
            print(f"{label}: {median(samples[1:]):.3f} ms", flush=True)

        for label, query, expected in (
            ("Sum of 100,000 range elements", "UNWIND range(1,100000) AS i RETURN sum(i)", 5_000_050_000),
            ("First of 100,000 range elements", "UNWIND range(1,100000) AS i RETURN i LIMIT 1", 1),
        ):
            samples = [sample(db, query, None, expected) for _ in range(10)]
            print(f"{label}: {median(samples[1:]):.3f} ms", flush=True)

        query = "UNWIND range(1,10000) AS i WITH DISTINCT i RETURN sum(i)"
        samples = [sample(db, query, None, 50_005_000) for _ in range(10)]
        print(f"10,000 distinct integers through WITH: {median(samples[1:]):.3f} ms", flush=True)

        # Expressions evaluated on every row.
        for label, query, expected in (
            ("any() over 100,000 three-element lists",
             "UNWIND range(1,100000) AS i WITH [i, i+1, i+2] AS l "
             "WHERE any(x IN l WHERE x % 5 = 0) RETURN count(*)", 60_000),
            ("any() over range(1, 100000)",
             "RETURN any(x IN range(1, 100000) WHERE x % 99991 = 0)", True),
            ("any() over a literal list on 100,000 rows",
             "UNWIND range(1,100000) AS i WITH i "
             "WHERE any(x IN [3, 5, 7] WHERE i % x = 0) RETURN count(*)", 54_286),
            ("Integer arithmetic on 300,000 rows",
             "UNWIND range(1,300000) AS i RETURN sum(i * 2 - i % 7 + i / 3)", 104_999_350_002),
            ("=~ on 200,000 strings",
             "UNWIND range(1,200000) AS i WITH toString(i) AS s "
             "WHERE s =~ '1.*9' RETURN count(*)", 11_111),
            ("collect() of 200,000 strings",
             "UNWIND range(1,200000) AS i RETURN size(collect(toString(i)))", 200_000),
            ("Map projection of 100,000 maps",
             "UNWIND range(1,100000) AS i WITH {a: i, b: 2} AS m "
             "RETURN count(m {.*, c: 1})", 100_000),
            ("200,000 three-element list literals",
             "UNWIND range(1,200000) AS i RETURN count([i, i * 0.5, 'x'])", 200_000),
        ):
            samples = [sample(db, query, None, expected) for _ in range(6)]
            print(f"{label}: {median(samples[1:]):.3f} ms", flush=True)
        benchmark_comparisons(db)
        benchmark_paths(db)
    benchmark_collected_delete()
    benchmark_relationship_merge()

    samples = []
    for _ in range(55):
        with cypherlite.connect(":memory:") as db:
            db.execute("RETURN 1")
            samples.append(sample(db, "CREATE (n:Item) RETURN id(n)", None, 1))
    print(f"First CREATE: {median(samples[5:]):.3f} ms")


if __name__ == "__main__":
    main()
