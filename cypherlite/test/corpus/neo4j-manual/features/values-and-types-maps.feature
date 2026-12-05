Feature: values_and_types_maps
  # Maps (values-and-types/maps.adoc)

  Scenario: [1] line 25
    Given an empty graph
    When executing query:
      """
      RETURN {key: 'Value', listKey: [{inner: 'Map1'}, {inner: 'Map2'}]} AS map
      """
    Then the query should succeed

