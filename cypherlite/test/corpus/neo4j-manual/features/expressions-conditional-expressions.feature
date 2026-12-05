Feature: expressions_conditional_expressions
  # Conditional expressions (CASE) (expressions/conditional-expressions.adoc)

  Scenario: [1] line 76
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Person {name:'Alice', age: 38, eyes: 'brown'}),
        (bob:Person {name: 'Bob', age: 25, eyes: 'blue'}),
        (charlie:Person {name: 'Charlie', age: 53, eyes: 'green'}),
        (daniel:Person {name: 'Daniel', eyes: 'brown'}),
        (eskil:Person {name: 'Eskil', age: 41, eyes: 'blue'}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (n:Person)
      RETURN
      CASE n.eyes
        WHEN 'blue'  THEN 1
        WHEN 'brown', 'hazel' THEN 2
        ELSE 3
      END AS result, n.eyes
      """
    Then the result should be, in any order:
      | result | n.eyes |
      | 2 | 'brown' |
      | 1 | 'blue' |
      | 3 | 'green' |
      | 2 | 'brown' |
      | 1 | 'blue' |

  Scenario: [2] line 147
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Person {name:'Alice', age: 38, eyes: 'brown'}),
        (bob:Person {name: 'Bob', age: 25, eyes: 'blue'}),
        (charlie:Person {name: 'Charlie', age: 53, eyes: 'green'}),
        (daniel:Person {name: 'Daniel', eyes: 'brown'}),
        (eskil:Person {name: 'Eskil', age: 41, eyes: 'blue'}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (n:Person)
      RETURN n.name,
      CASE n.age
        WHEN IS NULL, IS NOT TYPED INTEGER | FLOAT THEN "Unknown"
        WHEN = 0, = 1, = 2 THEN "Baby"
        WHEN <= 13 THEN "Child"
        WHEN < 20 THEN "Teenager"
        WHEN < 30 THEN "Young Adult"
        WHEN > 1000 THEN "Immortal"
        ELSE "Adult"
      END AS result
      """
    Then the result should be, in any order:
      | n.name | result |
      | 'Alice' | 'Adult' |
      | 'Bob' | 'Young Adult' |
      | 'Charlie' | 'Adult' |
      | 'Daniel' | 'Unknown' |
      | 'Eskil' | 'Adult' |

  Scenario: [3] line 208
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Person {name:'Alice', age: 38, eyes: 'brown'}),
        (bob:Person {name: 'Bob', age: 25, eyes: 'blue'}),
        (charlie:Person {name: 'Charlie', age: 53, eyes: 'green'}),
        (daniel:Person {name: 'Daniel', eyes: 'brown'}),
        (eskil:Person {name: 'Eskil', age: 41, eyes: 'blue'}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (n:Person)
      RETURN
      CASE
        WHEN n.eyes = 'blue' THEN 1
        WHEN n.age < 40      THEN 2
        ELSE 3
      END AS result, n.eyes, n.age
      """
    Then the result should be, in any order:
      | result | n.eyes | n.age |
      | 2 | 'brown' | 38 |
      | 1 | 'blue' | 25 |
      | 3 | 'green' | 53 |
      | 3 | 'brown' | null |
      | 1 | 'blue' | 41 |

  Scenario: [4] line 239
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Person {name:'Alice', age: 38, eyes: 'brown'}),
        (bob:Person {name: 'Bob', age: 25, eyes: 'blue'}),
        (charlie:Person {name: 'Charlie', age: 53, eyes: 'green'}),
        (daniel:Person {name: 'Daniel', eyes: 'brown'}),
        (eskil:Person {name: 'Eskil', age: 41, eyes: 'blue'}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (n:Person)
      RETURN n.name,
      CASE n.age  // <1>
        WHEN null THEN -1  // <2>
        ELSE n.age - 10 // <3>
      END AS age_10_years_ago
      """
    Then the result should be, in any order:
      | n.name | age_10_years_ago |
      | 'Alice' | 28 |
      | 'Bob' | 15 |
      | 'Charlie' | 43 |
      | 'Daniel' | null |
      | 'Eskil' | 31 |

  Scenario: [5] line 265
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Person {name:'Alice', age: 38, eyes: 'brown'}),
        (bob:Person {name: 'Bob', age: 25, eyes: 'blue'}),
        (charlie:Person {name: 'Charlie', age: 53, eyes: 'green'}),
        (daniel:Person {name: 'Daniel', eyes: 'brown'}),
        (eskil:Person {name: 'Eskil', age: 41, eyes: 'blue'}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (n:Person)
      RETURN n.name,
      CASE  // <1>
        WHEN n.age IS NULL THEN -1  // <2>
        ELSE n.age - 10
      END AS age_10_years_ago
      """
    Then the result should be, in any order:
      | n.name | age_10_years_ago |
      | 'Alice' | 28 |
      | 'Bob' | 15 |
      | 'Charlie' | 43 |
      | 'Daniel' | -1 |
      | 'Eskil' | 31 |

  Scenario: [6] line 297
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Person {name:'Alice', age: 38, eyes: 'brown'}),
        (bob:Person {name: 'Bob', age: 25, eyes: 'blue'}),
        (charlie:Person {name: 'Charlie', age: 53, eyes: 'green'}),
        (daniel:Person {name: 'Daniel', eyes: 'brown'}),
        (eskil:Person {name: 'Eskil', age: 41, eyes: 'blue'}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      MATCH (n:Person)
      WITH n,
      CASE n.eyes
        WHEN 'blue'  THEN 1
        WHEN 'brown' THEN 2
        ELSE 3
      END AS colorCode
      SET n.colorCode = colorCode
      RETURN n.name, n.colorCode
      """
    Then the result should be, in any order:
      | n.name | n.colorCode |
      | 'Alice' | 2 |
      | 'Bob' | 1 |
      | 'Charlie' | 3 |
      | 'Daniel' | 2 |
      | 'Eskil' | 1 |

  Scenario: [7] line 332
    Given an empty graph
    And having executed:
      """
      CREATE
        (alice:Person {name:'Alice', age: 38, eyes: 'brown'}),
        (bob:Person {name: 'Bob', age: 25, eyes: 'blue'}),
        (charlie:Person {name: 'Charlie', age: 53, eyes: 'green'}),
        (daniel:Person {name: 'Daniel', eyes: 'brown'}),
        (eskil:Person {name: 'Eskil', age: 41, eyes: 'blue'}),
        (alice)-[:KNOWS]->(bob),
        (alice)-[:KNOWS]->(charlie),
        (bob)-[:KNOWS]->(daniel),
        (charlie)-[:KNOWS]->(daniel),
        (bob)-[:MARRIED]->(eskil)
      """
    When executing query:
      """
      WITH "2024-08-05" AS date, "string" AS type
      RETURN CASE type
          WHEN "string" THEN datetime(date)
          WHEN "date" THEN datetime({year: date.year, month: date.month, day: date.day})
          ELSE datetime(date)
      END AS dateTime
      """
    Then an Error should be raised at any time: *

