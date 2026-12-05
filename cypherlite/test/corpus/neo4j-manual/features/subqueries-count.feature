Feature: subqueries_count
  # COUNT subqueries (subqueries/count.adoc)

  Scenario: [1] line 36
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
      WHERE COUNT { (person)-[:HAS_DOG]->(:Dog) } > 1
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Peter' |

  Scenario: [2] line 58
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
      WHERE COUNT {
        (person)-[:HAS_DOG]->(dog:Dog)
        WHERE person.name = dog.name
      } = 1
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Andy' |

  Scenario: [3] line 87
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
      OPTIONAL MATCH (p)-[:HAS_CAT]->(c)
      RETURN p.name AS person, c IS NOT NULL AS hasCat,
             COUNT {
                WHEN c IS NULL THEN {
                 MATCH (p)-[:HAS_DOG]->(dog)
                 RETURN dog.name AS petOwner
                }
                ELSE {
                 MATCH (p)-[:HAS_CAT]->(cat)
                 RETURN cat.name AS petOwner
                }
               } AS howManyPets
      """
    Then the result should be, in any order:
      | name | has Cat | howManyPets |
      | 'Andy' | false | 1 |
      | 'Timothy' | true | 1 |
      | 'Peter' | false | 2 |

  Scenario: [4] line 123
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
          COUNT {
              MATCH (person)-[:HAS_DOG]->(dog:Dog)
              RETURN dog.name AS petName
              UNION
              MATCH (person)-[:HAS_CAT]->(cat:Cat)
              RETURN cat.name AS petName
          } AS numPets
      """
    Then the result should be, in any order:
      | name | numPets |
      | 'Andy' | 1 |
      | 'Timothy' | 1 |
      | 'Peter' | 2 |

  Scenario: [5] line 155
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
      WHERE COUNT {
          WITH "Ozzy" AS name
          MATCH (person)-[:HAS_DOG]->(d:Dog)
          WHERE d.name = name
      } = 1
      RETURN person.name AS name
      """
    Then an Error should be raised at any time: *

  Scenario: [6] line 179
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
      WHERE COUNT {
          WITH "Ozzy" AS dogName
          MATCH (person)-[:HAS_DOG]->(d:Dog)
          WHERE d.name = dogName
      } = 1
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Peter' |

  Scenario: [7] line 208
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
      RETURN person.name, COUNT { (person)-[:HAS_DOG]->(:Dog) } as howManyDogs
      """
    Then the result should be, in any order:
      | person.name | howManyDogs |
      | 'Andy' | 1 |
      | 'Timothy' | 0 |
      | 'Peter' | 2 |

  Scenario: [8] line 229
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
      MATCH (person:Person) WHERE person.name ="Andy"
      SET person.howManyDogs = COUNT { (person)-[:HAS_DOG]->(:Dog) }
      RETURN person.howManyDogs as howManyDogs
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
           WHEN COUNT { (person)-[:HAS_DOG]->(:Dog) } > 1 THEN "Doglover " + person.name
           ELSE person.name
         END AS result
      """
    Then the result should be, in any order:
      | result |
      | 'Andy' |
      | 'Timothy' |
      | 'Doglover Peter' |

  Scenario: [10] line 277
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
      RETURN COUNT { (person)-[:HAS_DOG]->(:Dog) } AS numDogs,
             avg(person.age) AS averageAge
       ORDER BY numDogs
      """
    Then the result should be, in order:
      |  |  |
      | 0 | 25.0 |
      | 1 | 36.0 |
      | 2 | 35.0 |

  Scenario: [11] line 304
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
      WHERE COUNT {
          MATCH (person)-[:HAS_DOG]->(:Dog)
          RETURN person.name
      } = 1
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Andy' |

