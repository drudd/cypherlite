Feature: clauses_delete
  # DELETE (clauses/delete.adoc)

  Scenario: [1] line 48
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reever'}),
        (laurence:Person {name: 'Laurence Fishburne'}),
        (carrie:Person {name: 'Carrie-Anne Moss'}),
        (tom:Person {name: 'Tom Hanks'}),
        (theMatrix:Movie {title: 'The Matrix'}),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (laurence)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n:Person {name: 'Tom Hanks'})
      DELETE n
      """
    Then the query should succeed

  Scenario: [2] line 74
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reever'}),
        (laurence:Person {name: 'Laurence Fishburne'}),
        (carrie:Person {name: 'Carrie-Anne Moss'}),
        (tom:Person {name: 'Tom Hanks'}),
        (theMatrix:Movie {title: 'The Matrix'}),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (laurence)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n:Person {name: 'Tom Hanks'})
      NODETACH DELETE n
      """
    Then the query should succeed

  Scenario: [3] line 89
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reever'}),
        (laurence:Person {name: 'Laurence Fishburne'}),
        (carrie:Person {name: 'Carrie-Anne Moss'}),
        (tom:Person {name: 'Tom Hanks'}),
        (theMatrix:Movie {title: 'The Matrix'}),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (laurence)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n:Person {name: 'Laurence Fishburne'})-[r:ACTED_IN]->()
      DELETE r
      """
    Then the query should succeed

  Scenario: [4] line 112
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reever'}),
        (laurence:Person {name: 'Laurence Fishburne'}),
        (carrie:Person {name: 'Carrie-Anne Moss'}),
        (tom:Person {name: 'Tom Hanks'}),
        (theMatrix:Movie {title: 'The Matrix'}),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (laurence)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n:Person {name: 'Carrie-Anne Moss'})
      DETACH DELETE n
      """
    Then the query should succeed

  Scenario: [5] line 141
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reever'}),
        (laurence:Person {name: 'Laurence Fishburne'}),
        (carrie:Person {name: 'Carrie-Anne Moss'}),
        (tom:Person {name: 'Tom Hanks'}),
        (theMatrix:Movie {title: 'The Matrix'}),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (laurence)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n)
      DETACH DELETE n
      """
    Then the query should succeed

  Scenario: [6] line 159
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reever'}),
        (laurence:Person {name: 'Laurence Fishburne'}),
        (carrie:Person {name: 'Carrie-Anne Moss'}),
        (tom:Person {name: 'Tom Hanks'}),
        (theMatrix:Movie {title: 'The Matrix'}),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (laurence)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n:Person)
      CALL (n) {
        DETACH DELETE n
      } IN TRANSACTIONS
      """
    Then the query should succeed

  Scenario: [7] line 169
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reever'}),
        (laurence:Person {name: 'Laurence Fishburne'}),
        (carrie:Person {name: 'Carrie-Anne Moss'}),
        (tom:Person {name: 'Tom Hanks'}),
        (theMatrix:Movie {title: 'The Matrix'}),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (laurence)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n)
      CALL (n) {
       DETACH DELETE n
      } IN TRANSACTIONS
      """
    Then the query should succeed

