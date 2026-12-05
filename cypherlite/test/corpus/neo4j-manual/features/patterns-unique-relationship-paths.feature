Feature: patterns_unique_relationship_paths
  # Paths with unique relationships (patterns/unique-relationship-paths.adoc)

  Scenario: [1] line 53
    Given an empty graph
    And having executed:
      """
      CREATE (kneiphof:Location {name: "Kneiphof"}),
             (northBank:Location {name: "North Bank"}),
             (southBank:Location {name: "South Bank"}),
             (lomse:Location {name: "Lomse"}),

             (kneiphof)-[:BRIDGE {id: 1}]->(northBank),
             (kneiphof)-[:BRIDGE {id: 6}]->(southBank),
             (kneiphof)-[:BRIDGE {id: 7}]->(lomse),
             (northBank)-[:BRIDGE {id: 5}]->(kneiphof),
             (northBank)-[:BRIDGE {id: 2}]->(lomse),
             (southBank)-[:BRIDGE {id: 4}]->(kneiphof),
             (southBank)-[:BRIDGE {id: 3}]->(lomse)
      """
    When executing query:
      """
      MATCH p = (:Location {name: 'Kneiphof'})-[:BRIDGE]->{5}()
      RETURN [n IN nodes(p) | n.name] AS locations, 
             [r IN relationships(p) | r.id] AS crossedBridges // <1>
      """
    Then the result should be, in any order:
      | locations | crossedBridges |
      | ['Kneiphof', 'North Bank', 'Kneiphof', 'South Bank', 'Kneiphof', 'Lomse'] | [1, 5, 6, 4, 7] |
      | ['Kneiphof', 'South Bank', 'Kneiphof', 'North Bank', 'Kneiphof', 'Lomse'] | [6, 4, 1, 5, 7] |

  Scenario: [2] line 83
    Given an empty graph
    And having executed:
      """
      CREATE (kneiphof:Location {name: "Kneiphof"}),
             (northBank:Location {name: "North Bank"}),
             (southBank:Location {name: "South Bank"}),
             (lomse:Location {name: "Lomse"}),

             (kneiphof)-[:BRIDGE {id: 1}]->(northBank),
             (kneiphof)-[:BRIDGE {id: 6}]->(southBank),
             (kneiphof)-[:BRIDGE {id: 7}]->(lomse),
             (northBank)-[:BRIDGE {id: 5}]->(kneiphof),
             (northBank)-[:BRIDGE {id: 2}]->(lomse),
             (southBank)-[:BRIDGE {id: 4}]->(kneiphof),
             (southBank)-[:BRIDGE {id: 3}]->(lomse)
      """
    When executing query:
      """
      MATCH p = (:Location {name: 'Kneiphof'})-[:BRIDGE]-{6}()
      WITH count(p) AS pathCount, collect(p)[0] AS samplePath // <1>
      ORDER BY pathCount
      RETURN pathCount, 
             [n IN nodes(samplePath) | n.name] AS samplePathLocations,
             [r IN relationships(samplePath) | r.id] AS samplePathBridges
      """
    Then the result should be, in any order:
      | pathCount | samplePathLocations | samplePathBridges |
      | 48 | ['Kneiphof', 'North Bank', 'Kneiphof', 'South Bank', 'Kneiphof', 'Lomse', 'North Bank'] | [1, 5, 6, 4, 7, 2] |

  Scenario: [3] line 114
    Given an empty graph
    And having executed:
      """
      CREATE (kneiphof:Location {name: "Kneiphof"}),
             (northBank:Location {name: "North Bank"}),
             (southBank:Location {name: "South Bank"}),
             (lomse:Location {name: "Lomse"}),

             (kneiphof)-[:BRIDGE {id: 1}]->(northBank),
             (kneiphof)-[:BRIDGE {id: 6}]->(southBank),
             (kneiphof)-[:BRIDGE {id: 7}]->(lomse),
             (northBank)-[:BRIDGE {id: 5}]->(kneiphof),
             (northBank)-[:BRIDGE {id: 2}]->(lomse),
             (southBank)-[:BRIDGE {id: 4}]->(kneiphof),
             (southBank)-[:BRIDGE {id: 3}]->(lomse)
      """
    When executing query:
      """
      MATCH p = (:Location {name: 'Kneiphof'})--{7}()
      RETURN count(p) AS pathCount
      """
    Then the result should be, in any order:
      | pathCount |
      | 0 |

