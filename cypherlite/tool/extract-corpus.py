#!/usr/bin/env python3
"""Extract Cypher queries from third-party projects into cypherlite/test/corpus.

    python3 cypherlite/tool/extract-corpus.py SRCDIR

SRCDIR holds checkouts of the projects listed in SOURCES below, each in a
folder named after its key (see cypherlite/test/corpus/README.md for the
commands that fetch them). For every project the script writes
cypherlite/test/corpus/<key>/ with the project's license and either

  queries.txt   queries that Cypherlite should accept (or, marked "error",
                reject), checked by compiling them; or
  features/     Gherkin scenarios with setup, query and expected results,
                run like the openCypher TCK (the Neo4j Cypher Manual).

Only projects under licenses that allow redistribution (Apache 2.0, MIT,
BSD) are used. Schema and administration commands (CREATE INDEX, SHOW,
GRANT, COPY, ...) and stand-alone procedure calls (CALL db.labels()) are
left out: they are specific to each product, not part of the query
language.
"""
import csv, glob, json, os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), 'test', 'corpus')

# key: (name, url, license file, license name)
SOURCES = {
    'antlr-grammars':  ('ANTLR grammars-v4 Cypher examples', 'https://github.com/antlr/grammars-v4/tree/master/cypher', None, 'BSD'),
    'libcypher-parser': ('libcypher-parser unit tests', 'https://github.com/cleishm/libcypher-parser', 'LICENSE', 'Apache-2.0'),
    'neo4j-manual':    ('Neo4j Cypher Manual (docs-cypher)', 'https://github.com/neo4j/docs-cypher', 'LICENSE.txt', 'Apache-2.0'),
    'ldbc-snb-interactive-v1': ('LDBC SNB Interactive v1 Cypher queries', 'https://github.com/ldbc/ldbc_snb_interactive_v1_impls', 'LICENSE.txt', 'Apache-2.0'),
    'ldbc-snb-interactive-v2': ('LDBC SNB Interactive v2 Cypher queries', 'https://github.com/ldbc/ldbc_snb_interactive_v2_impls', 'LICENSE.txt', 'Apache-2.0'),
    'ldbc-snb-bi':     ('LDBC SNB Business Intelligence Cypher queries', 'https://github.com/ldbc/ldbc_snb_bi', 'LICENSE.txt', 'Apache-2.0'),
    'cypher-dsl':      ('Neo4j Cypher-DSL parser tests', 'https://github.com/neo4j/cypher-dsl', 'LICENSE.txt', 'Apache-2.0'),
    'opencypher-front-end': ('openCypher front-end parser tests', 'https://github.com/opencypher/front-end', 'LICENSE.txt', 'Apache-2.0'),
    'cypher-language-support': ('Neo4j Cypher language support (formatter tests)', 'https://github.com/neo4j/cypher-language-support', 'LICENSE.md', 'Apache-2.0'),
    'apache-age':      ('Apache AGE regression tests', 'https://github.com/apache/age', 'LICENSE', 'Apache-2.0'),
    'kuzu':            ('Kuzu query tests', 'https://github.com/kuzudb/kuzu', 'LICENSE', 'MIT'),
    'pycypher':        ('pycypher parser tests', 'https://github.com/Mizzlr/pycypher', 'LICENSE', 'MIT'),
    'shopify-cypher-parser': ('Shopify cypher-parser tests', 'https://github.com/Shopify/cypher-parser', 'LICENSE.md', 'MIT'),
    'opencypher-transpiler': ('Microsoft openCypherTranspiler tests', 'https://github.com/microsoft/openCypherTranspiler', 'LICENSE', 'MIT'),
    'text2cypher':     ('Neo4j Text2Cypher 2024v1 (test split)', 'https://huggingface.co/datasets/neo4j/text2cypher-2024v1', None, 'Apache-2.0'),
}

# ---------------------------------------------------------------------------
# Statements
# ---------------------------------------------------------------------------

def split_statements(text):
    """Split on ';' outside strings, backticks and comments."""
    out, cur, i, n = [], [], 0, len(text)
    while i < n:
        c = text[i]
        if c in '\'"`':
            j = i + 1
            while j < n and text[j] != c:
                if text[j] == '\\' and c != '`':
                    j += 1
                j += 1
            cur.append(text[i:j + 1]); i = j + 1; continue
        if text.startswith('//', i):
            j = text.find('\n', i)
            j = n if j < 0 else j
            cur.append(text[i:j]); i = j; continue
        if text.startswith('/*', i):
            j = text.find('*/', i + 2)
            j = n if j < 0 else j + 2
            cur.append(text[i:j]); i = j; continue
        if c == ';':
            out.append(''.join(cur)); cur = []; i += 1; continue
        cur.append(c); i += 1
    out.append(''.join(cur))
    return [s.strip() for s in out if strip_comments(s).strip()]

def strip_comments(s):
    s = re.sub(r'/\*.*?\*/', ' ', s, flags=re.S)
    return re.sub(r'(?m)^\s*//.*$', ' ', s)

QUERY_START = {'MATCH', 'OPTIONAL', 'RETURN', 'WITH', 'UNWIND', 'CREATE', 'MERGE',
               'DELETE', 'DETACH', 'NODETACH', 'SET', 'REMOVE', 'CALL', 'FOREACH', 'LOAD',
               'USE', 'FINISH', 'FILTER', 'LET', 'ORDER', 'LIMIT', 'SKIP', 'OFFSET',
               'INSERT', 'WHEN'}

def is_query(stmt):
    """True for a query; False for schema/admin commands, procedure calls
    and anything that is not a Cypher statement."""
    s = strip_comments(stmt).strip()
    m = re.match(r'(?i)(EXPLAIN|PROFILE)\b\s*', s)
    if m:
        s = s[m.end():]
    m = re.match(r'(?i)CYPHER\b(\s+[\w.]+\s*=\s*\S+|\s+\d+(\.\d+)?|\s+[a-z]\w*)*\s+(?=[A-Za-z])', s)
    if m and re.match(r'(?i)CYPHER\b', s):
        s = s[m.end():]
    m = re.match(r'([A-Za-z]+)', s)
    if not m:
        return s.startswith('(') and False
    w = m.group(1).upper()
    if w not in QUERY_START:
        return False
    rest = s[m.end():].lstrip()
    if w == 'CREATE':
        # CREATE (n), CREATE p = (...); not CREATE INDEX/DATABASE/NODE TABLE
        return rest.startswith('(') or bool(re.match(r'[A-Za-z_]\w*\s*=', rest))
    if w == 'CALL':
        # stand-alone procedure call
        if re.match(r'[A-Za-z_][\w.]*\s*(\(|$)', rest) and not re.search(r'(?i)\b(MATCH|RETURN|WITH|UNWIND)\b', rest.split('YIELD')[0] if 'YIELD' in rest else rest):
            return False
        return True
    if w == 'DETACH' and re.match(r'(?i)DATABASE\b', rest):
        return False
    if w == 'LOAD' and re.match(r'(?i)EXTENSION\b', rest):
        return False
    if w == 'USE' and not re.search(r'(?i)\b(MATCH|RETURN|CREATE|MERGE|WITH|UNWIND|CALL)\b', rest):
        return False
    return True

def norm(q):
    return re.sub(r'\s+', ' ', q).strip()

class Corpus:
    def __init__(self, key):
        self.key = key
        self.cases = []
        self.seen = set()
        self.skipped = 0

    def add(self, cid, text, expect='ok', split=True):
        stmts = split_statements(text) if split else [text.strip()]
        stmts = [s for s in stmts if s]
        if not stmts:
            return
        if expect == 'ok' and not all(is_query(s) for s in stmts):
            self.skipped += 1
            return
        if expect == 'error' and not any(is_query(s) or re.match(r'\s*[A-Za-z(]', s) for s in stmts):
            self.skipped += 1
            return
        k = (expect, tuple(norm(s) for s in stmts))
        if k in self.seen:
            return
        for s in stmts:
            if re.search(r'(?m)^=== ', s):
                self.skipped += 1
                return
        self.seen.add(k)
        cid = re.sub(r'\s+', '_', cid)
        self.cases.append((cid, stmts, expect))

    def write(self, src):
        d = os.path.join(OUT, self.key)
        shutil.rmtree(d, ignore_errors=True)
        os.makedirs(d)
        write_license(self.key, src, d)
        name, url, _, lic = SOURCES[self.key]
        with open(os.path.join(d, 'queries.txt'), 'w', encoding='utf-8', newline='\n') as f:
            f.write('# %s\n# %s (%s)\n' % (name, url, lic))
            f.write('# Extracted by cypherlite/tool/extract-corpus.py; do not edit.\n')
            f.write('# Each case starts with "=== ID ok|error"; "=== ;" separates statements.\n')
            for cid, stmts, expect in self.cases:
                f.write('=== %s %s\n' % (cid, expect))
                f.write('\n=== ;\n'.join(stmts))
                f.write('\n')
        print('%-26s %5d cases (%d left out)' % (self.key, len(self.cases), self.skipped))

def write_license(key, src, d):
    name, url, lic_file, lic = SOURCES[key]
    # where the queries came from, and the project's NOTICE (Apache 2.0, 4d)
    import subprocess
    try:
        commit = subprocess.run(['git', '-C', src, 'rev-parse', 'HEAD'], capture_output=True,
                                text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        commit = ''
    with open(os.path.join(d, 'SOURCE'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('%s\n%s\n' % (name, url))
        if commit:
            f.write('commit %s\n' % commit)
        f.write('License: %s (see LICENSE)\n' % lic)
    for nf in sorted(glob.glob(os.path.join(src, 'NOTICE*')) +
                     glob.glob(os.path.join(src, 'neo4j-cypher-dsl-parser', 'NOTICE*'))):
        shutil.copy(nf, os.path.join(d, 'NOTICE'))
    if lic_file:
        shutil.copy(os.path.join(src, lic_file), os.path.join(d, 'LICENSE'))
    elif key == 'antlr-grammars':
        g4 = open(os.path.join(src, 'cypher', 'CypherParser.g4'), encoding='utf-8').read()
        m = re.match(r'/\*(.*?)\*/', g4, re.S)
        open(os.path.join(d, 'LICENSE'), 'w', encoding='utf-8', newline='\n').write(
            'The example queries come from the Cypher grammar in ANTLR grammars-v4\n'
            '(%s), which carries this license:\n\n%s\n' % (url, m.group(1).strip('\n')))
    elif key == 'text2cypher':
        open(os.path.join(d, 'LICENSE'), 'w', encoding='utf-8', newline='\n').write(
            'The queries come from the test split of the Neo4j Text2Cypher 2024v1\n'
            'dataset (%s),\npublished under the Apache License 2.0:\n'
            'https://www.apache.org/licenses/LICENSE-2.0\n' % url)

def rd(p):
    return open(p, encoding='utf-8', errors='replace').read()

# ---------------------------------------------------------------------------
# String literals in source code
# ---------------------------------------------------------------------------

def c_unescape(s):
    return re.sub(r'\\(n|t|r|"|\'|\\|u[0-9a-fA-F]{4})',
                  lambda m: {'n': '\n', 't': '\t', 'r': '\r', '"': '"', "'": "'", '\\': '\\'}.get(m.group(1), None) or chr(int(m.group(1)[1:], 16)),
                  s)

LIT = {
    'py':    r'"""(?P<a>.*?)"""|\'\'\'(?P<b>.*?)\'\'\'|(?<![A-Za-z])"(?P<c>(?:[^"\\\n]|\\.)*)"|(?<![A-Za-z])\'(?P<d>(?:[^\'\\\n]|\\.)*)\'',
    'rs':    r'r#"(?P<a>.*?)"#|"(?P<c>(?:[^"\\]|\\.)*)"',
    'scala': r'(?<![sf])"""(?P<a>.*?)"""|(?<![sf\w])"(?P<c>(?:[^"\\\n]|\\.)*)"',
    'java':  r'"""\s*\n(?P<a>.*?)"""|"(?P<c>(?:[^"\\\n]|\\.)*)"',
    'cs':    r'@"(?P<a>(?:[^"]|"")*)"|"(?P<c>(?:[^"\\\n]|\\.)*)"',
    'ts':    r'`(?P<a>(?:[^`\\]|\\.)*)`|"(?P<c>(?:[^"\\\n]|\\.)*)"|\'(?P<d>(?:[^\'\\\n]|\\.)*)\'',
}

def literals(text, lang):
    for m in re.finditer(LIT[lang], text, re.S):
        raw = next(g for g in m.groups() if g is not None) if any(g is not None for g in m.groups()) else ''
        kind = next(k for k in 'abcd' if m.groupdict().get(k) is not None) if raw is not None else 'c'
        if lang == 'ts' and kind == 'a' and '${' in raw:
            continue
        if lang == 'cs' and kind == 'a':
            val = raw.replace('""', '"')
        elif lang == 'java' and kind == 'a':
            import textwrap
            val = textwrap.dedent(raw)
        elif kind in 'cd' or (lang == 'ts' and kind == 'a'):
            val = c_unescape(raw)
        else:
            val = raw
        yield m.start(), val

def segments(text, marker):
    """Split source text into (start, end) segments at test markers."""
    starts = [m.start() for m in re.finditer(marker, text)] or [0]
    starts = [0] + starts if starts[0] else starts
    return list(zip(starts, starts[1:] + [len(text)]))

def from_code(corpus, path, rel, lang, marker, neg_segment=None, neg_line=None, error_line=None,
              only_line=None):
    text = rd(path)
    segs = segments(text, marker)
    for pos, val in literals(text, lang):
        if not re.match(r'\s*(//[^\n]*\n\s*)*(?i:MATCH|OPTIONAL|RETURN|WITH|UNWIND|CREATE|MERGE|DELETE|DETACH|SET|REMOVE|CALL|FOREACH|LOAD|USE|CYPHER|EXPLAIN|PROFILE)\b', val):
            continue
        if len(val.split()) < 2:
            continue
        line_start = text.rfind('\n', 0, pos) + 1
        line_end = text.find('\n', pos)
        line = text[line_start:line_end if line_end >= 0 else len(text)]
        lineno = text.count('\n', 0, pos) + 1
        seg = next(text[a:b] for a, b in segs if a <= pos < b)
        cid = '%s:%d' % (rel, lineno)
        if only_line and not re.search(only_line, line):
            continue
        if error_line and re.search(error_line, line):
            corpus.add(cid, val, 'error')
        elif neg_line and re.search(neg_line, line):
            continue
        elif neg_segment and re.search(neg_segment, seg):
            continue
        else:
            corpus.add(cid, val)

# ---------------------------------------------------------------------------
# Sources
# ---------------------------------------------------------------------------

def antlr(src):
    c = Corpus('antlr-grammars')
    d = os.path.join(src, 'cypher', 'examples')
    for f in sorted(os.listdir(d), key=lambda x: (re.sub(r'\d+', '', x), int(re.sub(r'\D', '', x) or 0))):
        c.add(f, rd(os.path.join(d, f)))
    c.write(src)

def libcypher(src):
    c = Corpus('libcypher-parser')
    for p in sorted(glob.glob(os.path.join(src, 'lib', 'test', 'check_*.c'))):
        text = rd(p)
        rel = os.path.basename(p)
        for m in re.finditer(r'START_TEST\s*\((\w+)\)(.*?)END_TEST', text, re.S):
            name, body = m.group(1), m.group(2)
            bad = re.search(r'nerrors\(result\),\s*[1-9]', body)
            for q in re.finditer(r'cypher_u?f?parse\s*\(\s*((?:"(?:[^"\\]|\\.)*"\s*)+),', body):
                s = ''.join(c_unescape(x) for x in re.findall(r'"((?:[^"\\]|\\.)*)"', q.group(1)))
                if s.lstrip().startswith(':') or 'cypher_quick' in body:
                    continue
                c.add('%s:%s' % (rel, name), s, 'error' if bad else 'ok')
    c.write(src)

def ldbc(src, key, *patterns):
    c = Corpus(key)
    for p in [p for pat in patterns for p in sorted(glob.glob(os.path.join(src, pat)))]:
        rel = os.path.relpath(p, src).replace('\\', '/')
        text = re.sub(r'/\*.*?\*/', '', rd(p), flags=re.S)  # :param blocks
        c.add(rel, text)
    c.write(src)

def cypherdsl(src):
    c = Corpus('cypher-dsl')
    base = os.path.join(src, 'neo4j-cypher-dsl-parser')
    res = os.path.join(base, 'src', 'test', 'resources')
    with open(os.path.join(res, 'cypher-challenge.csv'), encoding='utf-8') as f:
        for i, row in enumerate(csv.DictReader(f), 2):
            c.add('cypher-challenge.csv:%d' % i, row['statement'])
            c.add('cypher-challenge.csv:%d' % i, row['correct_query'])
    with open(os.path.join(res, 'qpp-primer.csv'), encoding='utf-8') as f:
        for i, row in enumerate(csv.DictReader(f), 2):
            c.add('qpp-primer.csv:%d' % i, row['Input'])
    for p in sorted(glob.glob(os.path.join(base, 'src', 'test', '**', '*.java'), recursive=True)):
        from_code(c, p, os.path.basename(p), 'java', r'@(Test|ParameterizedTest)\b',
                  neg_segment=r'Exception|assertThrows|isThrownBy|Unsupported')
    c.write(src)

def frontend(src):
    c = Corpus('opencypher-front-end')
    for p in sorted(glob.glob(os.path.join(src, 'neo4j-ast-factory', 'src', 'test', '**', '*.scala'), recursive=True)):
        from_code(c, p, os.path.basename(p), 'scala', r'\btest\(',
                  error_line=r'failsToParse|failsParsing|shouldFail|assertFails',
                  neg_segment=r'failsToParse|failsParsing|shouldFail|assertFails|Exception')
    c.write(src)

def langsupport(src):
    c = Corpus('cypher-language-support')
    base = os.path.join(src, 'packages', 'language-support', 'src', 'tests', 'unit', 'formatting')
    for p in sorted(glob.glob(os.path.join(base, '*.test.ts'))):
        # the formatter's inputs (not its expected outputs); syntaxerror.test.ts
        # holds invalid queries on purpose, consoleCommands.test.ts :commands
        if os.path.basename(p) in ('syntaxerror.test.ts', 'consoleCommands.test.ts'):
            continue
        from_code(c, p, os.path.basename(p), 'ts', r'\b(test|it)\(', neg_segment=r'toThrow',
                  only_line=r'\b(query|input)\w*\s*=')
    for p in sorted(glob.glob(os.path.join(base, '**', '*.cy'), recursive=True)):
        c.add(os.path.relpath(p, base).replace('\\', '/'), rd(p))
    c.write(src)

def age(src):
    c = Corpus('apache-age')
    for p in sorted(glob.glob(os.path.join(src, 'regress', 'sql', '*.sql'))):
        rel = os.path.basename(p)
        failing = set()
        outp = os.path.join(src, 'regress', 'expected', rel[:-4] + '.out')
        if os.path.exists(outp):
            out = rd(outp)
            for m in re.finditer(r'cypher\(\s*\'[^\']*\'\s*,\s*\$\$(.*?)\$\$[^;]*;\n(.*?)(?=\n\n|\nSELECT|\Z)', out, re.S):
                if re.match(r'\s*ERROR:', m.group(2)):
                    failing.add(norm(m.group(1)))
        text = rd(p)
        for m in re.finditer(r'cypher\(\s*\'[^\']*\'\s*,\s*\$\$(.*?)\$\$', text, re.S):
            q = m.group(1)
            if norm(q) in failing:
                c.skipped += 1
                continue
            c.add('%s:%d' % (rel, text.count('\n', 0, m.start()) + 1), q)
    c.write(src)

def kuzu(src):
    c = Corpus('kuzu')
    for p in sorted(glob.glob(os.path.join(src, 'test', 'test_files', '**', '*.test'), recursive=True)):
        rel = os.path.relpath(p, os.path.join(src, 'test', 'test_files')).replace('\\', '/')
        lines = rd(p).split('\n')
        i = 0
        while i < len(lines):
            m = re.match(r'-STATEMENT\s+(.*)', lines[i])
            if not m:
                i += 1
                continue
            start = i
            q = [m.group(1)]
            i += 1
            while i < len(lines) and not lines[i].startswith('-') and lines[i].strip() != '':
                q.append(lines[i]); i += 1
            j = i
            while j < len(lines) and lines[j].strip() == '':
                j += 1
            nxt = lines[j] if j < len(lines) else ''
            if re.match(r'----\s*error', nxt):
                c.skipped += 1
                continue
            c.add('%s:%d' % (rel, start + 1), '\n'.join(q))
    c.write(src)

def pycypher(src):
    c = Corpus('pycypher')
    p = os.path.join(src, 'tests', 'test_parse.py')
    text = rd(p)
    for a, b in segments(text, r'\n\s*def test_'):
        seg = text[a:b]
        bad = re.search(r'errors\s*>\s*0|pytest\.raises', seg)
        for pos, val in literals(seg, 'py'):
            if re.match(r'\s*[A-Za-z]', val) and len(val.split()) >= 2 and not val.startswith(('Expected', 'Empty')):
                if re.match(r'\s*(?i:MATCH|OPTIONAL|RETURN|WITH|UNWIND|CREATE|MERGE|DELETE|DETACH|SET|REMOVE|CALL|FOREACH|LOAD|USE)\b', val) or bad:
                    if re.search(r'\{(errors|query)\}', val):
                        continue
                    c.add('test_parse.py:%d' % (text.count('\n', 0, a + pos) + 1), val, 'error' if bad else 'ok')
    c.write(src)

def shopify(src):
    c = Corpus('shopify-cypher-parser')
    for p in sorted(glob.glob(os.path.join(src, 'tests', '*.rs'))):
        from_code(c, p, os.path.basename(p), 'rs', r'#\[test\]',
                  error_line=r'is_err\(\)|unwrap_err\(\)|expect_err',
                  neg_segment=r'should_panic')
    c.write(src)

def transpiler(src):
    c = Corpus('opencypher-transpiler')
    for p in sorted(glob.glob(os.path.join(src, 'tests', '**', '*.cs'), recursive=True)):
        from_code(c, p, os.path.basename(p), 'cs', r'\[TestMethod\]',
                  neg_segment=r'ExpectedException|Assert\.Throws|ThrowsException')
    c.write(src)

def text2cypher(src):
    c = Corpus('text2cypher')
    for row in json.load(open(os.path.join(src, 'test.json'), encoding='utf-8')):
        c.add(row['instance_id'], row['cypher'])
    c.write(src)

# ---------------------------------------------------------------------------
# Neo4j Cypher Manual -> Gherkin scenarios with expected results
# ---------------------------------------------------------------------------

TEMPORAL = re.compile(r'''(
    -?P(?=[\dT])[\dYMWD.]*(T[\dHMS.,]*)?            # duration
  | \d{4}-\d{2}-\d{2}(T\d{2}(:\d{2}(:\d{2}(\.\d+)?)?)?)?
      (Z|[+-]\d{2}(:?\d{2})?)?(\[[^\]]+\])?        # date, datetime
  | \d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}(:?\d{2})?)?   # time
)(?![\w:.-])''', re.X)

class Neo4jValue:
    """Convert a value shown by Neo4j (as in the manual's result tables) to
    the TCK's notation: strings in single quotes, temporal values as
    strings, paths in <...>."""
    def __init__(self, s):
        self.s, self.i = s.strip(), 0

    def convert(self):
        v = self.value()
        self.ws()
        if self.i != len(self.s):
            raise ValueError('trailing text in %r' % self.s)
        return v

    def ws(self):
        while self.i < len(self.s) and self.s[self.i] in ' \t\n':
            self.i += 1

    def peek(self, t):
        return self.s.startswith(t, self.i)

    def value(self):
        self.ws()
        s, i = self.s, self.i
        if i >= len(s):
            raise ValueError('empty value')
        c = s[i]
        if c == '"' or c == "'":
            return self.string()
        if c == '(':
            first = self.node()
            if self.peek('-') or self.peek('<-'):
                parts = [first]
                while self.peek('-') or self.peek('<-'):
                    if self.peek('<-'):
                        self.i += 2; parts.append('<-')
                    else:
                        self.i += 1; parts.append('-')
                    parts.append(self.rel())
                    if self.peek('->'):
                        self.i += 2; parts.append('->')
                    else:
                        self.i += 1; parts.append('-')
                    parts.append(self.node())
                return '<' + ''.join(parts) + '>'
            return first
        if c == '[':
            if re.match(r'\[\s*:', s[i:]):
                return self.rel()
            self.i += 1
            items = []
            self.ws()
            if self.peek(']'):
                self.i += 1
                return '[]'
            while True:
                items.append(self.value())
                self.ws()
                if self.peek(','):
                    self.i += 1; continue
                if self.peek(']'):
                    self.i += 1; break
                raise ValueError('bad list in %r' % s)
            return '[' + ', '.join(items) + ']'
        if c == '{':
            return self.map()
        if c == '+' and s.endswith('+') and len(s) - i > 2:
            # AsciiDoc passthrough: +value+
            inner = Neo4jValue(s[i + 1:-1]).convert()
            self.i = len(s)
            return inner
        if s.startswith('<null>', i):
            self.i += 6
            return 'null'
        m = TEMPORAL.match(s, i)
        if m:
            self.i = m.end()
            return "'" + m.group(0) + "'"
        m = re.compile(r'-?(\d+\.\d*(e[+-]?\d+)?|\d+e[+-]?\d+|\d+|NaN|Infinity)|true|false|null|TRUE|FALSE|NULL', re.I).match(s, i)
        if m:
            self.i = m.end()
            return m.group(0).lower() if m.group(0).lower() in ('true', 'false', 'null') else m.group(0)
        raise ValueError('cannot read %r' % s[i:])

    def string(self):
        q = self.s[self.i]
        j = self.i + 1
        out = []
        while j < len(self.s) and self.s[j] != q:
            if self.s[j] == '\\' and j + 1 < len(self.s):
                out.append(self.s[j + 1]); j += 2; continue
            out.append(self.s[j]); j += 1
        if j >= len(self.s):
            raise ValueError('unterminated string')
        self.i = j + 1
        return "'" + ''.join(out).replace('\\', '\\\\').replace("'", "\\'") + "'"

    def name(self):
        self.ws()
        m = re.compile(r'"[^"]*"|`[^`]*`|[A-Za-z_][\w]*').match(self.s, self.i)
        if m and m.group(0).startswith('"'):
            self.i = m.end()
            k = m.group(0)[1:-1]
            return k if re.match(r'[A-Za-z_]\w*$', k) else '`%s`' % k
        if not m:
            raise ValueError('expected a name in %r' % self.s)
        self.i = m.end()
        return m.group(0)

    def labels(self, sep):
        out = ''
        self.ws()
        while self.peek(':'):
            self.i += 1
            out += ':' + self.name()
            self.ws()
        return out

    def map(self):
        self.i += 1
        items = []
        self.ws()
        if self.peek('}'):
            self.i += 1
            return '{}'
        while True:
            k = self.name()
            self.ws()
            if not self.peek(':'):
                raise ValueError('bad map')
            self.i += 1
            items.append('%s: %s' % (k, self.value()))
            self.ws()
            if self.peek(','):
                self.i += 1; continue
            if self.peek('}'):
                self.i += 1; break
            raise ValueError('bad map in %r' % self.s)
        return '{' + ', '.join(items) + '}'

    def node(self):
        self.i += 1
        self.ws()
        if re.compile(r'[A-Za-z_]').match(self.s, self.i):
            self.name()  # a variable name: ignore
        lab = self.labels(':')
        self.ws()
        props = ''
        if self.peek('{'):
            props = ' ' + self.map()
        self.ws()
        if not self.peek(')'):
            raise ValueError('bad node in %r' % self.s)
        self.i += 1
        return '(' + lab + props + ')'

    def rel(self):
        self.ws()
        if not self.peek('['):
            raise ValueError('bad relationship in %r' % self.s)
        self.i += 1
        self.ws()
        if re.compile(r'[A-Za-z_]').match(self.s, self.i):
            self.name()
        typ = self.labels(':')
        self.ws()
        props = ''
        if self.peek('{'):
            props = ' ' + self.map()
        self.ws()
        if not self.peek(']'):
            raise ValueError('bad relationship in %r' % self.s)
        self.i += 1
        return '[' + typ + props + ']'

def table_cells(lines):
    """AsciiDoc table body lines -> list of cell strings (and the footer's
    column count if there is one)."""
    # a closing '|' at the end of a line does not start another cell here
    text = '\n'.join(re.sub(r'(?<!\\)\|\s*$', '', l) if l.count('|') > 1 else l
                     for l in lines)
    ncols = None
    m = re.search(r'(?m)^(\d+)\+d\|\s*Rows:\s*(\d+)\s*$', text)
    if m:
        ncols = int(m.group(1))
        text = text[:m.start()]
    cells = []
    cur = None
    i = 0
    while i < len(text):
        ch = text[i]
        if ch == '\\' and i + 1 < len(text) and text[i + 1] == '|':
            cur = (cur or '') + '|'; i += 2; continue
        if ch == '|':
            # a cell may have a spec before the bar, e.g. a| or 2+m|
            if cur is not None:
                # a cell spec starts its line and touches the bar: "2+d|", "a|"
                spec = re.search(r'(?:^|\n)[ \t]*(\d+\+[admhlse]?|\d+\*[admhlse]?|[admhlse])$', cur)
                if spec:
                    cur = cur[:spec.start(1)]
                cells.append(cur.strip())
            cur = ''
            i += 1
            continue
        if cur is not None:
            cur += ch
        i += 1
    if cur is not None:
        cells.append(cur.strip())
    return cells, ncols

def adoc_blocks(text):
    """Yield (kind, attrs, body, start_line) for listing blocks and tables."""
    lines = text.split('\n')
    i = 0
    attrs = None
    while i < len(lines):
        line = lines[i]
        if re.match(r'^\[(source|role=|cols=|options=|%).*\]\s*$', line):
            attrs = line.strip()[1:-1]
            i += 1
            continue
        if line.strip() in ('----', '|===', '////') :
            fence = line.strip()
            j = i + 1
            while j < len(lines) and lines[j].strip() != fence:
                j += 1
            body = lines[i + 1:j]
            if fence != '////':
                yield ('table' if fence == '|===' else 'listing', attrs or '', body, i + 1)
            else:
                # commented-out block: may hold hidden setup
                for blk in adoc_blocks('\n'.join(body)):
                    yield (blk[0], blk[1], blk[2], blk[3] + i + 1)
            attrs = None
            i = j + 1
            continue
        if line.strip() and not line.startswith('.') and not line.startswith('//'):
            if not line.startswith('['):
                attrs = None
        i += 1

def gherkin_doc(text, indent='      '):
    return '%s"""\n%s\n%s"""\n' % (indent, '\n'.join(indent + l if l.strip() else '' for l in text.split('\n')), indent)

def gherkin_cell(s):
    return s.replace('\\', '\\\\').replace('|', '\\|').replace('\n', '\\n')

def final_part(q):
    parts = re.split(r'(?i)\bRETURN\b', strip_comments(q))
    return parts[-1] if len(parts) > 1 else ''

def neo4j_manual(src):
    key = 'neo4j-manual'
    d = os.path.join(OUT, key)
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(os.path.join(d, 'features'))
    os.makedirs(os.path.join(d, 'graphs'))
    write_license(key, src, d)
    pages = os.path.join(src, 'modules', 'ROOT', 'pages')
    total = left_out = unread = 0
    for p in sorted(glob.glob(os.path.join(pages, '**', '*.adoc'), recursive=True)):
        rel = os.path.relpath(p, pages).replace('\\', '/')
        text = rd(p)
        title = re.search(r'(?m)^= (.*)$', text)
        title = title.group(1).strip() if title else rel
        setups = []
        params = None
        scenarios = []
        pending = None   # the query waiting for its result table

        def flush():
            nonlocal pending
            if pending:
                scenarios.append(pending)
            pending = None

        for kind, attrs, body, line in adoc_blocks(text):
            a = attrs.replace(' ', '')
            if kind == 'listing' and a.startswith('source,parameters'):
                try:
                    params = json.loads('\n'.join(body))
                except ValueError:
                    params = None
                continue
            if kind == 'listing' and re.match(r'source,cypher', a):
                q = '\n'.join(body).strip()
                if 'role=test-setup' in a:
                    flush()
                    # indexes and constraints do not change results: leave
                    # out these product-specific commands, as in the cases
                    kept = [x for x in split_statements(q) if is_query(x)]
                    if kept:
                        setups.append(';\n'.join(kept))
                    continue
                flush()
                if 'role=test-skip' in a or 'role=test-exclude' in a:
                    params = None
                    continue
                stmts = split_statements(q)
                if not stmts or not all(is_query(s) for s in stmts) or len(stmts) > 1:
                    left_out += 1
                    params = None
                    continue
                expect = 'error' if 'role=test-fail' in a else 'ok'
                pending = dict(line=line, query=stmts[0], setups=list(setups), params=params,
                               expect=expect, rows=None, columns=None,
                               check='role=test-result-skip' not in a)
                params = None
                continue
            if kind == 'table' and pending and pending['expect'] == 'ok' and pending['check'] \
                    and pending['rows'] is None and 'queryresult' in a:
                cells, ncols = table_cells(body)
                if [c for c in cells if c] == ['(empty result)']:
                    pending['columns'], pending['rows'] = [], []
                    flush(); continue
                if ncols is None:
                    flush(); continue
                if ncols == 0 or len(cells) % ncols:
                    unread += 1
                    flush(); continue
                header = [re.sub(r'^\+(.*)\+$', r'\1', h) for h in cells[:ncols]]
                try:
                    rows = [[Neo4jValue(c).convert() for c in cells[k:k + ncols]]
                            for k in range(ncols, len(cells), ncols)]
                except ValueError:
                    unread += 1
                    flush(); continue
                pending['columns'] = header
                pending['rows'] = rows
                flush()
                continue
        flush()
        if not scenarios:
            continue
        feat = re.sub(r'[^A-Za-z0-9]+', '-', rel[:-5]).strip('-')
        out = ['Feature: %s\n' % feat.replace('-', '_'),
               '  # %s (%s)\n' % (title, rel), '\n']
        for n, sc in enumerate(scenarios, 1):
            total += 1
            out.append('  Scenario: [%d] line %d\n' % (n, sc['line']))
            out.append('    Given an empty graph\n')
            for s in sc['setups']:
                out.append('    And having executed:\n')
                out.append(gherkin_doc(s))
            if sc['params']:
                try:
                    cells = [(k, Neo4jValue(json.dumps(v)).convert()) for k, v in sc['params'].items()]
                    out.append('    And parameters are:\n')
                    for k, v in cells:
                        out.append('      | %s | %s |\n' % (k, gherkin_cell(v)))
                except ValueError:
                    pass
            out.append('    When executing query:\n')
            out.append(gherkin_doc(sc['query']))
            if sc['expect'] == 'error':
                out.append('    Then an Error should be raised at any time: *\n')
            elif sc['rows'] is None:
                out.append('    Then the query should succeed\n')
            elif not sc['rows']:
                out.append('    Then the result should be empty\n')
            else:
                order = 'in order' if re.search(r'(?i)\bORDER\s+BY\b', final_part(sc['query'])) else 'in any order'
                out.append('    Then the result should be, %s:\n' % order)
                out.append('      | %s |\n' % ' | '.join(gherkin_cell(c) for c in sc['columns']))
                for r in sc['rows']:
                    out.append('      | %s |\n' % ' | '.join(gherkin_cell(c) for c in r))
            out.append('\n')
        with open(os.path.join(d, 'features', feat + '.feature'), 'w', encoding='utf-8', newline='\n') as f:
            f.writelines(out)
    print('%-26s %5d cases (%d left out, %d result tables not readable)' % (key, total, left_out, unread))

# ---------------------------------------------------------------------------

def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    s = sys.argv[1]
    j = lambda k: os.path.join(s, k)
    antlr(j('antlr-grammars'))
    libcypher(j('libcypher-parser'))
    neo4j_manual(j('neo4j-manual'))
    ldbc(j('ldbc-snb-interactive-v1'), 'ldbc-snb-interactive-v1', 'cypher/queries/*.cypher')
    ldbc(j('ldbc-snb-interactive-v2'), 'ldbc-snb-interactive-v2', 'cypher/queries/*.cypher')
    ldbc(j('ldbc-snb-bi'), 'ldbc-snb-bi', 'neo4j/queries/*.cypher', 'neo4j/dml/*.cypher')
    cypherdsl(j('cypher-dsl'))
    frontend(j('opencypher-front-end'))
    langsupport(j('cypher-language-support'))
    age(j('apache-age'))
    kuzu(j('kuzu'))
    pycypher(j('pycypher'))
    shopify(j('shopify-cypher-parser'))
    transpiler(j('opencypher-transpiler'))
    text2cypher(j('text2cypher'))

if __name__ == '__main__':
    main()
