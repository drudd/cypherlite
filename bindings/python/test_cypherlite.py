"""Tests for the Python binding: python3 bindings/python/test_cypherlite.py"""

import os
import sys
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


if __name__ == "__main__":
    unittest.main()
