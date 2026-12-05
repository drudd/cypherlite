Feature: patterns_acyclic_paths
  # Acyclic paths (patterns/acyclic-paths.adoc)

  Scenario: [1] line 13
    Given an empty graph
    When executing query:
      """
      MATCH p = ACYCLIC (:Router {name: 'A'})-[:LINK]-+(:Router {name: 'Z'})
      RETURN p
      """
    Then the query should succeed

  Scenario: [2] line 63
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Router {name: 'A'}), (b:Router {name: 'B'}), (c:Router {name: 'C'}),
        (d:Router {name: 'D'}), (e:Router {name: 'E'}), (f:Router {name: 'F'}),
        (g:Router {name: 'G'}), (h:Router {name: 'H'}), (i:Router {name: 'I'}),
        (j:Router {name: 'J'}), (k:Router {name: 'K'}), (z:Router {name: 'Z'}),

        (a)-[:LINK]->(b), (a)-[:LINK]->(c), (a)-[:LINK]->(d), (c)-[:LINK]->(b),
        (c)-[:LINK]->(d), (b)-[:LINK]->(e), (c)-[:LINK]->(e), (d)-[:LINK]->(f),
        (e)-[:LINK]->(g), (f)-[:LINK]->(g), (h)-[:LINK]->(i), (h)-[:LINK]->(j),
        (i)-[:LINK]->(j), (i)-[:LINK]->(z), (g)-[:LINK]->(j), (g)-[:LINK]->(k),
        (j)-[:LINK]->(k), (j)-[:LINK]->(z), (k)-[:LINK]->(z)
      """
    When executing query:
      """
      MATCH p = (:Router {name: 'A'})
                ((l WHERE l.name <> 'Z')-[:LINK]-(m WHERE m.name <> 'A'))+
                (:Router {name: 'Z'}) // <1>
      WHERE size(nodes(p)) > COUNT { UNWIND nodes(p) AS n RETURN DISTINCT n } AND length(p) = 8 // <2>
      RETURN [n IN nodes(p) | n.name] AS routeWithCycles // <3>
      ORDER BY length(p), p LIMIT 1
      """
    Then the result should be, in order:
      | routeWithCycles |
      | ['A', 'B', 'E', 'G', 'J', 'I', 'H', 'J', 'Z'] |

  Scenario: [3] line 95
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Router {name: 'A'}), (b:Router {name: 'B'}), (c:Router {name: 'C'}),
        (d:Router {name: 'D'}), (e:Router {name: 'E'}), (f:Router {name: 'F'}),
        (g:Router {name: 'G'}), (h:Router {name: 'H'}), (i:Router {name: 'I'}),
        (j:Router {name: 'J'}), (k:Router {name: 'K'}), (z:Router {name: 'Z'}),

        (a)-[:LINK]->(b), (a)-[:LINK]->(c), (a)-[:LINK]->(d), (c)-[:LINK]->(b),
        (c)-[:LINK]->(d), (b)-[:LINK]->(e), (c)-[:LINK]->(e), (d)-[:LINK]->(f),
        (e)-[:LINK]->(g), (f)-[:LINK]->(g), (h)-[:LINK]->(i), (h)-[:LINK]->(j),
        (i)-[:LINK]->(j), (i)-[:LINK]->(z), (g)-[:LINK]->(j), (g)-[:LINK]->(k),
        (j)-[:LINK]->(k), (j)-[:LINK]->(z), (k)-[:LINK]->(z)
      """
    When executing query:
      """
      MATCH p = ACYCLIC (:Router {name: 'A'})-[:LINK]-+(:Router {name: 'Z'})
      RETURN [n IN nodes(p) | n.name] AS routeWithoutCycles
      ORDER BY p LIMIT 1
      """
    Then the result should be, in order:
      | routeWithoutCycles |
      | ['A', 'B', 'E', 'G', 'J', 'I', 'Z'] |

  Scenario: [4] line 120
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Router {name: 'A'}), (b:Router {name: 'B'}), (c:Router {name: 'C'}),
        (d:Router {name: 'D'}), (e:Router {name: 'E'}), (f:Router {name: 'F'}),
        (g:Router {name: 'G'}), (h:Router {name: 'H'}), (i:Router {name: 'I'}),
        (j:Router {name: 'J'}), (k:Router {name: 'K'}), (z:Router {name: 'Z'}),

        (a)-[:LINK]->(b), (a)-[:LINK]->(c), (a)-[:LINK]->(d), (c)-[:LINK]->(b),
        (c)-[:LINK]->(d), (b)-[:LINK]->(e), (c)-[:LINK]->(e), (d)-[:LINK]->(f),
        (e)-[:LINK]->(g), (f)-[:LINK]->(g), (h)-[:LINK]->(i), (h)-[:LINK]->(j),
        (i)-[:LINK]->(j), (i)-[:LINK]->(z), (g)-[:LINK]->(j), (g)-[:LINK]->(k),
        (j)-[:LINK]->(k), (j)-[:LINK]->(z), (k)-[:LINK]->(z)
      """
    When executing query:
      """
      LET middleNodesOfPaths = COLLECT {
        MATCH p = ACYCLIC (start:Router {name: 'A'})-[:LINK]-+(end:Router {name: 'Z'}) // <1>
        RETURN nodes(p)[1..-1] // <2>
      }
      LET numPaths = size(middleNodesOfPaths) // <3>
      UNWIND coll.flatten(middleNodesOfPaths) AS node // <4>
      WITH node.name AS node, count(*) AS numPathsWithNode, numPaths // <5>
      RETURN node, round(100.0 * numPathsWithNode / numPaths, 1) AS `% of paths with node`
      ORDER BY numPathsWithNode DESC
      """
    Then the result should be, in order:
      | "node" | "% of paths with node" |
      | 'G' | 100.0 |
      | 'J' | 87.5 |
      | 'C' | 80.0 |
      | 'E' | 70.0 |
      | 'K' | 62.5 |
      | 'D' | 60.0 |
      | 'B' | 60.0 |
      | 'I' | 50.0 |
      | 'F' | 40.0 |
      | 'H' | 25.0 |

  Scenario: [5] line 172
    Given an empty graph
    And having executed:
      """
      CREATE
        (a:Router {name: 'A'}), (b:Router {name: 'B'}), (c:Router {name: 'C'}),
        (d:Router {name: 'D'}), (e:Router {name: 'E'}), (f:Router {name: 'F'}),
        (g:Router {name: 'G'}), (h:Router {name: 'H'}), (i:Router {name: 'I'}),
        (j:Router {name: 'J'}), (k:Router {name: 'K'}), (z:Router {name: 'Z'}),

        (a)-[:LINK]->(b), (a)-[:LINK]->(c), (a)-[:LINK]->(d), (c)-[:LINK]->(b),
        (c)-[:LINK]->(d), (b)-[:LINK]->(e), (c)-[:LINK]->(e), (d)-[:LINK]->(f),
        (e)-[:LINK]->(g), (f)-[:LINK]->(g), (h)-[:LINK]->(i), (h)-[:LINK]->(j),
        (i)-[:LINK]->(j), (i)-[:LINK]->(z), (g)-[:LINK]->(j), (g)-[:LINK]->(k),
        (j)-[:LINK]->(k), (j)-[:LINK]->(z), (k)-[:LINK]->(z)
      """
    When executing query:
      """
      MATCH p = (start:User {id: 1})-[:FRIEND]->+(target:User)
        WHERE size(nodes(p)) = COUNT { UNWIND nodes(p) AS n RETURN DISTINCT n }
      RETURN p
      """
    Then the query should succeed

