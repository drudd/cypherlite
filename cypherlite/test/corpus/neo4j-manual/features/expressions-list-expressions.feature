Feature: expressions_list_expressions
  # List expressions (expressions/list-expressions.adoc)

  Scenario: [1] line 20
    Given an empty graph
    When executing query:
      """
      CREATE (alice:Person {name:'Alice', age: 65, role: 'Project manager', skills: ['Java', 'Python']}),
             (cecil:Person {name: 'Cecil', age: 25, role: 'Software developer', skills: ['Java', 'Python']}),
             (cecilia:Person {name: 'Cecilia', age: 31, role: 'Software developer', skills: ['JavaScript', 'TypeScript']}),  
             (charlie:Person {name: 'Charlie', age: 61, role: 'Security engineer', skills: ['C++', 'Python']}),
             (daniel:Person {name: 'Daniel', age: 39, role: 'Director', skills: ['Ruby', 'Go']}),  
             (eskil:Person {name: 'Eskil', age: 39, role: 'CEO', skills: ['Java', 'C++', 'Python']}),  

             (cecil)-[:WORKS_FOR]->(alice),
             (cecilia)-[:WORKS_FOR]->(alice),
             (charlie)-[:WORKS_FOR]->(daniel),
             (alice)-[:WORKS_FOR]->(daniel),
             (daniel)-[:WORKS_FOR]->(eskil)
      """
    Then the query should succeed

  Scenario: [2] line 46
    Given an empty graph
    When executing query:
      """
      WITH [1, 2, 3, 4] AS list
      RETURN list[0] AS firstElement,
             list[2] AS thirdElement,
             list[-1] AS finalElement
      """
    Then the result should be, in any order:
      | firstElement | thirdElement | finalElement |
      | 1 | 3 | 4 |

  Scenario: [3] line 76
    Given an empty graph
    And parameters are:
      | myIndex | 1 |
    When executing query:
      """
      WITH [1, 2, 3, 4] AS list
      RETURN list[$myIndex] AS secondElement
      """
    Then the result should be, in any order:
      | secondElement |
      | 2 |

  Scenario: [4] line 94
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2], [3, 4], [5, 6]] AS nestedList
      RETURN nestedList[1] AS secondList
      """
    Then the result should be, in any order:
      | secondList |
      | [3, 4] |

  Scenario: [5] line 113
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2], [3, 4], [5, 6]] AS nestedList 
      RETURN nestedList[1] AS secondList,
             nestedList[1][0] AS firstElementOfSecondList
      """
    Then the result should be, in any order:
      | secondList | firstElementOfSecondList |
      | [3, 4] | 3 |

  Scenario: [6] line 134
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2], [3, 4], [5, 6]] AS nestedList, 2 AS listIndex
      RETURN nestedList[listIndex] AS thirdList, 
             nestedList[listIndex][listIndex - 1] AS secondElementOfThirdList
      """
    Then the result should be, in any order:
      | thirdList | secondElementOfThirdList |
      | [5, 6] | 6 |

  Scenario: [7] line 154
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2, 3], [4, 5, 6]] AS nestedList
      RETURN 3 IN nestedList[0] AS elementPresent
      """
    Then the result should be, in any order:
      | elementPresent |
      | true |

  Scenario: [8] line 174
    Given an empty graph
    When executing query:
      """
      WITH [1, 2, 3, 4] AS list, [] AS emptyList
      RETURN list[5] AS outOfBound, emptyList[0] AS emptyAccess
      """
    Then the result should be, in any order:
      | outOfBound | emptyAccess |
      | null | null |

  Scenario: [9] line 200
    Given an empty graph
    When executing query:
      """
      WITH [1, 2, 3, 4, 5, 6] AS list
      RETURN list[2..4] AS middleElements,
             list[..2] AS noLowerBound,
             list[2..] AS noUpperBound
      """
    Then the result should be, in any order:
      | middleElements | noLowerBound | noUpperBound |
      | [3, 4] | [1, 2] | [3, 4, 5, 6] |

  Scenario: [10] line 223
    Given an empty graph
    When executing query:
      """
      WITH [1, 2, 3, 4, 5, 6] AS list
      RETURN list[..-1] AS finalElementRemoved,
             list[..-2] AS finalTwoElementsRemoved,
             list[-3..-1] AS removedFirstThreeAndLast
      """
    Then the result should be, in any order:
      | finalElementRemoved | finalTwoElementsRemoved | removedFirstThreeAndLast |
      | [1, 2, 3, 4, 5] | [1, 2, 3, 4] | [4, 5] |

  Scenario: [11] line 246
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2, 3], [4, 5, 6], [7, 8, 9]] AS nestedList
      RETURN nestedList[0..2] AS slicedNestedList
      """
    Then the result should be, in any order:
      | slicedNestedList |
      | [[1, 2, 3], [4, 5, 6]] |

  Scenario: [12] line 266
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2, 3], [4, 5, 6], [7, 8, 9]] AS nestedList
      RETURN nestedList[1][0..2] AS slicedInnerList
      """
    Then the result should be, in any order:
      | slicedInnerList |
      | [4, 5] |

  Scenario: [13] line 286
    Given an empty graph
    When executing query:
      """
      WITH [1, 3, 4] AS list
      RETURN list[0] + [2] + list[1..] AS newList
      """
    Then the result should be, in any order:
      | newList |
      | [1, 2, 3, 4] |

  Scenario: [14] line 310
    Given an empty graph
    When executing query:
      """
      RETURN [1,2] || [3,4] AS list1,
             [1,2] + [3,4] AS list2
      """
    Then the result should be, in any order:
      | list1 | list2 |
      | [1, 2, 3, 4] | [1, 2, 3, 4] |

  Scenario: [15] line 328
    Given an empty graph
    When executing query:
      """
      MATCH (cecil:Person {name: 'Cecil'}), (cecilia:Person {name: 'Cecilia'})
      RETURN cecil.skills || cecilia.skills AS combinedSkills
      """
    Then the result should be, in any order:
      | combinedSkills |
      | ['Java', 'Python', 'JavaScript', 'TypeScript'] |

  Scenario: [16] line 347
    Given an empty graph
    When executing query:
      """
      RETURN [1, 2] || [3, null] AS listWithNull
      """
    Then the result should be, in any order:
      | listWithNull |
      | [1, 2, 3, null] |

  Scenario: [17] line 372
    Given an empty graph
    When executing query:
      """
      WITH [1, 2, 3, 4] AS list
      RETURN 0 + list AS newBeginning,
             list + 5 AS newEnd
      """
    Then the result should be, in any order:
      | newBeginning | newEnd |
      | [0, 1, 2, 3, 4] | [1, 2, 3, 4, 5] |

  Scenario: [18] line 394
    Given an empty graph
    When executing query:
      """
      WITH [[1, 2], [3, 4]] AS nestedList
      RETURN nestedList + [5, 6] AS nonNestedAddition,
             nestedList + [[5, 6]] AS nestedAddition
      """
    Then the result should be, in any order:
      | nonNestedAddition | nestedAddition |
      | [[1, 2], [3, 4], 5, 6] | [[1, 2], [3, 4], [5, 6]] |

  Scenario: [19] line 412
    Given an empty graph
    When executing query:
      """
      MATCH (cecil:Person {name: 'Cecil'})
      SET cecil.skills = "Cypher" + cecil.skills
      RETURN cecil.skills AS skillsList
      """
    Then the result should be, in any order:
      | skillsList |
      | ['Cypher', 'Java', 'Python'] |

  Scenario: [20] line 445
    Given an empty graph
    When executing query:
      """
      RETURN [x IN range(0,10) WHERE x % 2 = 0] AS result
      """
    Then the result should be, in any order:
      | result |
      | [0, 2, 4, 6, 8, 10] |

  Scenario: [21] line 461
    Given an empty graph
    When executing query:
      """
      RETURN [x IN range(0,5) | x * 10] AS result
      """
    Then the result should be, in any order:
      | result |
      | [0, 10, 20, 30, 40, 50] |

  Scenario: [22] line 479
    Given an empty graph
    When executing query:
      """
      WITH [1, 2, 3, 4, 5] AS list
      RETURN [n IN list WHERE n > 2 | n] AS filteredList
      """
    Then the result should be, in any order:
      | filteredList |
      | [3, 4, 5] |

  Scenario: [23] line 501
    Given an empty graph
    When executing query:
      """
      WITH [1,2,3,4] AS list
      RETURN [listIndex IN range(0, size(list)-1) | toString(listIndex) || ': ' || toString(list[listIndex])] AS mappedListElements
      """
    Then the result should be, in any order:
      | mappedListElements |
      | ['0: 1', '1: 2', '2: 3', '3: 4'] |

  Scenario: [24] line 521
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person) WHERE p.skills IS NOT NULL
      ORDER BY p.name
      RETURN p.name AS name,
            [skill IN p.skills | skill + " expert"] AS modifiedSkills
      """
    Then the result should be, in any order:
      | name | modifiedSkills |
      | 'Alice' | ['Java expert', 'Python expert'] |
      | 'Cecil' | ['Cypher expert', 'Java expert', 'Python expert'] |
      | 'Cecilia' | ['JavaScript expert', 'TypeScript expert'] |
      | 'Charlie' | ['C++ expert', 'Python expert'] |
      | 'Daniel' | ['Ruby expert', 'Go expert'] |
      | 'Eskil' | ['Java expert', 'C++ expert', 'Python expert'] |

  Scenario: [25] line 549
    Given an empty graph
    When executing query:
      """
      MATCH (p:Person)
      RETURN [person IN collect(p) WHERE 'Python' IN person.skills | person.name] AS pythonExperts
      """
    Then the result should be, in any order:
      | pythonExperts |
      | ['Alice', 'Cecil', 'Charlie', 'Eskil'] |

  Scenario: [26] line 570
    Given an empty graph
    When executing query:
      """
      RETURN [x IN ([1, null, 3] || [null, 5, null]) WHERE x IS NOT NULL] AS listWithoutNull
      """
    Then the result should be, in any order:
      | listWithoutNull |
      | [1, 3, 5] |

  Scenario: [27] line 601
    Given an empty graph
    When executing query:
      """
      MATCH (alice:Person {name: 'Alice'})
      RETURN [(employee:Person)-[:WORKS_FOR]->(alice) | employee.name] AS employees
      """
    Then the result should be, in any order:
      | employees |
      | ['Cecil', 'Cecilia'] |

  Scenario: [28] line 622
    Given an empty graph
    When executing query:
      """
      MATCH (alice:Person {name: 'Alice'})
      RETURN [(employee:Person)-[:WORKS_FOR]->(alice) WHERE employee.age > 30 | employee.name || ', ' || toString(employee.age)] AS employeesAbove30
      """
    Then the result should be, in any order:
      | employeesAbove30 |
      | ['Cecilia, 31'] |

  Scenario: [29] line 643
    Given an empty graph
    When executing query:
      """
      MATCH (cecil:Person {name: 'Cecil'})
      RETURN [(cecil)-[:WORKS_FOR]->+(superior:Person) | superior.skills] AS superiorsSkills
      """
    Then an Error should be raised at any time: *

  Scenario: [30] line 655
    Given an empty graph
    When executing query:
      """
      MATCH (cecil:Person {name: 'Cecil'})
      WITH [(cecil)-[:WORKS_FOR*]->(superior:Person) | superior.skills] AS allSuperiorsSkills
      WITH reduce(accumulatedSkills = [], superiorSkills IN allSuperiorsSkills | accumulatedSkills || superiorSkills) AS allSkills
      UNWIND allSkills AS superiorsSkills
      RETURN collect(DISTINCT superiorsSkills) AS distinctSuperiorsSkills
      """
    Then the result should be, in any order:
      | distinctSuperiorsSkills |
      | ['Java', 'Python', 'Ruby', 'Go', 'C++'] |

