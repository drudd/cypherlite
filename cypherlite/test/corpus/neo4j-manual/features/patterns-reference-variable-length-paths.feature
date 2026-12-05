Feature: patterns_reference_variable_length_paths
  # Variable length paths (patterns/reference/variable-length-paths.adoc)

  Scenario: [1] line 434
    Given an empty graph
    And having executed:
      """
      CREATE ({name: 'Filipa'})-[:KNOWS]->({name:'Anders'})-[:KNOWS]->
               ({name:'Dilshad'})
      """
    When executing query:
      """
      MATCH (a {name: 'Dilshad'})<-[r*1..2]-(b)
      MATCH (c)<-[r*1..2]-(d)
      RETURN a = c, b = d, size(r)
      """
    Then the result should be, in any order:
      | a = c | b = d | size(r) |
      | true | true | 1 |
      | true | true | 2 |

  Scenario: [2] line 457
    Given an empty graph
    And having executed:
      """
      CREATE ({name: 'Filipa'})-[:KNOWS]->({name:'Anders'})-[:KNOWS]->
               ({name:'Dilshad'})
      """
    When executing query:
      """
      MATCH (a {name: 'Dilshad'})<-[r*1..2]-(b)
      MATCH (c)-[r*1..2]->(d)
      RETURN a = c, b = d, size(r)
      """
    Then the result should be, in any order:
      | a = c | b = d | size(r) |
      | false | false | 1 |

  Scenario: [3] line 478
    Given an empty graph
    And having executed:
      """
      CREATE ({name: 'Filipa'})-[:KNOWS]->({name:'Anders'})-[:KNOWS]->
               ({name:'Dilshad'})
      """
    When executing query:
      """
      MATCH (a {name: 'Dilshad'})<-[r*1..2]-(b)
      WITH a, b, reverse(r) AS s
      MATCH (c)-[s*1..2]->(d)
      RETURN a = d, b = c, size(s)
      """
    Then the result should be, in any order:
      | a = d | b = c | size() |
      | true | true | 1 |
      | true | true | 2 |

  Scenario: [4] line 502
    Given an empty graph
    And having executed:
      """
      CREATE ({name: 'Filipa'})-[:KNOWS]->({name:'Anders'})-[:KNOWS]->
               ({name:'Dilshad'})
      """
    When executing query:
      """
      MATCH (a {name: 'Dilshad'})<-[r*1..2]-(b)
      MATCH (c)<-[r*2..3]-(d)
      RETURN a = c, b = d, size(r)
      """
    Then the result should be, in any order:
      | a = c | b = d | size(r) |
      | true | true | 2 |

