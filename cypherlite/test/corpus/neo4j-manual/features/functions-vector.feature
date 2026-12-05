Feature: functions_vector
  # Vector functions (functions/vector.adoc)

  Scenario: [1] line 41
    Given an empty graph
    When executing query:
      """
      RETURN vector([1, 2, 3], 3, INTEGER) AS vector
      """
    Then the query should succeed

  Scenario: [2] line 62
    Given an empty graph
    When executing query:
      """
      RETURN vector("[1.05000e+00, 0.123, 5]", 3, FLOAT) AS vector
      """
    Then the query should succeed

  Scenario: [3] line 83
    Given an empty graph
    When executing query:
      """
      RETURN vector(null, 3, FLOAT32) AS nullVectorValue,
             vector([1, 2, 3], null, INTEGER8) AS nullDimension
      """
    Then the result should be, in any order:
      | nullVectorValue | nullDimension |
      | null | null |

  Scenario: [4] line 197
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Node { id: 1, vector: vector([1.0, 4.0, 2.0], 3, FLOAT32) }),
        (:Node { id: 2, vector: vector([3.0, -2.0, 1.0], 3, FLOAT32) }),
        (:Node { id: 3, vector: vector([2.0, 8.0, 3.0], 3, FLOAT32) })
      """
    And parameters are:
      | query | [4.0, 5.0, 6.0] |
    When executing query:
      """
      MATCH (node:Node)
      WITH node, vector.similarity.euclidean($query, node.vector) AS score
      RETURN node, score
      ORDER BY score DESCENDING
      LIMIT 2
      """
    Then the query should succeed

  Scenario: [5] line 248
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Node { id: 1, vector: vector([1.0, 4.0, 2.0], 3, FLOAT32) }),
        (:Node { id: 2, vector: vector([3.0, -2.0, 1.0], 3, FLOAT32) }),
        (:Node { id: 3, vector: vector([2.0, 8.0, 3.0], 3, FLOAT32) })
      """
    When executing query:
      """
      RETURN vector_dimension_count(vector([1, 2, 3], 3, INTEGER8)) AS size
      """
    Then the result should be, in any order:
      | size |
      | 3 |

  Scenario: [6] line 319
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Node { id: 1, vector: vector([1.0, 4.0, 2.0], 3, FLOAT32) }),
        (:Node { id: 2, vector: vector([3.0, -2.0, 1.0], 3, FLOAT32) }),
        (:Node { id: 3, vector: vector([2.0, 8.0, 3.0], 3, FLOAT32) })
      """
    When executing query:
      """
      RETURN vector_distance(vector([1, 2, 3], 3, INTEGER8), vector([1, 2, 4], 3, INTEGER8), COSINE) AS distance
      """
    Then the result should be, in any order:
      | distance |
      | 0.008539855480194092 |

  Scenario: [7] line 341
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Node { id: 1, vector: vector([1.0, 4.0, 2.0], 3, FLOAT32) }),
        (:Node { id: 2, vector: vector([3.0, -2.0, 1.0], 3, FLOAT32) }),
        (:Node { id: 3, vector: vector([2.0, 8.0, 3.0], 3, FLOAT32) })
      """
    When executing query:
      """
      RETURN vector_distance(vector([1.0, 5.0, 3.0, 6.7], 4, FLOAT32), vector([5.0, 2.5, 3.1, 9.0], 4, FLOAT32), EUCLIDEAN)
      """
    Then the result should be, in any order:
      | distance |
      | 5.248809337615967 |

  Scenario: [8] line 398
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Node { id: 1, vector: vector([1.0, 4.0, 2.0], 3, FLOAT32) }),
        (:Node { id: 2, vector: vector([3.0, -2.0, 1.0], 3, FLOAT32) }),
        (:Node { id: 3, vector: vector([2.0, 8.0, 3.0], 3, FLOAT32) })
      """
    When executing query:
      """
      RETURN vector_norm(vector([1.0, 5.0, 3.0, 6.7], 4, FLOAT32), EUCLIDEAN) AS norm
      """
    Then the result should be, in any order:
      | norm |
      | 8.93812084197998 |

  Scenario: [9] line 420
    Given an empty graph
    And having executed:
      """
      CREATE
        (:Node { id: 1, vector: vector([1.0, 4.0, 2.0], 3, FLOAT32) }),
        (:Node { id: 2, vector: vector([3.0, -2.0, 1.0], 3, FLOAT32) }),
        (:Node { id: 3, vector: vector([2.0, 8.0, 3.0], 3, FLOAT32) })
      """
    When executing query:
      """
      RETURN vector_norm(vector([1.0, 5.0, 3.0, 6.7], 4, FLOAT32), MANHATTAN) AS norm
      """
    Then the result should be, in any order:
      | norm |
      | 15.699999809265137 |

