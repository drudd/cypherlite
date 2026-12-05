Feature: planning_and_tuning_runtimes_reference
  # Parallel runtime: reference (planning-and-tuning/runtimes/reference.adoc)

  Scenario: [1] line 18
    Given an empty graph
    When executing query:
      """
      CYPHER runtime=parallel
      CREATE (:Person)
      """
    Then the query should succeed

  Scenario: [2] line 49
    Given an empty graph
    When executing query:
      """
      CYPHER runtime = parallel
      RETURN 42
      """
    Then the query should succeed

