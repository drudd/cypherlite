Feature: values_and_types_boolean_numeric_string
  # Boolean, numeric, and string literals (values-and-types/boolean-numeric-string.adoc)

  Scenario: [1] line 106
    Given an empty graph
    When executing query:
      """
      CREATE (p:Person {name: 'Alice'})
      RETURN s"Hello, {p.name}!" AS greeting
      """
    Then the result should be, in any order:
      | greeting |
      | 'Hello, Alice!' |

  Scenario: [2] line 125
    Given an empty graph
    When executing query:
      """
      WITH 'Keanu' AS firstName, 'Reeves' AS lastName
      RETURN s"{firstName} {lastName}" AS fullName
      """
    Then the result should be, in any order:
      | fullName |
      | 'Keanu Reeves' |

  Scenario: [3] line 146
    Given an empty graph
    When executing query:
      """
      WITH 42 AS age
      RETURN s"Age: {age}" AS result
      """
    Then the result should be, in any order:
      | result |
      | 'Age: 42' |

  Scenario: [4] line 165
    Given an empty graph
    When executing query:
      """
      RETURN s"Use \{curly\} braces" AS result
      """
    Then the query should succeed

  Scenario: [5] line 185
    Given an empty graph
    When executing query:
      """
      WITH 'World' AS name
      RETURN s"Outer: {s'Inner, {name}!'}" AS result
      """
    Then the result should be, in any order:
      | result |
      | 'Outer: Inner, World!' |

