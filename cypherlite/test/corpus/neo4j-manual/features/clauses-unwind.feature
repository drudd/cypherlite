Feature: clauses_unwind
  # UNWIND (clauses/unwind.adoc)

  Scenario: [1] line 40
    Given an empty graph
    When executing query:
      """
      UNWIND [1, 2, 3, null] AS x
      RETURN x, 'val' AS y
      """
    Then the query should succeed

  Scenario: [2] line 67
    Given an empty graph
    When executing query:
      """
      WITH [1, 1, 2, 2] AS coll
      UNWIND coll AS x
      WITH DISTINCT x
      RETURN collect(x) AS setOfVals
      """
    Then the query should succeed

  Scenario: [3] line 92
    Given an empty graph
    When executing query:
      """
      WITH
        [1, 2] AS a,
        [3, 4] AS b
      UNWIND (a + b) AS x
      RETURN x
      """
    Then the query should succeed

  Scenario: [4] line 122
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2], [3, 4], 5] AS nested
      UNWIND nested AS x
      UNWIND x AS y
      RETURN y
      """
    Then the query should succeed

  Scenario: [5] line 157
    Given an empty graph
    When executing query:
      """
      UNWIND [] AS empty
      RETURN 'literal_that_is_not_returned'
      """
    Then the result should be empty

  Scenario: [6] line 172
    Given an empty graph
    When executing query:
      """
      WITH [] AS list
      UNWIND
        CASE
          WHEN list = [] THEN [null]
          ELSE list
        END AS emptylist
      RETURN emptylist
      """
    Then the query should succeed

  Scenario: [7] line 192
    Given an empty graph
    When executing query:
      """
      UNWIND null AS x
      RETURN x, 'some_literal'
      """
    Then the query should succeed

  Scenario: [8] line 227
    Given an empty graph
    And parameters are:
      | events | [{year: 2014, id: 1}, {year: 2014, id: 2}] |
    When executing query:
      """
      UNWIND $events AS event
      MERGE (y:Year {year: event.year})
      MERGE (y)<-[:IN]-(e:Event {id: event.id})
      RETURN e.id AS x ORDER BY x
      """
    Then the query should succeed

