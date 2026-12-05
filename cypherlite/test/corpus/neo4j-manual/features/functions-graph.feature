Feature: functions_graph
  # Graph functions (functions/graph.adoc)

  Scenario: [1] line 40
    Given an empty graph
    When executing query:
      """
      RETURN graph.names() AS name
      """
    Then the result should be, in any order:
      |  |
      | 'composite.first' |
      | 'composite.second' |
      | 'composite.third' |

  Scenario: [2] line 100
    Given an empty graph
    When executing query:
      """
      UNWIND graph.names() AS name
      RETURN name, graph.propertiesByName(name) AS props
      """
    Then the result should be, in any order:
      |  |  |
      | 'composite.first' | {number: 1, tags: ['A', 'B']} |
      | 'composite.second' | {number: 0, tags: ['A']} |
      | 'composite.third' | {number: 2, tags: ['B', 'C']} |

  Scenario: [3] line 122
    Given an empty graph
    When executing query:
      """
      UNWIND graph.names() AS name
      WITH name, graph.propertiesByName(name) AS props
      WHERE "A" IN props.tags
      CALL () {
        USE graph.byName(name)
        MATCH (n)
        RETURN n
      }
      RETURN n
      """
    Then the query should succeed

  Scenario: [4] line 168
    Given an empty graph
    When executing query:
      """
      UNWIND graph.names() AS graphName
      CALL () {
        USE graph.byName(graphName)
        MATCH (n)
        RETURN n
      }
      RETURN n
      """
    Then the query should succeed

