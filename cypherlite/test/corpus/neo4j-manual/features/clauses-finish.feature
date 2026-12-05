Feature: clauses_finish
  # FINISH (clauses/finish.adoc)

  Scenario: [1] line 13
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      FINISH
      """
    Then the query should succeed

  Scenario: [2] line 23
    Given an empty graph
    When executing query:
      """
      CREATE (p:Person)
      FINISH
      """
    Then the query should succeed

  Scenario: [3] line 32
    Given an empty graph
    When executing query:
      """
      CREATE (p:Person)
      """
    Then the query should succeed

