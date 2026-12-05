Feature: functions_mathematical_logarithmic
  # Logarithmic functions (functions/mathematical-logarithmic.adoc)

  Scenario: [1] line 26
    Given an empty graph
    When executing query:
      """
      RETURN e()
      """
    Then the result should be, in any order:
      |  |
      | 2.718281828459045 |

  Scenario: [2] line 73
    Given an empty graph
    When executing query:
      """
      RETURN exp(2)
      """
    Then the result should be, in any order:
      | exp(2) |
      | 7.38905609893065 |

  Scenario: [3] line 121
    Given an empty graph
    When executing query:
      """
      RETURN log(27)
      """
    Then the result should be, in any order:
      | log(27) |
      | 3.295836866004329 |

  Scenario: [4] line 177
    Given an empty graph
    When executing query:
      """
      RETURN ln(27)
      """
    Then the result should be, in any order:
      | ln(27) |
      | 3.295836866004329 |

  Scenario: [5] line 225
    Given an empty graph
    When executing query:
      """
      RETURN log10(27)
      """
    Then the result should be, in any order:
      | log10(27) |
      | 1.4313637641589874 |

  Scenario: [6] line 272
    Given an empty graph
    When executing query:
      """
      RETURN sqrt(256)
      """
    Then the result should be, in any order:
      | sqrt(256) |
      | 16.0 |

