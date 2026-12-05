Feature: expressions_predicates_list_operators
  # List operators (expressions/predicates/list-operators.adoc)

  Scenario: [1] line 42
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
      WHERE n.role IN ['Software developer', 'Project manager']
      RETURN n.name AS name, n.role AS role
      """
    Then the result should be, in any order:
      | name | role |
      | 'Alice' | 'Project manager' |
      | 'Cecil' | 'Software developer' |
      | 'Cecilia' | 'Software developer' |

  Scenario: [2] line 63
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
      MATCH (p:Person)
      WITH p, ['Software developer', 'CEO'] AS roles
      WHERE p.role IN roles
      RETURN p.name AS name, p.role AS role
      """
    Then the result should be, in any order:
      | name | role |
      | 'Cecil' | 'Software developer' |
      | 'Cecilia' | 'Software developer' |
      | 'Eskil' | 'CEO' |

  Scenario: [3] line 86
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
      WITH ['Cecil', 'Eskil'] AS names
      MATCH (ce:Person)
      WHERE ce.name IN names
      WITH collect(ce.role) AS roles, names
      MATCH (p:Person)
      WHERE p.role IN roles AND NOT p.name IN names
      RETURN p.name AS name, p.role AS role
      """
    Then the result should be, in any order:
      | name | role |
      | 'Cecilia' | 'Software developer' |

  Scenario: [4] line 119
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
      MATCH (p:Person)
      WITH collect(p.age) AS allAges
      RETURN 39 IN allAges AS listWithDuplicates
      """
    Then the result should be, in any order:
      | listWithDuplicates |
      | true |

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
      RETURN null IN [1, 2, null] AS nullInList, 123 IN null AS valueInNull
      """
    Then the result should be, in any order:
      | nullInList | valueInNull |
      | null | null |

  Scenario: [6] line 164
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
      RETURN any(x IN [1, 2, null] WHERE x IS NULL) AS containsNull
      """
    Then the result should be, in any order:
      | containsNull |
      | true |

  Scenario: [7] line 187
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
      RETURN [0, 2] IN [[1, 2], [3, 4]] AS listInNestedList
      """
    Then the result should be, in any order:
      | listInNestedList |
      | false |

  Scenario: [8] line 205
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
      RETURN [3, 4] IN [[1, 2], [3, 4]] AS listInNestedList
      """
    Then the result should be, in any order:
      | listInNestedList |
      | true |

  Scenario: [9] line 223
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
      RETURN [1] IN [[1, 2], [3, 4]] AS listInNestedTest
      """
    Then the result should be, in any order:
      | listInNestedList |
      | false |

  Scenario: [10] line 246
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
      WITH [1,3,4] AS sub, [3,5,1,7,6,2,8,4] AS list
      RETURN all(x IN sub WHERE x IN list) AS subInList
      """
    Then the result should be, in any order:
      | subInList |
      | true |

  Scenario: [11] line 266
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
      WITH [1,3,9] AS sub, [3,5,1,7,6,2,8,4] AS list
      RETURN all(x IN sub WHERE x IN list) AS subInList
      """
    Then the result should be, in any order:
      | subInList |
      | false |

