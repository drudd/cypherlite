# 2026 December 4
#
# Canonical values for comparing Cypherlite results with the results printed
# in the openCypher 9 reference.
#
# Both sides are converted to the same tagged form:
#
#   {null}
#   {bool 0|1}
#   {num TEXT}
#   {str TEXT}
#   {list {V ...}}
#   {map {KEY V ...}}            keys sorted
#   {node {map ...}}             a node's properties (ids are not compared)
#   {rel TYPE {map ...}}         a relationship's type and properties
#   {raw TEXT}                   reference text that could not be parsed
#
# values::expected CELL   parse a cell in the reference's display format,
#                         e.g. "Andres", 36, [1,2], {a: 1}, Node[0]{name:"A"},
#                         :KNOWS[0]{since:2012}, <null>
# values::actual JSONVAL  convert a value from the shell's .mode json output
# values::equal A B       compare two canonical values

namespace eval values {}

# ---------------------------------------------------------------------------
# Reference display format
# ---------------------------------------------------------------------------
proc values::expected {cell} {
  set text [string trim $cell]
  set pos 0
  if {[catch {
    set v [values::Disp $text pos]
    values::Ws $text pos
    if {$pos != [string length $text]} { error "trailing text" }
  }]} {
    return [list raw $text]
  }
  return $v
}

proc values::Ws {text posVar} {
  upvar 1 $posVar pos
  while {$pos < [string length $text] && [string is space [string index $text $pos]]} {
    incr pos
  }
}

proc values::Disp {text posVar} {
  upvar 1 $posVar pos
  values::Ws $text pos
  set rest [string range $text $pos end]
  set c [string index $text $pos]

  if {[regexp {\A<null>} $rest m] || [regexp {\Anull\M} $rest m]} {
    incr pos [string length $m]; return {null}
  }
  if {[regexp {\Atrue\M} $rest m]}  { incr pos 4; return {bool 1} }
  if {[regexp {\Afalse\M} $rest m]} { incr pos 5; return {bool 0} }
  if {[regexp {\A[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?} $rest m]} {
    incr pos [string length $m]; return [list num $m]
  }
  if {[regexp {\A(?:NaN|-?Infinity)\M} $rest m]} {
    incr pos [string length $m]; return [list num $m]
  }
  if {$c eq "\"" || $c eq "'"} {
    return [list str [values::QuotedString $text pos $c]]
  }
  if {[regexp {\ANode\[(\d+)\]} $rest m]} {
    incr pos [string length $m]
    set props {map {}}
    values::Ws $text pos
    if {[string index $text $pos] eq "\{"} { set props [values::Map $text pos] }
    return [list node $props]
  }
  if {[regexp {\A:([A-Za-z_`][^\[\s]*)\[(\d+)\]} $rest m type]} {
    incr pos [string length $m]
    set props {map {}}
    values::Ws $text pos
    if {[string index $text $pos] eq "\{"} { set props [values::Map $text pos] }
    return [list rel [string trim $type `] $props]
  }
  if {$c eq "\["} {
    incr pos
    set items {}
    values::Ws $text pos
    if {[string index $text $pos] eq "\]"} { incr pos; return [list list {}] }
    while 1 {
      lappend items [values::Disp $text pos]
      values::Ws $text pos
      set c [string index $text $pos]
      incr pos
      if {$c eq "\]"} break
      if {$c ne ","} { error "expected , or \]" }
    }
    return [list list $items]
  }
  if {$c eq "\{"} {
    return [values::Map $text pos]
  }
  error "cannot parse"
}

proc values::QuotedString {text posVar q} {
  upvar 1 $posVar pos
  incr pos
  set out ""
  while {$pos < [string length $text]} {
    set c [string index $text $pos]
    if {$c eq "\\"} {
      incr pos
      append out [string index $text $pos]
      incr pos
      continue
    }
    if {$c eq $q} { incr pos; return $out }
    append out $c
    incr pos
  }
  error "unterminated string"
}

proc values::Map {text posVar} {
  upvar 1 $posVar pos
  incr pos   ;# skip the opening brace
  set d {}
  values::Ws $text pos
  if {[string index $text $pos] eq "\}"} { incr pos; return [list map {}] }
  while 1 {
    values::Ws $text pos
    set c [string index $text $pos]
    if {$c eq "\"" || $c eq "'"} {
      set key [values::QuotedString $text pos $c]
    } elseif {[regexp -start $pos {\A`[^`]*`|\A[A-Za-z_][A-Za-z0-9_]*} \
                 [string range $text $pos end] key]} {
      incr pos [string length $key]
      set key [string trim $key `]
    } else {
      error "bad map key"
    }
    values::Ws $text pos
    if {[string index $text $pos] ne ":"} { error "expected :" }
    incr pos
    dict set d $key [values::Disp $text pos]
    values::Ws $text pos
    set c [string index $text $pos]
    incr pos
    if {$c eq "\}"} break
    if {$c ne ","} { error "expected , or \}" }
  }
  return [values::SortedMap $d]
}

proc values::SortedMap {d} {
  set out {}
  foreach k [lsort [dict keys $d]] { lappend out $k [dict get $d $k] }
  return [list map $out]
}

# ---------------------------------------------------------------------------
# Shell JSON output
# ---------------------------------------------------------------------------
proc values::actual {jv} {
  switch -- [lindex $jv 0] {
    null { return {null} }
    bool { return $jv }
    num  { return $jv }
    str  {
      set s [lindex $jv 1]
      set t [string trim $s]
      # Cypherlite returns nodes, relationships, lists and maps as JSON text.
      if {[string match "\{*\}" $t] || [string match {\[*\]} $t]} {
        if {![catch {json::parse $t} parsed]} {
          return [values::FromJson $parsed]
        }
      }
      return [list str $s]
    }
    arr - obj { return [values::FromJson $jv] }
  }
}

proc values::FromJson {jv} {
  switch -- [lindex $jv 0] {
    obj {
      set d {}
      foreach {k v} [lindex $jv 1] { dict set d $k $v }
      if {[dict exists $d _labels] && [dict exists $d _props]} {
        return [list node [values::FromJsonMap [dict get $d _props]]]
      }
      if {[dict exists $d _type] && [dict exists $d _props]} {
        return [list rel [lindex [dict get $d _type] 1] \
                    [values::FromJsonMap [dict get $d _props]]]
      }
      return [values::FromJsonMap $jv]
    }
    arr {
      set items {}
      foreach v [lindex $jv 1] { lappend items [values::FromJson $v] }
      return [list list $items]
    }
    default { return $jv }
  }
}

proc values::FromJsonMap {jv} {
  set d {}
  if {[lindex $jv 0] eq "obj"} {
    foreach {k v} [lindex $jv 1] { dict set d $k [values::FromJson $v] }
  }
  return [values::SortedMap $d]
}

# ---------------------------------------------------------------------------
# Comparison
# ---------------------------------------------------------------------------
proc values::equal {a b} {
  set ta [lindex $a 0]
  set tb [lindex $b 0]
  # SQLite has no boolean type: accept 1/0 for true/false.
  if {$ta eq "bool" && $tb eq "num"} { return [values::NumEq [lindex $a 1] [lindex $b 1]] }
  if {$ta eq "num" && $tb eq "bool"} { return [values::NumEq [lindex $a 1] [lindex $b 1]] }
  if {$ta eq "raw" || $tb eq "raw"} {
    return [expr {[values::display $a] eq [values::display $b]}]
  }
  if {$ta ne $tb} { return 0 }
  switch -- $ta {
    null { return 1 }
    bool - str { return [expr {[lindex $a 1] eq [lindex $b 1]}] }
    num  { return [values::NumEq [lindex $a 1] [lindex $b 1]] }
    list {
      set la [lindex $a 1]; set lb [lindex $b 1]
      if {[llength $la] != [llength $lb]} { return 0 }
      foreach x $la y $lb { if {![values::equal $x $y]} { return 0 } }
      return 1
    }
    map {
      set la [lindex $a 1]; set lb [lindex $b 1]
      if {[llength $la] != [llength $lb]} { return 0 }
      foreach {ka va} $la {kb vb} $lb {
        if {$ka ne $kb || ![values::equal $va $vb]} { return 0 }
      }
      return 1
    }
    node { return [values::equal [lindex $a 1] [lindex $b 1]] }
    rel  {
      return [expr {[lindex $a 1] eq [lindex $b 1]
                    && [values::equal [lindex $a 2] [lindex $b 2]]}]
    }
  }
  return 0
}

proc values::NumEq {x y} {
  foreach v {x y} {
    switch -- [set $v] {
      NaN       { set $v nan }
      Infinity  { set $v inf }
      -Infinity { set $v -inf }
    }
  }
  if {$x eq $y} { return 1 }
  if {[catch {expr {double($x)}} dx] || [catch {expr {double($y)}} dy]} { return 0 }
  if {$dx == $dy} { return 1 }
  # The reference prints floats with limited precision.
  set scale [expr {max(abs($dx), abs($dy), 1e-300)}]
  return [expr {abs($dx - $dy) / $scale < 1e-9}]
}

# Render a canonical value in the reference's display style (for reports).
proc values::display {v} {
  switch -- [lindex $v 0] {
    null { return null }
    bool { return [expr {[lindex $v 1] ? "true" : "false"}] }
    num  { return [lindex $v 1] }
    str  { return "\"[lindex $v 1]\"" }
    raw  { return [lindex $v 1] }
    list {
      set parts {}
      foreach x [lindex $v 1] { lappend parts [values::display $x] }
      return "\[[join $parts ", "]\]"
    }
    map {
      set parts {}
      foreach {k x} [lindex $v 1] { lappend parts "$k: [values::display $x]" }
      return "\{[join $parts ", "]\}"
    }
    node { return "Node[values::display [lindex $v 1]]" }
    rel  { return ":[lindex $v 1][values::display [lindex $v 2]]" }
  }
  return $v
}
