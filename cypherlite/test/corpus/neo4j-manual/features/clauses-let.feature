Feature: clauses_let
  # LET (clauses/let.adoc)

  Scenario: [1] line 74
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
      LET fullName = c.firstName + ' ' + c.lastName
      RETURN fullName
      """
    Then the result should be, in any order:
      | fullName |
      | 'Amir Rahman' |
      | 'Keisha Nguyen' |
      | 'Mateo Ortega' |
      | 'Hannah Connor' |
      | 'Leila Haddad' |
      | 'Niko Petrov' |
      | 'Yusuf Abdi' |

  Scenario: [2] line 100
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
      MATCH (s:Supplier)-[:SUPPLIES]->(p:Product)
      LET supplier = s.name, product = p.name
      RETURN supplier, product
      """
    Then the result should be, in any order:
      | supplier | product |
      | 'TechCorp' | 'Laptop' |
      | 'TechCorp' | 'Phone' |
      | 'TechCorp' | 'Headphones' |
      | 'Foodies Inc.' | 'Chocolate' |
      | 'Foodies Inc.' | 'Coffee' |

  Scenario: [3] line 143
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
      MATCH (s:Supplier)-[:SUPPLIES]->(p:Product)
      WITH s.name AS supplier
      RETURN supplier, p.name AS product
      """
    Then an Error should be raised at any time: *

  Scenario: [4] line 162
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
      MATCH (s:Supplier)-[:SUPPLIES]->(p:Product)
      LET supplier =  s.name
      RETURN supplier, p.name AS product
      """
    Then the result should be, in any order:
      | supplier | product |
      | 'TechCorp' | 'Laptop' |
      | 'TechCorp' | 'Phone' |
      | 'TechCorp' | 'Headphones' |
      | 'Foodies Inc.' | 'Chocolate' |
      | 'Foodies Inc.' | 'Coffee' |

  Scenario: [5] line 200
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
      LET isExpensive = p.price >= 500
      LET isAffordable = NOT isExpensive
      LET discountCategory = CASE 
          WHEN isExpensive THEN 'High-end'
          ELSE 'Budget'
      END
      RETURN p.name AS product, p.price AS price, isAffordable, discountCategory
      ORDER BY price
      """
    Then the result should be, in order:
      | product | price | isAffordable | discountCategory |
      | 'Chocolate' | 5 | true | 'Budget' |
      | 'Coffee' | 10 | true | 'Budget' |
      | 'Headphones' | 250 | true | 'Budget' |
      | 'Phone' | 500 | false | 'High-end' |
      | 'Laptop' | 1000 | false | 'High-end' |

  Scenario: [6] line 231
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
      RETURN p.name AS product, p.price AS price, isAffordable, discountCategory
      ORDER BY price
      """
    Then the query should succeed

  Scenario: [7] line 254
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
      WITH DISTINCT c, sum(p.price) AS totalSpent
      RETURN c.firstName AS customer, totalSpent
      """
    Then the result should be, in any order:
      | customer | totalSpent |
      | 'Amir' | 1005 |
      | 'Keisha' | 250 |
      | 'Mateo' | 1015 |
      | 'Hannah' | 260 |
      | 'Leila' | 1000 |
      | 'Niko' | 760 |
      | 'Yusuf' | 1005 |

  Scenario: [8] line 278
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
      WITH DISTINCT c, sum(p.price) AS totalSpent
      LET fullName = c.firstName + ' ' + c.lastName
      RETURN fullName, totalSpent
      """
    Then the result should be, in any order:
      | customer | totalSpent |
      | 'Amir Rahman' | 1005 |
      | 'Keisha Nguyen' | 250 |
      | 'Mateo Ortega' | 1015 |
      | 'Hannah Connor' | 260 |
      | 'Leila Haddad' | 1000 |
      | 'Niko Petrov' | 760 |
      | 'Yusuf Abdi' | 1005 |

  Scenario: [9] line 317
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
      MATCH (c:Customer)-[b:BUYS]->(p:Product)<--(s:Supplier)
      LET fullname = c.firstName + ' ' + c.lastName,
          effectivePrice = p.price * (1 - c.discount)
      LET message = fullname + " bought " + p.name + " for $" + effectivePrice + " after a " + (c.discount * 100) + "% discount"
      RETURN b.date AS date, message, s.email AS toSupplier
      ORDER BY date
      """
    Then the result should be, in order:
      | date | message | toSupplier |
      | '2023-05-17' | 'Leila Haddad bought Laptop for $900.0 after a 10.0% discount' | 'contact@techcorp.com' |
      | '2023-07-09' | 'Keisha Nguyen bought Headphones for $200.0 after a 20.0% discount' | 'contact@techcorp.com' |
      | '2023-12-11' | 'Hannah Connor bought Coffee for $8.5 after a 15.0% discount' | 'info@foodies.com' |
      | '2024-04-11' | 'Mateo Ortega bought Laptop for $950.0 after a 5.0% discount' | 'contact@techcorp.com' |
      | '2024-06-02' | 'Hannah Connor bought Headphones for $212.5 after a 15.0% discount' | 'contact@techcorp.com' |
      | '2024-08-23' | 'Niko Petrov bought Headphones for $187.5 after a 25.0% discount' | 'contact@techcorp.com' |
      | '2024-10-09' | 'Amir Rahman bought Laptop for $900.0 after a 10.0% discount' | 'contact@techcorp.com' |
      | '2024-12-24' | 'Yusuf Abdi bought Chocolate for $4.5 after a 10.0% discount' | 'info@foodies.com' |
      | '2024-12-24' | 'Niko Petrov bought Coffee for $7.5 after a 25.0% discount' | 'info@foodies.com' |
      | '2025-01-02' | 'Yusuf Abdi bought Laptop for $900.0 after a 10.0% discount' | 'contact@techcorp.com' |
      | '2025-01-10' | 'Amir Rahman bought Chocolate for $4.5 after a 10.0% discount' | 'info@foodies.com' |
      | '2025-02-27' | 'Niko Petrov bought Phone for $375.0 after a 25.0% discount' | 'contact@techcorp.com' |
      | '2025-03-05' | 'Mateo Ortega bought Chocolate for $4.75 after a 5.0% discount' | 'info@foodies.com' |
      | '2025-03-05' | 'Mateo Ortega bought Coffee for $9.5 after a 5.0% discount' | 'info@foodies.com' |

  Scenario: [10] line 363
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
      MATCH (customer:Customer)-[bought:BUYS]->(product:Product)
      LET effectivePrice = product.price * (1 - customer.discount)
      WITH customer, bought, sum(effectivePrice) AS customerRevenue
      LET category = CASE 
          WHEN customerRevenue > 850 THEN 'A'
          WHEN customerRevenue > 350 THEN 'B'
          ELSE 'C'
        END
      FILTER category <> 'C'
      LET amount = CASE 
          WHEN category = 'A' THEN 20
          WHEN category = 'B' THEN 10
      END
      LET message = {
          type: 'giftcard',
          addressee: customer.firstName + ' ' + customer.lastName,
          amount: amount,
          year: bought.date.year
      }
      RETURN message, customer.email AS toCustomer, customerRevenue
      ORDER BY amount
      """
    Then the result should be, in order:
      | message | toCustomer | customerRevenue |
      | {amount: 10, addressee: 'Niko Petrov', type: 'giftcard', year: 2025} | 'niko.petrov@example.com' | 375.0 |
      | {amount: 20, addressee: 'Amir Rahman', type: 'giftcard', year: 2024} | 'amir.rahman@example.com' | 900.0 |
      | {amount: 20, addressee: 'Mateo Ortega', type: 'giftcard', year: 2024} | 'mateo.ortega@example.com' | 950.0 |
      | {amount: 20, addressee: 'Leila Haddad', type: 'giftcard', year: 2023} | 'leila.haddad@example.com' | 900.0 |
      | {amount: 20, addressee: 'Yusuf Abdi', type: 'giftcard', year: 2025} | 'yusuf.abdi@example.com' | 900.0 |

