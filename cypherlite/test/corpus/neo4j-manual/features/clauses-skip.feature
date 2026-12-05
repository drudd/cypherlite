Feature: clauses_skip
  # SKIP (clauses/skip.adoc)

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
      SKIP 3
      """
    Then the query should succeed

  Scenario: [2] line 74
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
      SKIP 1
      LIMIT 2
      """
    Then the query should succeed

  Scenario: [3] line 103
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
      SKIP 1 + toInteger(3 * rand())
      """
    Then the query should succeed

  Scenario: [4] line 133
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
      SKIP 2
      RETURN collect(n.name) AS names
      """
    Then the query should succeed

  Scenario: [5] line 153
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
      ORDER BY n.name
      SKIP 2
      LIMIT 2
      RETURN collect(n.name) AS names
      """
    Then the query should succeed

  Scenario: [6] line 178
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
      ORDER BY n.name
      OFFSET 2
      LIMIT 2
      RETURN collect(n.name) AS names
      """
    Then the query should succeed

