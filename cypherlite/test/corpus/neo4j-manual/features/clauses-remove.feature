Feature: clauses_remove
  # REMOVE (clauses/remove.adoc)

  Scenario: [1] line 43
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, propTestValue1: 42}),
        (t:Swedish {name: 'Timothy', age: 25, propTestValue2: 42}),
        (p:German:Swedish {name: 'Peter', age: 34}),
        (a)-[:KNOWS]->(t),
        (a)-[:KNOWS]->(p)
      """
    When executing query:
      """
      MATCH (a {name: 'Andy'})
      REMOVE a.age
      RETURN a.name, a.age
      """
    Then the query should succeed

  Scenario: [2] line 86
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, propTestValue1: 42}),
        (t:Swedish {name: 'Timothy', age: 25, propTestValue2: 42}),
        (p:German:Swedish {name: 'Peter', age: 34}),
        (a)-[:KNOWS]->(t),
        (a)-[:KNOWS]->(p)
      """
    When executing query:
      """
      MATCH (n) 
      WITH n, [k IN keys(n) WHERE k CONTAINS "Test" | k] as propertyKeys // <1>
      FOREACH (i IN propertyKeys | REMOVE n[i]) // <2>
      RETURN n.name, keys(n)
      """
    Then the query should succeed

  Scenario: [3] line 118
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, propTestValue1: 42}),
        (t:Swedish {name: 'Timothy', age: 25, propTestValue2: 42}),
        (p:German:Swedish {name: 'Peter', age: 34}),
        (a)-[:KNOWS]->(t),
        (a)-[:KNOWS]->(p)
      """
    When executing query:
      """
      MATCH (n {name: 'Peter'})
      REMOVE n:German
      RETURN n.name, labels(n)
      """
    Then the query should succeed

  Scenario: [4] line 150
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, propTestValue1: 42}),
        (t:Swedish {name: 'Timothy', age: 25, propTestValue2: 42}),
        (p:German:Swedish {name: 'Peter', age: 34}),
        (a)-[:KNOWS]->(t),
        (a)-[:KNOWS]->(p)
      """
    When executing query:
      """
      MATCH (n {name: 'Peter'})
      UNWIND labels(n) AS label
      REMOVE n:$(label)
      RETURN n.name, labels(n)
      """
    Then the query should succeed

  Scenario: [5] line 178
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, propTestValue1: 42}),
        (t:Swedish {name: 'Timothy', age: 25, propTestValue2: 42}),
        (p:German:Swedish {name: 'Peter', age: 34}),
        (a)-[:KNOWS]->(t),
        (a)-[:KNOWS]->(p)
      """
    When executing query:
      """
      MATCH (n {name: 'Peter'})
      REMOVE n:German:Swedish
      RETURN n.name, labels(n)
      """
    Then the query should succeed

  Scenario: [6] line 203
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Swedish {name: 'Andy', age: 36, propTestValue1: 42}),
        (t:Swedish {name: 'Timothy', age: 25, propTestValue2: 42}),
        (p:German:Swedish {name: 'Peter', age: 34}),
        (a)-[:KNOWS]->(t),
        (a)-[:KNOWS]->(p)
      """
    When executing query:
      """
      MATCH (n {name: 'Peter'})
      REMOVE n:$(labels(n))
      RETURN n.name, labels(n)
      """
    Then the query should succeed

