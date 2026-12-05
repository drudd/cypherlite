Feature: functions_scalar
  # Scalar functions (functions/scalar.adoc)

  Scenario: [1] line 169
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
      RETURN char_length('Alice')
      """
    Then the result should be, in any order:
      | char_length('Alice') |
      | 5 |

  Scenario: [2] line 217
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
      RETURN character_length('Alice')
      """
    Then the result should be, in any order:
      | character_length('Alice') |
      | 5 |

  Scenario: [3] line 263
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
      MATCH (a)
      WHERE a.name = 'Alice'
      RETURN coalesce(a.hairColor, a.eyes)
      """
    Then the result should be, in any order:
      | coalesce(a.hairColor, a.eyes) |
      | 'Brown' |

  Scenario: [4] line 322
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
      MATCH (n:Developer)
      RETURN elementId(n)
      """
    Then the result should be, in any order:
      | elementId(n) |
      | '4:d8d172ec-96d8-4364-8f5d-9353d776aeb3:0' |

  Scenario: [5] line 345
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
      MATCH (:Developer)-[r]-()
      RETURN elementId(r)
      """
    Then the result should be, in any order:
      |  |
      | '5:d8d172ec-96d8-4364-8f5d-9353d776aeb3:0' |
      | '5:d8d172ec-96d8-4364-8f5d-9353d776aeb3:1' |

  Scenario: [6] line 389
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
      MATCH (x:Developer)-[r]-()
      RETURN endNode(r)
      """
    Then the result should be, in any order:
      | endNode(r) |
      | {name: 'Bob', age: 25, eyes: 'Blue'} |
      | {name: 'Charlie', age: 53, eyes: 'Green'} |

  Scenario: [7] line 435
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
      MATCH (a)
      WHERE a.name = 'Eskil'
      RETURN a.likedColors, head(a.likedColors)
      """
    Then the result should be, in any order:
      | a.likedColors+ | +head(a.likedColors) |
      | ['Pink', 'Yellow', 'Black'] | 'Pink' |

  Scenario: [8] line 511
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
      MATCH (a)
      RETURN id(a)
      """
    Then the result should be, in any order:
      | id(a) |
      | 0 |
      | 1 |
      | 2 |
      | 3 |
      | 4 |

  Scenario: [9] line 565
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
      MATCH (a)
      WHERE a.name = 'Eskil'
      RETURN a.likedColors, last(a.likedColors)
      """
    Then the result should be, in any order:
      | a.liked_colors | last(a.liked_colors) |
      | ['Pink', 'Yellow', 'Black'] | 'Black' |

  Scenario: [10] line 615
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
      MATCH p = (a)-->(b)-->(c)
      WHERE a.name = 'Alice'
      RETURN length(p)
      """
    Then the result should be, in any order:
      | length(p) |
      | 2 |
      | 2 |
      | 2 |

  Scenario: [11] line 671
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
      MATCH p = (a)-->(b)-->(c)
      WHERE a.name = 'Alice'
      RETURN path_length(p)
      """
    Then the result should be, in any order:
      | path_length(p) |
      | 2 |
      | 2 |
      | 2 |

  Scenario: [12] line 716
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
      RETURN nullIf(4, 4)
      """
    Then the result should be, in any order:
      | nullIf(4, 4) |
      | null |

  Scenario: [13] line 740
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
      RETURN nullIf("abc", "def")
      """
    Then the result should be, in any order:
      | nullIf("abc", "def") |
      | 'abc' |

  Scenario: [14] line 766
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
      MATCH (a)
      RETURN a.name AS name, coalesce(nullIf(a.eyes, "Brown"), "Hazel") AS eyeColor
      """
    Then the result should be, in any order:
      | name | eyeColor |
      | 'Alice' | 'Hazel' |
      | 'Bob' | 'Blue' |
      | 'Charlie' | 'Green' |
      | 'Daniel' | 'Hazel' |
      | 'Eskil' | 'Blue' |

  Scenario: [15] line 816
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
      CREATE (p:Person {name: 'Stefan', city: 'Berlin'})
      RETURN properties(p)
      """
    Then the result should be, in any order:
      | properties(p) |
      | {city: 'Berlin', name: 'Stefan'} |

  Scenario: [16] line 852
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
      RETURN randomUUID() AS uuid
      """
    Then the result should be, in any order:
      | uuid |
      | '9f4c297d-309a-4743-a196-4525b96135c1' |

  Scenario: [17] line 898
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
      RETURN size(['Alice', 'Bob'])
      """
    Then the result should be, in any order:
      | size(['Alice', 'Bob']) |
      | 2 |

  Scenario: [18] line 923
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
      MATCH (a)
      WHERE a.name = 'Alice'
      RETURN size([p=(a)-->()-->() | p]) AS fof
      """
    Then the result should be, in any order:
      | fof |
      | 3 |

  Scenario: [19] line 949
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
      MATCH (a)
      WHERE size(a.name) > 6
      RETURN size(a.name)
      """
    Then the result should be, in any order:
      | size(a.name) |
      | 7 |

  Scenario: [20] line 974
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
      RETURN size(vector([1, 2, 3], 3, INTEGER8)) AS size
      """
    Then the result should be, in any order:
      | size |
      | 3 |

  Scenario: [21] line 1022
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
      MATCH (x:Developer)-[r]-()
      RETURN startNode(r)
      """
    Then the result should be, in any order:
      |  |
      | {name: 'Alice', age: 38, eyes: 'Brown'} |
      | {name: 'Alice', age: 38, eyes: 'Brown'} |

  Scenario: [22] line 1069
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
      RETURN timestamp()
      """
    Then the result should be, in any order:
      | timestamp() |
      | 1655201331965 |

  Scenario: [23] line 1118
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
      RETURN toBoolean('true'), toBoolean('not a boolean'), toBoolean(0)
      """
    Then the result should be, in any order:
      | toBoolean('true') | toBoolean('not a boolean') | toBoolean(0) |
      | true | null | false |

  Scenario: [24] line 1165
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
      RETURN toBooleanOrNull('true'), toBooleanOrNull('not a boolean'), toBooleanOrNull(0), toBooleanOrNull(1.5)
      """
    Then the result should be, in any order:
      | toBooleanOrNull('true') | toBooleanOrNull('not a boolean') | toBooleanOrNull(0) | toBooleanOrNull(1.5) |
      | true | null | false | null |

  Scenario: [25] line 1210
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
      RETURN toFloat('11.5'), toFloat('not a number')
      """
    Then the result should be, in any order:
      | toFloat('11.5') | toFloat('not a number') |
      | 11.5 | null |

  Scenario: [26] line 1254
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
      RETURN toFloatOrNull('11.5'), toFloatOrNull('not a number'), toFloatOrNull(true)
      """
    Then the result should be, in any order:
      | toFloatOrNull('11.5') | toFloatOrNull('not a number') | toFloatOrNull(true) |
      | 11.5 | null | null |

  Scenario: [27] line 1303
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
      RETURN toInteger('42'), toInteger('not a number'), toInteger(true)
      """
    Then the result should be, in any order:
      | toInteger('42') | toInteger('not a number') | toInteger(true) |
      | 42 | null | 1 |

  Scenario: [28] line 1352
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
      RETURN toIntegerOrNull('42'), toIntegerOrNull('not a number'), toIntegerOrNull(true), toIntegerOrNull(['A', 'B', 'C'])
      """
    Then the result should be, in any order:
      | toIntegerOrNull('42') | toIntegerOrNull('not a number') | toIntegerOrNull(true) | toIntegerOrNull(['A', 'B', 'C']) |
      | 42 | null | 1 | null |

  Scenario: [29] line 1397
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
      MATCH (n)-[r]->()
      WHERE n.name = 'Alice'
      RETURN type(r)
      """
    Then the result should be, in any order:
      | type(r) |
      | 'KNOWS' |
      | 'KNOWS' |

  Scenario: [30] line 1481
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
      UNWIND ["abc", 1, 2.0, true, [date()]] AS value
      RETURN valueType(value) AS result
      """
    Then the result should be, in any order:
      | result |
      | 'STRING NOT NULL' |
      | 'INTEGER NOT NULL' |
      | 'FLOAT NOT NULL' |
      | 'BOOLEAN NOT NULL' |
      | 'LIST<DATE NOT NULL> NOT NULL' |

