Feature: values_and_types_lists
  # Lists (values-and-types/lists.adoc)

  Scenario: [1] line 20
    Given an empty graph
    When executing query:
      """
      RETURN [0, 1, 2, 3, 4, 5, 6, 7, 8, 9] AS list
      """
    Then the result should be, in any order:
      |  |
      | [0, 1, 2, 3, 4, 5, 6, 7, 8, 9] |

  Scenario: [2] line 36
    Given an empty graph
    When executing query:
      """
      RETURN [0, "hello", 3.14, null] AS list
      """
    Then the result should be, in any order:
      |  |
      | [0, 'hello', 3.14, null] |

  Scenario: [3] line 59
    Given an empty graph
    When executing query:
      """
      WITH [5,1,7] AS list
      RETURN list[2]
      """
    Then the result should be, in any order:
      |  |
      | 7 |

  Scenario: [4] line 80
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[3] AS element
      """
    Then the result should be, in any order:
      |  |
      | 3 |

  Scenario: [5] line 96
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[-3] AS element
      """
    Then the result should be, in any order:
      |  |
      | 8 |

  Scenario: [6] line 113
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[0..3] AS list
      """
    Then the result should be, in any order:
      |  |
      | [0, 1, 2] |

  Scenario: [7] line 127
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[0..-5] AS list
      """
    Then the result should be, in any order:
      |  |
      | [0, 1, 2, 3, 4, 5] |

  Scenario: [8] line 141
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[-5..] AS list
      """
    Then the result should be, in any order:
      |  |
      | [6, 7, 8, 9, 10] |

  Scenario: [9] line 155
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[..4] AS list
      """
    Then the result should be, in any order:
      |  |
      | [0, 1, 2, 3] |

  Scenario: [10] line 171
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[15] AS list
      """
    Then the result should be, in any order:
      |  |
      | null |

  Scenario: [11] line 185
    Given an empty graph
    When executing query:
      """
      RETURN range(0, 10)[5..15] AS list
      """
    Then the result should be, in any order:
      |  |
      | [5, 6, 7, 8, 9, 10] |

  Scenario: [12] line 201
    Given an empty graph
    When executing query:
      """
      RETURN size(range(0, 10)[0..3]) AS list
      """
    Then the result should be, in any order:
      |  |
      | 3 |

  Scenario: [13] line 220
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.listProperty = [1, 2, 3]
      RETURN n.listProperty AS homogenousListProperty
      """
    Then the result should be, in any order:
      | homogenousListProperty |
      | [1, 2, 3] |

  Scenario: [14] line 240
    Given an empty graph
    When executing query:
      """
      CREATE (n:Label)
      SET n.listProperty = [1, "hello", .45, date()]
      RETURN n.listProperty AS heterogenousListProperty
      """
    Then an Error should be raised at any time: *

