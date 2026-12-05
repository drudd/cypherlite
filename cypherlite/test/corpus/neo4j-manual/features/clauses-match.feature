Feature: clauses_match
  # MATCH (clauses/match.adoc)

  Scenario: [1] line 50
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (n)
      RETURN n
      """
    Then the result should be, in any order:
      | n |
      | (:Person {name: 'Charlie Sheen'}) |
      | (:Person {name: 'Martin Sheen'}) |
      | (:Person {name: 'Michael Douglas'}) |
      | (:Person {name: 'Oliver Stone'}) |
      | (:Person {name: 'Rob Reiner'}) |
      | (:Movie {title: 'Wall Street'}) |
      | (:Movie {title: 'The American President'}) |

  Scenario: [2] line 77
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (movie:Movie)
      RETURN movie.title
      """
    Then the result should be, in any order:
      | movie.title |
      | 'Wall Street' |
      | 'The American President' |

  Scenario: [3] line 99
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (n:Movie|Person)
      RETURN n.name AS name, n.title AS title
      """
    Then the result should be, in any order:
      | name | title |
      | 'Charlie Sheen' | null |
      | 'Martin Sheen' | null |
      | 'Michael Douglas' | null |
      | 'Oliver Stone' | null |
      | 'Rob Reiner' | null |
      | null | 'Wall Street' |
      | null | 'The American President' |

  Scenario: [4] line 123
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (n:!Movie)
      RETURN labels(n) AS label, count(n) AS labelCount
      """
    Then the result should be, in any order:
      | label | labelCount |
      | ['Person', 'Actor'] | 3 |
      | ['Person', 'Director'] | 2 |

  Scenario: [5] line 164
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (:Person {name: 'Oliver Stone'})--(n)
      RETURN n AS connectedNodes
      """
    Then the result should be, in any order:
      | connectedNodes |
      | (:Movie {title: 'Wall Street'}) |

  Scenario: [6] line 184
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (:Person {name: 'Oliver Stone'})-->(movie:Movie)
      RETURN movie.title AS movieTitle
      """
    Then the result should be, in any order:
      | movieTitle |
      | 'Wall Street' |

  Scenario: [7] line 205
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (:Person {name: 'Oliver Stone'})-[r]->()
      RETURN type(r) AS relType
      """
    Then the result should be, in any order:
      | relType |
      | 'DIRECTED' |

  Scenario: [8] line 229
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (a)-[:ACTED_IN {role: 'Bud Fox'}]-(b)
      RETURN a, b
      """
    Then the result should be, in any order:
      | a | b |
      | (:Movie {title: 'Wall Street'}) | (:Person {name: 'Charlie Sheen'}) |
      | (:Person {name: 'Charlie Sheen'}) | (:Movie {title: 'Wall Street'}) |

  Scenario: [9] line 256
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (:Movie {title: 'Wall Street'})<-[:ACTED_IN]-(actor:Person)
      RETURN actor.name AS actor
      """
    Then the result should be, in any order:
      | actor |
      | 'Michael Douglas' |
      | 'Martin Sheen' |
      | 'Charlie Sheen' |

  Scenario: [10] line 280
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (:Movie {title: 'Wall Street'})<-[:ACTED_IN|DIRECTED]-(person:Person)
      RETURN person.name AS person
      """
    Then the result should be, in any order:
      | person |
      | 'Oliver Stone' |
      | 'Michael Douglas' |
      | 'Martin Sheen' |
      | 'Charlie Sheen' |

  Scenario: [11] line 309
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (:Person {name: 'Charlie Sheen'})-[:ACTED_IN]->(movie:Movie)<-[:DIRECTED]-(director:Person)
      RETURN movie.title AS movieTitle, director.name AS director
      """
    Then the result should be, in any order:
      | movieTitle | director |
      | 'Wall Street' | 'Oliver Stone' |

  Scenario: [12] line 331
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (charlie:Person)-[:ACTED_IN]->(movie:Movie)
      WHERE charlie.name = 'Charlie Sheen'
      RETURN movie.title AS movieTitle
      """
    Then the result should be, in any order:
      | movieTitle |
      | 'Wall Street' |

  Scenario: [13] line 347
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (martin:Person)-[:ACTED_IN]->(movie:Movie)
      WHERE martin.name = 'Martin Sheen' AND NOT EXISTS {
          MATCH (movie)<-[:DIRECTED]-(director:Person {name: 'Oliver Stone'})
      }
      RETURN movie.title AS movieTitle
      """
    Then the result should be, in any order:
      | movieTitle |
      | 'The American President' |

  Scenario: [14] line 384
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    And parameters are:
      | movieTitle | 'Wall Street' |
      | actorRole | 'Fox' |
    When executing query:
      """
      MATCH (:Movie {title: $movieTitle})<-[r:ACTED_IN]-(p:Person)
      WHERE r.role CONTAINS $actorRole
      RETURN p.name AS actor, r.role AS role
      """
    Then the result should be, in any order:
      | actor | role |
      | 'Charlie Sheen' | 'Bud Fox' |
      | 'Martin Sheen' | 'Carl Fox' |

  Scenario: [15] line 414
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH path = ()-[:ACTED_IN]->(movie:Movie)
      RETURN path
      """
    Then the result should be, in any order:
      | path |
      | <(:Person {name: 'Charlie Sheen'})-[:ACTED_IN {role: 'Bud Fox'}]->(:Movie {title: 'Wall Street'})> |
      | <(:Person {name: 'Martin Sheen'})-[:ACTED_IN {role: 'Carl Fox'}]->(:Movie {title: 'Wall Street'})> |
      | <(:Person {name: 'Martin Sheen'})-[:ACTED_IN {role: 'A.J. MacInerney'}]->(:Movie {title: 'The American President'})> |
      | <(:Person {name: 'Michael Douglas'})-[:ACTED_IN {role: 'Gordon Gekko'}]->(:Movie {title: 'Wall Street'})> |
      | <(:Person {name: 'Michael Douglas'})-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(:Movie {title: 'The American President'})> |

  Scenario: [16] line 435
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH path = (:Person)-[:ACTED_IN]->(movie:Movie)<-[:DIRECTED]-(:Person)
      WHERE movie.title = 'Wall Street'
      RETURN path
      """
    Then the result should be, in any order:
      | path |
      | <(:Person {name: 'Charlie Sheen'})-[:ACTED_IN {role: 'Bud Fox'}]->(:Movie {title: 'Wall Street'})<-[:DIRECTED]-(:Person {name: 'Oliver Stone'})> |
      | <(:Person {name: 'Martin Sheen'})-[:ACTED_IN {role: 'Carl Fox'}]->(:Movie {title: 'Wall Street'})<-[:DIRECTED]-(:Person {name: 'Oliver Stone'})> |
      | <(:Person {name: 'Michael Douglas'})-[:ACTED_IN {role: 'Gordon Gekko'}]->(:Movie {title: 'Wall Street'})<-[:DIRECTED]-(:Person {name: 'Oliver Stone'})> |

  Scenario: [17] line 461
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (:Person {name: 'Martin Sheen'})-[:ACTED_IN]->(movie:Movie) // <1>
      MATCH (director:Person)-[:DIRECTED]->(movie) // <2>
      RETURN director.name AS director, movie.title AS movieTitle
      """
    Then the result should be, in any order:
      | director | movieTitle |
      | 'Oliver Stone' | 'Wall Street' |
      | 'Rob Reiner' | 'The American President' |

  Scenario: [18] line 486
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (actors:Person)-[:ACTED_IN]->(movies:Movie) // <1>
      WITH actors, count(movies) AS movieCount // <2>
      ORDER BY movieCount DESC
      LIMIT 1 // <3>
      MATCH (actors)-[:ACTED_IN]->(movies) // <4>
      RETURN actors.name AS actor, movieCount, collect(movies.title) AS movies
      """
    Then the result should be, in any order:
      | actor | movieCount | movies |
      | 'Martin Sheen' | 2 | ['Wall Street', 'The American President'] |

  Scenario: [19] line 547
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      WITH ["Person", "Director"] AS labels
      MATCH (directors:$(labels))
      RETURN directors
      """
    Then the result should be, in any order:
      | directors |
      | (:Person:Director {name: 'Oliver Stone'}) |
      | (:Person:Director {name: 'Rob Reiner'}) |

  Scenario: [20] line 566
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    When executing query:
      """
      MATCH (n:$any(["Movie", "Actor"]))
      RETURN n AS nodes
      """
    Then the result should be, in any order:
      | nodes |
      | (:Person:Actor {name: 'Charlie Sheen'}) |
      | (:Person:Actor {name: 'Martin Sheen'}) |
      | (:Person:Actor {name: 'Michael Douglas'}) |
      | (:Movie {title: 'Wall Street'}) |
      | (:Movie {title: 'The American President'}) |

  Scenario: [21] line 597
    Given an empty graph
    And having executed:
      """
      CREATE (charlie:Person:Actor {name: 'Charlie Sheen'}),
             (martin:Person:Actor {name: 'Martin Sheen'}),
             (michael:Person:Actor {name: 'Michael Douglas'}),
             (oliver:Person:Director {name: 'Oliver Stone'}),
             (rob:Person:Director {name: 'Rob Reiner'}),
             (wallStreet:Movie {title: 'Wall Street'}),
             (charlie)-[:ACTED_IN {role: 'Bud Fox'}]->(wallStreet),
             (martin)-[:ACTED_IN {role: 'Carl Fox'}]->(wallStreet),
             (michael)-[:ACTED_IN {role: 'Gordon Gekko'}]->(wallStreet),
             (oliver)-[:DIRECTED]->(wallStreet),
             (thePresident:Movie {title: 'The American President'}),
             (martin)-[:ACTED_IN {role: 'A.J. MacInerney'}]->(thePresident),
             (michael)-[:ACTED_IN {role: 'President Andrew Shepherd'}]->(thePresident),
             (rob)-[:DIRECTED]->(thePresident)
      """
    And parameters are:
      | label | 'Movie' |
    When executing query:
      """
      MATCH (movie:$($label))
      RETURN movie.title AS movieTitle
      """
    Then the result should be, in any order:
      | movieTitle |
      | 'Wall Street' |
      | 'The American President' |

