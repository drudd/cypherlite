Feature: clauses_with
  # WITH (clauses/with.adoc)

  Scenario: [1] line 75
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      WITH [1, 2, 3] AS list
      RETURN list
      """
    Then the result should be, in any order:
      | list |
      | [1, 2, 3] |

  Scenario: [2] line 96
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)-[:BUYS]->(:Product {name: 'Chocolate'})
      WITH c AS customers
      RETURN customers.firstName AS chocolateCustomers
      """
    Then the result should be, in any order:
      | chocolateCustomers |
      | 'Amir' |
      | 'Mateo' |
      | 'Yusuf' |

  Scenario: [3] line 130
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)-[:BUYS]->(p:Product {name: 'Chocolate'})
      WITH c.name AS chocolateCustomers
      RETURN chocolateCustomers,
             p.price AS chocolatePrice
      """
    Then an Error should be raised at any time: *

  Scenario: [4] line 148
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (supplier:Supplier)-[r]->(product:Product)
      WITH *
      RETURN supplier.name AS company,
             type(r) AS relType,
             product.name AS product
      """
    Then the result should be, in any order:
      | company | relType | product |
      | 'TechCorp' | 'SUPPLIES' | 'Laptop' |
      | 'TechCorp' | 'SUPPLIES' | 'Phone' |
      | 'TechCorp' | 'SUPPLIES' | 'Headphones' |
      | 'Foodies Inc.' | 'SUPPLIES' | 'Chocolate' |
      | 'Foodies Inc.' | 'SUPPLIES' | 'Coffee' |

  Scenario: [5] line 179
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      WITH 11 AS x
      CALL (x) {
        UNWIND [2, 3] AS y
        WITH y
        RETURN x*y AS a
      }
      RETURN x, a
      """
    Then the result should be, in any order:
      | x | a |
      | 11 | 22 |
      | 11 | 33 |

  Scenario: [6] line 212
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (customer:Customer)-[:BUYS]->(chocolate:Product {name: 'Chocolate'})
      WITH customer.firstName || ' ' || customer.lastName AS customerFullName,
           chocolate.price * (1 - customer.discount) AS chocolateNetPrice
      RETURN customerFullName,
             chocolateNetPrice
      """
    Then the result should be, in any order:
      | customerFullName | chocolateNetPrice |
      | 'Amir Rahman' | 4.5 |
      | 'Mateo Ortega' | 4.75 |
      | 'Yusuf Abdi' | 4.5 |

  Scenario: [7] line 238
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (p:Product)
      WITH p, p.price >= 500 AS isExpensive
      WITH p, isExpensive, NOT isExpensive AS isAffordable
      WITH p, isExpensive, isAffordable, 
           CASE
               WHEN isExpensive THEN 'High-end'
               ELSE 'Budget'
           END AS discountCategory
      RETURN p.name AS product,
             p.price AS price,
             isAffordable,
             discountCategory
      ORDER BY price
      """
    Then the result should be, in order:
      | product | price | isAffordable | discountCategory |
      | 'Chocolate' | 5 | true | 'Budget' |
      | 'Coffee' | 10 | true | 'Budget' |
      | 'Headphones' | 250 | true | 'Budget' |
      | 'Phone' | 500 | false | 'High-end' |
      | 'Laptop' | 1000 | false | 'High-end' |

  Scenario: [8] line 283
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)-[:BUYS]->(p:Product)
      WITH c.firstName AS customer,
           sum(p.price) AS totalSpent,
           collect(p.name) AS productsBought
      RETURN customer,
             totalSpent,
             productsBought
      ORDER BY totalSpent DESC
      """
    Then the result should be, in order:
      | customer | totalSpent | productsBought |
      | 'Mateo' | 1015 | ['Laptop', 'Chocolate', 'Coffee'] |
      | 'Amir' | 1005 | ['Laptop', 'Chocolate'] |
      | 'Yusuf' | 1005 | ['Laptop', 'Chocolate'] |
      | 'Leila' | 1000 | ['Laptop'] |
      | 'Niko' | 760 | ['Phone', 'Headphones', 'Coffee'] |
      | 'Hannah' | 260 | ['Headphones', 'Coffee'] |
      | 'Keisha' | 250 | ['Headphones'] |

  Scenario: [9] line 322
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)
      WITH DISTINCT c.discount AS discountRates
      RETURN discountRates
      ORDER BY discountRates
      """
    Then the result should be, in order:
      | discountRates |
      | 0.05 |
      | 0.1 |
      | 0.15 |
      | 0.2 |
      | 0.25 |

  Scenario: [10] line 353
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)
      WITH ALL c.discount AS discountRates
      RETURN discountRates
      ORDER BY discountRates
      """
    Then the result should be, in order:
      | discountRates |
      | 0.05 |
      | 0.1 |
      | 0.1 |
      | 0.1 |
      | 0.15 |
      | 0.2 |
      | 0.25 |

  Scenario: [11] line 386
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)-[:BUYS]->(p:Product)
      WITH c,
           sum(p.price) AS totalSpent
        ORDER BY totalSpent DESC
      RETURN c.firstName AS customer, totalSpent
      """
    Then the result should be, in any order:
      | customer | totalSpent |
      | 'Mateo' | 1015 |
      | 'Amir' | 1005 |
      | 'Yusuf' | 1005 |
      | 'Leila' | 1000 |
      | 'Niko' | 760 |
      | 'Hannah' | 260 |
      | 'Keisha' | 250 |

  Scenario: [12] line 416
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)-[:BUYS]->(p:Product)
      WITH c,
           sum(p.price) AS totalSpent
        ORDER BY totalSpent DESC
        LIMIT 3
      SET c.topSpender = true
      RETURN c.firstName AS customer,
             totalSpent,
             c.topSpender AS topSpender
      """
    Then the result should be, in any order:
      | customer | totalSpent | topSpender |
      | 'Mateo' | 1015 | true |
      | 'Amir' | 1005 | true |
      | 'Yusuf' | 1005 | true |

  Scenario: [13] line 445
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (c:Customer)-[:BUYS]->(p:Product)
      WITH c,
           sum(p.price) AS totalSpent
        ORDER BY totalSpent DESC
        SKIP 3
      SET c.topSpender = false
      RETURN c.firstName AS customer,
             totalSpent,
             c.topSpender AS topSpender
      """
    Then the result should be, in any order:
      | customer | totalSpent | topSpender |
      | 'Leila' | 1000 | false |
      | 'Niko' | 760 | false |
      | 'Hannah' | 260 | false |
      | 'Keisha' | 250 | false |

  Scenario: [14] line 476
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (:Supplier {name: 'Foodies Inc.'})-[:SUPPLIES]->(p:Product)
      WITH p
        ORDER BY p.price DESC
        LIMIT 1
      MATCH (p)<-[:BUYS]-(c:Customer)
      RETURN p.name AS product,
             p.price AS price,
             collect(c.firstName) AS customers
      """
    Then the result should be, in any order:
      | product | price | customers |
      | 'Coffee' | 10 | ['Mateo', 'Hannah', 'Niko'] |

  Scenario: [15] line 507
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      UNWIND [1, 2, 3, 4, 5, 6] AS x
      WITH x
        WHERE x > 2
      RETURN x
      """
    Then the result should be, in any order:
      | x |
      | 3 |
      | 4 |
      | 5 |
      | 6 |

  Scenario: [16] line 532
    Given an empty graph
    And having executed:
      """
      CREATE (techCorp:Supplier {name: 'TechCorp', email: 'contact@techcorp.com'}),
             (foodies:Supplier {name: 'Foodies Inc.', email: 'info@foodies.com'}),

             (laptop:Product {name: 'Laptop', price: 1000}),
             (phone:Product {name: 'Phone', price: 500}),
             (headphones:Product {name: 'Headphones', price: 250}),
             (chocolate:Product {name: 'Chocolate', price: 5}),
             (coffee:Product {name: 'Coffee', price: 10}),

             (amir:Customer {firstName: 'Amir', lastName: 'Rahman', email: 'amir.rahman@example.com', discount: 0.1}),
             (keisha:Customer {firstName: 'Keisha', lastName: 'Nguyen', email: 'keisha.nguyen@example.com', discount: 0.2}),
             (mateo:Customer {firstName: 'Mateo', lastName: 'Ortega', email: 'mateo.ortega@example.com', discount: 0.05}),
             (hannah:Customer {firstName: 'Hannah', lastName: 'Connor', email: 'hannah.connor@example.com', discount: 0.15}),
             (leila:Customer {firstName: 'Leila', lastName: 'Haddad', email: 'leila.haddad@example.com', discount: 0.1}),
             (niko:Customer {firstName: 'Niko', lastName: 'Petrov', email: 'niko.petrov@example.com', discount: 0.25}),
             (yusuf:Customer {firstName: 'Yusuf', lastName: 'Abdi', email: 'yusuf.abdi@example.com', discount: 0.1}),

             (amir)-[:BUYS {date: date('2024-10-09')}]->(laptop),
             (amir)-[:BUYS {date: date('2025-01-10')}]->(chocolate),
             (keisha)-[:BUYS {date: date('2023-07-09')}]->(headphones),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(chocolate),
             (mateo)-[:BUYS {date: date('2025-03-05')}]->(coffee),
             (mateo)-[:BUYS {date: date('2024-04-11')}]->(laptop),
             (hannah)-[:BUYS {date: date('2023-12-11')}]->(coffee),
             (hannah)-[:BUYS {date: date('2024-06-02')}]->(headphones),
             (leila)-[:BUYS {date: date('2023-05-17')}]->(laptop),
             (niko)-[:BUYS {date: date('2025-02-27')}]->(phone),
             (niko)-[:BUYS {date: date('2024-08-23')}]->(headphones),
             (niko)-[:BUYS {date: date('2024-12-24')}]->(coffee),
             (yusuf)-[:BUYS {date: date('2024-12-24')}]->(chocolate),
             (yusuf)-[:BUYS {date: date('2025-01-02')}]->(laptop),

             (techCorp)-[:SUPPLIES]->(laptop),
             (techCorp)-[:SUPPLIES]->(phone),
             (techCorp)-[:SUPPLIES]->(headphones),
             (foodies)-[:SUPPLIES]->(chocolate),
             (foodies)-[:SUPPLIES]->(coffee)
      """
    When executing query:
      """
      MATCH (s:Supplier)-[:SUPPLIES]->(p:Product)<-[:BUYS]-(c:Customer)
      WITH s,
           sum(p.price) AS totalSales,
           count(DISTINCT c) AS uniqueCustomers
        WHERE totalSales > 1000
      RETURN s.name AS supplier,
             totalSales,
             uniqueCustomers
      """
    Then the result should be, in any order:
      | supplier | totalSales | uniqueCustomers |
      | 'TechCorp' | 5250 | 7 |

