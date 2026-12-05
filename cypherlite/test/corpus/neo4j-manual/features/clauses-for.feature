Feature: clauses_for
  # FOR (clauses/for.adoc)

  Scenario: [1] line 51
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 2, 3, null] AS x
      RETURN x, 'val' AS y
      """
    Then the query should succeed

