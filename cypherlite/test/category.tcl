# 2026 December 4
#
# Query categories for the corpus suites.
#
# category::of STATEMENTS ?EXPECTERROR?
#     return the one category that best describes a test's query: the most
#     specific feature it uses, in the order of category::rules (a query
#     with a procedure call and a LIMIT is a "Procedure calls" query).
#     A test that expects the query to be rejected is "Invalid queries".
#
# String literals, quoted names and comments are removed before matching,
# so a keyword inside 'a string' does not count.

namespace eval category {
  # {label regexp}, first match wins. Tcl regexps: \y is a word boundary.
  variable rules {
    {{Schema and administration}
      {(^|;)\s*CALL\s+\w+\s*=|(^|;)\s*(DROP|ALTER|SHOW|GRANT|DENY|REVOKE|ATTACH|DETACH|INSTALL|EXPORT|IMPORT|COPY|USE|BEGIN|COMMIT|ROLLBACK|CHECKPOINT)\y|\yCREATE\s+(OR\s+REPLACE\s+)?(\w+\s+){0,2}(INDEX|CONSTRAINT|DATABASE|USER|ROLE|ALIAS|NODE\s+TABLE|REL\s+TABLE|MACRO|SEQUENCE|TYPE|GRAPH)\y}}
    {{Data import (LOAD CSV, LOAD FROM)}
      {\yLOAD\s+(CSV|FROM|WITH)\y}}
    {{Procedure calls}
      {\yCALL\s+[A-Za-z_][\w.]*\s*(\(|\yYIELD\y|$|;)|\yYIELD\y}}
    {{Subqueries (CALL { }, EXISTS { }, COUNT { })}
      {\yCALL\s*(\([^)]*\)\s*)?\{|\y(EXISTS|COUNT|COLLECT)\s*\{}}
    {{UNION}
      {\yUNION\y}}
    {{MERGE}
      {\yMERGE\y}}
    {{DELETE and REMOVE}
      {\y(DELETE|REMOVE)\y}}
    {{SET and FOREACH}
      {\y(SET|FOREACH)\y}}
    {{CREATE}
      {\yCREATE\y}}
    {{Paths and variable-length patterns}
      {\y(shortestPath|allShortestPaths|nodes|relationships)\s*\(|-\[[^\]]*\*[^\]]*\]|-\s*>?\s*(\{\s*\d+\s*(,\s*\d*\s*)?\}|\{\s*,\s*\d+\s*\}|\+)\s*\(|(MATCH|,)\s*\w+\s*=\s*(\(|shortestPath|allShortestPaths)}}
    {{List and pattern comprehensions}
      {\[\s*\w+\s+IN\y|\[\s*(\w+\s*=\s*)?\(|\y(reduce|any|all|none|single)\s*\(}}
    {{UNWIND}
      {\yUNWIND\y}}
    {{Aggregation}
      {\y(count|sum|avg|min|max|collect|stDev|stDevP|percentileCont|percentileDisc)\s*\(}}
    {{WITH (multi-part queries)}
      {\yWITH\y}}
    {{OPTIONAL MATCH}
      {\yOPTIONAL\s+MATCH\y}}
    {{Temporal and spatial values}
      {\y(date|datetime|localdatetime|time|localtime|duration|timestamp|interval|point|distance)\s*[\(.]}}
    {{CASE expressions}
      {\yCASE\y}}
    {{ORDER BY, SKIP and LIMIT}
      {\y(ORDER\s+BY|SKIP|LIMIT|OFFSET)\y}}
    {{Filtering (WHERE)}
      {\yWHERE\y}}
    {{Basic MATCH ... RETURN}
      {\yMATCH\y}}
    {{Expressions (RETURN only)}
      {\yRETURN\y}}
  }
}

proc category::strip {q} {
  regsub -all {'(?:[^'\\]|\\.)*'} $q {''} q
  regsub -all {"(?:[^"\\]|\\.)*"} $q {''} q
  regsub -all {`[^`]*`} $q {x} q
  regsub -all {/\*.*?\*/} $q { } q
  regsub -all -line {//.*$} $q { } q
  return $q
}

proc category::of {stmts {expectError 0}} {
  variable rules
  if {$expectError} { return "Invalid queries (must be rejected)" }
  set q [category::strip [join $stmts ";\n"]]
  foreach r $rules {
    lassign $r label re
    if {[regexp -nocase -- $re $q]} { return $label }
  }
  return "Other"
}

# Every category, in report order.
proc category::all {} {
  variable rules
  set l {}
  foreach r $rules { lappend l [lindex $r 0] }
  lappend l Other "Invalid queries (must be rejected)"
  return $l
}
