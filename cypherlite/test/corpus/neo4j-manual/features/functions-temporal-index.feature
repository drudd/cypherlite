Feature: functions_temporal_index
  # Instant type functions (functions/temporal/index.adoc)

  Scenario: [1] line 401
    Given an empty graph
    When executing query:
      """
      RETURN date() AS currentDate
      """
    Then the result should be, in any order:
      | currentDate |
      | '2022-06-14' |

  Scenario: [2] line 426
    Given an empty graph
    When executing query:
      """
      RETURN date({timezone: 'America/Los Angeles'}) AS currentDateInLA
      """
    Then the query should succeed

  Scenario: [3] line 452
    Given an empty graph
    When executing query:
      """
      UNWIND [
      date({year: 1984, month: 10, day: 11}),
      date({year: 1984, month: 10}),
      date({year: 1984})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-10-11' |
      | '1984-10-01' |
      | '1984-01-01' |

  Scenario: [4] line 481
    Given an empty graph
    When executing query:
      """
      UNWIND [
      date({year: 1984, week: 10, dayOfWeek: 3}),
      date({year: 1984, week: 10}),
      date({year: 1984})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-03-07' |
      | '1984-03-05' |
      | '1984-01-01' |

  Scenario: [5] line 509
    Given an empty graph
    When executing query:
      """
      UNWIND [
      date({year: 1984, quarter: 3, dayOfQuarter: 45}),
      date({year: 1984, quarter: 3}),
      date({year: 1984})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-08-14' |
      | '1984-07-01' |
      | '1984-01-01' |

  Scenario: [6] line 538
    Given an empty graph
    When executing query:
      """
      UNWIND [
      date({year: 1984, ordinalDay: 202}),
      date({year: 1984})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-07-20' |
      | '1984-01-01' |

  Scenario: [7] line 566
    Given an empty graph
    When executing query:
      """
      UNWIND [
      date({year: 1984, month: 11, day: 11}),
      localdatetime({year: 1984, month: 11, day: 11, hour: 12, minute: 31, second: 14}),
      datetime({year: 1984, month: 11, day: 11, hour: 12, timezone: '+01:00'})
      ] AS dd
      RETURN date({date: dd}) AS dateOnly, date({date: dd, day: 28}) AS dateDay
      """
    Then the result should be, in any order:
      | dateOnly | +dateDay |
      | '1984-11-11' | '1984-11-28' |
      | '1984-11-11' | '1984-11-28' |
      | '1984-11-11' | '1984-11-28' |

  Scenario: [8] line 595
    Given an empty graph
    When executing query:
      """
      UNWIND [
      date('2015-07-21'),
      date('2015-07'),
      date('201507'),
      date('2015-W30-2'),
      date('2015202'),
      date('2015'),
      date('11/18/1986', "MM/dd/yyyy")
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '2015-07-21' |
      | '2015-07-01' |
      | '2015-07-01' |
      | '2015-07-21' |
      | '2015-07-21' |
      | '2015-01-01' |
      | '1986-11-18' |

  Scenario: [9] line 647
    Given an empty graph
    When executing query:
      """
      RETURN date.realtime() AS currentDate
      """
    Then the result should be, in any order:
      | currentDate |
      | '2022-06-14' |

  Scenario: [10] line 669
    Given an empty graph
    When executing query:
      """
      RETURN date.realtime('America/Los Angeles') AS currentDateInLA
      """
    Then the result should be, in any order:
      | currentDateInLA |
      | '2022-06-14' |

  Scenario: [11] line 707
    Given an empty graph
    When executing query:
      """
      RETURN date.statement() AS currentDate
      """
    Then the result should be, in any order:
      | currentDate |
      | '2022-06-14' |

  Scenario: [12] line 745
    Given an empty graph
    When executing query:
      """
      RETURN date.transaction() AS currentDate
      """
    Then the result should be, in any order:
      |  |
      | '2022-06-14' |

  Scenario: [13] line 803
    Given an empty graph
    When executing query:
      """
      WITH
        datetime({
          year: 2017, month: 11, day: 11,
          hour: 12, minute: 31, second: 14, nanosecond: 645876123,
          timezone: '+01:00'
        }) AS d
      RETURN
        date.truncate('millennium', d) AS truncMillenium,
        date.truncate('century', d) AS truncCentury,
        date.truncate('decade', d) AS truncDecade,
        date.truncate('year', d, {day: 5}) AS truncYear,
        date.truncate('weekYear', d) AS truncWeekYear,
        date.truncate('quarter', d) AS truncQuarter,
        date.truncate('month', d) AS truncMonth,
        date.truncate('week', d, {dayOfWeek: 2}) AS truncWeek,
        date.truncate('day', d) AS truncDay
      """
    Then the result should be, in any order:
      |  |  |  |  |  |  |  |  |  |
      | '2000-01-01' | '2000-01-01' | '2010-01-01' | '2017-01-05' | '2017-01-02' | '2017-10-01' | '2017-11-01' | '2017-11-07' | '2017-11-11' |

  Scenario: [14] line 925
    Given an empty graph
    When executing query:
      """
      RETURN datetime() AS currentDateTime
      """
    Then the result should be, in any order:
      | currentDateTime |
      | '2022-06-14T10:02:28.192Z' |

  Scenario: [15] line 949
    Given an empty graph
    When executing query:
      """
      RETURN datetime({timezone: 'America/Los Angeles'}) AS currentDateTimeInLA
      """
    Then the result should be, in any order:
      | currentDateTimeInLA |
      | '2022-06-14T03:02:28.238-07:00[America/Los_Angeles]' |

  Scenario: [16] line 975
    Given an empty graph
    When executing query:
      """
      UNWIND [
      datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, second: 14, millisecond: 123, microsecond: 456, nanosecond: 789}),
      datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, second: 14, millisecond: 645, timezone: '+01:00'}),
      datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, second: 14, nanosecond: 645876123, timezone: 'Europe/Stockholm'}),
      datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, second: 14, timezone: '+01:00'}),
      datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, second: 14}),
      datetime({year: 1984, month: 10, day: 11, hour: 12, minute: 31, timezone: 'Europe/Stockholm'}),
      datetime({year: 1984, month: 10, day: 11, hour: 12, timezone: '+01:00'}),
      datetime({year: 1984, month: 10, day: 11, timezone: 'Europe/Stockholm'})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-10-11T12:31:14.123456789Z' |
      | '1984-10-11T12:31:14.645+01:00' |
      | '1984-10-11T12:31:14.645876123+01:00[Europe/Stockholm]' |
      | '1984-10-11T12:31:14+01:00' |
      | '1984-10-11T12:31:14Z' |
      | '1984-10-11T12:31+01:00[Europe/Stockholm]' |
      | '1984-10-11T12:00+01:00' |
      | '1984-10-11T00:00+01:00[Europe/Stockholm]' |

  Scenario: [17] line 1013
    Given an empty graph
    When executing query:
      """
      UNWIND [
      datetime({year: 1984, week: 10, dayOfWeek: 3, hour: 12, minute: 31, second: 14, millisecond: 645}),
      datetime({year: 1984, week: 10, dayOfWeek: 3, hour: 12, minute: 31, second: 14, microsecond: 645876, timezone: '+01:00'}),
      datetime({year: 1984, week: 10, dayOfWeek: 3, hour: 12, minute: 31, second: 14, nanosecond: 645876123, timezone: 'Europe/Stockholm'}),
      datetime({year: 1984, week: 10, dayOfWeek: 3, hour: 12, minute: 31, second: 14, timezone: 'Europe/Stockholm'}),
      datetime({year: 1984, week: 10, dayOfWeek: 3, hour: 12, minute: 31, second: 14}),
      datetime({year: 1984, week: 10, dayOfWeek: 3, hour: 12, timezone: '+01:00'}),
      datetime({year: 1984, week: 10, dayOfWeek: 3, timezone: 'Europe/Stockholm'})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-03-07T12:31:14.645Z' |
      | '1984-03-07T12:31:14.645876+01:00' |
      | '1984-03-07T12:31:14.645876123+01:00[Europe/Stockholm]' |
      | '1984-03-07T12:31:14+01:00[Europe/Stockholm]' |
      | '1984-03-07T12:31:14Z' |
      | '1984-03-07T12:00+01:00' |
      | '1984-03-07T00:00+01:00[Europe/Stockholm]' |

  Scenario: [18] line 1050
    Given an empty graph
    When executing query:
      """
      UNWIND [
      datetime({year: 1984, quarter: 3, dayOfQuarter: 45, hour: 12, minute: 31, second: 14, microsecond: 645876}),
      datetime({year: 1984, quarter: 3, dayOfQuarter: 45, hour: 12, minute: 31, second: 14, timezone: '+01:00'}),
      datetime({year: 1984, quarter: 3, dayOfQuarter: 45, hour: 12, timezone: 'Europe/Stockholm'}),
      datetime({year: 1984, quarter: 3, dayOfQuarter: 45})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-08-14T12:31:14.645876Z' |
      | '1984-08-14T12:31:14+01:00' |
      | '1984-08-14T12:00+02:00[Europe/Stockholm]' |
      | '1984-08-14T00:00Z' |

  Scenario: [19] line 1080
    Given an empty graph
    When executing query:
      """
      UNWIND [
      datetime({year: 1984, ordinalDay: 202, hour: 12, minute: 31, second: 14, millisecond: 645}),
      datetime({year: 1984, ordinalDay: 202, hour: 12, minute: 31, second: 14, timezone: '+01:00'}),
      datetime({year: 1984, ordinalDay: 202, timezone: 'Europe/Stockholm'}),
      datetime({year: 1984, ordinalDay: 202})
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-07-20T12:31:14.645Z' |
      | '1984-07-20T12:31:14+01:00' |
      | '1984-07-20T00:00+02:00[Europe/Stockholm]' |
      | '1984-07-20T00:00Z' |

  Scenario: [20] line 1111
    Given an empty graph
    When executing query:
      """
      UNWIND [
      datetime('2015-07-21T21:40:32.142+0100'),
      datetime('2015-W30-2T214032.142Z'),
      datetime('2015T214032-0100'),
      datetime('20150721T21:40-01:30'),
      datetime('2015-W30T2140-02'),
      datetime('2015202T21+18:00'),
      datetime('2015-07-21T21:40:32.142[Europe/London]'),
      datetime('2015-07-21T21:40:32.142-04[America/New_York]'),
      datetime('Tuesday, November 18, AD 1986', 'EEEE, MMMM d, G uuuu')
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '2015-07-21T21:40:32.142+01:00' |
      | '2015-07-21T21:40:32.142Z' |
      | '2015-01-01T21:40:32-01:00' |
      | '2015-07-21T21:40-01:30' |
      | '2015-07-20T21:40-02:00' |
      | '2015-07-21T21:00+18:00' |
      | '2015-07-21T21:40:32.142+01:00[Europe/London]' |
      | '2015-07-21T21:40:32.142-04:00[America/New_York]' |
      | '1986-11-18T00:00Z' |

  Scenario: [21] line 1154
    Given an empty graph
    When executing query:
      """
      WITH date({year: 1984, month: 10, day: 11}) AS dd
      RETURN
        datetime({date: dd, hour: 10, minute: 10, second: 10}) AS dateHHMMSS,
        datetime({date: dd, hour: 10, minute: 10, second: 10, timezone:'+05:00'}) AS dateHHMMSSTimezone,
        datetime({date: dd, day: 28, hour: 10, minute: 10, second: 10}) AS dateDDHHMMSS,
        datetime({date: dd, day: 28, hour: 10, minute: 10, second: 10, timezone:'Pacific/Honolulu'}) AS dateDDHHMMSSTimezone
      """
    Then the result should be, in any order:
      | dateHHMMSS | dateHHMMSSTimezone | dateDDHHMMSS | dateDDHHMMSSTimezone |
      | '1984-10-11T10:10:10Z' | '1984-10-11T10:10:10+05:00' | '1984-10-28T10:10:10Z' | '1984-10-28T10:10:10-10:00[Pacific/Honolulu]' |

  Scenario: [22] line 1183
    Given an empty graph
    When executing query:
      """
      WITH time({hour: 12, minute: 31, second: 14, microsecond: 645876, timezone: '+01:00'}) AS tt
      RETURN
        datetime({year: 1984, month: 10, day: 11, time: tt}) AS YYYYMMDDTime,
        datetime({year: 1984, month: 10, day: 11, time: tt, timezone:'+05:00'}) AS YYYYMMDDTimeTimezone,
        datetime({year: 1984, month: 10, day: 11, time: tt, second: 42}) AS YYYYMMDDTimeSS,
        datetime({year: 1984, month: 10, day: 11, time: tt, second: 42, timezone: 'Pacific/Honolulu'}) AS YYYYMMDDTimeSSTimezone
      """
    Then the result should be, in any order:
      | YYYYMMDDTime | +YYYYMMDDTimeTimezone | YYYYMMDDTimeSS | YYYYMMDDTimeSSTimezone |
      | '1984-10-11T12:31:14.645876+01:00' | '1984-10-11T16:31:14.645876+05:00' | '1984-10-11T12:31:42.645876+01:00' | '1984-10-11T01:31:42.645876-10:00[Pacific/Honolulu]' |

  Scenario: [23] line 1212
    Given an empty graph
    When executing query:
      """
      WITH
        date({year: 1984, month: 10, day: 11}) AS dd,
        localtime({hour: 12, minute: 31, second: 14, millisecond: 645}) AS tt
      RETURN
        datetime({date: dd, time: tt}) AS dateTime,
        datetime({date: dd, time: tt, timezone: '+05:00'}) AS dateTimeTimezone,
        datetime({date: dd, time: tt, day: 28, second: 42}) AS dateTimeDDSS,
        datetime({date: dd, time: tt, day: 28, second: 42, timezone: 'Pacific/Honolulu'}) AS dateTimeDDSSTimezone
      """
    Then the result should be, in any order:
      | dateTime | dateTimeTimezone | dateTimeDDSS | dateTimeDDSSTimezone |
      | '1984-10-11T12:31:14.645Z' | '1984-10-11T12:31:14.645+05:00' | '1984-10-28T12:31:42.645Z' | '1984-10-28T12:31:42.645-10:00[Pacific/Honolulu]' |

  Scenario: [24] line 1243
    Given an empty graph
    When executing query:
      """
      WITH
        datetime({
          year: 1984, month: 10, day: 11,
          hour: 12,
          timezone: 'Europe/Stockholm'
        }) AS dd
      RETURN
        datetime({datetime: dd}) AS dateTime,
        datetime({datetime: dd, timezone: '+05:00'}) AS dateTimeTimezone,
        datetime({datetime: dd, day: 28, second: 42}) AS dateTimeDDSS,
        datetime({datetime: dd, day: 28, second: 42, timezone: 'Pacific/Honolulu'}) AS dateTimeDDSSTimezone
      """
    Then the result should be, in any order:
      | dateTime | dateTimeTimezone | dateTimeDDSS | dateTimeDDSSTimezone |
      | '1984-10-11T12:00+01:00[Europe/Stockholm]' | '1984-10-11T16:00+05:00' | '1984-10-28T12:00:42+01:00[Europe/Stockholm]' | '1984-10-28T01:00:42-10:00[Pacific/Honolulu]' |

  Scenario: [25] line 1278
    Given an empty graph
    When executing query:
      """
      RETURN datetime({epochSeconds: timestamp() / 1000, nanosecond: 23}) AS theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '2022-06-14T10:02:30.000000023Z' |

  Scenario: [26] line 1300
    Given an empty graph
    When executing query:
      """
      RETURN datetime({epochMillis: 424797300000}) AS theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1983-06-18T15:15Z' |

  Scenario: [27] line 1345
    Given an empty graph
    When executing query:
      """
      RETURN zoned_datetime('2022-06-14T10:02:30Z') AS theDateTime
      """
    Then the result should be, in any order:
      | theDateTime |
      | '2022-06-14T10:02:30Z' |

  Scenario: [28] line 1382
    Given an empty graph
    When executing query:
      """
      WITH datetime.fromEpoch(1683000000, 123456789) AS dateTimeFromEpoch
      RETURN dateTimeFromEpoch
      """
    Then the result should be, in any order:
      | dateTimeFromEpoch |
      | '2023-05-02T04:00:00.123456789Z' |

  Scenario: [29] line 1417
    Given an empty graph
    When executing query:
      """
      WITH datetime.fromEpochMillis(1724198400000) AS dateTimeFromMillis
      RETURN dateTimeFromMillis
      """
    Then the result should be, in any order:
      | dateTimeFromMillis |
      | '2024-08-21T00:00Z' |

  Scenario: [30] line 1454
    Given an empty graph
    When executing query:
      """
      RETURN datetime.realtime() AS currentDateTime
      """
    Then the result should be, in any order:
      | currentDateTime |
      | '2022-06-14T10:02:28.494444Z' |

  Scenario: [31] line 1492
    Given an empty graph
    When executing query:
      """
      RETURN datetime.statement() AS currentDateTime
      """
    Then the result should be, in any order:
      | currentDateTime |
      | '2022-06-14T10:02:28.395Z' |

  Scenario: [32] line 1530
    Given an empty graph
    When executing query:
      """
      RETURN datetime.transaction() AS currentDateTime
      """
    Then the result should be, in any order:
      | currentDateTime |
      | '2022-06-14T10:02:28.290Z' |

  Scenario: [33] line 1553
    Given an empty graph
    When executing query:
      """
      RETURN datetime.transaction('America/Los Angeles') AS currentDateTimeInLA
      """
    Then the result should be, in any order:
      | currentDateTimeInLA |
      | '2022-06-14T03:02:28.338-07:00[America/Los_Angeles]' |

  Scenario: [34] line 1614
    Given an empty graph
    When executing query:
      """
      WITH
        datetime({
          year:2017, month:11, day:11,
          hour:12, minute:31, second:14, nanosecond: 645876123,
          timezone: '+03:00'
        }) AS d
      RETURN
        datetime.truncate('millennium', d, {timezone: 'Europe/Stockholm'}) AS truncMillenium,
        datetime.truncate('year', d, {day: 5}) AS truncYear,
        datetime.truncate('month', d) AS truncMonth,
        datetime.truncate('day', d, {millisecond: 2}) AS truncDay,
        datetime.truncate('hour', d) AS truncHour,
        datetime.truncate('second', d) AS truncSecond
      """
    Then the result should be, in any order:
      | truncMillenium | truncYear | truncMonth | truncDay | truncHour | truncSecond |
      | '2000-01-01T00:00+01:00[Europe/Stockholm]' | '2017-01-05T00:00+03:00' | '2017-11-01T00:00+03:00' | '2017-11-11T00:00:00.002+03:00' | '2017-11-11T12:00+03:00' | '2017-11-11T12:31:14+03:00' |

  Scenario: [35] line 1722
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime() AS now
      """
    Then the result should be, in any order:
      | now |
      | '2022-06-14T10:02:30.447' |

  Scenario: [36] line 1746
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime({timezone: 'America/Los Angeles'}) AS now
      """
    Then the result should be, in any order:
      | now |
      | '2022-06-14T03:02:30.482' |

  Scenario: [37] line 1772
    Given an empty graph
    When executing query:
      """
      RETURN
        localdatetime({
          year: 1984, month: 10, day: 11,
          hour: 12, minute: 31, second: 14, millisecond: 123, microsecond: 456, nanosecond: 789
        }) AS theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-10-11T12:31:14.123456789' |

  Scenario: [38] line 1798
    Given an empty graph
    When executing query:
      """
      RETURN
        localdatetime({
          year: 1984, week: 10, dayOfWeek: 3,
          hour: 12, minute: 31, second: 14, millisecond: 645
        }) AS theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-03-07T12:31:14.645' |

  Scenario: [39] line 1823
    Given an empty graph
    When executing query:
      """
      RETURN
        localdatetime({
          year: 1984, quarter: 3, dayOfQuarter: 45,
          hour: 12, minute: 31, second: 14, nanosecond: 645876123
        }) AS theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-08-14T12:31:14.645876123' |

  Scenario: [40] line 1850
    Given an empty graph
    When executing query:
      """
      RETURN
        localdatetime({
          year: 1984, ordinalDay: 202,
          hour: 12, minute: 31, second: 14, microsecond: 645876
        }) AS theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '1984-07-20T12:31:14.645876' |

  Scenario: [41] line 1876
    Given an empty graph
    When executing query:
      """
      UNWIND [
      localdatetime('2015-07-21T21:40:32.142'),
      localdatetime('2015-W30-2T214032.142'),
      localdatetime('2015-202T21:40:32'),
      localdatetime('2015202T21'),
      localdatetime('Tuesday, November 18, AD 1986', 'EEEE, MMMM d, G uuuu')
      ] AS theDate
      RETURN theDate
      """
    Then the result should be, in any order:
      | theDate |
      | '2015-07-21T21:40:32.142' |
      | '2015-07-21T21:40:32.142' |
      | '2015-07-21T21:40:32' |
      | '2015-07-21T21:00' |
      | '1986-11-18T00:00Z' |

  Scenario: [42] line 1911
    Given an empty graph
    When executing query:
      """
      WITH date({year: 1984, month: 10, day: 11}) AS dd
      RETURN
        localdatetime({date: dd, hour: 10, minute: 10, second: 10}) AS dateHHMMSS,
        localdatetime({date: dd, day: 28, hour: 10, minute: 10, second: 10}) AS dateDDHHMMSS
      """
    Then the result should be, in any order:
      | dateHHMMSS | dateDDHHMMSS |
      | '1984-10-11T10:10:10' | '1984-10-28T10:10:10' |

  Scenario: [43] line 1938
    Given an empty graph
    When executing query:
      """
      WITH time({hour: 12, minute: 31, second: 14, microsecond: 645876, timezone: '+01:00'}) AS tt
      RETURN
        localdatetime({year: 1984, month: 10, day: 11, time: tt}) AS YYYYMMDDTime,
        localdatetime({year: 1984, month: 10, day: 11, time: tt, second: 42}) AS YYYYMMDDTimeSS
      """
    Then the result should be, in any order:
      | YYYYMMDDTime | YYYYMMDDTimeSS |
      | '1984-10-11T12:31:14.645876' | '1984-10-11T12:31:42.645876' |

  Scenario: [44] line 1965
    Given an empty graph
    When executing query:
      """
      WITH
        date({year: 1984, month: 10, day: 11}) AS dd,
        time({hour: 12, minute: 31, second: 14, microsecond: 645876, timezone: '+01:00'}) AS tt
      RETURN
        localdatetime({date: dd, time: tt}) AS dateTime,
        localdatetime({date: dd, time: tt, day: 28, second: 42}) AS dateTimeDDSS
      """
    Then the result should be, in any order:
      | dateTime | dateTimeDDSS |
      | '1984-10-11T12:31:14.645876' | '1984-10-28T12:31:42.645876' |

  Scenario: [45] line 1994
    Given an empty graph
    When executing query:
      """
      WITH
        datetime({
          year: 1984, month: 10, day: 11,
          hour: 12,
          timezone: '+01:00'
        }) AS dd
      RETURN
        localdatetime({datetime: dd}) AS dateTime,
        localdatetime({datetime: dd, day: 28, second: 42}) AS dateTimeDDSS
      """
    Then the result should be, in any order:
      | dateTime | dateTimeDDSS |
      | '1984-10-11T12:00' | '1984-10-28T12:00:42' |

  Scenario: [46] line 2047
    Given an empty graph
    When executing query:
      """
      RETURN local_datetime('2015-07-21T21:40:32.142') AS theDateTime
      """
    Then the result should be, in any order:
      | theDateTime |
      | '2015-07-21T21:40:32.142' |

  Scenario: [47] line 2087
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime.realtime() AS now
      """
    Then the result should be, in any order:
      |  |
      | '2022-06-14T10:02:30.647817' |

  Scenario: [48] line 2110
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime.realtime('America/Los Angeles') AS nowInLA
      """
    Then the result should be, in any order:
      |  |
      | '2022-06-14T03:02:30.691099' |

  Scenario: [49] line 2149
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime.statement() AS now
      """
    Then the result should be, in any order:
      | now |
      | '2022-06-14T10:02:30.570' |

  Scenario: [50] line 2187
    Given an empty graph
    When executing query:
      """
      RETURN localdatetime.transaction() AS now
      """
    Then the result should be, in any order:
      |  |
      | '2022-06-14T10:02:30.532' |

  Scenario: [51] line 2245
    Given an empty graph
    When executing query:
      """
      WITH
        localdatetime({
          year: 2017, month: 11, day: 11,
          hour: 12, minute: 31, second: 14, nanosecond: 645876123
        }) AS d
      RETURN
        localdatetime.truncate('millennium', d) AS truncMillenium,
        localdatetime.truncate('year', d, {day: 2}) AS truncYear,
        localdatetime.truncate('month', d) AS truncMonth,
        localdatetime.truncate('day', d) AS truncDay,
        localdatetime.truncate('hour', d, {nanosecond: 2}) AS truncHour,
        localdatetime.truncate('second', d) AS truncSecond
      """
    Then the result should be, in any order:
      | truncMillenium | truncYear | truncMonth | truncDay | truncHour | truncSecond |
      | '2000-01-01T00:00' | '2017-01-02T00:00' | '2017-11-01T00:00' | '2017-11-11T00:00' | '2017-11-11T12:00:00.000000002' | '2017-11-11T12:31:14' |

  Scenario: [52] line 2338
    Given an empty graph
    When executing query:
      """
      RETURN localtime() AS now
      """
    Then the result should be, in any order:
      | now |
      | '10:02:31.596' |

  Scenario: [53] line 2363
    Given an empty graph
    When executing query:
      """
      RETURN localtime({timezone: 'America/Los Angeles'}) AS nowInLA
      """
    Then the result should be, in any order:
      | nowInLA |
      | '03:02:31.629' |

  Scenario: [54] line 2389
    Given an empty graph
    When executing query:
      """
      UNWIND [
      localtime({hour: 12, minute: 31, second: 14, nanosecond: 789, millisecond: 123, microsecond: 456}),
      localtime({hour: 12, minute: 31, second: 14}),
      localtime({hour: 12})
      ] AS theTime
      RETURN theTime
      """
    Then the result should be, in any order:
      | theTime |
      | '12:31:14.123456789' |
      | '12:31:14' |
      | '12:00' |

  Scenario: [55] line 2417
    Given an empty graph
    When executing query:
      """
      UNWIND [
      localtime('21:40:32.142'),
      localtime('214032.142'),
      localtime('21:40'),
      localtime('21'),
      localtime('6:04', 'k:mm')
      ] AS theTime
      RETURN theTime
      """
    Then the result should be, in any order:
      | theTime |
      | '21:40:32.142' |
      | '21:40:32.142' |
      | '21:40' |
      | '21:00' |
      | '06:04' |

  Scenario: [56] line 2450
    Given an empty graph
    When executing query:
      """
      WITH time({hour: 12, minute: 31, second: 14, microsecond: 645876, timezone: '+01:00'}) AS tt
      RETURN
        localtime({time: tt}) AS timeOnly,
        localtime({time: tt, second: 42}) AS timeSS
      """
    Then the result should be, in any order:
      | timeOnly | timeSS |
      | '12:31:14.645876' | '12:31:42.645876' |

  Scenario: [57] line 2498
    Given an empty graph
    When executing query:
      """
      RETURN local_time('21:40:32.142') AS theTime
      """
    Then the result should be, in any order:
      | theTime |
      | '21:40:32.142' |

  Scenario: [58] line 2536
    Given an empty graph
    When executing query:
      """
      RETURN localtime.realtime() AS now
      """
    Then the result should be, in any order:
      | now |
      | '10:02:31.806895' |

  Scenario: [59] line 2574
    Given an empty graph
    When executing query:
      """
      RETURN localtime.statement() AS now
      """
    Then the result should be, in any order:
      | now |
      | '10:02:31.697' |

  Scenario: [60] line 2597
    Given an empty graph
    When executing query:
      """
      RETURN localtime.statement('America/Los Angeles') AS nowInLA
      """
    Then the result should be, in any order:
      | nowInLA |
      | '03:02:31.737' |

  Scenario: [61] line 2635
    Given an empty graph
    When executing query:
      """
      RETURN localtime.transaction() AS now
      """
    Then the result should be, in any order:
      | now |
      | '10:02:31.662' |

  Scenario: [62] line 2694
    Given an empty graph
    When executing query:
      """
      WITH time({hour: 12, minute: 31, second: 14, nanosecond: 645876123, timezone: '-01:00'}) AS t
      RETURN
        localtime.truncate('day', t) AS truncDay,
        localtime.truncate('hour', t) AS truncHour,
        localtime.truncate('minute', t, {millisecond: 2}) AS truncMinute,
        localtime.truncate('second', t) AS truncSecond,
        localtime.truncate('millisecond', t) AS truncMillisecond,
        localtime.truncate('microsecond', t) AS truncMicrosecond
      """
    Then the result should be, in any order:
      | truncDay | truncHour | truncMinute | truncSecond | truncMillisecond | truncMicrosecond |
      | '00:00:00' | '12:00:00' | '12:31:00.002000000' | '12:31:14' | '12:31:14.645000000' | '12:31:14.645876000' |

  Scenario: [63] line 2791
    Given an empty graph
    When executing query:
      """
      RETURN time() AS currentTime
      """
    Then the result should be, in any order:
      | currentTime |
      | '10:02:32.192Z' |

  Scenario: [64] line 2817
    Given an empty graph
    When executing query:
      """
      RETURN time({timezone: 'America/Los Angeles'}) AS currentTimeInLA
      """
    Then the result should be, in any order:
      | currentTimeInLA |
      | '03:02:32.233-07:00' |

  Scenario: [65] line 2843
    Given an empty graph
    When executing query:
      """
      UNWIND [
      time({hour: 12, minute: 31, second: 14, millisecond: 123, microsecond: 456, nanosecond: 789}),
      time({hour: 12, minute: 31, second: 14, nanosecond: 645876123}),
      time({hour: 12, minute: 31, second: 14, microsecond: 645876, timezone: '+01:00'}),
      time({hour: 12, minute: 31, timezone: '+01:00'}),
      time({hour: 12, timezone: '+01:00'})
      ] AS theTime
      RETURN theTime
      """
    Then the result should be, in any order:
      | theTime |
      | '12:31:14.123456789Z' |
      | '12:31:14.645876123Z' |
      | '12:31:14.645876000+01:00' |
      | '12:31:00+01:00' |
      | '12:00:00+01:00' |

  Scenario: [66] line 2876
    Given an empty graph
    When executing query:
      """
      UNWIND [
      time('21:40:32.142+0100'),
      time('214032.142Z'),
      time('21:40:32+01:00'),
      time('214032-0100'),
      time('21:40-01:30'),
      time('2140-00:00'),
      time('2140-02'),
      time('22+18:00'),
      time('6:04', 'k:mm')
      ] AS theTime
      RETURN theTime
      """
    Then the result should be, in any order:
      | theTime |
      | '21:40:32.142000000+01:00' |
      | '21:40:32.142000000Z' |
      | '21:40:32+01:00' |
      | '21:40:32-01:00' |
      | '21:40:00-01:30' |
      | '21:40:00Z' |
      | '21:40:00-02:00' |
      | '22:00:00+18:00' |
      | '06:04:00Z' |

  Scenario: [67] line 2917
    Given an empty graph
    When executing query:
      """
      WITH localtime({hour: 12, minute: 31, second: 14, microsecond: 645876}) AS tt
      RETURN
        time({time: tt}) AS timeOnly,
        time({time: tt, timezone: '+05:00'}) AS timeTimezone,
        time({time: tt, second: 42}) AS timeSS,
        time({time: tt, second: 42, timezone: '+05:00'}) AS timeSSTimezone
      """
    Then the result should be, in any order:
      | timeOnly | timeTimezone | timeSS | timeSSTimezone |
      | '12:31:14.645876Z' | '12:31:14.645876+05:00' | '12:31:42.645876Z' | '12:31:42.645876+05:00' |

  Scenario: [68] line 2966
    Given an empty graph
    When executing query:
      """
      RETURN zoned_time('21:40:32.142+01:00') AS theTime
      """
    Then the result should be, in any order:
      | theTime |
      | '21:40:32.142+01:00' |

  Scenario: [69] line 3005
    Given an empty graph
    When executing query:
      """
      RETURN time.realtime() AS currentTime
      """
    Then the result should be, in any order:
      |  |
      | '10:02:32.436948Z' |

  Scenario: [70] line 3044
    Given an empty graph
    When executing query:
      """
      RETURN time.statement() AS currentTime
      """
    Then the result should be, in any order:
      | currentTime |
      | '10:02:32.317Z' |

  Scenario: [71] line 3067
    Given an empty graph
    When executing query:
      """
      RETURN time.statement('America/Los Angeles') AS currentTimeInLA
      """
    Then the result should be, in any order:
      | currentTimeInLA |
      | '03:02:32.351-07:00' |

  Scenario: [72] line 3105
    Given an empty graph
    When executing query:
      """
      RETURN time.transaction() AS currentTime
      """
    Then the result should be, in any order:
      | currentTime |
      | '10:02:32.276Z' |

  Scenario: [73] line 3163
    Given an empty graph
    When executing query:
      """
      WITH time({hour: 12, minute: 31, second: 14, nanosecond: 645876123, timezone: '-01:00'}) AS t
      RETURN
        time.truncate('day', t) AS truncDay,
        time.truncate('hour', t) AS truncHour,
        time.truncate('minute', t) AS truncMinute,
        time.truncate('second', t) AS truncSecond,
        time.truncate('millisecond', t, {nanosecond: 2}) AS truncMillisecond,
        time.truncate('microsecond', t) AS truncMicrosecond
      """
    Then the result should be, in any order:
      | truncDay | truncHour | truncMinute | truncSecond | truncMillisecond | truncMicrosecond |
      | '00:00:00-01:00' | '12:00:00-01:00' | '12:31:00-01:00' | '12:31:14-01:00' | '12:31:14.645000002-01:00' | '12:31:14.645876000-01:00' |

