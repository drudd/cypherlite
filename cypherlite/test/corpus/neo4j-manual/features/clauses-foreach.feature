Feature: clauses_foreach
  # FOREACH (clauses/foreach.adoc)

  Scenario: [1] line 39
    Given an empty graph
    When executing query:
      """
      MATCH p=(start)-[*]->(finish)
      WHERE start.name = 'A' AND finish.name = 'D'
      FOREACH (n IN nodes(p) | SET n.marked = true)
      """
    Then the query should succeed

  Scenario: [2] line 62
    Given an empty graph
    When executing query:
      """
      MATCH p=(start)-[*]->(finish)
      WHERE start.name = 'A' AND finish.name = 'D'
      FOREACH ( r IN relationships(p) | SET r.marked = true )
      """
    Then the query should succeed

  Scenario: [3] line 85
    Given an empty graph
    When executing query:
      """
      WITH ['E', 'F', 'G'] AS names
      FOREACH ( value IN names | CREATE (:Person {name: value}) )
      """
    Then the query should succeed

