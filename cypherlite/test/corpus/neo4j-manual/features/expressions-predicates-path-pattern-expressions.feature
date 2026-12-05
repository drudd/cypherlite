Feature: expressions_predicates_path_pattern_expressions
  # Path pattern expressions (expressions/predicates/path-pattern-expressions.adoc)

  Scenario: [1] line 36
    Given an empty graph
    When executing query:
      """
      CREATE (alice:Person {name:'Alice', age: 65, role: 'Project manager'}),
             (cecil:Person {name: 'Cecil', age: 25, role: 'Software developer'}),
             (cecilia:Person {name: 'Cecilia', age: 31, role: 'Software developer'}),
             (cecil)-[:WORKS_FOR {since: 2023}]->(alice),
             (cecilia)-[:WORKS_FOR {since: 2015}]->(alice)
      """
    Then the query should succeed

  Scenario: [2] line 50
    Given an empty graph
    When executing query:
      """
      MATCH (employee:Person)
      WHERE (employee)-[:WORKS_FOR]->(:Person {name: 'Alice'})
      RETURN employee.name AS employee
      """
    Then the result should be, in any order:
      | employee |
      | 'Cecil' |
      | 'Cecilia' |

  Scenario: [3] line 71
    Given an empty graph
    When executing query:
      """
      MATCH (employee:Person)
      WHERE NOT employee.name = 'Cecil' AND (employee)-[:WORKS_FOR]->(:Person {name: 'Alice'})
      RETURN employee.name AS employee
      """
    Then the result should be, in any order:
      | employee |
      | 'Cecilia' |

  Scenario: [4] line 95
    Given an empty graph
    When executing query:
      """
      RETURN NOT (:Person {name: "Alice"})<-[:WORKS_FOR {since: 2023}]-(:Person) AS patternCheck
      """
    Then the result should be, in any order:
      | patternCheck |
      | false |

  Scenario: [5] line 117
    Given an empty graph
    When executing query:
      """
      RETURN exists((:Person)-[:WORKS_FOR {since: 2023}]->(:Person {name: "Alice"})) AS patternCheck
      """
    Then the result should be, in any order:
      | patternCheck |
      | true |

  Scenario: [6] line 142
    Given an empty graph
    When executing query:
      """
      MATCH (employee:Person)-[:WORKS_FOR]->(p)
        WHERE (p:Person)
      RETURN employee.name AS employee, (p:Person) AS workForAPeron
      """
    Then the query should succeed

  Scenario: [7] line 150
    Given an empty graph
    When executing query:
      """
      MATCH (employee:Person)-[:WORKS_FOR]->(p)
        WHERE p:Person
      RETURN employee.name AS employee, p:Person AS workForAPerson
      """
    Then the result should be, in any order:
      | employee | workForAPerson |
      | 'Cecil' | true |
      | 'Cecilia' | true |

  Scenario: [8] line 176
    Given an empty graph
    When executing query:
      """
      MATCH (employee:Person)-[:WORKS_FOR]->(p)
        WHERE (p)
      RETURN employee.name AS employee
      """
    Then an Error should be raised at any time: *

