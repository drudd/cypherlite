Feature: clauses_clause_composition
  # Clause composition (clauses/clause-composition.adoc)

  Scenario: [1] line 74
    Given an empty graph
    When executing query:
      """
      MATCH (john:Person {name: 'John'})
      MATCH (john)-[:FRIEND]->(friend)
      RETURN friend.name AS friendName
      """
    Then the query should succeed

  Scenario: [2] line 144
    Given an empty graph
    When executing query:
      """
      MATCH (j:Person {name: 'John'})-[:FRIEND]->(f)
      SET f.degreesFromJohn = 1
      MATCH (f)-[:FRIEND]->(f2)
      SET f2.degreesFromJohn = f.degreesFromJohn + 1
      RETURN f.name AS friendName, 
             f.degreesFromJohn AS friendDegree, 
             f2.name AS friendOfFriendName, 
             f2.degreesFromJohn AS friendOfFriendDegree
      """
    Then the query should succeed

  Scenario: [3] line 161
    Given an empty graph
    When executing query:
      """
      MATCH (j:Person) WHERE j.name STARTS WITH "J"
      CREATE (j)-[:FRIEND]->(jj:Person {name: "Jay-jay"})
      """
    Then the query should succeed

  Scenario: [4] line 321
    Given an empty graph
    When executing query:
      """
      UNWIND ["Max", "Lune"] AS dogName
      CREATE (n:Dog {name: dogName})
      WITH n
      MATCH (d:Dog)
      RETURN COUNT(*)
      """
    Then the query should succeed

  Scenario: [5] line 427
    Given an empty graph
    When executing query:
      """
      CREATE (jj:Person {name: "Jay-jay"})
      RETURN count(*) AS count
        UNION
      MATCH (j:Person) WHERE j.name STARTS WITH "J"
      RETURN count(*) AS count
      """
    Then the query should succeed

  Scenario: [6] line 694
    Given an empty graph
    When executing query:
      """
      MATCH (john:Person {name: 'John'})
      SET john.friends = []
      WITH john
      MATCH (john)-[:FRIEND]->(friend)
      WITH john, friend
      CALL (john, friend) {
        WITH john.friends AS friends
        SET john.friends = friends + friend.name
      }
      """
    Then the query should succeed

