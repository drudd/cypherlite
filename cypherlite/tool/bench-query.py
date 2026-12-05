"""Time list reads and the first graph write using a local Cypherlite build.

Run with Python 3. Set CYPHERLITE_LIB to select a different shared library.
"""

import json
import sys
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

    samples = []
    for _ in range(55):
        with cypherlite.connect(":memory:") as db:
            db.execute("RETURN 1")
            samples.append(sample(db, "CREATE (n:Item) RETURN id(n)", None, 1))
    print(f"First CREATE: {median(samples[5:]):.3f} ms")


if __name__ == "__main__":
    main()
