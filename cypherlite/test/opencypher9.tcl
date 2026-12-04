# 2026 December 4
#
# Runs the openCypher 9 example suite (cypherlite/test/opencypher9/) against
# a cypherlite shell. Sourced by all.tcl; see opencypher9/README.md for the
# data format.
#
# For every example: start an in-memory database, load the example's graph
# with plain SQL inserts into cypher_nodes / cypher_edges, run the query in
# .mode json, and compare with the reference's result.

namespace eval oc9 {}

proc oc9::sqlquote {s} {
  return "'[string map {' ''} $s]'"
}

# SQL that loads graph GID from the graphs.json document.
proc oc9::graph_sql {graphs gid} {
  set g [json::get $graphs $gid]
  if {[lindex $g 0] ne "obj"} { error "unknown graph \"$gid\"" }
  set sql ""
  foreach n [lindex [json::get $g nodes] 1] {
    set id     [json::plain [json::get $n id]]
    set labels [json::encode [json::get $n labels]]
    set props  [json::get $n properties]
    if {[lindex $props 0] ne "obj"} { set props {obj {}} }
    append sql "INSERT INTO cypher_nodes(id,labels,properties) VALUES($id,[oc9::sqlquote $labels],[oc9::sqlquote [json::encode $props]]);\n"
  }
  foreach r [lindex [json::get $g relationships] 1] {
    set id    [json::plain [json::get $r id]]
    set type  [json::plain [json::get $r type]]
    set start [json::plain [json::get $r start]]
    set end   [json::plain [json::get $r end]]
    set props [json::get $r properties]
    if {[lindex $props 0] ne "obj"} { set props {obj {}} }
    append sql "INSERT INTO cypher_edges(id,src,dst,type,properties) VALUES($id,$start,$end,[oc9::sqlquote $type],[oc9::sqlquote [json::encode $props]]);\n"
  }
  return $sql
}

# A shell parameter value for a JSON parameter.
proc oc9::param_sql {v} {
  switch -- [lindex $v 0] {
    num  { return [lindex $v 1] }
    str  { return [oc9::sqlquote [lindex $v 1]] }
    bool { return [lindex $v 1] }
    null { return NULL }
    default { return [oc9::sqlquote [json::encode $v]] }
  }
}

# Run one example. Returns a dict with keys: error (query error message or
# ""), setupError, rows (list of rows of tagged JSON values), columns,
# before, after ({nodes edges} counts).
proc oc9::execute {shell graphs ex} {
  set counts "SELECT (SELECT count(*) FROM cypher_nodes) || ' ' || (SELECT count(*) FROM cypher_edges);"
  set script ".bail off\n.headers off\n.mode list\n"
  # The first Cypher statement creates Cypherlite's graph tables.
  append script "MATCH (cypherlite_bootstrap) RETURN count(*);\n"
  set gid [json::plain [json::get $ex graph]]
  if {$gid ne ""} {
    append script [oc9::graph_sql $graphs $gid]
  }
  append script ".print @@BEFORE\n$counts\n"
  set params [json::get $ex params]
  if {[lindex $params 0] eq "obj" && [llength [lindex $params 1]]} {
    append script ".parameter init\n"
    foreach {k v} [lindex $params 1] {
      append script ".parameter set \$$k [oc9::param_sql $v]\n"
    }
  }
  append script ".print @@QUERY\n.mode json\n"
  set qstart [expr {[llength [split $script \n]]}]
  set query [string trimright [json::plain [json::get $ex query]]]
  append script "$query\n;\n"
  set qend [expr {[llength [split $script \n]] - 1}]
  append script ".mode list\n.print @@AFTER\n$counts\n"

  set errfile [file join $::oc9::workdir stderr.txt]
  catch {exec -ignorestderr -- $shell -batch << $script 2> $errfile} out
  set fd [open $errfile r]; set err [string trim [read $fd]]; close $fd

  set res [dict create error "" setupError "" rows {} columns {} before {} after {}]
  foreach line [split $err \n] {
    set line [string trim $line]
    if {$line eq "" || ![regexp {(?:error|Error)} $line]} continue
    if {[regexp {near line (\d+)} $line -> lno] && ($lno < $qstart || $lno > $qend)} {
      if {[dict get $res setupError] eq ""} { dict set res setupError $line }
      continue
    }
    if {[dict get $res error] eq ""} {
      regsub {^(Parse|Runtime) error near line \d+: } $line {} line
      regsub {^Error: (near line \d+: )?} $line {} line
      dict set res error $line
    }
  }

  set before ""; set qout ""; set after ""
  regexp {@@BEFORE\n([^\n]*)} $out -> before
  regexp {@@QUERY\n(.*?)@@AFTER} $out -> qout
  regexp {@@AFTER\n([^\n]*)} $out -> after
  dict set res before [string trim $before]
  dict set res after [string trim $after]

  set qout [string trim $qout]
  if {$qout ne ""} {
    # One JSON array per result set; join them if there are several.
    regsub -all {\]\s*\[} $qout {,} qout
    if {[catch {json::parse $qout} doc]} {
      dict set res error "unreadable shell output: [string range $qout 0 200]"
    } else {
      set rows {}
      set cols {}
      foreach rowobj [lindex $doc 1] {
        set row {}
        set cols {}
        foreach {k v} [lindex $rowobj 1] { lappend cols $k; lappend row $v }
        lappend rows $row
      }
      dict set res rows $rows
      dict set res columns $cols
    }
  }
  return $res
}

proc oc9::fmt_row {row} {
  set parts {}
  foreach v $row { lappend parts [values::display $v] }
  return "\[[join $parts ", "]\]"
}

# Compare expected and actual rows. Returns "" if they match, else a reason.
proc oc9::compare_rows {expRows actRows ordered} {
  if {[llength $expRows] != [llength $actRows]} {
    return "expected [llength $expRows] rows, got [llength $actRows]"
  }
  if {$ordered} {
    set i 0
    foreach e $expRows a $actRows {
      incr i
      if {[llength $e] != [llength $a]} {
        return "row $i: expected [llength $e] columns, got [llength $a]"
      }
      foreach x $e y $a {
        if {![values::equal $x $y]} {
          return "row $i: expected [oc9::fmt_row $e], got [oc9::fmt_row $a]"
        }
      }
    }
    return ""
  }
  set unused $actRows
  foreach e $expRows {
    set hit -1
    set j 0
    foreach a $unused {
      if {[llength $a] == [llength $e]} {
        set same 1
        foreach x $e y $a { if {![values::equal $x $y]} { set same 0; break } }
        if {$same} { set hit $j; break }
      }
      incr j
    }
    if {$hit < 0} {
      set got [list]
      foreach a $actRows { lappend got [oc9::fmt_row $a] }
      return "expected row [oc9::fmt_row $e] not found; got [join $got {, }]"
    }
    set unused [lreplace $unused $hit $hit]
  }
  return ""
}

proc oc9::check_stats {stats before after} {
  if {[lindex $stats 0] ne "obj" || ![llength [lindex $stats 1]]} { return "" }
  if {[llength $before] != 2 || [llength $after] != 2} { return "" }
  set s [json::plain $stats]
  set nodeDelta [expr {[lindex $after 0] - [lindex $before 0]}]
  set edgeDelta [expr {[lindex $after 1] - [lindex $before 1]}]
  set wantNodes 0; set wantEdges 0; set checkNodes 0; set checkEdges 0
  foreach {k sign var flag} {
    "Nodes created" 1 wantNodes checkNodes
    "Nodes deleted" -1 wantNodes checkNodes
    "Relationships created" 1 wantEdges checkEdges
    "Relationships deleted" -1 wantEdges checkEdges
  } {
    if {[dict exists $s $k]} {
      incr $var [expr {$sign * [dict get $s $k]}]
      set $flag 1
    }
  }
  if {$checkNodes && $nodeDelta != $wantNodes} {
    return "expected node count to change by $wantNodes, changed by $nodeDelta"
  }
  if {$checkEdges && $edgeDelta != $wantEdges} {
    return "expected relationship count to change by $wantEdges, changed by $edgeDelta"
  }
  return ""
}

# Evaluate one example. Returns {status reason}.
proc oc9::evaluate {shell graphs ex} {
  if {[catch {oc9::execute $shell $graphs $ex} res]} {
    return [list FAIL "harness error: $res"]
  }
  if {[dict get $res setupError] ne ""} {
    return [list FAIL "graph setup failed: [dict get $res setupError]"]
  }
  set expect [json::get $ex expect]
  set kind   [json::plain [json::get $expect kind]]
  set check  [json::plain [json::get $ex check]]
  if {$check eq ""} { set check exact }
  set err [dict get $res error]

  if {$kind eq "error"} {
    if {$err ne ""} { return [list PASS ""] }
    return [list FAIL "expected an error, but the query succeeded"]
  }
  if {$err ne ""} { return [list FAIL "error: $err"] }
  if {$check eq "no-error"} { return [list PASS ""] }

  set why [oc9::check_stats [json::get $expect stats] [dict get $res before] [dict get $res after]]
  if {$why ne ""} { return [list FAIL $why] }

  set actRows {}
  foreach row [dict get $res rows] {
    set r {}
    foreach v $row { lappend r [values::actual $v] }
    lappend actRows $r
  }
  if {$kind eq "empty"} {
    if {[llength $actRows] == 0} { return [list PASS ""] }
    return [list FAIL "expected no rows, got [llength $actRows]"]
  }

  set expRows {}
  foreach row [lindex [json::get $expect rows] 1] {
    set r {}
    foreach cell [lindex $row 1] { lappend r [values::expected [lindex $cell 1]] }
    lappend expRows $r
  }
  if {$check eq "rowcount"} {
    if {[llength $expRows] == [llength $actRows]} { return [list PASS ""] }
    return [list FAIL "expected [llength $expRows] rows, got [llength $actRows]"]
  }

  # Column names (only visible when rows come back).
  set expCols [json::plain [json::get $expect columns]]
  set actCols [dict get $res columns]
  if {[llength $actRows] > 0 && [llength $expCols] > 0} {
    if {[llength $expCols] != [llength $actCols]} {
      return [list FAIL "expected columns [join $expCols {, }]; got [join $actCols {, }]"]
    }
    foreach e $expCols a $actCols {
      if {[string trim $e] ne [string trim $a]} {
        return [list FAIL "expected column \"$e\", got \"$a\""]
      }
    }
  }
  set ordered [json::plain [json::get $expect ordered]]
  set why [oc9::compare_rows $expRows $actRows [string is true -strict $ordered]]
  if {$why ne ""} { return [list FAIL $why] }
  return [list PASS ""]
}

# Run the whole suite. Appends one result per example to ::results as
# {suite id chapter title status reason}.
proc oc9::run {shell dir workdir} {
  set ::oc9::workdir $workdir
  set fd [open [file join $dir examples.json] r]
  fconfigure $fd -encoding utf-8
  set examples [json::get [json::parse [read $fd]] examples]
  close $fd
  set fd [open [file join $dir graphs.json] r]
  fconfigure $fd -encoding utf-8
  set graphs [json::parse [read $fd]]
  close $fd

  foreach ex [lindex $examples 1] {
    set id      [json::plain [json::get $ex id]]
    set chapter [json::plain [json::get $ex chapter]]
    set title   [json::plain [json::get $ex title]]
    lassign [oc9::evaluate $shell $graphs $ex] status reason
    report::add opencypher9 $id $chapter $title $status $reason
  }
}
