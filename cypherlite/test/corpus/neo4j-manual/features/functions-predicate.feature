Feature: functions_predicate
  # Predicate functions (functions/predicate.adoc)

  Scenario: [1] line 67
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH p = (a:Person {name: 'Keanu Reeves'})-[]-{2,}()
      WHERE all(x IN nodes(p) WHERE x.age < 60)
      RETURN [n IN nodes(p) | n.name] AS actorsList
      """
    Then the result should be, in any order:
      | actorsList |
      | ['Keanu Reeves', 'Carrie Anne Moss', 'Guy Pearce'] |

  Scenario: [2] line 88
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      WITH [] as emptyList
      RETURN all(i in emptyList WHERE true) as allTrue, all(i in emptyList WHERE false) as allFalse
      """
    Then the result should be, in any order:
      | allTrue | allFalse |
      | true | true |

  Scenario: [3] line 148
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (s) (()-[:KNOWS]-(n)){3}
      WHERE allReduce(
        acc = s.age,
        node IN n | acc + node.age,
        acc < 230
      )
      RETURN [i IN [s] + n | i.name || " (" + toString(i.age) || ")"] AS ageSequence,
            reduce(acc = 0, node IN [s] + n | acc + node.age) AS aggregatedAges
      ORDER BY aggregatedAges
      """
    Then the result should be, in order:
      | ageSequence | aggregatedAges |
      | ['Carrie Anne Moss (55)', 'Keanu Reeves (58)', 'Kathryn Bigelow (71)', 'Jessica Chastain (45)'] | 229 |
      | ['Jessica Chastain (45)', 'Kathryn Bigelow (71)', 'Keanu Reeves (58)', 'Carrie Anne Moss (55)'] | 229 |

  Scenario: [4] line 177
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH path = ()-[r:KNOWS]-{3,}()
      WHERE allReduce(
        span = {},
        rel IN r | { previous: span.current, current: rel.since },
        (span.previous IS NULL OR span.previous < span.current) AND span.current > 2000
      )
      LET people = nodes(path)
      RETURN [actor IN people | actor.name] AS connectedActors,
             [rel IN r | rel.since] AS sinceYears
      ORDER BY sinceYears
      """
    Then the result should be, in order:
      | connectedActors | sinceYears |
      | ['Liam Neeson', 'Keanu Reeves', 'Kathryn Bigelow', 'Jessica Chastain'] | [2005, 2010, 2012] |

  Scenario: [5] line 228
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH p = (n:Person {name: 'Keanu Reeves'})-[:KNOWS]-{3}()
      WHERE any(rel IN relationships(p) WHERE rel.since < 2000)
      RETURN [person IN nodes(p) | person.name] AS connectedActors,
             [rel IN relationships(p) | rel.since] AS sinceYears
      """
    Then the result should be, in any order:
      | connectedActors | sinceYears |
      | ['Keanu Reeves', 'Carrie Anne Moss', 'Guy Pearce', 'Liam Neeson'] | [1999, 2008, 2009] |

  Scenario: [6] line 249
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      WITH [] as emptyList
      RETURN any(i IN emptyList WHERE true) as anyTrue, any(i IN emptyList WHERE false) as anyFalse
      """
    Then the result should be, in any order:
      | anyTrue | anyFalse |
      | false | false |

  Scenario: [7] line 295
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (p:Person)
      RETURN p.name AS name,
             exists((p)-[:ACTED_IN]->()) AS has_acted_in_rel
      """
    Then the result should be, in any order:
      | name | has_acted_in_rel |
      | 'Carrie Anne Moss' | true |
      | 'Keanu Reeves' | true |
      | 'Liam Neeson' | false |
      | 'Guy Pearce' | false |
      | 'Kathryn Bigelow' | false |
      | 'Jessica Chastain' | false |

  Scenario: [8] line 345
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (p:Person)
      WHERE NOT isEmpty(p.nationality)
      RETURN p.name, p.nationality
      """
    Then the result should be, in any order:
      | p.name | p.nationality |
      | 'Keanu Reeves' | 'Canadian' |
      | 'Carrie Anne Moss' | 'American' |
      | 'Liam Neeson' | 'Northern Irish' |
      | 'Guy Pearce' | 'Australian' |
      | 'Kathryn Bigelow' | 'American' |

  Scenario: [9] line 373
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (n)
      WHERE isEmpty(properties(n))
      RETURN n
      """
    Then the query should succeed

  Scenario: [10] line 394
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH (p:Person)
      WHERE isEmpty(p.address)
      RETURN p.name AS name
      """
    Then the result should be, in any order:
      | name |
      | 'Jessica Chastain' |

  Scenario: [11] line 450
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH p = (n:Person {name: 'Keanu Reeves'})-[]-{2}()
      WHERE none(x IN nodes(p) WHERE x.age > 60)
      RETURN [x IN nodes(p) | x.name] AS connectedActors
      """
    Then the result should be, in any order:
      | connectedActors |
      | ['Keanu Reeves', 'Carrie Anne Moss', 'Guy Pearce'] |

  Scenario: [12] line 471
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      WITH [] as emptyList
      RETURN none(i IN emptyList WHERE true) as noneTrue, none(i IN emptyList WHERE false) as noneFalse
      """
    Then the result should be, in any order:
      | noneTrue | noneFalse |
      | true | true |

  Scenario: [13] line 516
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      MATCH p = (n:Person {name: 'Keanu Reeves'})-[:KNOWS]-+(b)
      WHERE single(x IN [b] WHERE x.nationality = 'Northern Irish')
      RETURN [person IN nodes(p) | person.name + " (" + person.nationality + ")"] AS northernIrishPaths
      ORDER BY length(p)
      """
    Then the result should be, in order:
      | northernIrishPaths |
      | ['Keanu Reeves (Canadian)', 'Liam Neeson (Northern Irish)'] |
      | ['Keanu Reeves (Canadian)', 'Carrie Anne Moss (American)', 'Guy Pearce (Australian)', 'Liam Neeson (Northern Irish)'] |

  Scenario: [14] line 537
    Given an empty graph
    And having executed:
      """
      CREATE
        (keanu:Person {name:'Keanu Reeves', age:58, nationality:'Canadian'}),
        (carrie:Person {name:'Carrie Anne Moss', age:55, nationality:'American'}),
        (liam:Person {name:'Liam Neeson', age:70, nationality:'Northern Irish'}),
        (guy:Person {name:'Guy Pearce', age:55, nationality:'Australian'}),
        (kathryn:Person {name:'Kathryn Bigelow', age:71, nationality:'American'}),
        (jessica:Person {name:'Jessica Chastain', age:45, address:''}),
        (theMatrix:Movie {title:'The Matrix'}),
        (keanu)-[:KNOWS {since: 1999}]->(carrie),
        (keanu)-[:KNOWS {since: 2005}]->(liam),
        (keanu)-[:KNOWS {since: 2010}]->(kathryn),
        (kathryn)-[:KNOWS {since: 2012}]->(jessica),
        (carrie)-[:KNOWS {since: 2008}]->(guy),
        (liam)-[:KNOWS {since: 2009}]->(guy),
        (keanu)-[:ACTED_IN]->(theMatrix),
        (carrie)-[:ACTED_IN]->(theMatrix)
      """
    When executing query:
      """
      WITH [] as emptyList
      RETURN single(i IN emptyList WHERE true) as singleTrue, single(i IN emptyList WHERE false) as singleFalse
      """
    Then the result should be, in any order:
      | singleTrue | singleFalse |
      | false | false |

