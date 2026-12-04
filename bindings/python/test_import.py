"""Tests for cypherlite/tool/cypher-import.py: python3 bindings/python/test_import.py"""

import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cypherlite  # noqa: E402

spec = importlib.util.spec_from_file_location(
    "cypher_import", os.path.join(HERE, "..", "..", "cypherlite", "tool", "cypher-import.py"))
cypher_import = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cypher_import)


class ImportTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.db = os.path.join(self.dir, "g.db")

    def write(self, name, text):
        path = os.path.join(self.dir, name)
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)
        return path

    def run_import(self, *argv):
        with redirect_stdout(io.StringIO()) as out:
            cypher_import.main([self.db] + list(argv))
        return out.getvalue()

    def test_nodes_and_relationships(self):
        people = self.write("people.csv",
                            "id,name,age,member\n1,Ada,36,true\n2,Ben,,false\n3,\"Cleo, Jr\",25,true\n")
        knows = self.write("knows.jsonl",
                           json.dumps({"start": 1, "end": 2, "since": 2020}) + "\n"
                           + json.dumps({"start": 2, "end": 3, "since": 2021}) + "\n")
        self.assertIn("3 nodes", self.run_import("nodes", people, "--label", "Person", "--batch", "2"))
        self.assertIn("2 relationships", self.run_import(
            "relationships", knows, "--type", "KNOWS", "--from", "Person:id", "--to", "Person:id"))
        db = cypherlite.connect(self.db)
        rows = db.execute("MATCH (a:Person)-[k:KNOWS]->(b:Person) "
                          "RETURN a.name AS a, k.since AS s, b.name AS b ORDER BY s")
        self.assertEqual([tuple(r) for r in rows], [("Ada", 2020, "Ben"), ("Ben", 2021, "Cleo, Jr")])
        ben = db.execute("MATCH (p:Person {id: 2}) RETURN p.age AS age, p.member AS m")[0]
        self.assertIsNone(ben["age"])
        self.assertIs(ben["m"], False)
        db.close()

    def test_json_array(self):
        path = self.write("items.json", json.dumps([{"sku": "a", "tags": ["x", "y"]}, {"sku": "b"}]))
        self.run_import("nodes", path, "--label", "Item")
        db = cypherlite.connect(self.db)
        rows = db.execute("MATCH (i:Item) RETURN i.sku AS sku, i.tags AS tags ORDER BY sku")
        self.assertEqual([tuple(r) for r in rows], [("a", ["x", "y"]), ("b", None)])
        db.close()


if __name__ == "__main__":
    unittest.main()
