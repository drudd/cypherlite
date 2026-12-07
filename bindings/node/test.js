'use strict';
/* Tests for the Node binding: node --test bindings/node/test.js */
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const cypherlite = require('./cypherlite');

function freshDb() {
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'cypherlite-')), 'test.db');
  return cypherlite.open(file);
}

test('create and match with parameters', () => {
  const db = freshDb();
  db.query('CREATE (:Person {name: $name, age: $age})', { name: "O'Hara", age: 36 });
  const rows = db.query('MATCH (p:Person) RETURN p.name AS name, p.age AS age');
  assert.deepStrictEqual(rows, [{ name: "O'Hara", age: 36 }]);
});

test('values are decoded', () => {
  const db = freshDb();
  const [row] = db.query("RETURN true AS t, [1, 'a', null] AS l, {k: 1.5} AS m, 1 > 2 AS f");
  assert.deepStrictEqual(row, { t: true, l: [1, 'a', null], m: { k: 1.5 }, f: false });
});

test('NaN values are decoded', () => {
  const db = freshDb();
  const [row] = db.query("RETURN 0.0/0.0 AS x, [1.0, 0.0/0.0] AS xs, {v: sqrt(-1)} AS m, isNaN(0.0/0.0) AS ok");
  assert.strictEqual(Number.isNaN(row.x), true);
  assert.strictEqual(row.xs[0], 1);
  assert.strictEqual(Number.isNaN(row.xs[1]), true);
  assert.strictEqual(Number.isNaN(row.m.v), true);
  assert.strictEqual(row.ok, true);
  db.query("CREATE (:Metric {v: 0.0/0.0})");
  const [saved] = db.query("MATCH (m:Metric) RETURN m.v AS v, isNaN(m.v) AS ok");
  assert.strictEqual(Number.isNaN(saved.v), true);
  assert.strictEqual(saved.ok, true);
});

test('numbered Cypher parameters bind by name', () => {
  const db = freshDb();
  assert.deepStrictEqual(db.query('RETURN $12 - $1 AS n', {1: 4, 12: 9}), [{n: 5}]);
  assert.throws(() => db.query('RETURN 1', {'1abc': 2}), /invalid parameter name/);
});

test('lists as parameters', () => {
  const db = freshDb();
  db.query('UNWIND $rows AS row CREATE (:Item {n: row.n})', { rows: [{ n: 1 }, { n: 2 }] });
  assert.deepStrictEqual(db.query('MATCH (i:Item) RETURN sum(i.n) AS s'), [{ s: 3 }]);
});

test('errors', () => {
  const db = freshDb();
  assert.throws(() => db.query('RETURN nosuch'), /SyntaxError: Variable `nosuch` not defined/);
});

/* Neither parameter names nor query text can reach the shell's own commands
 * or the SQL functions it adds (readfile, writefile, ...). */
test('parameter names cannot inject SQL', () => {
  const db = freshDb();
  const dir = path.dirname(db.file);
  const out = path.join(dir, 'pwned.txt');
  const name = `a "writefile('${out}','pwned')||`;
  assert.throws(() => db.query('RETURN 1 AS x', { [name]: 5 }), /invalid parameter name/);
  assert.strictEqual(fs.existsSync(out), false);
  assert.deepStrictEqual(db.query('RETURN $_ok1 AS v', { _ok1: 2 }), [{ v: 2 }]);
});

test('query text is never a shell command or script', () => {
  const db = freshDb();
  const dir = path.dirname(db.file);
  const marker = path.join(dir, 'ran.txt');
  assert.throws(() => db.query(`.shell touch ${marker}`));
  assert.strictEqual(fs.existsSync(marker), false);
  const script = path.join(dir, 'script.sql');
  fs.writeFileSync(script, `CREATE TABLE ran(x);\n`);
  assert.throws(() => db.query(script));
  assert.deepStrictEqual(db.query("MATCH (n) RETURN count(n) AS c"), [{ c: 0 }]);
  assert.throws(() => db.query("SELECT * FROM ran"), /no such table/);
});

test('query text that is plain SQL cannot reach the shell-only functions', () => {
  const db = freshDb();
  const out = path.join(path.dirname(db.file), 'sql-write.txt');
  assert.throws(() => db.query(`SELECT writefile('${out}', 'x')`), /safe mode/);
  assert.strictEqual(fs.existsSync(out), false);
});
