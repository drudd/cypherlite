Feature: clauses_filter
  # FILTER (clauses/filter.adoc)

  Scenario: [1] line 39
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      MATCH (n)
      FILTER n:Swedish
      RETURN n.name AS name
      """
    Then the query should succeed

  Scenario: [2] line 58
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      MATCH (n:Person)
      FILTER n.age < 35
      RETURN n.name AS name, n.age AS age
      """
    Then the query should succeed

  Scenario: [3] line 77
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      MATCH (p:Person)-[r:KNOWS]->(n:Person)
      FILTER r.since > 2010
      RETURN p.name AS person,
             r.since AS knowsSince,
             n.name AS otherPerson
      """
    Then the query should succeed

  Scenario: [4] line 112
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    And parameters are:
      | label | 'Swedish' |
    When executing query:
      """
      MATCH (n)
      FILTER n:$($label)
      RETURN labels(n) AS labels
      """
    Then the result should be, in any order:
      | labels |
      | ['Person', 'Swedish'] |

  Scenario: [5] line 144
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    And parameters are:
      | propname | 'age' |
    When executing query:
      """
      MATCH (n:Person)
      FILTER n[$propname] > 40
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Lisa' | 48 |

  Scenario: [6] line 179
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      UNWIND [32,37,40] AS ageValue
      OPTIONAL MATCH (p:Person) 
      WHERE p.age = ageValue
      RETURN p.name AS name, p.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Susan' | 32 |
      | null | null |
      | 'John' | 40 |

  Scenario: [7] line 204
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      UNWIND [32,37,40] AS ageValue
      OPTIONAL MATCH (p:Person) 
      FILTER p.age = ageValue
      RETURN p.name AS name, p.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Susan' | 32 |
      | 'John' | 40 |

  Scenario: [8] line 234
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      WITH 35 AS minAge
      MATCH (a:Person WHERE a.name = 'Andy')-[:KNOWS]->(b:Person WHERE b.age > minAge)
      RETURN b.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Timothy' |

  Scenario: [9] line 253
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      WITH 35 AS minAge
      MATCH (a:Person FILTER a.name = 'Andy')-[:KNOWS]->(b:Person FILTER b.age > minAge)
      RETURN b.name AS name
      """
    Then an Error should be raised at any time: *

  Scenario: [10] line 273
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      UNWIND [1, 2, 3, 4, 5, 6] AS x
      WITH x
      WHERE x > 2
      RETURN x
      """
    Then the query should succeed

  Scenario: [11] line 282
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      UNWIND [1, 2, 3, 4, 5, 6] AS x
      FILTER x > 2
      RETURN x
      """
    Then the query should succeed

  Scenario: [12] line 307
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///companies.csv' AS row
      WITH row
      WHERE row.Id IS NOT NULL
      MERGE (c:Company {id: row.Id})
      """
    Then the query should succeed

  Scenario: [13] line 317
    Given an empty graph
    And having executed:
      """
      CREATE (andy:Swedish:Person {name: 'Andy', age: 36}),
             (timothy:Person {name: 'Timothy', age: 38}),
             (peter:Person {name: 'Peter', age: 35}),
             (lisa:Person {name: 'Lisa', age: 48}),
             (john:Person {name: 'John', age: 40}),
             (susan:Person {name: 'Susan', age: 32}),
             (andy)-[:KNOWS {since: 2012}]->(timothy),
             (andy)-[:KNOWS {since: 1999}]->(peter),
             (peter)-[:KNOWS {since: 2005}]->(lisa),
             (lisa)-[:KNOWS {since: 2010}]->(john),
             (john)-[:KNOWS {since: 2021}]->(susan)
      """
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///companies.csv' AS row
      FILTER row.Id IS NOT NULL
      MERGE (c:Company {id: row.Id})
      """
    Then the query should succeed

