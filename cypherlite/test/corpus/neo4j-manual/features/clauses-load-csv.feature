Feature: clauses_load_csv
  # LOAD CSV (clauses/load-csv.adoc)

  Scenario: [1] line 10
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'https://data.neo4j.com/bands/artists.csv' // <1>
      AS row  // <2>
      MERGE (:Artist {name: row[1], year: toInteger(row[2])})  // <3>
      """
    Then the query should succeed

  Scenario: [2] line 51
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'file:///artists.csv' AS row
      MERGE (a:Artist {name: row[1], year: toInteger(row[2])})
      RETURN a.name, a.year
      """
    Then the query should succeed

  Scenario: [3] line 119
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'https://data.neo4j.com/bands/artists.csv' AS row
      MERGE (a:Artist {name: row[1], year: toInteger(row[2])})
      RETURN a.name, a.year
      """
    Then the query should succeed

  Scenario: [4] line 327
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///bands-with-headers.csv' AS line
      MERGE (n:$(line.Label) {name: line.Name})
      RETURN n AS bandNodes
      """
    Then the query should succeed

  Scenario: [5] line 484
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)-[:ACTED_IN]->()
      WITH DISTINCT p
      SET p:Actor
      """
    Then the query should succeed

  Scenario: [6] line 521
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/persons.csv' AS row
      MERGE (p:Person {tmdbId: toInteger(row.person_tmdbId)})
      SET p.name = row.name, p.born = date(row.born)
      RETURN
        p.name AS name,
        p.tmdbId AS tmdbId,
        p.born AS born
      LIMIT 5
      """
    Then the query should succeed

  Scenario: [7] line 575
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///companies.csv' AS row
      FILTER row.Id IS NOT NULL
      MERGE (c:Company {id: row.Id})
      """
    Then the query should succeed

  Scenario: [8] line 583
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///companies.csv' AS row
      FILTER row.Id IS NOT NULL
      MERGE (c:Company {id: row.Id, hqLocation: coalesce(row.Location, "Unknown")})
      """
    Then the query should succeed

  Scenario: [9] line 591
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///companies.csv' AS row
      FILTER row.Id IS NOT NULL
      MERGE (c:Company {id: row.Id})
      SET c.email = nullIf(trim(row.Email), "")
      """
    Then the query should succeed

  Scenario: [10] line 627
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/movies.csv' AS row
      MERGE (m:Movie {id: toInteger(row.movieId)})
      SET 
          m.title = row.title,
          m.imdbId = toInteger(row.movie_imdbId),
          m.languages = split(row.languages, '|'), 
          m.genres = split(row.genres, '|')
      RETURN
        m.title AS title,
        m.imdbId AS imdbId,
        m.languages AS languages,
        m.genres AS genres
      LIMIT 5
      """
    Then the query should succeed

  Scenario: [11] line 716
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/persons.csv' AS row
      CALL (row) {
        MERGE (p:Person {tmdbId: row.person_tmdbId})
        SET p.name = row.name, p.born = row.born
      } IN TRANSACTIONS OF 200 ROWS
      """
    Then the query should succeed

  Scenario: [12] line 760
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'file:///artists.csv' AS row
      RETURN linenumber() AS number, row
      """
    Then the query should succeed

  Scenario: [13] line 797
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'file:///artists.csv' AS row
      RETURN DISTINCT file() AS path
      """
    Then the query should succeed

  Scenario: [14] line 850
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'file:///artists-with-headers.csv' AS row
      MERGE (a:Artist {name: row.Name, year: toInteger(row.Year)})
      RETURN
        a.name AS name,
        a.year AS year
      """
    Then the query should succeed

  Scenario: [15] line 895
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'file:///artists-fieldterminator.csv' AS row FIELDTERMINATOR ';'
      MERGE (:Artist {name: row[1], year: toInteger(row[2])})
      """
    Then the query should succeed

  Scenario: [16] line 932
    Given an empty graph
    When executing query:
      """
      LOAD CSV FROM 'file:///artists-with-escaped-quotes.csv' AS row
      MERGE (a:Artist {id: toInteger(row[0]), name: row[1], year: toInteger(row[2])})
      RETURN
        a.id AS id,
        a.name AS name,
        a.year AS year,
        size(a.name) AS size
      """
    Then the query should succeed

  Scenario: [17] line 981
    Given an empty graph
    When executing query:
      """
      // Assert correct line count
      LOAD CSV FROM 'https://data.neo4j.com/importing-cypher/persons.csv' AS line
      RETURN count(*)
      """
    Then the query should succeed

  Scenario: [18] line 999
    Given an empty graph
    When executing query:
      """
      // Check first 5 line-sample with header-mapping
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/persons.csv' AS line
      RETURN line.person_tmdbId, line.name
      LIMIT 5
      """
    Then the query should succeed

  Scenario: [19] line 1061
    Given an empty graph
    When executing query:
      """
      LOAD CSV WITH HEADERS FROM 'https://data.neo4j.com/importing-cypher/books.csv' AS row
      MERGE (b:Book {id: row.id})
      SET b.title = row.title
      MERGE (a:Author {name: row.author})
      MERGE (a)-[:WROTE]->(b)
      """
    Then the query should succeed

