Feature: schema_constraints_create_constraints
  # Create constraints (schema/constraints/create-constraints.adoc)

  Scenario: [1] line 135
    Given an empty graph
    When executing query:
      """
      CREATE (book:Book {isbn: '1449356265', title: 'Graph Databases'})
      """
    Then the query should succeed

  Scenario: [2] line 153
    Given an empty graph
    When executing query:
      """
      CREATE (:Book {title: 'Spirit Walker'})-[:SEQUEL_OF {order: 1, seriesTitle: 'Chronicles of Ancient Darkness'}]->(:Book {title: 'Wolf Brother'})
      """
    Then the query should succeed

  Scenario: [3] line 233
    Given an empty graph
    When executing query:
      """
      CREATE (author:Author {name:'Virginia Woolf', surname: 'Woolf'})
      """
    Then the query should succeed

  Scenario: [4] line 251
    Given an empty graph
    When executing query:
      """
      CREATE (author:Author {name: 'Emily Brontë', surname: 'Brontë'})-[wrote:WROTE {year: 1847, location: 'Haworth, United Kingdom', published: true}]->(book:Book {title:'Wuthering Heights', isbn: 9789186579296})
      """
    Then the query should succeed

  Scenario: [5] line 473
    Given an empty graph
    When executing query:
      """
      CREATE (movie:Movie {title:'Iron Man'})
      """
    Then the query should succeed

  Scenario: [6] line 490
    Given an empty graph
    When executing query:
      """
      MATCH (movie:Movie {title:'Iron Man'})
      CREATE (movie)-[part:PART_OF {order: 3}]->(franchise:Franchise {name:'MCU'})
      """
    Then the query should succeed

  Scenario: [7] line 623
    Given an empty graph
    When executing query:
      """
      CREATE (actor:Actor {firstname: 'Keanu', surname: 'Reeves'})
      """
    Then the query should succeed

  Scenario: [8] line 641
    Given an empty graph
    When executing query:
      """
      CREATE (:Actor {firstname: 'Jensen', surname: 'Ackles'})-[:KNOWS {since: 2008, how: 'coworkers', friend: true}]->(:Actor {firstname: 'Misha', surname: 'Collins'})
      """
    Then the query should succeed

  Scenario: [9] line 1102
    Given an empty graph
    When executing query:
      """
      CREATE (book:Book {isbn: '1449356265', title: 'Graph Databases'})
      """
    Then an Error should be raised at any time: *

  Scenario: [10] line 1121
    Given an empty graph
    When executing query:
      """
      CREATE (author:Author {surname: 'Austen'})
      """
    Then an Error should be raised at any time: *

  Scenario: [11] line 1139
    Given an empty graph
    When executing query:
      """
      MATCH (movie:Movie {title:'Iron Man'}), (franchise:Franchise {name:'MCU'})
      CREATE (movie)-[part:PART_OF {order: '1'}]->(franchise)
      """
    Then an Error should be raised at any time: *

  Scenario: [12] line 1158
    Given an empty graph
    When executing query:
      """
      CREATE (actor:Actor {surname: 'Wood'})
      """
    Then an Error should be raised at any time: *

  Scenario: [13] line 1178
    Given an empty graph
    When executing query:
      """
      MATCH (author:Author {name: 'Virginia Woolf'})
      REMOVE author.name
      """
    Then an Error should be raised at any time: *

  Scenario: [14] line 1197
    Given an empty graph
    When executing query:
      """
      MATCH (actor:Actor {firstname: 'Keanu', surname: 'Reeves'})
      REMOVE actor.firstname
      """
    Then an Error should be raised at any time: *

  Scenario: [15] line 1218
    Given an empty graph
    When executing query:
      """
      MATCH (m:Movie {title: 'Iron Man'})
      SET m.title = 13
      """
    Then an Error should be raised at any time: *

  Scenario: [16] line 1270
    Given an empty graph
    When executing query:
      """
      CREATE (:Book {isbn: '9780393972832', title: 'Moby Dick'}),
             (:Book {isbn: '9780763630188', title: 'Moby Dick'})
      """
    Then the query should succeed

  Scenario: [17] line 1301
    Given an empty graph
    When executing query:
      """
      MATCH (book1:Book), (book2:Book)
      WHERE book1.title = book2.title AND NOT book1 = book2
      RETURN book1, book2
      """
    Then the query should succeed

  Scenario: [18] line 1337
    Given an empty graph
    When executing query:
      """
      MATCH ()-[wrote:WROTE]-()
      WHERE wrote.language IS NULL
      RETURN wrote
      """
    Then the query should succeed

