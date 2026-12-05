Feature: indexes_performance_indexes_using_indexes
  # The impact of indexes on query performance (indexes/performance-indexes/using-indexes.adoc)

  Scenario: [1] line 44
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.type = 'baseball'
      RETURN count(n)
      """
    Then the query should succeed

  Scenario: [2] line 110
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.type = 'baseball'
      RETURN count(n)
      """
    Then the query should succeed

  Scenario: [3] line 170
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name CONTAINS 'William'
      RETURN n.name AS name, n.type AS type
      """
    Then the query should succeed

  Scenario: [4] line 210
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name STARTS WITH 'William'
      RETURN n.name, n.type
      """
    Then the query should succeed

  Scenario: [5] line 255
    Given an empty graph
    When executing query:
      """
      WITH {name: 'William Shakespeare'} AS varName
      MERGE (:PointOfInterest {name:varName.name})
      """
    Then the query should succeed

  Scenario: [6] line 262
    Given an empty graph
    When executing query:
      """
      WITH {name: 'William Shakespeare'} AS varName
      MERGE (:PointOfInterest {name: toString(varName.name)})
      """
    Then the query should succeed

  Scenario: [7] line 297
    Given an empty graph
    When executing query:
      """
      PROFILE 
      MATCH (n:PointOfInterest)
      WHERE point.withinBBox(
        n.location,
        point({srid: 4326, x: -73.9723702, y: 40.7697989}),
        point({srid: 4326, x: -73.9725659, y: 40.770193}))
      RETURN n.name AS name, n.type AS type
      """
    Then the query should succeed

  Scenario: [8] line 391
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (tennisPitch: PointOfInterest {name: 'pitch', type: 'tennis'})
      WITH tennisPitch
      MATCH path = shortestPath((tennisPitch)-[:ROUTE*]-(:PointOfInterest {name: 'Zoo School'}))
      WITH path, relationships(path) AS relationships
      ORDER BY length(path) ASC
      LIMIT 1
      UNWIND relationships AS rel
      RETURN length(path) AS pathLength, sum(rel.distance) AS geographicalDistance
      """
    Then the query should succeed

  Scenario: [9] line 470
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.lat = 40.7697989 AND n.name STARTS WITH 'William' AND n.type IS NOT NULL
      RETURN n.name AS name
      """
    Then the query should succeed

  Scenario: [10] line 524
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.lat = 40.769798 AND n.name STARTS WITH 'William' AND n.type IS NOT NULL
      RETURN n.name AS name
      """
    Then the query should succeed

  Scenario: [11] line 586
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH ()-[r:ROUTE]-()
      WHERE r.distance < 30
      RETURN r.distance AS distance
      ORDER BY distance
      """
    Then the query should succeed

  Scenario: [12] line 631
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH ()-[r:ROUTE]-()
      WHERE r.distance < 30
      RETURN r.distance AS distance
      ORDER BY distance
      """
    Then the query should succeed

  Scenario: [13] line 681
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (ws:PointOfInterest {name:'William Shakespeare'})
      WITH ws
      MATCH (poi:PointOfInterest)
      WHERE poi.lon > ws.lon
      RETURN poi.name AS name
      """
    Then the query should succeed

  Scenario: [14] line 723
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name IS NULL
      RETURN count(n) AS nodes
      """
    Then the query should succeed

  Scenario: [15] line 763
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name IS NULL OR n.name CONTAINS 'William'
      RETURN count(n) AS nodes
      """
    Then the query should succeed

  Scenario: [16] line 819
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name IS NOT NULL
      RETURN count(n) AS nodes
      """
    Then the query should succeed

  Scenario: [17] line 864
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name IS :: STRING NOT NULL
      RETURN count(n) AS nodes
      """
    Then the query should succeed

  Scenario: [18] line 909
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name IS NOT NULL
      RETURN count(n) AS nodes
      """
    Then the query should succeed

  Scenario: [19] line 948
    Given an empty graph
    When executing query:
      """
      PROFILE
      MATCH (n:PointOfInterest)
      WHERE n.name IS NOT NULL
      RETURN count(n) AS nodes
      """
    Then the query should succeed

