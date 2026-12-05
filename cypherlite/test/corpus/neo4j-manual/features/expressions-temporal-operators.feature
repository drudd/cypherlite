Feature: expressions_temporal_operators
  # Temporal operators (expressions/temporal-operators.adoc)

  Scenario: [1] line 75
    Given an empty graph
    When executing query:
      """
      WITH localdatetime({year:1984, month:10, day:11, hour:12, minute:31, second:14}) AS aDateTime,
           duration({years: 12, nanoseconds: 2}) AS aDuration
      RETURN aDateTime + aDuration AS addition,
            aDateTime - aDuration AS subtraction
      """
    Then the result should be, in any order:
      | addition | subtraction |
      | '1996-10-11T12:31:14.000000002' | '1972-10-11T12:31:13.999999998' |

  Scenario: [2] line 98
    Given an empty graph
    When executing query:
      """
      RETURN date("2011-01-31") + duration("P1M") AS truncatedDate
      """
    Then the result should be, in any order:
      | truncatedDate |
      | '2011-02-28' |

  Scenario: [3] line 116
    Given an empty graph
    When executing query:
      """
      RETURN (date("2011-01-31") + duration("P1M")) + duration("P12M") AS date1,
             date("2011-01-31") + (duration("P1M") + duration("P12M")) AS date2
      """
    Then the result should be, in any order:
      | date1 | date2 |
      | '2012-02-28' | '2012-02-29' |

  Scenario: [4] line 144
    Given an empty graph
    When executing query:
      """
      WITH date({year:1984, month:10, day:11}) AS aDate,
           duration({years: 12, nanoseconds: 2}) AS aDuration
      RETURN aDate + aDuration AS addition,
             aDate - aDuration AS subtraction
      """
    Then the result should be, in any order:
      | addition | subtraction |
      | '1996-10-11' | '1972-10-11' |

  Scenario: [5] line 171
    Given an empty graph
    When executing query:
      """
      WITH duration({days: 14, minutes: 12, seconds: 70, nanoseconds: 1}) AS aDuration
      RETURN aDuration,
             aDuration * 2 AS multipliedDuration,
             aDuration / 3 AS dividedDuration
      """
    Then the result should be, in any order:
      | aDuration | multipliedDuration | dividedDuration |
      | 'P14DT13M10.000000001S' | 'P28DT26M20.000000002S' | 'P4DT16H4M23.333333333S' |

