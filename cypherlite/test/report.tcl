# 2026 December 4
#
# Test result collection and reporting for the Cypherlite test runner.
#
# report::add SUITE ID CHAPTER TITLE STATUS REASON
#     record one test result (STATUS is PASS or FAIL) and print it
# report::markdown
#     return a Markdown report listing every test and whether it passed
# report::counts SUITE
#     return {passed failed}

namespace eval report {
  variable results {}
}

proc report::add {suite id chapter title status reason {category ""}} {
  variable results
  lappend results [list $suite $id $chapter $title $status $reason $category]
  if {[string match parse/* $suite]} return   ;# a second view of corpus/*
  set label [expr {$title ne "" ? "$chapter: $title" : $chapter}]
  puts [format "%-4s  %-28s %s" $status $id $label]
  if {$status ne "PASS" && $reason ne ""} {
    puts "      -> [string range $reason 0 400]"
  }
  flush stdout
}

proc report::counts {suite} {
  variable results
  set pass 0; set fail 0
  foreach r $results {
    if {[lindex $r 0] ne $suite} continue
    if {[lindex $r 4] eq "PASS"} { incr pass } else { incr fail }
  }
  return [list $pass $fail]
}

proc report::MdEscape {s {max 300}} {
  set s [string map {| \\| \n " " \r ""} $s]
  if {[string length $s] > $max} {
    set s [expr {$max > 3 ? "[string range $s 0 [expr {$max - 4}]]..." : ""}]
  }
  return $s
}

proc report::Get {arr k} {
  upvar 1 $arr a
  return [expr {[info exists a($k)] ? $a($k) : 0}]
}

proc report::pct {p n} {
  if {$n == 0} { return "–" }
  set rounded [format %.1f [expr {100.0 * $p / $n}]]
  if {$rounded eq "100.0" && $p < $n} { return ">99.9%" }
  if {$rounded eq "0.0" && $p > 0} { return "<0.1%" }
  return "$rounded%"
}

# Markdown tables of the corpus suites by query category (category.tcl):
# one with every source together, one with a column per source. Sources
# with queries.txt report how many queries parse and compile; sources run
# for results (the Neo4j manual) report how many give the right result.
# Returns "" if SUITES has no corpus suites.
proc report::categories {suites} {
  variable results
  set checked {}   ;# corpus/<x> suites that also have parse/<x>
  set run {}       ;# corpus/<x> suites run for results
  foreach s $suites {
    if {![string match corpus/* $s]} continue
    if {"parse/[string range $s 7 end]" in $suites} { lappend checked $s } else { lappend run $s }
  }
  if {![llength $checked] && ![llength $run]} { return "" }

  # n(suite,category) and p(suite,category); suite "*" sums the checked ones.
  array set n {}; array set p {}
  set cats {}
  foreach r $results {
    lassign $r s id ch title status reason cat
    if {$s ni $checked && $s ni $run && ![string match parse/* $s]} continue
    if {[string match parse/* $s] && "corpus/[string range $s 6 end]" ni $checked} continue
    if {$cat eq ""} { set cat Other }
    if {$cat ni $cats} { lappend cats $cat }
    set keys [list "$s,$cat" "$s,*"]
    if {$s in $checked} { lappend keys "*,$cat" "*,*" }
    if {[string match parse/* $s]} { lappend keys "parse,$cat" "parse,*" }
    if {$s in $run} { lappend keys "run,$cat" "run,*" }
    foreach k $keys {
      if {![info exists n($k)]} { set n($k) 0; set p($k) 0 }
      incr n($k)
      if {$status eq "PASS"} { incr p($k) }
    }
  }
  set order {}
  foreach c [category::all] { if {$c in $cats} { lappend order $c } }
  foreach c $cats { if {$c ni $order} { lappend order $c } }


  set md "## Corpus by query category\n\n"
  append md "Each query is put in one category: the most specific feature it uses, in the order below (see cypherlite/test/category.tcl).\n\n"
  append md "| Category | Queries | Parses | Compiles |"
  if {[llength $run]} { append md " Manual examples | Manual: right result |" }
  append md "\n|---|---:|---:|---:|"
  if {[llength $run]} { append md "---:|---:|" }
  append md "\n"
  foreach c [concat $order *] {
    set q [report::Get n "*,$c"]
    set label [expr {$c eq "*" ? "**All**" : $c}]
    append md "| $label | $q | [report::pct [report::Get p parse,$c] $q] | [report::pct [report::Get p *,$c] $q] |"
    if {[llength $run]} {
      set m [report::Get n "run,$c"]
      append md " $m | [report::pct [report::Get p run,$c] $m] |"
    }
    append md "\n"
  }
  append md "\n"

  set cols [concat $checked $run]
  append md "## Corpus by query category and source\n\n"
  append md "Queries that compile (for the Neo4j manual: examples that give the manual's result), as a percentage of the queries in that category; the number of queries is in brackets.\n\n"
  append md "| Category |"
  foreach s $cols { append md " [string range $s 7 end] |" }
  append md "\n|---|"
  foreach s $cols { append md "---:|" }
  append md "\n"
  foreach c [concat $order *] {
    append md "| [expr {$c eq {*} ? {**All**} : $c}] |"
    foreach s $cols {
      set k "$s,$c"
      set q [report::Get n $k]
      append md [expr {$q ? " [report::pct [report::Get p $k] $q] ($q) |" : " |"}]
    }
    append md "\n"
  }
  append md "\n"
  return $md
}

# Corpus suites list only their failures (they have thousands of tests);
# with full 0, suites list no tests at all, only their counts.
proc report::markdown {suites {maxDetail 300} {full 1}} {
  variable results
  set md "# Cypherlite test report\n\n"
  append md "| Suite | Passed | Failed | Total | Passing |\n|---|---:|---:|---:|---:|\n"
  foreach suite $suites {
    lassign [report::counts $suite] p f
    set total [expr {$p + $f}]
    append md "| $suite | $p | $f | $total | [report::pct $p $total] |\n"
  }
  append md "\n"
  append md [report::categories $suites]

  foreach suite $suites {
    lassign [report::counts $suite] p f
    append md "## $suite:$p of [expr {$p + $f}] passed\n\n"

    # Per-chapter summary.
    set chapters {}
    foreach r $results {
      if {[lindex $r 0] ne $suite} continue
      set ch [lindex $r 2]
      if {![dict exists $chapters $ch]} { dict set chapters $ch {0 0} }
      lassign [dict get $chapters $ch] cp cf
      if {[lindex $r 4] eq "PASS"} { incr cp } else { incr cf }
      dict set chapters $ch [list $cp $cf]
    }
    if {[dict size $chapters] > 1} {
      append md "| Chapter | Passed | Failed |\n|---|---:|---:|\n"
      dict for {ch c} $chapters {
        append md "| [report::MdEscape $ch] | [lindex $c 0] | [lindex $c 1] |\n"
      }
      append md "\n"
    }

    if {!$full} continue
    set failuresOnly [regexp {^(corpus|parse)/} $suite]
    if {$failuresOnly} { append md "Failed tests:\n\n" }
    append md "| Result | Test | Chapter | Example | Details |\n|---|---|---|---|---|\n"
    foreach r $results {
      lassign $r s id ch title status reason
      if {$s ne $suite} continue
      if {$failuresOnly && $status eq "PASS"} continue
      set mark [expr {$status eq "PASS" ? "✅ pass" : "❌ fail"}]
      append md "| $mark | `$id` | [report::MdEscape $ch] | [report::MdEscape $title] | [report::MdEscape $reason $maxDetail] |\n"
    }
    append md "\n"
  }
  return $md
}
