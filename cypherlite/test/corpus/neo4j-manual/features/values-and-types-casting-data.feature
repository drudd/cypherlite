Feature: values_and_types_casting_data
  # Casting data values (values-and-types/casting-data.adoc)

  Scenario: [1] line 59
    Given an empty graph
    When executing query:
      """
      CREATE (keanu:Person {name:'Keanu Reeves', age: 58, active:true}),
             (carrieAnne:Person  {name:'Carrie-Anne Moss', age: 55, active:true}),
             (keanu)-[r:KNOWS {since:1999}]->(carrieAnne)
      """
    Then the query should succeed

  Scenario: [2] line 72
    Given an empty graph
    When executing query:
      """
      MATCH (keanu:Person {name:'Keanu Reeves'})
      RETURN toFloat(keanu.age), toInteger(keanu.name)
      """
    Then the query should succeed

  Scenario: [3] line 92
    Given an empty graph
    When executing query:
      """
      WITH date({
        year: 2023, month: 5, day: 2
      }) AS d
      RETURN toFloat(d)
      """
    Then an Error should be raised at any time: *

  Scenario: [4] line 111
    Given an empty graph
    When executing query:
      """
      WITH date({
        year: 2023, month: 5, day: 2
      }) AS d
      RETURN toFloatOrNull(d)
      """
    Then the query should succeed

  Scenario: [5] line 130
    Given an empty graph
    When executing query:
      """
      MATCH (keanu:Person {name:'Keanu Reeves'})
      RETURN toStringList([keanu.name, keanu.age]) AS keanuList
      """
    Then the query should succeed

  Scenario: [6] line 152
    Given an empty graph
    When executing query:
      """
      MATCH (keanu:Person {name:'Keanu Reeves'})-[r:KNOWS]-()
      SET keanu.age = toString(keanu.age),
          keanu.active = toString(keanu.active),
          r.since = toString(r.since)
      RETURN keanu.age, keanu.active, r.since
      """
    Then the query should succeed

