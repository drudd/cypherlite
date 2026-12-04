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

test('lists as parameters', () => {
  const db = freshDb();
  db.query('UNWIND $rows AS row CREATE (:Item {n: row.n})', { rows: [{ n: 1 }, { n: 2 }] });
  assert.deepStrictEqual(db.query('MATCH (i:Item) RETURN sum(i.n) AS s'), [{ s: 3 }]);
});

test('errors', () => {
  const db = freshDb();
  assert.throws(() => db.query('RETURN nosuch'), /SyntaxError: Variable `nosuch` not defined/);
});
