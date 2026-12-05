Feature: queries_concepts
  # Core concepts (queries/concepts.adoc)

  Scenario: [1] line 20
    Given an empty graph
    When executing query:
      """
      MATCH (n:Person {name:'Anna'})
      RETURN n.born AS birthYear
      """
    Then the query should succeed

  Scenario: [2] line 46
    Given an empty graph
    When executing query:
      """
      MATCH (:Person {name: 'Anna'})-[r:KNOWS WHERE r.since < 2020]->(friend:Person)
      RETURN count(r) As numberOfFriends
      """
    Then the query should succeed

  Scenario: [3] line 65
    Given an empty graph
    When executing query:
      """
      MATCH (n:Person {name: 'Anna'})-[:KNOWS]-{1,5}(friend:Person WHERE n.born < friend.born)
      RETURN DISTINCT friend.name AS youngerConnections
      """
    Then the query should succeed

  Scenario: [4] line 78
    Given an empty graph
    When executing query:
      """
      MATCH p = SHORTEST 1 (:Person {name: 'Anna'})-[:KNOWS]-+(:Person {nationality: 'Canadian'})
      RETURN p
      """
    Then the query should succeed

