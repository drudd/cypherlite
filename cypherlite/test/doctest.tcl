# 2026 December 4
#
# Checks that the examples in Cypherlite's documentation still work.
# Sourced by all.tcl as the "tutorial" suite.
#
# For each Markdown file, every fenced code block tagged `cypher` or `sql` is
# run, in order, in one cypherlite shell session on a fresh database, just
# as a reader following along would. If the block is followed by a block
# tagged `text`, that is the expected output and must match exactly (apart
# from trailing spaces). A block with no `text` block after it must produce
# no output. Put <!-- not-tested --> on the line before a code block to
# leave it out.
#
# Every checked block is one test, named after the file and numbered in
# order, and reported with the heading it appears under.

namespace eval doctest {}

# Returns a list of {heading code expected hasExpected} for one file.
proc doctest::blocks {path} {
  set fd [open $path r]
  fconfigure $fd -encoding utf-8
  set lines [split [read $fd] \n]
  close $fd

  set out {}
  set heading ""
  set skipNext 0
  set n [llength $lines]
  for {set i 0} {$i < $n} {incr i} {
    set line [string trimright [lindex $lines $i] \r]
    if {[regexp {^#{1,6}\s+(.*)$} $line -> h]} { set heading $h; continue }
    if {[string match "*<!-- not-tested -->*" $line]} { set skipNext 1; continue }
    if {![regexp {^```\s*(\S*)\s*$} $line -> lang]} {
      if {[string trim $line] ne ""} { set skipNext 0 }
      continue
    }
    # Read the fenced block.
    set body {}
    for {incr i} {$i < $n} {incr i} {
      set l [string trimright [lindex $lines $i] \r]
      if {[regexp {^```\s*$} $l]} break
      lappend body $l
    }
    if {$lang ni {cypher sql}} { set skipNext 0; continue }
    if {$skipNext} { set skipNext 0; continue }
    # Is the next non-blank line a ```text block?
    set j [expr {$i + 1}]
    while {$j < $n && [string trim [lindex $lines $j]] eq ""} { incr j }
    set expected {}
    set hasExpected 0
    if {$j < $n && [regexp {^```\s*text\s*$} [string trimright [lindex $lines $j] \r]]} {
      set hasExpected 1
      for {set k [expr {$j + 1}]} {$k < $n} {incr k} {
        set l [string trimright [lindex $lines $k] \r]
        if {[regexp {^```\s*$} $l]} break
        lappend expected $l
      }
      set i $k
    }
    lappend out [list $heading [join $body \n] [join $expected \n] $hasExpected]
  }
  return $out
}

proc doctest::normalize {text} {
  set lines {}
  foreach l [split $text \n] { lappend lines [string trimright $l] }
  return [string trim [join $lines \n] \n]
}

# Run all blocks of one file in one shell session and report each block.
proc doctest::run_file {shell path label workdir} {
  set blocks [doctest::blocks $path]
  if {![llength $blocks]} return

  set script ""
  set ranges {}
  set i 0
  foreach b $blocks {
    append script ".print @@DOC$i\n"
    set start [expr {[llength [split $script \n]]}]
    append script "[lindex $b 1]\n"
    lappend ranges [list $start [expr {[llength [split $script \n]] - 1}]]
    incr i
  }
  append script ".print @@DOC$i\n"

  set errfile [file join $workdir stderr.txt]
  file delete -force [file join $workdir doctest.db]
  set cwd [pwd]
  cd $workdir
  catch {exec -ignorestderr -- $shell -batch doctest.db << $script 2> $errfile} out
  cd $cwd
  set fd [open $errfile r]; set err [read $fd]; close $fd

  # Attach each error message (and its continuation lines) to its block.
  set errs [dict create]
  set k -1
  foreach line [split $err \n] {
    if {[regexp {near line (\d+)} $line -> lno]} {
      set k -1
      set j 0
      foreach r $ranges {
        if {$lno >= [lindex $r 0] && $lno <= [lindex $r 1]} { set k $j }
        incr j
      }
    }
    if {$k >= 0} { dict append errs $k "$line\n" }
  }

  set i 0
  foreach b $blocks {
    lassign $b heading code expected hasExpected
    set got ""
    regexp "@@DOC$i\n(.*?)@@DOC[expr {$i + 1}]" $out -> got
    if {[dict exists $errs $i]} { append got [dict get $errs $i] }
    set got [doctest::normalize $got]
    set want [doctest::normalize $expected]
    set id [format "%s-%02d" $label [expr {$i + 1}]]
    set firstLine [lindex [split [string trim $code] \n] 0]
    set title [expr {$heading ne "" ? "$heading: $firstLine" : $firstLine}]
    if {$got eq $want} {
      report::add tutorial $id $label $title PASS ""
    } elseif {!$hasExpected} {
      report::add tutorial $id $label $title FAIL "expected no output, got: [string range $got 0 300]"
    } else {
      report::add tutorial $id $label $title FAIL "expected:\n$want\ngot:\n$got"
    }
    incr i
  }
}

proc doctest::run {shell root workdir} {
  foreach {rel label} {docs/tutorial.md tutorial README.md readme} {
    set path [file join $root $rel]
    if {[file exists $path]} {
      doctest::run_file $shell $path $label $workdir
    }
  }
}
