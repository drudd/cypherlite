"""Tests for the Python binding: python3 bindings/python/test_cypherlite.py"""

import math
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

    def test_nan(self):
        row = self.db.execute(
            "RETURN 0.0/0.0 AS x, [1.0, 0.0/0.0] AS xs, {v: sqrt(-1)} AS m, isNaN(0.0/0.0) AS ok")[0]
        self.assertTrue(math.isnan(row["x"]))
        self.assertEqual(row["xs"][0], 1.0)
        self.assertTrue(math.isnan(row["xs"][1]))
        self.assertTrue(math.isnan(row["m"]["v"]))
        self.assertIs(row["ok"], True)
        self.db.execute("CREATE (:Metric {v: 0.0/0.0})")
        saved = self.db.execute("MATCH (m:Metric) RETURN m.v AS v, isNaN(m.v) AS ok")[0]
        self.assertTrue(math.isnan(saved["v"]))
        self.assertIs(saved["ok"], True)

    def test_temporals_and_floats_in_properties(self):
        # A stored temporal keeps its type and a float keeps every digit.
        self.db.execute("CREATE (:E {d: date('2026-12-04'), f: 0.1 + 0.2, l: [date('2026-12-05')]})")
        row = self.db.execute(
            "MATCH (e:E) RETURN e.d = date('2026-12-04') AS same, e.f AS f, e.l AS l, e AS e")[0]
        self.assertIs(row["same"], True)
        self.assertEqual(row["f"], 0.1 + 0.2)
        self.assertEqual(row["l"], ["2026-12-05"])
        self.assertEqual(row["e"]["_props"]["d"], "2026-12-04")
        # Plain SQL sees the stored JSON, whose temporal tags decode to text.
        props = self.db.execute("SELECT properties FROM cypher_nodes")[0][0]
        self.assertEqual(props["d"], "2026-12-04")
        self.assertEqual(props["l"], ["2026-12-05"])
        self.assertEqual(props["f"], 0.1 + 0.2)

    def test_string_parameter_equality(self):
        # A string parameter equals only a string, not a boolean or NaN.
        self.db.execute("CREATE (:V {v: 'true'}), (:V {v: true}), (:V {v: 'NaN'}),"
                        " (:V {v: 0.0/0.0}), (:V {v: 2}), (:V {v: 2.0})")
        for p, eq, ne in (("true", 1, 5), ("NaN", 1, 5), (2, 2, 4)):
            got = self.db.execute("MATCH (n:V) WHERE n.v = $p RETURN count(*)", {"p": p})[0][0]
            self.assertEqual(got, eq, p)
            got = self.db.execute("MATCH (n:V) WHERE n.v <> $p RETURN count(*)", {"p": p})[0][0]
            self.assertEqual(got, ne, p)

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


class LoadCsvTest(unittest.TestCase):
    """LOAD CSV reads files only from a directory the application names."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = os.path.join(self.tmp.name, "import")
        os.mkdir(self.dir)
        with open(os.path.join(self.dir, "people.csv"), "w", newline="") as f:
            f.write("name,age\nAda,36\n")
        self.secret = os.path.join(self.tmp.name, "secret.csv")
        with open(self.secret, "w", newline="") as f:
            f.write("secret\n")
        self.saved = os.environ.pop("CYPHERLITE_IMPORT_DIR", None)
        self.db = cypherlite.connect(":memory:")

    def tearDown(self):
        self.db.close()
        if self.saved is not None:
            os.environ["CYPHERLITE_IMPORT_DIR"] = self.saved
        self.tmp.cleanup()

    def load(self, url):
        return [r[0] for r in self.db.execute("LOAD CSV FROM $url AS r RETURN r", {"url": url})]

    def assertDisabled(self):
        with self.assertRaisesRegex(cypherlite.Error, "^ExternalResourceFailed: LOAD CSV is disabled"):
            self.load("file:///people.csv")

    def test_set_import_dir(self):
        self.assertDisabled()
        self.db.set_import_dir(self.dir)
        rows = self.db.execute("LOAD CSV WITH HEADERS FROM 'file:///people.csv' AS r RETURN r")
        self.assertEqual(rows[0]["r"], {"name": "Ada", "age": "36"})
        self.db.set_import_dir(None)
        self.assertDisabled()
        with self.assertRaisesRegex(cypherlite.Error, "not a directory"):
            self.db.set_import_dir(self.secret)

    def test_bad_directory_fails_closed(self):
        self.db.set_import_dir(self.dir)
        self.assertEqual(len(self.load("file:///people.csv")), 2)
        with self.assertRaisesRegex(cypherlite.Error, "not a directory"):
            self.db.set_import_dir(os.path.join(self.tmp.name, "missing"))
        self.assertDisabled()

    def test_closed_connection(self):
        db = cypherlite.connect(":memory:")
        db.close()
        with self.assertRaisesRegex(cypherlite.Error, "connection is closed"):
            db.set_import_dir(self.dir)
        # The C function refuses a NULL connection rather than crash.
        self.assertNotEqual(cypherlite._library().cypherlite_set_import_dir(None, None), 0)

    def test_environment_variable_is_ignored(self):
        # CYPHERLITE_IMPORT_DIR is for the cypherlite shell only: a program
        # using the library is not affected by its environment.
        os.environ["CYPHERLITE_IMPORT_DIR"] = self.dir
        with cypherlite.connect(":memory:") as db:
            with self.assertRaisesRegex(cypherlite.Error, "disabled"):
                db.execute("LOAD CSV FROM 'file:///people.csv' AS r RETURN r")

    def test_no_query_can_enable_it(self):
        # SQL injected into query text, as by an application that pastes
        # untrusted input into a query and runs every statement in it.
        user = ("x'}) RETURN n; SELECT cypher_import_dir('/'); "
                "LOAD CSV FROM 'file://" + self.secret + "' AS r RETURN r //")
        with self.assertRaisesRegex(cypherlite.Error, "no such function: cypher_import_dir"):
            self.db.execute("MATCH (n {name: '" + user + "'}) RETURN n")
        # Cypher, directly or through the internal cypher_exec() with the
        # token that EXPLAIN shows.
        with self.assertRaisesRegex(cypherlite.Error, "Unknown function"):
            self.db.execute("RETURN cypher_import_dir('/') AS d")
        plan = self.db.execute("EXPLAIN CREATE (n)")
        tokens = [r["p4"] for r in plan if r["opcode"] == "String8" and len(str(r["p4"])) == 32]
        self.assertTrue(tokens, "EXPLAIN shows no cypher_exec token; update this test")
        for tok in tokens:
            with self.assertRaises(cypherlite.Error):
                self.db.execute("RETURN cypher_exec('" + tok + "', \"SELECT cypher_import_dir('/')\") AS r")
        self.assertDisabled()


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
