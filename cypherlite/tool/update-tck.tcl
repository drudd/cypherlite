#!/usr/bin/env tclsh
#
# Replace cypherlite/test/tck/ with the openCypher Technology Compatibility
# Kit (TCK) from upstream.
#
#   tclsh cypherlite/tool/update-tck.tcl ?REF? ?REPOSITORY?
#
#   REF         tag, branch or commit to import. Default: main branch.
#   REPOSITORY  git URL or path. Default: https://github.com/opencypher/openCypher.git
#
# The feature files and named graphs are copied from upstream's tck/
# directory exactly as git stores them (Apache License 2.0; each file keeps
# its license header). The imported commit is recorded in
# cypherlite/test/tck/UPSTREAM. The change is staged, not committed.

set ref  [expr {[llength $argv] >= 1 ? [lindex $argv 0] : "HEAD"}]
set repo [expr {[llength $argv] >= 2 ? [lindex $argv 1] : "https://github.com/opencypher/openCypher.git"}]

set root [file dirname [file dirname [file dirname [file normalize [info script]]]]]
cd $root
if {![file exists sqlite/VERSION] || ![file isdirectory cypherlite]} {
  puts stderr "update-tck: $root does not look like the Cypherlite repository"
  exit 1
}

proc git {args} {
  return [exec git {*}$args 2>@stderr]
}

set dest cypherlite/test/tck
if {[string trim [git status --porcelain -- $dest]] ne ""} {
  puts stderr "update-tck: $dest has uncommitted changes; commit or discard them first"
  exit 1
}

puts "Fetching $ref from $repo ..."
git fetch --depth 1 --no-tags $repo $ref
set commit [git rev-parse FETCH_HEAD]

foreach sub {features graphs} {
  set path $dest/$sub
  if {[string trim [git ls-files -- $path]] ne ""} {
    git rm -r -q --cached -- $path
  }
  git read-tree --prefix=$path/ "FETCH_HEAD:tck/$sub"
  git checkout -f -- $path
  git clean -fdq -- $path
}

set fd [open $dest/UPSTREAM w]
puts $fd "repository: $repo"
puts $fd "commit: $commit"
puts $fd "path: tck/"
close $fd
git add -- $dest/UPSTREAM

set n [llength [split [string trim [git ls-files -- $dest/features]] \n]]
puts "Imported $n TCK files from $commit into $dest (staged, not committed)."
puts "Next: make test-tck   (Windows: nmake /f Makefile.msc test-tck), then commit."
