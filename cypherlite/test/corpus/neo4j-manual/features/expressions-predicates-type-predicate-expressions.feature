Feature: expressions_predicates_type_predicate_expressions
  # Type predicate expressions (expressions/predicates/type-predicate-expressions.adoc)

  Scenario: [1] line 21
    Given an empty graph
    When executing query:
      """
      UNWIND [42, true, 'abc', null] AS val
      RETURN val, val IS :: INTEGER AS isInteger
      """
    Then the result should be, in any order:
      | val | isInteger |
      | 42 | true |
      | true | false |
      | 'abc' | false |
      | null | true |

  Scenario: [2] line 47
    Given an empty graph
    When executing query:
      """
      WITH vector([1, 2, 3], 3, INTEGER8) AS vector
      RETURN vector IS :: VECTOR<INTEGER8>(3) AS isVector
      """
    Then the result should be, in any order:
      | isVector |
      | true |

  Scenario: [3] line 66
    Given an empty graph
    When executing query:
      """
      WITH vector([1, 2, 3], 3, INTEGER8) AS vector
      RETURN vector IS :: VECTOR AS isVector
      """
    Then the result should be, in any order:
      | isVector |
      | true |

  Scenario: [4] line 85
    Given an empty graph
    When executing query:
      """
      WITH vector([1, 2, 3], 3, INTEGER8) AS vector
      RETURN vector IS :: VECTOR<INTEGER8> AS isInteger8Vector
      """
    Then the result should be, in any order:
      | isInteger8Vector |
      | true |

  Scenario: [5] line 102
    Given an empty graph
    When executing query:
      """
      WITH vector([1, 2, 3], 3, INTEGER8) AS vector
      RETURN vector IS :: VECTOR(3) AS isDimension3Vector
      """
    Then the result should be, in any order:
      | isDimension3Vector |
      | true |

  Scenario: [6] line 121
    Given an empty graph
    When executing query:
      """
      WITH vector([1, 2, 3], 3, INTEGER8) AS vector
      RETURN vector IS :: VECTOR(5) AS isDimension5Vector
      """
    Then the result should be, in any order:
      | isDimension5Vector |
      | false |

  Scenario: [7] line 139
    Given an empty graph
    When executing query:
      """
      WITH vector([1, 2, 3], 3, INTEGER8) AS vector
      RETURN vector IS :: VECTOR<INTEGER16> AS isInteger16Vector
      """
    Then the result should be, in any order:
      | isInteger16Vector |
      | false |

  Scenario: [8] line 162
    Given an empty graph
    When executing query:
      """
      UNWIND [42, true, 'abc', null] AS val
      RETURN val, val IS NOT :: STRING AS notString
      """
    Then the result should be, in any order:
      | val | notString |
      | 42 | true |
      | true | true |
      | 'abc' | false |
      | null | false |

  Scenario: [9] line 190
    Given an empty graph
    When executing query:
      """
      RETURN
        NULL IS :: BOOLEAN AS isBoolean,
        NULL IS :: BOOLEAN NOT NULL AS isNotNullBoolean
      """
    Then the result should be, in any order:
      | isBoolean | isNotNullBoolean |
      | true | false |

  Scenario: [10] line 209
    Given an empty graph
    When executing query:
      """
      RETURN
        (null + 1) IS NOT :: DATE AS isNotDate,
        (null + 1) IS NOT :: DATE NOT NULL AS isNotNotNullDate
      """
    Then the result should be, in any order:
      | isNotDate | isNotNotNullDate |
      | false | true |

  Scenario: [11] line 227
    Given an empty graph
    When executing query:
      """
      RETURN NULL IS :: NULL AS isNull
      """
    Then the result should be, in any order:
      | isNull |
      | true |

  Scenario: [12] line 245
    Given an empty graph
    When executing query:
      """
      RETURN 1 IS :: INTEGER NOT NULL | FLOAT
      """
    Then an Error should be raised at any time: *

  Scenario: [13] line 281
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Person {name: 'Alice', age:18}),
        (:Person {name:'Bob', age:'20'}),
        (:Person {name:'Charlie', age:21})
      """
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.age IS :: INTEGER AND n.age > 18
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Charlie' | 21 |

  Scenario: [14] line 318
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Person {name: 'Alice', age:18}),
        (:Person {name:'Bob', age:'20'}),
        (:Person {name:'Charlie', age:21})
      """
    And parameters are:
      | int16param | 65537 |
    When executing query:
      """
      RETURN $int16param IS :: INTEGER AS isInteger
      """
    Then the result should be, in any order:
      | isInteger |
      | true |

  Scenario: [15] line 345
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Person {name: 'Alice', age:18}),
        (:Person {name:'Bob', age:'20'}),
        (:Person {name:'Charlie', age:21})
      """
    When executing query:
      """
      RETURN 42 IS :: ANY AS isOfTypeAny, 42 IS :: NOTHING AS isOfTypeNothing
      """
    Then the result should be, in any order:
      | isOfTypeAny | isOfTypeNothing |
      | true | false |

  Scenario: [16] line 366
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Person {name: 'Alice', age:18}),
        (:Person {name:'Bob', age:'20'}),
        (:Person {name:'Charlie', age:21})
      """
    When executing query:
      """
      UNWIND [42, 42.0, "42"] as val
      RETURN val, val IS :: INTEGER | FLOAT AS isNumber
      """
    Then the result should be, in any order:
      | val | isNumber |
      | 42 | true |
      | 42.0 | true |
      | '42' | false |

  Scenario: [17] line 397
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Person {name: 'Alice', age:18}),
        (:Person {name:'Bob', age:'20'}),
        (:Person {name:'Charlie', age:21})
      """
    When executing query:
      """
      UNWIND [[42], [42, null], [42, 42.0]] as val
      RETURN val, val IS :: LIST<INTEGER> AS isIntList
      """
    Then the result should be, in any order:
      | val | isIntList |
      | [42] | true |
      | [42, null] | true |
      | [42, 42.0] | false |

  Scenario: [18] line 416
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Person {name: 'Alice', age:18}),
        (:Person {name:'Bob', age:'20'}),
        (:Person {name:'Charlie', age:21})
      """
    When executing query:
      """
      RETURN
          [] IS :: LIST<NOTHING> AS isNothingList,
          [] IS :: LIST<INTEGER> AS isIntList,
          [] IS :: LIST<FLOAT NOT NULL> AS isFloatNotNullList
      """
    Then the result should be, in any order:
      | isNothingList | isIntList | isFloatNotNullList |
      | true | true | true |

  Scenario: [19] line 435
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Person {name: 'Alice', age:18}),
        (:Person {name:'Bob', age:'20'}),
        (:Person {name:'Charlie', age:21})
      """
    When executing query:
      """
      WITH [1, 0, true, false] AS booleanList
      RETURN booleanList IS :: LIST<BOOLEAN | INTEGER> as isMixedList
      """
    Then the result should be, in any order:
      | isMixedList |
      | true |

