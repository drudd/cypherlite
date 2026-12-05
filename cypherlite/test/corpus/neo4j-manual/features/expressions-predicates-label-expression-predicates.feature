Feature: expressions_predicates_label_expression_predicates
  # Label expression predicates (expressions/predicates/label-expression-predicates.adoc)

  Scenario: [1] line 22
    Given an empty graph
    When executing query:
      """
      CREATE (alice:Person&Manager {name:'Alice', age: 65, skills: ['Java', 'Python']}),
             (cecil:Person&Developer {name: 'Cecil', age: 25, skills: ['Java', 'Python']}),
             (cecilia:Person&Developer {name: 'Cecilia', age: 31, skills: ['JavaScript', 'TypeScript']}),
             (charlie:Person&Engineer {name: 'Charlie', age: 61, skills: ['C++', 'Python']}),
             (daniel:Person&Director {name: 'Daniel', age: 39, skills: ['JavaScript', 'Slides']}),
             (eskil:Person&CEO {name: 'Eskil', age: 39, skills: ['Slides', 'ChatGPT']}),

             (cecil)-[:WORKS_FOR]->(alice),
             (cecilia)-[:WORKS_FOR]->(alice),
             (charlie)-[:WORKS_FOR]->(daniel),
             (alice)-[:REPORTS_TO]->(daniel),
             (daniel)-[:REPORTS_TO]->(eskil)
      """
    Then the query should succeed

  Scenario: [2] line 55
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.name AS name, p:Manager AS isManager
      """
    Then the result should be, in any order:
      | name | isManager |
      | 'Alice' | true |
      | 'Cecil' | false |
      | 'Cecilia' | false |
      | 'Charlie' | false |
      | 'Daniel' | false |
      | 'Eskil' | false |

  Scenario: [3] line 79
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.name AS name,
             p:Manager|Director|CEO AS isManager
      """
    Then the result should be, in any order:
      | name | isManager |
      | 'Alice' | true |
      | 'Cecil' | false |
      | 'Cecilia' | false |
      | 'Charlie' | false |
      | 'Daniel' | true |
      | 'Eskil' | true |

  Scenario: [4] line 102
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)-[r]->(m)
      RETURN p.name AS name,
             m:!CEO AS doesNotWorkDirectlyForTheCEO
      """
    Then the result should be, in any order:
      | name | doesNotWorkDirectlyForTheCEO |
      | 'Alice' | true |
      | 'Cecil' | true |
      | 'Cecilia' | true |
      | 'Charlie' | true |
      | 'Daniel' | false |

  Scenario: [5] line 124
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      OPTIONAL MATCH (p)-[r]->(m)
      RETURN p.name AS name,
             m:!CEO AS doesNotWorkDirectlyForTheCEO
      """
    Then the result should be, in any order:
      | name | doesNotWorkDirectlyForTheCEO |
      | 'Alice' | true |
      | 'Cecil' | true |
      | 'Cecilia' | true |
      | 'Charlie' | true |
      | 'Daniel' | false |
      | 'Eskil' | null |

  Scenario: [6] line 148
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      OPTIONAL MATCH (p)-[r]->(m)
      RETURN p.name AS name,
             coalesce(m:!CEO, false) AS doesNotWorkDirectlyForTheCEO
      """
    Then the result should be, in any order:
      | name | doesNotWorkDirectlyForTheCEO |
      | 'Alice' | true |
      | 'Cecil' | true |
      | 'Cecilia' | true |
      | 'Charlie' | true |
      | 'Daniel' | false |
      | 'Eskil' | false |

  Scenario: [7] line 176
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)-[r]->()
      RETURN p.name AS name,
             r:WORKS_FOR AS isNotManager
      """
    Then the result should be, in any order:
      | name | isNotManager |
      | 'Alice' | false |
      | 'Cecil' | true |
      | 'Cecilia' | true |
      | 'Charlie' | true |
      | 'Daniel' | false |

  Scenario: [8] line 201
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      OPTIONAL MATCH ()-[r]->(p)
      RETURN DISTINCT
        p.name AS name,
        coalesce(r:WORKS_FOR|REPORTS_TO, false) AS hasReports
      """
    Then the result should be, in any order:
      | name | hasReports |
      | 'Alice' | true |
      | 'Cecil' | false |
      | 'Cecilia' | false |
      | 'Charlie' | false |
      | 'Daniel' | true |
      | 'Eskil' | true |

  Scenario: [9] line 233
    Given an empty graph
    When executing query:
      """
      MATCH ()-[r]->(p:Person)
      UNWIND labels(p) AS label
      FILTER label <> "Person"
      RETURN COLLECT(label) AS managerLabels
      NEXT
      MATCH (p)
      RETURN p.name AS name, p:$any(managerLabels) AS isManager
      """
    Then the result should be, in any order:
      | name | isManager |
      | 'Alice' | true |
      | 'Cecil' | false |
      | 'Cecilia' | false |
      | 'Charlie' | false |
      | 'Daniel' | true |
      | 'Eskil' | true |

  Scenario: [10] line 290
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.name AS name, p IS LABELED Manager AS isManager
      """
    Then the result should be, in any order:
      | name | isManager |
      | 'Alice' | true |
      | 'Cecil' | false |
      | 'Cecilia' | false |
      | 'Charlie' | false |
      | 'Daniel' | false |
      | 'Eskil' | false |

  Scenario: [11] line 312
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.name AS name,
             CASE p
               WHEN IS LABELED CEO THEN 'executive'
               WHEN IS LABELED Manager|Director THEN 'lead'
               ELSE 'ic'
             END AS role
      ORDER BY name
      """
    Then the result should be, in order:
      | name | role |
      | 'Alice' | 'lead' |
      | 'Cecil' | 'ic' |
      | 'Cecilia' | 'ic' |
      | 'Charlie' | 'ic' |
      | 'Daniel' | 'lead' |
      | 'Eskil' | 'executive' |

