Feature: clauses_where
  # WHERE (clauses/where.adoc)

  Scenario: [1] line 48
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
      WHERE n:Swedish
      RETURN n.name AS name
      """
    Then the query should succeed

  Scenario: [2] line 68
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
      WHERE n.age < 35
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Susan' | 32 |

  Scenario: [3] line 88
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
      MATCH (:Person {name:'Andy'})-[k:KNOWS]->(f)
      WHERE k.since < 2000
      RETURN f.name AS oldFriend
      """
    Then the query should succeed

  Scenario: [4] line 122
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
      WHERE n:$($label)
      RETURN labels(n) AS labels
      """
    Then the result should be, in any order:
      | labels |
      | ['Person', 'Swedish'] |

  Scenario: [5] line 154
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
      WHERE n[$propname] > 40
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Lisa' | 48 |

  Scenario: [6] line 181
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
      WITH n.name as name
      RETURN n
      """
    Then an Error should be raised at any time: *

  Scenario: [7] line 193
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
      WITH n.name as name
      WHERE n.age = 38
      RETURN name
      """
    Then the result should be, in any order:
      | name |
      | 'Timothy' |

  Scenario: [8] line 226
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

  Scenario: [9] line 250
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
      MATCH (a:Person {name: 'Andy'})
      RETURN [(a)-->(b WHERE b:Person) | b.name] AS friends
      """
    Then the query should succeed

  Scenario: [10] line 268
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
      WITH 2000 AS minYear
      MATCH (a:Person)-[r:KNOWS WHERE r.since < minYear]->(b:Person)
      RETURN a.name AS person, b.name AS friend, r.since AS knowsSince
      """
    Then the result should be, in any order:
      | name | friend | knowsSince |
      | 'Andy' | 'Peter' | 1999 |

  Scenario: [11] line 288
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
      WITH 2000 AS minYear
      MATCH (a:Person {name: 'Andy'})
      RETURN [(a)-[r:KNOWS WHERE r.since < minYear]->(b:Person) | r.since] AS years
      """
    Then the result should be, in any order:
      | years |
      | [1999] |

  Scenario: [12] line 312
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
      MATCH p = (a:Person {name: "Andy"})-[r:KNOWS WHERE r.since < 2011]->{1,4}(:Person)
      RETURN [n IN nodes(p) | n.name] AS paths
      """
    Then the result should be, in any order:
      | paths |
      | ['Andy', 'Peter'] |
      | ['Andy', 'Peter', 'Lisa'] |
      | ['Andy', 'Peter', 'Lisa', 'John'] |

  Scenario: [13] line 338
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
      MATCH p = (a:Person {name: 'Andy'})-[r:KNOWS*1..4 WHERE r.since < 2011]->(b:Person)
      RETURN [n IN nodes(p) | n.name] AS path
      """
    Then an Error should be raised at any time: *

