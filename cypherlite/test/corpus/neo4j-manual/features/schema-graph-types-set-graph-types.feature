Feature: schema_graph_types_set_graph_types
  # Set graph types (schema/graph-types/set-graph-types.adoc)

  Scenario: [1] line 355
    Given an empty graph
    When executing query:
      """
      CREATE (alice:Person:Resident {name: 'Alice Carlyle', ssn: 987654321}),
             (ben:Person:Resident {name: 'Benjamin Davis', ssn: 456789123}),
             (ozzy:Pet:Resident:Animal {insuranceNumber: 876543210, healthCertificate: 'HC789123', name: 'Ozzy'}),
             (zoey:Pet:Resident:Animal {insuranceNumber: 564738291, name: 'Zoey'}),
             (nyc:City {name: 'New York City', population: 8097282}),
             (la:City {name: 'Los Angeles'}),
             (alice)-[:LIVES_IN {since: date('2018-06-15')}]->(nyc),
             (ozzy)-[:LIVES_IN {since: date('2022-08-09')}]->(nyc),
             (ben)-[:LIVES_IN {since: date('1999-10-17')}]->(la),
             (zoey)-[:LIVES_IN {since: date('2015-08-11')}]->(la)
      """
    Then the query should succeed

  Scenario: [2] line 373
    Given an empty graph
    When executing query:
      """
      CREATE (:Person:Resident {name: 'Alice Carlyle', ssn: 987654321}) // <1>
      CREATE (:Person {name: 'Alice Carlyle', ssn: 123456789}) // <2>
      CREATE (:Person:Resident {name: 'Alice Carlyle'}) // <3>
      CREATE (:Person:Resident {name: 'Alice Carlyle', ssn: 'HNB48182'}) // <4>
      """
    Then an Error should be raised at any time: *

  Scenario: [3] line 387
    Given an empty graph
    When executing query:
      """
      CREATE (:Human {name: 'Carl Ericsson' ssn: 765498321})-[:LIVES_IN {since: date('1999-10-17')}]->(:City {name: 'Toronto'}) // <1>
      MATCH (alice:Person:Resident {name: 'Alice Carlyle'})
      CREATE (alice)-[:LIVES_IN {since: date('1999-10-17')}]->(:Country {name: 'Canada'}) // <2>
      CREATE (alice)-[:LIVES_IN]->(:City {name: 'Toronto'}) // <3>
      CREATE (alice)-[:LIVES_IN {since: '1999-10-17'}]->(:City {name: 'Toronto'}) <4>
      """
    Then an Error should be raised at any time: *

  Scenario: [4] line 407
    Given an empty graph
    When executing query:
      """
      CREATE (carl:Person:Resident {name: 'Carl Ericson', ssn: 162734679, born: date('1998-08-08')}), // <1>
             (molly:Pet:Resident:Animal {name: 'Molly', insuranceNumber: 672829172, healthCertificate: 'HT654987', breed: 'Alsatian'}), // <2>
             (atlanta:City {name: 'Atlanta', population: 2794356, country: 'USA'}), // <3>
             (carl)-[:LIVES_IN {since: date('2020-09-15'), address: '101, Jasper Avenue'}]->(atlanta)<-[:LIVES_IN {since: date('2022-10-22')}]-(molly) // <4>
      """
    Then the query should succeed

  Scenario: [5] line 421
    Given an empty graph
    When executing query:
      """
      CREATE (:StrayAnimal:Animal:Resident {id: '24.09-172898'}),
             (:Robot:Resident {name: 'Gary', application: 'Veterinary medicine'})
      """
    Then the query should succeed

  Scenario: [6] line 428
    Given an empty graph
    When executing query:
      """
      MATCH (ben:Person {name: 'Benjamin Davis'}), (zoey:Pet {name: 'Zoey'}), (gary:Robot {name: 'Gary'})
      CREATE (ben)-[:OWNER_OF {ownershipId: 'GTHD-985'}]->(zoey),
             (ben)-[:WORKS_FOR {role: 'Product Manager'}]->(healthyPets:Company {name: 'Healthy Pets Inc.', address: '4567 Wellness Drive, Los Angeles, CA 90001'}),
             (gary)-[:INSTALLED_AT]->(healthyPets)
      """
    Then the query should succeed

