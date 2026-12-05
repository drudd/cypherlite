Feature: introduction_cypher_overview
  # Overview (introduction/cypher-overview.adoc)

  Scenario: [1] line 54
    Given an empty graph
    And having executed:
      """
      MERGE (matrix:Movie {title: 'The Matrix', rating: 10})
      MERGE (keanu:Person {name: 'Keanu Reeves'})
      MERGE (keanu)-[:ACTED_IN]->(matrix)
      """
    When executing query:
      """
      MATCH (movie:Movie)
      WHERE movie.rating > 7
      RETURN movie.title
      """
    Then the query should succeed

  Scenario: [2] line 75
    Given an empty graph
    And having executed:
      """
      MERGE (matrix:Movie {title: 'The Matrix', rating: 10})
      MERGE (keanu:Person {name: 'Keanu Reeves'})
      MERGE (keanu)-[:ACTED_IN]->(matrix)
      """
    When executing query:
      """
      MATCH (actor:Actor)-[:ACTED_IN]->(movie:Movie {title: 'The Matrix'})
      RETURN actor.name
      """
    Then the query should succeed

