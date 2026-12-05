Feature: queries_composed_queries_sequential_queries
  # Sequential queries (`NEXT`) (queries/composed-queries/sequential-queries.adoc)

  Scenario: [1] line 91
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
      RETURN c AS customer  

      NEXT  

      MATCH (customer)-[:BUYS]->(:Product {name: 'Chocolate'})  
      RETURN customer.firstName AS chocolateCustomer
      """
    Then the result should be, in any order:
      | chocolateCustomer |
      | 'Amir' |
      | 'Mateo' |
      | 'Yusuf' |

  Scenario: [2] line 116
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
      RETURN c AS customer, p AS product

      NEXT

      RETURN customer.firstName AS chocolateCustomer,
             product.price * (1 - customer.discount) AS chocolatePrice
      """
    Then the result should be, in any order:
      | chocolateCustomer | chocolatePrice |
      | 'Amir' | 4.5 |
      | 'Mateo' | 4.75 |
      | 'Yusuf' | 4.5 |

  Scenario: [3] line 159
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
      RETURN c AS customer, p AS product

      NEXT

      RETURN product.name AS product,
             COUNT(customer) AS numberOfCustomers
      """
    Then the result should be, in any order:
      | product | numberOfCustomers |
      | 'Laptop' | 4 |
      | 'Chocolate' | 3 |
      | 'Headphones' | 3 |
      | 'Coffee' | 3 |
      | 'Phone' | 1 |

  Scenario: [4] line 195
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
      RETURN c, p

      NEXT

      RETURN c.firstName AS name, COLLECT(p.price * (1 - c.discount)) AS purchases, "discounted price" AS type
      UNION
      RETURN c.firstName AS name, COLLECT(p.price) AS purchases, "real price" AS type

      NEXT

      RETURN * ORDER BY name, type
      """
    Then the result should be, in order:
      | name | purchases | type |
      | 'Amir' | [900.0, 4.5] | 'discounted price' |
      | 'Amir' | [1000, 5] | 'real price' |
      | 'Hannah' | [212.5, 8.5] | 'discounted price' |
      | 'Hannah' | [250, 10] | 'real price' |
      | 'Keisha' | [200.0] | 'discounted price' |
      | 'Keisha' | [250] | 'real price' |
      | 'Leila' | [900.0] | 'discounted price' |
      | 'Leila' | [1000] | 'real price' |
      | 'Mateo' | [950.0, 4.75, 9.5] | 'discounted price' |
      | 'Mateo' | [1000, 5, 10] | 'real price' |
      | 'Niko' | [375.0, 187.5, 7.5] | 'discounted price' |
      | 'Niko' | [500, 250, 10] | 'real price' |
      | 'Yusuf' | [900.0, 4.5] | 'discounted price' |
      | 'Yusuf' | [1000, 5] | 'real price' |

  Scenario: [5] line 241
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
      MATCH (c:Customer)-[:BUYS]->(:Product{name: "Laptop"})
      RETURN c.firstName AS customer
      UNION ALL
      MATCH (c:Customer)-[:BUYS]-> (:Product{name: "Coffee"})
      RETURN c.firstName AS customer

      NEXT

      RETURN customer AS customer, count(customer) as numberOfProducts
      """
    Then the result should be, in any order:
      | customer | numberOfProducts |
      | 'Amir' | 1 |
      | 'Mateo' | 2 |
      | 'Leila' | 1 |
      | 'Yusuf' | 1 |
      | 'Hannah' | 1 |
      | 'Niko' | 1 |

  Scenario: [6] line 327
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
      MATCH (p:Product) WHERE p.name <> "Coffee"
      CALL (p) {
          MATCH (p)<-[:BUYS]-(c:Customer)-[:BUYS]->(otherProduct)
          RETURN c, otherProduct

          NEXT

          RETURN count(DISTINCT c) AS customers, 0 AS customersAlsoBuyingCoffee
          UNION
          FILTER otherProduct.name = "Coffee"
          RETURN 0 as customers, count(DISTINCT c) AS customersAlsoBuyingCoffee

          NEXT

          RETURN max(customers) AS customers, max(customersAlsoBuyingCoffee) AS customersAlsoBuyingCoffee
      }
      RETURN p.name AS product,
             round(toFloat(customersAlsoBuyingCoffee) * 100 / customers, 1) AS percentageOfCustomersAlsoBuyingCoffee
        ORDER BY product
      """
    Then the result should be, in order:
      | product | percentageOfCustomersAlsoBuyingCoffee |
      | 'Chocolate' | 33.3 |
      | 'Headphones' | 100.0 |
      | 'Laptop' | 33.3 |
      | 'Phone' | 100.0 |

  Scenario: [7] line 388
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
      MATCH (c:Customer)-[:BUYS]->(:Product)<-[:SUPPLIES]-(s:Supplier)
      RETURN c.firstName AS customer, s.name AS supplier

      NEXT

      WHEN supplier = "TechCorp" THEN
        RETURN customer, "Tech enjoyer" AS personality
      WHEN supplier = "Foodies Inc." THEN
        RETURN customer, "Tropical plant enjoyer" AS personality

      NEXT

      RETURN customer, collect(DISTINCT personality) AS personalities

      NEXT

      WHEN size(personalities) > 1 THEN
        RETURN customer, "Enjoyer of tech and plants" AS personality
      ELSE
        RETURN customer, personalities[0] AS personality
      """
    Then the result should be, in any order:
      | customer | personality |
      | 'Amir' | 'Enjoyer of tech and plants' |
      | 'Mateo' | 'Enjoyer of tech and plants' |
      | 'Yusuf' | 'Enjoyer of tech and plants' |
      | 'Niko' | 'Enjoyer of tech and plants' |
      | 'Hannah' | 'Enjoyer of tech and plants' |
      | 'Leila' | 'Tech enjoyer' |
      | 'Keisha' | 'Tech enjoyer' |

  Scenario: [8] line 440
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
      RETURN c AS customer, sum(p.price) AS sum

      NEXT

      WHEN sum >= 1000 THEN {
        RETURN customer.firstName AS customer, "club 1000 plus" AS customerType, sum AS sum
      }
      ELSE {
        RETURN sum * (1 - customer.discount) AS finalSum

        NEXT

        RETURN customer.firstName AS customer, "club below 1000" AS customerType, finalSum AS sum
      }
      """
    Then the result should be, in any order:
      | customer | customerType | sum |
      | 'Amir' | 'club 1000 plus' | 1005 |
      | 'Mateo' | 'club 1000 plus' | 1015 |
      | 'Leila' | 'club 1000 plus' | 1000 |
      | 'Yusuf' | 'club 1000 plus' | 1005 |
      | 'Keisha' | 'club below 1000' | 200.0 |
      | 'Hannah' | 'club below 1000' | 221.0 |
      | 'Niko' | 'club below 1000' | 570.0 |

