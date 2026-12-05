Feature: appendix_tutorials_advanced_query_tuning
  # Advanced query tuning example (appendix/tutorials/advanced-query-tuning.adoc)

  Scenario: [1] line 552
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

  Scenario: [2] line 569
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

  Scenario: [3] line 586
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

  Scenario: [4] line 626
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      WHERE p.name STARTS WITH 'Tom'
      RETURN
        p.name AS name,
        count(m) AS count
      """
    Then the result should be, in any order:
      |  |  |
      | 'Tom Cruise' | 3 |
      | 'Tom Hanks' | 12 |
      | 'Tom Skerritt' | 1 |

  Scenario: [5] line 656
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      WHERE p.name STARTS WITH 'Tom'
      RETURN
        p.name AS name,
        count(m) AS count
      """
    Then the query should succeed

  Scenario: [6] line 699
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      RETURN
        p.name AS name,
        count(m) AS count
      """
    Then the query should succeed

  Scenario: [7] line 765
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p:Person)
      RETURN count(DISTINCT p.name) AS numberOfNames
      """
    Then the query should succeed

  Scenario: [8] line 808
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      WHERE p.name STARTS WITH 'Tom'
      RETURN
        p.name AS name,
        count(m) AS count
      ORDER BY name
      """
    Then the query should succeed

  Scenario: [9] line 867
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      RETURN min(p.name) AS name
      """
    Then the query should succeed

