Feature: queries_composed_queries_combined_queries
  # Combined queries (`UNION`) (queries/composed-queries/combined-queries.adoc)

  Scenario: [1] line 51
    Given an empty graph
    And having executed:
      """
      CREATE (johnny:Actor {name: 'Johnny Depp'}),
             (sarah:Actor {name: 'Sarah Jessica Parker'}),
             (ed:Actor&Director {name: 'Ed Wood'}),
             (edWoodMovie:Movie {title: 'Ed Wood'}),
             (johnny)-[:ACTED_IN]->(edWoodMovie),
             (sarah)-[:ACTED_IN]->(edWoodMovie)
      """
    When executing query:
      """
      MATCH (n:Actor)
      RETURN n.name AS name
      UNION ALL
      MATCH (n:Movie)
      RETURN n.title AS name
      """
    Then the query should succeed

  Scenario: [2] line 82
    Given an empty graph
    And having executed:
      """
      CREATE (johnny:Actor {name: 'Johnny Depp'}),
             (sarah:Actor {name: 'Sarah Jessica Parker'}),
             (ed:Actor&Director {name: 'Ed Wood'}),
             (edWoodMovie:Movie {title: 'Ed Wood'}),
             (johnny)-[:ACTED_IN]->(edWoodMovie),
             (sarah)-[:ACTED_IN]->(edWoodMovie)
      """
    When executing query:
      """
      MATCH (n:Actor)
      RETURN n.name AS name
      UNION
      MATCH (n:Movie)
      RETURN n.title AS name
      """
    Then the query should succeed

  Scenario: [3] line 112
    Given an empty graph
    And having executed:
      """
      CREATE (johnny:Actor {name: 'Johnny Depp'}),
             (sarah:Actor {name: 'Sarah Jessica Parker'}),
             (ed:Actor&Director {name: 'Ed Wood'}),
             (edWoodMovie:Movie {title: 'Ed Wood'}),
             (johnny)-[:ACTED_IN]->(edWoodMovie),
             (sarah)-[:ACTED_IN]->(edWoodMovie)
      """
    When executing query:
      """
      MATCH (n:Actor)
      RETURN n.name AS name
      UNION DISTINCT
      MATCH (n:Movie)
      RETURN n.title AS name
      """
    Then the query should succeed

  Scenario: [4] line 142
    Given an empty graph
    And having executed:
      """
      CREATE (johnny:Actor {name: 'Johnny Depp'}),
             (sarah:Actor {name: 'Sarah Jessica Parker'}),
             (ed:Actor&Director {name: 'Ed Wood'}),
             (edWoodMovie:Movie {title: 'Ed Wood'}),
             (johnny)-[:ACTED_IN]->(edWoodMovie),
             (sarah)-[:ACTED_IN]->(edWoodMovie)
      """
    When executing query:
      """
      CALL () { 
        MATCH (a:Actor)
        RETURN a.name AS name
      UNION ALL
        MATCH (m:Movie)
        RETURN m.title AS name
      }
      RETURN name, count(*) AS count
      ORDER BY count
      """
    Then the result should be, in order:
      | name | count |
      | 'Ed Wood' | 2 |
      | 'Johnny Depp' | 1 |
      | 'Sarah Jessica Parker' | 1 |

