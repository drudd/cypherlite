# Contributing to Cypherlite

Thank you for helping. This guide covers building, testing, the rules the
code follows, and how changes and releases are made. Coding agents: read
[AGENTS.md](AGENTS.md) too.

## Building and testing

You need a C compiler and Tcl (`tclsh`). See [Building](README.md#building)
in the README for the details on each platform.

On Windows, preserve upstream line endings when cloning. SQLite verifies
the file bytes when it computes its source ID.

```sh
git clone --config core.autocrlf=false https://github.com/faridani/cypherlite.git
```

```sh
make            # Windows: nmake /f Makefile.msc
make test       # all test suites
```

`make test` runs five suites and writes a report to
`build/cypherlite/test-report.md`; see [Tests](README.md#tests). A change
must keep every **core** and **tutorial** test passing. The **opencypher9**,
**tck** and **corpus** suites are a ratchet: `cypherlite/test/baseline.txt`
records how many of their tests pass, and a run that passes fewer fails. If
your change makes more pass, record the new counts:

```sh
tclsh cypherlite/test/all.tcl -update-baseline build/cypherlite/cypherlite
```

and commit `baseline.txt` with the change. If a count goes down for a good
reason (a test passed by accident before), say why in the pull request.

The Tests workflow also runs the pinned openCypher 9 M23 compatibility kit.
After a full Linux run on a pushed branch, CI updates the two README badges,
the percentages and the counts in one commit if the measurements changed.
Pull requests report results without writing to the branch. If GitHub Pages
publishes that branch's root README, CI requests a rebuild after updating it.

Run `python cypherlite/tool/bench-query.py` to measure list reads and comparisons,
`WITH DISTINCT`, path lengths, shortest paths, deleting nodes through a
collected list and the first graph write on an in-memory database. The list
comparisons use 32 pairs of 2,048-element lists that differ at the first or
last element. The path benchmarks use a grid with an express edge and three
cycles sharing a hub. The delete collects 2,000 nodes, unwinds the list and
deletes each node. The relationship benchmarks merge 500 and 2,000 distinct
edges between two existing nodes and check their count and property checksum.
To compare builds on the same machine, set `CYPHERLITE_LIB` to each shared
library's absolute path in turn. The script checks results and reports median
query times after warm-up.

## Rules of the code

- **`sqlite/` is upstream SQLite, byte for byte.** Never edit it. Cypherlite
  plugs into SQLite at build time (`cypherlite/src/cypher_hook.c`); move to
  a new SQLite release with `tclsh cypherlite/tool/update-sqlite.tcl`.
- **The TCK in `cypherlite/test/tck/` is vendored unchanged**; refresh it
  with `tclsh cypherlite/tool/update-tck.tcl`.
- **Generated SQL must be injection-safe.** Every name from a query
  (label, type, property key) goes into SQL quoted: `'%q'` in a string,
  `"%w"` as an identifier. Values go in as literals the translator builds or
  as bound parameters.
- **Errors start with their openCypher type:** `SyntaxError: ...`,
  `TypeError: ...`, `ProcedureError: ...`. The TCK checks the type.
- **Style:** the code follows SQLite's C style (two-space indents, `if( x )`,
  comments that say why). Keep functions small and comment what is not
  obvious.
- **Tests come with the change.** Add a test to a `cypherlite/test/*.test`
  file (SQLite's Tcl test style) for every feature or fix. Examples in
  `docs/tutorial.md` and `README.md` are run by the tutorial suite, so an
  example's output must be the real output.
- **Third-party test data** (in `cypherlite/test/corpus/`) must come from a
  project whose license allows copying it (Apache 2.0, MIT, BSD); keep its
  license and NOTICE files next to it.

## Making a change

1. Create a branch from `main`.
2. Make the change, with its tests, and run `make test`.
3. Add a line for it under **[Unreleased]** in [CHANGELOG.md](CHANGELOG.md),
   in the section that fits (Added, Changed, Fixed, Removed).
4. Open a pull request against `main`. GitHub Actions runs every suite on
   Linux, the core and tutorial suites on Windows, and builds the release
   binaries for both. A pull request is merged when its checks pass and it
   has been reviewed.

Contributions are accepted under the project's
[Apache License 2.0](LICENSE).

## Updating time zone data

The generated `cypher_tzdata.h` contains offsets, transitions and recurring
rules from IANA. Normal builds use the checked-in header. For a data refresh,
download the corresponding `tzdata` wheel from PyPI, regenerate the header,
rebuild, and use the same wheel to cross-check the engine with Python 3.9+
`zoneinfo`. The header records the IANA version and the wheel's SHA-256.
[IANA Time Zone Database](https://www.iana.org/time-zones) · [tzdata on PyPI](https://pypi.org/project/tzdata/)

```sh
python cypherlite/tool/mktzdata.py tzdata-2026.6-py2.py3-none-any.whl
make cypherlite
python cypherlite/test/check_timezones.py tzdata-2026.6-py2.py3-none-any.whl
```

## Versions and releases

Cypherlite uses [Semantic Versioning](https://semver.org). Until 1.0.0, a
minor version (0.x.0) may change the storage format or behaviour; a patch
version (0.x.y) only fixes bugs.

To make a release:

1. In a pull request, set the new version in `VERSION` and in
   `CYPHERLITE_VERSION` in `cypherlite/src/cypher.h`, and in
   `CHANGELOG.md` rename **[Unreleased]** to the version and date, add a new
   empty **[Unreleased]**, and update the links at the bottom.
2. Merge the pull request.
3. Tag the merge commit and push the tag:

   ```sh
   git tag -a v0.2.0 -m "Cypherlite 0.2.0"
   git push origin v0.2.0
   ```

The [release workflow](.github/workflows/release.yml) then checks that the
tag, `VERSION`, `cypher.h` and `CHANGELOG.md` agree, builds the Windows and
Linux binaries, and publishes them as a GitHub release with the changelog's
notes for that version and a `SHA256SUMS.txt`.

The README's compliance chart is drawn from
`docs/diagrams/opencypher-compliance.csv`. In the next pull request after a
release, or one that changes the TCK result, add a row for it and run
`python3 cypherlite/tool/plot-compliance.py`.

The performance chart is drawn from `docs/diagrams/performance.csv`, the
median times of `cypherlite/tool/bench-history.py` for each release, all
measured on one machine. For a release, build it on that machine, run
`bench-history.py` with the release's library in `CYPHERLITE_LIB` (three
runs, taking the median of each workload), add its rows and run
`python3 cypherlite/tool/plot-performance.py`. On another machine, measure
every release again, since times from different machines do not compare.
