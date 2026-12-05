Feature: clauses_limit
  # LIMIT (clauses/limit.adoc)

  Scenario: [1] line 48
    Given an empty graph
    And having executed:
      """
      CREATE
        (andy: Person {name: 'Andy'}),
        (bernard: Person {name: 'Bernard'}),
        (charlotte: Person {name: 'Charlotte'}),
        (david: Person {name: 'David'}),
        (erika: Person {name: 'Erika'}),
        (andy)-[:KNOWS]->(bernard),
        (andy)-[:KNOWS]->(charlotte),
        (andy)-[:KNOWS]->(david),
        (andy)-[:KNOWS]->(erika)
      """
    When executing query:
      """
      MATCH (n)
      RETURN n.name
      ORDER BY n.name
      LIMIT 3
      """
    Then the query should succeed

  Scenario: [2] line 76
    Given an empty graph
    And having executed:
      """
      CREATE
        (andy: Person {name: 'Andy'}),
        (bernard: Person {name: 'Bernard'}),
        (charlotte: Person {name: 'Charlotte'}),
        (david: Person {name: 'David'}),
        (erika: Person {name: 'Erika'}),
        (andy)-[:KNOWS]->(bernard),
        (andy)-[:KNOWS]->(charlotte),
        (andy)-[:KNOWS]->(david),
        (andy)-[:KNOWS]->(erika)
      """
    When executing query:
      """
      MATCH (n)
      RETURN n.name
      ORDER BY n.name
      LIMIT 1 + toInteger(3 * rand())
      """
    Then the query should succeed

  Scenario: [3] line 105
    Given an empty graph
    And having executed:
      """
      CREATE
        (andy: Person {name: 'Andy'}),
        (bernard: Person {name: 'Bernard'}),
        (charlotte: Person {name: 'Charlotte'}),
        (david: Person {name: 'David'}),
        (erika: Person {name: 'Erika'}),
        (andy)-[:KNOWS]->(bernard),
        (andy)-[:KNOWS]->(charlotte),
        (andy)-[:KNOWS]->(david),
        (andy)-[:KNOWS]->(erika)
      """
    When executing query:
      """
      CREATE (n)
      RETURN n
      LIMIT 0
      """
    Then the query should succeed

  Scenario: [4] line 123
    Given an empty graph
    And having executed:
      """
      CREATE
        (andy: Person {name: 'Andy'}),
        (bernard: Person {name: 'Bernard'}),
        (charlotte: Person {name: 'Charlotte'}),
        (david: Person {name: 'David'}),
        (erika: Person {name: 'Erika'}),
        (andy)-[:KNOWS]->(bernard),
        (andy)-[:KNOWS]->(charlotte),
        (andy)-[:KNOWS]->(david),
        (andy)-[:KNOWS]->(erika)
      """
    When executing query:
      """
      MATCH (n {name: 'A'})
      SET n.age = 60
      RETURN n
      LIMIT 0
      """
    Then the query should succeed

  Scenario: [5] line 144
    Given an empty graph
    And having executed:
      """
      CREATE
        (andy: Person {name: 'Andy'}),
        (bernard: Person {name: 'Bernard'}),
        (charlotte: Person {name: 'Charlotte'}),
        (david: Person {name: 'David'}),
        (erika: Person {name: 'Erika'}),
        (andy)-[:KNOWS]->(bernard),
        (andy)-[:KNOWS]->(charlotte),
        (andy)-[:KNOWS]->(david),
        (andy)-[:KNOWS]->(erika)
      """
    When executing query:
      """
      MATCH (n)
      WITH n ORDER BY n.name LIMIT 1
      SET n.locked = true
      RETURN n
      ORDER BY n.name
      """
    Then the query should succeed

  Scenario: [6] line 172
    Given an empty graph
    And having executed:
      """
      CREATE
        (andy: Person {name: 'Andy'}),
        (bernard: Person {name: 'Bernard'}),
        (charlotte: Person {name: 'Charlotte'}),
        (david: Person {name: 'David'}),
        (erika: Person {name: 'Erika'}),
        (andy)-[:KNOWS]->(bernard),
        (andy)-[:KNOWS]->(charlotte),
        (andy)-[:KNOWS]->(david),
        (andy)-[:KNOWS]->(erika)
      """
    When executing query:
      """
      MATCH (n)
      LIMIT 2
      RETURN collect(n.name) AS names
      """
    Then the query should succeed

  Scenario: [7] line 193
    Given an empty graph
    And having executed:
      """
      CREATE
        (andy: Person {name: 'Andy'}),
        (bernard: Person {name: 'Bernard'}),
        (charlotte: Person {name: 'Charlotte'}),
        (david: Person {name: 'David'}),
        (erika: Person {name: 'Erika'}),
        (andy)-[:KNOWS]->(bernard),
        (andy)-[:KNOWS]->(charlotte),
        (andy)-[:KNOWS]->(david),
        (andy)-[:KNOWS]->(erika)
      """
    When executing query:
      """
      MATCH (n)
      ORDER BY n.name DESC
      SKIP 2
      LIMIT 2
      RETURN collect(n.name) AS names
      """
    Then the query should succeed

