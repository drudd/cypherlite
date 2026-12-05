Feature: values_and_types_vector
  # Vectors (values-and-types/vector.adoc)

  Scenario: [1] line 64
    Given an empty graph
    When executing query:
      """
      RETURN vector([1, 2, 3], 3, INTEGER) AS vector
      """
    Then the query should succeed

  Scenario: [2] line 93
    Given an empty graph
    And parameters are:
      | integerList | [1, 2, 3, 4, 5] |
    When executing query:
      """
      RETURN vector($integerList, 5, INTEGER8) AS vector
      """
    Then the query should succeed

  Scenario: [3] line 126
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label {vectorProp: vector([1,2,3], 3, INTEGER)})
      RETURN n.vectorProp AS vectorProp
      """
    Then the query should succeed

  Scenario: [4] line 156
    Given an empty graph
    And parameters are:
      | floatList | [1.3, 2.4, 3.1, 4.4, 5.9] |
    When executing query:
      """
      CREATE (n:Label {vectorProp: vector($floatList, 5, FLOAT)})
      RETURN n.vectorProp AS vectorProp
      """
    Then the query should succeed

  Scenario: [5] line 213
    Given an empty graph
    When executing query:
      """
      RETURN VECTOR([128], 1, INT8)
      // 22N28: data exception - overflow error. The result of the operation 'vector()' has caused an overflow.
      //   22003: data exception - numeric value out of range. The numeric value 128 is outside the required range.
      """
    Then the query should succeed

  Scenario: [6] line 225
    Given an empty graph
    When executing query:
      """
      RETURN VECTOR([987374677], 1, FLOAT32)
      // vector([9.8737466E8], 1, FLOAT32 NOT NULL)
      """
    Then the query should succeed

  Scenario: [7] line 233
    Given an empty graph
    When executing query:
      """
      RETURN VECTOR([1.2], 1, INT)
      // vector([1], 1, INTEGER NOT NULL)
      """
    Then the query should succeed

