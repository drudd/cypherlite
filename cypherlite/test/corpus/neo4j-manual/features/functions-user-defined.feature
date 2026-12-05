Feature: functions_user_defined
  # User-defined functions (functions/user-defined.adoc)

  Scenario: [1] line 45
    Given an empty graph
    When executing query:
      """
      MATCH (n:Member)
      RETURN org.neo4j.function.example.join(collect(n.name)) AS members
      """
    Then the result should be, in any order:
      |  |
      | 'John,Paul,George,Ringo' |

  Scenario: [2] line 78
    Given an empty graph
    When executing query:
      """
      MATCH (n:Member)
      RETURN org.neo4j.function.example.longestString(n.name) AS member
      """
    Then the result should be, in any order:
      |  |
      | 'George' |

