Feature: syntax_comments
  # Comments (syntax/comments.adoc)

  Scenario: [1] line 15
    Given an empty graph
    When executing query:
      """
      MATCH (n) RETURN n //This is an end of line comment
      """
    Then the query should succeed

  Scenario: [2] line 20
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      //This is a whole line comment
      RETURN n
      """
    Then the query should succeed

  Scenario: [3] line 27
    Given an empty graph
    When executing query:
      """
      MATCH (n) /* This is a multi line comment,
      the comment continues on this line
      but it ends on this line. */
      RETURN n
      """
    Then the query should succeed

  Scenario: [4] line 35
    Given an empty graph
    When executing query:
      """
      MATCH (n) WHERE n.property = '//This is NOT a comment' RETURN n
      """
    Then the query should succeed

