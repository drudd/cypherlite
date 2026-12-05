Feature: clauses_order_by
  # ORDER BY (clauses/order-by.adoc)

  Scenario: [1] line 64
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             o.total AS total
        ORDER BY total
      """
    Then the result should be, in order:
      | order | total |
      | 'ORD-004' | 200 |
      | 'ORD-001' | 550 |
      | 'ORD-003' | 550 |
      | 'ORD-005' | 800 |
      | 'ORD-002' | 1000 |

  Scenario: [2] line 99
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             o.total AS total,
             o.orderDate AS orderDate
        ORDER BY total,
                 orderDate
      """
    Then the result should be, in order:
      | order | total | orderDate |
      | 'ORD-004' | 200 | '2024-05-04T12:45Z' |
      | 'ORD-001' | 550 | '2024-05-01T10:00Z' |
      | 'ORD-003' | 550 | '2024-05-03T09:15Z' |
      | 'ORD-005' | 800 | '2024-05-05T15:00Z' |
      | 'ORD-002' | 1000 | '2024-05-02T14:30Z' |

  Scenario: [3] line 134
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             elementId(o) AS elementId
        ORDER BY elementId
      """
    Then the query should succeed

  Scenario: [4] line 170
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             o.total * 0.9 AS discountedTotal
        ORDER BY discountedTotal
      """
    Then the result should be, in order:
      | order | discountedTotal |
      | 'ORD-004' | 180.0 |
      | 'ORD-001' | 495.0 |
      | 'ORD-003' | 495.0 |
      | 'ORD-005' | 720.0 |
      | 'ORD-002' | 900.0 |

  Scenario: [5] line 195
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
            COUNT { (o)-[:CONTAINS]->(:Item) } AS itemCount
        ORDER BY itemCount
      """
    Then the result should be, in order:
      | order | itemCount |
      | 'ORD-002' | 1 |
      | 'ORD-004' | 1 |
      | 'ORD-001' | 2 |
      | 'ORD-003' | 2 |
      | 'ORD-005' | 3 |

  Scenario: [6] line 227
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order
        ORDER BY COUNT { (o)-[:CONTAINS]->(:Item) }
      """
    Then the result should be, in order:
      | order |
      | 'ORD-002' |
      | 'ORD-004' |
      | 'ORD-001' |
      | 'ORD-003' |
      | 'ORD-005' |

  Scenario: [7] line 255
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             o.total AS total
        ORDER BY total ASC
      """
    Then the result should be, in order:
      | order | total |
      | 'ORD-004' | 200 |
      | 'ORD-001' | 550 |
      | 'ORD-003' | 550 |
      | 'ORD-005' | 800 |
      | 'ORD-002' | 1000 |

  Scenario: [8] line 280
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             o.total AS total
        ORDER BY total DESC
      """
    Then the result should be, in order:
      | order | total |
      | 'ORD-002' | 1000 |
      | 'ORD-005' | 800 |
      | 'ORD-001' | 550 |
      | 'ORD-003' | 550 |
      | 'ORD-004' | 200 |

  Scenario: [9] line 306
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             o.total AS total,
             o.orderDate AS orderDate
        ORDER BY total DESC,
                 orderDate ASC
      """
    Then the result should be, in order:
      | order | total | orderDate |
      | 'ORD-002' | 1000 | '2024-05-02T14:30Z' |
      | 'ORD-005' | 800 | '2024-05-05T15:00Z' |
      | 'ORD-001' | 550 | '2024-05-01T10:00Z' |
      | 'ORD-003' | 550 | '2024-05-03T09:15Z' |
      | 'ORD-004' | 200 | '2024-05-04T12:45Z' |

  Scenario: [10] line 339
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      ORDER BY o.orderDate DESC
      LIMIT 1
      MATCH (o)-[:CONTAINS]->(i:Item)
      RETURN o.id AS order,
             o.total,
             collect(i.name) AS items
      """
    Then the result should be, in any order:
      | order | total | items |
      | 'ORD-005' | 800 | ['Phone', 'Headphones', 'Charger'] |

  Scenario: [11] line 366
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)
      RETURN o.id AS order,
             o.status AS status
        ORDER BY status DESC
      """
    Then the result should be, in order:
      | order | status |
      | 'ORD-004' | null |
      | 'ORD-001' | 'shipped' |
      | 'ORD-005' | 'shipped' |
      | 'ORD-002' | 'pending' |
      | 'ORD-003' | 'pending' |

  Scenario: [12] line 400
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)-[:CONTAINS]->(i:Item)
      WITH o, i
        ORDER BY i.price DESC
      RETURN o.id AS order,
             collect(i.name || " ($" || toString(i.price) || ")") AS orderedListOfItems
      """
    Then the result should be, in any order:
      | order | orderedListOfItems |
      | 'ORD-002' | ['Laptop ($1000)'] |
      | 'ORD-001' | ['Phone ($500)', 'Charger ($50)'] |
      | 'ORD-003' | ['Phone ($500)', 'Charger ($50)'] |
      | 'ORD-005' | ['Phone ($500)', 'Headphones ($250)', 'Charger ($50)'] |
      | 'ORD-004' | ['Keyboard ($200)'] |

  Scenario: [13] line 431
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)-[:CONTAINS]->(i:Item)
      WITH o.id AS order,
           i.name AS item
        ORDER BY o.orderDate
      RETURN order, item
      """
    Then the query should succeed

  Scenario: [14] line 444
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (o:Order)-[:CONTAINS]->(i:Item)
      WITH collect(o.id) AS orders,
           i.name AS items
        ORDER BY o.orderDate
      RETURN orders, items
      """
    Then an Error should be raised at any time: *

  Scenario: [15] line 476
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (i:Item)
      ORDER BY i.price
      RETURN collect(i.name || " ($" || toString(i.price) || ")") AS orderedPriceList
      """
    Then the result should be, in any order:
      | orderedPriceList |
      | ['Charger ($50)', 'Keyboard ($200)', 'Headphones ($250)', 'Phone ($500)', 'Laptop ($1000)'] |

  Scenario: [16] line 496
    Given an empty graph
    And having executed:
      """
      CREATE (o1:Order {id: 'ORD-001', orderDate: datetime('2024-05-01T10:00:00'), total: 550, status: 'shipped'}),
             (o2:Order {id: 'ORD-002', orderDate: datetime('2024-05-02T14:30:00'), total: 1000, status: 'pending'}),
             (o3:Order {id: 'ORD-003', orderDate: datetime('2024-05-03T09:15:00'), total: 550, status: 'pending'}),
             (o4:Order {id: 'ORD-004', orderDate: datetime('2024-05-04T12:45:00'), total: 200}),
             (o5:Order {id: 'ORD-005', orderDate: datetime('2024-05-05T15:00:00'), total: 800, status: 'shipped'}),

             (i1:Item {name: 'Phone', price: 500}),
             (i2:Item {name: 'Laptop', price: 1000}),
             (i3:Item {name: 'Headphones', price: 250}),
             (i4:Item {name: 'Charger', price: 50}),
             (i5:Item {name: 'Keyboard', price: 200}),

             (o1)-[:CONTAINS]->(i1),
             (o1)-[:CONTAINS]->(i4),
             (o2)-[:CONTAINS]->(i2),
             (o3)-[:CONTAINS]->(i1),
             (o3)-[:CONTAINS]->(i4),
             (o4)-[:CONTAINS]->(i5),
             (o5)-[:CONTAINS]->(i1),
             (o5)-[:CONTAINS]->(i3),
             (o5)-[:CONTAINS]->(i4)
      """
    When executing query:
      """
      MATCH (i:Item)
      ORDER BY i.price DESC
      SKIP 1
      LIMIT 1
      RETURN i.name AS secondMostExpensiveItem,
             i.price AS price
      """
    Then the result should be, in any order:
      | secondMostExpensiveItem | price |
      | 'Phone' | 500 |

