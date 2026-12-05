Feature: functions_list
  # List functions (functions/list.adoc)

  Scenario: [1] line 63
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.distinct([1, 3, 2, 4, 2, 3, 1])
      """
    Then the result should be, in any order:
      | coll.distinct([1, 3, 2, 4, 2, 3, 1]) |
      | [1, 3, 2, 4] |

  Scenario: [2] line 81
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.distinct([1, true, true, null, 'a', false, true, 1, null])
      """
    Then the result should be, in any order:
      | coll.distinct([1, true, true, null, 'a', false, true, 1, null]) |
      | [1, true, null, 'a', false] |

  Scenario: [3] line 132
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.flatten(['a', ['b', ['c']]], 2)
      """
    Then the result should be, in any order:
      | coll.flatten(['a', ['b', ['c']]], 2) |
      | ['a', 'b', 'c'] |

  Scenario: [4] line 150
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.flatten(['a', ['b', ['c']]])
      """
    Then the result should be, in any order:
      | coll.flatten(['a', ['b', ['c']]]) |
      | ['a', 'b', ['c']] |

  Scenario: [5] line 201
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasAllOf([1, 2, 3, 4], [2, 4])
      """
    Then the result should be, in any order:
      | coll.hasAllOf([1, 2, 3, 4], [2, 4]) |
      | true |

  Scenario: [6] line 217
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasAllOf([1, 2, 3], [1, 1, 2, 2, 3, 3])
      """
    Then the result should be, in any order:
      | coll.hasAllOf([1, 2, 3], [1, 1, 2, 2, 3, 3]) |
      | true |

  Scenario: [7] line 232
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasAllOf([1, 2, 3], [3, 4])
      """
    Then the result should be, in any order:
      | coll.hasAllOf([1, 2, 3], [3, 4]) |
      | false |

  Scenario: [8] line 247
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasAllOf([1, 2, 3], [1, null])
      """
    Then the result should be, in any order:
      | coll.hasAllOf([1, 2, 3], [1, null]) |
      | null |

  Scenario: [9] line 294
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasAnyOf([1, 2, 3], [3, 4, 5])
      """
    Then the result should be, in any order:
      | coll.hasAnyOf([1, 2, 3], [3, 4, 5]) |
      | true |

  Scenario: [10] line 310
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasAnyOf([1, 2, 3], [4, 5, 6])
      """
    Then the result should be, in any order:
      | coll.hasAnyOf([1, 2, 3], [4, 5, 6]) |
      | false |

  Scenario: [11] line 325
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasAnyOf([1, null], [3])
      """
    Then the result should be, in any order:
      | coll.hasAnyOf([1, null], [3]) |
      | null |

  Scenario: [12] line 372
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasNoneOf([1, 2, 3], [4, 5, 6])
      """
    Then the result should be, in any order:
      | coll.hasNoneOf([1, 2, 3], [4, 5, 6]) |
      | true |

  Scenario: [13] line 388
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasNoneOf([1, 2, 3], [3, 4, 5])
      """
    Then the result should be, in any order:
      | coll.hasNoneOf([1, 2, 3], [3, 4, 5]) |
      | false |

  Scenario: [14] line 403
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.hasNoneOf([1, null], [3])
      """
    Then the result should be, in any order:
      | coll.hasNoneOf([1, null], [3]) |
      | null |

  Scenario: [15] line 449
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.indexOf(['a', 'b', 'c', 'c'], 'c')
      """
    Then the result should be, in any order:
      | coll.indexOf(['a', 'b', 'c', 'c'], 'c') |
      | 2 |

  Scenario: [16] line 467
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.indexOf([1, 'b', false], 4.3)
      """
    Then the result should be, in any order:
      | coll.indexOf([1, 'b', false], 4.3) |
      | -1 |

  Scenario: [17] line 515
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.insert([true, 'a', 1, 5.4], 1, false)
      """
    Then the result should be, in any order:
      | coll.insert([true, 'a', 1, 5.4], 1, false) |
      | [true, false, 'a', 1, 5.4] |

  Scenario: [18] line 560
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.max([true, 'a', 1, 5.4])
      """
    Then the result should be, in any order:
      | coll.max([true, 'a', 1, 5.4]) |
      | 5.4 |

  Scenario: [19] line 605
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.min([true, 'a', 1, 5.4])
      """
    Then the result should be, in any order:
      | coll.min([true, 'a', 1, 5.4]) |
      | true |

  Scenario: [20] line 653
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.remove([true, 'a', 1, 5.4], 1)
      """
    Then the result should be, in any order:
      | coll.remove([true, 'a', 1, 5.4], 1) |
      | [true, 1, 5.4] |

  Scenario: [21] line 698
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN coll.sort([true, 'a', 1, 2])
      """
    Then the result should be, in any order:
      | coll.sort([true, 'a', 1, 2]) |
      | ['a', true, 1, 2] |

  Scenario: [22] line 748
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      WITH [1, 2, 3] AS list1, ['a', 'b', 'c'] AS list2
      RETURN coll.zip(list1, list2)
      """
    Then the result should be, in any order:
      | coll.zip(list1, list2) |
      | [[1, 'a'], [2, 'b'], [3, 'c']] |

  Scenario: [23] line 768
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      WITH [1, 2] AS list1, ['a', 'b'] AS list2, [true, false] AS list3
      RETURN coll.zip(list1, list2, list3)
      """
    Then the result should be, in any order:
      | coll.zip(list1, list2, list3) |
      | [[1, 'a', true], [2, 'b', false]] |

  Scenario: [24] line 787
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      WITH [1, 2, 3, 4] AS list1, ['a', 'b', 'c'] AS list2
      RETURN coll.zip(list1, list2)
      """
    Then the result should be, in any order:
      | coll.zip(list1, list2) |
      | [[1, 'a'], [2, 'b'], [3, 'c'], [4, null]] |

  Scenario: [25] line 806
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      WITH [1, 2, 3] AS list1, null AS list2
      RETURN coll.zip(list1, list2)
      """
    Then the result should be, in any order:
      | coll.zip(list1, list2) |
      | null |

  Scenario: [26] line 852
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (a) WHERE a.name = 'Alice'
      RETURN keys(a)
      """
    Then the result should be, in any order:
      | keys(a) |
      | ['eyes', 'name', 'age'] |

  Scenario: [27] line 901
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (a) WHERE a.name = 'Alice'
      RETURN labels(a)
      """
    Then the result should be, in any order:
      | labels(a) |
      | ['Developer'] |

  Scenario: [28] line 949
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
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
      WHERE a.name = 'Alice' AND c.name = 'Eskil'
      RETURN nodes(p)
      """
    Then the result should be, in any order:
      | nodes(p) |
      | [(:Developer {name: 'Alice', eyes: 'Brown', age: 38}), (:Administrator {name: 'Bob', eyes: 'Blue', age: 25}), (:Designer {name: 'Eskil', likedColors: ['Pink', 'Yellow', 'Black'], eyes: 'blue', age: 41})] |

  Scenario: [29] line 1000
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN range(0, 10), range(2, 18, 3), range(0, 5, -1)
      """
    Then the result should be, in any order:
      | range(0, 10) | range(2, 18, 3) | range(0, 5, -1) |
      | [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10] | [2, 5, 8, 11, 14, 17] | [] |

  Scenario: [30] line 1049
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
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
      WHERE a.name = 'Alice' AND b.name = 'Bob' AND c.name = 'Daniel'
      RETURN reduce(totalAge = 0, n IN nodes(p) | totalAge + n.age) AS reduction
      """
    Then the result should be, in any order:
      | reduction |
      | 117 |

  Scenario: [31] line 1097
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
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
      WHERE a.name = 'Alice' AND c.name = 'Eskil'
      RETURN relationships(p)
      """
    Then the result should be, in any order:
      | relationships(p) |
      | [[:KNOWS], [:MARRIED]] |

  Scenario: [32] line 1146
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      WITH [4923,'abc',521, null, 487] AS ids
      RETURN reverse(ids)
      """
    Then the result should be, in any order:
      | reverse(ids) |
      | [487, null, 521, 'abc', 4923] |

  Scenario: [33] line 1183
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (a) WHERE a.name = 'Eskil'
      RETURN a.likedColors, tail(a.likedColors)
      """
    Then the result should be, in any order:
      | a.likedColors | tail(a.likedColors) |
      | ['Pink', 'Yellow', 'Black'] | ['Yellow', 'Black'] |

  Scenario: [34] line 1234
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN toBooleanList(null) as noList,
      toBooleanList([null, null]) as nullsInList,
      toBooleanList(['a string', true, 'false', null, ['A','B']]) as mixedList
      """
    Then the result should be, in any order:
      | noList | nullsInList | mixedList |
      | null | [null, null] | [null, true, false, null, null] |

  Scenario: [35] line 1285
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN toFloatList(null) as noList,
      toFloatList([null, null]) as nullsInList,
      toFloatList(['a string', 2.5, '3.14159', null, ['A','B']]) as mixedList
      """
    Then the result should be, in any order:
      | noList | nullsInList | mixedList |
      | null | [null, null] | [null, 2.5, 3.14159, null, null] |

  Scenario: [36] line 1336
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN toIntegerList(null) as noList,
      toIntegerList([null, null]) as nullsInList,
      toIntegerList(['a string', 2, '5', null, ['A','B']]) as mixedList
      """
    Then the result should be, in any order:
      | noList | nullsInList | mixedList |
      | null | [null, null] | [null, 2, 5, null, null] |

  Scenario: [37] line 1386
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Developer {name:'Alice', age: 38, eyes: 'Brown'}),
        (bob:Administrator {name: 'Bob', age: 25, eyes: 'Blue'}),
        (charlie:Administrator {name: 'Charlie', age: 53, eyes: 'Green'}),
        (daniel:Administrator {name: 'Daniel', age: 54, eyes: 'Brown'}),
        (eskil:Designer {name: 'Eskil', age: 41, eyes: 'blue', likedColors: ['Pink', 'Yellow', 'Black']}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      RETURN toStringList(null) as noList,
      toStringList([null, null]) as nullsInList,
      toStringList(['already a string', 2, date({year:1955, month:11, day:5}), null, ['A','B']]) as mixedList
      """
    Then the result should be, in any order:
      | noList | nullsInList | mixedList |
      | null | ['null', 'null'] | ['already a string', '2', '1955-11-05', 'null', '[A, B]'] |

