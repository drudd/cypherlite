Feature: functions_mathematical_numeric
  # Numeric functions (functions/mathematical-numeric.adoc)

  Scenario: [1] line 60
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (a), (e) WHERE a.name = 'Alice' AND e.name = 'Eskil'
      RETURN a.age, e.age, abs(a.age - e.age)
      """
    Then the result should be, in any order:
      | a.age | e.age | abs(a.age - e.age) |
      | 38 | 41 | 3 |

  Scenario: [2] line 107
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN ceil(0.1)
      """
    Then the result should be, in any order:
      | ceil(0.1) |
      | 1.0 |

  Scenario: [3] line 157
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN ceiling(0.1)
      """
    Then the result should be, in any order:
      | ceiling(0.1) |
      | 1.0 |

  Scenario: [4] line 203
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN floor(0.9)
      """
    Then the result should be, in any order:
      | floor(0.9) |
      | 0.0 |

  Scenario: [5] line 247
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN isNaN(0/0.0)
      """
    Then the result should be, in any order:
      | isNaN(0/0.0) |
      | true |

  Scenario: [6] line 283
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN rand()
      """
    Then the result should be, in any order:
      | rand() |
      | 0.5460251846326871 |

  Scenario: [7] line 362
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(3.141592)
      """
    Then the result should be, in any order:
      | round(3.141592) |
      | 3.0 |

  Scenario: [8] line 384
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(-1.5)
      """
    Then the result should be, in any order:
      | round(-1.5) |
      | -1.0 |

  Scenario: [9] line 409
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(3.141592, 3)
      """
    Then the result should be, in any order:
      | round(3.141592, 3) |
      | 3.142 |

  Scenario: [10] line 433
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(-1.5, 0)
      """
    Then the result should be, in any order:
      | round(-1.5, 0) |
      | -1.0 |

  Scenario: [11] line 456
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(-1.55, 1)
      """
    Then the result should be, in any order:
      | round(-1.55, 1) |
      | -1.6 |

  Scenario: [12] line 483
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(1.249, 1, 'UP') AS positive,
      round(-1.251, 1, 'UP') AS negative,
      round(1.25, 1, 'UP') AS positiveTie,
      round(-1.35, 1, 'UP') AS negativeTie
      """
    Then the result should be, in any order:
      | positive | negative | positiveTie | negativeTie |
      | 1.3 | -1.3 | 1.3 | -1.4 |

  Scenario: [13] line 510
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(1.249, 1, 'DOWN') AS positive,
      round(-1.251, 1, 'DOWN') AS negative,
      round(1.25, 1, 'DOWN') AS positiveTie,
      round(-1.35, 1, 'DOWN') AS negativeTie
      """
    Then the query should succeed

  Scenario: [14] line 536
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(1.249, 1, 'CEILING') AS positive,
      round(-1.251, 1, 'CEILING') AS negative,
      round(1.25, 1, 'CEILING') AS positiveTie,
      round(-1.35, 1, 'CEILING') AS negativeTie
      """
    Then the result should be, in any order:
      | positive | negative | positiveTie | negativeTie |
      | 1.3 | -1.2 | 1.3 | -1.3 |

  Scenario: [15] line 562
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(1.249, 1, 'FLOOR') AS positive,
      round(-1.251, 1, 'FLOOR') AS negative,
      round(1.25, 1, 'FLOOR') AS positiveTie,
      round(-1.35, 1, 'FLOOR') AS negativeTie
      """
    Then the result should be, in any order:
      | positive | negative | positiveTie | negativeTie |
      | 1.2 | -1.3 | 1.2 | -1.4 |

  Scenario: [16] line 588
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(1.249, 1, 'HALF_UP') AS positive,
      round(-1.251, 1, 'HALF_UP') AS negative,
      round(1.25, 1, 'HALF_UP') AS positiveTie,
      round(-1.35, 1, 'HALF_UP') AS negativeTie
      """
    Then the result should be, in any order:
      | positive | negative | positiveTie | negativeTie |
      | 1.2 | -1.3 | 1.3 | -1.4 |

  Scenario: [17] line 613
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(1.249, 1, 'HALF_DOWN') AS positive,
      round(-1.251, 1, 'HALF_DOWN') AS negative,
      round(1.25, 1, 'HALF_DOWN') AS positiveTie,
      round(-1.35, 1, 'HALF_DOWN') AS negativeTie
      """
    Then the result should be, in any order:
      | positive | negative | positiveTie | negativeTie |
      | 1.2 | -1.3 | 1.2 | -1.3 |

  Scenario: [18] line 639
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN round(1.249, 1, 'HALF_EVEN') AS positive,
      round(-1.251, 1, 'HALF_EVEN') AS negative,
      round(1.25, 1, 'HALF_EVEN') AS positiveTie,
      round(-1.35, 1, 'HALF_EVEN') AS negativeTie
      """
    Then the result should be, in any order:
      | positive | negative | positiveTie | negativeTie |
      | 1.2 | -1.3 | 1.2 | -1.4 |

  Scenario: [19] line 687
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Adminstrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN sign(-17), sign(0.1)
      """
    Then the result should be, in any order:
      | sign(-17) | sign(0.1) |
      | -1 | 1 |

