Feature: indexes_search_indexes_vector_indexes
  # Vector indexes (indexes/search-indexes/vector-indexes.adoc)

  Scenario: [1] line 342
    Given an empty graph
    When executing query:
      """
      MATCH (m:Movie {title: 'Godfather, The'})
      MATCH (movie: Movie)
        SEARCH movie IN (
          VECTOR INDEX moviePlots
          FOR m.embedding
          LIMIT 5
        ) SCORE AS score
      RETURN movie.title AS title, movie.plot AS plot, score
      """
    Then the query should succeed

  Scenario: [2] line 390
    Given an empty graph
    When executing query:
      """
      MATCH (m:Movie {title: 'Godfather, The'})
      CALL db.index.vector.queryNodes('moviePlots', 5, m.embedding)
      YIELD node AS movie, score
      RETURN movie.title AS title, movie.plot AS plot, score
      """
    Then the query should succeed

