Feature: functions_uuid
  # UUID functions (functions/uuid.adoc)

  Scenario: [1] line 52
    Given an empty graph
    When executing query:
      """
      RETURN uuid() AS randomUUID
      """
    Then the query should succeed

  Scenario: [2] line 75
    Given an empty graph
    When executing query:
      """
      RETURN uuid("550e8400-e29b-41d4-a716-446655440000") AS uuid
      """
    Then the query should succeed

  Scenario: [3] line 98
    Given an empty graph
    When executing query:
      """
      RETURN uuid(42, 42) AS uuid
      """
    Then the query should succeed

  Scenario: [4] line 120
    Given an empty graph
    When executing query:
      """
      RETURN uuid(null) AS nullUUIDValue,
             uuid(42, null) AS nullMostSigBits,
             uuid(null, 42) AS nullLeastSigBits,
             uuid(null, null) AS nullMostLeastSigBits
      """
    Then the result should be, in any order:
      | nullUUIDValue | nullMostSigBits | nullLeastSigBits | nullMostLeastSigBits |
      | null | null | null | null |

  Scenario: [5] line 163
    Given an empty graph
    When executing query:
      """
      WITH uuid("550e8400-e29b-41d4-a716-446655440000") AS uuid
      RETURN uuid.leastSignificantBits(uuid) AS leastSignificantBits
      """
    Then the result should be, in any order:
      | leastSignificantBits |
      | -6406858213580079104 |

  Scenario: [6] line 201
    Given an empty graph
    When executing query:
      """
      WITH uuid("550e8400-e29b-41d4-a716-446655440000") AS uuid
      RETURN uuid.mostSignificantBits(uuid) AS mostSignificantBits
      """
    Then the result should be, in any order:
      | mostSignificantBits |
      | 6128981282234515924 |

