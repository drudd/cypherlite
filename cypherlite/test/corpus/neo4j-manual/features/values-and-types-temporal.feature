Feature: values_and_types_temporal
  # Temporal values (values-and-types/temporal.adoc)

  Scenario: [1] line 523
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.date = date("2025-02-18") 
      RETURN n.date AS date, valueType(n.date) AS temporalValueType
      """
    Then the result should be, in any order:
      | date | temporalValueType |
      | '2025-02-18' | 'DATE NOT NULL' |

  Scenario: [2] line 541
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.date = date({year: 2025, month: 2, day: 18}) 
      RETURN n.date AS date, valueType(n.date) AS temporalValueType
      """
    Then the result should be, in any order:
      | date | temporalValueType |
      | '2025-02-18' | 'DATE NOT NULL' |

  Scenario: [3] line 559
    Given an empty graph
    When executing query:
      """
      RETURN date('+2015-W13-4') AS theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '2015-03-26' |

  Scenario: [4] line 576
    Given an empty graph
    When executing query:
      """
      WITH date({year: 1984, month: 10, day: 11}) AS d
      RETURN d.year, d.quarter, d.month, d.week, d.weekYear, d.day, d.ordinalDay, d.dayOfWeek, d.dayOfQuarter
      """
    Then the result should be, in any order:
      | d.year | d.quarter | d.month | d.week | d.weekYear | d.day | d.ordinalDay | d.dayOfWeek | d.dayOfQuarter |
      | 1984 | 4 | 10 | 41 | 1984 | 11 | 285 | 4 | 11 |

  Scenario: [5] line 604
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.localTime = localtime("12:34:56.789")
      RETURN n.localTime AS localTime, valueType(n.localTime) AS temporalValueType
      """
    Then the result should be, in any order:
      | localTime | temporalValueType |
      | '12:34:56.789' | 'LOCAL TIME NOT NULL' |

  Scenario: [6] line 623
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.localTime = localtime({hour: 12, minute: 34, second: 56, millisecond: 789})
      RETURN n.localTime AS localTime, valueType(n.localTime) AS temporalValueType
      """
    Then the result should be, in any order:
      | localTime | temporalValueType |
      | '12:34:56.789' | 'LOCAL TIME NOT NULL' |

  Scenario: [7] line 642
    Given an empty graph
    When executing query:
      """
      WITH localtime({hour: 12, minute: 34, second: 56, millisecond: 789}) AS t
      RETURN t.hour, t.minute, t.second, t.millisecond
      """
    Then the result should be, in any order:
      | t.hour | t.minute | t.second | t.millisecond |
      | 12 | 34 | 56 | 789 |

  Scenario: [8] line 670
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.zonedTime = time("12:34:56.789+02:00")
      RETURN n.zonedTime AS zonedTime, valueType(n.zonedTime) AS temporalValueType
      """
    Then the result should be, in any order:
      | zonedTime | temporalValueType |
      | '12:34:56.789+02:00' | 'ZONED TIME NOT NULL' |

  Scenario: [9] line 689
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.zonedTime = time({hour: 12, minute: 34, second: 56, millisecond: 789, timezone: 'Europe/Stockholm'})
      RETURN n.zonedTime AS zonedTime, valueType(n.zonedTime) AS temporalValueType
      """
    Then the result should be, in any order:
      | time | temporalValueType |
      | '12:34:56.789+01:00' | 'ZONED TIME NOT NULL' |

  Scenario: [10] line 708
    Given an empty graph
    When executing query:
      """
      WITH time("12:34:56.789+02:00") AS t
      RETURN t.hour, t.minute, t.second, t.millisecond, t.offset
      """
    Then the result should be, in any order:
      | t.hour | t.minute | t.second | t.millisecond | t.offset |
      | 12 | 34 | 56 | 789 | '+02:00' |

  Scenario: [11] line 756
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.localDateTime = localdatetime({year: 2025, month: 2, day: 18, hour: 12, minute: 34, second: 56, millisecond: 789})
      RETURN n.localDateTime AS localDateTime, valueType(n.localDateTime) AS temporalValueType
      """
    Then the result should be, in any order:
      | localDatetime | temporalValueType |
      | '2025-02-18T12:34:56.789' | 'LOCAL DATETIME NOT NULL' |

  Scenario: [12] line 776
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime('2015185T19:32:24') AS theLocalDateTime
      """
    Then the result should be, in any order:
      | theLocalDateTime |
      | '2015-07-04T19:32:24' |

  Scenario: [13] line 793
    Given an empty graph
    When executing query:
      """
      WITH localdatetime({year: 2025, month: 2, day: 19, hour: 12, minute: 34, second: 56, millisecond: 789}) AS t
      RETURN t.year, t.month, t.day, t.hour, t.minute, t.second, t.millisecond
      """
    Then the result should be, in any order:
      | t.year | t.month | t.day | t.hour | t.minute | t.second | t.millisecond |
      | 2025 | 2 | 19 | 12 | 34 | 56 | 789 |

  Scenario: [14] line 821
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.zonedDateTime = datetime("2025-02-18T12:34:56.789+02:00")
      RETURN n.zonedDateTime AS zonedDateTime, valueType(n.zonedDateTime) AS temporalValueType
      """
    Then the query should succeed

  Scenario: [15] line 840
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.zonedDateTime = datetime({year: 2025, month: 2, day: 18, hour: 12, minute: 34, second: 56, millisecond: 789, timezone: 'Europe/Stockholm'})
      RETURN n.zonedDateTime, valueType(n.zonedDateTime) AS temporalValueType
      """
    Then the result should be, in any order:
      | zonedDateTime | temporalValueType |
      | '2025-02-18T12:34:56.789+01:00[Europe/Stockholm]' | 'ZONED DATETIME NOT NULL' |

  Scenario: [16] line 858
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.zonedDateTime = datetime({timezone: 'Europe/Stockholm'})
      RETURN n.zonedDateTime AS zonedDateTime, valueType(n.zonedDateTime) AS temporalValueType
      """
    Then the query should succeed

  Scenario: [17] line 877
    Given an empty graph
    When executing query:
      """
      RETURN datetime('2015-06-24T12:50:35.556+0100') AS theDateTime
      """
    Then the result should be, in any order:
      | theDateTime |
      | '2015-06-24T12:50:35.556+01:00' |

  Scenario: [18] line 893
    Given an empty graph
    When executing query:
      """
      WITH datetime({
        year: 1984, month: 11, day: 11,
        hour: 12, minute: 31, second: 14, nanosecond: 645876123,
        timezone: 'Europe/Stockholm'
      }) AS d
      RETURN d.year, d.quarter, d.month, d.week, d.weekYear, d.day, d.ordinalDay, d.dayOfWeek, d.dayOfQuarter
      """
    Then the result should be, in any order:
      | d.year | d.quarter | d.month | d.week | d.weekYear | d.day | d.ordinalDay | d.dayOfWeek | d.dayOfQuarter |
      | 1984 | 4 | 11 | 45 | 1984 | 11 | 316 | 7 | 42 |

  Scenario: [19] line 915
    Given an empty graph
    When executing query:
      """
      WITH datetime({
        year: 1984, month: 11, day: 11,
        hour: 12, minute: 31, second: 14, nanosecond: 645876123,
        timezone: 'Europe/Stockholm'
      }) AS d
      RETURN d.hour, d.minute, d.second, d.millisecond, d.microsecond, d.nanosecond
      """
    Then the result should be, in any order:
      | d.hour | d.minute | d.second | d.millisecond | d.microsecond | d.nanosecond |
      | 12 | 31 | 14 | 645 | 645876 | 645876123 |

  Scenario: [20] line 936
    Given an empty graph
    When executing query:
      """
      WITH datetime({
        year: 1984, month: 11, day: 11,
        hour: 12, minute: 31, second: 14, nanosecond: 645876123,
        timezone: 'Europe/Stockholm'
      }) AS d
      RETURN d.timezone, d.offset, d.offsetMinutes, d.epochSeconds, d.epochMillis
      """
    Then the result should be, in any order:
      | d.timezone | d.offset | d.offsetMinutes | d.epochSeconds | d.epochMillis |
      | 'Europe/Stockholm' | '+01:00' | 60 | 469020674 | 469020674645 |

  Scenario: [21] line 971
    Given an empty graph
    When executing query:
      """
      RETURN date.truncate('year') AS firstDay
      """
    Then the query should succeed

  Scenario: [22] line 987
    Given an empty graph
    When executing query:
      """
      RETURN date.truncate('week', date('2019-10-01'), {dayOfWeek: 4}) AS thursday
      """
    Then the result should be, in any order:
      | thursday |
      | '2019-10-03' |

  Scenario: [23] line 1010
    Given an empty graph
    When executing query:
      """
      RETURN localtime.truncate('minute', localtime("12:34:56.789")) AS truncatedMinute
      """
    Then the result should be, in any order:
      | truncatedMinute |
      | '12:34' |

  Scenario: [24] line 1026
    Given an empty graph
    When executing query:
      """
      RETURN localtime.truncate('second') AS currentSecond
      """
    Then the query should succeed

  Scenario: [25] line 1050
    Given an empty graph
    When executing query:
      """
      RETURN time.truncate('minute', time("12:34:56.789+02:00")) AS truncatedMinute
      """
    Then the result should be, in any order:
      | truncatedMinute |
      | '12:34+02:00' |

  Scenario: [26] line 1066
    Given an empty graph
    When executing query:
      """
      RETURN time.truncate('minute', time()) AS currentTime
      """
    Then the result should be, in any order:
      | truncatedTime |
      | '10:20Z' |

  Scenario: [27] line 1089
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime.truncate('hour', localdatetime("2025-02-18T12:34:56.789")) AS truncatedHour
      """
    Then the result should be, in any order:
      | truncatedHour |
      | '2025-02-18T12:00' |

  Scenario: [28] line 1105
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime.truncate('month') AS truncatedMonth
      """
    Then the query should succeed

  Scenario: [29] line 1128
    Given an empty graph
    When executing query:
      """
      RETURN datetime.truncate('minute', datetime("2025-02-18T12:34:56.789+02:00")) AS truncatedZonedDateTime
      """
    Then the result should be, in any order:
      | truncatedZonedDateTime |
      | '2025-02-18T12:34+02:00' |

  Scenario: [30] line 1144
    Given an empty graph
    When executing query:
      """
      RETURN datetime.truncate('week', datetime(), {dayOfWeek: 3}) AS startOfWednesday
      """
    Then the result should be, in any order:
      | startOfWednesday |
      | '2025-02-19T00:00Z' |

  Scenario: [31] line 1355
    Given an empty graph
    When executing query:
      """
      RETURN duration('P14DT16H12M') AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'P14DT16H12M' |

  Scenario: [32] line 1375
    Given an empty graph
    When executing query:
      """
      RETURN duration('P5M1.5D') AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'P5M1DT12H' |

  Scenario: [33] line 1395
    Given an empty graph
    When executing query:
      """
      RETURN duration('PT0.75M') AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'PT45S' |

  Scenario: [34] line 1415
    Given an empty graph
    When executing query:
      """
      RETURN duration('P2.5W') AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'P17DT12H' |

  Scenario: [35] line 1434
    Given an empty graph
    When executing query:
      """
      WITH duration({years: 1, months: 5, days: 111, minutes: 42}) AS d
      RETURN d.years, d.quarters, d.quartersOfYear, d.months, d.monthsOfYear, d.monthsOfQuarter
      """
    Then the result should be, in any order:
      |  |  |  |  |  |  |
      | 1 | 5 | 1 | 17 | 5 | 2 |

  Scenario: [36] line 1460
    Given an empty graph
    When executing query:
      """
      WITH duration({months: 5, days: 25, hours: 1}) AS d
      RETURN d.weeks, d.days, d.daysOfWeek
      """
    Then the result should be, in any order:
      |  |  |  |
      | 3 | 25 | 4 |

  Scenario: [37] line 1484
    Given an empty graph
    When executing query:
      """
      WITH duration({
        years: 1, months:1, days:1, hours: 1,
        minutes: 1, seconds: 1, nanoseconds: 111111111
      }) AS d
      RETURN d.hours, d.minutes, d.seconds, d.milliseconds, d.microseconds, d.nanoseconds
      """
    Then the result should be, in any order:
      |  |  |  |  |  |  |
      | 1 | 61 | 3661 | 3661111 | 3661111111 | 3661111111111 |

  Scenario: [38] line 1515
    Given an empty graph
    When executing query:
      """
      WITH duration({
        years: 1, months:1, days:1,
        hours: 1, minutes: 1, seconds: 1, nanoseconds: 111111111
      }) AS d
      RETURN d.minutesOfHour, d.secondsOfMinute, d.millisecondsOfSecond, d.microsecondsOfSecond, d.nanosecondsOfSecond
      """
    Then the result should be, in any order:
      |  |  |  |  |  |
      | 1 | 1 | 111 | 111111 | 111111111 |

  Scenario: [39] line 1544
    Given an empty graph
    When executing query:
      """
      RETURN duration({days: 1, hours: 12}) AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'P1DT12H' |

  Scenario: [40] line 1564
    Given an empty graph
    When executing query:
      """
      RETURN duration.between(date('1984-10-11'), date('2015-06-24')) AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'P30Y8M13D' |

  Scenario: [41] line 1584
    Given an empty graph
    When executing query:
      """
      RETURN duration.inDays(date('2014-10-11'), date('2015-08-06')) AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'P299D' |

  Scenario: [42] line 1603
    Given an empty graph
    When executing query:
      """
      RETURN date.truncate('month', date() + duration('P2M')) - duration('P1D') AS lastDay
      """
    Then the result should be, in any order:
      |  |
      | '2022-07-31' |

  Scenario: [43] line 1623
    Given an empty graph
    When executing query:
      """
      RETURN time('13:42:19') + duration({days: 1, hours: 12}) AS theTime
      """
    Then the result should be, in any order:
      |  |
      | '01:42:19.000000000+00:00' |

  Scenario: [44] line 1643
    Given an empty graph
    When executing query:
      """
      RETURN duration({days: 2, hours: 7}) + duration({months: 1, hours: 18}) AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'P1M2DT25H' |

  Scenario: [45] line 1663
    Given an empty graph
    When executing query:
      """
      RETURN duration({hours: 5, minutes: 21}) * 14 AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'PT74H54M' |

  Scenario: [46] line 1683
    Given an empty graph
    When executing query:
      """
      RETURN duration({hours: 3, minutes: 16}) / 2 AS theDuration
      """
    Then the result should be, in any order:
      |  |
      | 'PT1H38M' |

  Scenario: [47] line 1703
    Given an empty graph
    When executing query:
      """
      WITH
        datetime('2015-07-21T21:40:32.142+0100') AS date1,
        datetime('2015-07-21T17:12:56.333+0100') AS date2
      RETURN
      CASE
        WHEN date1 < date2 THEN date1 + duration("P1D") > date2
        ELSE date2 + duration("P1D") > date1
      END AS lessThanOneDayApart
      """
    Then the result should be, in any order:
      |  |
      | true |

  Scenario: [48] line 1730
    Given an empty graph
    When executing query:
      """
      RETURN ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][date().month-1] AS month
      """
    Then the result should be, in any order:
      |  |
      | 'Jun' |

  Scenario: [49] line 1762
    Given an empty graph
    When executing query:
      """
      WITH datetime('1986-11-18T6:04:45.123456789+01:00[Europe/Berlin]') AS dt
      RETURN format(dt, "MM/dd/yyyy") AS US, format(dt, "dd/MM/yyyy") AS EU
      """
    Then the result should be, in any order:
      | US | EU |
      | '11/18/1986' | '18/11/1986' |

  Scenario: [50] line 1784
    Given an empty graph
    When executing query:
      """
      WITH duration({years: 1, months: 4, weeks: 3, days: 4, hours: 5, minutes: 6, seconds: 7, milliseconds: 8,  microseconds: 9, nanoseconds: 10}) AS d
      RETURN format(d, "y 'years' q 'quarters' M 'months' w 'weeks' d 'days' h 'hours' m 'minutes' s 'seconds' N 'nanos'") AS x
      """
    Then the result should be, in any order:
      | x |
      | '1 years 1 quarters 1 months 3 weeks 4 days 5 hours 6 minutes 7 seconds 8009010 nanos' |

