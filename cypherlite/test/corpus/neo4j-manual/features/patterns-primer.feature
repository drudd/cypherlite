Feature: patterns_primer
  # Primer (patterns/primer.adoc)

  Scenario: [1] line 51
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH ()
      RETURN count(*) AS numNodes
      """
    Then the result should be, in any order:
      | numNodes |
      | 18 |

  Scenario: [2] line 70
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (:Stop)
      RETURN count(*) AS numStops
      """
    Then the result should be, in any order:
      | numStops |
      | 10 |

  Scenario: [3] line 89
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (s:Stop)-[:CALLS_AT]->(:Station {name: 'Denmark Hill'})
      RETURN s.arrives AS arrivalTime
      """
    Then the result should be, in any order:
      | arrivalTime |
      | '22:36:00Z' |
      | '22:43:00Z' |

  Scenario: [4] line 109
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (n:Station {name: 'Denmark Hill'})<-[:CALLS_AT]-
              (s:Stop WHERE s.departs = time('22:37'))-[:NEXT]->
              (:Stop)-[:CALLS_AT]->(d:Station)
      RETURN d.name AS nextCallingPoint
      """
    Then the result should be, in any order:
      | nextCallingPoint |
      | 'Clapham High Street' |

  Scenario: [5] line 137
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (:Station {name: 'Peckham Rye'})-[link:LINK]-+
              (:Station {name: 'Clapham Junction'})
      RETURN reduce(acc = 0.0, l IN link | round(acc + l.distance, 2)) AS   
               totalDistance
      """
    Then the result should be, in any order:
      | totalDistance |
      | 7.84 |
      | 5.36 |

  Scenario: [6] line 167
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (:Station {name: 'Peckham Rye'})
            (()-[link:LINK]-(s) WHERE link.distance <= 2)+
            (:Station {name: 'London Victoria'})
      UNWIND s AS station
      RETURN station.name AS callingPoint
      """
    Then the result should be, in any order:
      | callingPoint |
      | 'Denmark Hill' |
      | 'Clapham High Street' |
      | 'Wandsworth Road' |
      | 'Battersea Park' |
      | 'London Victoria' |

  Scenario: [7] line 194
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (:Station {name: 'Denmark Hill'})<-[:CALLS_AT]-(s1:Stop)-[:NEXT]->+
              (sN:Stop WHERE NOT EXISTS { (sN)-[:NEXT]->(:Stop) })-[:CALLS_AT]->
              (d:Station)
      RETURN s1.departs AS departure, sN.arrives AS arrival, 
             d.name AS finalDestination
      """
    Then the result should be, in any order:
      | departure | arrival | finalDestination |
      | '22:37:00Z' | '22:48:00Z' | 'Battersea Park' |
      | '22:44:00Z' | '22:55:00Z' | 'London Victoria' |

  Scenario: [8] line 218
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (:Station {name: 'Peckham Rye'})<-[:CALLS_AT]-(:Stop)
            (()-[:NEXT]->(s:Stop))+ 
            ()-[:CALLS_AT]->(:Station {name: 'Battersea Park'})
      UNWIND s AS stop
      MATCH (stop)-[:CALLS_AT]->(station:Station) 
      RETURN stop.arrives AS arrival, station.name AS callingPoint
      """
    Then the result should be, in any order:
      | arrival | callingPoint |
      | '22:36:00Z' | 'Denmark Hill' |
      | '22:41:00Z' | 'Clapham High Street' |
      | '22:43:00Z' | 'Wandsworth Road' |
      | '22:48:00Z' | 'Battersea Park' |

  Scenario: [9] line 246
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (n:Station)-[:LINK]-+(n)         
      RETURN DISTINCT n.name AS station
      """
    Then the result should be, in any order:
      | station |
      | 'Denmark Hill' |
      | 'Battersea Park' |
      | 'Wandsworth Road' |
      | 'Clapham High Street' |
      | 'Brixton' |
      | 'London Victoria' |

  Scenario: [10] line 272
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH (:Station {name: 'Denmark Hill'})<-[:CALLS_AT]-
              (s1:Stop)-[:NEXT]->+(s2:Stop)-[:CALLS_AT]->
              (c:Station)<-[:CALLS_AT]-(x:Stop),
             (:Station {name: 'Clapham Junction'})<-[:CALLS_AT]-
               (t1:Stop)-[:NEXT]->+(x)-[:NEXT]->+(:Stop)-[:CALLS_AT]->
               (:Station {name: 'London Victoria'})
      WHERE t1.departs = time('22:46')
            AND s2.arrives < x.departs 
      RETURN s1.departs AS departure, s2.arrives AS changeArrival,
             c.name AS changeAt
      """
    Then the result should be, in any order:
      | departure | changeArrival | changeAt |
      | '22:37:00Z' | '22:48:00Z' | 'Battersea Park' |

  Scenario: [11] line 304
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH p = SHORTEST 1
        (:Station {name: "Brixton"})
        (()-[:LINK]-(:Station))+
        (:Station {name: "Clapham Junction"})
      RETURN [station IN nodes(p) | station.name] AS route
      """
    Then the result should be, in any order:
      | route |
      | ['Brixton', 'London Victoria', 'Battersea Park', 'Clapham Junction'] |

  Scenario: [12] line 326
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH p = ALL SHORTEST 
        (:Station {name: "Denmark Hill"})
        (()-[:LINK]-(:Station))+
        (:Station {name: "Clapham Junction"})
      RETURN [station IN nodes(p) | station.name] AS route
      """
    Then the result should be, in any order:
      | route |
      | ['Denmark Hill', 'Clapham High Street', 'Wandsworth Road', 'Battersea Park', 'Clapham Junction'] |
      | ['Denmark Hill', 'Brixton', 'London Victoria', 'Battersea Park', 'Clapham Junction'] |

  Scenario: [13] line 350
    Given an empty graph
    And having executed:
      """
      CREATE (n1:Station {name: 'Denmark Hill'}),
      (n5:Station {name: 'Battersea Park'}), 
      (n6:Station {name: 'Wandsworth Road'}),
      (n15:Station {name: 'Clapham High Street'}),
      (n16:Station {name: 'Peckham Rye'}),
      (n17:Station {name: 'Brixton'}),
      (n14:Station {name: 'London Victoria'}),
      (n18:Station {name: 'Clapham Junction'}),
      (p10:Stop {departs: time('22:37'), arrives: time('22:36')}),
      (p0:Stop {departs: time('22:41'), arrives: time('22:41')}),
      (p2:Stop {departs: time('22:43'), arrives: time('22:43')}),
      (p17:Stop {arrives: time('22:50'), departs: time('22:50')}),
      (p18:Stop {arrives: time('22:46'), departs: time('22:46')}),
      (p19:Stop {departs: time('22:33'), arrives: time('22:31')}),
      (p21:Stop {arrives: time('22:55')}),
      (p20:Stop {departs: time('22:44'), arrives: time('22:43')}),
      (p22:Stop {arrives: time('22:55')}),
      (p23:Stop {arrives: time('22:48')}),
      (n15)-[:LINK {distance: 1.96}]->(n1)-[:LINK {distance: 0.86}]->(n16),
      (n15)-[:LINK {distance: 0.39}]->(n6)<-[:LINK {distance: 0.7}]-(n5)-[:LINK {distance: 1.24}]->(n14), (n5)-[:LINK {distance: 1.45}]->(n18),
      (n14)<-[:LINK {distance: 3.18}]-(n17)-[:LINK {distance: 1.11}]->(n1),
      (p2)-[:CALLS_AT]->(n6), (p17)-[:CALLS_AT]->(n5), (p19)-[:CALLS_AT]->(n16),
      (p22)-[:CALLS_AT]->(n14), (p18)-[:CALLS_AT]->(n18), (p0)-[:CALLS_AT]->(n15), (p23)-[:CALLS_AT]->(n5), (p20)-[:CALLS_AT]->(n1),
      (p21)-[:CALLS_AT]->(n14), (p10)-[:CALLS_AT]->(n1), (p19)-[:NEXT]->(p10)-[:NEXT]->(p0)-[:NEXT]->(p2)-[:NEXT]->(p23),
      (p22)<-[:NEXT]-(p17)<-[:NEXT]-(p18), (p21)<-[:NEXT]-(p20)
      """
    When executing query:
      """
      MATCH p = SHORTEST 2
        (:Station {name: "Denmark Hill"})
        (()-[:LINK]-(:Station))+
        (:Station {name: "Clapham High Street"})
      RETURN [station IN nodes(p) | station.name] AS route
      """
    Then the result should be, in any order:
      | route |
      | ['Denmark Hill', 'Clapham High Street'] |
      | ['Denmark Hill', 'Brixton', 'London Victoria', 'Battersea Park', 'Wandsworth Road', 'Clapham High Street'] |

