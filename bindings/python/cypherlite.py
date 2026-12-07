"""
Cypherlite for Python: run Cypher and SQL on a SQLite database.

A small, dependency-free binding that loads the Cypherlite shared library
(libcypherlite.so, libcypherlite.dylib or cypherlite.dll) with ctypes and
uses the SQLite C API it exports.

    import cypherlite
    db = cypherlite.connect("graph.db")
    db.execute("CREATE (:Person {name: $name, age: $age})", {"name": "Ada", "age": 36})
    for row in db.execute("MATCH (p:Person) RETURN p.name AS name, p.age AS age"):
        print(row["name"], row["age"])
    db.close()

Cypher values come back as Python values: integers, floats, strings and
None directly; booleans, lists, maps, nodes, relationships and paths
(which Cypherlite returns as JSON text) are decoded, so a node is a dict
with "_id", "_labels" and "_props".

The library is found through the CYPHERLITE_LIB environment variable, next
to this file (as in a release archive), or in build/cypherlite/ of the
repository this file lives in.
"""

import ctypes
import json
import os
import sys

__all__ = ["connect", "Connection", "Row", "Error"]

SQLITE_OK, SQLITE_ROW, SQLITE_DONE = 0, 100, 101
SQLITE_INTEGER, SQLITE_FLOAT, SQLITE_TEXT, SQLITE_BLOB, SQLITE_NULL = 1, 2, 3, 4, 5
SQLITE_OPEN_READWRITE, SQLITE_OPEN_CREATE, SQLITE_OPEN_READONLY = 0x2, 0x4, 0x1
SQLITE_TRANSIENT = ctypes.c_void_p(-1)


class Error(Exception):
    """An error from Cypherlite, e.g. "SyntaxError: Variable `x` not defined"."""


def _find_library():
    path = os.environ.get("CYPHERLITE_LIB")
    if path:
        return path
    here = os.path.dirname(os.path.abspath(__file__))
    build = os.path.join(here, "..", "..", "build", "cypherlite")
    names = {"win32": ["cypherlite.dll"], "darwin": ["libcypherlite.dylib"]}.get(
        sys.platform, ["libcypherlite.so"])
    for folder in (here, build):
        for name in names:
            candidate = os.path.normpath(os.path.join(folder, name))
            if os.path.exists(candidate):
                return candidate
    raise Error("cannot find the Cypherlite library; set CYPHERLITE_LIB")


_lib = None


def _library():
    global _lib
    if _lib is not None:
        return _lib
    lib = ctypes.CDLL(_find_library())
    vp, cp, ci, i64 = ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_int64
    sigs = {
        "sqlite3_open_v2": (ci, [cp, ctypes.POINTER(vp), ci, cp]),
        "sqlite3_close_v2": (ci, [vp]),
        "sqlite3_errmsg": (cp, [vp]),
        "sqlite3_prepare_v2": (ci, [vp, cp, ci, ctypes.POINTER(vp), ctypes.POINTER(vp)]),
        "sqlite3_step": (ci, [vp]),
        "sqlite3_finalize": (ci, [vp]),
        "sqlite3_column_count": (ci, [vp]),
        "sqlite3_column_name": (cp, [vp, ci]),
        "sqlite3_column_type": (ci, [vp, ci]),
        "sqlite3_column_int64": (i64, [vp, ci]),
        "sqlite3_column_double": (ctypes.c_double, [vp, ci]),
        "sqlite3_column_text": (vp, [vp, ci]),
        "sqlite3_column_bytes": (ci, [vp, ci]),
        "sqlite3_column_blob": (vp, [vp, ci]),
        "sqlite3_bind_parameter_count": (ci, [vp]),
        "sqlite3_bind_parameter_name": (cp, [vp, ci]),
        "sqlite3_bind_null": (ci, [vp, ci]),
        "sqlite3_bind_int64": (ci, [vp, ci, i64]),
        "sqlite3_bind_double": (ci, [vp, ci, ctypes.c_double]),
        "sqlite3_bind_text": (ci, [vp, ci, cp, ci, vp]),
        "sqlite3_bind_blob": (ci, [vp, ci, cp, ci, vp]),
        "sqlite3_libversion": (cp, []),
        "cypherlite_set_import_dir": (ci, [vp, cp]),
    }
    for name, (res, args) in sigs.items():
        fn = getattr(lib, name)
        fn.restype, fn.argtypes = res, args
    _lib = lib
    return lib


def _decode_json(obj):
    if isinstance(obj, dict):
        if len(obj) == 1 and "_nan" in obj:
            return float("nan")
        if len(obj) == 1 and isinstance(obj.get("_temporal"), str):
            return obj["_temporal"]
        return {k: _decode_json(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [_decode_json(v) for v in obj]
    return obj


def _decode(text):
    """JSON text from Cypherlite (lists, maps, nodes, booleans, NaN) as Python."""
    if text in ("true", "false"):
        return text == "true"
    if text == "NaN":
        return float("nan")
    if text[:1] in ("[", "{"):
        try:
            return _decode_json(json.loads(text))
        except ValueError:
            return text
    return text


class Row(tuple):
    """A result row: a tuple that can also be indexed by column name."""

    def __new__(cls, values, columns):
        row = super().__new__(cls, values)
        row._columns = columns
        return row

    def __getitem__(self, key):
        if isinstance(key, str):
            return tuple.__getitem__(self, self._columns.index(key))
        return tuple.__getitem__(self, key)

    def keys(self):
        return list(self._columns)

    def asdict(self):
        return dict(zip(self._columns, self))


class Connection:
    def __init__(self, path, readonly=False):
        lib = _library()
        self._db = ctypes.c_void_p()
        flags = SQLITE_OPEN_READONLY if readonly else SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
        rc = lib.sqlite3_open_v2(os.fsencode(path), ctypes.byref(self._db), flags, None)
        if rc != SQLITE_OK:
            msg = lib.sqlite3_errmsg(self._db).decode("utf-8", "replace")
            lib.sqlite3_close_v2(self._db)
            raise Error(msg)

    def _error(self):
        return Error(_library().sqlite3_errmsg(self._db).decode("utf-8", "replace"))

    def _bind(self, stmt, params):
        lib = _library()
        for i in range(1, lib.sqlite3_bind_parameter_count(stmt) + 1):
            raw = lib.sqlite3_bind_parameter_name(stmt, i)
            name = raw.decode("utf-8")[1:] if raw else str(i)
            if isinstance(params, dict):
                if name not in params:
                    raise Error("missing parameter $" + name)
                value = params[name]
            else:
                value = params[i - 1]
            if value is None:
                rc = lib.sqlite3_bind_null(stmt, i)
            elif isinstance(value, bool):
                rc = lib.sqlite3_bind_int64(stmt, i, 1 if value else 0)
            elif isinstance(value, int):
                rc = lib.sqlite3_bind_int64(stmt, i, value)
            elif isinstance(value, float):
                rc = lib.sqlite3_bind_double(stmt, i, value)
            elif isinstance(value, (bytes, bytearray)):
                data = bytes(value)
                rc = lib.sqlite3_bind_blob(stmt, i, data, len(data), SQLITE_TRANSIENT)
            else:
                if isinstance(value, (list, dict)):
                    value = json.dumps(value)   # lists and maps travel as JSON
                data = str(value).encode("utf-8")
                rc = lib.sqlite3_bind_text(stmt, i, data, len(data), SQLITE_TRANSIENT)
            if rc != SQLITE_OK:
                raise self._error()

    def execute(self, query, params=None):
        """Run one or more statements; return the rows of the last one."""
        lib = _library()
        data = query.encode("utf-8")
        buf = ctypes.create_string_buffer(data)
        base = ctypes.addressof(buf)
        pos = 0
        rows, columns = [], []
        while pos < len(data):
            stmt, tail = ctypes.c_void_p(), ctypes.c_void_p()
            rc = lib.sqlite3_prepare_v2(self._db, ctypes.c_char_p(base + pos), -1,
                                        ctypes.byref(stmt), ctypes.byref(tail))
            if rc != SQLITE_OK:
                raise self._error()
            pos = tail.value - base if tail.value else len(data)
            if not stmt.value:
                continue
            try:
                if params is not None:
                    self._bind(stmt, params)
                n = lib.sqlite3_column_count(stmt)
                columns = [lib.sqlite3_column_name(stmt, i).decode("utf-8") for i in range(n)]
                rows = []
                while True:
                    rc = lib.sqlite3_step(stmt)
                    if rc == SQLITE_DONE:
                        break
                    if rc != SQLITE_ROW:
                        raise self._error()
                    rows.append(Row([self._value(stmt, i) for i in range(n)], columns))
            finally:
                lib.sqlite3_finalize(stmt)
        return rows

    def _value(self, stmt, i):
        lib = _library()
        t = lib.sqlite3_column_type(stmt, i)
        if t == SQLITE_NULL:
            return None
        if t == SQLITE_INTEGER:
            return lib.sqlite3_column_int64(stmt, i)
        if t == SQLITE_FLOAT:
            return lib.sqlite3_column_double(stmt, i)
        if t == SQLITE_BLOB:
            ptr = lib.sqlite3_column_blob(stmt, i)
            return ctypes.string_at(ptr, lib.sqlite3_column_bytes(stmt, i))
        ptr = lib.sqlite3_column_text(stmt, i)
        text = ctypes.string_at(ptr, lib.sqlite3_column_bytes(stmt, i)).decode("utf-8")
        return _decode(text)

    def set_import_dir(self, path):
        """Let LOAD CSV read the files in directory `path` on this connection
        (as file:///name URLs), or turn LOAD CSV off with None. It is off on
        a new connection, and no query can turn it on. If `path` is not a
        directory, this raises Error and LOAD CSV is off, whatever directory
        was set before. (CYPHERLITE_IMPORT_DIR applies to the cypherlite
        shell only, not to this binding.)"""
        if not self._db:
            raise Error("connection is closed")
        arg = None if path is None else os.fsencode(path)
        if _library().cypherlite_set_import_dir(self._db, arg) != SQLITE_OK:
            raise self._error()

    def close(self):
        if self._db:
            _library().sqlite3_close_v2(self._db)
            self._db = None

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()


def connect(path, readonly=False):
    """Open (or create) a database file; ":memory:" for an in-memory one."""
    return Connection(path, readonly)


def version():
    return _library().sqlite3_libversion().decode()
