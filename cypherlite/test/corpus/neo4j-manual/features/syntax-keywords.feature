Feature: syntax_keywords
  # Keywords (syntax/keywords.adoc)

  Scenario: [1] line 23
    Given an empty graph
    When executing query:
      """
      WITH 123 AS true
      RETURN true AS x
      """
    Then the query should succeed

  Scenario: [2] line 42
    Given an empty graph
    When executing query:
      """
      WITH 123 AS true
      RETURN `true` AS x
      """
    Then the query should succeed

