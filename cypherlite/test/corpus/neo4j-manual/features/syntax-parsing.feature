Feature: syntax_parsing
  # Parsing (syntax/parsing.adoc)

  Scenario: [1] line 18
    Given an empty graph
    When executing query:
      """
      MATCH (r:Recipe)
      WHERE r.description CONTAINS "\u00B0"
      RETURN r
      """
    Then the query should succeed

