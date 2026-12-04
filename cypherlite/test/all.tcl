# 2026 December 4
#
# Run the Cypherlite test suites against a cypherlite shell.
#
#   tclsh cypherlite/test/all.tcl ?-suite core|opencypher9|all? ?-report FILE? ?-strict? SHELL
#
# Suites:
#   core         cypherlite/test/*.test scripts (SQLite-style Tcl tests)
#   opencypher9  every example from the openCypher 9 reference
#                (cypherlite/test/opencypher9/)
#
# Every test prints one PASS/FAIL line. A Markdown report listing each test
# is written to FILE (default: test-report.md next to SHELL) and, when run
# under GitHub Actions, appended to the job summary.
#
# Exit status is 1 if any core test fails. openCypher 9 failures are reported
# but only affect the exit status with -strict, because that suite tracks
# progress towards full openCypher support.

set suite all
set reportFile ""
set strict 0
set shell ""
for {set i 0} {$i < [llength $argv]} {incr i} {
  set a [lindex $argv $i]
  switch -- $a {
    -suite  { set suite [lindex $argv [incr i]] }
    -report { set reportFile [lindex $argv [incr i]] }
    -strict { set strict 1 }
    default { set shell $a }
  }
}
if {$shell eq "" || $suite ni {core opencypher9 all}} {
  puts stderr "usage: tclsh [info script] ?-suite core|opencypher9|all? ?-report FILE? ?-strict? SHELL"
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
if {$suite in {core all}} {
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
if {$suite in {opencypher9 all}} {
  lappend suites opencypher9
  source [file join $testdir opencypher9.tcl]
  puts "=== openCypher 9 example suite"
  file delete -force $workdir
  file mkdir $workdir
  oc9::run $shell [file join $testdir opencypher9] $workdir
}

set md [report::markdown $suites]
set fd [open $reportFile w]
fconfigure $fd -encoding utf-8
puts -nonewline $fd $md
close $fd
if {[info exists ::env(GITHUB_STEP_SUMMARY)] && $::env(GITHUB_STEP_SUMMARY) ne ""} {
  set fd [open $::env(GITHUB_STEP_SUMMARY) a]
  fconfigure $fd -encoding utf-8
  puts $fd $md
  close $fd
}

puts ""
set exitCode 0
foreach s $suites {
  lassign [report::counts $s] p f
  puts [format "%-12s %4d passed, %4d failed, %4d total" $s $p $f [expr {$p + $f}]]
  if {$f > 0 && ($s eq "core" || $strict)} { set exitCode 1 }
}
puts "Report: $reportFile"
exit $exitCode
