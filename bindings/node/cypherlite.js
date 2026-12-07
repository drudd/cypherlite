'use strict';
/*
 * Cypherlite for Node.js: run Cypher and SQL on a SQLite database.
 *
 * A dependency-free binding that runs the cypherlite command-line shell
 * (one process per call) in JSON output mode, so it needs only Node itself.
 * For heavy use from Node, load the Cypherlite shared library with an FFI
 * package instead (see the README).
 *
 *   const cypherlite = require('./cypherlite');
 *   const db = cypherlite.open('graph.db');
 *   db.query("CREATE (:Person {name: $name})", { name: 'Ada' });
 *   const rows = db.query("MATCH (p:Person) RETURN p.name AS name");
 *   // [ { name: 'Ada' } ]
 *
 * Values come back as JavaScript values: booleans, lists, maps, nodes,
 * relationships and paths (JSON text from Cypherlite) are decoded.
 *
 * The shell is found through the CYPHERLITE_SHELL environment variable, next
 * to this file (as in a release archive), or in build/cypherlite/ of the
 * repository this file lives in.
 */
const { spawnSync } = require('child_process');
const fs = require('fs');
const path = require('path');

class CypherliteError extends Error {}

function findShell() {
  if (process.env.CYPHERLITE_SHELL) return process.env.CYPHERLITE_SHELL;
  const build = path.join(__dirname, '..', '..', 'build', 'cypherlite');
  for (const folder of [__dirname, build]) {
    for (const name of ['cypherlite', 'cypherlite.exe']) {
      const candidate = path.join(folder, name);
      if (fs.existsSync(candidate) && fs.statSync(candidate).isFile()) return candidate;
    }
  }
  throw new CypherliteError('cannot find the cypherlite shell; set CYPHERLITE_SHELL');
}

/* A parameter value as an SQL literal for the shell's .parameter set. */
function sqlLiteral(value) {
  if (value === null || value === undefined) return 'NULL';
  if (typeof value === 'boolean') return value ? '1' : '0';
  if (typeof value === 'number') {
    if (!Number.isFinite(value)) throw new CypherliteError('cannot pass ' + value);
    return Number.isInteger(value) ? String(value) : value.toPrecision(17);
  }
  if (typeof value === 'object') value = JSON.stringify(value);  // lists and maps as JSON
  /* As char(code points): no quotes or spaces, which the shell's dot-command
   * argument parser would split on. */
  const codes = Array.from(String(value), ch => ch.codePointAt(0));
  return codes.length ? 'char(' + codes.join(',') + ')' : "''";
}

function decodeJson(obj) {
  if (Array.isArray(obj)) return obj.map(decodeJson);
  if (obj !== null && typeof obj === 'object') {
    const keys = Object.keys(obj);
    if (keys.length === 1 && keys[0] === '_nan') return NaN;
    if (keys.length === 1 && keys[0] === '_temporal' && typeof obj._temporal === 'string') return obj._temporal;
    const out = {};
    for (const k of keys) out[k] = decodeJson(obj[k]);
    return out;
  }
  return obj;
}

/* JSON text from Cypherlite (lists, maps, nodes, booleans, NaN) as JavaScript. */
function decode(value) {
  if (typeof value !== 'string') return value;
  if (value === 'true') return true;
  if (value === 'false') return false;
  if (value === 'NaN') return NaN;
  const c = value[0];
  if (c === '[' || c === '{') {
    try { return decodeJson(JSON.parse(value)); } catch (e) { return value; }
  }
  return value;
}

class Database {
  constructor(file, options = {}) {
    this.file = file;
    this.shell = options.shell || findShell();
  }

  /* Run one or more statements; return the rows of the last one that
   * returns rows, as objects keyed by column name. */
  query(text, params = {}) {
    /* -safe: the shell refuses the SQL functions and dot-commands that
     * reach outside the database (writefile(), .shell, ATTACH, ...), so
     * query text, which may be plain SQL, cannot use them either. */
    const args = [this.file, '-safe', '-json', '-bail', '-cmd', '.parameter init'];
    for (const [name, value] of Object.entries(params)) {
      /* The name goes into a dot-command as is (the value is encoded), so
       * a quote in it could end the command early and run SQL. */
      if (!/^(?:[A-Za-z_][A-Za-z0-9_]*|[0-9]+)$/.test(name)) {
        throw new CypherliteError(`invalid parameter name: ${JSON.stringify(name)}`);
      }
      args.push('-cmd', `.parameter set $${name} ${sqlLiteral(value)}`);
    }
    /* The shell reads an argument that starts with '.' as a dot-command
     * (.shell runs a program), one that starts with '-' as an option, and
     * one that names a .sql or .txt file as a script to run. A leading
     * newline keeps the text a query; SQL and Cypher ignore it. */
    args.push('\n' + text);
    const r = spawnSync(this.shell, args, { encoding: 'utf8', maxBuffer: 1 << 30 });
    if (r.error) throw r.error;
    if (r.status !== 0) {
      const msg = (r.stderr || r.stdout || 'cypherlite failed').trim()
        .replace(/^(Parse error|Runtime error|Error)( near line \d+)?: /, '')
        .split('\n')[0];
      throw new CypherliteError(msg);
    }
    /* The shell prints one JSON array per statement that returns rows. */
    const out = r.stdout.trim();
    if (out === '') return [];
    const arrays = out.split(/\]\s*\n\s*\[/);
    const last = arrays.length > 1 ? '[' + arrays[arrays.length - 1] : arrays[0];
    return JSON.parse(last).map(row => {
      const o = {};
      for (const [k, v] of Object.entries(row)) o[k] = decode(v);
      return o;
    });
  }
}

module.exports = {
  open: (file, options) => new Database(file, options),
  Database,
  CypherliteError,
};
