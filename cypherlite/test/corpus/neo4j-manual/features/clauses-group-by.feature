Feature: clauses_group_by
  # GROUP BY (clauses/group-by.adoc)

  Scenario: [1] line 96
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (m:Movie)
      RETURN m.genre AS genre, avg(m.rating) AS averageRating
        GROUP BY genre
      """
    Then the result should be, in any order:
      | genre | averageRating |
      | 'Drama' | 4.225 |
      | 'Action' | 3.5 |
      | 'Horror' | 3.6 |

  Scenario: [2] line 124
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      RETURN p.name AS actor_name, m.genre AS genre, avg(m.rating) AS averageRating
      GROUP BY actor_name, genre
      """
    Then the result should be, in any order:
      | actor_name | genre | averageRating |
      | 'Jessica Chastain' | 'Drama' | 4.225 |
      | 'Jessica Chastain' | 'Action' | 3.5 |
      | 'Jessica Chastain' | 'Horror' | 3.6 |
      | 'James McAvoy' | 'Horror' | 3.6 |
      | 'Eddie Redmayne' | 'Drama' | 4.2 |

  Scenario: [3] line 153
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (m:Movie)
      RETURN collect(m.title) AS movieTitles, avg(m.rating) AS globalAverageRating
        GROUP BY ()
      """
    Then the result should be, in any order:
      | movieTitles | globalAverageRating |
      | ['Miss Sloane', 'Molly\\'s Game', 'X-Men: Dark Phoenix', 'It: Chapter Two', 'Midsommar', 'Armageddon Time', 'The Good Nurse'] | 3.9428571428571426 |

  Scenario: [4] line 180
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      RETURN p.name AS actor_name, m.genre AS genre, m.year AS year, avg(m.rating) AS averageRating
      GROUP BY ALL
      """
    Then the result should be, in any order:
      | actor_name | genre | year | averageRating |
      | 'Jessica Chastain' | 'Drama' | 2016 | 4.5 |
      | 'Jessica Chastain' | 'Drama' | 2017 | 4.4 |
      | 'Jessica Chastain' | 'Action' | 2019 | 3.5 |
      | 'Jessica Chastain' | 'Horror' | 2019 | 3.6 |
      | 'Jessica Chastain' | 'Drama' | 2022 | 4.0 |
      | 'James McAvoy' | 'Horror' | 2019 | 3.6 |
      | 'Eddie Redmayne' | 'Drama' | 2022 | 4.2 |

  Scenario: [5] line 216
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      RETURN p.name AS actor_name, m.genre AS genre, avg(m.rating) AS averageRating
      GROUP BY actor_name, genre
      ORDER BY genre
      """
    Then the result should be, in order:
      | actor_name | genre | averageRating |
      | 'Jessica Chastain' | 'Action' | 3.5 |
      | 'Jessica Chastain' | 'Drama' | 4.225 |
      | 'Eddie Redmayne' | 'Drama' | 4.2 |
      | 'Jessica Chastain' | 'Horror' | 3.6 |
      | 'James McAvoy' | 'Horror' | 3.6 |

  Scenario: [6] line 261
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (m: Movie)
      RETURN m.year AS year, m.rating AS rating
        GROUP BY year, rating
      """
    Then the result should be, in any order:
      | year | rating |
      | 2016 | 4.5 |
      | 2017 | 4.4 |
      | 2019 | 3.5 |
      | 2019 | 3.6 |
      | 2022 | 3.8 |
      | 2022 | 4.2 |

  Scenario: [7] line 290
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (m: Movie)
      LET year = m.year
      RETURN year, m.rating AS rating
        GROUP BY year, rating
      """
    Then the result should be, in any order:
      | year | rating |
      | 2016 | 4.5 |
      | 2017 | 4.4 |
      | 2019 | 3.5 |
      | 2019 | 3.6 |
      | 2022 | 3.8 |
      | 2022 | 4.2 |

  Scenario: [8] line 318
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (m: Movie)
      LET title = m.title
      RETURN m.year AS year, m.rating AS rating
        GROUP BY title, year, rating
      """
    Then the result should be, in any order:
      | year | rating |
      | 2016 | 4.5 |
      | 2017 | 4.4 |
      | 2019 | 3.5 |
      | 2019 | 3.6 |
      | 2019 | 3.6 |
      | 2022 | 3.8 |
      | 2022 | 4.2 |

  Scenario: [9] line 352
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (m:Movie)
      LET title = m.title
      RETURN m.rating AS rating, avg(m.rating) AS avg_rating
      GROUP BY title
      """
    Then an Error should be raised at any time: *

  Scenario: [10] line 376
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (p:Person)-[:ACTED_IN]->(m:Movie)
      RETURN p AS person
      GROUP BY person
      ORDER BY m.year
      """
    Then an Error should be raised at any time: *

  Scenario: [11] line 401
    Given an empty graph
    And having executed:
      """
      CREATE
        (jessica:Person {name: 'Jessica Chastain'}),
        (james:Person {name: 'James McAvoy'}),
        (eddie:Person {name: 'Eddie Redmayne'}),
        (missSloane:Movie {title: 'Miss Sloane', genre: 'Drama', rating: 4.5, year: 2016}),
        (mollysGame:Movie {title: "Molly's Game", genre: 'Drama', rating: 4.4, year: 2017}),
        (darkPhoenix:Movie {title: 'X-Men: Dark Phoenix', genre: 'Action', rating: 3.5, year: 2019}),
        (it2:Movie {title: 'It: Chapter Two', genre: 'Horror', rating: 3.6, year: 2019}),
        (midsommar:Movie {title: 'Midsommar', genre: 'Horror', rating: 3.6, year: 2019}),
        (armageddon:Movie {title: 'Armageddon Time', genre: 'Drama', rating: 3.8, year: 2022}),
        (goodnurse:Movie {title: 'The Good Nurse', genre: 'Drama', rating: 4.2, year: 2022}),
        (jessica)-[:ACTED_IN {role: 'Madeline Elizabeth Sloane'}]->(missSloane),
        (jessica)-[:ACTED_IN {role: 'Molly Bloom'}]->(mollysGame),
        (jessica)-[:ACTED_IN {role: 'Vuk'}]->(darkPhoenix),
        (jessica)-[:ACTED_IN {role: 'Beverly Marsh'}]->(it2),
        (jessica)-[:ACTED_IN {role: 'Maryanne Trump'}]->(armageddon),
        (jessica)-[:ACTED_IN {role: 'Amy Loughren'}]->(goodnurse),
        (james)-[:ACTED_IN {role: 'Bill Denbrough'}]->(it2),
        (eddie)-[:ACTED_IN {role: 'CHarlie Cullen'}]->(goodnurse)
      """
    When executing query:
      """
      MATCH (m)
      RETURN m AS a
      GROUP BY a.year
      """
    Then an Error should be raised at any time: *

