# openCypher 9 example suite

Every example query from the *Cypher Query Language Reference, Version 9*
(https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf), run
against Cypherlite and checked against the result printed in the reference.

The reference is published by the openCypher project under the Apache License
2.0; see [NOTICE](NOTICE). The queries and expected results below are copied
from it, and the example graphs are transcribed from its figures.

This suite measures how much of openCypher 9 Cypherlite supports; all 245
examples pass. It is ratcheted: a run in which fewer pass than
`cypherlite/test/baseline.txt` records fails.

Where the reference contradicts itself, the expectation follows the
language rules it describes, and the example's `notes` say so: two column
headers printed differently from the query text (`unwind-02`,
`string-functions-10`), and `mandatory-match-02`, which the reference shows
without data, so on the empty graph it runs on it must fail.

## Files

| File | Contents |
|------|----------|
| `examples.json` | One entry per example query, in reference order. |
| `graphs.json` | The example graphs (the reference's figures), keyed by figure id. |
| `NOTICE` | Attribution required by the reference's license. |

## `examples.json`

```json
{
  "examples": [
    {
      "id": "where-05",
      "chapter": "WHERE",
      "title": "Filter on node label",
      "page": 85,
      "graph": "fig11",
      "query": "MATCH (n)\nWHERE n:Swedish\nRETURN n.name, n.age",
      "params": {},
      "expect": {
        "kind": "rows",
        "columns": ["n.name", "n.age"],
        "rows": [["\"Andres\"", "36"]],
        "ordered": false,
        "stats": {}
      },
      "check": "exact",
      "notes": ""
    }
  ]
}
```

- `id` is `<chapter-slug>-<NN>`, numbered in reference order within a chapter.
- `page` is the page number printed in the reference (PDF page minus 4).
- `graph` is the figure id from `graphs.json` the example runs against, or
  `null` when the query needs no data. Each example starts from a fresh
  database holding only that graph, as in the reference.
- `query` is the query text exactly as printed, keeping its line breaks.
- `params` holds the example's parameters (the reference's "Parameters"
  block) as a JSON object, `{}` if none.
- `expect.kind` is one of:
  - `rows`: a result table. `columns` are the column headers as printed;
    `rows` are lists of cells, each cell copied verbatim in the reference's
    display format (strings keep their double quotes, so `"Andres"` is stored
    as `"\"Andres\""`; nodes look like `Node[0]{name:"Andres"}`,
    relationships like `:KNOWS[0]{since:2012}`, nulls as `<null>` or `null`
    as printed). `ordered` is `true` only if the reference's row order is
    guaranteed by the query (an `ORDER BY` on the final result).
  - `empty`: the reference prints "No data returned." or "(empty result)".
  - `error`: the reference says the query fails. `message` holds the error
    text if one is shown.

  `stats` holds update statistics printed under the result, for example
  `{"Nodes created": 1, "Properties set": 2}`; `{}` if none.
- `check` is how strictly the runner compares:
  - `exact`: columns and every row must match.
  - `rowcount`: only the number of rows must match. Used when values cannot
    be reproduced, such as generated ids, `rand()`, `timestamp()`, or cells the
    reference truncates.
  - `no-error`: the query only has to run without an error. Used when the
    reference shows no usable result.
- `notes` explains anything unusual, such as why `check` is not `exact`.

## `graphs.json`

```json
{
  "fig11": {
    "chapter": "WHERE",
    "page": 83,
    "nodes": [
      {"id": 0, "labels": ["Person", "Swedish"], "properties": {"name": "Andres", "age": 36, "belt": "white"}}
    ],
    "relationships": [
      {"id": 0, "type": "KNOWS", "start": 0, "end": 1, "properties": {"since": 2012}}
    ]
  }
}
```

Node and relationship ids follow the ids the reference prints in its results
(`Node[3]`, `:KNOWS[0]`), so examples that return or filter on `id(...)` can
match. The runner loads each graph by inserting these rows directly into
Cypherlite's `cypher_nodes` and `cypher_edges` tables, so loading the data does
not itself depend on Cypherlite's `CREATE`.

## Regenerating

`cypherlite/tool/extract-opencypher9.py` produces a first draft of
`examples.json` from the PDF with `pdftotext`. The reference's two-column
tables and figures do not survive text extraction reliably, so the committed
files were then checked and corrected by hand against the PDF.
