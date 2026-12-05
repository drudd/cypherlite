Feature: functions_temporal_format
  # Format functions (functions/temporal/format.adoc)

  Scenario: [1] line 51
    Given an empty graph
    When executing query:
      """
      WITH datetime('1986-11-18T6:04:45.123456789+01:00[Europe/Berlin]') AS dt
      RETURN format(dt, "MM/dd/yyyy") AS US, format(dt, "dd/MM/yyyy") AS EU
      """
    Then the result should be, in any order:
      | US | EU |
      | '11/18/1986' | '18/11/1986' |

  Scenario: [2] line 74
    Given an empty graph
    When executing query:
      """
      WITH datetime('1986-11-18T6:04:45.123456789+01:00[Europe/Berlin]') AS dt
      RETURN format(dt, "EEEE, MMMM d, G uuuu") AS instanceString
      """
    Then the result should be, in any order:
      | instanceString |
      | 'Tuesday, November 18, AD 1986' |

  Scenario: [3] line 98
    Given an empty graph
    When executing query:
      """
      WITH datetime('1986-11-18T6:04:45.123456789+01:00[Europe/Berlin]') AS dt
      RETURN format(dt, "DDD'nd day of the year,' c'rd day of the week'") AS instanceString
      """
    Then the result should be, in any order:
      | instanceString |
      | '322nd day of the year, 3rd day of the week' |

  Scenario: [4] line 120
    Given an empty graph
    When executing query:
      """
      WITH datetime('1986-11-18T6:04:45.123456789+01:00[Europe/Berlin]') AS dt
      RETURN format(dt, "k:mm z") AS CET, format(dt, "K:mm O") AS GMT
      """
    Then the result should be, in any order:
      | CET | GMT |
      | '6:04 CET' | '6:04 GMT+1' |

  Scenario: [5] line 142
    Given an empty graph
    When executing query:
      """
      WITH datetime('1986-11-18T6:04:45.123456789+01:00[Europe/Berlin]') AS dt
      RETURN format(dt, "LLL d,' minute 'm', second 's', millisecond of the day 'A") AS instanceString
      """
    Then the result should be, in any order:
      | instanceString |
      | 'Nov 18, minute 4, second 45, millisecond of the day 21885123' |

  Scenario: [6] line 166
    Given an empty graph
    When executing query:
      """
      WITH datetime('1986-11-18T6:04:45.123456789+01:00[Europe/Berlin]') AS dt
      RETURN format(dt, "pppYY") AS instanceString
      """
    Then the result should be, in any order:
      | instanceString |
      | ' 86' |

  Scenario: [7] line 255
    Given an empty graph
    When executing query:
      """
      WITH duration({years: 1, months: 4}) AS d
      RETURN format(d, "y 'years' q 'quarters' M 'months'") AS withYears, format(d, "q 'quarters' M 'months'") AS withoutYears
      """
    Then the result should be, in any order:
      | withYears | withoutYears |
      | '1 years 1 quarters 1 months' | '5 quarters 1 months' |

  Scenario: [8] line 277
    Given an empty graph
    When executing query:
      """
      WITH duration({weeks: 3, days: 4}) AS d
      RETURN format(d, "w 'weeks' d 'days'") AS withWeeks, format(d, "d 'days'") AS withoutWeeks
      """
    Then the result should be, in any order:
      | withWeeks | withoutWeeks |
      | '3 weeks 4 days' | '25 days' |

  Scenario: [9] line 299
    Given an empty graph
    When executing query:
      """
      WITH duration({days: 4, hours: 5, minutes: 6, seconds: 7}) AS d
      RETURN format(d, "h 'hours' m 'minutes'") AS withHours, format(d, "m 'minutes'") AS withoutHours
      """
    Then the result should be, in any order:
      | withHours | withoutHours |
      | '5 hours 6 minutes' | '306 minutes' |

