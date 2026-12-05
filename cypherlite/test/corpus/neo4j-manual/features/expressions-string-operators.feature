Feature: expressions_string_operators
  # String concatenation operators (expressions/string-operators.adoc)

  Scenario: [1] line 18
    Given an empty graph
    When executing query:
      """
      RETURN 'The number is: ' + 42 AS result
      """
    Then the result should be, in any order:
      | result |
      | 'The number is: 42' |

  Scenario: [2] line 42
    Given an empty graph
    When executing query:
      """
      RETURN 'Neo' || '4j' AS result1,
             'Neo' + '4j' AS result2
      """
    Then the result should be, in any order:
      | result1 | result2 |
      | 'Neo4j' | 'Neo4j' |

  Scenario: [3] line 62
    Given an empty graph
    When executing query:
      """
      RETURN 'The number is: ' || toString(42) AS result
      """
    Then the result should be, in any order:
      | result |
      | 'The number is: 42' |

  Scenario: [4] line 81
    Given an empty graph
    When executing query:
      """
      RETURN 'Alpha' || 'Beta' AS result1, 
             'Alpha' || ' ' || 'Beta' AS result2
      """
    Then the result should be, in any order:
      | result1 | result2 |
      | 'AlphaBeta' | 'Alpha Beta' |

  Scenario: [5] line 100
    Given an empty graph
    When executing query:
      """
      CREATE (p:Person {firstName: 'Keanu', lastName: 'Reeves'})
      SET p.fullName = p.firstName || ' ' || p.lastName
      RETURN p.fullName AS fullName
      """
    Then the result should be, in any order:
      | fullName |
      | 'Keanu Reeves' |

  Scenario: [6] line 119
    Given an empty graph
    When executing query:
      """
      RETURN 'Hello' || ', ' || 'World' AS result
      """
    Then the result should be, in any order:
      | result |
      | 'Hello, World' |

  Scenario: [7] line 136
    Given an empty graph
    When executing query:
      """
      RETURN 'My favorite fruits are: ' || 'apples' || ', ' || 'bananas' || ', and ' || 'oranges' || '.' AS result
      """
    Then the result should be, in any order:
      | result |
      | 'My favorite fruits are: apples, bananas, and oranges.' |

  Scenario: [8] line 159
    Given an empty graph
    When executing query:
      """
      WITH ['Neo', '4j'] AS list
      RETURN reduce(acc = '', item IN list| acc || item) AS result
      """
    Then the result should be, in any order:
      | result |
      | 'Neo4j' |

  Scenario: [9] line 180
    Given an empty graph
    When executing query:
      """
      WITH ['Apples', 'Bananas', 'Oranges'] AS list
      RETURN 'My favorite fruits are: ' || reduce(acc = head(list), item IN tail(list) | acc || ', ' || item) || '.' AS result
      """
    Then the result should be, in any order:
      | result |
      | 'My favorite fruits are: Apples, Bananas, Oranges.' |

  Scenario: [10] line 204
    Given an empty graph
    When executing query:
      """
      WITH ['Apples', null, 'Bananas', null, 'Oranges', null] AS list
      RETURN 'My favorite fruits are: ' || reduce(acc = head(list), item IN tail(list) | acc || coalesce(', ' || item, '')) || '.' AS result
      """
    Then the result should be, in any order:
      | result |
      | 'My favorite fruits are: Apples, Bananas, Oranges.' |

  Scenario: [11] line 225
    Given an empty graph
    When executing query:
      """
      UNWIND [['Apples', 'Bananas', 'Oranges'], ['Pears'], []] AS list 
      RETURN 'My favorite fruits are: ' || coalesce(reduce(acc = head(list), item IN tail(list) | acc || ', ' || item), 'none') || '.' AS result
      """
    Then the result should be, in any order:
      | result |
      | 'My favorite fruits are: Apples, Bananas, Oranges.' |
      | 'My favorite fruits are: Pears.' |
      | 'My favorite fruits are: none.' |

  Scenario: [12] line 247
    Given an empty graph
    When executing query:
      """
      WITH ['Apples', 'Bananas', 'Oranges'] AS list 
      RETURN [item IN list | 'Eat more ' || item || '!'] AS result
      """
    Then the result should be, in any order:
      | result |
      | ['Eat more Apples!', 'Eat more Bananas!', 'Eat more Oranges!'] |

