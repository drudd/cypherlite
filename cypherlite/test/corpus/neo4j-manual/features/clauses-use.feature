Feature: clauses_use
  # USE (clauses/use.adoc)

  Scenario: [1] line 89
    Given an empty graph
    When executing query:
      """
      USE myDatabase
      MATCH (n) RETURN n
      """
    Then the query should succeed

  Scenario: [2] line 103
    Given an empty graph
    When executing query:
      """
      USE myComposite.myConstituent
      MATCH (n) RETURN n
      """
    Then the query should succeed

  Scenario: [3] line 119
    Given an empty graph
    When executing query:
      """
      USE graph.byName('myComposite.myConstituent')
      MATCH (n) RETURN n
      """
    Then the query should succeed

