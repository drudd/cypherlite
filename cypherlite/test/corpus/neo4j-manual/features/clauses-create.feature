Feature: clauses_create
  # CREATE (clauses/create.adoc)

  Scenario: [1] line 24
    Given an empty graph
    When executing query:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}), (oliver:Person:Director {name: 'Oliver Stone'})
      """
    Then the query should succeed

  Scenario: [2] line 34
    Given an empty graph
    When executing query:
      """
      CREATE (charlie:Person&Actor {name: 'Charlie Sheen'}), (oliver:Person&Director {name: 'Oliver Stone'})
      """
    Then the query should succeed

  Scenario: [3] line 50
    Given an empty graph
    When executing query:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'})-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet:Movie {title: 'Wall Street'})<-[:DIRECTED]-(oliver:Person:Director {name: 'Oliver Stone'})
      """
    Then the query should succeed

  Scenario: [4] line 67
    Given an empty graph
    When executing query:
      """
      CREATE (:Person {name: "Alice"})
      CREATE (:Person {name: "Alice"})
      """
    Then the query should succeed

  Scenario: [5] line 81
    Given an empty graph
    When executing query:
      """
      MERGE (:Person {name: "John"})
      MERGE (:Person {name: "John"})
      """
    Then the query should succeed

  Scenario: [6] line 120
    Given an empty graph
    When executing query:
      """
      MATCH (charlie:Person {name: 'Charlie Sheen'}), (oliver:Person {name: 'Oliver Stone'})
      CREATE (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet:Movie {title: 'Wall Street'})<-[:DIRECTED]-(oliver)
      """
    Then the query should succeed

  Scenario: [7] line 134
    Given an empty graph
    When executing query:
      """
      CREATE p = (charlie:Person:Actor {name: 'Charlie Sheen'})-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet:Movie {title: 'Wall Street'})<-[:DIRECTED]-(oliver:Person:Director {name: 'Oliver Stone'}), (wallStreet)<-[:ACTED_IN {role: 'Gordon Gekko'}]-(michael:Person:Actor {name: 'Michael Douglas'})
      RETURN length(p)
      """
    Then the query should succeed

  Scenario: [8] line 146
    Given an empty graph
    When executing query:
      """
      MATCH (charlie:Person {name: 'Charlie Sheen'})
      CREATE (charlie:Actor)
      """
    Then an Error should be raised at any time: *

  Scenario: [9] line 170
    Given an empty graph
    When executing query:
      """
      MATCH (person:Person)
        WHERE person.name IS NOT NULL
      CREATE (anotherPerson:Person {name: person.name, age: $age})
      """
    Then the query should succeed

  Scenario: [10] line 183
    Given an empty graph
    When executing query:
      """
      CREATE (charlie {score: oliver.score + 1}), (oliver {score: charlie.score + 1})
      """
    Then an Error should be raised at any time: *

  Scenario: [11] line 214
    Given an empty graph
    And parameters are:
      | props | {name: 'Andy', position: 'Developer'} |
    When executing query:
      """
      CREATE (n:Person $props)
      RETURN n
      """
    Then the query should succeed

  Scenario: [12] line 254
    Given an empty graph
    And parameters are:
      | props | [{name: 'Andy', position: 'Developer'}, {name: 'Michael', position: 'Developer'}] |
    When executing query:
      """
      UNWIND $props AS map
      CREATE (n)
      SET n = map
      """
    Then the query should succeed

  Scenario: [13] line 300
    Given an empty graph
    And parameters are:
      | nodeLabels | ['Person', 'Director'] |
      | relType | 'DIRECTED' |
      | movies | ['Ladybird', 'Little Women', 'Barbie'] |
    When executing query:
      """
      CREATE (greta:$($nodeLabels) {name: 'Greta Gerwig'})
      WITH greta
      UNWIND $movies AS movieTitle
      CREATE (greta)-[rel:$($relType)]->(m:Movie {title: movieTitle})
      RETURN greta.name AS name, labels(greta) AS labels, type(rel) AS relType, collect(m.title) AS movies
      """
    Then the query should succeed

  Scenario: [14] line 331
    Given an empty graph
    When executing query:
      """
      INSERT (tom:Person&Actor&Director {name: 'Tom Hanks'})
      """
    Then the query should succeed

