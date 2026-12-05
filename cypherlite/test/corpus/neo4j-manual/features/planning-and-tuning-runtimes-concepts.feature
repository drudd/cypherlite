Feature: planning_and_tuning_runtimes_concepts
  # Runtime concepts (planning-and-tuning/runtimes/concepts.adoc)

  Scenario: [1] line 59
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
      EXPLAIN
      CYPHER runtime = slotted
      MATCH (:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(d:Stop) 
            ((:Stop)-[:NEXT]->(:Stop))+
            (a:Stop)-[:CALLS_AT]->(:Station { name: 'Clapham Junction' })
      RETURN count(*)
      """
    Then the query should succeed

  Scenario: [2] line 148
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
      EXPLAIN
      MATCH (:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(d:Stop) 
            ((:Stop)-[:NEXT]->(:Stop))+
            (a:Stop)-[:CALLS_AT]->(:Station { name: 'Clapham Junction' })
      RETURN count(*)
      """
    Then the query should succeed

  Scenario: [3] line 249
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
      EXPLAIN
      CYPHER runtime = parallel
      MATCH (:Station { name: 'Denmark Hill' })<-[:CALLS_AT]-(d:Stop) 
            ((:Stop)-[:NEXT]->(:Stop))+
            (a:Stop)-[:CALLS_AT]->(:Station { name: 'Clapham Junction' })
      RETURN count(*)
      """
    Then the query should succeed

