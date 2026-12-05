Feature: patterns_shortest_paths
  # Shortest paths (patterns/shortest-paths.adoc)

  Scenario: [1] line 73
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = SHORTEST 1 (wos:Station)-[:LINK]-+(bmv:Station)
      WHERE wos.name = "Worcester Shrub Hill" AND bmv.name = "Bromsgrove"
      RETURN length(p) AS result
      """
    Then the result should be, in any order:
      | result |
      | 2 |

  Scenario: [2] line 109
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = SHORTEST 2 (wos:Station)-[:LINK]-+(bmv:Station)
      WHERE wos.name = "Worcester Shrub Hill" AND bmv.name = "Bromsgrove"
      RETURN [n in nodes(p) | n.name] AS stops
      """
    Then the result should be, in any order:
      | stops |
      | ['Worcester Shrub Hill', 'Droitwich Spa', 'Bromsgrove'] |
      | ['Worcester Shrub Hill', 'Worcestershire Parkway', 'Bromsgrove'] |

  Scenario: [3] line 136
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = SHORTEST 5 (wos:Station)-[:LINK]-+(bmv:Station)
      WHERE wos.name = "Worcester Shrub Hill" AND bmv.name = "Bromsgrove"
      RETURN [n in nodes(p) | n.name] AS stops
      """
    Then the result should be, in any order:
      | stops |
      | ['Worcester Shrub Hill', 'Droitwich Spa', 'Bromsgrove'] |
      | ['Worcester Shrub Hill', 'Worcestershire Parkway', 'Bromsgrove'] |
      | ['Worcester Shrub Hill', 'Worcester Foregate Street', 'Droitwich Spa', 'Bromsgrove'] |
      | ['Worcester Shrub Hill', 'Ashchurch', 'Worcestershire Parkway', 'Bromsgrove'] |
      | ['Worcester Shrub Hill', 'Ashchurch', 'Cheltenham Spa', 'Bromsgrove'] |

  Scenario: [4] line 167
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = ALL SHORTEST (wos:Station)-[:LINK]-+(bmv:Station)
      WHERE wos.name = "Worcester Shrub Hill" AND bmv.name = "Bromsgrove"
      RETURN [n in nodes(p) | n.name] AS stops
      """
    Then the result should be, in any order:
      | stops |
      | ['Worcester Shrub Hill', 'Droitwich Spa', 'Bromsgrove'] |
      | ['Worcester Shrub Hill', 'Worcestershire Parkway', 'Bromsgrove'] |

  Scenario: [5] line 196
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = SHORTEST 2 GROUPS (wos:Station)-[:LINK]-+(bmv:Station)
      WHERE wos.name = "Worcester Shrub Hill" AND bmv.name = "Bromsgrove"
      RETURN [n in nodes(p) | n.name] AS stops, length(p) AS pathLength
      """
    Then the result should be, in any order:
      | stops | pathLength |
      | ['Worcester Shrub Hill', 'Droitwich Spa', 'Bromsgrove'] | 2 |
      | ['Worcester Shrub Hill', 'Worcestershire Parkway', 'Bromsgrove'] | 2 |
      | ['Worcester Shrub Hill', 'Worcester Foregate Street', 'Droitwich Spa', 'Bromsgrove'] | 3 |
      | ['Worcester Shrub Hill', 'Ashchurch', 'Worcestershire Parkway', 'Bromsgrove'] | 3 |
      | ['Worcester Shrub Hill', 'Ashchurch', 'Cheltenham Spa', 'Bromsgrove'] | 3 |

  Scenario: [6] line 222
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = SHORTEST 8 GROUPS (wos:Station)-[:LINK]-+(bmv:Station)
      WHERE wos.name = "Worcester Shrub Hill" AND bmv.name = "Bromsgrove"
      RETURN length(p) AS pathLength, count(*) AS numPaths
      """
    Then the result should be, in any order:
      | pathLength | numPaths |
      | 2 | 2 |
      | 3 | 3 |
      | 4 | 1 |
      | 5 | 4 |
      | 6 | 8 |
      | 7 | 10 |
      | 8 | 6 |

  Scenario: [7] line 254
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH path = ANY
        (:Station {name: 'Pershore'})-[l:LINK WHERE l.distance < 10]-+(b:Station {name: 'Bromsgrove'})
      RETURN [r IN relationships(path) | r.distance] AS distances
      """
    Then the result should be, in any order:
      | distances |
      | [4.16, 3.71, 5.76, 6.16] |

  Scenario: [8] line 297
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      UNWIND ["Droitwich Spa", "Hartlebury"] AS a
      UNWIND ["Ashchurch", "Cheltenham Spa"] AS b
      MATCH SHORTEST 2 GROUPS (o:Station {name: a})-[l]-+(d:Station {name: b})
      RETURN o.name AS start, d.name AS end,
          size(l) AS pathLength, count(*) AS numPaths
      ORDER BY start, end, pathLength
      """
    Then the result should be, in order:
      | start | end | pathLength | numPaths |
      | 'Droitwich Spa' | 'Ashchurch' | 2 | 1 |
      | 'Droitwich Spa' | 'Ashchurch' | 3 | 4 |
      | 'Droitwich Spa' | 'Cheltenham Spa' | 2 | 1 |
      | 'Droitwich Spa' | 'Cheltenham Spa' | 3 | 1 |
      | 'Hartlebury' | 'Ashchurch' | 3 | 1 |
      | 'Hartlebury' | 'Ashchurch' | 4 | 4 |
      | 'Hartlebury' | 'Cheltenham Spa' | 3 | 1 |
      | 'Hartlebury' | 'Cheltenham Spa' | 4 | 1 |

  Scenario: [9] line 335
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH SHORTEST 1
        (:Station {name: 'Hartlebury'}) 
        (()--(n))+ 
        (:Station {name: 'Cheltenham Spa'})
      RETURN [stop in n[..-1] | stop.name] AS stops
      """
    Then the result should be, in any order:
      | stops |
      | ['Droitwich Spa', 'Bromsgrove'] |

  Scenario: [10] line 359
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH SHORTEST 1 
        (:Station {name: 'Hartlebury'}) 
        (()--(n:Station))+ 
        (:Station {name: 'Cheltenham Spa'})
      WHERE none(stop IN n[..-1] WHERE stop.name = 'Bromsgrove')
      RETURN [stop in n[..-1] | stop.name] AS stops
      """
    Then the result should be empty

  Scenario: [11] line 381
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH SHORTEST 1
        (:Station {name: 'Hartlebury'}) 
        (()--(n:Station WHERE n.name <> 'Bromsgrove'))+
        (:Station {name: 'Cheltenham Spa'})
      RETURN [stop in n[..-1] | stop.name] AS stops
      """
    Then the result should be, in any order:
      | stops |
      | ['Droitwich Spa', 'Worcester Shrub Hill', 'Ashchurch'] |

  Scenario: [12] line 405
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH SHORTEST 1
        ( (:Station {name: 'Hartlebury'}) 
          (()--(n:Station))+ 
          (:Station {name: 'Cheltenham Spa'})
           WHERE none(stop IN n[..-1] WHERE stop.name = 'Bromsgrove') )
      RETURN [stop in n[..-1] | stop.name] AS stops
      """
    Then the result should be, in any order:
      | stops |
      | ['Droitwich Spa', 'Worcester Shrub Hill', 'Ashchurch'] |

  Scenario: [13] line 435
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = SHORTEST 1 (:Station {name: 'Hartlebury'})--+(b:Station)
      RETURN b.name AS destination, length(p) AS pathLength
      ORDER BY pathLength, destination
      """
    Then the result should be, in order:
      | destination | pathLength |
      | 'Droitwich Spa' | 1 |
      | 'Bromsgrove' | 2 |
      | 'Worcester Foregate Street' | 2 |
      | 'Worcester Shrub Hill' | 2 |
      | 'Ashchurch' | 3 |
      | 'Cheltenham Spa' | 3 |
      | 'Worcestershire Parkway' | 3 |
      | 'Pershore' | 4 |

  Scenario: [14] line 464
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH p = SHORTEST 1 (:Station {name: 'Hartlebury'})--+(b:Station)
      WHERE length(p) % 2 = 0
      RETURN b.name AS destination, length(p) AS pathLength
      ORDER BY pathLength, destination
      """
    Then the result should be, in order:
      | destination | pathLength |
      | 'Bromsgrove' | 2 |
      | 'Worcester Foregate Street' | 2 |
      | 'Worcester Shrub Hill' | 2 |
      | 'Pershore' | 4 |

  Scenario: [15] line 488
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    When executing query:
      """
      MATCH SHORTEST 1
        (p = (:Station {name: 'Hartlebury'})--+(b:Station) 
          WHERE length(p) % 2 = 0 )
      RETURN b.name AS destination, length(p) AS pathLength
      ORDER BY pathLength, destination
      """
    Then the result should be, in order:
      | destination | pathLength |
      | 'Bromsgrove' | 2 |
      | 'Worcester Foregate Street' | 2 |
      | 'Worcester Shrub Hill' | 2 |
      | 'Ashchurch' | 4 |
      | 'Cheltenham Spa' | 4 |
      | 'Droitwich Spa' | 4 |
      | 'Pershore' | 4 |
      | 'Worcestershire Parkway' | 4 |

  Scenario: [16] line 572
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      PROFILE
      MATCH p = ANY SHORTEST
        (source:N {trail: ["C", "C", "A", "C", "A", "B", "B", "B", "A"]})--{2,}
        (target:N {trail: ["A", "B", "C", "A", "B", "C", "A", "B", "C"]})
      RETURN length(p) AS pathLength
      """
    Then the query should succeed

  Scenario: [17] line 624
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      PROFILE
      MATCH (start:N {trail: ["C", "C", "A", "C", "A", "B", "B", "B", "A"]}),
            (end:N {trail: ["A", "B", "C", "A", "B", "C", "A", "B", "C"]})
      CALL (start, end) {
         MATCH p = ANY SHORTEST (start)--{2,}(end)
         RETURN p
      }
      RETURN length(p) AS pathLength
      """
    Then the query should succeed

  Scenario: [18] line 690
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      PROFILE
      MATCH p = ANY SHORTEST
        (source:N {trail: ["C", "C", "A", "C", "A", "B", "B", "B", "A"]})--{2,}
        (target:N {trail: ["A", "B", "C", "A", "B", "C", "A", "B", "C"]})
      RETURN length(p) AS pathLength
      """
    Then the query should succeed

  Scenario: [19] line 736
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      PROFILE
      MATCH p = ANY SHORTEST 
        (start:N {trail: ["C", "C", "A", "C", "A", "B", "B", "B", "A"]})--{2,}
        (end:N {level: 9})
      RETURN count(*) AS pathCount
      """
    Then the query should succeed

  Scenario: [20] line 784
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      PROFILE
      MATCH (start:N {trail: ["C", "C", "A", "C", "A", "B", "B", "B", "A"]}),
            (end:N {level: 9})
      CALL (start, end) {
         MATCH p = ANY SHORTEST (start)--{2,}(end)
         RETURN p
      }
      RETURN count(*) AS pathCount
      """
    Then the query should succeed

  Scenario: [21] line 878
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      MATCH (start:N {level: 1}), (end:N {level: 5})
      MATCH p = shortestPath((start)-[r*]-(end))
      WHERE all(rel IN r WHERE rel.flag IS NULL)
      RETURN p
      """
    Then the query should succeed

  Scenario: [22] line 891
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      MATCH (start:N {level: 1}), (end:N {level: 5})
      MATCH p = shortestPath((start)-[*]-(end))
      WHERE length(p) > 3
      RETURN p
      """
    Then the query should succeed

  Scenario: [23] line 904
    Given an empty graph
    And having executed:
      """
      CREATE (asc:Station {name:"Ashchurch"}),
        (bmv:Station {name:"Bromsgrove"}),
        (cnm:Station {name:"Cheltenham Spa"}),
        (dtw:Station {name:"Droitwich Spa"}),
        (hby:Station {name:"Hartlebury"}),
        (psh:Station {name:"Pershore"}),
        (wop:Station {name:"Worcestershire Parkway"}),
        (wof:Station {name:"Worcester Foregate Street"}),
        (wos:Station {name:"Worcester Shrub Hill"})
      CREATE (asc)-[:LINK {distance: 7.25}]->(cnm),
        (asc)-[:LINK {distance: 11.29}]->(wop),
        (asc)-[:LINK {distance: 14.75}]->(wos),
        (bmv)-[:LINK {distance: 31.14}]->(cnm),
        (bmv)-[:LINK {distance: 6.16}]->(dtw),
        (bmv)-[:LINK {distance: 12.6}]->(wop),
        (dtw)-[:LINK {distance: 5.64}]->(hby),
        (dtw)-[:LINK {distance: 6.03}]->(wof),
        (dtw)-[:LINK {distance: 5.76}]->(wos),
        (psh)-[:LINK {distance: 4.16}]->(wop),
        (wop)-[:LINK {distance: 3.71}]->(wos),
        (wof)-[:LINK {distance: 0.65}]->(wos)
      """
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      WITH 9 AS depth, 3 AS branching
      CREATE (:N {level: 0, trail: []})
      WITH *
      UNWIND range(0, depth) AS level
      CALL (branching, level) {
         MATCH (n {level: level})
         UNWIND ["A", "B", "C"] AS branch
         CREATE (n)-[:R]->(:N {level: level + 1, trail: n.trail + [branch]})
      }
      """
    When executing query:
      """
      MATCH (start:N {level: 1}), (end:N {level: 5})
      MATCH p = shortestPath((start)-[*]-(end))
      FILTER length(p) > 3
      RETURN p
      """
    Then the query should succeed

