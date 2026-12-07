#
# Cypherlite build for Linux, macOS and other Unix-like systems (GNU make).
#
#   make               build vanilla SQLite and Cypherlite
#   make sqlite        vanilla SQLite only (build/sqlite/sqlite3)
#   make cypherlite    Cypherlite: build/cypherlite/cypherlite (shell),
#                      libcypherlite.a and libcypherlite.so (.dylib on macOS)
#   make test          build Cypherlite and run all test suites
#   make check         only the suites that must pass (core + tutorial)
#   make test-bindings test the Python and Node.js bindings and the bulk loader
#   make clean         remove the build directory
#
# Requires a C compiler and Tcl (tclsh), as any SQLite build does.
# Everything is built under build/. The sqlite/ directory is used read-only:
# vanilla SQLite is configured and built out-of-tree by SQLite's own build
# system, and Cypherlite is built from the amalgamation that step produces.
#

TOP        := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
BLD        := $(TOP)/build
SQLITE_BLD := $(BLD)/sqlite
CYPHER_BLD := $(BLD)/cypherlite
CYPHER_SRC := $(TOP)/cypherlite/src
CYPHER_TOOL:= $(TOP)/cypherlite/tool
CYPHER_TEST:= $(TOP)/cypherlite/test

TCLSH   ?= tclsh
CC      ?= cc
AR      ?= ar
CFLAGS  ?= -O2
LDLIBS  ?= -lm -lpthread
SQLITE_CONFIGURE_FLAGS ?=

UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Darwin)
  SHLIB_EXT  := dylib
  SHLIB_FLAG := -dynamiclib
else
  SHLIB_EXT  := so
  SHLIB_FLAG := -shared
  LDLIBS     += -ldl
endif

# Compile-time options, matching what SQLite's own build uses for its shell.
CYPHERLITE_OPTS ?= -DSQLITE_THREADSAFE=1 -DSQLITE_MAX_TRIGGER_DEPTH=100 \
  -DSQLITE_ENABLE_FTS3=1 -DSQLITE_ENABLE_FTS4=1 -DSQLITE_ENABLE_FTS5=1 \
  -DSQLITE_ENABLE_RTREE=1 -DSQLITE_ENABLE_GEOPOLY=1 \
  -DSQLITE_ENABLE_STMTVTAB=1 -DSQLITE_ENABLE_DBPAGE_VTAB=1 \
  -DSQLITE_ENABLE_DBSTAT_VTAB=1 -DSQLITE_ENABLE_BYTECODE_VTAB=1 \
  -DSQLITE_ENABLE_CARRAY=1 -DSQLITE_ENABLE_COLUMN_METADATA=1 \
  -DSQLITE_ENABLE_MATH_FUNCTIONS -DSQLITE_ENABLE_PERCENTILE=1 \
  -DSQLITE_DQS=0 -DSQLITE_ENABLE_EXPLAIN_COMMENTS=1 \
  -DSQLITE_ENABLE_OFFSET_SQL_FUNC=1 -DSQLITE_ENABLE_UNKNOWN_SQL_FUNCTION=1 \
  -DSQLITE_ENABLE_STMT_SCANSTATUS=1 -DSQLITE_STRICT_SUBTYPE=1

CYPHER_NAMES := cypher_tokenize cypher_parse cypher_storage cypher_funcs \
                cypher_translate cypher_main cypher_regexp cypher_values cypher_temporal \
                cypher_csv cypher_bfs
CYPHER_OBJ   := $(addprefix $(CYPHER_BLD)/,$(addsuffix .o,$(CYPHER_NAMES)))
CYPHER_PIC   := $(addprefix $(CYPHER_BLD)/,$(addsuffix .pic.o,$(CYPHER_NAMES)))
CYPHER_HDR   := $(CYPHER_SRC)/cypher.h $(CYPHER_SRC)/cypherInt.h

CC_CYPHER = $(CC) $(CFLAGS) $(CYPHERLITE_OPTS) -I$(SQLITE_BLD) -I$(CYPHER_SRC) \
            -I$(TOP)/sqlite/src

.PHONY: all sqlite cypherlite amalgamation test check test-core test-tutorial \
        test-opencypher9 test-tck test-corpus test-bindings clean

all: sqlite cypherlite

# ---------------------------------------------------------------------------
# Vanilla SQLite, built by SQLite's own build system in build/sqlite.
# Also produces the amalgamation (sqlite3.c, sqlite3.h, shell.c).
# ---------------------------------------------------------------------------
$(SQLITE_BLD)/Makefile:
	mkdir -p $(SQLITE_BLD)
	cd $(SQLITE_BLD) && $(TOP)/sqlite/configure --with-tclsh=$$(command -v $(TCLSH)) $(SQLITE_CONFIGURE_FLAGS)

amalgamation: $(SQLITE_BLD)/Makefile
	$(MAKE) -C $(SQLITE_BLD) sqlite3.c shell.c

sqlite: amalgamation
	$(MAKE) -C $(SQLITE_BLD) sqlite3
	@echo "Built $(SQLITE_BLD)/sqlite3"

# ---------------------------------------------------------------------------
# Cypherlite: the SQLite amalgamation plus the Cypher front-end.
# ---------------------------------------------------------------------------
$(CYPHER_BLD)/cypherlite.c: amalgamation $(CYPHER_SRC)/cypher.h $(CYPHER_SRC)/cypher_hook.c $(CYPHER_TOOL)/mkcypherlite.tcl
	mkdir -p $(CYPHER_BLD)
	$(TCLSH) $(CYPHER_TOOL)/mkcypherlite.tcl $(SQLITE_BLD)/sqlite3.c $(CYPHER_SRC) $@.tmp
	if cmp -s $@.tmp $@; then rm -f $@.tmp; else mv -f $@.tmp $@; fi

$(CYPHER_BLD)/cypherlite.o: $(CYPHER_BLD)/cypherlite.c
	$(CC_CYPHER) -c $< -o $@

$(CYPHER_BLD)/cypherlite.pic.o: $(CYPHER_BLD)/cypherlite.c
	$(CC_CYPHER) -fPIC -c $< -o $@

# The shell calls cypherliteShellInit() (cypher_shell.c, linked into the
# shell only) to start up.
$(CYPHER_BLD)/shell.o: $(CYPHER_BLD)/cypherlite.c
	$(CC_CYPHER) -DSQLITE_SHELL_INIT_PROC=cypherliteShellInit -c $(SQLITE_BLD)/shell.c -o $@

$(CYPHER_BLD)/cypher_temporal.o $(CYPHER_BLD)/cypher_temporal.pic.o: $(CYPHER_SRC)/cypher_tzdata.h

$(CYPHER_BLD)/%.o: $(CYPHER_SRC)/%.c $(CYPHER_HDR) $(CYPHER_BLD)/cypherlite.c
	$(CC_CYPHER) -c $< -o $@

$(CYPHER_BLD)/%.pic.o: $(CYPHER_SRC)/%.c $(CYPHER_HDR) $(CYPHER_BLD)/cypherlite.c
	$(CC_CYPHER) -fPIC -c $< -o $@

$(CYPHER_BLD)/cypherlite: $(CYPHER_BLD)/shell.o $(CYPHER_BLD)/cypher_shell.o $(CYPHER_BLD)/cypherlite.o $(CYPHER_OBJ)
	$(CC) $(CFLAGS) -o $@ $^ $(LDLIBS)

$(CYPHER_BLD)/libcypherlite.a: $(CYPHER_BLD)/cypherlite.o $(CYPHER_OBJ)
	rm -f $@
	$(AR) rcs $@ $^

$(CYPHER_BLD)/libcypherlite.$(SHLIB_EXT): $(CYPHER_BLD)/cypherlite.pic.o $(CYPHER_PIC)
	$(CC) $(CFLAGS) $(SHLIB_FLAG) -o $@ $^ $(LDLIBS)

$(CYPHER_BLD)/sqlite3.h: $(CYPHER_BLD)/cypherlite.c
	cp $(SQLITE_BLD)/sqlite3.h $@

cypherlite: $(CYPHER_BLD)/cypherlite $(CYPHER_BLD)/libcypherlite.a \
            $(CYPHER_BLD)/libcypherlite.$(SHLIB_EXT) $(CYPHER_BLD)/sqlite3.h
	@echo "Built $(CYPHER_BLD)/cypherlite, libcypherlite.a, libcypherlite.$(SHLIB_EXT)"

# ---------------------------------------------------------------------------
# Tests. Every suite prints one line per test, and a Markdown report
# listing every test is written to build/cypherlite/test-report.md. Only
# core and tutorial failures fail the build; see the README.
# ---------------------------------------------------------------------------
test: cypherlite
	$(TCLSH) $(CYPHER_TEST)/all.tcl $(CYPHER_BLD)/cypherlite

test-core: cypherlite
	$(TCLSH) $(CYPHER_TEST)/all.tcl -suite core $(CYPHER_BLD)/cypherlite

test-opencypher9: cypherlite
	$(TCLSH) $(CYPHER_TEST)/all.tcl -suite opencypher9 $(CYPHER_BLD)/cypherlite

test-tutorial: cypherlite
	$(TCLSH) $(CYPHER_TEST)/all.tcl -suite tutorial $(CYPHER_BLD)/cypherlite

test-tck: cypherlite
	$(TCLSH) $(CYPHER_TEST)/all.tcl -suite tck $(CYPHER_BLD)/cypherlite

test-corpus: cypherlite
	$(TCLSH) $(CYPHER_TEST)/all.tcl -suite corpus $(CYPHER_BLD)/cypherlite

test-bindings: cypherlite
	python3 $(TOP)/bindings/python/test_cypherlite.py
	python3 $(TOP)/bindings/python/test_import.py
	node --test $(TOP)/bindings/node/test.js

check: cypherlite
	$(TCLSH) $(CYPHER_TEST)/all.tcl -suite core,tutorial $(CYPHER_BLD)/cypherlite

clean:
	rm -rf $(BLD)
