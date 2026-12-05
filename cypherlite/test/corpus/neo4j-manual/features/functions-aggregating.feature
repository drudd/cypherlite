Feature: functions_aggregating
  # Aggregating functions (functions/aggregating.adoc)

  Scenario: [1] line 67
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN avg(p.age)
      """
    Then the result should be, in any order:
      | avg(p.age) |
      | 61.8 |

  Scenario: [2] line 93
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      UNWIND [duration('P2DT3H'), duration('PT1H45S')] AS dur
      RETURN avg(dur)
      """
    Then the result should be, in any order:
      | avg(dur) |
      | 'P1DT2H22.5S' |

  Scenario: [3] line 141
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN collect(p.age)
      """
    Then the result should be, in any order:
      | collect(p.age) |
      | [58, 70, 55, 55, 71] |

  Scenario: [4] line 192
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN collect_list(p.age)
      """
    Then the result should be, in any order:
      | collect_list(p.age) |
      | [58, 70, 55, 55, 71] |

  Scenario: [5] line 249
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})-->(x)
      RETURN labels(p), p.age, count(*)
      """
    Then the result should be, in any order:
      | labels(p) | p.age | count(*) |
      | ['Person'] | 58 | 4 |

  Scenario: [6] line 279
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person {name: 'Keanu Reeves'})-[r]->()
      RETURN type(r), count(*)
      """
    Then the result should be, in any order:
      | type(r) | count(*) |
      | 'ACTED_IN' | 1 |
      | 'KNOWS' | 3 |

  Scenario: [7] line 310
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN count(p.age)
      """
    Then the result should be, in any order:
      | count(p.age) |
      | 5 |

  Scenario: [8] line 349
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)-->(friend:Person)-->(friendOfFriend:Person)
      WHERE p.name = 'Keanu Reeves'
      RETURN friendOfFriend.name, count(friendOfFriend), count(ALL friendOfFriend), count(DISTINCT friendOfFriend)
      """
    Then the result should be, in any order:
      | friendOfFriend.name | count(friendOfFriend) | count(ALL friendOfFriend) | count(DISTINCT friendOfFriend) |
      | 'Guy Pearce' | 2 | 2 | 1 |

  Scenario: [9] line 399
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      UNWIND [1, 'a', null, 0.2, 'b', '1', '99'] AS val
      RETURN max(val)
      """
    Then the result should be, in any order:
      | max(val) |
      | 1 |

  Scenario: [10] line 427
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      UNWIND [[1, 'a', 89], [1, 2]] AS val
      RETURN max(val)
      """
    Then the result should be, in any order:
      | max(val) |
      | [1, 2] |

  Scenario: [11] line 453
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN max(p.age)
      """
    Then the result should be, in any order:
      | max(p.age) |
      | 71 |

  Scenario: [12] line 502
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      UNWIND [1, 'a', null, 0.2, 'b', '1', '99'] AS val
      RETURN min(val)
      """
    Then the result should be, in any order:
      | min(val) |
      | '1' |

  Scenario: [13] line 526
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      UNWIND ['d', [1, 2], ['a', 'c', 23]] AS val
      RETURN min(val)
      """
    Then the result should be, in any order:
      | min(val) |
      | ['a', 'c', 23] |

  Scenario: [14] line 552
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN min(p.age)
      """
    Then the result should be, in any order:
      | min(p.age) |
      | 55 |

  Scenario: [15] line 600
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN percentileCont(p.age, 0.4)
      """
    Then the result should be, in any order:
      | percentileCont(p.age, 0.4) |
      | 56.8 |

  Scenario: [16] line 651
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN percentile_cont(p.age, 0.4)
      """
    Then the result should be, in any order:
      | percentile_cont(p.age, 0.4) |
      | 56.8 |

  Scenario: [17] line 700
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN percentileDisc(p.age, 0.5)
      """
    Then the result should be, in any order:
      | percentileDisc(p.age, 0.5) |
      | 58 |

  Scenario: [18] line 751
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN percentile_disc(p.age, 0.5)
      """
    Then the result should be, in any order:
      | percentile_disc(p.age, 0.5) |
      | 58 |

  Scenario: [19] line 800
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      WHERE p.name IN ['Keanu Reeves', 'Liam Neeson', 'Carrie Anne Moss']
      RETURN stDev(p.age)
      """
    Then the result should be, in any order:
      | stDev(p.age) |
      | 7.937253933193772 |

  Scenario: [20] line 852
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      WHERE p.name IN ['Keanu Reeves', 'Liam Neeson', 'Carrie Anne Moss']
      RETURN stdev_samp(p.age)
      """
    Then the result should be, in any order:
      | stdev_samp(p.age) |
      | 7.937253933193772 |

  Scenario: [21] line 902
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      WHERE p.name IN ['Keanu Reeves', 'Liam Neeson', 'Carrie Anne Moss']
      RETURN stDevP(p.age)
      """
    Then the result should be, in any order:
      | stDevP(p.age) |
      | 6.48074069840786 |

  Scenario: [22] line 954
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      WHERE p.name IN ['Keanu Reeves', 'Liam Neeson', 'Carrie Anne Moss']
      RETURN stdev_pop(p.age)
      """
    Then the result should be, in any order:
      | stdev_pop(p.age) |
      | 6.48074069840786 |

  Scenario: [23] line 1003
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN sum(p.age)
      """
    Then the result should be, in any order:
      | sum(p.age) |
      | 309 |

  Scenario: [24] line 1030
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      UNWIND [duration('P2DT3H'), duration('PT1H45S')] AS dur
      RETURN sum(dur)
      """
    Then the result should be, in any order:
      | sum(dur) |
      | 'P2DT4H45S' |

  Scenario: [25] line 1096
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN max(p.age)
      """
    Then the result should be, in any order:
      | max(p.age) |
      | 71 |

  Scenario: [26] line 1117
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN max(p.age) + 1
      """
    Then the result should be, in any order:
      | max(p.age) + 1 |
      | 72 |

  Scenario: [27] line 1140
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person{name:'Keanu Reeves'})-[:KNOWS]-(f:Person)
      RETURN p, p.age - max(f.age)
      """
    Then the query should succeed

  Scenario: [28] line 1163
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person {name:'Keanu Reeves'})-[:KNOWS]-(f:Person)
      RETURN p.age, p.age - max(f.age)
      """
    Then the result should be, in any order:
      | p.age | p.age - max(f.age) |
      | 58 | -13 |

  Scenario: [29] line 1195
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person {name:'Keanu Reeves'})-[:KNOWS]-(f:Person)
      RETURN p.age - max(f.age)
      """
    Then an Error should be raised at any time: *

  Scenario: [30] line 1202
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person {name:'Keanu Reeves'})-[:KNOWS]-(f:Person)
      RETURN p.age + p.age, p.age + p.age - max(f.age)
      """
    Then an Error should be raised at any time: *

  Scenario: [31] line 1219
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name: 'Keanu Reeves', age: 58}),
        (liam:Person {name: 'Liam Neeson', age: 70}),
        (carrie:Person {name: 'Carrie Anne Moss', age: 55}),
        (guy:Person {name: 'Guy Pearce', age: 55}),
        (kathryn:Person {name: 'Kathryn Bigelow', age: 71}),
        (speed:Movie {title: 'Speed'}),
        (keanu)-[:ACTED_IN]->(speed),
        (keanu)-[:KNOWS]->(carrie),
        (keanu)-[:KNOWS]->(liam),
        (keanu)-[:KNOWS]->(kathryn),
        (carrie)-[:KNOWS]->(guy),
        (liam)-[:KNOWS]->(guy)
      """
    When executing query:
      """
      MATCH (p:Person {name:'Keanu Reeves'})-[:KNOWS]-(f:Person)
      WITH p.age + p.age AS groupingKey, f 
      RETURN groupingKey, groupingKey - max(f.age)
      """
    Then the result should be, in any order:
      | groupingKey | groupingKey - max(f.age) |
      | 116 | 45 |

