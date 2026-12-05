Feature: patterns_reference_match_modes_and_path_modes
  # Match modes and path modes (patterns/reference/match-modes-and-path-modes.adoc)

  Scenario: [1] line 181
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH  p = (:A)-[r]-(:B)-[r]-(:A)
      RETURN [n IN nodes(p) | n.q] AS nodes
      """
    Then the query should succeed

  Scenario: [2] line 196
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH  REPEATABLE ELEMENTS p = (:A)-[r]-(:B)-[r]-(:A)
      RETURN [n IN nodes(p) | n.q] AS nodes
      """
    Then the result should be, in any order:
      | nodes |
      | [3, 2, 3] |
      | [4, 2, 4] |
      | [3, 2, 3] |
      | [1, 2, 1] |

  Scenario: [3] line 218
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH p = (:B)-->{5}()
      RETURN [n IN nodes(p) | n.q] AS nodes
      """
    Then the result should be, in any order:
      | nodes |
      | [2, 3, 2, 4, 1, 2] |
      | [2, 4, 1, 2, 3, 2] |

  Scenario: [4] line 238
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH REPEATABLE ELEMENTS p = (:B)-->{5}()
      RETURN [n IN nodes(p) | n.q] AS nodes
      """
    Then the result should be, in any order:
      | nodes |
      | [2, 3, 2, 3, 2, 3] |
      | [2, 3, 2, 3, 2, 4] |
      | [2, 3, 2, 4, 1, 2] |
      | [2, 4, 1, 2, 3, 2] |
      | [2, 4, 1, 2, 4, 1] |

  Scenario: [5] line 345
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH p = ACYCLIC (a)-->(b), q = TRAIL (c)-->(d)
      RETURN p, q
      """
    Then an Error should be raised at any time: *

  Scenario: [6] line 365
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH REPEATABLE ELEMENTS p = ACYCLIC (n)-->{1, 10}(m)
      RETURN p
      """
    Then an Error should be raised at any time: *

  Scenario: [7] line 409
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH ACYCLIC (start)-[:R]->{4,7}(target)
      RETURN start, target
      """
    Then the query should succeed

  Scenario: [8] line 416
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH ACYCLIC (start)-[*4..7]->(target)
      RETURN start, target
      """
    Then an Error should be raised at any time: *

  Scenario: [9] line 436
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MERGE ACYCLIC (robert:Critic)-[:P]->(c:Critic)
      """
    Then an Error should be raised at any time: *

  Scenario: [10] line 456
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH p = ACYCLIC (x:Router)-[:LINK]->(x)
      RETURN p
      """
    Then the query should succeed

  Scenario: [11] line 470
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH p = ACYCLIC (a:Router)-[:LINK]->+(x:Router),
        q = ACYCLIC (x)-[:LINK]->+(z:Router)
      RETURN p, q
      """
    Then the query should succeed

  Scenario: [12] line 485
    Given an empty graph
    And having executed:
      """
      MATCH (n)
      DETACH DELETE n
      """
    And having executed:
      """
      CREATE (n1:A {q: 1}),
             (n2:B {q: 2}),
             (n3:A {q: 3}),
             (n4:A {q: 4}),

             (n1)-[:R]->(n2),
             (n2)-[:R]->(n3),
             (n3)-[:R]->(n2),
             (n2)-[:R]->(n4),
             (n4)-[:R]->(n1)
      """
    When executing query:
      """
      MATCH p = (a:Router {name: 'A'})-[:LINK]->+(b:Router {name: 'D'})
        WHERE EXISTS { MATCH ACYCLIC (a)-[:LINK]->+(b) }
      RETURN [n IN nodes(p) | n.name] AS route
      """
    Then the query should succeed

