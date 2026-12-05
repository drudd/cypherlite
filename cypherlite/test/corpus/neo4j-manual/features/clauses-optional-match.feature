Feature: clauses_optional_match
  # OPTIONAL MATCH (clauses/optional-match.adoc)

  Scenario: [1] line 60
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (a:Person {name: 'Martin Sheen'})
      MATCH (a)-[r:DIRECTED]->()
      RETURN a.name, r
      """
    Then the query should succeed

  Scenario: [2] line 79
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Martin Sheen'})
      OPTIONAL MATCH (p)-[r:DIRECTED]->()
      RETURN p.name, r
      """
    Then the result should be, in any order:
      | p.name | r |
      | 'Martin Sheen' | null |

  Scenario: [3] line 106
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (a:Movie {title: 'Wall Street'})
      OPTIONAL MATCH (a)-->(x)
      RETURN x
      """
    Then the result should be, in any order:
      | x |
      | null |

  Scenario: [4] line 125
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (a:Person {name: 'Charlie Sheen'})
      OPTIONAL MATCH (a)-->(x)
      RETURN x
      """
    Then the result should be, in any order:
      | x |
      | {title: 'Wall Street'} |

  Scenario: [5] line 147
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (a:Movie {title: 'Wall Street'})
      OPTIONAL MATCH (a)-->(x)
      RETURN x, x.name
      """
    Then the result should be, in any order:
      | x | x.name |
      | null | null |

  Scenario: [6] line 167
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (a:Person {name: 'Martin Sheen'})
      OPTIONAL MATCH (a)-->(x)
      RETURN x, x.name
      """
    Then the result should be, in any order:
      | x | x.name |
      | {title: 'Wall Street'} | null |
      | {name: 'Charlie Sheen'} | 'Charlie Sheen' |
      | {title: 'The American President'} | null |

  Scenario: [7] line 190
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (a:Movie {title: 'Wall Street'})
      OPTIONAL MATCH (a)-[r:ACTED_IN]->()
      RETURN a.title, r
      """
    Then the result should be, in any order:
      | a.title | r |
      | 'Wall Street' | null |

  Scenario: [8] line 209
    Given an empty graph
    And having executed:
      """
      CREATE
        (charlie:Person {name: 'Charlie Sheen'}),
        (martin:Person {name: 'Martin Sheen'}),
        (michael:Person {name: 'Michael Douglas'}),
        (oliver:Person {name: 'Oliver Stone'}),
        (rob:Person {name: 'Rob Reiner'}),
        (wallStreet:Movie {title: 'Wall Street'}),
        (charlie)-[:ACTED_IN]->(wallStreet),
        (martin)-[:ACTED_IN]->(wallStreet),
        (michael)-[:ACTED_IN]->(wallStreet),
        (oliver)-[:DIRECTED]->(wallStreet),
        (thePresident:Movie {title: 'The American President'}),
        (martin)-[:ACTED_IN]->(thePresident),
        (michael)-[:ACTED_IN]->(thePresident),
        (rob)-[:DIRECTED]->(thePresident),
        (martin)-[:FATHER_OF]->(charlie)
      """
    When executing query:
      """
      MATCH (a:Movie {title: 'Wall Street'})
      OPTIONAL MATCH (x)-[r:ACTED_IN]->(a)
      RETURN a.title, x.name, type(r)
      """
    Then the result should be, in any order:
      | a.title | x.name | type(r) |
      | 'Wall Street' | 'Michael Douglas' | 'ACTED_IN' |
      | 'Wall Street' | 'Martin Sheen' | 'ACTED_IN' |
      | 'Wall Street' | 'Charlie Sheen' | 'ACTED_IN' |

