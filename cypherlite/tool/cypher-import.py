#!/usr/bin/env python3
"""
Bulk-load nodes and relationships into a Cypherlite database.

  python3 cypherlite/tool/cypher-import.py DB nodes FILE --label Person [--label ...]
  python3 cypherlite/tool/cypher-import.py DB relationships FILE --type KNOWS \\
          --from Person:id --to Person:id [--start start] [--end end]

FILE is CSV (with a header row), JSON (an array of objects) or JSON lines
(.jsonl / .ndjson, one object per line). Each row becomes one node, with the
row's columns as its properties; for relationships, the --start and --end
columns (default "start" and "end") hold the key values of the two nodes,
found by label and key property (--from LABEL:KEY, --to LABEL:KEY), and the
other columns become the relationship's properties.

In CSV, numbers become numbers and true/false booleans (--strings keeps
everything as text), and empty cells are left out.

The rows are sent in batches of --batch (default 1000) as the parameter
$rows of a single Cypher statement, e.g.

  UNWIND $rows AS row CREATE (n:Person) SET n = row

inside one transaction, so a failed load changes nothing. Relationship
loads first create an index on each key, unless --no-index.

Uses the Python binding in bindings/python (set CYPHERLITE_LIB if the
library is not in build/cypherlite/).
"""

import argparse
import csv
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "bindings", "python"))
import cypherlite  # noqa: E402

NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def name(text, what):
    if not NAME.match(text):
        sys.exit("cypher-import: invalid %s: %r" % (what, text))
    return text


def convert(cell, keep_strings):
    if keep_strings:
        return cell
    if cell in ("true", "false"):
        return cell == "true"
    try:
        return int(cell)
    except ValueError:
        pass
    try:
        return float(cell)
    except ValueError:
        return cell


def read_rows(path, keep_strings):
    lower = path.lower()
    with open(path, encoding="utf-8", newline="") as f:
        if lower.endswith(".csv"):
            for record in csv.DictReader(f):
                yield {k: convert(v, keep_strings) for k, v in record.items()
                       if k is not None and v != ""}
        elif lower.endswith((".jsonl", ".ndjson")):
            for line in f:
                if line.strip():
                    yield json.loads(line)
        elif lower.endswith(".json"):
            data = json.load(f)
            if not isinstance(data, list):
                sys.exit("cypher-import: a .json file must hold an array of objects")
            yield from data
        else:
            sys.exit("cypher-import: FILE must end in .csv, .json, .jsonl or .ndjson")


def batches(rows, size):
    batch = []
    for row in rows:
        batch.append(row)
        if len(batch) >= size:
            yield batch
            batch = []
    if batch:
        yield batch


def main(argv=None):
    ap = argparse.ArgumentParser(description="Bulk-load a Cypherlite graph.")
    ap.add_argument("db")
    ap.add_argument("kind", choices=["nodes", "relationships"])
    ap.add_argument("file")
    ap.add_argument("--label", action="append", default=[], help="node label (repeatable)")
    ap.add_argument("--type", help="relationship type")
    ap.add_argument("--from", dest="src", help="LABEL:KEY of the start nodes")
    ap.add_argument("--to", dest="dst", help="LABEL:KEY of the end nodes")
    ap.add_argument("--start", default="start", help="column with the start key")
    ap.add_argument("--end", default="end", help="column with the end key")
    ap.add_argument("--batch", type=int, default=1000)
    ap.add_argument("--strings", action="store_true", help="keep CSV values as strings")
    ap.add_argument("--no-index", action="store_true")
    args = ap.parse_args(argv)

    db = cypherlite.connect(args.db)
    rows = read_rows(args.file, args.strings)
    if args.kind == "nodes":
        labels = "".join(":" + name(l, "label") for l in args.label)
        query = "UNWIND $rows AS row CREATE (n%s) SET n = row" % labels
        prepare = lambda batch: batch  # noqa: E731
    else:
        if not (args.type and args.src and args.dst):
            sys.exit("cypher-import: relationships need --type, --from and --to")
        (fl, fk), (tl, tk) = args.src.split(":", 1), args.dst.split(":", 1)
        for x, what in ((fl, "label"), (fk, "key"), (tl, "label"), (tk, "key"),
                        (args.type, "type")):
            name(x, what)
        if not args.no_index:
            db.execute("CREATE INDEX IF NOT EXISTS FOR (n:%s) ON (n.%s)" % (fl, fk))
            db.execute("CREATE INDEX IF NOT EXISTS FOR (n:%s) ON (n.%s)" % (tl, tk))
        query = ("UNWIND $rows AS row MATCH (a:%s {%s: row.s}) MATCH (b:%s {%s: row.e}) "
                 "CREATE (a)-[r:%s]->(b) SET r = row.p" % (fl, fk, tl, tk, args.type))

        def prepare(batch):
            out = []
            for row in batch:
                row = dict(row)
                s, e = row.pop(args.start, None), row.pop(args.end, None)
                out.append({"s": s, "e": e, "p": row})
            return out

    total = 0
    db.execute("BEGIN")
    try:
        for batch in batches(rows, args.batch):
            db.execute(query, {"rows": prepare(batch)})
            total += len(batch)
        db.execute("COMMIT")
    except Exception:
        db.execute("ROLLBACK")
        raise
    finally:
        db.close()
    print("cypher-import: %d %s from %s" % (total, args.kind, args.file))
    return 0


if __name__ == "__main__":
    sys.exit(main())
