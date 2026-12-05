Feature: queries_composed_queries_conditional_queries
  # Conditional queries (`WHEN`) (queries/composed-queries/conditional-queries.adoc)

  Scenario: [1] line 57
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      WHEN false THEN RETURN 1 AS x
      WHEN true THEN RETURN 2 AS x
      WHEN true THEN RETURN 3 AS x
      ELSE RETURN 3 AS x
      """
    Then the result should be, in any order:
      | x |
      | 2 |

  Scenario: [2] line 79
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      WHEN true THEN {
        MATCH (n:Person) WHERE n.name STARTS WITH "A"
        RETURN n.name AS name
      }
      ELSE { 
        MATCH (n:Person)
        RETURN n.name AS name
      }
      """
    Then the result should be, in any order:
      | name |
      | 'Alice' |

  Scenario: [3] line 113
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      WHEN true THEN RETURN 2
      ELSE RETURN 3
      """
    Then an Error should be raised at any time: *

  Scenario: [4] line 120
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      WHEN true THEN RETURN 2 AS x
      ELSE RETURN 3 AS y
      """
    Then an Error should be raised at any time: *

  Scenario: [5] line 127
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      WHEN true THEN RETURN 2 AS x, 3 AS y
      ELSE RETURN 3 AS x
      """
    Then an Error should be raised at any time: *

  Scenario: [6] line 137
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      MATCH (n)-[:WORKS_FOR]->(manager:Person)
      WHEN manager IS NULL THEN {
        MERGE (n)-[:WORKS_FOR]->(newManager: Person {name: 'Peter', age: 36})
      }
      RETURN n.name AS employees,
             m.name AS manager,
             newManager.name AS newManagerNode
      """
    Then an Error should be raised at any time: *

  Scenario: [7] line 178
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      MATCH (n:Person)
      OPTIONAL MATCH (n)-[:WORKS_FOR]->(manager:Person)
      CALL (*) {
        WHEN manager IS NULL THEN {
          MERGE (newManager: Person {name: 'Peter', age: 36})
          MERGE (n)-[:WORKS_FOR]->(newManager)
          RETURN newManager, n.name AS employee
        }
      }
      RETURN newManager.name AS newManager,
             collect(employee) AS employees
      """
    Then the result should be, in any order:
      | newManager | employees |
      | 'Peter' | ['Daniel', 'Eskil'] |

  Scenario: [8] line 217
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      MATCH (n:Person)
      OPTIONAL MATCH (n)-[r:WORKS_FOR]->(m:Person)
      CALL (*) { 
        WHEN n.age > 60 THEN {
          SET n.ageGroup = 'Veteran'
          RETURN n.ageGroup AS ageGroup
        }
        WHEN n.age >= 35 AND n.age <= 59 THEN {
          SET n.ageGroup = 'Senior'
          RETURN n.ageGroup AS ageGroup
        }
        ELSE {
          SET n.ageGroup = 'Junior'
          RETURN n.ageGroup AS ageGroup
        }
      }
      CALL (*) {
        WHEN m.age > n.age THEN {
          RETURN collect([m.name, m.ageGroup]) AS manager
        }
      }
      RETURN n.name AS name, ageGroup, manager
      """
    Then the result should be, in any order:
      | name | ageGroup | manager |
      | 'Bob' | 'Junior' | [['Alice', 'Veteran']] |

  Scenario: [9] line 285
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      MATCH (n:Person)
      WHERE EXISTS {
        WHEN n.age > 40 THEN {
          RETURN n.name AS x
        }
        ELSE {
          MATCH (n)-[:LOVES]->(x:Person)
          RETURN x
        }
      }
      RETURN n.name AS name,
             n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Alice' | 65 |
      | 'Charlie' | 61 |
      | 'Bob' | 25 |

  Scenario: [10] line 391
    Given an empty graph
    And having executed:
      """
      CREATE (alice:Person {name:'Alice', age: 65}),
             (bob:Person {name: 'Bob', age: 25}),
             (charlie:Person {name: 'Charlie', age: 61}),
             (daniel:Person {name: 'Daniel', age: 39}),
             (eskil:Person {name: 'Eskil', age: 39}),
             (bob)-[:WORKS_FOR]->(alice),
             (alice)-[:WORKS_FOR]->(daniel),
             (charlie)-[:WORKS_FOR]->(daniel),
             (bob)-[:LOVES]->(eskil),
             (charlie)-[:LOVES]->(alice)
      """
    When executing query:
      """
      MATCH (n:Person)
      CALL (n) { 
        OPTIONAL MATCH (n)-[r:LOVES]->(m:Person)
        CALL (*) {
          WHEN r IS NULL THEN {
            RETURN n.name AS person, "Loves no one" AS message
          }
          ELSE {
            RETURN n.name AS person, "Loves somebody" AS message
          }
        }
        RETURN person, message
        UNION
        CALL (*) {
          WHEN n.age < 40 THEN {
            RETURN n.name AS person, "Under 40" AS message
          }
          ELSE {
            RETURN n.name AS person, "40 or older" AS message
          }
        }
        RETURN person, message
      }
      RETURN person, collect(message) AS status
      """
    Then the result should be, in any order:
      | person | status |
      | 'Alice' | ['Loves no one', '40 or older'] |
      | 'Charlie' | ['Loves somebody', '40 or older'] |
      | 'Daniel' | ['Loves no one', 'Under 40'] |
      | 'Eskil' | ['Loves no one', 'Under 40'] |
      | 'Peter' | ['Loves no one', 'Under 40'] |
      | 'Bob' | ['Loves somebody', 'Under 40'] |

