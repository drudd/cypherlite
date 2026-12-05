Feature: indexes_search_indexes_full_text_indexes
  # Full-text indexes (indexes/search-indexes/full-text-indexes.adoc)

  Scenario: [1] line 161
    Given an empty graph
    And having executed:
      """
      CREATE (nilsE:Employee {name: "Nils-Erik Karlsson", position: "Engineer", team: "Kernel", peerReviews: ['Nils-Erik is difficult to work with.', 'Nils-Erik is often late for work.']}),
      (lisa:Manager {name: "Lisa Danielsson", position: "Engineering manager"}),
      (nils:Employee {name: "Nils Johansson", position: "Engineer", team: "Operations"}),
      (maya:Employee {name: "Maya Tanaka", position: "Senior Engineer", team:"Operations"}),
      (lisa)-[:REVIEWED {message: "Nils-Erik is reportedly difficult to work with."}]->(nilsE),
      (maya)-[:EMAILED {message: "I have booked a team meeting tomorrow."}]->(nils)
      """
    When executing query:
      """
      MATCH (node)
        SEARCH node IN (
          FULLTEXT INDEX namesAndTeams
          FOR "nils"
          LIMIT 5
        )
        SCORE AS score
      RETURN node.name, score
      """
    Then the result should be, in any order:
      | node.name | score |
      | 'Nils Johansson' | 0.3300700783729553 |
      | 'Nils-Erik Karlsson' | 0.27725890278816223 |

  Scenario: [2] line 213
    Given an empty graph
    And having executed:
      """
      CREATE (nilsE:Employee {name: "Nils-Erik Karlsson", position: "Engineer", team: "Kernel", peerReviews: ['Nils-Erik is difficult to work with.', 'Nils-Erik is often late for work.']}),
      (lisa:Manager {name: "Lisa Danielsson", position: "Engineering manager"}),
      (nils:Employee {name: "Nils Johansson", position: "Engineer", team: "Operations"}),
      (maya:Employee {name: "Maya Tanaka", position: "Senior Engineer", team:"Operations"}),
      (lisa)-[:REVIEWED {message: "Nils-Erik is reportedly difficult to work with."}]->(nilsE),
      (maya)-[:EMAILED {message: "I have booked a team meeting tomorrow."}]->(nils)
      """
    When executing query:
      """
      MATCH ()-[relationship]->()
        SEARCH relationship IN (
          FULLTEXT INDEX communications
          FOR "meeting"
          LIMIT 5
        )
        SCORE AS score
      RETURN type(relationship), relationship.message, score
      """
    Then the result should be, in any order:
      | type(relationship) | relationship.message | score |
      | 'EMAILED' | 'I have booked a team meeting tomorrow.' | 0.3239005506038666 |

  Scenario: [3] line 240
    Given an empty graph
    And having executed:
      """
      CREATE (nilsE:Employee {name: "Nils-Erik Karlsson", position: "Engineer", team: "Kernel", peerReviews: ['Nils-Erik is difficult to work with.', 'Nils-Erik is often late for work.']}),
      (lisa:Manager {name: "Lisa Danielsson", position: "Engineering manager"}),
      (nils:Employee {name: "Nils Johansson", position: "Engineer", team: "Operations"}),
      (maya:Employee {name: "Maya Tanaka", position: "Senior Engineer", team:"Operations"}),
      (lisa)-[:REVIEWED {message: "Nils-Erik is reportedly difficult to work with."}]->(nilsE),
      (maya)-[:EMAILED {message: "I have booked a team meeting tomorrow."}]->(nils)
      """
    When executing query:
      """
      MATCH (node)
        SEARCH node IN (
          FULLTEXT INDEX namesAndTeams
          FOR '"Nils-Erik"'
          LIMIT 5
        )
        SCORE AS score
      RETURN node.name, score
      """
    Then the result should be, in any order:
      | node.name | score |
      | 'Nils-Erik Karlsson' | 0.7588480710983276 |

  Scenario: [4] line 263
    Given an empty graph
    And having executed:
      """
      CREATE (nilsE:Employee {name: "Nils-Erik Karlsson", position: "Engineer", team: "Kernel", peerReviews: ['Nils-Erik is difficult to work with.', 'Nils-Erik is often late for work.']}),
      (lisa:Manager {name: "Lisa Danielsson", position: "Engineering manager"}),
      (nils:Employee {name: "Nils Johansson", position: "Engineer", team: "Operations"}),
      (maya:Employee {name: "Maya Tanaka", position: "Senior Engineer", team:"Operations"}),
      (lisa)-[:REVIEWED {message: "Nils-Erik is reportedly difficult to work with."}]->(nilsE),
      (maya)-[:EMAILED {message: "I have booked a team meeting tomorrow."}]->(nils)
      """
    When executing query:
      """
      MATCH (node)
        SEARCH node IN (
          FULLTEXT INDEX namesAndTeams
          FOR 'nils AND kernel'
          LIMIT 5
        )
        SCORE AS score
      RETURN node.name, node.team, score
      """
    Then the result should be, in any order:
      | node.name | node.team | score |
      | 'Nils-Erik Karlsson' | 'Kernel' | 0.723090410232544 |

  Scenario: [5] line 288
    Given an empty graph
    And having executed:
      """
      CREATE (nilsE:Employee {name: "Nils-Erik Karlsson", position: "Engineer", team: "Kernel", peerReviews: ['Nils-Erik is difficult to work with.', 'Nils-Erik is often late for work.']}),
      (lisa:Manager {name: "Lisa Danielsson", position: "Engineering manager"}),
      (nils:Employee {name: "Nils Johansson", position: "Engineer", team: "Operations"}),
      (maya:Employee {name: "Maya Tanaka", position: "Senior Engineer", team:"Operations"}),
      (lisa)-[:REVIEWED {message: "Nils-Erik is reportedly difficult to work with."}]->(nilsE),
      (maya)-[:EMAILED {message: "I have booked a team meeting tomorrow."}]->(nils)
      """
    When executing query:
      """
      MATCH (node)
        SEARCH node IN (
          FULLTEXT INDEX namesAndTeams
          FOR 'team:"Operations"'
          LIMIT 5
        )
        SCORE AS score
      RETURN node.name, node.team, score
      """
    Then the result should be, in any order:
      | node.name | node.team | score |
      | 'Nils Johansson' | 'Operations' | 0.21363800764083862 |
      | 'Maya Tanaka' | 'Operations' | 0.21363800764083862 |

