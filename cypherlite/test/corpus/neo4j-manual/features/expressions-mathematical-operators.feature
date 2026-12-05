Feature: expressions_mathematical_operators
  # Mathematical operators (expressions/mathematical-operators.adoc)

  Scenario: [1] line 26
    Given an empty graph
    When executing query:
      """
      RETURN 10 + 5 AS result
      """
    Then the result should be, in any order:
      | result |
      | 15 |

  Scenario: [2] line 43
    Given an empty graph
    When executing query:
      """
      RETURN + 5 AS result
      """
    Then the result should be, in any order:
      | result |
      | 5 |

  Scenario: [3] line 61
    Given an empty graph
    When executing query:
      """
      RETURN 10 - 5 AS result
      """
    Then the result should be, in any order:
      | result |
      | 5 |

  Scenario: [4] line 78
    Given an empty graph
    When executing query:
      """
      RETURN - 5 AS result
      """
    Then the result should be, in any order:
      | result |
      | -5 |

  Scenario: [5] line 95
    Given an empty graph
    When executing query:
      """
      RETURN 10 * 5 AS result
      """
    Then the result should be, in any order:
      | result |
      | 50 |

  Scenario: [6] line 113
    Given an empty graph
    When executing query:
      """
      RETURN 10 / 5 AS result
      """
    Then the result should be, in any order:
      | result |
      | 2 |

  Scenario: [7] line 131
    Given an empty graph
    When executing query:
      """
      RETURN 10 % 3 AS result
      """
    Then the result should be, in any order:
      | result |
      | 1 |

  Scenario: [8] line 150
    Given an empty graph
    When executing query:
      """
      RETURN 10 ^ 5 AS result
      """
    Then the result should be, in any order:
      | result |
      | 100000.0 |

  Scenario: [9] line 168
    Given an empty graph
    When executing query:
      """
      CREATE (p:Product {price: 10})
      SET p.discountPrice = p.price * (1 - 0.15)
      RETURN p.discountPrice AS discountPrice
      """
    Then the result should be, in any order:
      | discountPrice |
      | 8.5 |

  Scenario: [10] line 238
    Given an empty graph
    When executing query:
      """
      RETURN -50 + 6 * 3 - 100 / 5 ^ 2 % 12 AS result1, 
             (((-50) + (6 * 3)) - ((100 / (5 ^ 2)) % 12)) AS result2
      """
    Then the result should be, in any order:
      | result1 | result2 |
      | -36.0 | -36.0 |

  Scenario: [11] line 272
    Given an empty graph
    When executing query:
      """
      RETURN (-50 + 6) * 3 - 100 / 5 ^ 2 % 12 AS result
      """
    Then the result should be, in any order:
      | result |
      | -136.0 |

