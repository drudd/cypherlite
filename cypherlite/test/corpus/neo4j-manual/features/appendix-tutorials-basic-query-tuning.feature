Feature: appendix_tutorials_basic_query_tuning
  # Basic query tuning example (appendix/tutorials/basic-query-tuning.adoc)

  Scenario: [1] line 537
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS line
      MERGE (m:Movie {title: line.title})
      ON CREATE SET
        m.released = toInteger(line.released),
        m.tagline = line.tagline
      """
    Then the query should succeed

  Scenario: [2] line 554
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///actors.csv' AS line
      MATCH (m:Movie {title: line.title})
      MERGE (p:Person {name: line.name})
      ON CREATE SET p.born = toInteger(line.born)
      MERGE (p)-[:ACTED_IN {roles:split(line.roles, ';')}]->(m)
      """
    Then the query should succeed

  Scenario: [3] line 571
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///directors.csv' AS line
      MATCH (m:Movie {title: line.title})
      MERGE (p:Person {name: line.name})
      ON CREATE SET p.born = toInteger(line.born)
      MERGE (p)-[:DIRECTED]->(m)
      """
    Then the query should succeed

  Scenario: [4] line 593
    Given an empty graph
    When executing query:
      """
      MATCH (p {name: 'Tom Hanks'})
      RETURN p
      """
    Then the result should be, in any order:
      |  |
      | (:Person {name: 'Tom Hanks', born: 1956}) |

  Scenario: [5] line 613
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p {name: 'Tom Hanks'})
      RETURN p
      """
    Then the query should succeed

  Scenario: [6] line 660
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person {name: 'Tom Hanks'})
      RETURN p
      """
    Then the query should succeed

  Scenario: [7] line 670
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p:Person {name: 'Tom Hanks'})
      RETURN p
      """
    Then the query should succeed

  Scenario: [8] line 729
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person {name: 'Tom Hanks'})
      RETURN p
      """
    Then the query should succeed

  Scenario: [9] line 737
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p:Person {name: 'Tom Hanks'})
      RETURN p
      """
    Then the query should succeed

