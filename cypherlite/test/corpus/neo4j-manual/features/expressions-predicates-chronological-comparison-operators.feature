Feature: expressions_predicates_chronological_comparison_operators
  # Chronological comparison operators (expressions/predicates/chronological-comparison-operators.adoc)

  Scenario: [1] line 68
    Given an empty graph
    When executing query:
      """
      RETURN datetime('2020-01-01T12:00Z') IS SAME INSTANT datetime('2020-01-01T13:00+01:00') AS sameInstant,
             datetime('2020-01-01T12:00Z') IS SAME REPRESENTATION datetime('2020-01-01T13:00+01:00') AS sameRepresentation
      """
    Then the result should be, in any order:
      | sameInstant | sameRepresentation |
      | true | false |

  Scenario: [2] line 98
    Given an empty graph
    When executing query:
      """
      RETURN date('2020-01-01') IS BEFORE datetime('2020-01-01T00:00Z') AS beforeMixedGroups,
             date('2020-01-01') IS SAME INSTANT datetime('2020-01-01T00:00Z') AS sameInstantMixedGroups,
             1 IS NOT BEFORE 2 AS notBeforeNumbers,
             1 IS NOT SAME INSTANT 2 AS notSameInstantNumbers
      """
    Then the result should be, in any order:
      | beforeMixedGroups | sameInstantMixedGroups | notBeforeNumbers | notSameInstantNumbers |
      | null | false | null | true |

  Scenario: [3] line 142
    Given an empty graph
    And having executed:
      """
      CREATE (:Event {name: 'Planning', startsAt: datetime('2026-10-05T12:00:00+02:00')}),
             (:Event {name: 'Review', startsAt: datetime('2026-10-05T11:00:00Z')}),
             (:Event {name: 'Retrospective', startsAt: datetime('2026-10-06T09:00:00Z')})
      """
    When executing query:
      """
      MATCH (e:Event)
      WHERE e.startsAt IS BEFORE datetime('2026-10-05T11:00:00Z')
      RETURN e.name AS name, e.startsAt AS startsAt
      ORDER BY name
      """
    Then the result should be, in order:
      | name | startsAt |
      | 'Planning' | '2026-10-05T12:00+02:00' |

  Scenario: [4] line 162
    Given an empty graph
    And having executed:
      """
      CREATE (:Event {name: 'Planning', startsAt: datetime('2026-10-05T12:00:00+02:00')}),
             (:Event {name: 'Review', startsAt: datetime('2026-10-05T11:00:00Z')}),
             (:Event {name: 'Retrospective', startsAt: datetime('2026-10-06T09:00:00Z')})
      """
    When executing query:
      """
      MATCH (e:Event)
      RETURN e.name AS name,
             CASE e.startsAt
               WHEN IS BEFORE datetime('2026-10-05T11:00:00Z') THEN 'before'
               WHEN IS SAME INSTANT datetime('2026-10-05T11:00:00Z') THEN 'same instant'
               ELSE 'after'
             END AS position
      ORDER BY name
      """
    Then the result should be, in order:
      | name | position |
      | 'Planning' | 'before' |
      | 'Retrospective' | 'after' |
      | 'Review' | 'same instant' |

  Scenario: [5] line 187
    Given an empty graph
    And having executed:
      """
      CREATE (:Event {name: 'Planning', startsAt: datetime('2026-10-05T12:00:00+02:00')}),
             (:Event {name: 'Review', startsAt: datetime('2026-10-05T11:00:00Z')}),
             (:Event {name: 'Retrospective', startsAt: datetime('2026-10-06T09:00:00Z')})
      """
    When executing query:
      """
      MATCH (e:Event)
      WHERE e.startsAt IS AFTER datetime('2026-10-05T11:00:00Z')
      RETURN e.name AS name, e.startsAt AS startsAt
      ORDER BY name
      """
    Then the result should be, in order:
      | name | startsAt |
      | 'Retrospective' | '2026-10-06T09:00Z' |

  Scenario: [6] line 213
    Given an empty graph
    And having executed:
      """
      CREATE (:Event {name: 'Planning', startsAt: datetime('2026-10-05T12:00:00+02:00')}),
             (:Event {name: 'Review', startsAt: datetime('2026-10-05T11:00:00Z')}),
             (:Event {name: 'Retrospective', startsAt: datetime('2026-10-06T09:00:00Z')})
      """
    When executing query:
      """
      RETURN date('2026-10-05') IS BEFORE date('2026-10-06') AS dateBefore,
             localtime('09:00') IS AFTER localtime('10:00') AS timeAfter,
             localdatetime('2026-10-05T12:00:00') IS SAME INSTANT localdatetime('2026-10-05T12:00:00') AS sameInstant
      """
    Then the result should be, in any order:
      | dateBefore | timeAfter | sameInstant |
      | true | false | true |

