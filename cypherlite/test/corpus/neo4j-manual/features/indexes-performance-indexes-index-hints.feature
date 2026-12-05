Feature: indexes_performance_indexes_index_hints
  # Index hints for the Cypher planner (indexes/performance-indexes/index-hints.adoc)

  Scenario: [1] line 61
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH
        (s:Scientist {born: 1850})-[:RESEARCHED]->
        (sc:Science)<-[i:INVENTED_BY {year: 560}]-
        (p:Pioneer {born: 525})-[:LIVES_IN]->
        (c:City)-[:PART_OF]->
        (cc:Country {formed: 411})
      RETURN *
      """
    Then the query should succeed

  Scenario: [2] line 161
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH
        (s:Scientist {born: 1850})-[:RESEARCHED]->
        (sc:Science)<-[i:INVENTED_BY {year: 560}]-
        (p:Pioneer {born: 525})-[:LIVES_IN]->
        (c:City)-[:PART_OF]->
        (cc:Country {formed: 411})
      USING INDEX p:Pioneer(born)
      RETURN *
      """
    Then the query should succeed

  Scenario: [3] line 218
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH (c:Country)
      USING TEXT INDEX c:Country(name)
      WHERE c.name = 'Country7'
      RETURN *
      """
    Then the query should succeed

  Scenario: [4] line 256
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH
        (s:Scientist {born: 1850})-[:RESEARCHED]->
        (sc:Science)<-[i:INVENTED_BY {year: 560}]-
        (p:Pioneer {born: 525})-[:LIVES_IN]->
        (c:City)-[:PART_OF]->
        (cc:Country {formed: 411})
      USING INDEX i:INVENTED_BY(year)
      RETURN *
      """
    Then the query should succeed

  Scenario: [5] line 312
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH ()-[i:INVENTED_BY]->()
      USING TEXT INDEX i:INVENTED_BY(location)
      WHERE i.location = 'Location7'
      RETURN *
      """
    Then the query should succeed

  Scenario: [6] line 351
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH
        (s:Scientist {born: 1850})-[:RESEARCHED]->
        (sc:Science)<-[i:INVENTED_BY {year: 560}]-
        (p:Pioneer {born: 525})-[:LIVES_IN]->
        (c:City)-[:PART_OF]->
        (cc:Country {formed: 411})
      USING INDEX s:Scientist(born)
      USING INDEX cc:Country(formed)
      RETURN *
      """
    Then the query should succeed

  Scenario: [7] line 412
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH (country:Country)
      USING INDEX country:Country(name)
      USING INDEX country:Country(formed)
      WHERE country.formed = 500 OR country.name STARTS WITH "A"
      RETURN *
      """
    Then the query should succeed

  Scenario: [8] line 467
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH
        (s:Scientist {born: 1850})-[:RESEARCHED]->
        (sc:Science)<-[i:INVENTED_BY {year: 560}]-
        (p:Pioneer {born: 525})-[:LIVES_IN]->
        (c:City)-[:PART_OF]->
        (cc:Country {formed: 411})
      USING SCAN s:Scientist
      RETURN *
      """
    Then the query should succeed

  Scenario: [9] line 524
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH
        (s:Scientist {born: 1850})-[:RESEARCHED]->
        (sc:Science)<-[i:INVENTED_BY {year: 560}]-
        (p:Pioneer {born: 525})-[:LIVES_IN]->
        (c:City)-[:PART_OF]->
        (cc:Country {formed: 411})
      USING SCAN i:INVENTED_BY
      RETURN *
      """
    Then the query should succeed

  Scenario: [10] line 580
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH (person)
      USING SCAN person:Pioneer
      USING SCAN person:Scientist
      WHERE person:Pioneer OR person:Scientist
      RETURN *
      """
    Then the query should succeed

  Scenario: [11] line 633
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH
        (s:Scientist {born: 1850})-[:RESEARCHED]->
        (sc:Science)<-[i:INVENTED_BY {year: 560}]-
        (p:Pioneer {born: 525})-[:LIVES_IN]->
        (c:City)-[:PART_OF]->
        (cc:Country {formed: 411})
      USING INDEX s:Scientist(born)
      USING INDEX cc:Country(formed)
      USING JOIN ON p
      RETURN *
      """
    Then the query should succeed

  Scenario: [12] line 697
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH (s:Scientist {born: 1850})
      OPTIONAL MATCH (s)-[:RESEARCHED]->(sc:Science)
      RETURN *
      """
    Then the query should succeed

  Scenario: [13] line 733
    Given an empty graph
    And having executed:
      """
      FOREACH(i IN range(1, 100) |
        CREATE (:Scientist {born: 1800 + i})-[:RESEARCHED]->
               (:Science)<-[:INVENTED_BY {year: 530 + (i % 50), location: 'Location' + i}]-
               (:Pioneer {born: 500 + (i % 50)})-[:LIVES_IN]->
               (:City)-[:PART_OF]->
               (:Country {formed: 400 + i, name:'Country' + i})
      )
      """
    When executing query:
      """
      PROFILE
      MATCH (s:Scientist {born: 1850})
      OPTIONAL MATCH (s)-[:RESEARCHED]->(sc:Science)
      USING JOIN ON s
      RETURN *
      """
    Then the query should succeed

