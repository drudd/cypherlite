# 2026 December 4
#
# Run the Cypherlite test suites against a cypherlite shell.
#
#   tclsh cypherlite/test/all.tcl ?-suite NAME? ?-filter GLOB? ?-report FILE? ?-strict? SHELL
#
# Suites:
#   core         cypherlite/test/*.test scripts (SQLite-style Tcl tests)
#   opencypher9  every example from the openCypher 9 reference
#                (cypherlite/test/opencypher9/)
#   tck          the openCypher Technology Compatibility Kit
#                (cypherlite/test/tck/)
#   tutorial     every example in docs/tutorial.md and README.md
#   all          all of the above (the default)
#
# NAME may also be a comma-separated list, e.g. -suite core,tutorial.
#
# -filter GLOB limits the tck suite to feature files whose path matches,
# e.g. -filter 'clauses/match/*'.
#
# Every test prints one PASS/FAIL line. A Markdown report listing each test
# is written to FILE (default: test-report.md next to SHELL) and, when run
# under GitHub Actions, appended to the job summary.
#
# Exit status is 1 if any core or tutorial test fails. openCypher 9 and TCK
# failures are reported but only affect the exit status with -strict,
# because those suites track progress towards full openCypher support.

# The shell reads and writes UTF-8; make exec use it on every platform.
encoding system utf-8

set suite all
set reportFile ""
set strict 0
set filter *
set shell ""
for {set i 0} {$i < [llength $argv]} {incr i} {
  set a [lindex $argv $i]
  switch -- $a {
    -suite  { set suite [lindex $argv [incr i]] }
    -report { set reportFile [lindex $argv [incr i]] }
    -strict { set strict 1 }
    -filter { set filter [lindex $argv [incr i]] }
    default { set shell $a }
  }
}
set wanted [split $suite ,]
if {"all" in $wanted} { set wanted {core tutorial opencypher9 tck} }
set badSuite 0
foreach w $wanted { if {$w ni {core opencypher9 tck tutorial}} { set badSuite 1 } }
if {$shell eq "" || $badSuite} {
  puts stderr "usage: tclsh [info script] ?-suite core|opencypher9|tck|tutorial|all? ?-filter GLOB? ?-report FILE? ?-strict? SHELL"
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
source [file join $testdir json.tcl]
source [file join $testdir values.tcl]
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
}

set md [report::markdown $suites]
set fd [open $reportFile w]
fconfigure $fd -encoding utf-8
puts -nonewline $fd $md
close $fd
if {[info exists ::env(GITHUB_STEP_SUMMARY)] && $::env(GITHUB_STEP_SUMMARY) ne ""} {
  # GitHub limits a job summary to 1 MiB. Keep every test listed, but
  # shorten the failure details if needed; the report file has them all.
  set summary $md
  foreach width {120 60 0} {
    if {[string length [encoding convertto utf-8 $summary]] < 900000} break
    set summary [report::markdown $suites $width]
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
  puts [format "%-12s %4d passed, %4d failed, %4d total" $s $p $f [expr {$p + $f}]]
  if {$f > 0 && ($s in {core tutorial} || $strict)} { set exitCode 1 }
}
puts "Report: $reportFile"
exit $exitCode
