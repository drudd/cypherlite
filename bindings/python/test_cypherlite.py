"""Tests for the Python binding: python3 bindings/python/test_cypherlite.py"""

import os
import sqlite3
import sys
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cypherlite  # noqa: E402


class CypherliteTest(unittest.TestCase):
    def setUp(self):
        self.db = cypherlite.connect(":memory:")

    def tearDown(self):
        self.db.close()

    def test_create_and_match(self):
        self.db.execute("CREATE (:Person {name: $name, age: $age})", {"name": "Ada", "age": 36})
        rows = self.db.execute("MATCH (p:Person) RETURN p.name AS name, p.age AS age")
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["name"], "Ada")
        self.assertEqual(rows[0]["age"], 36)
        self.assertEqual(rows[0].asdict(), {"name": "Ada", "age": 36})

    def test_values(self):
        row = self.db.execute(
            "RETURN true AS t, [1, 'a', null] AS l, {k: 1.5} AS m, 2 > 3 AS f, null AS n")[0]
        self.assertIs(row["t"], True)
        self.assertIs(row["f"], False)
        self.assertEqual(row["l"], [1, "a", None])
        self.assertEqual(row["m"], {"k": 1.5})
        self.assertIsNone(row["n"])

    def test_nodes(self):
        rows = self.db.execute("CREATE (n:City {name: 'Rome'}) RETURN n")
        node = rows[0][0]
        self.assertEqual(node["_labels"], ["City"])
        self.assertEqual(node["_props"], {"name": "Rome"})

    def test_list_parameter(self):
        self.db.execute("UNWIND $rows AS row CREATE (:Item {n: row.n})",
                        {"rows": [{"n": 1}, {"n": 2}, {"n": 3}]})
        rows = self.db.execute("MATCH (i:Item) RETURN sum(i.n) AS total")
        self.assertEqual(rows[0]["total"], 6)

    def test_parameterized_slices_match_python(self):
        items = ["start", True, None, {"stops": ["B", "C"]}, [1, 2]]
        bounds = [-(2**63), -6, -5, -1, 0, 1, 4, 5, 6, 2**63 - 1]
        for start in bounds:
            for stop in bounds:
                with self.subTest(start=start, stop=stop):
                    row = self.db.execute("RETURN $items[$lo..$hi]",
                                          {"items": items, "lo": start, "hi": stop})[0]
                    self.assertEqual(row[0], items[start:stop])

    def test_multiplication_at_integer_boundaries(self):
        low, high = -(2**63), 2**63 - 1
        # 3037000499 is the largest integer whose square fits in 64 bits.
        factors = [low, low + 1, -3037000500, -3037000499, -2, -1, 0, 1, 2,
                   3037000499, 3037000500, high - 1, high]
        for a in factors:
            for b in factors:
                with self.subTest(a=a, b=b):
                    product = a * b
                    if low <= product <= high:
                        value = self.db.execute("RETURN $a * $b", {"a": a, "b": b})[0][0]
                        self.assertIs(type(value), int)
                        self.assertEqual(value, product)
                    else:
                        with self.assertRaisesRegex(cypherlite.Error, "^ArithmeticError:"):
                            self.db.execute("RETURN $a * $b", {"a": a, "b": b})

    def test_failed_batch_preserves_outer_transaction(self):
        self.db.execute("CREATE CONSTRAINT parcel_code FOR (p:Parcel) REQUIRE p.code IS UNIQUE")
        self.db.execute("BEGIN")
        self.db.execute("CREATE (:Parcel {code:'kept'})")
        with self.assertRaisesRegex(cypherlite.Error, "ConstraintVerificationFailed"):
            self.db.execute("UNWIND ['partial', 'kept'] AS code CREATE (:Parcel {code:code})")
        self.assertEqual(self.db.execute("MATCH (p:Parcel) RETURN p.code"), [("kept",)])
        self.db.execute("CREATE (:Parcel {code:'retry'})")
        self.db.execute("COMMIT")
        self.assertEqual(self.db.execute("MATCH (p:Parcel) RETURN p.code ORDER BY p.code"),
                         [("kept",), ("retry",)])

    def test_sql_and_errors(self):
        self.db.execute("CREATE TABLE t(x); INSERT INTO t VALUES (1), (2)")
        self.assertEqual([r[0] for r in self.db.execute("SELECT x FROM t ORDER BY x")], [1, 2])
        with self.assertRaises(cypherlite.Error) as cm:
            self.db.execute("RETURN nosuch")
        self.assertIn("SyntaxError", str(cm.exception))

    def test_independent_connections_in_threads(self):
        def write_and_read(i):
            with cypherlite.connect(":memory:") as db:
                db.execute("CREATE (:Item {value: $v})", {"v": i})
                return db.execute("MATCH (n:Item) RETURN n.value")[0][0]

        with ThreadPoolExecutor(max_workers=6) as pool:
            self.assertEqual(list(pool.map(write_and_read, range(36))), list(range(36)))


class SharedFileTest(unittest.TestCase):
    """Check SQLite's WAL snapshot rules in both directions (https://sqlite.org/isolation.html)."""

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = os.path.join(directory.name, "transit.db")
        self.graph = cypherlite.connect(self.path)
        self.addCleanup(self.graph.close)
        self.assertEqual(self.graph.execute("PRAGMA journal_mode=WAL")[0][0], "wal")
        self.graph.execute("CREATE (:Depot {code:'A'})")
        self.sql = sqlite3.connect(self.path, isolation_level=None)
        self.addCleanup(self.sql.close)

    def test_sql_reader_keeps_snapshot_through_graph_commit(self):
        self.sql.execute("CREATE TABLE manifest(code TEXT)")
        counts = """SELECT (SELECT count(*) FROM cypher_node_labels WHERE label='Depot'),
                           (SELECT count(*) FROM cypher_edges WHERE type='LINK'),
                           (SELECT count(*) FROM manifest)"""
        self.sql.execute("BEGIN")
        self.assertEqual(self.sql.execute(counts).fetchone(), (1, 0, 0))
        self.graph.execute("BEGIN IMMEDIATE")
        self.graph.execute("MATCH (a:Depot) CREATE (a)-[:LINK]->(:Depot {code:'B'})")
        self.graph.execute("INSERT INTO manifest VALUES('B')")
        self.assertEqual(self.sql.execute(counts).fetchone(), (1, 0, 0))
        self.graph.execute("COMMIT")
        self.assertEqual(self.sql.execute(counts).fetchone(), (1, 0, 0))
        self.sql.execute("COMMIT")
        self.assertEqual(self.sql.execute(counts).fetchone(), (2, 1, 1))

    def test_readonly_graph_reader_keeps_snapshot_through_sql_commit(self):
        depots = "MATCH (n:Depot) RETURN n.code"
        hubs = "MATCH (n:Hub) RETURN n.code"
        with cypherlite.connect(self.path, readonly=True) as reader:
            reader.execute("BEGIN")
            self.assertEqual(reader.execute(depots), [("A",)])
            self.sql.execute("BEGIN IMMEDIATE")
            self.sql.execute("UPDATE cypher_nodes SET labels=?, properties=?",
                             ('["Hub"]', '{"code":"B"}'))
            self.sql.execute("COMMIT")
            self.assertEqual(reader.execute(depots), [("A",)])
            self.assertEqual(reader.execute(hubs), [])
            reader.execute("COMMIT")
            self.assertEqual(reader.execute(depots), [])
            self.assertEqual(reader.execute(hubs), [("B",)])


if __name__ == "__main__":
    unittest.main()
