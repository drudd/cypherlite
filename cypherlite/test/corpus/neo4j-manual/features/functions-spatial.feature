Feature: functions_spatial
  # Spatial functions (functions/spatial.adoc)

  Scenario: [1] line 84
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN point({longitude: 56.7, latitude: 12.78}) AS point
      """
    Then the query should succeed

  Scenario: [2] line 108
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN point({x: 2.3, y: 4.5, crs: 'WGS-84'}) AS point
      """
    Then the query should succeed

  Scenario: [3] line 133
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      MATCH (p:Office)
      RETURN point({longitude: p.longitude, latitude: p.latitude}) AS officePoint
      """
    Then the query should succeed

  Scenario: [4] line 159
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN point({longitude: 56.7, latitude: 12.78, height: 8}) AS point
      """
    Then the query should succeed

  Scenario: [5] line 184
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN point({x: 2.3, y: 4.5}) AS point
      """
    Then the query should succeed

  Scenario: [6] line 209
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN point({x: 2.3, y: 4.5, z: 2}) AS point
      """
    Then the query should succeed

  Scenario: [7] line 232
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN point(null) AS p
      """
    Then the result should be, in any order:
      | p |
      | null |

  Scenario: [8] line 291
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      WITH
        point({x: 2.3, y: 4.5, crs: 'cartesian'}) AS p1,
        point({x: 1.1, y: 5.4, crs: 'cartesian'}) AS p2
      RETURN point.distance(p1,p2) AS dist
      """
    Then the result should be, in any order:
      | dist |
      | 1.5 |

  Scenario: [9] line 318
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      WITH
        point({longitude: 12.78, latitude: 56.7, height: 100}) AS p1,
        point({latitude: 56.71, longitude: 12.79, height: 100}) AS p2
      RETURN point.distance(p1, p2) AS dist
      """
    Then the result should be, in any order:
      | dist |
      | 1269.9148706779097 |

  Scenario: [10] line 346
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      MATCH (t:TrainStation)-[:TRAVEL_ROUTE]->(o:Office)
      WITH
        point({longitude: t.longitude, latitude: t.latitude}) AS trainPoint,
        point({longitude: o.longitude, latitude: o.latitude}) AS officePoint
      RETURN round(point.distance(trainPoint, officePoint)) AS travelDistance
      """
    Then the result should be, in any order:
      | travelDistance |
      | 27842.0 |

  Scenario: [11] line 375
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN point.distance(null, point({longitude: 56.7, latitude: 12.78})) AS d
      """
    Then the result should be, in any order:
      |  |
      | null |

  Scenario: [12] line 426
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      WITH
        point({x: 0, y: 0, crs: 'cartesian'}) AS lowerLeft,
        point({x: 10, y: 10, crs: 'cartesian'}) AS upperRight
      RETURN point.withinBBox(point({x: 5, y: 5, crs: 'cartesian'}), lowerLeft, upperRight) AS result
      """
    Then the result should be, in any order:
      | result |
      | true |

  Scenario: [13] line 455
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      WITH
        point({longitude: 12.53, latitude: 55.66}) AS lowerLeft,
        point({longitude: 12.614, latitude: 55.70}) AS upperRight
      MATCH (t:TrainStation)
      WHERE point.withinBBox(point({longitude: t.longitude, latitude: t.latitude}), lowerLeft, upperRight)
      RETURN count(t)
      """
    Then the result should be, in any order:
      | count(t) |
      | 1 |

  Scenario: [14] line 485
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      WITH
        point({longitude: 179, latitude: 55.66}) AS lowerLeft,
        point({longitude: -179, latitude: 55.70}) AS upperRight
      RETURN point.withinBBox(point({longitude: 180, latitude: 55.66}), lowerLeft, upperRight) AS result
      """
    Then the result should be, in any order:
      | result |
      | true |

  Scenario: [15] line 513
    Given an empty graph
    And having executed:
      """
      CREATE
        (copenhagen:TrainStation {latitude: 55.672874, longitude: 12.564590, city: 'Copenhagen'}),
        (malmo:Office {latitude: 55.611784, longitude: 12.994341, city: 'Malmö'}),
        (copenhagen)-[:TRAVEL_ROUTE]->(malmo)
      """
    When executing query:
      """
      RETURN
        point.withinBBox(
          null,
          point({longitude: 56.7, latitude: 12.78}),
          point({longitude: 57.0, latitude: 13.0})
        ) AS in
      """
    Then the result should be, in any order:
      | in |
      | null |

