# 2026 December 4
#
# Runs the openCypher Technology Compatibility Kit (cypherlite/test/tck/)
# against a cypherlite shell. Sourced by all.tcl.
#
# The TCK is a set of Cucumber .feature files. Each scenario sets up a graph,
# runs a query and states the expected result, error or side effects. This
# file parses the feature files directly (no Cucumber needed) and checks:
#
#   - result rows, in order or in any order, optionally ignoring the order
#     of elements inside lists, and the column names
#   - expected errors (the error message must start with the expected type,
#     such as "SyntaxError:"; the detail code is not checked)
#   - side effects: +/- nodes, relationships, properties and labels, measured
#     exactly as the TCK defines them, from snapshots taken before and after
#
# Setup queries made only of CREATE clauses with literal values are loaded
# directly with SQL inserts, so a scenario tests the feature it is about
# rather than Cypherlite's CREATE. Other setup queries run through
# Cypherlite; if they fail, the scenario is reported as "setup failed".

namespace eval tck {}

# ---------------------------------------------------------------------------
# Gherkin parsing
# ---------------------------------------------------------------------------

# Split a Gherkin table row into cells, honouring \| \\ and \n escapes.
proc tck::row_cells {line} {
  set line [string trim $line]
  set line [string range $line 1 end]          ;# drop the leading |
  set cells {}
  set cur ""
  set n [string length $line]
  for {set i 0} {$i < $n} {incr i} {
    set c [string index $line $i]
    if {$c eq "\\" && $i + 1 < $n} {
      set d [string index $line [expr {$i + 1}]]
      switch -- $d {
        | { append cur |; incr i; continue }
        n { append cur \n; incr i; continue }
        \\ { append cur \\; incr i; continue }
      }
      append cur $c
      continue
    }
    if {$c eq "|"} {
      lappend cells [string trim $cur]
      set cur ""
      continue
    }
    append cur $c
  }
  return $cells
}

# Parse one feature file. Returns a list of scenario dicts with keys:
# feature, short, number, title, steps (list of {keyword text docstring table}),
# and examples (list of tables, each a list of rows) for outlines.
proc tck::parse_feature {path} {
  set fd [open $path r]
  fconfigure $fd -encoding utf-8
  set lines [split [read $fd] \n]
  close $fd

  set feature ""
  set scenarios {}
  set background {}
  set cur {}
  set inExamples 0
  set n [llength $lines]
  for {set i 0} {$i < $n} {incr i} {
    set raw [lindex $lines $i]
    set line [string trim $raw]
    if {$line eq "" || [string index $line 0] eq "#" || [string index $line 0] eq "@"} continue

    if {[regexp {^Feature:\s*(.*)$} $line -> f]} {
      set feature $f
      continue
    }
    if {[regexp {^Background:} $line]} {
      # Steps shared by every scenario of the feature.
      if {$cur ne {} && ![dict get $cur background]} { lappend scenarios $cur }
      set cur [dict create feature $feature number "" title "" steps {} examples {} background 1]
      set inExamples 0
      continue
    }
    if {[regexp {^Scenario(?: Outline)?:\s*(?:\[(\d+)\]\s*)?(.*)$} $line -> num title]} {
      if {$cur ne {}} {
        if {[dict get $cur background]} {
          set background [dict get $cur steps]
        } else {
          lappend scenarios $cur
        }
      }
      set cur [dict create feature $feature number $num title $title                  steps $background examples {} background 0]
      set inExamples 0
      continue
    }
    if {[regexp {^Examples:} $line]} {
      set inExamples 1
      dict lappend cur examples {}
      continue
    }
    if {[string index $line 0] eq "|"} {
      set cells [tck::row_cells $line]
      if {$inExamples} {
        set ex [dict get $cur examples]
        set last [lindex $ex end]
        lappend last $cells
        dict set cur examples [lreplace $ex end end $last]
      } else {
        set steps [dict get $cur steps]
        set st [lindex $steps end]
        set tbl [lindex $st 3]
        lappend tbl $cells
        dict set cur steps [lreplace $steps end end [lreplace $st 3 3 $tbl]]
      }
      continue
    }
    if {[string range $line 0 2] eq "\"\"\""} {
      # Docstring for the previous step; strip the marker's indentation.
      set indent [expr {[string length $raw] - [string length [string trimleft $raw]]}]
      set doc {}
      for {incr i} {$i < $n} {incr i} {
        set r [lindex $lines $i]
        if {[string trim $r] eq "\"\"\""} break
        if {[string length $r] >= $indent && [string trim [string range $r 0 [expr {$indent - 1}]]] eq ""} {
          set r [string range $r $indent end]
        } else {
          set r [string trimleft $r]
        }
        lappend doc $r
      }
      set steps [dict get $cur steps]
      set st [lindex $steps end]
      dict set cur steps [lreplace $steps end end [lreplace $st 2 2 [join $doc \n]]]
      continue
    }
    if {[regexp {^(Given|When|Then|And|But)\s+(.*)$} $line -> kw text]} {
      if {$cur eq {}} continue
      set inExamples 0
      dict lappend cur steps [list $kw $text "" {}]
      continue
    }
  }
  if {$cur ne {} && ![dict get $cur background]} { lappend scenarios $cur }
  return $scenarios
}

# Substitute <name> placeholders of a Scenario Outline.
proc tck::subst_outline {s map} {
  return [string map $map $s]
}

# Expand outlines into concrete scenarios: list of {suffix steps}.
proc tck::expand {sc} {
  set examples [dict get $sc examples]
  if {![llength $examples]} {
    return [list [list "" [dict get $sc steps]]]
  }
  set out {}
  set k 0
  foreach tbl $examples {
    set header [lindex $tbl 0]
    foreach row [lrange $tbl 1 end] {
      incr k
      set map {}
      foreach h $header v $row { lappend map "<$h>" $v }
      set steps {}
      foreach st [dict get $sc steps] {
        lassign $st kw text doc table
        set t2 {}
        foreach r $table {
          set r2 {}
          foreach c $r { lappend r2 [tck::subst_outline $c $map] }
          lappend t2 $r2
        }
        lappend steps [list $kw [tck::subst_outline $text $map] \
                         [tck::subst_outline $doc $map] $t2]
      }
      lappend out [list ".$k" $steps]
    }
  }
  return $out
}

# ---------------------------------------------------------------------------
# Loading setup graphs
# ---------------------------------------------------------------------------

proc tck::sqlquote {s} {
  return "'[string map {' ''} $s]'"
}

proc tck::Ws {text posVar} {
  upvar 1 $posVar pos
  while {$pos < [string length $text] && [string is space [string index $text $pos]]} {
    incr pos
  }
}

proc tck::Ident {text posVar} {
  upvar 1 $posVar pos
  if {[regexp {\A(`[^`]*`|[A-Za-z_][A-Za-z0-9_]*)} [string range $text $pos end] m]} {
    incr pos [string length $m]
    return [string trim $m `]
  }
  return ""
}

# Properties map in a CREATE pattern -> JSON object text.
proc tck::Props {text posVar} {
  upvar 1 $posVar pos
  tck::Ws $text pos
  if {[string index $text $pos] ne "\{"} { return "\{\}" }
  set v [values::Map $text pos values::Disp]
  return [values::tojson $v]
}

# Convert a setup query made only of CREATE clauses with literal values into
# SQL inserts. Returns "" if the query uses anything else.
proc tck::create_to_sql {query} {
  set text $query
  set pos 0
  set n [string length $text]
  set nodes {}       ;# list of {labelsJson propsJson}
  set rels {}        ;# list of {srcSeq dstSeq type propsJson}
  set vars [dict create]
  if {[catch {
    while 1 {
      tck::Ws $text pos
      if {$pos >= $n} break
      if {![regexp -nocase {\ACREATE\M} [string range $text $pos end] m]} { error "not CREATE" }
      incr pos [string length $m]
      while 1 {
        tck::Ws $text pos
        # Optional path variable: p = (...)
        if {[regexp {\A[A-Za-z_][A-Za-z0-9_]*\s*=\s*} [string range $text $pos end] m]} {
          incr pos [string length $m]
        }
        set prev -1
        set pendingRel {}
        while 1 {
          tck::Ws $text pos
          if {[string index $text $pos] ne "("} { error "expected node" }
          incr pos
          tck::Ws $text pos
          set var [tck::Ident $text pos]
          set labels {}
          while 1 {
            tck::Ws $text pos
            if {[string index $text $pos] ne ":"} break
            incr pos
            tck::Ws $text pos
            set l [tck::Ident $text pos]
            if {$l eq ""} { error "bad label" }
            lappend labels $l
          }
          set props [tck::Props $text pos]
          tck::Ws $text pos
          if {[string index $text $pos] ne ")"} { error "expected )" }
          incr pos
          if {$var ne "" && [dict exists $vars $var]} {
            if {[llength $labels] || $props ne "\{\}"} { error "rebinding" }
            set seq [dict get $vars $var]
          } else {
            set labelsJson "\[[join [lmap l $labels {json::quote $l}] ,]\]"
            lappend nodes [list $labelsJson $props]
            set seq [llength $nodes]
            if {$var ne ""} { dict set vars $var $seq }
          }
          if {$pendingRel ne {}} {
            lassign $pendingRel dir type rprops
            if {$dir eq "out"} {
              lappend rels [list $prev $seq $type $rprops]
            } else {
              lappend rels [list $seq $prev $type $rprops]
            }
            set pendingRel {}
          }
          set prev $seq
          tck::Ws $text pos
          set rest [string range $text $pos end]
          if {[regexp {\A(<?)-\s*\[} $rest m left]} {
            incr pos [string length $m]
            tck::Ws $text pos
            tck::Ident $text pos
            tck::Ws $text pos
            if {[string index $text $pos] ne ":"} { error "relationship needs a type" }
            incr pos
            tck::Ws $text pos
            set type [tck::Ident $text pos]
            if {$type eq ""} { error "bad type" }
            set rprops [tck::Props $text pos]
            tck::Ws $text pos
            if {[string index $text $pos] ne "\]"} { error "expected \]" }
            incr pos
            tck::Ws $text pos
            set rest [string range $text $pos end]
            if {$left eq "<" && [regexp {\A-} $rest]} {
              incr pos
              set pendingRel [list in $type $rprops]
            } elseif {$left eq "" && [regexp {\A->} $rest]} {
              incr pos 2
              set pendingRel [list out $type $rprops]
            } else {
              error "relationship needs one direction"
            }
            continue
          }
          break
        }
        tck::Ws $text pos
        if {[string index $text $pos] eq ","} { incr pos; continue }
        break
      }
    }
  } err]} {
    return ""
  }

  set total [llength $nodes]
  set sql ""
  foreach nd $nodes {
    lassign $nd labelsJson props
    append sql "INSERT INTO cypher_nodes(labels,properties) VALUES([tck::sqlquote $labelsJson],[tck::sqlquote $props]);\n"
  }
  # cypher_nodes uses AUTOINCREMENT: the k'th node inserted above has id
  # max(id) - (total - k).
  foreach r $rels {
    lassign $r s d type props
    set src "(SELECT max(id) FROM cypher_nodes) - [expr {$total - $s}]"
    set dst "(SELECT max(id) FROM cypher_nodes) - [expr {$total - $d}]"
    append sql "INSERT INTO cypher_edges(src,dst,type,properties) VALUES($src,$dst,[tck::sqlquote $type],[tck::sqlquote $props]);\n"
  }
  return $sql
}

# ---------------------------------------------------------------------------
# Running a scenario
# ---------------------------------------------------------------------------

set tck::snapshotSql {
SELECT 'N ' || id FROM cypher_nodes;
SELECT 'R ' || id FROM cypher_edges;
SELECT 'P n' || n.id || ' ' || j.key || ' ' || json_quote(j.value) FROM cypher_nodes n, json_each(n.properties) j;
SELECT 'P r' || e.id || ' ' || j.key || ' ' || json_quote(j.value) FROM cypher_edges e, json_each(e.properties) j;
SELECT DISTINCT 'L ' || j.value FROM cypher_nodes n, json_each(n.labels) j;
}

proc tck::param_sql {v} {
  switch -- [lindex $v 0] {
    null { return NULL }
    bool { return [lindex $v 1] }
    num  {
      set x [lindex $v 1]
      if {$x in {NaN Inf -Inf}} { return NULL }
      return $x
    }
    str  { return [tck::sqlquote [lindex $v 1]] }
    default { return [tck::sqlquote [values::tojson $v]] }
  }
}

# SQL that defines the test procedure of "there exists a procedure NAME
# SIGNATURE:" with a cypher_procedure virtual table: its rows are those of
# the step's table (inputs, then outputs) whose inputs equal the arguments.
proc tck::procedure_sql {name sig table} {
  set nIn 0
  if {[regexp {^\(([^)]*)\)} $sig -> ins] && [string trim $ins] ne ""} {
    set nIn [llength [split $ins ,]]
  }
  set header [lindex $table 0]
  if {[llength $header] == 1 && [string trim [lindex $header 0]] eq ""} { set header {} }
  set nOut [expr {[llength $header] - $nIn}]
  set rows {}
  foreach row [lrange $table 1 end] {
    set cells {}
    foreach c $row { lappend cells [tck::param_sql [values::tck $c]] }
    lappend rows "([join $cells ,])"
  }
  set cols {}
  for {set k 0} {$k < $nOut} {incr k} {
    lappend cols "column[expr {$nIn + $k + 1}] AS \"[lindex $header [expr {$nIn + $k}]]\""
  }
  if {$nOut == 0} { set cols {1} }
  if {[llength $rows] == 0} {
    set body "SELECT [join [lmap c $cols {regsub {^column\d+} $c NULL}] {, }] WHERE 0"
  } else {
    set conds {}
    for {set k 0} {$k < $nIn} {incr k} {
      lappend conds "column[expr {$k + 1}] IS :[lindex $header $k]"
    }
    set body "SELECT [join $cols {, }] FROM (VALUES [join $rows ,])"
    if {[llength $conds]} { append body " WHERE [join $conds { AND }]" }
  }
  return "CREATE VIRTUAL TABLE \"$name\" USING cypher_procedure([tck::sqlquote $sig], [tck::sqlquote $body]);\n"
}

# Build and run the shell script for one scenario.
# Returns {setupError units} where each unit is a dict with keys
# error, rows, columns, before, after.
proc tck::execute {shell steps} {
  set script ".bail off\n.headers off\n.mode list\n"
  append script "MATCH (cypherlite_bootstrap) RETURN count(*);\n"
  set params {}
  set queries {}
  foreach st $steps {
    lassign $st kw text doc table
    if {[regexp {^the (\S+) graph$} $text -> gname]} {
      set f [file join $::tck::dir graphs $gname $gname.cypher]
      set fd [open $f r]; fconfigure $fd -encoding utf-8; set q [read $fd]; close $fd
      set sql [tck::create_to_sql $q]
      if {$sql ne ""} { append script $sql } else { append script "$q\n;\n" }
    } elseif {[regexp {having executed:?$} $text]} {
      set sql [tck::create_to_sql $doc]
      if {$sql ne ""} { append script $sql } else { append script "[string trimright $doc]\n;\n" }
    } elseif {[regexp {^there exists a procedure ([^(\s]+)(\(.*\))\s*:$} $text -> pname psig]} {
      append script [tck::procedure_sql $pname $psig $table]
    } elseif {[regexp {^parameters are:?$} $text]} {
      foreach row $table {
        lappend params [lindex $row 0] [values::tck [lindex $row 1]]
      }
    } elseif {[regexp {^executing (control )?query:?\s*(.*)$} $text -> ctl inline]} {
      set q [expr {$doc ne "" ? $doc : $inline}]
      lappend queries $q
    }
  }
  if {[llength $params]} {
    # Insert the values with SQL: ".parameter set" strips the quotes of
    # a string, so that the string '1' would become the integer 1.
    append script ".parameter init\n"
    foreach {k v} $params {
      append script "REPLACE INTO temp.sqlite_parameters(key,value)\
        VALUES([tck::sqlquote \$$k],[tck::param_sql $v]);\n"
    }
  }
  set ranges {}
  set i 0
  foreach q $queries {
    append script ".mode list\n.print @@B$i\n$::tck::snapshotSql.print @@Q$i\n.mode json\n"
    set qstart [llength [split $script \n]]
    append script "[string trimright $q]\n;\n"
    set qend [expr {[llength [split $script \n]] - 1}]
    lappend ranges [list $qstart $qend]
    append script ".mode list\n.print @@A$i\n$::tck::snapshotSql.print @@E$i\n"
    incr i
  }

  set errfile [file join $::tck::workdir stderr.txt]
  catch {exec -ignorestderr -- $shell -batch << $script 2> $errfile} out
  set fd [open $errfile r]; set err [string trim [read $fd]]; close $fd

  set units {}
  foreach q $queries { lappend units [dict create error "" rows {} columns {} before {} after {}] }
  set setupError ""
  foreach line [split $err \n] {
    set line [string trim $line]
    if {$line eq "" || ![regexp {(?:error|Error)} $line]} continue
    set lno -1
    regexp {near line (\d+)} $line -> lno
    set k -1
    set j 0
    foreach r $ranges {
      if {$lno >= [lindex $r 0] && $lno <= [lindex $r 1]} { set k $j }
      incr j
    }
    if {$k < 0 && $lno >= 0} {
      if {$setupError eq ""} { set setupError $line }
      continue
    }
    if {$k < 0} { set k 0 }
    if {[dict get [lindex $units $k] error] eq ""} {
      regsub {^((Parse|Runtime) e|E)rror near line \d+: } $line {} line
      set u [lindex $units $k]
      dict set u error $line
      lset units $k $u
    }
  }

  for {set i 0} {$i < [llength $queries]} {incr i} {
    set u [lindex $units $i]
    set before ""; set qout ""; set after ""
    regexp "@@B$i\n(.*?)@@Q$i" $out -> before
    regexp "@@Q$i\n(.*?)@@A$i" $out -> qout
    regexp "@@A$i\n(.*?)@@E$i" $out -> after
    dict set u before [split [string trim $before] \n]
    dict set u after [split [string trim $after] \n]
    set qout [string trim $qout]
    if {$qout ne ""} {
      regsub -all {\]\s*\[} $qout {,} qout
      if {[catch {json::parse $qout} doc]} {
        if {[dict get $u error] eq ""} {
          dict set u error "unreadable shell output: [string range $qout 0 200]"
        }
      } else {
        set rows {}
        set cols {}
        foreach rowobj [lindex $doc 1] {
          set row {}
          set cols {}
          foreach {k v} [lindex $rowobj 1] { lappend cols $k; lappend row $v }
          lappend rows $row
        }
        dict set u rows $rows
        dict set u columns $cols
      }
    }
    lset units $i $u
  }
  return [list $setupError $units]
}

# Side effects between two snapshots: dict of +nodes -nodes ... counts.
proc tck::side_effects {before after} {
  set b [dict create]; set a [dict create]
  foreach l $before { if {$l ne ""} { dict set b $l 1 } }
  foreach l $after  { if {$l ne ""} { dict set a $l 1 } }
  set fx [dict create]
  foreach {tag name} {N nodes R relationships P properties L labels} {
    dict set fx +$name 0
    dict set fx -$name 0
  }
  foreach {tag name} {N nodes R relationships P properties L labels} {
    dict for {k _} $a {
      if {[string range $k 0 1] eq "$tag " && ![dict exists $b $k]} { dict incr fx +$name }
    }
    dict for {k _} $b {
      if {[string range $k 0 1] eq "$tag " && ![dict exists $a $k]} { dict incr fx -$name }
    }
  }
  return $fx
}

proc tck::fmt_row {row} {
  set parts {}
  foreach v $row { lappend parts [values::display $v] }
  return "\[[join $parts ", "]\]"
}

proc tck::compare_rows {expRows actRows ordered unorderedLists} {
  if {[llength $expRows] != [llength $actRows]} {
    set got {}
    foreach a [lrange $actRows 0 4] { lappend got [tck::fmt_row $a] }
    set more [expr {[llength $actRows] > 5 ? ", ..." : ""}]
    return "expected [llength $expRows] rows, got [llength $actRows][expr {[llength $got] ? ": [join $got {, }]$more" : ""}]"
  }
  if {$ordered} {
    set i 0
    foreach e $expRows a $actRows {
      incr i
      if {[llength $e] != [llength $a]} {
        return "row $i: expected [llength $e] columns, got [llength $a]"
      }
      foreach x $e y $a {
        if {![values::equal $x $y $unorderedLists]} {
          return "row $i: expected [tck::fmt_row $e], got [tck::fmt_row $a]"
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
        foreach x $e y $a { if {![values::equal $x $y $unorderedLists]} { set same 0; break } }
        if {$same} { set hit $j; break }
      }
      incr j
    }
    if {$hit < 0} {
      set got {}
      foreach a [lrange $actRows 0 4] { lappend got [tck::fmt_row $a] }
      return "expected row [tck::fmt_row $e] not found; got [join $got {, }]"
    }
    set unused [lreplace $unused $hit $hit]
  }
  return ""
}

# Evaluate one expanded scenario. Returns {status reason}.
proc tck::evaluate {shell steps} {
  if {[catch {tck::execute $shell $steps} res]} {
    return [list FAIL "harness error: $res"]
  }
  lassign $res setupError units
  if {$setupError ne ""} {
    return [list FAIL "setup failed: $setupError"]
  }
  if {![llength $units]} {
    return [list FAIL "scenario has no query"]
  }

  # Walk the Then/And steps, attaching each expectation to the query that
  # precedes it.
  set k -1
  set expectError 0
  foreach st $steps {
    lassign $st kw text doc table
    if {[regexp {^executing (control )?query} $text]} {
      incr k
      continue
    }
    if {$k < 0} continue
    set u [lindex $units $k]
    set err [dict get $u error]

    if {[regexp {^an? (\S+) should be raised at (.*?): (.*)$} $text -> etype phase detail]} {
      set expectError 1
      if {$err eq ""} {
        return [list FAIL "expected $etype ($detail), but the query succeeded"]
      }
      # "an Error should be raised" accepts an error of any type.
      if {$etype eq "Error"} continue
      # Cypherlite starts its error messages with the error's type.
      if {![regexp "(^|\\W)$etype:" $err]} {
        return [list FAIL "expected $etype ($detail), got: $err"]
      }
      continue
    }
    if {[regexp {^the query should succeed} $text]} {
      if {$err ne ""} { return [list FAIL "error: $err"] }
      continue
    }
    if {[regexp {^the result should be} $text]} {
      if {$err ne ""} { return [list FAIL "error: $err"] }
      set actRows {}
      foreach row [dict get $u rows] {
        set r {}
        foreach v $row { lappend r [values::actual $v] }
        lappend actRows $r
      }
      if {[regexp {^the result should be empty} $text]} {
        if {[llength $actRows]} {
          set got {}
          foreach a [lrange $actRows 0 4] { lappend got [tck::fmt_row $a] }
          return [list FAIL "expected no rows, got [llength $actRows]: [join $got {, }]"]
        }
        continue
      }
      set ordered [regexp {in order} $text]
      set unorderedLists [regexp {ignoring element order for lists} $text]
      set header [lindex $table 0]
      set expRows {}
      foreach row [lrange $table 1 end] {
        set r {}
        foreach c $row { lappend r [values::tck $c] }
        lappend expRows $r
      }
      set actCols [dict get $u columns]
      if {[llength $actRows] && [llength $header]} {
        if {[llength $header] != [llength $actCols]} {
          return [list FAIL "expected columns [join $header {, }]; got [join $actCols {, }]"]
        }
        foreach e $header a $actCols {
          if {$e ne $a} { return [list FAIL "expected column \"$e\", got \"$a\""] }
        }
      }
      set why [tck::compare_rows $expRows $actRows $ordered $unorderedLists]
      if {$why ne ""} { return [list FAIL $why] }
      continue
    }
    if {[regexp {^no side effects} $text] || [regexp {^the side effects should be} $text]} {
      if {$err ne "" && !$expectError} { return [list FAIL "error: $err"] }
      set fx [tck::side_effects [dict get $u before] [dict get $u after]]
      set want [dict create]
      foreach row $table { dict set want [lindex $row 0] [lindex $row 1] }
      set diffs {}
      dict for {key got} $fx {
        set exp [expr {[dict exists $want $key] ? [dict get $want $key] : 0}]
        if {$exp != $got} { lappend diffs "$key: expected $exp, got $got" }
      }
      if {[llength $diffs]} {
        return [list FAIL "side effects differ: [join $diffs {; }]"]
      }
      continue
    }
  }
  return [list PASS ""]
}

# Run every scenario of every feature file under DIR/features.
proc tck::run {shell dir workdir {filter *} {suite tck}} {
  set ::tck::dir $dir
  set ::tck::workdir $workdir
  set files [lsort [glob -nocomplain -directory [file join $dir features] -types f */*/*.feature */*.feature *.feature]]
  foreach f $files {
    set rel [file join {*}[lrange [file split $f] end-2 end-1]]
    if {![string match $filter "$rel/[file tail $f]"]} continue
    foreach sc [tck::parse_feature $f] {
      set feature [dict get $sc feature]
      set short [lindex [split $feature] 0]
      set num [dict get $sc number]
      set title [dict get $sc title]
      foreach pair [tck::expand $sc] {
        lassign $pair suffix steps
        set id [format "%s-%02d%s" $short [expr {$num eq "" ? 0 : [scan $num %d]}] $suffix]
        lassign [tck::evaluate $shell $steps] status reason
        set cat ""
        if {[llength [info commands ::category::of]]} {
          set queries {}
          set expectError 0
          foreach st $steps {
            lassign $st kw text doc
            if {[regexp {^executing (control )?query} $text]} { lappend queries $doc }
            if {[regexp {should be raised} $text]} { set expectError 1 }
          }
          set cat [::category::of $queries $expectError]
        }
        report::add $suite $id "$rel: $feature" $title $status $reason $cat
      }
    }
  }
}
