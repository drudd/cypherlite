# 2026 December 4
#
# Minimal JSON reader for the Cypherlite test harness (Tcl 8.6 has none
# built in). Values are returned as tagged lists:
#
#   {obj {key1 value1 key2 value2 ...}}   keys in document order
#   {arr {value1 value2 ...}}
#   {str TEXT}
#   {num TEXT}                            number text as written
#   {bool 1} / {bool 0}
#   {null}
#
# json::parse TEXT       parse a complete document
# json::get VALUE KEY..  walk objects by key; returns {null} if missing
# json::plain VALUE      convert to plain Tcl data (dicts, lists, strings)

namespace eval json {}

proc json::parse {text} {
  set pos 0
  set v [json::Value $text pos]
  json::Ws $text pos
  if {$pos != [string length $text]} {
    error "json: trailing data at offset $pos"
  }
  return $v
}

proc json::Ws {text posVar} {
  upvar 1 $posVar pos
  while {$pos < [string length $text] && [string is space [string index $text $pos]]} {
    incr pos
  }
}

proc json::Value {text posVar} {
  upvar 1 $posVar pos
  json::Ws $text pos
  set c [string index $text $pos]
  switch -- $c {
    "\{" {
      incr pos
      set items {}
      json::Ws $text pos
      if {[string index $text $pos] eq "\}"} { incr pos; return [list obj {}] }
      while 1 {
        json::Ws $text pos
        if {[string index $text $pos] ne "\""} { error "json: expected key at offset $pos" }
        set k [lindex [json::Value $text pos] 1]
        json::Ws $text pos
        if {[string index $text $pos] ne ":"} { error "json: expected ':' at offset $pos" }
        incr pos
        lappend items $k [json::Value $text pos]
        json::Ws $text pos
        set c [string index $text $pos]
        incr pos
        if {$c eq "\}"} break
        if {$c ne ","} { error "json: expected ',' or '\}' at offset [expr {$pos-1}]" }
      }
      return [list obj $items]
    }
    "\[" {
      incr pos
      set items {}
      json::Ws $text pos
      if {[string index $text $pos] eq "\]"} { incr pos; return [list arr {}] }
      while 1 {
        lappend items [json::Value $text pos]
        json::Ws $text pos
        set c [string index $text $pos]
        incr pos
        if {$c eq "\]"} break
        if {$c ne ","} { error "json: expected ',' or '\]' at offset [expr {$pos-1}]" }
      }
      return [list arr $items]
    }
    "\"" {
      incr pos
      set out ""
      set n [string length $text]
      while {$pos < $n} {
        set c [string index $text $pos]
        if {$c eq "\""} { incr pos; return [list str $out] }
        if {$c eq "\\"} {
          incr pos
          set e [string index $text $pos]
          switch -- $e {
            n { append out \n }
            t { append out \t }
            r { append out \r }
            b { append out \b }
            f { append out \f }
            u {
              set hex [string range $text [expr {$pos+1}] [expr {$pos+4}]]
              set cp [scan $hex %x]
              incr pos 4
              # Combine UTF-16 surrogate pairs.
              if {$cp >= 0xD800 && $cp <= 0xDBFF
                  && [string range $text [expr {$pos+1}] [expr {$pos+2}]] eq "\\u"} {
                set lo [scan [string range $text [expr {$pos+3}] [expr {$pos+6}]] %x]
                if {$lo >= 0xDC00 && $lo <= 0xDFFF} {
                  set cp [expr {0x10000 + (($cp - 0xD800) << 10) + ($lo - 0xDC00)}]
                  incr pos 6
                }
              }
              append out [format %c $cp]
            }
            default { append out $e }
          }
          incr pos
          continue
        }
        append out $c
        incr pos
      }
      error "json: unterminated string"
    }
    default {
      if {[regexp -start $pos {\A-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?} $text m]} {
        incr pos [string length $m]
        return [list num $m]
      }
      foreach {word val} {true {bool 1} false {bool 0} null {null}} {
        if {[string range $text $pos [expr {$pos + [string length $word] - 1}]] eq $word} {
          incr pos [string length $word]
          return $val
        }
      }
      error "json: unexpected character '[string index $text $pos]' at offset $pos"
    }
  }
}

proc json::get {value args} {
  foreach key $args {
    if {[lindex $value 0] ne "obj"} { return {null} }
    set found {null}
    foreach {k v} [lindex $value 1] {
      if {$k eq $key} { set found $v; break }
    }
    set value $found
  }
  return $value
}

proc json::plain {value} {
  switch -- [lindex $value 0] {
    obj {
      set d {}
      foreach {k v} [lindex $value 1] { dict set d $k [json::plain $v] }
      return $d
    }
    arr {
      set l {}
      foreach v [lindex $value 1] { lappend l [json::plain $v] }
      return $l
    }
    null { return "" }
    default { return [lindex $value 1] }
  }
}

# Encode plain text as a JSON string literal.
proc json::quote {s} {
  set out "\""
  foreach c [split $s ""] {
    switch -- $c {
      "\"" { append out "\\\"" }
      "\\" { append out "\\\\" }
      "\n" { append out "\\n" }
      "\r" { append out "\\r" }
      "\t" { append out "\\t" }
      default {
        if {[scan $c %c] < 0x20} {
          append out [format "\\u%04x" [scan $c %c]]
        } else {
          append out $c
        }
      }
    }
  }
  append out "\""
}

# Encode a tagged value back to JSON text.
proc json::encode {value} {
  switch -- [lindex $value 0] {
    obj {
      set parts {}
      foreach {k v} [lindex $value 1] { lappend parts "[json::quote $k]:[json::encode $v]" }
      return "\{[join $parts ,]\}"
    }
    arr {
      set parts {}
      foreach v [lindex $value 1] { lappend parts [json::encode $v] }
      return "\[[join $parts ,]\]"
    }
    str  { return [json::quote [lindex $value 1]] }
    num  { return [lindex $value 1] }
    bool { return [expr {[lindex $value 1] ? "true" : "false"}] }
    null { return null }
  }
}
