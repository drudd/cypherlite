# 2026 December 4
#
# Minimal test harness for Cypherlite.
#
# Supports the subset of SQLite's test/tester.tcl that Cypherlite tests use,
# but runs each statement batch through the cypherlite command-line shell
# instead of SQLite's testfixture. That way the tests need only tclsh and a
# built cypherlite executable, with no Tcl development libraries.
#
# Every test script shares one database file, test.db, in the current
# directory, so later tests see the data earlier tests created, as with
# SQLite's harness.
#
# The shell to run is taken from the CYPHERLITE environment variable
# (all.tcl sets it).
#
# Commands provided:
#   execsql SQL                    run SQL, return all result values
#   catchsql SQL                   return {0 RESULT} or {1 ERRORMSG}
#   do_execsql_test NAME SQL EXPECTED
#   do_catchsql_test NAME SQL EXPECTED
#   do_test NAME SCRIPT EXPECTED
#   finish_test
#
# EXPECTED is compared as a Tcl list. As in SQLite's harness, an EXPECTED
# of the form /REGEXP/ is matched as a regular expression and *GLOB* as a
# glob pattern against the result string.

if {![info exists ::env(CYPHERLITE)]} {
  puts stderr "tester.tcl: set the CYPHERLITE environment variable to the cypherlite shell"
  exit 1
}

if {![info exists ::cypherlite_test_state]} {
  set ::cypherlite_test_state 1
  set ::nTest 0
  set ::nErr 0
  set ::failList {}
  file delete -force test.db test.db-journal test.db-wal test.db-shm
}

# Run SQL in the shell. On success return {0 RESULT}, where RESULT is the
# concatenation of every result row; on error return {1 MESSAGE}.
proc cypherlite_run {sql} {
  # Dot-commands must start in column 0; tests may indent them.
  regsub -all -line {^[ \t]+(\.)} $sql {\1} sql
  set script ".mode tcl\n.bail on\n$sql\n;\n"
  set rc [catch {
    exec $::env(CYPHERLITE) -batch test.db << $script 2>@1
  } out]
  set out [string trim $out]
  if {$rc} {
    regsub {^((Parse|Runtime) e|E)rror( near line \d+)?: } $out {} out
    regsub {\n.*$} $out {} out
    return [list 1 $out]
  }
  set result {}
  foreach line [split $out \n] {
    if {[string trim $line] eq ""} continue
    if {[catch {lappend result {*}$line}]} { lappend result $line }
  }
  return [list 0 $result]
}

proc execsql {sql {db db}} {
  lassign [cypherlite_run $sql] rc res
  if {$rc} { error $res }
  return $res
}

proc catchsql {sql {db db}} {
  return [cypherlite_run $sql]
}

proc cypherlite_match {got expected} {
  if {[regexp {^/(.*)/$} $expected -> re]} {
    return [regexp -- $re $got]
  }
  if {[string match {\**\*} $expected] && [string length $expected] > 1} {
    return [string match $expected $got]
  }
  if {[catch {
    set same [expr {[llength $got] == [llength $expected]}]
    if {$same} {
      foreach g $got e $expected {
        if {$g ne $e} { set same 0; break }
      }
    }
  }]} {
    set same [expr {$got eq $expected}]
  }
  return $same
}

proc do_test {name script expected} {
  incr ::nTest
  if {[catch {uplevel #0 $script} got]} {
    set got "ERROR: $got"
  }
  if {[cypherlite_match $got $expected]} {
    set status PASS
    set reason ""
  } else {
    incr ::nErr
    lappend ::failList $name
    set status FAIL
    set reason "expected \[$expected\], got \[$got\]"
  }
  if {[llength [info commands report::add]]} {
    report::add core $name [file rootname [file tail $::argv0]] "" $status $reason
  } else {
    puts [format "%-4s  %s" $status $name]
    if {$reason ne ""} { puts "      -> $reason" }
  }
}

proc do_execsql_test {name sql expected} {
  do_test $name [list execsql $sql] $expected
}

proc do_catchsql_test {name sql expected} {
  do_test $name [list catchsql $sql] $expected
}

proc finish_test {} {
  if {[info exists ::cypherlite_in_all]} return
  puts "$::nErr errors out of $::nTest tests"
  if {$::nErr} {
    puts "Failures: $::failList"
    exit 1
  }
  exit 0
}
