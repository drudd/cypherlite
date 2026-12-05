Feature: syntax_parameters
  # Parameters (syntax/parameters.adoc)

  Scenario: [1] line 69
    Given an empty graph
    And parameters are:
      | name | 'Johan' |
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.name = $name
      RETURN n
      """
    Then the query should succeed

  Scenario: [2] line 87
    Given an empty graph
    And parameters are:
      | name | 'Johan' |
    When executing query:
      """
      MATCH (n:Person {name: $name})
      RETURN n
      """
    Then the query should succeed

  Scenario: [3] line 106
    Given an empty graph
    And parameters are:
      | regex | '.*h.*' |
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.name =~ $regex
      RETURN n.name
      """
    Then the query should succeed

  Scenario: [4] line 126
    Given an empty graph
    And parameters are:
      | name | 'Michael' |
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.name STARTS WITH $name
      RETURN n.name
      """
    Then the query should succeed

  Scenario: [5] line 149
    Given an empty graph
    And parameters are:
      | props | {name: 'Andy', position: 'Developer'} |
    When executing query:
      """
      CREATE ($props)
      """
    Then the query should succeed

  Scenario: [6] line 175
    Given an empty graph
    And parameters are:
      | props | [{awesome: true, name: 'Andy', position: 'Developer'}, {children: 3, name: 'Michael', position: 'Developer'}] |
    When executing query:
      """
      UNWIND $props AS properties
      CREATE (n:Person)
      SET n = properties
      RETURN n
      """
    Then the query should succeed

  Scenario: [7] line 201
    Given an empty graph
    And parameters are:
      | props | {name: 'Andy', position: 'Developer'} |
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.name = 'Michaela'
      SET n = $props
      """
    Then the query should succeed

  Scenario: [8] line 222
    Given an empty graph
    And parameters are:
      | s | 1 |
      | l | 1 |
    When executing query:
      """
      MATCH (n:Person)
      RETURN n.name
      SKIP $s
      LIMIT $l
      """
    Then the query should succeed

  Scenario: [9] line 243
    Given an empty graph
    And parameters are:
      | id | '4:1fd57deb-355d-47bb-a80a-d39ac2d2bcdb:0' |
    When executing query:
      """
      MATCH (n)
      WHERE elementId(n) = $id
      RETURN n.name
      """
    Then the query should succeed

  Scenario: [10] line 265
    Given an empty graph
    And parameters are:
      | ids | ['4:1fd57deb-355d-47bb-a80a-d39ac2d2bcdb:0', '4:1fd57deb-355d-47bb-a80a-d39ac2d2bcdb:1'] |
    When executing query:
      """
      MATCH (n)
      WHERE elementId(n) IN $ids
      RETURN n.name
      """
    Then the query should succeed

