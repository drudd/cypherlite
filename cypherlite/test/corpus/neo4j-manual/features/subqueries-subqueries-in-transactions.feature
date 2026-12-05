Feature: subqueries_subqueries_in_transactions
  # CALL subqueries in transactions (subqueries/subqueries-in-transactions.adoc)

  Scenario: [1] line 52
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'file:///friends.csv' AS line
      CALL (line) {
        CREATE (:Person {name: line[1], age: toInteger(line[2])})
      } IN TRANSACTIONS
      """
    Then the query should succeed

  Scenario: [2] line 86
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      CALL (n) {
        DETACH DELETE n
      } IN TRANSACTIONS
      """
    Then the query should succeed

  Scenario: [3] line 115
    Given an empty graph
    When executing query:
      """
      MATCH (n:Label) WHERE n.prop > 100
      CALL (n) {
        DETACH DELETE n
      } IN TRANSACTIONS
      """
    Then the result should be empty

  Scenario: [4] line 163
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'file:///friends.csv' AS line
      CALL (line) {
        CREATE (:Person {name: line[1], age: toInteger(line[2])})
      } IN TRANSACTIONS OF 2 ROWS
      """
    Then the query should succeed

  Scenario: [5] line 196
    Given an empty graph
    When executing query:
      """
      MATCH (n)
      CALL (n) {
        DETACH DELETE n
      } IN TRANSACTIONS OF 2 ROWS
      """
    Then the query should succeed

  Scenario: [6] line 262
    Given an empty graph
    When executing query:
      """
      UNWIND graph.names() AS graphName
      LOAD CSV FROM 'file:///friends.csv' AS line
      CALL (graphName, line) {
        USE graph.byName( graphName )
        CREATE (:Person {name: line[1], age: toInteger(line[2])})
      } IN TRANSACTIONS
      """
    Then the query should succeed

  Scenario: [7] line 276
    Given an empty graph
    When executing query:
      """
      UNWIND graph.names() AS graphName
      CALL (graphName) {
        USE graph.byName( graphName )
        MATCH (n)
        RETURN elementId(n) AS id
      }
      CALL (graphName, id) {
        USE graph.byName( graphName )
        WITH id
        MATCH (n)
        WHERE elementId(n) = id
        DETACH DELETE n
      } IN TRANSACTIONS
      """
    Then the query should succeed

  Scenario: [8] line 328
    Given an empty graph
    When executing query:
      """
      WITH ['composite.remoteGraph1', 'composite.remoteGraph2'] AS graphs
      UNWIND [0, 0, 1, 1, 1, 1, 0, 0] AS i
      WITH graphs[i] AS g
      CALL (g) {
        USE graph.byName( g )
        CREATE ()
      } IN TRANSACTIONS OF 3 ROWS
      """
    Then the query should succeed

  Scenario: [9] line 364
    Given an empty graph
    When executing query:
      """
      UNWIND [4, 2, 1, 0] AS i
      CALL (i) {
        CREATE (:Person {num: 100/i}) // Note, fails when i = 0
      } IN TRANSACTIONS OF 2 ROWS
      RETURN i
      """
    Then an Error should be raised at any time: *

  Scenario: [10] line 384
    Given an empty graph
    When executing query:
      """
      MATCH (e:Person)
      RETURN e.num
      """
    Then the result should be, in any order:
      | e.num |
      | 25 |
      | 50 |

  Scenario: [11] line 405
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i}) // Note, fails when i = 0
        RETURN n
      } IN TRANSACTIONS
        OF 1 ROW
        ON ERROR CONTINUE
      RETURN n.num
      """
    Then the result should be, in any order:
      | n.num |
      | 100 |
      | null |
      | 50 |
      | 25 |

  Scenario: [12] line 435
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i})
        RETURN n
      } IN TRANSACTIONS
        OF 2 ROWS
        ON ERROR CONTINUE
      RETURN n.num
      """
    Then the result should be, in any order:
      | n.num |
      | null |
      | null |
      | 50 |
      | 25 |

  Scenario: [13] line 479
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i}) // Note, fails when i = 0
        RETURN n
      } IN TRANSACTIONS
        OF 1 ROW
        ON ERROR BREAK
      RETURN n.num
      """
    Then the result should be, in any order:
      | n.num |
      | 100 |
      | null |
      | null |
      | null |

  Scenario: [14] line 508
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i})
        RETURN n
      } IN TRANSACTIONS
        OF 2 ROWS
        ON ERROR BREAK
      RETURN n.num
      """
    Then the result should be, in any order:
      | n.num |
      | null |
      | null |
      | null |
      | null |

  Scenario: [15] line 549
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i}) // Note, fails when i = 0
        RETURN n
      } IN TRANSACTIONS
        OF 1 ROW
        ON ERROR FAIL
      RETURN n.num
      """
    Then an Error should be raised at any time: *

  Scenario: [16] line 593
    Given an empty graph
    When executing query:
      """
      UNWIND range(1, 100) AS i
      CALL (i) {
          MERGE (u:User {id: i})
          ON CREATE SET u.created = timestamp()
      } IN TRANSACTIONS ON ERROR RETRY
      """
    Then the query should succeed

  Scenario: [17] line 626
    Given an empty graph
    When executing query:
      """
      UNWIND range(1, 100) AS i
      CALL (i) {
          MERGE (u:User {id: i})
          ON CREATE SET u.created = timestamp()
      } IN TRANSACTIONS ON ERROR RETRY FOR 2.5 SECONDS
      """
    Then the query should succeed

  Scenario: [18] line 644
    Given an empty graph
    And parameters are:
      | duration | 10 |
    When executing query:
      """
      UNWIND range(1, 100) AS i
      CALL (i) {
          MERGE (u:User {id: i})
          ON CREATE SET u.created = timestamp()
      } IN TRANSACTIONS ON ERROR RETRY FOR $duration SECONDS
      """
    Then the query should succeed

  Scenario: [19] line 680
    Given an empty graph
    When executing query:
      """
      UNWIND range(1, 100) AS i
      CALL (i) {
          MERGE (u:User {id: i})
          ON CREATE SET u.created = timestamp()
      } IN TRANSACTIONS ON ERROR RETRY FOR 1 SECOND THEN CONTINUE
      """
    Then the query should succeed

  Scenario: [20] line 690
    Given an empty graph
    When executing query:
      """
      UNWIND range(1, 100) AS i
      CALL (i) {
          MERGE (u:User {id: i})
          ON CREATE SET u.created = timestamp()
      } IN TRANSACTIONS ON ERROR RETRY FOR 1 SECOND THEN BREAK
      """
    Then the query should succeed

  Scenario: [21] line 700
    Given an empty graph
    When executing query:
      """
      UNWIND range(1, 100) AS i
      CALL (i) {
          MERGE (u:User {id: i})
          ON CREATE SET u.created = timestamp()
      } IN TRANSACTIONS ON ERROR RETRY FOR 1 SECOND THEN FAIL
      """
    Then the query should succeed

  Scenario: [22] line 732
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i}) // Note, fails when i = 0
        RETURN n
      } IN TRANSACTIONS
        OF 1 ROW
        ON ERROR CONTINUE
        REPORT STATUS AS s
      RETURN n.num, s
      """
    Then the query should succeed

  Scenario: [23] line 759
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i}) // Note, fails when i = 0
        RETURN n
      } IN TRANSACTIONS
        OF 1 ROW
        ON ERROR BREAK
        REPORT STATUS AS s
      RETURN n.num, s.started, s.committed, s.errorMessage
      """
    Then the result should be, in any order:
      | n.num | s.started | s.committed | s.errorMessage |
      | 100 | true | true | null |
      | null | true | false | '/ by zero' |
      | null | false | false | null |
      | null | false | false | null |

  Scenario: [24] line 786
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 0, 2, 4] AS i
      CALL (i) {
        CREATE (n:Person {num: 100/i}) // Note, fails when i = 0
        RETURN n
      } IN TRANSACTIONS
        OF 1 ROW
        ON ERROR FAIL
        REPORT STATUS AS s
      RETURN n.num, s.errorMessage
      """
    Then an Error should be raised at any time: *

  Scenario: [25] line 834
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/persons.csv' AS row
      CALL (row) {
        CREATE (p:Person {tmdbId: row.person_tmdbId})
        SET p.name = row.name, p.born = row.born
      } IN 3 CONCURRENT TRANSACTIONS OF 10 ROWS
      RETURN count(*) AS personNodes
      """
    Then the result should be, in any order:
      | personNodes |
      | 444 |

  Scenario: [26] line 904
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/movies.csv' AS row
      CALL (row) {
          MERGE (m:Movie {movieId: row.movieId})
          MERGE (y:Year {year: row.year})
          MERGE (m)-[r:RELEASED_IN]->(y)
      } IN 2 CONCURRENT TRANSACTIONS OF 10 ROWS
      """
    Then an Error should be raised at any time: *

  Scenario: [27] line 923
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/movies.csv' AS row
      CALL (row) {
         MERGE (m:Movie {movieId: row.movieId})
         MERGE (y:Year {year: row.year})
         MERGE (m)-[r:RELEASED_IN]->(y)
      } IN 2 CONCURRENT TRANSACTIONS OF 10 ROWS ON ERROR CONTINUE REPORT STATUS as status
      WITH status
      WHERE status.errorMessage IS NOT NULL
      RETURN status.transactionId AS transaction, status.committed AS commitStatus, status.errorMessage AS errorMessage
      """
    Then the query should succeed

  Scenario: [28] line 982
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/movies.csv' AS row
      CALL (row) {
         MERGE (m:Movie {movieId: row.movieId})
         MERGE (y:Year {year: row.year})
         MERGE (m)-[r:RELEASED_IN]->(y)
      } IN 2 CONCURRENT TRANSACTIONS OF 10 ROWS ON ERROR RETRY FOR 3 SECONDS THEN CONTINUE REPORT STATUS AS status
      RETURN status.transactionId as transaction, status.committed AS successfulTransaction
      """
    Then the query should succeed

  Scenario: [29] line 1195
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/movies.csv' AS line
      CALL (line) {
        MERGE (m:Movie {movieId: line.movieId})
        MERGE (y:Year {year: line.year})
        MERGE (m)-[:RELEASED_IN]->(y)
      } IN CONCURRENT TRANSACTIONS
        DISJOINT BY (line.year, line.movieId)
        ON ERROR RETRY THEN CONTINUE
      """
    Then the query should succeed

  Scenario: [30] line 1248
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    When executing query:
      """
      EXPLAIN
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/intro/movies/actors.csv' AS line
      CALL (line) {
        MERGE (p:Person {name: line.person})
        MERGE (m:Movie  {title: line.movie})
        CREATE (p)-[:ACTS_IN {role: line.roles}]->(m)
      } IN CONCURRENT TRANSACTIONS
        DISJOINT BY AUTO
      """
    Then the query should succeed

  Scenario: [31] line 1307
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/movies.csv' AS line
      CALL (line) {
        MERGE (m:Movie {movieId: line.movieId})
      } IN CONCURRENT TRANSACTIONS
        DISJOINT BY NONE
      """
    Then the query should succeed

  Scenario: [32] line 1326
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/movies.csv' AS row
      CALL (row) {
         MERGE (m:Movie {movieId: row.movieId})
         MERGE (y:Year {year: row.year})
         RETURN m, y
      } IN CONCURRENT TRANSACTIONS OF 10 ROWS ON ERROR RETRY THEN CONTINUE REPORT STATUS AS nodeStatus
      CALL (m, y) {
         MERGE (m)-[r:RELEASED_IN]->(y)
      } IN TRANSACTIONS OF 10 ROWS ON ERROR RETRY THEN CONTINUE REPORT STATUS AS relationshipStatus
      RETURN nodeStatus.transactionId as nodeTransaction,
             nodeStatus.committed AS successfulNodeTransaction,
             relationshipStatus.transactionId as relationshipTransaction,
             relationshipStatus.committed AS successfulRelationshipTransaction
      """
    Then the query should succeed

  Scenario: [33] line 1440
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    When executing query:
      """
      PROFILE
      UNWIND range(1, 50000) AS i
      WITH i, i % 1000 AS sourceId, (i * 7) % 1000 AS targetId
      CALL (i, sourceId, targetId) {
        MERGE (a:Account {id: sourceId})
        MERGE (b:Account {id: targetId})
        CREATE (a)-[:TRANSFER {seq: i}]->(b)
      } IN 4 CONCURRENT TRANSACTIONS OF 100 ROWS
        DISJOINT BY (sourceId, targetId)
        ON ERROR RETRY
      """
    Then the query should succeed

