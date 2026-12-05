Feature: styleguide
  # Cypher styleguide (styleguide.adoc)

  Scenario: [1] line 31
    Given an empty graph
    When executing query:
      """
      MATCH (n) WHERE n.name CONTAINS 's' RETURN n.name
      """
    Then the query should succeed

  Scenario: [2] line 37
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      WHERE n.name CONTAINS 's'
      RETURN n.name
      """
    Then the query should succeed

  Scenario: [3] line 48
    Given an empty graph
    When executing query:
      """
      MERGE (n) ON CREATE SET n.prop = 0
      MERGE (a:A)-[:T]->(b:B)
      ON MATCH SET b.name = 'you'
      ON CREATE SET a.name = 'me'
      RETURN a.prop
      """
    Then the query should succeed

  Scenario: [4] line 58
    Given an empty graph
    When executing query:
      """
      MERGE (n)
        ON CREATE SET n.prop = 0
      MERGE (a:A)-[:T]->(b:B)
        ON CREATE SET a.name = 'me'
        ON MATCH SET b.name = 'you'
      RETURN a.prop
      """
    Then the query should succeed

  Scenario: [5] line 72
    Given an empty graph
    When executing query:
      """
      MATCH (a:A)
      WHERE
        EXISTS { MATCH (a)-->(b:B) WHERE b.prop = 'yellow' }
      RETURN a.foo
      """
    Then the query should succeed

  Scenario: [6] line 81
    Given an empty graph
    When executing query:
      """
      MATCH (a:A)
      WHERE EXISTS
      {MATCH (a)-->(b:B)
      WHERE b.prop = 'yellow'}
      RETURN a.foo
      """
    Then the query should succeed

  Scenario: [7] line 91
    Given an empty graph
    When executing query:
      """
      MATCH (a:A)
      WHERE EXISTS {
        MATCH (a)-->(b:B)
        WHERE b.prop = 'yellow'
      }
      RETURN a.foo
      """
    Then the query should succeed

  Scenario: [8] line 104
    Given an empty graph
    When executing query:
      """
      MATCH (a:A)
      WHERE EXISTS {
        (a)-->(b:B)
      }
      RETURN a.prop
      """
    Then the query should succeed

  Scenario: [9] line 114
    Given an empty graph
    When executing query:
      """
      MATCH (a:A)
      WHERE EXISTS { (a)-->(b:B) }
      RETURN a.prop
      """
    Then the query should succeed

  Scenario: [10] line 126
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      WHERE n.prop <> 'a' AND n.prop <> 'b' AND n.prop <> 'c' AND n.prop <> 'd' AND n.prop <> 'e'
      RETURN n
      """
    Then the query should succeed

  Scenario: [11] line 134
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      WHERE
        n.prop <> 'a' AND
        n.prop <> 'b' AND
        n.prop <> 'c' AND
        n.prop <> 'd' AND
        n.prop <> 'e'
      RETURN n
      """
    Then the query should succeed

  Scenario: [12] line 149
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      RETURN 5 ORDER BY n.prop LIMIT 10
      """
    Then the query should succeed

  Scenario: [13] line 156
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      RETURN 5
      ORDER BY n.prop
      LIMIT 10
      """
    Then the query should succeed

  Scenario: [14] line 168
    Given an empty graph
    When executing query:
      """
      MATCH (n:Person {name: 'Alice'})
      RETURN CASE WHEN n.age >= 18 THEN 'Adult' ELSE 'Minor' END AS ageGroup
      """
    Then the query should succeed

  Scenario: [15] line 175
    Given an empty graph
    When executing query:
      """
      MATCH (n:Person {name: 'Alice'})
      RETURN
        CASE
          WHEN n.age >= 18 THEN 'Adult'
          ELSE 'Minor'
        END AS ageGroup
      """
    Then the query should succeed

  Scenario: [16] line 190
    Given an empty graph
    When executing query:
      """
      RETURN 
        [
          "Alice",
          "Bob",
          "Charlie",
          "David",
          "Eve",
          "Frank",
          "Grace",
          "Heidi",
          "Ivan",
          "Judy"
        ]
      """
    Then the query should succeed

  Scenario: [17] line 208
    Given an empty graph
    When executing query:
      """
      RETURN [
        "Alice",
        "Bob",
        "Charlie",
        "David",
        "Eve",
        "Frank",
        "Grace",
        "Heidi",
        "Ivan",
        "Judy"
      ]
      """
    Then the query should succeed

  Scenario: [18] line 227
    Given an empty graph
    When executing query:
      """
      MATCH (n)-[r]->(m)
      RETURN n, r, m
      """
    Then the query should succeed

  Scenario: [19] line 234
    Given an empty graph
    When executing query:
      """
      MATCH (n)-[r]->(m)

      RETURN n, r, m
      """
    Then the query should succeed

  Scenario: [20] line 247
    Given an empty graph
    When executing query:
      """
      match (p:Person)
      where p.name starts with 'Ma'
      return p.name
      """
    Then the query should succeed

  Scenario: [21] line 255
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      WHERE p.name STARTS WITH 'Ma'
      RETURN p.name
      """
    Then the query should succeed

  Scenario: [22] line 265
    Given an empty graph
    When executing query:
      """
      WITH NULL AS n1, Null AS n2
      RETURN n1 IS NULL AND n2 IS NOT NULL
      """
    Then the query should succeed

  Scenario: [23] line 272
    Given an empty graph
    When executing query:
      """
      WITH null AS n1, null AS n2
      RETURN n1 IS NULL AND n2 IS NOT NULL
      """
    Then the query should succeed

  Scenario: [24] line 281
    Given an empty graph
    When executing query:
      """
      WITH TRUE AS b1, False AS b2
      RETURN b1 AND b2
      """
    Then the query should succeed

  Scenario: [25] line 288
    Given an empty graph
    When executing query:
      """
      WITH true AS b1, false AS b2
      RETURN b1 AND b2
      """
    Then the query should succeed

  Scenario: [26] line 301
    Given an empty graph
    When executing query:
      """
      CREATE (N:Label {Prop: 0})
      WITH N, RAND() AS Rand, $pArAm AS MAP
      RETURN Rand, MAP.property_key, count(N)
      """
    Then the query should succeed

  Scenario: [27] line 309
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label {prop: 0})
      WITH n, rand() AS rand, $param AS map
      RETURN rand, map.propertyKey, count(n)
      """
    Then the query should succeed

  Scenario: [28] line 329
    Given an empty graph
    When executing query:
      """
      WITH { key1 :'value' ,key2  :  42 } AS map
      RETURN map
      """
    Then the query should succeed

  Scenario: [29] line 336
    Given an empty graph
    When executing query:
      """
      WITH {key1: 'value', key2: 42} AS map
      RETURN map
      """
    Then the query should succeed

  Scenario: [30] line 345
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person{property: -1})-[:KNOWS   {since: 2016}]->()
      RETURN p.name
      """
    Then the query should succeed

  Scenario: [31] line 352
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person {property: -1})-[:KNOWS {since: 2016}]->()
      RETURN p.name
      """
    Then the query should succeed

  Scenario: [32] line 361
    Given an empty graph
    When executing query:
      """
      MATCH (:Person) --> (:Vehicle)
      RETURN count(*)
      """
    Then the query should succeed

  Scenario: [33] line 368
    Given an empty graph
    When executing query:
      """
      MATCH (:Person)-->(:Vehicle)
      RETURN count(*)
      """
    Then the query should succeed

  Scenario: [34] line 377
    Given an empty graph
    When executing query:
      """
      MATCH p=(s)-->(e)
      WHERE s.name<>e.name
      RETURN length(p)
      """
    Then the query should succeed

  Scenario: [35] line 385
    Given an empty graph
    When executing query:
      """
      MATCH p = (s)-->(e)
      WHERE s.name <> e.name
      RETURN length(p)
      """
    Then the query should succeed

  Scenario: [36] line 395
    Given an empty graph
    When executing query:
      """
      MATCH (person    : Person  :  Owner  )
      RETURN person.name
      """
    Then the query should succeed

  Scenario: [37] line 402
    Given an empty graph
    When executing query:
      """
      MATCH (person:Person:Owner)
      RETURN person.name
      """
    Then the query should succeed

  Scenario: [38] line 411
    Given an empty graph
    When executing query:
      """
      MATCH (),()
      WITH ['a','b',3.14] AS list
      RETURN list,2,3,4
      """
    Then the query should succeed

  Scenario: [39] line 419
    Given an empty graph
    When executing query:
      """
      MATCH (), ()
      WITH ['a', 'b', 3.14] AS list
      RETURN list, 2, 3, 4
      """
    Then the query should succeed

  Scenario: [40] line 429
    Given an empty graph
    When executing query:
      """
      RETURN split( 'original', 'i' )
      """
    Then the query should succeed

  Scenario: [41] line 435
    Given an empty graph
    When executing query:
      """
      RETURN split('original', 'i')
      """
    Then the query should succeed

  Scenario: [42] line 443
    Given an empty graph
    When executing query:
      """
      MATCH (a:A)
      WHERE EXISTS {(a)-->(b:B)}
      RETURN a.prop
      """
    Then the query should succeed

  Scenario: [43] line 451
    Given an empty graph
    When executing query:
      """
      MATCH (a:A)
      WHERE EXISTS { (a)-->(b:B) }
      RETURN a.prop
      """
    Then the query should succeed

  Scenario: [44] line 465
    Given an empty graph
    When executing query:
      """
      MATCH (:Person)-->(vehicle:Car)-->(:Company)
            <--(:Country)
      RETURN count(vehicle)
      """
    Then the query should succeed

  Scenario: [45] line 473
    Given an empty graph
    When executing query:
      """
      MATCH (:Person)-->(vehicle:Car)-->(:Company)<--
            (:Country)
      RETURN count(vehicle)
      """
    Then the query should succeed

  Scenario: [46] line 483
    Given an empty graph
    When executing query:
      """
      MATCH (kate:Person {name: 'Kate'})-[r:LIKES]-(c:Car)
      RETURN c.type
      """
    Then the query should succeed

  Scenario: [47] line 490
    Given an empty graph
    When executing query:
      """
      MATCH (:Person {name: 'Kate'})-[:LIKES]-(c:Car)
      RETURN c.type
      """
    Then the query should succeed

  Scenario: [48] line 499
    Given an empty graph
    When executing query:
      """
      MATCH (:Person)-->(vehicle:Car), (vehicle:Car)-->(:Company)
      RETURN count(vehicle)
      """
    Then the query should succeed

  Scenario: [49] line 506
    Given an empty graph
    When executing query:
      """
      MATCH (:Person)-->(vehicle:Car)-->(:Company)
      RETURN count(vehicle)
      """
    Then the query should succeed

  Scenario: [50] line 515
    Given an empty graph
    When executing query:
      """
      MATCH ()-->(vehicle:Car)-->(manufacturer:Company)
      WHERE manufacturer.foundedYear < 2000
      RETURN vehicle.mileage
      """
    Then the query should succeed

  Scenario: [51] line 523
    Given an empty graph
    When executing query:
      """
      MATCH (manufacturer:Company)<--(vehicle:Car)<--()
      WHERE manufacturer.foundedYear < 2000
      RETURN vehicle.mileage
      """
    Then the query should succeed

  Scenario: [52] line 533
    Given an empty graph
    When executing query:
      """
      MATCH (:Person)-->(vehicle:Car)-->(manufacturer:Company)
      WHERE manufacturer.foundedYear < 2000
      RETURN vehicle.mileage
      """
    Then the query should succeed

  Scenario: [53] line 541
    Given an empty graph
    When executing query:
      """
      MATCH (manufacturer:Company)<--(vehicle:Car)<--(:Person)
      WHERE manufacturer.foundedYear < 2000
      RETURN vehicle.mileage
      """
    Then the query should succeed

  Scenario: [54] line 551
    Given an empty graph
    When executing query:
      """
      MATCH (:Country)-->(:Company)<--(vehicle:Car)<--(:Person)
      RETURN vehicle.mileage
      """
    Then the query should succeed

  Scenario: [55] line 558
    Given an empty graph
    When executing query:
      """
      MATCH (:Person)-->(vehicle:Car)-->(:Company)<--(:Country)
      RETURN vehicle.mileage
      """
    Then the query should succeed

  Scenario: [56] line 571
    Given an empty graph
    When executing query:
      """
      RETURN "Cypher"
      """
    Then the query should succeed

  Scenario: [57] line 577
    Given an empty graph
    When executing query:
      """
      RETURN 'Cypher'
      """
    Then the query should succeed

  Scenario: [58] line 587
    Given an empty graph
    When executing query:
      """
      RETURN 'Cypher\'s a nice language', "Mats' quote: \"statement\""
      """
    Then the query should succeed

  Scenario: [59] line 593
    Given an empty graph
    When executing query:
      """
      RETURN "Cypher's a nice language", 'Mats\' quote: "statement"'
      """
    Then the query should succeed

  Scenario: [60] line 601
    Given an empty graph
    When executing query:
      """
      MATCH (`odd-ch@racter$`:`Spaced Label` {`&property`: 42})
      RETURN labels(`odd-ch@racter$`)
      """
    Then the query should succeed

  Scenario: [61] line 608
    Given an empty graph
    When executing query:
      """
      MATCH (node:NonSpacedLabel {property: 42})
      RETURN labels(node)
      """
    Then the query should succeed

  Scenario: [62] line 617
    Given an empty graph
    When executing query:
      """
      RETURN 1
      """
    Then the query should succeed

  Scenario: [63] line 623
    Given an empty graph
    When executing query:
      """
      RETURN 1
      """
    Then the query should succeed

