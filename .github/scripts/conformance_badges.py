"""Refresh the README from the two passed/total counts emitted by the CI test run."""

import argparse
import re
from pathlib import Path
from urllib.parse import quote


BEGIN = "<!-- BEGIN CI conformance -->"
END = "<!-- END CI conformance -->"
REFERENCE = "https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf"
M23 = "https://github.com/opencypher/openCypher/tree/1.0.0-M23/tck"


def format_score(score):
    if not re.fullmatch(r"[0-9]+/[0-9]+", score):
        raise ValueError(f"Expected passed/total, got {score!r}")
    passed, total = map(int, score.split("/"))
    if total == 0 or passed > total:
        raise ValueError(f"Invalid test counts: {score}")
    rounded = f"{100 * passed / total:.1f}"
    if rounded == "100.0" and passed < total:
        percent = ">99.9%"
    elif rounded == "0.0" and passed > 0:
        percent = "<0.1%"
    else:
        percent = rounded.removesuffix(".0") + "%"
    return percent, f"{passed:,}/{total:,}"


def badge(label, percent, link):
    color = "brightgreen" if percent == "100%" else "blue"
    image = f"https://img.shields.io/badge/{quote(label)}-{quote(percent)}-{color}"
    return f"[![{label} passing ({percent})]({image})]({link})"


def update_readme(text, examples, compatibility):
    if text.count(BEGIN) != 1 or text.count(END) != 1 or text.index(END) < text.index(BEGIN):
        raise ValueError("README must contain one ordered pair of CI conformance markers")
    before, marked = text.split(BEGIN)
    _, after = marked.split(END)
    examples_pct, examples_count = format_score(examples)
    tck_pct, tck_count = format_score(compatibility)
    block = [
        BEGIN,
        badge("openCypher 9 reference examples", examples_pct, REFERENCE),
        badge("openCypher 9 compatibility", tck_pct, M23),
        "",
        f"> **Cypherlite passes {examples_pct} of openCypher 9 reference-example tests "
        f"and {tck_pct} of the official openCypher 9 compatibility scenarios.**",
        ">",
        f"> [{examples_count} reference examples]({REFERENCE}) · "
        f"[{tck_count} compatibility scenarios (M23)]({M23}) · [All test suites](#tests)",
        "",
        END,
    ]
    return before + "\n".join(block) + after


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("examples", help="reference-example tests passed/total")
    parser.add_argument("compatibility", help="official M23 scenarios passed/total")
    args = parser.parse_args()
    path = Path("README.md")
    original = path.read_text(encoding="utf-8")
    updated = update_readme(original, args.examples, args.compatibility)
    if updated != original:
        path.write_text(updated, encoding="utf-8")
