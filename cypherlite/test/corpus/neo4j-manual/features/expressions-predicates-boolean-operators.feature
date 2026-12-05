Feature: expressions_predicates_boolean_operators
  # Boolean operators (expressions/predicates/boolean-operators.adoc)

  Scenario: [1] line 55
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65, role: 'Project manager', email: 'alice@company.com'}),
             (cecil:Person {name: 'Cecil', age: 25, role: 'Software developer', email: 'cecil@private.se'}),
             (cecilia:Person {name: 'Cecilia', age: 31, role: 'Software developer'}),
             (charlie:Person {name: 'Charlie', age: 61, role: 'Security engineer'}),
             (daniel:Person {name: 'Daniel', age: 39, role: 'Director', email: 'daniel@company.com'}),
             (eskil:Person {name: 'Eskil', age: 39, role: 'CEO', email: 'eskil@company.com'})
      """
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.age > 30 AND n.role = 'Software developer'
      RETURN n.name AS name, n.age AS age, n.role AS role
      """
    Then the result should be, in any order:
      | name | age | role |
      | 'Cecilia' | 31 | 'Software developer' |

  Scenario: [2] line 75
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65, role: 'Project manager', email: 'alice@company.com'}),
             (cecil:Person {name: 'Cecil', age: 25, role: 'Software developer', email: 'cecil@private.se'}),
             (cecilia:Person {name: 'Cecilia', age: 31, role: 'Software developer'}),
             (charlie:Person {name: 'Charlie', age: 61, role: 'Security engineer'}),
             (daniel:Person {name: 'Daniel', age: 39, role: 'Director', email: 'daniel@company.com'}),
             (eskil:Person {name: 'Eskil', age: 39, role: 'CEO', email: 'eskil@company.com'})
      """
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.age < 30 OR n.role = 'Software developer'
      RETURN n.name AS name, n.age AS age, n.role AS role
      """
    Then the result should be, in any order:
      | name | age | role |
      | 'Cecilia' | 31 | 'Software developer' |
      | 'Cecil' | 25 | 'Software developer' |

  Scenario: [3] line 96
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65, role: 'Project manager', email: 'alice@company.com'}),
             (cecil:Person {name: 'Cecil', age: 25, role: 'Software developer', email: 'cecil@private.se'}),
             (cecilia:Person {name: 'Cecilia', age: 31, role: 'Software developer'}),
             (charlie:Person {name: 'Charlie', age: 61, role: 'Security engineer'}),
             (daniel:Person {name: 'Daniel', age: 39, role: 'Director', email: 'daniel@company.com'}),
             (eskil:Person {name: 'Eskil', age: 39, role: 'CEO', email: 'eskil@company.com'})
      """
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.age > 30 XOR n.role = 'Software developer'
      RETURN n.name AS name, n.age AS age, n.role AS role
      """
    Then the result should be, in any order:
      | name | age | role |
      | 'Alice' | 65 | 'Project manager' |
      | 'Cecil' | 25 | 'Software developer' |
      | 'Charlie' | 61 | 'Security engineer' |
      | 'Eskil' | 39 | 'CEO' |
      | 'Daniel' | 39 | 'Director' |

  Scenario: [4] line 120
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65, role: 'Project manager', email: 'alice@company.com'}),
             (cecil:Person {name: 'Cecil', age: 25, role: 'Software developer', email: 'cecil@private.se'}),
             (cecilia:Person {name: 'Cecilia', age: 31, role: 'Software developer'}),
             (charlie:Person {name: 'Charlie', age: 61, role: 'Security engineer'}),
             (daniel:Person {name: 'Daniel', age: 39, role: 'Director', email: 'daniel@company.com'}),
             (eskil:Person {name: 'Eskil', age: 39, role: 'CEO', email: 'eskil@company.com'})
      """
    When executing query:
      """
      MATCH (n:Person)
      WHERE NOT n.age = 39
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Alice' | 65 |
      | 'Cecil' | 25 |
      | 'Cecilia' | 31 |
      | 'Charlie' | 61 |

  Scenario: [5] line 166
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65, role: 'Project manager', email: 'alice@company.com'}),
             (cecil:Person {name: 'Cecil', age: 25, role: 'Software developer', email: 'cecil@private.se'}),
             (cecilia:Person {name: 'Cecilia', age: 31, role: 'Software developer'}),
             (charlie:Person {name: 'Charlie', age: 61, role: 'Security engineer'}),
             (daniel:Person {name: 'Daniel', age: 39, role: 'Director', email: 'daniel@company.com'}),
             (eskil:Person {name: 'Eskil', age: 39, role: 'CEO', email: 'eskil@company.com'})
      """
    When executing query:
      """
      MATCH (n:Person)
      WHERE n.role = 'Software developer' XOR (n.age > 60 AND n.role = 'Security engineer') OR NOT (n.role = 'Director' OR n.name = 'Eskil')
      RETURN n.name AS name, n.age AS age, n.role AS role
      """
    Then the result should be, in any order:
      | name | age | role |
      | 'Alice' | 65 | 'Project manager' |
      | 'Cecil' | 25 | 'Software developer' |
      | 'Cecilia' | 31 | 'Software developer' |
      | 'Charlie' | 61 | 'Security engineer' |

