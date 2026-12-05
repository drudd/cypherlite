Feature: clauses_set
  # SET (clauses/set.adoc)

  Scenario: [1] line 44
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET n.surname = 'Taylor'
      RETURN n.name, n.surname
      """
    Then the query should succeed

  Scenario: [2] line 66
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n:Swedish {name: 'Andy'})-[r:KNOWS]->(m)
      SET r.since = 1999
      RETURN r, m.name AS friend
      """
    Then the query should succeed

  Scenario: [3] line 88
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET (CASE WHEN n.age = 36 THEN n END).worksIn = 'Malmo'
      RETURN n.name, n.worksIn
      """
    Then the query should succeed

  Scenario: [4] line 124
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET (CASE WHEN n.age = 55 THEN n END).worksIn = 'Malmo'
      RETURN n.name, n.worksIn
      """
    Then the result should be, in any order:
      | n.name | n.worksIn |
      | 'Andy' | null |

  Scenario: [5] line 151
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET n.age = toString(n.age)
      RETURN n.name, n.age
      """
    Then the query should succeed

  Scenario: [6] line 188
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n)
      FOREACH (k IN keys(n) | SET n[k + "Copy"] = n[k])
      RETURN n.name, keys(n)
      """
    Then the query should succeed

  Scenario: [7] line 221
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET n.name = null
      RETURN n.name, n.age
      """
    Then the query should succeed

  Scenario: [8] line 261
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH
        (at {name: 'Andy'}),
        (pn {name: 'Peter'})
      SET at = properties(pn)
      RETURN at.name, at.age, at.hungry, pn.name, pn.age
      """
    Then the query should succeed

  Scenario: [9] line 303
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (p {name: 'Peter'})
      SET p = {name: 'Peter Smith', position: 'Entrepreneur'}
      RETURN p.name, p.age, p.position
      """
    Then the query should succeed

  Scenario: [10] line 344
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (p {name: 'Peter'})
      SET p = {}
      RETURN p.name, p.age
      """
    Then the query should succeed

  Scenario: [11] line 390
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (p {name: 'Peter'})
      SET p += {age: 38, hungry: true, position: 'Entrepreneur'}
      RETURN p.name, p.age, p.hungry, p.position
      """
    Then the query should succeed

  Scenario: [12] line 428
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (p {name: 'Peter'})
      SET p += {}
      RETURN p.name, p.age
      """
    Then the result should be, in any order:
      | p.name | p.age |
      | 'Peter' | 34 |

  Scenario: [13] line 450
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET n.position = 'Developer', n.surname = 'Taylor'
      """
    Then the query should succeed

  Scenario: [14] line 480
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And parameters are:
      | surname | 'Taylor' |
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET n.surname = $surname
      RETURN n.name, n.surname
      """
    Then the query should succeed

  Scenario: [15] line 518
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And parameters are:
      | props | {name: 'Andy', position: 'Developer'} |
    When executing query:
      """
      MATCH (n {name: 'Andy'})
      SET n = $props
      RETURN n.name, n.position, n.age, n.hungry
      """
    Then the query should succeed

  Scenario: [16] line 545
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'Stefan'})
      SET n:German
      RETURN n.name, labels(n) AS labels
      """
    Then the query should succeed

  Scenario: [17] line 577
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n:Swedish)
      SET n:$(n.name)
      RETURN n.name, labels(n) AS labels
      """
    Then the query should succeed

  Scenario: [18] line 611
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And parameters are:
      | label | 'Danish' |
    When executing query:
      """
      MATCH (n {name: 'Stefan'})
      SET n:$($label)
      RETURN labels(n) AS labels
      """
    Then the query should succeed

  Scenario: [19] line 635
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      MATCH (n {name: 'George'})
      SET n:Swedish:Bossman
      RETURN n.name, labels(n) AS labels
      """
    Then the query should succeed

  Scenario: [20] line 659
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    When executing query:
      """
      WITH COLLECT { UNWIND range(0,3) AS id RETURN "Label" + id } as labels // <1>
      MATCH (n {name: 'George'})
      SET n:$(labels)
      RETURN n.name, labels(n) AS labels
      """
    Then the query should succeed

  Scenario: [21] line 696
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH(n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And having executed:
      """
      MATCH (n) DETACH DELETE n;
      CREATE
        (a:Swedish {name: 'Andy', age: 36, hungry: true}),
        (b {name: 'Stefan'}),
        (c {name: 'Peter', age: 34}),
        (d {name: 'George'}),
        (a)-[:KNOWS]->(c),
        (b)-[:KNOWS]->(a),
        (d)-[:KNOWS]->(c)
      """
    And parameters are:
      | labels | ['Swedish', 'German'] |
    When executing query:
      """
      MATCH (n {name: 'Peter'})
      SET n:$($labels)
      RETURN labels(n) AS labels
      """
    Then the query should succeed

