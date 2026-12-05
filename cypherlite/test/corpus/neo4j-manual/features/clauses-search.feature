Feature: clauses_search
  # SEARCH (clauses/search.adoc)

  Scenario: [1] line 170
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [2] line 200
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR [1, 2, 3]
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [3] line 238
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR $snowWhiteEmbedding
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [4] line 268
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (snowWhite:Movie {title: 'Snow White'})
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR snowWhite.embedding
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [5] line 314
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (snowWhite:Movie {title: 'Snow White'})
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR snowWhite.embedding
          LIMIT 4
        ) SCORE AS similarityScore
      RETURN movie.title AS title, similarityScore
      """
    Then the query should succeed

  Scenario: [6] line 356
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie&Favorite)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [7] line 390
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie {releaseDate: date('2013-11-10')})
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [8] line 424
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        WHERE movie.releaseDate > date('1990')
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          LIMIT 4
        )
      RETURN movie.title AS title, movie.releaseDate.year AS year
      """
    Then the query should succeed

  Scenario: [9] line 439
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          LIMIT 4
        )
        WHERE movie.releaseDate > date('1990')
      RETURN movie.title AS title, movie.releaseDate.year AS year
      """
    Then the query should succeed

  Scenario: [10] line 473
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          WHERE movie.releaseDate > date('1990')
          LIMIT 4
        )
      RETURN movie.title AS title, movie.releaseDate.year AS year
      """
    Then the query should succeed

  Scenario: [11] line 517
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          WHERE movie.releaseDate > date('1990')
          LIMIT 4
        )
        WHERE movie.rating > 7.5
      RETURN movie.title AS title, movie.releaseDate.year AS year, movie.rating AS rating
      """
    Then the query should succeed

  Scenario: [12] line 559
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          WHERE movie.releaseDate > date('1948') AND date('2010') > movie.releaseDate
          LIMIT 4
        )
      RETURN movie.title AS title, movie.releaseDate.year AS year
      """
    Then the query should succeed

  Scenario: [13] line 595
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (snowWhite:Movie {title:"Snow White"})
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR snowWhite.embedding
          WHERE movie.releaseDate < date('2000') AND movie.rating >= snowWhite.rating
          LIMIT 4
        )
      RETURN movie.title AS title, movie.releaseDate.year AS year, movie.rating AS rating
      """
    Then the query should succeed

  Scenario: [14] line 635
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          WHERE movie.rating IN [7.4, 7.7, 8.5]
          LIMIT 4
        )
      RETURN movie.title AS title, movie.rating AS rating
      """
    Then the query should succeed

  Scenario: [15] line 673
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (m: Movie {name: "Snow White"})
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          WHERE m.rating > 8
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then an Error should be raised at any time: *

  Scenario: [16] line 701
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          WHERE movie.rating > 8 AND movie.title > "L"
          LIMIT 4
        )
      RETURN movie.title AS title, movie.rating AS rating
      """
    Then an Error should be raised at any time: *

  Scenario: [17] line 732
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2], 2, INTEGER)
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then an Error should be raised at any time: *

  Scenario: [18] line 764
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (snowWhite:Movie {title: 'Snow White'})
      MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR snowWhite.prop
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [19] line 791
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (snowWhite:Movie {title: 'Snow White'})
      OPTIONAL MATCH (movie:Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR snowWhite.prop
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then the query should succeed

  Scenario: [20] line 821
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
      MATCH (m: Movie {name: 'Snow White'})
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR m.embedding
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then an Error should be raised at any time: *

  Scenario: [21] line 846
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
    When executing query:
      """
      MATCH (movie:Movie)
        SEARCH node IN (
          VECTOR INDEX moviePlots
          FOR vector([1, 2, 3], 3, INTEGER)
          LIMIT 4
        )
      RETURN movie.title AS title
      """
    Then an Error should be raised at any time: *

  Scenario: [22] line 915
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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

  Scenario: [23] line 941
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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
          FOR 'Nils'
          SKIP 1
          LIMIT 1
        )
      RETURN node.name AS name,
             node.team AS team
      """
    Then the result should be, in any order:
      | name | team |
      | 'Nils-Erik Karlsson' | 'Kernel' |

  Scenario: [24] line 970
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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
      | 'EMAILED' | 'I have booked a team meeting tomorrow.' | 0.30376967787742615 |

  Scenario: [25] line 998
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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

  Scenario: [26] line 1023
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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

  Scenario: [27] line 1050
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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

  Scenario: [28] line 1083
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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
          FULLTEXT INDEX reviews
          FOR 'late'
          LIMIT 5
        )
        SCORE AS score
      RETURN node.name, node.peerReviews, score
      """
    Then the query should succeed

  Scenario: [29] line 1111
    Given an empty graph
    And having executed:
      """
      CREATE (:Movie {title: 'Aladdin', releaseDate: date('1992-11-08'), rating: 8.0}),
             (:Movie {title: 'Cinderella', embedding: vector([1, 3, 4], 3, INTEGER), releaseDate: date('1950-02-15'), rating: 7.3}),
             (:Movie:Favorite {title: 'Frozen', embedding: [1, 3, 3], releaseDate: date('2013-11-10'), rating: 7.4}),
             (:Movie {title: 'Lilo & Stitch', embedding: vector([1, 1, 3], 3, INTEGER), releaseDate: date('2002-06-16'), rating: 7.4}),
             (:Movie:Favorite {title: 'Lion King', embedding: vector([2, 5, 2], 3, INTEGER), releaseDate: date('1994-06-12'), rating: 8.5}),
             (:Movie:Favorite {title: 'Mulan', embedding: [2, 3, 3], releaseDate: date('1998-06-05'), rating: 7.7}),
             (:Movie {title: 'Snow White', embedding: vector([1, 2, 3], 3, INTEGER), releaseDate: date('1937-12-21'), rating: 7.6})
      """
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
          FOR "reportedly" WITH ANALYZER "english"
          LIMIT 5
        )
        SCORE AS score
      RETURN type(relationship), relationship.message, score
      """
    Then the result should be, in any order:
      | type(relationship) | relationship.message | score |
      | 'REVIEWED' | 'Nils-Erik is reportedly difficult to work with.' | 0.3272368609905243 |

