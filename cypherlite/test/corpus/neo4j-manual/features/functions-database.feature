Feature: functions_database
  # Database functions (functions/database.adoc)

  Scenario: [1] line 37
    Given an empty graph
    When executing query:
      """
      WITH "2:efc7577d-022a-107c-a736-dbcdfc189c03:0" AS eid
      RETURN db.nameFromElementId(eid) AS name
      """
    Then the result should be, in any order:
      | name |
      | 'neo4j' |

