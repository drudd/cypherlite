Feature: expressions_predicates_string_operators
  # String operators (expressions/predicates/string-operators.adoc)

  Scenario: [1] line 45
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
      WHERE n.name STARTS WITH 'C'
      RETURN n.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Cecil' |
      | 'Cecilia' |
      | 'Charlie' |

  Scenario: [2] line 67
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
      WHERE n.role ENDS WITH 'developer'
      RETURN n.name AS name, n.role AS role
      """
    Then the result should be, in any order:
      | name | role |
      | 'Cecil' | 'Software developer' |
      | 'Cecilia' | 'Software developer' |

  Scenario: [3] line 88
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
      WHERE n.role CONTAINS 'eng'
      RETURN n.name AS name, n.role AS role
      """
    Then the result should be, in any order:
      | name | role |
      | 'Charlie' | 'Security engineer' |

  Scenario: [4] line 121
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
      WHERE n.email =~ '.*@company.com'
      RETURN n.name AS name, n.email AS email
      """
    Then the result should be, in any order:
      | name | email |
      | 'Alice' | 'alice@company.com' |
      | 'Daniel' | 'daniel@company.com' |
      | 'Eskil' | 'eskil@company.com' |

  Scenario: [5] line 145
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
      WHERE n.name =~ '(?i)CEC.*'
      RETURN n.name
      """
    Then the result should be, in any order:
      | name |
      | 'Cecil' |
      | 'Cecilia' |

  Scenario: [6] line 176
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
      WHERE n.email =~ '.*\\.se'
      RETURN n.name AS name, n.email AS email
      """
    Then the result should be, in any order:
      | name | email |
      | 'Cecil' | 'cecil@private.se' |

  Scenario: [7] line 241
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
      RETURN 'the \u212B char' IS NORMALIZED AS normalized
      """
    Then the query should succeed

  Scenario: [8] line 267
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
      RETURN 'the \u212B char' IS NOT NORMALIZED AS notNormalized
      """
    Then the query should succeed

  Scenario: [9] line 302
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
      WITH 'the \u00E4 char' as myString
      RETURN myString IS NFC NORMALIZED AS nfcNormalized,
          myString IS NFD NORMALIZED AS nfdNormalized
      """
    Then the query should succeed

