Feature: patterns_fixed_length_paths
  # Fixed-length paths (patterns/fixed-length-paths.adoc)

  Scenario: [1] line 62
    Given an empty graph
    When executing query:
      """
      MATCH (n:Station WHERE n.name STARTS WITH 'Preston')
      RETURN n
      """
    Then the query should succeed

  Scenario: [2] line 213
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (vic:Station {name: 'London Victoria'}),
        (clp:Station {name: 'Clapham High Street'}),
        (eph:Station {name: 'Elephant & Castle'}),
        (vic)<-[:CALLS_AT]-(s1:Stop {departs: time('11:55')}),
        (dmk)<-[:CALLS_AT]-(s2:Stop {departs: time('11:44')})-[:NEXT]->(s1),
        (pmr)<-[:CALLS_AT]-(s3:Stop {departs: time('11:40')})-[:NEXT]->(s2),
        (clp)<-[:CALLS_AT]-(s4:Stop {departs: time('11:41')}),
        (dmk)<-[:CALLS_AT]-(s5:Stop {departs: time('11:37')})-[:NEXT]->(s4),
        (pmr)<-[:CALLS_AT]-(s6:Stop {departs: time('11:33')})-[:NEXT]->(s5),
        (eph)<-[:CALLS_AT]-(s7:Stop {departs: time('11:54')}),
        (dmk)<-[:CALLS_AT]-(s8:Stop {departs: time('11:47')})-[:NEXT]->(s7),
        (pmr)<-[:CALLS_AT]-(s9:Stop {departs: time('11:44')})-[:NEXT]->(s8)
      """
    When executing query:
      """
      MATCH (s:Stop)-[:CALLS_AT]->(:Station {name: 'Denmark Hill'})
      RETURN s.departs AS departureTime
      """
    Then the result should be, in any order:
      | departureTime |
      | '11:44:00Z' |
      | '11:47:00Z' |
      | '11:37:00Z' |

