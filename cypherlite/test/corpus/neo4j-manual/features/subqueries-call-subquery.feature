Feature: subqueries_call_subquery
  # CALL subqueries (subqueries/call-subquery.adoc)

  Scenario: [1] line 55
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      UNWIND [0, 1, 2] AS x
      CALL () {
        RETURN 'hello' AS innerReturn
      }
      RETURN innerReturn
      """
    Then the query should succeed

  Scenario: [2] line 87
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      UNWIND [1, 2, 3] AS x
      CALL () {
          MATCH (p:Player {name: 'Player A'})
          SET p.age = p.age + 1
          RETURN p.age AS newAge
      }
      MATCH (p:Player {name: 'Player A'})
      RETURN x AS iteration, newAge, p.age AS totalAge
      """
    Then the result should be, in any order:
      | iteration | newAge | totalAge |
      | 1 | 22 | 24 |
      | 2 | 23 | 24 |
      | 3 | 24 | 24 |

  Scenario: [3] line 125
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL (t) {
        MATCH (p:Player)-[:PLAYS_FOR]->(t)
        RETURN collect(p) as players
      }
      RETURN t AS team, players
      """
    Then the query should succeed

  Scenario: [4] line 180
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (p:Player), (t:Team)
      CALL (p) {
        WITH rand() AS random
        SET p.rating = random
        RETURN p.name AS playerName, p.rating AS rating
      }
      RETURN playerName, rating, t AS team
      ORDER BY rating
      LIMIT 1
      """
    Then the query should succeed

  Scenario: [5] line 218
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (p:Player), (t:Team)
      CALL (*) {
        SET p.lastUpdated = timestamp()
        SET t.lastUpdated = timestamp()
      }
      RETURN p.name AS playerName,
             p.lastUpdated AS playerUpdated,
             t.name AS teamName,
             t.lastUpdated AS teamUpdated
      LIMIT 1
      """
    Then the query should succeed

  Scenario: [6] line 255
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL () {
        MATCH (p:Player)
        RETURN count(p) AS totalPlayers
      }
      RETURN count(t) AS totalTeams, totalPlayers
      """
    Then the result should be, in any order:
      | totalTeams | totalPlayers |
      | 3 | 6 |

  Scenario: [7] line 285
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL {
        MATCH (p:Player)
        RETURN count(p) AS totalPlayers
      }
      RETURN count(t) AS totalTeams, totalPlayers
      """
    Then the query should succeed

  Scenario: [8] line 307
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL (t AS teams) {
        MATCH (p:Player)-[:PLAYS_FOR]->(teams)
        RETURN collect(p) as players
      }
      RETURN t AS teams, players
      """
    Then an Error should be raised at any time: *

  Scenario: [9] line 320
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL (t) {
        WITH 'New team' AS t
        MATCH (p:Player)-[:PLAYS_FOR]->(t)
        RETURN collect(p) as players
      }
      RETURN t AS team, players
      """
    Then an Error should be raised at any time: *

  Scenario: [10] line 335
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL () {
        RETURN 1 AS t
      }
      RETURN t
      """
    Then an Error should be raised at any time: *

  Scenario: [11] line 352
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL { 
        WITH t
        MATCH (p:Player)-[:PLAYS_FOR]->(t)
        RETURN collect(p) as players
      }
      RETURN t AS teams, players
      """
    Then the query should succeed

  Scenario: [12] line 378
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      UNWIND [[1,2],[1,2,3,4],[1,2,3,4,5]] AS l
      CALL {
        WITH l
        WHERE size(l) > 2
        RETURN l AS largeLists
      }
      RETURN largeLists
      """
    Then an Error should be raised at any time: *

  Scenario: [13] line 402
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      UNWIND [[1,2],[1,2,3,4],[1,2,3,4,5]] AS l
      CALL {
        WITH l
      	WITH l
      	WHERE size(l) > 2
        RETURN l AS largeLists
      }
      RETURN largeLists
      """
    Then the result should be, in any order:
      | largeLists |
      | [1, 2, 3, 4] |
      | [1, 2, 3, 4, 5] |

  Scenario: [14] line 429
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      WITH "Team A" AS teamName
      CALL {
        WITH teamName
        MATCH (p:Player)-[:PLAYS_FOR]->(t {name: teamName})
        RETURN p.name AS associatedName, "Player" AS relationshipType
        UNION
        MATCH (t {name: teamName})-[:OWES]->(other:Team)
        RETURN other.name AS associatedName, "Owed Team" AS relationshipType
      }
      RETURN teamName, associatedName, relationshipType
      """
    Then an Error should be raised at any time: *

  Scenario: [15] line 454
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      WITH "Team A" AS teamName
      CALL {
        WITH teamName // Import teamName here
        MATCH (p:Player)-[:PLAYS_FOR]->(t {name: teamName})
        RETURN p.name AS associatedName, "Player" AS relationshipType
        UNION
        WITH teamName // Import teamName here as well
        MATCH (t {name: teamName})-[:OWES]->(other:Team)
        RETURN other.name AS associatedName, "Owed Team" AS relationshipType
      }
      RETURN teamName, associatedName, relationshipType
      """
    Then the result should be, in any order:
      | teamName | associatedName | relationshipType |
      | 'Team A' | 'Player A' | 'Player' |
      | 'Team A' | 'Player B' | 'Player' |
      | 'Team A' | 'Team B' | 'Owed Team' |

  Scenario: [16] line 494
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (p:Player)
      CALL (p) {
          MATCH (p)-[:PLAYS_FOR]->(team:Team)
          RETURN team
      }
      RETURN p.name AS playerName, team.name AS team
      """
    Then the result should be, in any order:
      | playerName | team |
      | 'Player A' | 'Team A' |
      | 'Player B' | 'Team A' |
      | 'Player D' | 'Team B' |
      | 'Player E' | 'Team C' |
      | 'Player F' | 'Team C' |

  Scenario: [17] line 522
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (p:Player)
      OPTIONAL CALL (p) {
          MATCH (p)-[:PLAYS_FOR]->(team:Team)
          RETURN team
      }
      RETURN p.name AS playerName, team.name AS team
      """
    Then the result should be, in any order:
      | playerName | team |
      | 'Player A' | 'Team A' |
      | 'Player B' | 'Team A' |
      | 'Player C' | null |
      | 'Player D' | 'Team B' |
      | 'Player E' | 'Team C' |
      | 'Player F' | 'Team C' |

  Scenario: [18] line 566
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      OPTIONAL MATCH (p:Player)-[:PLAYS_FOR]->(t)
      CALL (*) {
        WHEN p.age > 25 THEN {
          SET p.ageGroup = "Senior"
          RETURN p.name AS player, p.ageGroup AS ageGroup
        } 
        ELSE {
           SET p.ageGroup = "Junior"
           RETURN p.name AS player, p.ageGroup AS ageGroup
        }
      }
      RETURN player, ageGroup
      """
    Then the result should be, in any order:
      | player | ageGroup |
      | 'Player A' | 'Junior' |
      | 'Player B' | 'Junior' |
      | 'Player D' | 'Senior' |
      | 'Player E' | 'Junior' |
      | 'Player F' | 'Senior' |

  Scenario: [19] line 613
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (player:Player)
      WITH player 
      ORDER BY player.age ASC LIMIT 1
        SET player:ListHead
      WITH *
      MATCH (nextPlayer: Player&!ListHead)
      WITH nextPlayer
      ORDER BY nextPlayer.age
      CALL (nextPlayer) {
        MATCH (current:ListHead)
          REMOVE current:ListHead
          SET nextPlayer:ListHead
          CREATE(current)-[:IS_YOUNGER_THAN]->(nextPlayer)
        RETURN current AS from, nextPlayer AS to
      }
      RETURN
        from.name AS name,
        from.age AS age,
        to.name AS closestOlderName,
        to.age AS closestOlderAge
      """
    Then the result should be, in any order:
      | name | age | closestOlderName | closestOlderAge |
      | 'Player C' | 19 | 'Player B' | 23 |
      | 'Player B' | 23 | 'Player A' | 24 |
      | 'Player A' | 24 | 'Player E' | 25 |
      | 'Player E' | 25 | 'Player D' | 30 |
      | 'Player D' | 30 | 'Player F' | 35 |

  Scenario: [20] line 686
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      CALL () {
        MATCH (p:Player)
        RETURN p
        ORDER BY p.age ASC
        LIMIT 1
      UNION
        MATCH (p:Player)
        RETURN p
        ORDER BY p.age DESC
        LIMIT 1
      }
      RETURN p.name AS playerName, p.age AS age
      """
    Then the result should be, in any order:
      | playerName | age |
      | 'Player C' | 19 |
      | 'Player F' | 35 |

  Scenario: [21] line 716
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL (t) {
        OPTIONAL MATCH (t)-[o:OWES]->(other:Team)
        RETURN o.dollars * -1 AS moneyOwed
        UNION ALL
        OPTIONAL MATCH (other)-[o:OWES]->(t)
        RETURN o.dollars AS moneyOwed
      }
      RETURN t.name AS team, sum(moneyOwed) AS amountOwed
      ORDER BY amountOwed DESC
      """
    Then the result should be, in order:
      | team | amountOwed |
      | 'Team B' | 7800 |
      | 'Team C' | -3300 |
      | 'Team A' | -4500 |

  Scenario: [22] line 756
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (p:Player)
      CALL (p) {
        MATCH (p)-[:PLAYS_FOR]->(team:Team)
        RETURN team.name AS team
      }
      RETURN p.name AS playerName, team
      """
    Then the result should be, in any order:
      | playerName | team |
      | 'Player A' | 'Team A' |
      | 'Player B' | 'Team A' |
      | 'Player D' | 'Team B' |
      | 'Player E' | 'Team C' |
      | 'Player F' | 'Team C' |

  Scenario: [23] line 790
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (t:Team)
      CALL (t) {
        MATCH (t)-[o:OWES]->(t2:Team)
        RETURN sum(o.dollars) AS owedAmount, t2.name AS owedTeam
      }
      RETURN t.name AS owingTeam, owedAmount, owedTeam
      """
    Then the result should be, in any order:
      | owingTeam | owedAmount | owedTeam |
      | 'Team A' | 4500 | 'Team B' |
      | 'Team B' | 1700 | 'Team C' |
      | 'Team C' | 5000 | 'Team B' |

  Scenario: [24] line 848
    Given an empty graph
    And having executed:
      """
      CREATE (teamA:Team {name: 'Team A'}),
             (teamB:Team {name: 'Team B'}),
             (teamC:Team {name: 'Team C'}),
             (playerA:Player {name: 'Player A', age: 21}),
             (playerB:Player {name: 'Player B', age: 23}),
             (playerC:Player {name: 'Player C', age: 19}),
             (playerD:Player {name: 'Player D', age: 30}),
             (playerE:Player {name: 'Player E', age: 25}),
             (playerF:Player {name: 'Player F', age: 35}),
             (playerA)-[:PLAYS_FOR]->(teamA),
             (playerB)-[:PLAYS_FOR]->(teamA),
             (playerD)-[:PLAYS_FOR]->(teamB),
             (playerE)-[:PLAYS_FOR]->(teamC),
             (playerF)-[:PLAYS_FOR]->(teamC),
             (teamA)-[:OWES {dollars: 1500}]->(teamB),
             (teamA)-[:OWES {dollars: 3000}]->(teamB),
             (teamB)-[:OWES {dollars: 1700}]->(teamC),
             (teamC)-[:OWES {dollars: 5000}]->(teamB)
      """
    When executing query:
      """
      MATCH (p:Player)
      CALL (p) {
        UNWIND range (1, 3) AS i
        CREATE (:Person {name: p.name})
      }
      RETURN count(*)
      """
    Then the query should succeed

