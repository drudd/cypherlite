Feature: functions_string
  # String functions (functions/string.adoc)

  Scenario: [1] line 53
    Given an empty graph
    When executing query:
      """
      RETURN btrim('   hello    '), btrim('xxyyhelloxyxy', 'xy')
      """
    Then the result should be, in any order:
      | btrim('   hello') | btrim('xxyyhelloxyxy', 'xy') |
      | 'hello' | 'hello' |

  Scenario: [2] line 101
    Given an empty graph
    When executing query:
      """
      RETURN left('hello', 3)
      """
    Then the result should be, in any order:
      | left('hello', 3) |
      | 'hel' |

  Scenario: [3] line 147
    Given an empty graph
    When executing query:
      """
      RETURN lower('HELLO')
      """
    Then the result should be, in any order:
      | lower('HELLO') |
      | 'hello' |

  Scenario: [4] line 194
    Given an empty graph
    When executing query:
      """
      RETURN ltrim('   hello'), ltrim('xxyyhelloxyxy', 'xy')
      """
    Then the result should be, in any order:
      | ltrim('   hello') | ltrim('xxyyhelloxyxy', 'xy') |
      | 'hello' | 'helloxyxy' |

  Scenario: [5] line 255
    Given an empty graph
    When executing query:
      """
      RETURN normalize('\u212B') = '\u00C5' AS result
      """
    Then the result should be, in any order:
      | result |
      | true |

  Scenario: [6] line 304
    Given an empty graph
    When executing query:
      """
      RETURN normalize('\uFE64', NFKC) = '\u003C' AS result
      """
    Then the result should be, in any order:
      | result |
      | true |

  Scenario: [7] line 352
    Given an empty graph
    When executing query:
      """
      RETURN replace("hello", "l", "w")
      """
    Then the result should be, in any order:
      | replace("hello", "l", "w") |
      | 'hewwo' |

  Scenario: [8] line 369
    Given an empty graph
    When executing query:
      """
      RETURN replace("hello", "l", "w", 1)
      """
    Then the result should be, in any order:
      | replace("hello", "l", "w", 1) |
      | 'hewlo' |

  Scenario: [9] line 413
    Given an empty graph
    When executing query:
      """
      RETURN reverse('palindrome')
      """
    Then the result should be, in any order:
      | reverse('palindrome') |
      | 'emordnilap' |

  Scenario: [10] line 464
    Given an empty graph
    When executing query:
      """
      RETURN right('hello', 3)
      """
    Then the result should be, in any order:
      | right('hello', 3) |
      | 'llo' |

  Scenario: [11] line 514
    Given an empty graph
    When executing query:
      """
      RETURN rtrim('hello   '), rtrim('xxyyhelloxyxy', 'xy')
      """
    Then the result should be, in any order:
      | rtrim('hello   ') | rtrim('xxyyhelloxyxy', 'xy') |
      | 'hello' | 'xxyyhello' |

  Scenario: [12] line 560
    Given an empty graph
    When executing query:
      """
      RETURN split('one,two', ',')
      """
    Then the result should be, in any order:
      | split('one,two', ',') |
      | ['one', 'two'] |

  Scenario: [13] line 607
    Given an empty graph
    When executing query:
      """
      RETURN string.indexOf('hello', 'l')
      """
    Then the result should be, in any order:
      | string.indexOf('hello', 'l') |
      | 2 |

  Scenario: [14] line 653
    Given an empty graph
    When executing query:
      """
      RETURN string.join(['one', 'two'], ', ')
      """
    Then the result should be, in any order:
      | string.join(['one', 'two'], ', ') |
      | 'one, two' |

  Scenario: [15] line 702
    Given an empty graph
    When executing query:
      """
      RETURN string.regexReplace("hello", "l.", "w")
      """
    Then the result should be, in any order:
      | string.regexReplace("hello", "l.", "w") |
      | 'hewo' |

  Scenario: [16] line 753
    Given an empty graph
    When executing query:
      """
      RETURN substring('hello', 1, 3), substring('hello', 2)
      """
    Then the result should be, in any order:
      | substring('hello', 1, 3) | substring('hello', 2) |
      | 'ell' | 'llo' |

  Scenario: [17] line 797
    Given an empty graph
    When executing query:
      """
      RETURN toLower('HELLO')
      """
    Then the result should be, in any order:
      | toLower('HELLO') |
      | 'hello' |

  Scenario: [18] line 848
    Given an empty graph
    When executing query:
      """
      RETURN
        toString(11.5),
        toString('already a string'),
        toString(true),
        toString(date({year: 1984, month: 10, day: 11})) AS dateString,
        toString(datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, second: 14, millisecond: 341, timezone: 'Europe/Stockholm'})) AS datetimeString,
        toString(duration({minutes: 12, seconds: -60})) AS durationString,
        toString([1, 'a', true]) AS listString,
        toString({a: 1, b: 'hi'}) AS mapString,
        toString(null) AS nullValue
      """
    Then the result should be, in any order:
      | toString(11.5) | toString('already a string') | toString(true) | dateString | datetimeString | durationString | listString | mapString | nullValue |
      | '11.5' | 'already a string' | 'true' | '1984-10-11' | '1984-10-11T12:31:14.341+01:00[Europe/Stockholm]' | 'PT11M' | '[1, a, true]' | '{a: 1, b: hi}' | null |

  Scenario: [19] line 900
    Given an empty graph
    When executing query:
      """
      RETURN toStringOrNull(11.5),
      toStringOrNull('already a string'),
      toStringOrNull(true),
      toStringOrNull(date({year: 1984, month: 10, day: 11})) AS dateString,
      toStringOrNull(datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, second: 14, millisecond: 341, timezone: 'Europe/Stockholm'})) AS datetimeString,
      toStringOrNull(duration({minutes: 12, seconds: -60})) AS durationString,
      toStringOrNull([1, 'a', true]) AS list,
      toStringOrNull({a: 1, b: 'hi'}) AS map,
      toStringOrNull(null) AS nullValue
      """
    Then the result should be, in any order:
      | toStringOrNull(11.5) | toStringOrNull('already a string') | toStringOrNull(true) | dateString | datetimeString | durationString | list | map | nullValue |
      | '11.5' | 'already a string' | 'true' | '1984-10-11' | '1984-10-11T12:31:14.341+01:00[Europe/Stockholm]' | 'PT11M' | '[1, a, true]' | '{a: 1, b: hi}' | null |

  Scenario: [20] line 952
    Given an empty graph
    When executing query:
      """
      RETURN toUpper('hello')
      """
    Then the result should be, in any order:
      | toUpper('hello') |
      | 'HELLO' |

  Scenario: [21] line 1004
    Given an empty graph
    When executing query:
      """
      RETURN trim('   hello   '), trim(BOTH 'x' FROM 'xxxhelloxxx')
      """
    Then the result should be, in any order:
      | trim('   hello   ') | trim(BOTH 'x' FROM 'xxxhelloxxx') |
      | 'hello' | 'hello' |

  Scenario: [22] line 1051
    Given an empty graph
    When executing query:
      """
      RETURN upper('hello')
      """
    Then the result should be, in any order:
      | upper('hello') |
      | 'HELLO' |

