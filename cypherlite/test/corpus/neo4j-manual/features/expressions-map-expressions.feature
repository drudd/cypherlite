Feature: expressions_map_expressions
  # Map expressions (expressions/map-expressions.adoc)

  Scenario: [1] line 57
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map
      RETURN map.a AS firstValue,
             map.c AS lastValue
      """
    Then the result should be, in any order:
      | firstValue | lastValue |
      | 10 | 30 |

  Scenario: [2] line 80
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30, innerMap: {x: 100, y: 200, z: 300}} AS map
      RETURN map.a AS firstOuterValue,
             map.innerMap.y AS secondInnerValue
      """
    Then the result should be, in any order:
      | firstOuterValue | secondInnerValue |
      | 10 | 200 |

  Scenario: [3] line 102
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN p AS nodePropertyMaps,
             p.name AS accessedMapValue
      """
    Then the result should be, in any order:
      | nodePropertyMaps | accessedMapValue |
      | (:Person {nationality: 'Canadian', name: 'Keanu Reeves'}) | 'Keanu Reeves' |
      | (:Person {name: 'Carrie-Anne Moss'}) | 'Carrie-Anne Moss' |

  Scenario: [4] line 129
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map,
           'a' AS dynamicKey
      RETURN map[dynamicKey] AS dynamicValue
      """
    Then the result should be, in any order:
      | dynamicValue |
      | 10 |

  Scenario: [5] line 156
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    And parameters are:
      | dynamicKey | 'a' |
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map
      RETURN map[$dynamicKey] AS dynamicValue
      """
    Then the result should be, in any order:
      | dynamicValue |
      | 10 |

  Scenario: [6] line 174
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30, innerMap: {x: 100, y: 200, z: 300}} AS map,
           'z' AS dynamicInnerKey
      RETURN map.innerMap[dynamicInnerKey] AS dynamicInnerValue
      """
    Then the result should be, in any order:
      | dynamicInnerValue |
      | 300 |

  Scenario: [7] line 196
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map,
           ['a', 'c'] AS dynamicKeys
      RETURN [key IN dynamicKeys | map[key]] AS dynamicValue
      """
    Then the result should be, in any order:
      | dynamicValue |
      | [10, 30] |

  Scenario: [8] line 214
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      MATCH (p:Person)
      LET dynamicValue = 'name'
      RETURN p[dynamicValue] AS names
      """
    Then the result should be, in any order:
      | names |
      | 'Keanu Reeves' |
      | 'Carrie-Anne Moss' |

  Scenario: [9] line 235
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map,
           'z' AS dynamicKey
      RETURN map[dynamicKey] AS dynamicValue
      """
    Then the result should be, in any order:
      | dynamicValue |
      | null |

  Scenario: [10] line 261
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map1, {d: 40, e: 50, f: 60} AS map2
      RETURN map1 + map2 AS mergedMaps
      """
    Then the result should be, in any order:
      | mergedMaps |
      | {a: 10, b: 20, c: 30, d: 40, e: 50, f: 60} |

  Scenario: [11] line 281
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map1, null AS map2
      RETURN map1 + map2 AS mergedMaps
      """
    Then the result should be, in any order:
      | mergedMaps |
      | null |

  Scenario: [12] line 300
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map1, {a: 40, b: 50} AS map2
      RETURN map1 + map2 AS mergedMaps
      """
    Then the result should be, in any order:
      | mergedMaps |
      | {a: 40, b: 50, c: 30} |

  Scenario: [13] line 348
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map
      RETURN map{.a, .c} AS projectedMap
      """
    Then the result should be, in any order:
      | projectedMap |
      | {a: 10, c: 30} |

  Scenario: [14] line 368
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)  
      RETURN p.name AS actor, collect(m{.title, .released}) AS movies
      """
    Then the result should be, in any order:
      | actor | movies |
      | 'Keanu Reeves' | [{title: 'The Matrix Resurrections', released: 2021}, {title: 'The Matrix Revolutions', released: 2003}, {title: 'The Matrix Reloaded', released: 2003}, {title: 'The Matrix', released: 1999}, {title: 'The Devils Advocate', released: 1997}] |
      | 'Carrie-Anne Moss' | [{title: 'The Matrix Resurrections', released: 2021}, {title: 'The Matrix Revolutions', released: 2003}, {title: 'The Matrix Reloaded', released: 2003}, {title: 'The Matrix', released: 1999}] |

  Scenario: [15] line 394
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map
      RETURN map{a: map.a, valueSum: map.a + map.b + map.c} AS projectedMap
      """
    Then the result should be, in any order:
      | projectedMap |
      | {a: 10, valueSum: 60} |

  Scenario: [16] line 414
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      MATCH (keanu:Person {name: 'Keanu Reeves'})-[:ACTED_IN]->(movie:Movie)
      WITH keanu, collect(movie) AS movies
      RETURN keanu {.name, totalMovies: size(movies)} AS keanuDetails
      """
    Then the result should be, in any order:
      | keanuDetails |
      | {name: 'Keanu Reeves', totalMovies: 5} |

  Scenario: [17] line 440
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      MATCH (keanu:Person {name: 'Keanu Reeves'})  
      LET dob = date('1964-09-02'), birthPlace =  'Beirut, Lebanon'
      RETURN keanu{.name, dob, birthPlace} AS projectedKeanu
      """
    Then the result should be, in any order:
      | projectedKeanu |
      | {name: 'Keanu Reeves', birthPlace: 'Beirut, Lebanon', dob: '1964-09-02'} |

  Scenario: [18] line 462
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      MATCH (actor:Person)-[:ACTED_IN]->(movie:Movie)
      WITH actor, count(movie) AS totalMovies
      RETURN actor{totalMovies, .name} AS nameAndMovies
      """
    Then the result should be, in any order:
      | nameAndMovies |
      | {name: 'Keanu Reeves', totalMovies: 5} |
      | {name: 'Carrie-Anne Moss', totalMovies: 4} |

  Scenario: [19] line 489
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 10, b: 20, c: 30} AS map
      RETURN map{.*} AS projectedMap
      """
    Then the result should be, in any order:
      | projectedMap |
      | {a: 10, b: 20, c: 30} |

  Scenario: [20] line 510
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      MATCH (keanu:Person {name: 'Keanu Reeves'})
      RETURN keanu{.*} AS allKeanuProperties
      """
    Then the result should be, in any order:
      | AllKeanuProperties |
      | {nationality: 'Canadian', name: 'Keanu Reeves'} |

  Scenario: [21] line 568
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 1, b: 2, c: 3} AS map
      RETURN {k: v IN map | k : v * 10} AS result
      """
    Then the result should be, in any order:
      | result |
      | {a: 10, b: 20, c: 30} |

  Scenario: [22] line 587
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 1, b: 2, c: 3, d: null, e: null} AS map
      RETURN {k: v IN map WHERE v IS NOT NULL | k : v} AS result
      """
    Then the result should be, in any order:
      | result |
      | {a: 1, b: 2, c: 3} |

  Scenario: [23] line 605
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: 1, b: 2, c: 3} AS map
      RETURN {k: v IN map | 'a' : v * 10} AS result
      """
    Then the result should be, in any order:
      | result |
      | {a: 30} |

  Scenario: [24] line 626
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH {a: {aa: 1, ab: 2}, b: {ba: 1, bb: 2}} AS nestedMap
      RETURN {k: v IN nestedMap | k : {innerK: innerV IN v | innerK : innerV * 10}} AS result
      """
    Then the result should be, in any order:
      | result |
      | {a: {aa: 10, ab: 20}, b: {ba: 10, bb: 20}} |

  Scenario: [25] line 646
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH ['a', 'b', 'c'] AS list
      RETURN {item IN list | item : item + '!' } AS result
      """
    Then the result should be, in any order:
      | result |
      | {a: 'a!', b: 'b!', c: 'c!'} |

  Scenario: [26] line 665
    Given an empty graph
    And having executed:
      """
      CREATE (keanu:Person {name: 'Keanu Reeves', nationality: 'Canadian'}),
             (carrieAnne:Person {name: 'Carrie-Anne Moss'}),
             (theMatrixRevolutions:Movie {title: 'The Matrix Revolutions', released: 2003}),
             (theMatrixReloaded:Movie {title: 'The Matrix Reloaded', released: 2003}),
             (theMatrix:Movie {title: 'The Matrix', released: 1999}),
             (theDevilsAdvocate:Movie {title: 'The Devils Advocate', released: 1997}),
             (theMatrixResurrections:Movie {title: 'The Matrix Resurrections', released: 2021}),

             (keanu)-[:ACTED_IN]->(theMatrix),
             (keanu)-[:ACTED_IN]->(theMatrixRevolutions),
             (keanu)-[:ACTED_IN]->(theMatrixReloaded),
             (keanu)-[:ACTED_IN]->(theMatrixResurrections),
             (keanu)-[:ACTED_IN]->(theDevilsAdvocate),

             (carrieAnne)-[:ACTED_IN]->(theMatrix),
             (carrieAnne)-[:ACTED_IN]->(theMatrixRevolutions),
             (carrieAnne)-[:ACTED_IN]->(theMatrixReloaded),
             (carrieAnne)-[:ACTED_IN]->(theMatrixResurrections)
      """
    When executing query:
      """
      WITH range(0, 10) AS list
      RETURN {i IN list WHERE i % 2 = 0 | toString(i) : i * 10} AS result
      """
    Then the result should be, in any order:
      | result |
      | {`0`: 0, `2`: 20, `4`: 40, `6`: 60, `8`: 80, `10`: 100} |

