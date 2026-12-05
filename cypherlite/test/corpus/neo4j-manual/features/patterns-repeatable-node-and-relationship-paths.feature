Feature: patterns_repeatable_node_and_relationship_paths
  # Paths with repeated nodes and relationships (patterns/repeatable-node-and-relationship-paths.adoc)

  Scenario: [1] line 13
    Given an empty graph
    When executing query:
      """
      MATCH REPEATABLE ELEMENTS p = (start)--{,2}(end)
      RETURN p
      """
    Then the query should succeed

  Scenario: [2] line 61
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
      MATCH REPEATABLE ELEMENTS p = (:Location {name: 'Kneiphof'})-[:BRIDGE]-{7}()
      WITH collect(p)[0] AS samplePath
      RETURN [n IN nodes(samplePath) | n.name] AS samplePathLocations,
             [r IN relationships(samplePath) | r.id] AS samplePathBridges
      """
    Then the result should be, in any order:
      | samplePathLocations | samplePathBridges |
      | ['Kneiphof', 'North Bank', 'Kneiphof', 'North Bank', 'Kneiphof', 'North Bank', 'Kneiphof', 'North Bank'] | [1, 5, 1, 5, 1, 5, 1] |

  Scenario: [3] line 86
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
      MATCH REPEATABLE ELEMENTS p = (start:Location {name: 'Kneiphof'})-[:BRIDGE]-{,9}(start) // <1>
      WHERE all(bridge IN range(1,7) WHERE bridge IN [r IN relationships(p) | r.id]) // <2>
      RETURN [n IN nodes(p) | n.name] AS visitedLocations,
             [r IN relationships(p) | r.id] AS crossedBridges
      ORDER BY length(p), crossedBridges
      LIMIT 1
      """
    Then the result should be, in order:
      | visitedLocations | crossedBridges |
      | ['Kneiphof', 'North Bank', 'Kneiphof', 'South Bank', 'Lomse', 'North Bank', 'Kneiphof', 'South Bank', 'Lomse', 'Kneiphof'] | [1, 1, 4, 3, 2, 5, 6, 3, 7] |

  Scenario: [4] line 127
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
      MATCH REPEATABLE ELEMENTS p = (:Location {name: 'Kneiphof'})-[:BRIDGE]-{7}()
      RETURN count(p) AS pathCount
      """
    Then the result should be, in any order:
      | pathCount |
      | 10583 |

  Scenario: [5] line 149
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
      MATCH REPEATABLE ELEMENTS p = (start:Location {name: 'Kneiphof'})-[:BRIDGE]-+(start)
      WHERE all(bridge IN range(1,7) WHERE bridge IN [r IN relationships(p) | r.id])
      RETURN count(p) AS pathCount
      """
    Then an Error should be raised at any time: *

