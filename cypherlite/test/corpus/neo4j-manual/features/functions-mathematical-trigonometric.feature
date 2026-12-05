Feature: functions_mathematical_trigonometric
  # Trigonometric functions (functions/mathematical-trigonometric.adoc)

  Scenario: [1] line 36
    Given an empty graph
    When executing query:
      """
      RETURN acos(0.5)
      """
    Then the result should be, in any order:
      | acos(0.5) |
      | 1.0471975511965979 |

  Scenario: [2] line 81
    Given an empty graph
    When executing query:
      """
      RETURN asin(0.5)
      """
    Then the result should be, in any order:
      | asin(0.5) |
      | 0.5235987755982989 |

  Scenario: [3] line 125
    Given an empty graph
    When executing query:
      """
      RETURN atan(0.5)
      """
    Then the result should be, in any order:
      | atan(0.5) |
      | 0.4636476090008061 |

  Scenario: [4] line 172
    Given an empty graph
    When executing query:
      """
      RETURN atan2(0.5, 0.6)
      """
    Then the result should be, in any order:
      | atan2(0.5, 0.6) |
      | 0.6947382761967033 |

  Scenario: [5] line 218
    Given an empty graph
    When executing query:
      """
      RETURN cos(0.5)
      """
    Then the result should be, in any order:
      | cos(0.5) |
      | 0.8775825618903728 |

  Scenario: [6] line 264
    Given an empty graph
    When executing query:
      """
      RETURN cosh(0.7)
      """
    Then the result should be, in any order:
      | cosh(0.7) |
      | 1.255169005630943 |

  Scenario: [7] line 310
    Given an empty graph
    When executing query:
      """
      RETURN cot(0.5)
      """
    Then the result should be, in any order:
      | cot(0.5) |
      | 1.830487721712452 |

  Scenario: [8] line 358
    Given an empty graph
    When executing query:
      """
      RETURN coth(0.7)
      """
    Then the result should be, in any order:
      | coth(0.7) |
      | 1.6546216358026298 |

  Scenario: [9] line 404
    Given an empty graph
    When executing query:
      """
      RETURN degrees(3.14159)
      """
    Then the result should be, in any order:
      | degrees(3.14159) |
      | 179.9998479605043 |

  Scenario: [10] line 450
    Given an empty graph
    When executing query:
      """
      RETURN haversin(0.5)
      """
    Then the result should be, in any order:
      | haversin(0.5) |
      | 0.06120871905481362 |

  Scenario: [11] line 482
    Given an empty graph
    When executing query:
      """
      CREATE (ber:City {lat: 52.5, lon: 13.4}), (sm:City {lat: 37.5, lon: -122.3})
      RETURN 2 * 6371 * asin(sqrt(haversin(radians( sm.lat - ber.lat ))
        + cos(radians( sm.lat )) * cos(radians( ber.lat )) *
        haversin(radians( sm.lon - ber.lon )))) AS dist
      """
    Then the result should be, in any order:
      | dist |
      | 9129.969740051658 |

  Scenario: [12] line 520
    Given an empty graph
    When executing query:
      """
      RETURN pi()
      """
    Then the result should be, in any order:
      | pi() |
      | 3.141592653589793 |

  Scenario: [13] line 566
    Given an empty graph
    When executing query:
      """
      RETURN radians(180)
      """
    Then the result should be, in any order:
      | radians(180) |
      | 3.141592653589793 |

  Scenario: [14] line 612
    Given an empty graph
    When executing query:
      """
      RETURN sin(0.5)
      """
    Then the result should be, in any order:
      | sin(0.5) |
      | 0.479425538604203 |

  Scenario: [15] line 659
    Given an empty graph
    When executing query:
      """
      RETURN sinh(0.7)
      """
    Then the result should be, in any order:
      | sinh(0.7) |
      | 0.7585837018395334 |

  Scenario: [16] line 705
    Given an empty graph
    When executing query:
      """
      RETURN tan(0.5)
      """
    Then the result should be, in any order:
      | tan(0.5) |
      | 0.5463024898437905 |

  Scenario: [17] line 753
    Given an empty graph
    When executing query:
      """
      RETURN tanh(0.7)
      """
    Then the result should be, in any order:
      | tanh(0.7) |
      | 0.6043677771171636 |

