Feature: patterns_reference_shortest_paths
  # Shortest paths (patterns/reference/shortest-paths.adoc)

  Scenario: [1] line 393
    Given an empty graph
    When executing query:
      """
      MATCH p = shortestPath((a:Z)-[:E*1..2]->(b:Z)), (a)-[r:E]->(b)
      RETURN count(*) AS c
      """
    Then the query should succeed

  Scenario: [2] line 401
    Given an empty graph
    When executing query:
      """
      MATCH (a)-[r:E]->(b)
      MATCH p = ANY (a:Z)-[s:E WHERE s <> r]->{1,2}(b:Z)
      RETURN count(*) AS c
      """
    Then the query should succeed

