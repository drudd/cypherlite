Feature: patterns_variable_length_paths
  # Variable-length paths (patterns/variable-length-paths.adoc)

  Scenario: [1] line 84
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    When executing query:
      """
      MATCH (:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(d:Stop)
              -[:NEXT]->(:Stop)
              -[:NEXT]->(:Stop)
              -[:NEXT]->(a:Stop)-[:CALLS_AT]->
            (:Station { name: 'Clapham Junction' })
      RETURN d.departs AS departureTime, a.arrives AS arrivalTime
      UNION
      MATCH (:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(d:Stop)
              -[:NEXT]->(a:Stop)-[:CALLS_AT]->
            (:Station { name: 'Clapham Junction' })
      RETURN d.departs AS departureTime, a.arrives AS arrivalTime
      """
    Then the result should be, in any order:
      | departureTime | arrivalTime |
      | '17:07:00Z' | '17:19:00Z' |
      | '17:10:00Z' | '17:17:00Z' |

  Scenario: [2] line 176
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    When executing query:
      """
      MATCH (:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(d:Stop)
            ((:Stop)-[:NEXT]->(:Stop)){1,3}
            (a:Stop)-[:CALLS_AT]->(:Station { name: 'Clapham Junction' })
      RETURN d.departs AS departureTime, a.arrives AS arrivalTime
      """
    Then the result should be, in any order:
      | departureTime | arrivalTime |
      | '17:10Z' | '17:17Z' |
      | '17:07Z' | '17:19Z' |

  Scenario: [3] line 207
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    When executing query:
      """
      MATCH (d:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(n:Stop)
            ((:Stop)-[:NEXT]->(:Stop)){1,10}
            (m:Stop)-[:CALLS_AT]->(a:Station { name: 'Clapham Junction' })
      WHERE m.arrives < time('17:18')
      RETURN n.departs AS departureTime
      """
    Then the query should succeed

  Scenario: [4] line 219
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    When executing query:
      """
      MATCH (d:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(n:Stop)
            (()-[:NEXT]->()){1,10}
            (m:Stop)-[:CALLS_AT]->(a:Station { name: 'Clapham Junction' })
      WHERE m.arrives < time('17:18')
      RETURN n.departs AS departureTime
      """
    Then the query should succeed

  Scenario: [5] line 234
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    When executing query:
      """
      MATCH (d:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-
              (n:Stop)-[:NEXT]->{1,10}(m:Stop)-[:CALLS_AT]->
              (a:Station { name: 'Clapham Junction' })
      WHERE m.arrives < time('17:18')
      RETURN n.departs AS departureTime
      """
    Then the query should succeed

  Scenario: [6] line 343
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    When executing query:
      """
      MATCH (:Station {name: 'Denmark Hill'})<-[:CALLS_AT]-(origin)
            ((l)-[r:NEXT]->(m)){1,3}
            ()-[:CALLS_AT]->(:Station {name: 'Clapham Junction'})
      RETURN origin.departs + [stop in m | stop.departs] AS departureTimes,
             reduce(acc = 0.0, next in r | round(acc + next.distance, 2)) AS totalDistance
      """
    Then the result should be, in any order:
      | departureTimes | totalDistance |
      | ['17:10:00Z', '17:20:00Z'] | 1.4 |
      | ['17:07:00Z', '17:11:00Z', '17:13:00Z', '17:20:00Z'] | 1.4 |

  Scenario: [7] line 450
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (lbg:Station {name: "London Bridge"}),
          (bfr:Station {name: "London Blackfriars"}),
          (eph:Station {name: "Elephant & Castle"}),
          (dmk:Station {name: "Denmark Hill"}),
          (pmr:Station {name: "Peckham Rye"}),
          (qrp:Station {name: "Queens Rd Peckham"}),
          (sbm:Station {name: "South Bermondsey"}),
          (lgj:Station {name: "Loughborough Jn"}),
          (hnh:Station {name: "Herne Hill"}),
          (tuh:Station {name: "Tulse Hill"}),
          (ndl:Station {name: "North Dulwich"}),
          (edw:Station {name: "East Dulwich"}),
          (brx:Station {name: "Brixton"})
       SET lbg.location = point({longitude: -0.08609, latitude: 51.50502}),
          bfr.location = point({longitude: -0.10333, latitude: 51.51181}),
          eph.location = point({longitude: -0.09873, latitude: 51.49403}),
          dmk.location = point({longitude: -0.08936, latitude: 51.46820}),
          pmr.location = point({longitude: -0.06941, latitude: 51.47003}),
          qrp.location = point({longitude: -0.05731, latitude: 51.47357}),
          sbm.location = point({longitude: -0.05468, latitude: 51.48814}),
          lgj.location = point({longitude: -0.10218, latitude: 51.46630}),
          hnh.location = point({longitude: -0.10229, latitude: 51.45331}),
          tuh.location = point({longitude: -0.10508, latitude: 51.43986}),
          ndl.location = point({longitude: -0.08792, latitude: 51.45451}),
          edw.location = point({longitude: -0.08057, latitude: 51.46149}),
          brx.location = point({longitude: -0.11418, latitude: 51.46330})
      CREATE (lbg)<-[:LINK {distance: 1.13}]-(bfr),
          (bfr)<-[:LINK {distance: 1.21}]-(eph),
          (eph)-[:LINK {distance: 2.6}]->(dmk),
          (dmk)-[:LINK {distance: 0.86}]->(pmr),
          (pmr)-[:LINK {distance: 0.71}]->(qrp),
          (qrp)<-[:LINK {distance: 0.95}]-(sbm),
          (sbm)<-[:LINK {distance: 1.8}]-(lbg),
          (lgj)-[:LINK {distance: 0.88}]->(hnh),
          (hnh)-[:LINK {distance: 1.08}]->(tuh),
          (tuh)<-[:LINK {distance: 1.29}]-(ndl),
          (ndl)-[:LINK {distance: 0.53}]->(edw),
          (edw)-[:LINK {distance: 0.84}]->(pmr),
          (eph)-[:LINK {distance: 2.01}]->(lgj),
          (dmk)-[:LINK {distance: 1.11}]->(brx),
          (brx)-[:LINK {distance: 0.51}]->(hnh)
      """
    When executing query:
      """
      MATCH (bfr:Station {name: 'London Blackfriars'}),
            (ndl:Station {name: 'North Dulwich'})
      MATCH p = ALL SHORTEST (bfr)-[:LINK]-+(ndl)
      RETURN [n in nodes(p) | n.name] AS stops,
             length(p) as stopCount, 
             reduce(acc = 0, r in relationships(p) | round(acc + r.distance, 2)) AS distance
      """
    Then the result should be, in any order:
      | stops | stopCount | distance |
      | ['London Blackfriars', 'Elephant & Castle', 'Denmark Hill', 'Peckham Rye', 'East Dulwich', 'North Dulwich'] | 5 | 6.04 |
      | ['London Blackfriars', 'Elephant & Castle', 'Loughborough Jn', 'Herne Hill', 'Tulse Hill', 'North Dulwich'] | 5 | 6.47 |

  Scenario: [8] line 480
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (lbg:Station {name: "London Bridge"}),
          (bfr:Station {name: "London Blackfriars"}),
          (eph:Station {name: "Elephant & Castle"}),
          (dmk:Station {name: "Denmark Hill"}),
          (pmr:Station {name: "Peckham Rye"}),
          (qrp:Station {name: "Queens Rd Peckham"}),
          (sbm:Station {name: "South Bermondsey"}),
          (lgj:Station {name: "Loughborough Jn"}),
          (hnh:Station {name: "Herne Hill"}),
          (tuh:Station {name: "Tulse Hill"}),
          (ndl:Station {name: "North Dulwich"}),
          (edw:Station {name: "East Dulwich"}),
          (brx:Station {name: "Brixton"})
       SET lbg.location = point({longitude: -0.08609, latitude: 51.50502}),
          bfr.location = point({longitude: -0.10333, latitude: 51.51181}),
          eph.location = point({longitude: -0.09873, latitude: 51.49403}),
          dmk.location = point({longitude: -0.08936, latitude: 51.46820}),
          pmr.location = point({longitude: -0.06941, latitude: 51.47003}),
          qrp.location = point({longitude: -0.05731, latitude: 51.47357}),
          sbm.location = point({longitude: -0.05468, latitude: 51.48814}),
          lgj.location = point({longitude: -0.10218, latitude: 51.46630}),
          hnh.location = point({longitude: -0.10229, latitude: 51.45331}),
          tuh.location = point({longitude: -0.10508, latitude: 51.43986}),
          ndl.location = point({longitude: -0.08792, latitude: 51.45451}),
          edw.location = point({longitude: -0.08057, latitude: 51.46149}),
          brx.location = point({longitude: -0.11418, latitude: 51.46330})
      CREATE (lbg)<-[:LINK {distance: 1.13}]-(bfr),
          (bfr)<-[:LINK {distance: 1.21}]-(eph),
          (eph)-[:LINK {distance: 2.6}]->(dmk),
          (dmk)-[:LINK {distance: 0.86}]->(pmr),
          (pmr)-[:LINK {distance: 0.71}]->(qrp),
          (qrp)<-[:LINK {distance: 0.95}]-(sbm),
          (sbm)<-[:LINK {distance: 1.8}]-(lbg),
          (lgj)-[:LINK {distance: 0.88}]->(hnh),
          (hnh)-[:LINK {distance: 1.08}]->(tuh),
          (tuh)<-[:LINK {distance: 1.29}]-(ndl),
          (ndl)-[:LINK {distance: 0.53}]->(edw),
          (edw)-[:LINK {distance: 0.84}]->(pmr),
          (eph)-[:LINK {distance: 2.01}]->(lgj),
          (dmk)-[:LINK {distance: 1.11}]->(brx),
          (brx)-[:LINK {distance: 0.51}]->(hnh)
      """
    When executing query:
      """
      MATCH (bfr:Station {name: 'London Blackfriars'}),
            (ndl:Station {name: 'North Dulwich'})
      MATCH p = (bfr)-[:LINK]-+(ndl)
      RETURN reduce(acc = 0, r in relationships(p) | round(acc + r.distance, 2))
          AS distance
      ORDER BY distance LIMIT 1
      """
    Then the result should be, in order:
      | distance |
      | 5.96 |

  Scenario: [9] line 505
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (lbg:Station {name: "London Bridge"}),
          (bfr:Station {name: "London Blackfriars"}),
          (eph:Station {name: "Elephant & Castle"}),
          (dmk:Station {name: "Denmark Hill"}),
          (pmr:Station {name: "Peckham Rye"}),
          (qrp:Station {name: "Queens Rd Peckham"}),
          (sbm:Station {name: "South Bermondsey"}),
          (lgj:Station {name: "Loughborough Jn"}),
          (hnh:Station {name: "Herne Hill"}),
          (tuh:Station {name: "Tulse Hill"}),
          (ndl:Station {name: "North Dulwich"}),
          (edw:Station {name: "East Dulwich"}),
          (brx:Station {name: "Brixton"})
       SET lbg.location = point({longitude: -0.08609, latitude: 51.50502}),
          bfr.location = point({longitude: -0.10333, latitude: 51.51181}),
          eph.location = point({longitude: -0.09873, latitude: 51.49403}),
          dmk.location = point({longitude: -0.08936, latitude: 51.46820}),
          pmr.location = point({longitude: -0.06941, latitude: 51.47003}),
          qrp.location = point({longitude: -0.05731, latitude: 51.47357}),
          sbm.location = point({longitude: -0.05468, latitude: 51.48814}),
          lgj.location = point({longitude: -0.10218, latitude: 51.46630}),
          hnh.location = point({longitude: -0.10229, latitude: 51.45331}),
          tuh.location = point({longitude: -0.10508, latitude: 51.43986}),
          ndl.location = point({longitude: -0.08792, latitude: 51.45451}),
          edw.location = point({longitude: -0.08057, latitude: 51.46149}),
          brx.location = point({longitude: -0.11418, latitude: 51.46330})
      CREATE (lbg)<-[:LINK {distance: 1.13}]-(bfr),
          (bfr)<-[:LINK {distance: 1.21}]-(eph),
          (eph)-[:LINK {distance: 2.6}]->(dmk),
          (dmk)-[:LINK {distance: 0.86}]->(pmr),
          (pmr)-[:LINK {distance: 0.71}]->(qrp),
          (qrp)<-[:LINK {distance: 0.95}]-(sbm),
          (sbm)<-[:LINK {distance: 1.8}]-(lbg),
          (lgj)-[:LINK {distance: 0.88}]->(hnh),
          (hnh)-[:LINK {distance: 1.08}]->(tuh),
          (tuh)<-[:LINK {distance: 1.29}]-(ndl),
          (ndl)-[:LINK {distance: 0.53}]->(edw),
          (edw)-[:LINK {distance: 0.84}]->(pmr),
          (eph)-[:LINK {distance: 2.01}]->(lgj),
          (dmk)-[:LINK {distance: 1.11}]->(brx),
          (brx)-[:LINK {distance: 0.51}]->(hnh)
      """
    When executing query:
      """
      MATCH (bfr:Station {name: 'London Blackfriars'}),
            (ndl:Station {name: 'North Dulwich'})
      MATCH p = (bfr)-[:LINK]-+(ndl)
      RETURN count(*) AS numPaths
      """
    Then the result should be, in any order:
      | numPaths |
      | 7 |

  Scenario: [10] line 537
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (lbg:Station {name: "London Bridge"}),
          (bfr:Station {name: "London Blackfriars"}),
          (eph:Station {name: "Elephant & Castle"}),
          (dmk:Station {name: "Denmark Hill"}),
          (pmr:Station {name: "Peckham Rye"}),
          (qrp:Station {name: "Queens Rd Peckham"}),
          (sbm:Station {name: "South Bermondsey"}),
          (lgj:Station {name: "Loughborough Jn"}),
          (hnh:Station {name: "Herne Hill"}),
          (tuh:Station {name: "Tulse Hill"}),
          (ndl:Station {name: "North Dulwich"}),
          (edw:Station {name: "East Dulwich"}),
          (brx:Station {name: "Brixton"})
       SET lbg.location = point({longitude: -0.08609, latitude: 51.50502}),
          bfr.location = point({longitude: -0.10333, latitude: 51.51181}),
          eph.location = point({longitude: -0.09873, latitude: 51.49403}),
          dmk.location = point({longitude: -0.08936, latitude: 51.46820}),
          pmr.location = point({longitude: -0.06941, latitude: 51.47003}),
          qrp.location = point({longitude: -0.05731, latitude: 51.47357}),
          sbm.location = point({longitude: -0.05468, latitude: 51.48814}),
          lgj.location = point({longitude: -0.10218, latitude: 51.46630}),
          hnh.location = point({longitude: -0.10229, latitude: 51.45331}),
          tuh.location = point({longitude: -0.10508, latitude: 51.43986}),
          ndl.location = point({longitude: -0.08792, latitude: 51.45451}),
          edw.location = point({longitude: -0.08057, latitude: 51.46149}),
          brx.location = point({longitude: -0.11418, latitude: 51.46330})
      CREATE (lbg)<-[:LINK {distance: 1.13}]-(bfr),
          (bfr)<-[:LINK {distance: 1.21}]-(eph),
          (eph)-[:LINK {distance: 2.6}]->(dmk),
          (dmk)-[:LINK {distance: 0.86}]->(pmr),
          (pmr)-[:LINK {distance: 0.71}]->(qrp),
          (qrp)<-[:LINK {distance: 0.95}]-(sbm),
          (sbm)<-[:LINK {distance: 1.8}]-(lbg),
          (lgj)-[:LINK {distance: 0.88}]->(hnh),
          (hnh)-[:LINK {distance: 1.08}]->(tuh),
          (tuh)<-[:LINK {distance: 1.29}]-(ndl),
          (ndl)-[:LINK {distance: 0.53}]->(edw),
          (edw)-[:LINK {distance: 0.84}]->(pmr),
          (eph)-[:LINK {distance: 2.01}]->(lgj),
          (dmk)-[:LINK {distance: 1.11}]->(brx),
          (brx)-[:LINK {distance: 0.51}]->(hnh)
      """
    When executing query:
      """
      MATCH (bfr:Station {name: "London Blackfriars"}),
            (ndl:Station {name: "North Dulwich"})
      MATCH p = (bfr)
                ((a)-[:LINK]-(b:Station)
                  WHERE point.distance(a.location, ndl.location) >
                    point.distance(b.location, ndl.location))+ (ndl)
      RETURN reduce(acc = 0, r in relationships(p) | round(acc + r.distance, 2))
        AS distance
      """
    Then the result should be, in any order:
      | distance |
      | 5.96 |

  Scenario: [11] line 570
    Given an empty graph
    And having executed:
      """
      CREATE (pmr:Station {name: 'Peckham Rye'}),
        (dmk:Station {name: 'Denmark Hill'}),
        (clp:Station {name: 'Clapham High Street'}),
        (wwr:Station {name: 'Wandsworth Road'}),
        (clj:Station {name: 'Clapham Junction'}),
        (s1:Stop {arrives: time('17:19'), departs: time('17:20')}),
        (s2:Stop {arrives: time('17:12'), departs: time('17:13')}),
        (s3:Stop {arrives: time('17:10'), departs: time('17:11')}),
        (s4:Stop {arrives: time('17:06'), departs: time('17:07')}),
        (s5:Stop {arrives: time('16:58'), departs: time('17:01')}),
        (s6:Stop {arrives: time('17:17'), departs: time('17:20')}),
        (s7:Stop {arrives: time('17:08'), departs: time('17:10')}),
        (clj)<-[:CALLS_AT]-(s1), (wwr)<-[:CALLS_AT]-(s2),
        (clp)<-[:CALLS_AT]-(s3), (dmk)<-[:CALLS_AT]-(s4),
        (pmr)<-[:CALLS_AT]-(s5), (clj)<-[:CALLS_AT]-(s6),
        (dmk)<-[:CALLS_AT]-(s7),
        (s5)-[:NEXT {distance: 1.2}]->(s4),(s4)-[:NEXT {distance: 0.34}]->(s3),
        (s3)-[:NEXT {distance: 0.76}]->(s2), (s2)-[:NEXT {distance: 0.3}]->(s1),
        (s7)-[:NEXT {distance: 1.4}]->(s6)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (lbg:Station {name: "London Bridge"}),
          (bfr:Station {name: "London Blackfriars"}),
          (eph:Station {name: "Elephant & Castle"}),
          (dmk:Station {name: "Denmark Hill"}),
          (pmr:Station {name: "Peckham Rye"}),
          (qrp:Station {name: "Queens Rd Peckham"}),
          (sbm:Station {name: "South Bermondsey"}),
          (lgj:Station {name: "Loughborough Jn"}),
          (hnh:Station {name: "Herne Hill"}),
          (tuh:Station {name: "Tulse Hill"}),
          (ndl:Station {name: "North Dulwich"}),
          (edw:Station {name: "East Dulwich"}),
          (brx:Station {name: "Brixton"})
       SET lbg.location = point({longitude: -0.08609, latitude: 51.50502}),
          bfr.location = point({longitude: -0.10333, latitude: 51.51181}),
          eph.location = point({longitude: -0.09873, latitude: 51.49403}),
          dmk.location = point({longitude: -0.08936, latitude: 51.46820}),
          pmr.location = point({longitude: -0.06941, latitude: 51.47003}),
          qrp.location = point({longitude: -0.05731, latitude: 51.47357}),
          sbm.location = point({longitude: -0.05468, latitude: 51.48814}),
          lgj.location = point({longitude: -0.10218, latitude: 51.46630}),
          hnh.location = point({longitude: -0.10229, latitude: 51.45331}),
          tuh.location = point({longitude: -0.10508, latitude: 51.43986}),
          ndl.location = point({longitude: -0.08792, latitude: 51.45451}),
          edw.location = point({longitude: -0.08057, latitude: 51.46149}),
          brx.location = point({longitude: -0.11418, latitude: 51.46330})
      CREATE (lbg)<-[:LINK {distance: 1.13}]-(bfr),
          (bfr)<-[:LINK {distance: 1.21}]-(eph),
          (eph)-[:LINK {distance: 2.6}]->(dmk),
          (dmk)-[:LINK {distance: 0.86}]->(pmr),
          (pmr)-[:LINK {distance: 0.71}]->(qrp),
          (qrp)<-[:LINK {distance: 0.95}]-(sbm),
          (sbm)<-[:LINK {distance: 1.8}]-(lbg),
          (lgj)-[:LINK {distance: 0.88}]->(hnh),
          (hnh)-[:LINK {distance: 1.08}]->(tuh),
          (tuh)<-[:LINK {distance: 1.29}]-(ndl),
          (ndl)-[:LINK {distance: 0.53}]->(edw),
          (edw)-[:LINK {distance: 0.84}]->(pmr),
          (eph)-[:LINK {distance: 2.01}]->(lgj),
          (dmk)-[:LINK {distance: 1.11}]->(brx),
          (brx)-[:LINK {distance: 0.51}]->(hnh)
      """
    When executing query:
      """
      MATCH (bfr:Station {name: "London Blackfriars"}),
            (ndl:Station {name: "North Dulwich"})
      MATCH p = (bfr) ((a)-[l:LINK]-(b:Station))+ (ndl)
      WHERE allReduce(
        pathLength = 0,
        link IN l | pathLength + link.distance,
        pathLength < 6.05
      )
      RETURN reduce(acc = 0, r in relationships(p) | round(acc + r.distance, 2))
        AS distance
      ORDER BY distance LIMIT 1
      """
    Then the query should succeed

