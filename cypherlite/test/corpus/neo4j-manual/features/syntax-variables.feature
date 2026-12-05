Feature: syntax_variables
  # Variables (syntax/variables.adoc)

  Scenario: [1] line 14
    Given an empty graph
    When executing query:
      """
      MATCH (n)-->(b)
      RETURN b
      """
    Then the query should succeed

