Feature: planning_and_tuning_execution_plans
  # Understanding query plans (planning-and-tuning/execution-plans.adoc)

  Scenario: [1] line 106
    Given an empty graph
    And having executed:
      """
      CREATE (me:Person {name: 'me'}),
             (andy:Person {name: 'Andy'}),
             (bob:Person {name: 'Bob'}),
             (mattias:Person {name: 'Mattias'}),
             (lovis:Person {name: 'Lovis'}),
             (pontus:Person {name: 'Pontus'}),
             (max:Person {name: 'Max'}),
             (konstantin:Person {name: 'Konstantin'}),
             (stefan:Person {name: 'Stefan'}),
             (mats:Person {name: 'Mats'}),
             (petra:Person {name: 'Petra'}),
             (craig:Person {name: 'Craig'}),
             (steven:Person {name: 'Steven'}),
             (chris:Person {name: 'Chris'}),
             (london:Location {name: 'London'}),
             (malmo:Location {name: 'Malmo'}),
             (sf:Location {name: 'San Francisco'}),
             (berlin:Location {name: 'Berlin'}),
             (newyork:Location {name: 'New York'}),
             (kuala:Location {name: 'Kuala Lumpur'}),
             (stockholm:Location {name: 'Stockholm'}),
             (paris:Location {name: 'Paris'}),
             (madrid:Location {name: 'Madrid'}),
             (rome:Location {name: 'Rome'}),
             (england:Country {name: 'England'}),
             (field:Team {name: 'Field'}),
             (engineering:Team {name: 'Engineering', id:42}),
             (sales:Team {name: 'Sales'}),
             (monads:Team {name: 'Team Monads'}),
             (birds:Team {name: 'Team Enlightened Birdmen'}),
             (quality:Team {name: 'Team Quality'}),
             (rassilon:Team {name: 'Team Rassilon'}),
             (executive:Team {name: 'Team Executive'}),
             (remoting:Team {name: 'Team Remoting'}),
             (other:Team {name: 'Other'}),
             (me)-[:WORKS_IN {id: 0, duration: 190, title: 'senior sales engineer', badgeNumber: 4332}]->(london),
             (bob)-[:WORKS_IN {id: 1, duration: 187, title: 'junior developer', badgeNumber: 3293}]->(london),
             (andy)-[:WORKS_IN {id: 2, duration: 150, title: ''}]->(london),
             (mattias)-[:WORKS_IN {id: 3, duration: 230, title: 'senior developer', badgeNumber: 7627}]->(london),
             (lovis)-[:WORKS_IN {id: 4, duration: 230, title: 'junior developer'}]->(sf),
             (pontus)-[:WORKS_IN {id: 5, duration: 230, title: 'junior developer', badgeNumber: 9596}]->(malmo),
             (max)-[:WORKS_IN {id: 6, duration: 230, title: 'field engineer', badgeNumber: 4416}]->(newyork),
             (konstantin)-[:WORKS_IN {id: 7, duration: 230, title: 'frontend developer'}]->(london),
             (stefan)-[:WORKS_IN {id: 8, duration: 230, title: 'chief architect', badgeNumber: 2951}]->(london),
             (stefan)-[:WORKS_IN {id: 9, duration: 230, title: 'language architect', badgeNumber: 7092}]->(berlin),
             (mats)-[:WORKS_IN {id: 10, duration: 230, title: 'senior developer', badgeNumber: 1402}]->(malmo),
             (petra)-[:WORKS_IN {id: 11, duration: 230, title: 'language architect'}]->(london),
             (craig)-[:WORKS_IN {id: 12, duration: 230, title: 'senior developer'}]->(malmo),
             (steven)-[:WORKS_IN {id: 13, duration: 230, title: 'junior developer', badgeNumber: 1515}]->(malmo),
             (chris)-[:WORKS_IN {id: 14, duration: 230, title: 'field engineer', badgeNumber: 6828}]->(madrid),
             (london)-[:IN]->(england),
             (me)-[:FRIENDS_WITH]->(andy),
             (andy)-[:FRIENDS_WITH]->(bob),
             (mattias)-[:FRIENDS_WITH]->(max),
             (pontus)-[:FRIENDS_WITH]->(mats),
             (konstantin)-[:FRIENDS_WITH]->(steven),
             (craig)-[:FRIENDS_WITH]->(stefan),
             (petra)-[:FRIENDS_WITH]->(lovis),
             (me)-[:FRIENDS_WITH]->(chris),
             (chris)-[:FRIENDS_WITH]->(stefan),
             (bob)-[:FRIENDS_WITH]->(andy),
             (steven)-[:FRIENDS_WITH]->(mats),
             (mattias)-[:FRIENDS_WITH]->(me)
      """
    When executing query:
      """
      PROFILE
      MATCH (me:Person {name: 'me'}), (other:Person)
      WHERE NOT (me)-[:FRIENDS_WITH]->(other)
      RETURN other.name
      """
    Then the query should succeed

