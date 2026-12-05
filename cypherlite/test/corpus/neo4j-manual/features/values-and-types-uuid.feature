Feature: values_and_types_uuid
  # UUIDs (values-and-types/uuid.adoc)

  Scenario: [1] line 45
    Given an empty graph
    When executing query:
      """
      RETURN uuid("550e8400-e29b-41d4-a716-446655440000") AS uuid
      """
    Then the query should succeed

  Scenario: [2] line 74
    Given an empty graph
    And parameters are:
      | uuidAsString | '550e8400-e29b-41d4-a716-446655440000' |
    When executing query:
      """
      RETURN uuid($uuidAsString) AS uuid
      """
    Then the query should succeed

  Scenario: [3] line 107
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label {uuidProp: uuid("550e8400-e29b-41d4-a716-446655440000")})
      RETURN n.uuidProp AS uuidProp
      """
    Then the query should succeed

  Scenario: [4] line 137
    Given an empty graph
    And parameters are:
      | uuidString | '550e8400-e29b-41d4-a716-446655440000' |
    When executing query:
      """
      CREATE (n:Label {uuidProp: uuid($uuidString)})
      RETURN n.uuidProp AS uuidProp
      """
    Then the query should succeed

