Feature: clauses_return
  # RETURN (clauses/return.adoc)

  Scenario: [1] line 37
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})
      RETURN p
      """
    Then the query should succeed

  Scenario: [2] line 60
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})-[r:ACTED_IN]->(m)
      RETURN type(r)
      """
    Then the query should succeed

  Scenario: [3] line 83
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})
      RETURN p.bornIn
      """
    Then the query should succeed

  Scenario: [4] line 109
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH p = (keanu:Person {name: 'Keanu Reeves'})-[r]->(m)
      RETURN *
      """
    Then the query should succeed

  Scenario: [5] line 134
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (`/uncommon variable\`)
      WHERE `/uncommon variable\`.name = 'Keanu Reeves'
      RETURN `/uncommon variable\`.bornIn
      """
    Then the query should succeed

  Scenario: [6] line 159
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})
      RETURN p.nationality AS citizenship
      """
    Then the query should succeed

  Scenario: [7] line 184
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (n)
      RETURN n.bornIn
      """
    Then the query should succeed

  Scenario: [8] line 208
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (m:Movie {title: 'Man of Tai Chi'})
      RETURN m.released < 2012, "I'm a literal",[p=(m)--() | p] AS `(m)--()`
      """
    Then the result should be, in any order:
      | m.released < 2012 | "I'm a literal" | (m)--() |
      | false | 'I\\'m a literal' | [<(:Movie {title: 'Man of Tai Chi', released: 2013})<-[:DIRECTED]-(:Person {bornIn: 'Beirut', nationality: 'Canadian', name: 'Keanu Reeves'})>, <(:Movie {title: 'Man of Tai Chi', released: 2013})<-[:ACTED_IN]-(:Person {bornIn: 'Beirut', nationality: 'Canadian', name: 'Keanu Reeves'})>] |

  Scenario: [9] line 232
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})-->(m)
      RETURN DISTINCT m
      """
    Then the query should succeed

  Scenario: [10] line 257
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', nationality: 'Canadian'}),
        (taiChi:Movie {title: 'Man of Tai Chi', released: 2013}),
        (keanu)-[:ACTED_IN]->(taiChi),
        (keanu)-[:DIRECTED]->(taiChi)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})-->(m)
      RETURN ALL m
      """
    Then the query should succeed

