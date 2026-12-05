Feature: clauses_merge
  # MERGE (clauses/merge.adoc)

  Scenario: [1] line 55
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (michael:Person {name: 'Michael Douglas'})
      RETURN michael.name AS name, 
             michael.bornIn AS bornIn
      """
    Then the result should be, in any order:
      | name | bornIn |
      | 'Michael Douglas' | 'New Jersey' |

  Scenario: [2] line 78
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MATCH (charlie:Person {name: 'Charlie Sheen'}),
            (wallStreet:Movie {title: 'Wall Street'})
      MERGE (charlie)-[r:ACTED_IN]->(wallStreet)
      RETURN charlie.name AS name,
             type(r) AS newRel, 
             wallStreet.title AS title
      """
    Then the result should be, in any order:
      | name | newRel | title |
      | 'Charlie Sheen' | 'ACTED_IN' | 'Wall Street' |

  Scenario: [3] line 113
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (martin:Person {name: 'Martin Sheen'})-[r:FATHER_OF {since: null}]->(charlie:Person {name: 'Charlie Sheen'})
      RETURN type(r)
      """
    Then an Error should be raised at any time: *

  Scenario: [4] line 136
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (robert:Critic:Viewer {name: 'Robert Smith', occupation: 'Journalist'})
      RETURN labels(robert) AS labels,
             properties(robert) AS properties
      """
    Then the result should be, in any order:
      | labels | properties |
      | ['Critic', 'Viewer'] | {name: 'Robert Smith', occupation: 'Journalist'} |

  Scenario: [5] line 164
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (:Person {name: 'Charlie Sheen', bornIn: "New York", chauffeurName: 'Michael Black'})
      MATCH (charlies:Person)
      WHERE charlies.name = 'Charlie Sheen'
      RETURN charlies.name AS name,
             charlies.chauffeurName AS chauffeur
      """
    Then the result should be, in any order:
      | name | chauffeur |
      | 'Charlie Sheen' | 'John Brown' |
      | 'Charlie Sheen' | 'Michael Black' |

  Scenario: [6] line 191
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MATCH (person:Person)
      MERGE (location:Location {name: person.bornIn})
      RETURN person.name AS name,
             person.bornIn AS bornIn,
             location.name AS locationNode
      ORDER BY name
      """
    Then the result should be, in order:
      | name | bornIn | locationNode |
      | 'Charlie Sheen' | 'New York' | 'New York' |
      | 'Charlie Sheen' | 'New York' | 'New York' |
      | 'Martin Sheen' | 'Ohio' | 'Ohio' |
      | 'Michael Douglas' | 'New Jersey' | 'New Jersey' |
      | 'Oliver Stone' | 'New York' | 'New York' |
      | 'Rob Reiner' | 'New York' | 'New York' |

  Scenario: [7] line 242
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MATCH (person:Person)
      MERGE (location:Location {name: person.bornIn})
      MERGE (person)-[r:BORN_IN]->(location)
      RETURN startNode(r).name AS name,
             type(r) AS newRel,
             endNode(r).name AS location
      ORDER BY name
      """
    Then the result should be, in order:
      | name | newRel | location |
      | 'Charlie Sheen' | 'BORN_IN' | 'New York' |
      | 'Charlie Sheen' | 'BORN_IN' | 'New York' |
      | 'Martin Sheen' | 'BORN_IN' | 'Ohio' |
      | 'Michael Douglas' | 'BORN_IN' | 'New Jersey' |
      | 'Oliver Stone' | 'BORN_IN' | 'New York' |
      | 'Rob Reiner' | 'BORN_IN' | 'New York' |

  Scenario: [8] line 293
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MATCH (person:Person)
      MERGE (person)-[r:HAS_CHAUFFEUR]->(chauffeur:Chauffeur {name: person.chauffeurName})
      REMOVE person.chauffeurName
      RETURN startNode(r) AS startNode,
             type(r) AS newRel,
             endNode(r).name AS newChauffeurNode
      ORDER BY newChauffeurNode
      """
    Then the result should be, in order:
      | startNode | newRel | newChauffeurNode |
      | (:Person {name: 'Oliver Stone', bornIn: 'New York'}) | 'HAS_CHAUFFEUR' | 'Bill White' |
      | (:Person {name: 'Martin Sheen', bornIn: 'Ohio'}) | 'HAS_CHAUFFEUR' | 'Bob Brown' |
      | (:Person {name: 'Charlie Sheen', bornIn: 'New York'}) | 'HAS_CHAUFFEUR' | 'John Brown' |
      | (:Person {name: 'Michael Douglas', bornIn: 'New Jersey'}) | 'HAS_CHAUFFEUR' | 'John Brown' |
      | (:Person {name: 'Rob Reiner', bornIn: 'New York'}) | 'HAS_CHAUFFEUR' | 'Ted Green' |
      | (:Person {name: 'Charlie Sheen', bornIn: 'New York'}) | 'HAS_CHAUFFEUR' | 'Michael Black' |

  Scenario: [9] line 350
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MATCH (charlie:Person {name: 'Oliver Stone'}),
            (oliver:Person {name: 'Michael Douglas'})
      MERGE (charlie)-[r:KNOWS]-(oliver)
      RETURN startNode(r).name AS from,
             type(r) AS relationship,
             endNode(r).name AS to
      """
    Then the result should be, in any order:
      | from | relationship | to |
      | 'Oliver Stone' | 'KNOWS' | 'Michael Douglas' |

  Scenario: [10] line 384
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (keanu:Person {name: 'Keanu Reeves', bornIn: 'Beirut', chauffeurName: 'Eric Brown'})
      ON CREATE
        SET keanu.created = timestamp()
      RETURN keanu.name AS name, 
             keanu.created AS creationTimestamp
      """
    Then the query should succeed

  Scenario: [11] line 408
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (person:Person)
      ON MATCH
        SET person.updatedAt = date()
      RETURN person.name AS name,
             person.updatedAt AS updatedAt
      ORDER BY name
      """
    Then the query should succeed

  Scenario: [12] line 448
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (keanu:Person {name: 'Keanu Reeves'})
      ON CREATE
        SET keanu.created = timestamp()
      ON MATCH
        SET keanu.lastSeen = timestamp()
      RETURN keanu.name AS name,
             keanu.created AS createdAt,
             keanu.lastSeen AS lastSeen
      """
    Then the query should succeed

  Scenario: [13] line 496
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    And parameters are:
      | param | {name: 'Keanu Reeves', bornIn: 'Beirut', chauffeurName: 'Eric Brown'} |
    When executing query:
      """
      MERGE (person:Person {name: $param.name, bornIn: $param.bornIn, chauffeurName: $param.chauffeurName})
      RETURN person.name AS name,
             person.bornIn AS bornIn,
            person.chauffeurName AS chauffeur
      """
    Then the result should be, in any order:
      | name | bornIn | chauffeur |
      | 'Keanu Reeves' | 'Beirut' | 'Eric Brown' |

  Scenario: [14] line 551
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    And parameters are:
      | nodeLabels | ['Person', 'Director'] |
      | relType | 'DIRECTED' |
      | movies | ['Ladybird', 'Little Women', 'Barbie'] |
    When executing query:
      """
      MERGE (greta:$($nodeLabels) {name: 'Greta Gerwig'})
      WITH greta
      UNWIND $movies AS movieTitle
      MERGE (greta)-[rel:$($relType)]->(m:Movie {title: movieTitle})
      RETURN greta.name AS name, labels(greta) AS labels, type(rel) AS relType, collect(m.title) AS movies
      """
    Then the query should succeed

  Scenario: [15] line 626
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (n:Product {id: 12, category: 'Electronics', type: 'Laptop'})
      """
    Then the query should succeed

  Scenario: [16] line 634
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (n:Product {id: 12, category: 'Computing', type: 'Laptop'})
      """
    Then an Error should be raised at any time: *

  Scenario: [17] line 651
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (n:Product {category: 'Computing', type: 'Laptop'})
      """
    Then an Error should be raised at any time: *

  Scenario: [18] line 674
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (n:Product {id: 13, category: 'Electronics', type: 'Laptop'})
      """
    Then the query should succeed

  Scenario: [19] line 680
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (n:Product {id: "13", category: 'Electronics', type: 'Laptop'})
      """
    Then an Error should be raised at any time: *

  Scenario: [20] line 702
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MERGE (n:Product {id: toInteger("14"), category: 'Electronics', type: 'Laptop'})
      """
    Then the query should succeed

  Scenario: [21] line 711
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person {name: 'Charlie Sheen', bornIn: 'New York', chauffeurName: 'John Brown'}),
             (martin:Person {name: 'Martin Sheen', bornIn: 'Ohio', chauffeurName: 'Bob Brown'}),
             (michael:Person {name: 'Michael Douglas', bornIn: 'New Jersey', chauffeurName: 'John Brown'}),
             (oliver:Person {name: 'Oliver Stone', bornIn: 'New York', chauffeurName: 'Bill White'}),
             (rob:Person {name: 'Rob Reiner', bornIn: 'New York', chauffeurName: 'Ted Green'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (theAmericanPresident:Movie {title: 'The American President'}),
             (charlie)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(wallStreet),
             (michael)-[:ACTED_IN]->(wallStreet),
             (martin)-[:ACTED_IN]->(theAmericanPresident),
             (michael)-[:ACTED_IN]->(theAmericanPresident),
             (oliver)-[:DIRECTED]->(wallStreet),
             (rob)-[:DIRECTED]->(theAmericanPresident)
      """
    When executing query:
      """
      MATCH (keanu:Person { name: 'Keanu Reeves' })
      MATCH (charlie:Person { name: 'Charlie Sheen' })
      MERGE (keanu)-[:KNOWS]->(charlie)
      """
    Then the query should succeed

