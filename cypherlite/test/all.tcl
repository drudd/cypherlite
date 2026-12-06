# 2026 December 4
#
# Run the Cypherlite test suites against a cypherlite shell.
#
#   tclsh cypherlite/test/all.tcl ?-suite NAME? ?-filter GLOB? ?-report FILE?
#                                 ?-strict? ?-update-baseline? ?-metrics FILE?
#                                 ?-tck9 DIR? SHELL
#
# Suites:
#   core         cypherlite/test/*.test scripts (SQLite-style Tcl tests)
#   opencypher9  every example from the openCypher 9 reference
#                (cypherlite/test/opencypher9/)
#   tck          the openCypher Technology Compatibility Kit
#                (cypherlite/test/tck/)
#   tutorial     every example in docs/tutorial.md and README.md
#   corpus       queries collected from other projects: parsers, databases,
#                benchmarks and the Neo4j Cypher Manual
#                (cypherlite/test/corpus/; each source is its own suite,
#                corpus/<source>)
#   all          all of the above (the default)
#
# NAME may also be a comma-separated list, e.g. -suite core,tutorial.
#
# -filter GLOB limits the tck suite to feature files whose path matches,
# e.g. -filter 'clauses/match/*'.
# -tck9 DIR also runs the official openCypher 9 TCK under DIR when running
# the tck suite. Its results are reported separately from the vendored kit.
#
# Every test prints one PASS/FAIL line. A Markdown report listing each test
# is written to FILE (default: test-report.md next to SHELL) and, when run
# under GitHub Actions, appended to the job summary. Corpus results are also
# tabulated by query category (category.tcl); -metrics FILE writes just
# those tables to FILE.
#
# Exit status is 1 if any core or tutorial test fails. openCypher 9, TCK and
# corpus failures are reported but only affect the exit status with -strict,
# because those suites track progress towards full openCypher support.
#
# Those suites are ratcheted instead: baseline.txt records how many of
# their tests passed, and the run fails if fewer pass now, so support can
# grow but not shrink. After an improvement, record the new counts with
# -update-baseline (and commit baseline.txt). A -filter run skips the check.

# The shell reads and writes UTF-8; make exec use it on every platform.
encoding system utf-8

set suite all
set reportFile ""
set strict 0
set filter *
set shell ""
set updateBaseline 0
set metricsFile ""
set tck9Dir ""
for {set i 0} {$i < [llength $argv]} {incr i} {
  set a [lindex $argv $i]
  switch -- $a {
    -suite  { set suite [lindex $argv [incr i]] }
    -report { set reportFile [lindex $argv [incr i]] }
    -strict { set strict 1 }
    -filter { set filter [lindex $argv [incr i]] }
    -update-baseline { set updateBaseline 1 }
    -metrics { set metricsFile [lindex $argv [incr i]] }
    -tck9 { set tck9Dir [file normalize [lindex $argv [incr i]]] }
    default { set shell $a }
  }
}
set wanted [split $suite ,]
if {"all" in $wanted} { set wanted {core tutorial opencypher9 tck corpus} }
set badSuite 0
foreach w $wanted { if {$w ni {core opencypher9 tck tutorial corpus}} { set badSuite 1 } }
if {$shell eq "" || $badSuite} {
  puts stderr "usage: tclsh [info script] ?-suite core|opencypher9|tck|tutorial|corpus|all? ?-filter GLOB? ?-report FILE? ?-tck9 DIR? ?-strict? SHELL"
  exit 1
}
set shell [file normalize $shell]
if {![file exists $shell]} {
  puts stderr "all.tcl: no such file: $shell"
  exit 1
}
set ::env(CYPHERLITE) $shell

set testdir [file normalize [file dirname [info script]]]
set workdir [file join [file dirname $shell] testrun]
if {$reportFile eq ""} {
  set reportFile [file join [file dirname $shell] test-report.md]
}
set reportFile [file normalize $reportFile]
if {$metricsFile ne ""} { set metricsFile [file normalize $metricsFile] }
source [file join $testdir json.tcl]
source [file join $testdir values.tcl]
source [file join $testdir category.tcl]
source [file join $testdir report.tcl]

set suites {}
if {"core" in $wanted} {
  lappend suites core
  set ::cypherlite_in_all 1
  puts "=== core suite"
  foreach testfile [lsort [glob -directory $testdir *.test]] {
    file delete -force $workdir
    file mkdir $workdir
    cd $workdir
    unset -nocomplain ::cypherlite_test_state
    set ::argv0 $testfile
    source $testfile
  }
}
if {"opencypher9" in $wanted} {
  lappend suites opencypher9
  source [file join $testdir opencypher9.tcl]
  puts "=== openCypher 9 example suite"
  file delete -force $workdir
  file mkdir $workdir
  oc9::run $shell [file join $testdir opencypher9] $workdir
}

if {"tutorial" in $wanted} {
  lappend suites tutorial
  source [file join $testdir doctest.tcl]
  puts "=== tutorial suite (docs/tutorial.md, README.md)"
  file delete -force $workdir
  file mkdir $workdir
  doctest::run $shell [file dirname [file dirname $testdir]] $workdir
}

if {"tck" in $wanted} {
  lappend suites tck
  source [file join $testdir tck.tcl]
  puts "=== openCypher TCK suite"
  file delete -force $workdir
  file mkdir $workdir
  tck::run $shell [file join $testdir tck] $workdir $filter
  if {$tck9Dir ne ""} {
    if {![file isdirectory [file join $tck9Dir features]]} {
      error "openCypher 9 TCK features not found under $tck9Dir"
    }
    puts "=== openCypher 9 compatibility suite (M23)"
    lappend suites tck9
    tck::run $shell $tck9Dir $workdir $filter tck9
  }
}

if {"corpus" in $wanted} {
  source [file join $testdir tck.tcl]
  source [file join $testdir corpus.tcl]
  puts "=== corpus suites (cypherlite/test/corpus/)"
  file delete -force $workdir
  file mkdir $workdir
  lappend suites {*}[corpus::run $shell [file join $testdir corpus] $workdir]
}

set md [report::markdown $suites]
if {$metricsFile ne ""} {
  set fd [open $metricsFile w]
  fconfigure $fd -encoding utf-8 -translation lf
  puts -nonewline $fd "# Corpus results by query category

Generated by `tclsh cypherlite/test/all.tcl -suite corpus -metrics FILE SHELL`; see README.md in this folder.

[string map {"## " "### "} [report::categories $suites]]"
  close $fd
}
set fd [open $reportFile w]
fconfigure $fd -encoding utf-8
puts -nonewline $fd $md
close $fd
if {[info exists ::env(GITHUB_STEP_SUMMARY)] && $::env(GITHUB_STEP_SUMMARY) ne ""} {
  # GitHub limits a job summary to 1 MiB. Keep every test listed, but
  # shorten the failure details if needed; the report file has them all.
  set summary $md
  foreach {width full} {120 1 60 1 0 1 0 0} {
    if {[string length [encoding convertto utf-8 $summary]] < 900000} break
    set summary [report::markdown $suites $width $full]
  }
  set fd [open $::env(GITHUB_STEP_SUMMARY) a]
  fconfigure $fd -encoding utf-8
  puts $fd $summary
  close $fd
}

puts ""
set exitCode 0
foreach s $suites {
  lassign [report::counts $s] p f
  set pct [expr {$p + $f ? 100.0 * $p / ($p + $f) : 0}]
  puts [format "%-34s %5d passed, %5d failed, %5d total (%5.1f%%)" $s $p $f [expr {$p + $f}] $pct]
  if {$f > 0 && ($s in {core tutorial} || $strict)} { set exitCode 1 }
}

# The conformance ratchet.
set baselineFile [file join $testdir baseline.txt]
set baseline [dict create]
if {[file exists $baselineFile]} {
  set fd [open $baselineFile r]
  foreach line [split [read $fd] "\n"] {
    if {[regexp {^\s*([\w/-]+)\s+(\d+)\s*$} $line -> name n]} { dict set baseline $name $n }
  }
  close $fd
}
foreach s $suites {
  if {($s ni {opencypher9 tck} && ![regexp {^(corpus|parse)/} $s]) || ($s eq "tck" && $filter ne "*")} continue
  lassign [report::counts $s] p f
  if {$updateBaseline} {
    dict set baseline $s $p
  } elseif {[dict exists $baseline $s] && $p < [dict get $baseline $s]} {
    puts "RATCHET: $s passed $p tests, fewer than the baseline of [dict get $baseline $s] (baseline.txt)"
    set exitCode 1
  }
}
if {$updateBaseline} {
  set fd [open $baselineFile w]
  puts $fd "# Minimum number of passing tests per conformance suite; see all.tcl."
  dict for {name n} $baseline { puts $fd "$name $n" }
  close $fd
  puts "Baseline written to $baselineFile"
}

# Actions consumes the measured counts even when a conformance ratchet fails.
# A partial suite or filtered run cannot supply a public badge.
if {$filter eq "*" && "opencypher9" in $suites && "tck9" in $suites &&
    [info exists ::env(GITHUB_OUTPUT)] && $::env(GITHUB_OUTPUT) ne ""} {
  set outputs {}
  foreach name {opencypher9 tck9} {
    lassign [report::counts $name] passed failed
    set total [expr {$passed + $failed}]
    if {$total == 0} { error "no scenarios measured for $name" }
    lappend outputs "$name=$passed/$total"
  }
  set fd [open $::env(GITHUB_OUTPUT) a]
  fconfigure $fd -encoding utf-8 -translation lf
  puts $fd [join $outputs \n]
  close $fd
}
puts "Report: $reportFile"
exit $exitCode
