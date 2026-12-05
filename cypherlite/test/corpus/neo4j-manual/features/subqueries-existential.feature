Feature: subqueries_existential
  # EXISTS subqueries (subqueries/existential.adoc)

  Scenario: [1] line 37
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
      WHERE EXISTS {
          (person)-[:HAS_DOG]->(:Dog)
      }
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Andy' |
      | 'Peter' |

  Scenario: [2] line 60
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
      WHERE EXISTS {
        MATCH (person)-[:HAS_DOG]->(dog:Dog)
        WHERE person.name = dog.name
      }
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Andy' |

  Scenario: [3] line 90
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
      WHERE EXISTS {
        WHEN n.age > 35 THEN {
          MATCH (n)-[:HAS_DOG]->(:Dog)
          RETURN n AS petOwner
        }
        ELSE {
          MATCH (n)-[:HAS_CAT]->(:Cat)
          RETURN n AS petOwner
        }
      }
      RETURN n.name AS name, 
             n.age AS age
      """
    Then the result should be, in any order:
      | name | age |
      | 'Andy' | 36 |
      | 'Timothy' | 25 |

  Scenario: [4] line 126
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
      WHERE EXISTS {
        MATCH (person)-[:HAS_DOG]->(dog:Dog)
        WHERE EXISTS {
          MATCH (dog)-[:HAS_TOY]->(toy:Toy)
          WHERE toy.name = 'Banana'
        }
      }
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Peter' |

  Scenario: [5] line 153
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
      RETURN person.name AS name, EXISTS {
        MATCH (person)-[:HAS_DOG]->(:Dog)
      } AS hasDog
      """
    Then the result should be, in any order:
      | name | hasDog |
      | 'Andy' | true |
      | 'Timothy' | false |
      | 'Peter' | true |

  Scenario: [6] line 178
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
          EXISTS {
              MATCH (person)-[:HAS_DOG]->(:Dog)
              UNION
              MATCH (person)-[:HAS_CAT]->(:Cat)
          } AS hasPet
      """
    Then the result should be, in any order:
      | name | hasPet |
      | 'Andy' | true |
      | 'Timothy' | true |
      | 'Peter' | true |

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
      WITH 'Peter' as name
      MATCH (person:Person {name: name})
      WHERE EXISTS {
          WITH "Ozzy" AS name
          MATCH (person)-[:HAS_DOG]->(d:Dog)
          WHERE d.name = name
      }
      RETURN person.name AS name
      """
    Then an Error should be raised at any time: *

  Scenario: [8] line 232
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
      WHERE EXISTS {
          WITH "Ozzy" AS dogName
          MATCH (person)-[:HAS_DOG]->(d:Dog)
          WHERE d.name = dogName
      }
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Peter' |

  Scenario: [9] line 258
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
      WHERE EXISTS {
          MATCH (person)-[:HAS_DOG]->(:Dog)
          RETURN person.name
      }
      RETURN person.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Andy' |
      | 'Peter' |

