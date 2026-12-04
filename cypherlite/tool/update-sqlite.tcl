#!/usr/bin/env tclsh
#
# Replace sqlite/ with an exact copy of an upstream SQLite version.
#
#   tclsh cypherlite/tool/update-sqlite.tcl ?REF? ?REPOSITORY?
#
#   REF         tag, branch or commit to import. Default: master.
#               Release tags look like version-3.55.0.
#   REPOSITORY  git URL or path to fetch from.
#               Default: https://github.com/sqlite/sqlite.git
#
# Git copies upstream's tree object as-is, so file contents, line endings
# and executable bits match upstream exactly. The new tree is staged but
# not committed. Afterwards rebuild and test, then commit:
#
#   make clean test                            (Windows: nmake /f Makefile.msc clean test)
#   git commit -m "Update SQLite to <version>"
#
# The script refuses to run if sqlite/ has uncommitted changes, since
# sqlite/ is meant to stay identical to upstream.

set ref  [expr {[llength $argv] >= 1 ? [lindex $argv 0] : "master"}]
set repo [expr {[llength $argv] >= 2 ? [lindex $argv 1] : "https://github.com/sqlite/sqlite.git"}]

set root [file dirname [file dirname [file dirname [file normalize [info script]]]]]
cd $root
if {![file exists sqlite/VERSION] || ![file isdirectory cypherlite]} {
  puts stderr "update-sqlite: $root does not look like the Cypherlite repository"
  exit 1
}

proc git {args} {
  return [exec git {*}$args 2>@stderr]
}

if {[string trim [git status --porcelain -- sqlite]] ne ""} {
  puts stderr "update-sqlite: sqlite/ has uncommitted changes; commit or discard them first"
  exit 1
}

set oldVersion [string trim [git show HEAD:sqlite/VERSION]]

puts "Fetching $ref from $repo ..."
git fetch --depth 1 --no-tags $repo $ref
set commit [git rev-parse FETCH_HEAD]

# Swap the staged tree for upstream's, then make the working files match it:
# checkout writes every upstream file, and clean removes files that upstream
# no longer has (they became untracked). Letting git do this, rather than
# deleting the directory, is safe even if a tool briefly holds a file open.
git rm -r -q --cached sqlite
git read-tree --prefix=sqlite/ FETCH_HEAD
git checkout -f -- sqlite
git clean -fdq -- sqlite

set newVersion [string trim [git show :sqlite/VERSION]]
set tree [git write-tree --prefix=sqlite/]
if {$tree ne [git rev-parse "$commit^{tree}"]} {
  puts stderr "update-sqlite: staged sqlite/ does not match upstream $commit"
  exit 1
}

puts "sqlite/ now matches upstream $commit (SQLite $newVersion; was $oldVersion)."
puts "The change is staged, not committed. Next:"
puts "  make clean test        (Windows: nmake /f Makefile.msc clean test)"
puts "  git commit -m \"Update SQLite to $newVersion ([string range $commit 0 9])\""
