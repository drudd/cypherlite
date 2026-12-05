Feature: queries_select_version
  # Select Cypher version (queries/select-version.adoc)

  Scenario: [1] line 147
    Given an empty graph
    When executing query:
      """
      MATCH (n:Order)-[r:SHIPPED_TO]->(:Address)
      SET n = properties(r)
      """
    Then the query should succeed

  Scenario: [2] line 172
    Given an empty graph
    When executing query:
      """
      CYPHER 25
      MATCH (n:Order)-[r:SHIPPED_TO]->(:Address)
      SET n = properties(r)
      """
    Then the query should succeed

  Scenario: [3] line 187
    Given an empty graph
    When executing query:
      """
      CYPHER 5
      MATCH (n:Order)-[r:SHIPPED_TO]->(:Address)
      SET n = r
      """
    Then the query should succeed

  Scenario: [4] line 227
    Given an empty graph
    When executing query:
      """
      CYPHER 5 runtime=parallel
      MATCH (n:Person)
      RETURN n.name
      """
    Then the query should succeed

