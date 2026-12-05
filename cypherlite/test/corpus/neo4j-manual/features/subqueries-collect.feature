Feature: subqueries_collect
  # COLLECT subqueries (subqueries/collect.adoc)

  Scenario: [1] line 38
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person)
      WHERE 'Ozzy' IN COLLECT { MATCH (person)-[:HAS_DOG]->(dog:Dog) RETURN dog.name }
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Peter' |

  Scenario: [2] line 59
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person)
      RETURN person.name as name, COLLECT {
        MATCH (person)-[r:HAS_DOG]->(dog:Dog)
        WHERE r.since > 2017
        RETURN dog.name
      } as youngDogs
      """
    Then the result should be, in any order:
      | name | youngDogs |
      | 'Andy' | [] |
      | 'Timothy' | [] |
      | 'Peter' | ['Ozzy'] |

  Scenario: [3] line 89
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (n:Person)
      RETURN n.name AS name, 
             COLLECT {
               WHEN exists((n)-[:HAS_DOG]->(:Dog)) THEN {
                RETURN 'Dog owner' AS petStatus
               }
               ELSE {
                RETURN 'Cat owner' AS petStatus
               }
             } AS petStatus
      """
    Then the result should be, in any order:
      | name | petStatus |
      | 'Andy' | ['Dog owner'] |
      | 'Timothy' | ['Cat owner'] |
      | 'Peter' | ['Dog owner'] |

  Scenario: [4] line 120
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person)
      RETURN
          person.name AS name,
          COLLECT {
              MATCH (person)-[:HAS_DOG]->(dog:Dog)
              RETURN dog.name AS petName
              UNION
              MATCH (person)-[:HAS_CAT]->(cat:Cat)
              RETURN cat.name AS petName
          } AS petNames
      """
    Then the result should be, in any order:
      | name | petNames |
      | 'Andy' | ['Andy'] |
      | 'Timothy' | ['Mittens'] |
      | 'Peter' | ['Ozzy', 'Fido'] |

  Scenario: [5] line 152
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      WITH 'Peter' as name
      MATCH (person:Person {name: name})
      RETURN COLLECT {
          WITH 'Ozzy' AS name
          MATCH (person)-[r:HAS_DOG]->(d:Dog {name: name})
          RETURN d.name
      } as dogsOfTheYear
      """
    Then an Error should be raised at any time: *

  Scenario: [6] line 175
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person)
      RETURN person.name AS name, COLLECT {
          WITH 2018 AS yearOfTheDog
          MATCH (person)-[r:HAS_DOG]->(d:Dog)
          WHERE r.since = yearOfTheDog
          RETURN d.name
      } as dogsOfTheYear
      """
    Then the result should be, in any order:
      | name | dogsOfTheYear |
      | 'Andy' | [] |
      | 'Timothy' | [] |
      | 'Peter' | ['Ozzy'] |

  Scenario: [7] line 206
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person)
      RETURN person.name,
             COLLECT {
                  MATCH (person)-[:HAS_DOG]->(d:Dog)
                  MATCH (d)-[:HAS_TOY]->(t:Toy)
                  RETURN t.name
             } as toyNames
      """
    Then the result should be, in any order:
      | person.name | toyNames |
      | 'Andy' | [] |
      | 'Timothy' | [] |
      | 'Peter' | ['Banana'] |

  Scenario: [8] line 230
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person) WHERE person.name = "Peter"
      SET person.dogNames = COLLECT { MATCH (person)-[:HAS_DOG]->(d:Dog) RETURN d.name }
      RETURN person.dogNames as dogNames
      """
    Then the query should succeed

  Scenario: [9] line 249
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person)
      RETURN
         CASE
           WHEN COLLECT { MATCH (person)-[:HAS_DOG]->(d:Dog) RETURN d.name } = []  THEN "No Dogs " + person.name
           ELSE person.name
         END AS result
      """
    Then the result should be, in any order:
      | result |
      | 'Andy' |
      | 'No Dogs Timothy' |
      | 'Peter' |

  Scenario: [10] line 275
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (person:Person)
      RETURN COLLECT { MATCH (person)-[:HAS_DOG]->(d:Dog) RETURN d.name } AS dogNames,
             avg(person.age) AS averageAge
       ORDER BY dogNames
      """
    Then the result should be, in order:
      | dogNames | averageAge |
      | [] | 25.0 |
      | ['Andy'] | 36.0 |
      | ['Ozzy', 'Fido'] | 35.0 |

  Scenario: [11] line 303
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN collect(p.nickname) AS names
      """
    Then the result should be, in any order:
      | names |
      | ['Pete', 'Tim'] |

  Scenario: [12] line 316
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      RETURN COLLECT {
              MATCH (p:Person)
              RETURN p.nickname ORDER BY p.nickname
            } AS names
      """
    Then the result should be, in order:
      | names |
      | ['Pete', 'Tim', null] |

  Scenario: [13] line 331
    Given an empty graph
    And having executed:
      """
      CREATE
      (andy:Swedish:Person {name: 'Andy', age: 36}),
      (timothy:Person {name: 'Timothy', nickname: 'Tim', age: 25}),
      (peter:Person {name: 'Peter', nickname: 'Pete', age: 35}),
      (andy)-[:HAS_DOG {since: 2016}]->(:Dog {name:'Andy'}),
      (timothy)-[:HAS_CAT {since: 2019}]->(:Cat {name:'Mittens'}),
      (fido:Dog {name:'Fido'})<-[:HAS_DOG {since: 2010}]-(peter)-[:HAS_DOG {since: 2018}]->(:Dog {name:'Ozzy'}),
      (fido)-[:HAS_TOY]->(:Toy{name:'Banana'})
      """
    When executing query:
      """
      RETURN COLLECT {
              MATCH (p:Person)
              WHERE p.nickname IS NOT NULL
              RETURN p.nickname ORDER BY p.nickname
            } AS names
      """
    Then the result should be, in order:
      | name |
      | ['Pete', 'Tim'] |

