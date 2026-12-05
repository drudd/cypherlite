Feature: appendix_gql_conformance_index
  # GQL conformance (appendix/gql-conformance/index.adoc)

  Scenario: [1] line 16
    Given an empty graph
    When executing query:
      """
      MATCH (a:Actor)-[:ACTED_IN]->(m:Movie)
      WHERE a.name = 'Tom Hanks'
      RETURN m.title
      """
    Then the query should succeed

