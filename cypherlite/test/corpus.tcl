# 2026 December 4
#
# The corpus suites: Cypher queries collected from other projects (parsers,
# databases, benchmarks, documentation), see corpus/README.md.
#
# Each corpus/<source>/ holds either
#
#   queries.txt  queries checked with cypher_check() without running them:
#                a case marked "ok" passes if every statement compiles, a
#                case marked "error" passes if Cypherlite rejects it; or
#   features/    Gherkin scenarios with setup, query and expected result,
#                run by the TCK runner (tck.tcl).
#
# Every source is reported as its own suite, named corpus/<source>. For a
# queries.txt source a second suite, parse/<source>, counts the cases whose
# syntax Cypherlite reads (cypher_check(q, 'parse')), whether or not they
# compile: parser test suites hold many queries that are well formed but
# not valid, such as RETURN x with no x defined.

namespace eval corpus {}

# Read queries.txt: a list of {id expect statements}.
proc corpus::read_queries {path} {
  set fd [open $path r]
  fconfigure $fd -encoding utf-8
  set text [read $fd]
  close $fd
  set cases {}
  set cur ""
  set stmts {}
  set buf {}
  foreach line [split $text \n] {
    if {[regexp {^=== (\S+) (ok|error)$} $line -> id expect]} {
      if {$cur ne ""} {
        lappend stmts [join $buf \n]
        lappend cases [list {*}$cur $stmts]
      }
      set cur [list $id $expect]
      set stmts {}
      set buf {}
      continue
    }
    if {$cur eq ""} continue
    if {$line eq "=== ;"} {
      lappend stmts [join $buf \n]
      set buf {}
      continue
    }
    lappend buf $line
  }
  if {$cur ne ""} {
    lappend stmts [join $buf \n]
    lappend cases [list {*}$cur $stmts]
  }
  return $cases
}

proc corpus::sqlquote {s} {
  return "'[string map {' ''} $s]'"
}

# The SQL for one check: the error, or OK, on one line.
proc corpus::checksql {q args} {
  if {[llength $args]} { set call "cypher_check($q, '[lindex $args 0]')" } else { set call "cypher_check($q)" }
  return "ifnull(replace(replace($call, char(13), ' '), char(10), ' '), 'OK')"
}

# Check statements with cypher_check(), in as few shell runs as possible.
# Returns one {compileError parseError} pair per statement ("" for none).
proc corpus::check {shell stmts workdir} {
  set results {}
  set n [llength $stmts]
  set start 0
  while {$start < $n} {
    set script ".bail off\n.headers off\n.mode list\n"
    append script "MATCH (cypherlite_bootstrap) RETURN count(*);\n"
    for {set i $start} {$i < $n} {incr i} {
      set q [corpus::sqlquote [lindex $stmts $i]]
      append script "SELECT '@@' || [corpus::checksql $q] || '@@' || [corpus::checksql $q parse];\n"
    }
    set f [file join $workdir corpus.sql]
    set fd [open $f w]
    fconfigure $fd -encoding utf-8 -translation lf
    puts -nonewline $fd $script
    close $fd
    catch {exec -ignorestderr -- $shell -batch << ".read [string map {\\ /} $f]\n"} out
    set got {}
    foreach line [split $out \n] {
      if {[string match @@* $line]} { lappend got [string range $line 2 end] }
    }
    foreach g $got {
      set i [string last @@ $g]
      set c [string range $g 0 [expr {$i - 1}]]
      set p [string range $g [expr {$i + 2}] end]
      lappend results [list [expr {$c eq "OK" ? "" : $c}] [expr {$p eq "OK" ? "" : $p}]]
    }
    incr start [llength $got]
    if {$start < $n} {
      # The shell stopped early (a crash): blame the next statement, go on.
      set e "the shell stopped while checking this statement"
      lappend results [list $e $e]
      incr start
    }
  }
  return $results
}

proc corpus::title {stmts} {
  set t [regsub -all {\s+} [join $stmts "; "] " "]
  if {[string length $t] > 120} { set t "[string range $t 0 116]..." }
  return $t
}

# PASS/FAIL and the reason for one case, given each statement's error.
proc corpus::outcome {expect errs} {
  set firstErr ""
  foreach e $errs { if {$e ne ""} { set firstErr $e; break } }
  if {$expect eq "ok"} {
    return [list [expr {$firstErr eq "" ? "PASS" : "FAIL"}] $firstErr]
  }
  if {$firstErr ne ""} { return [list PASS ""] }
  return [list FAIL "expected an error, but the query was accepted"]
}

proc corpus::run_queries {shell dir workdir} {
  set name [file tail $dir]
  set cases [corpus::read_queries [file join $dir queries.txt]]
  set all {}
  foreach c $cases { lappend all {*}[lindex $c 2] }
  set res [corpus::check $shell $all $workdir]
  set k 0
  foreach c $cases {
    lassign $c id expect stmts
    set cerrs {}
    set perrs {}
    foreach pr [lrange $res $k [expr {$k + [llength $stmts] - 1}]] {
      lappend cerrs [lindex $pr 0]
      lappend perrs [lindex $pr 1]
    }
    incr k [llength $stmts]
    set title [corpus::title $stmts]
    set cat [category::of $stmts [expr {$expect eq "error"}]]
    lassign [corpus::outcome $expect $cerrs] status reason
    report::add corpus/$name $id $cat $title $status $reason $cat
    lassign [corpus::outcome $expect $perrs] status reason
    report::add parse/$name $id $cat $title $status $reason $cat
  }
}

# Run every corpus source; returns the suite names.
proc corpus::run {shell dir workdir} {
  set suites {}
  foreach src [lsort [glob -directory $dir -types d *]] {
    set name [file tail $src]
    if {[file exists [file join $src queries.txt]]} {
      puts "=== corpus/$name"
      corpus::run_queries $shell $src $workdir
      lappend suites corpus/$name parse/$name
    } elseif {[file isdirectory [file join $src features]]} {
      puts "=== corpus/$name"
      tck::run $shell $src $workdir * corpus/$name
      lappend suites corpus/$name
    }
  }
  return $suites
}
