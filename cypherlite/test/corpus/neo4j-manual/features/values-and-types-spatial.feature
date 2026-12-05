Feature: values_and_types_spatial
  # Spatial values (values-and-types/spatial.adoc)

  Scenario: [1] line 77
    Given an empty graph
    When executing query:
      """
      WITH
        point({latitude: toFloat('13.43'), longitude: toFloat('56.21')}) AS p1,
        point({latitude: toFloat('13.10'), longitude: toFloat('56.41')}) AS p2
      RETURN toInteger(point.distance(p1, p2)/1000) AS km
      """
    Then the result should be, in any order:
      |  |
      | 42 |

  Scenario: [2] line 114
    Given an empty graph
    When executing query:
      """
      WITH
        point({x: 3, y: 0}) AS p2d,
        point({x: 0, y: 4, z: 1}) AS p3d
      RETURN
        point.distance(p2d, p3d) AS bad,
        point.distance(p2d, point({x: p3d.x, y: p3d.y})) AS good
      """
    Then the result should be, in any order:
      |  |  |
      | null | 5.0 |

  Scenario: [3] line 160
    Given an empty graph
    When executing query:
      """
      RETURN
        point({x: 3, y: 0}) AS cartesian_2d,
        point({x: 0, y: 4, z: 1}) AS cartesian_3d,
        point({latitude: 12, longitude: 56}) AS geo_2d,
        point({latitude: 12, longitude: 56, height: 1000}) AS geo_3d
      """
    Then the query should succeed

  Scenario: [4] line 209
    Given an empty graph
    When executing query:
      """
      WITH point({x: 3, y: 4}) AS p
      RETURN
        p.x AS x,
        p.y AS y,
        p.crs AS crs,
        p.srid AS srid
      """
    Then the result should be, in any order:
      |  |  |  |  |
      | 3.0 | 4.0 | 'cartesian' | 7203 |

  Scenario: [5] line 230
    Given an empty graph
    When executing query:
      """
      WITH point({latitude: 3, longitude: 4, height: 4321}) AS p
      RETURN
        p.latitude AS latitude,
        p.longitude AS longitude,
        p.height AS height,
        p.x AS x,
        p.y AS y,
        p.z AS z,
        p.crs AS crs,
        p.srid AS srid
      """
    Then the result should be, in any order:
      |  |  |  |  |  |  |  |  |
      | 3.0 | 4.0 | 4321.0 | 4.0 | 3.0 | 4321.0 | 'wgs-84-3d' | 4979 |

