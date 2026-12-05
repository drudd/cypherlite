Feature: values_and_types_ordering_equality_comparison
  # Equality, ordering, and comparison of value types (values-and-types/ordering-equality-comparison.adoc)

  Scenario: [1] line 79
    Given an empty graph
    When executing query:
      """
      WITH [42, "hello", null, true, {name: "Alice"}, [1, 2, 3], date("2024-02-10")] AS v
      UNWIND v AS values
      RETURN values
      ORDER BY values
      """
    Then the result should be, in order:
      | values |
      | {name: 'Alice'} |
      | [1, 2, 3] |
      | '2024-02-10' |
      | 'hello' |
      | true |
      | 42 |
      | null |

