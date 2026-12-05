Feature: expressions_predicates_comparison_operators
  # Comparison operators (expressions/predicates/comparison-operators.adoc)

  Scenario: [1] line 51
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
      WHERE n.role = 'Software developer'
      RETURN n.name AS name, n.role AS role
      """
    Then the result should be, in any order:
      | name | role |
      | 'Cecil' | 'Software developer' |
      | 'Cecilia' | 'Software developer' |

  Scenario: [2] line 72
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
      WHERE n.role <> 'Software developer'
      RETURN n.name AS name, n.role AS role
      """
    Then the result should be, in any order:
      | name | role |
      | 'Alice' | 'Project manager' |
      | 'Charlie' | 'Security engineer' |
      | 'Daniel' | 'Director' |
      | 'Eskil' | 'CEO' |

  Scenario: [3] line 95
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
      WHERE n.age < 39
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Cecil' | 25 |
      | 'Cecilia' | 31 |

  Scenario: [4] line 116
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
      WHERE n.age <= 39
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Cecil' | 25 |
      | 'Cecilia' | 31 |
      | 'Daniel' | 39 |
      | 'Eskil' | 39 |

  Scenario: [5] line 139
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
      WHERE n.age > 39
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Alice' | 65 |
      | 'Charlie' | 61 |

  Scenario: [6] line 160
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
      WHERE n.age >= 39
      RETURN n.name AS name, n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Alice' | 65 |
      | 'Charlie' | 61 |
      | 'Daniel' | 39 |
      | 'Eskil' | 39 |

  Scenario: [7] line 183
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
      WHERE n.email IS NULL
      RETURN n.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Cecilia' |
      | 'Charlie' |

  Scenario: [8] line 206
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
      WHERE n.email IS NOT NULL
      RETURN n.name AS name, n.email AS email
      """
    Then the result should be, in any order:
      | name | email |
      | 'Alice' | 'alice@company.com' |
      | 'Cecil' | 'cecil@private.se' |
      | 'Daniel' | 'daniel@company.com' |
      | 'Eskil' | 'eskil@company.com' |

  Scenario: [9] line 240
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
      WHERE PROPERTY_EXISTS(n, email)
      RETURN n.name AS name, n.email AS email
      """
    Then the query should succeed

  Scenario: [10] line 250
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
      WHERE n.email IS NOT NULL
      RETURN n.name AS name, n.email AS email
      """
    Then the query should succeed

