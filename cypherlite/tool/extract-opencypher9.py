#!/usr/bin/env python3
"""
Extract every example query from the openCypher 9 language reference into
cypherlite/test/opencypher9/examples.json.

    python3 cypherlite/tool/extract-opencypher9.py openCypher9.pdf OUTPUT.json

Source: https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf
(Apache License 2.0). Requires pdftotext (poppler) on PATH.

This is a one-time maintainer tool that produces a rough first draft. The
reference's two-column tables, wrapped cells and figures do not survive text
extraction reliably, so the committed examples.json and graphs.json were
transcribed and checked by hand against the PDF (page images included), in
the format described in cypherlite/test/opencypher9/README.md. The draft
written here uses a flatter layout (columns, rows, nrows and stats at the top
level of each example) and needs that review before use.
"""
import json
import re
import subprocess
import sys

CHAPTERS = [
    "Introduction", "Property Graph Model", "Patterns", "Types, lists and maps",
    "Comparability, equality, orderability and equivalence",
    "Expressions, variables and parameters", "Operators",
    "MATCH", "OPTIONAL MATCH", "MANDATORY MATCH", "RETURN", "WITH", "UNWIND",
    "WHERE", "ORDER BY", "SKIP", "LIMIT", "CREATE", "DELETE", "SET", "REMOVE",
    "MERGE", "CALL[...YIELD]", "UNION",
    "State visibility and behaviour between clauses",
    "Predicate functions", "Scalar functions", "Aggregating functions",
    "List functions", "Mathematical functions - numeric",
    "Mathematical functions - logarithmic",
    "Mathematical functions - trigonometric", "String functions",
    "Temporal functions - instant types", "Temporal functions - duration",
    "Spatial functions", "User-defined functions",
    # Sub-chapters of "Expressions, variables and parameters" / "Types":
    "Expressions", "CASE expressions", "Variables", "Parameters",
    "Lists", "Maps", "Working with null",
]
STAT_RE = re.compile(r"^(Nodes created|Nodes deleted|Relationships created|"
                     r"Relationships deleted|Properties set|Labels added|"
                     r"Labels removed): (\d+)$")
ROWS_RE = re.compile(r"^(\d+) rows?$")


def slug(s):
    s = s.lower().replace("[...yield]", "").replace("mathematical functions - ", "math-")
    s = s.replace("temporal functions - ", "temporal-")
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-")


def load_lines(pdf):
    text = subprocess.run(["pdftotext", "-layout", pdf, "-"], check=True,
                          capture_output=True).stdout.decode("utf-8", "replace")
    pages = text.split("\f")
    out = []  # (page_number, line)
    for pno, page in enumerate(pages, start=1):
        for line in page.split("\n"):
            line = line.rstrip().replace(" ", "")
            # drop page-number lines and lone bullet/continuation glyphs
            if re.fullmatch(r"\s*\d{1,3}\s*", line) or re.fullmatch(r"\s*[�•]\s*", line):
                continue
            out.append((pno, line))
    return out


def split_cells(line):
    return [c for c in re.split(r"\s{2,}", line.strip()) if c != ""]


def parse_table(lines, i):
    """'Table N. Result' style. lines[i] is the 'Table N. Result' line."""
    i += 1
    while i < len(lines) and lines[i][1].strip() == "":
        i += 1
    header_line = lines[i][1]
    columns = split_cells(header_line)
    i += 1
    rows, nrows, stats = [], None, {}
    while i < len(lines):
        s = lines[i][1].strip()
        m = ROWS_RE.match(s)
        if m:
            nrows = int(m.group(1))
            i += 1
            break
        if s == "(empty result)":
            nrows = 0
            i += 1
            break
        if s == "" or s == header_line.strip():
            i += 1
            continue
        if s.startswith("Query") or s.startswith("Table "):
            break
        cells = split_cells(lines[i][1])
        rows.append(cells)
        i += 1
    while i < len(lines):
        m = STAT_RE.match(lines[i][1].strip())
        if m:
            stats[m.group(1)] = int(m.group(2))
            i += 1
        elif lines[i][1].strip() == "":
            i += 1
        else:
            break
    return columns, rows, nrows, stats, i


def parse_box(lines, i):
    """ASCII '+----+' style result after a 'Result' line."""
    columns, rows, nrows, stats = [], [], None, {}
    seen_header = False
    nodata = False
    while i < len(lines):
        s = lines[i][1].strip()
        if s.startswith("+-"):
            i += 1
            continue
        if s.startswith("|"):
            cells = [c.strip() for c in s.strip("|").split("|")]
            if cells == ["No data returned."]:
                nodata = True
            elif not seen_header:
                columns, seen_header = cells, True
            else:
                rows.append(cells)
            i += 1
            continue
        m = ROWS_RE.match(s)
        if m:
            nrows = int(m.group(1))
            i += 1
            continue
        m = STAT_RE.match(s)
        if m:
            stats[m.group(1)] = int(m.group(2))
            i += 1
            continue
        if s == "":
            i += 1
            continue
        break
    if nodata:
        columns, rows, nrows = [], [], 0
    return columns, rows, nrows, stats, i


def main():
    pdf, outfile = sys.argv[1], sys.argv[2]
    lines = load_lines(pdf)
    # Skip the table of contents: start at the first 'Introduction' heading
    # that is followed by body text.
    start = next(i for i, (_, l) in enumerate(lines)
                 if l.strip() == "Introduction" and i > 100)
    chapter, graph = "Introduction", ""
    examples, counts = [], {}
    i = start
    while i < len(lines):
        pno, line = lines[i]
        s = line.strip()
        if line == s and s in CHAPTERS:
            if s != chapter:
                chapter, graph = s, ""
        m = re.match(r"^Figure (\d+)\. Graph$", s)
        if m:
            graph = "fig%s" % m.group(1)
        if s != "Query" or line != s:
            i += 1
            continue

        # --- title: first line of the paragraph above 'Query'
        j = i - 1
        while j > 0 and lines[j][1].strip() == "":
            j -= 1
        k = j
        while k > 0 and lines[k - 1][1].strip() != "":
            k -= 1
        title = lines[k][1].strip()
        if len(title) > 70:
            title = title[:67] + "..."

        # --- query text: indented block
        i += 1
        while i < len(lines) and lines[i][1].strip() == "":
            i += 1
        qlines = []
        while i < len(lines):
            l = lines[i][1]
            if l.startswith("   ") and l.strip():
                qlines.append(l)
                i += 1
            elif l.strip() == "" and i + 1 < len(lines) and lines[i + 1][1].startswith("   ") \
                    and not lines[i + 1][1].strip().startswith(("+", "|")):
                i += 1
            else:
                break
        indent = min(len(l) - len(l.lstrip()) for l in qlines) if qlines else 0
        query = "\n".join(l[indent:] for l in qlines).strip()

        # --- parameters, result
        params, columns, rows, nrows, stats, error = {}, [], [], None, {}, False
        while i < len(lines):
            s = lines[i][1].strip()
            if s == "Query" and lines[i][1] == s:
                break
            if s == "Parameters":
                i += 1
                buf = []
                while i < len(lines) and (lines[i][1].strip() == "" or lines[i][1].startswith(" ")):
                    buf.append(lines[i][1])
                    i += 1
                try:
                    params = json.loads("\n".join(buf))
                except ValueError:
                    params = {"_unparsed": "\n".join(b.strip() for b in buf if b.strip())}
                continue
            if re.match(r"^Table \d+\. Result$", s):
                columns, rows, nrows, stats, i = parse_table(lines, i)
                break
            if s == "Result":
                columns, rows, nrows, stats, i = parse_box(lines, i + 1)
                break
            if s.startswith("Error message") or "will fail" in s or "Neo.ClientError" in s:
                error = True
            i += 1

        base = slug(chapter)
        counts[base] = counts.get(base, 0) + 1
        examples.append({
            "id": "%s-%02d" % (base, counts[base]),
            "chapter": chapter,
            "title": title,
            "page": pno,
            "graph": graph,
            "query": query,
            "params": params,
            "columns": columns,
            "rows": rows,
            "nrows": nrows,
            "stats": stats,
            "error": error,
        })

    with open(outfile, "w", encoding="utf-8", newline="\n") as f:
        json.dump({
            "source": "openCypher 9 Cypher Query Language Reference "
                      "(https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf), "
                      "Apache License 2.0",
            "examples": examples,
        }, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("extracted %d examples" % len(examples))


if __name__ == "__main__":
    main()
