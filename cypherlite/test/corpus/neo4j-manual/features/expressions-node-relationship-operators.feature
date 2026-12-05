Feature: expressions_node_relationship_operators
  # Node and relationship operators (expressions/node-relationship-operators.adoc)

  Scenario: [1] line 47
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {firstName:'Alice', middleName: 'Catherine', lastName: 'Baxter'}),
             (cecil:Person {firstName: 'Cecil', middleName: 'David', lastName: 'Ericson'}),
             (cecilia:Person {firstName: 'Cecilia', lastName: 'Farega'}),
             (cecil)-[:WORKS_FOR {since: 2023}]->(alice),
             (cecilia)-[:WORKS_FOR {since: 2015}]->(alice)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.firstName AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Alice' |
      | 'Cecil' |
      | 'Cecilia' |

  Scenario: [2] line 67
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {firstName:'Alice', middleName: 'Catherine', lastName: 'Baxter'}),
             (cecil:Person {firstName: 'Cecil', middleName: 'David', lastName: 'Ericson'}),
             (cecilia:Person {firstName: 'Cecilia', lastName: 'Farega'}),
             (cecil)-[:WORKS_FOR {since: 2023}]->(alice),
             (cecilia)-[:WORKS_FOR {since: 2015}]->(alice)
      """
    When executing query:
      """
      MATCH (employee:Person)-[r:WORKS_FOR]->(manager:Person)
      RETURN employee.firstName AS employee,
             r.since AS employedSince,
             manager.firstName AS manager
      """
    Then the result should be, in any order:
      | employee | employedSince | manager |
      | 'Cecil' | 2023 | 'Alice' |
      | 'Cecilia' | 2015 | 'Alice' |

  Scenario: [3] line 94
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {firstName:'Alice', middleName: 'Catherine', lastName: 'Baxter'}),
             (cecil:Person {firstName: 'Cecil', middleName: 'David', lastName: 'Ericson'}),
             (cecilia:Person {firstName: 'Cecilia', lastName: 'Farega'}),
             (cecil)-[:WORKS_FOR {since: 2023}]->(alice),
             (cecilia)-[:WORKS_FOR {since: 2015}]->(alice)
      """
    When executing query:
      """
      LET nodeProperty = 'lastName'
      MATCH (p:Person)
      RETURN p[nodeProperty] AS lastName
      """
    Then the result should be, in any order:
      | lastName |
      | 'Baxter' |
      | 'Ericson' |
      | 'Farega' |

  Scenario: [4] line 124
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {firstName:'Alice', middleName: 'Catherine', lastName: 'Baxter'}),
             (cecil:Person {firstName: 'Cecil', middleName: 'David', lastName: 'Ericson'}),
             (cecilia:Person {firstName: 'Cecilia', lastName: 'Farega'}),
             (cecil)-[:WORKS_FOR {since: 2023}]->(alice),
             (cecilia)-[:WORKS_FOR {since: 2015}]->(alice)
      """
    And parameters are:
      | propertyName | 'middleName' |
    When executing query:
      """
      MATCH (p:Person)
      RETURN p[$propertyName] AS middleName
      """
    Then the result should be, in any order:
      | middleName |
      | 'Catherine' |
      | 'David' |
      | null |

  Scenario: [5] line 149
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {firstName:'Alice', middleName: 'Catherine', lastName: 'Baxter'}),
             (cecil:Person {firstName: 'Cecil', middleName: 'David', lastName: 'Ericson'}),
             (cecilia:Person {firstName: 'Cecilia', lastName: 'Farega'}),
             (cecil)-[:WORKS_FOR {since: 2023}]->(alice),
             (cecilia)-[:WORKS_FOR {since: 2015}]->(alice)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.firstName || ' ' || p.middleName || ' ' || p.lastName AS fullName
      """
    Then the result should be, in any order:
      | fullName |
      | 'Alice Catherine Baxter' |
      | 'Cecil David Ericson' |
      | null |

  Scenario: [6] line 172
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {firstName:'Alice', middleName: 'Catherine', lastName: 'Baxter'}),
             (cecil:Person {firstName: 'Cecil', middleName: 'David', lastName: 'Ericson'}),
             (cecilia:Person {firstName: 'Cecilia', lastName: 'Farega'}),
             (cecil)-[:WORKS_FOR {since: 2023}]->(alice),
             (cecilia)-[:WORKS_FOR {since: 2015}]->(alice)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.firstName || coalesce(' ' + p.middleName, '') || ' ' || p.lastName AS fullName
      """
    Then the result should be, in any order:
      | fullName |
      | 'Alice Catherine Baxter' |
      | 'Cecil David Ericson' |
      | 'Cecilia Farega' |

