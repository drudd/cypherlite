# Cypherlite tutorial: graphs inside SQLite

This tutorial teaches Cypher, the graph query language, using Cypherlite:
SQLite with Cypher built in. By the end you will have built a small book-club
graph, queried it with Cypher, changed it, and combined it with ordinary SQL
tables, indexes and full-text search in the same database file.

You don't need to know Cypher. Basic SQL helps in the later chapters, but
isn't required.

Every example in this tutorial is checked automatically: the test suite
runs each code block in order and compares the result with the output shown
here (`make test`, suite `tutorial`). If you type the examples in order, you
will see exactly the same results.

**Contents**

1. [Setting up](#1-setting-up)
2. [Thinking in graphs](#2-thinking-in-graphs)
3. [Creating nodes](#3-creating-nodes)
4. [Creating relationships](#4-creating-relationships)
5. [Finding things with MATCH](#5-finding-things-with-match)
6. [Filtering with WHERE](#6-filtering-with-where)
7. [Sorting and paging](#7-sorting-and-paging)
8. [Following relationships](#8-following-relationships)
9. [Paths of any length](#9-paths-of-any-length)
10. [Counting and grouping](#10-counting-and-grouping)
11. [Changing the graph](#11-changing-the-graph)
12. [Deleting](#12-deleting)
13. [Transactions](#13-transactions)
14. [Parameters](#14-parameters)
15. [Graph and SQL together](#15-graph-and-sql-together)
16. [Making queries fast](#16-making-queries-fast)
17. [Using Cypherlite from C](#17-using-cypherlite-from-c)
18. [What Cypherlite does not support yet](#18-what-cypherlite-does-not-support-yet)
19. [Where to go next](#19-where-to-go-next)

---

## 1. Setting up

Build Cypherlite (see the [README](../README.md#building)), then start the
shell with a new database file:

```sh
./build/cypherlite/cypherlite bookclub.db       # Windows: build\cypherlite\cypherlite.exe bookclub.db
```

The `cypherlite` shell is the regular SQLite shell, so all of its dot-commands
work. Turn on column headers and boxed output so results are easy to read:

```sql
.headers on
.mode box
```

Everything you type at the prompt can be SQL or Cypher. Cypherlite looks at
each statement and sends Cypher to its translator and everything else to
SQLite. End each statement with a semicolon, as usual in the shell.

## 2. Thinking in graphs

A *graph* stores data as **nodes** (things) connected by **relationships**
(how things relate). Both can have **properties**: named values such as
`name: 'Ada'` or `rating: 5`. Nodes also have **labels** that say what kind of
thing they are (`Person`, `Book`), and every relationship has exactly one
**type** (`READ`, `KNOWS`) and a direction.

This is the graph we will build:

```mermaid
graph LR
    Ada((Ada)) -- "KNOWS" --> Ben((Ben))
    Ben -- "KNOWS" --> Cleo((Cleo))
    Cleo -- "KNOWS" --> Dev((Dev))
    Ada -- "READ ★5" --> Dune[Dune]
    Ben -- "READ ★3" --> Dune
    Ben -- "READ ★4" --> Emma[Emma]
    Cleo -- "READ ★5" --> Neuromancer[Neuromancer]
    Cleo -- "READ ★4" --> Dune
    Dev -- "READ ★5" --> Beloved[Beloved]
    Dev -- "READ ★2" --> Emma
    Herbert{{Frank Herbert}} -- "WROTE" --> Dune
    Austen{{Jane Austen}} -- "WROTE" --> Emma
    Gibson{{William Gibson}} -- "WROTE" --> Neuromancer
    Morrison{{Toni Morrison}} -- "WROTE" --> Beloved
```

Cypher describes graphs with ASCII-art *patterns*:

| Pattern | Meaning |
|---------|---------|
| `(p)` | a node, held in the variable `p` |
| `(p:Person)` | a node with the label `Person` |
| `(p:Person {name: 'Ada'})` | ...and the property `name` set to `'Ada'` |
| `-[:READ]->` | a relationship of type `READ`, pointing right |
| `-[r:READ {rating: 5}]->` | ...held in `r`, with the property `rating` |
| `(p)-[:READ]->(b)` | `p` read `b` |

You will use these patterns both to create data and to search for it.

## 3. Creating nodes

`CREATE` adds nodes. Let's add the club members:

```cypher
CREATE (:Person {name: 'Ada',  born: 1990, city: 'Lisbon'});
CREATE (:Person {name: 'Ben',  born: 1985, city: 'Berlin'});
CREATE (:Person {name: 'Cleo', born: 1998, city: 'Lisbon'});
CREATE (:Person {name: 'Dev',  born: 1979, city: 'Nairobi'});
```

Writes like `CREATE` return nothing. You can add several nodes in one
statement by separating patterns with commas. Here are the books and their
authors:

```cypher
CREATE (:Book {title: 'Dune',        year: 1965, pages: 412, genre: 'science fiction'}),
       (:Book {title: 'Emma',        year: 1815, pages: 474, genre: 'classic'}),
       (:Book {title: 'Neuromancer', year: 1984, pages: 271, genre: 'science fiction'}),
       (:Book {title: 'Beloved',     year: 1987, pages: 324, genre: 'literary'});

CREATE (:Author {name: 'Frank Herbert'}),
       (:Author {name: 'Jane Austen'}),
       (:Author {name: 'William Gibson'}),
       (:Author {name: 'Toni Morrison'});
```

Property values can be strings, integers, floats, booleans or lists. Nodes
don't need a fixed schema: two `Person` nodes can have different properties.

The simplest query returns every node with a given label:

```cypher
MATCH (p:Person) RETURN p.name AS name, p.born AS born ORDER BY p.name;
```

```text
╭──────┬──────╮
│ name │ born │
╞══════╪══════╡
│ Ada  │ 1990 │
│ Ben  │ 1985 │
│ Cleo │ 1998 │
│ Dev  │ 1979 │
╰──────┴──────╯
```

`RETURN p.name AS name` picks the property and names the result column.
We'll look at `MATCH` and `ORDER BY` in detail soon.

## 4. Creating relationships

To connect two nodes that already exist, first find them with `MATCH`, then
`CREATE` the relationship between them:

```cypher
MATCH (a:Person), (b:Person) WHERE a.name = 'Ada' AND b.name = 'Ben'
CREATE (a)-[:KNOWS {since: 2015}]->(b);
```

The same pattern adds the rest of the friendships:

```cypher
MATCH (a:Person), (b:Person) WHERE a.name = 'Ben' AND b.name = 'Cleo'
CREATE (a)-[:KNOWS {since: 2019}]->(b);

MATCH (a:Person), (b:Person) WHERE a.name = 'Cleo' AND b.name = 'Dev'
CREATE (a)-[:KNOWS {since: 2021}]->(b);
```

Now record who read what, and how they rated it:

```cypher
MATCH (p:Person), (b:Book) WHERE p.name = 'Ada'  AND b.title = 'Dune'        CREATE (p)-[:READ {rating: 5}]->(b);
MATCH (p:Person), (b:Book) WHERE p.name = 'Ben'  AND b.title = 'Dune'        CREATE (p)-[:READ {rating: 3}]->(b);
MATCH (p:Person), (b:Book) WHERE p.name = 'Ben'  AND b.title = 'Emma'        CREATE (p)-[:READ {rating: 4}]->(b);
MATCH (p:Person), (b:Book) WHERE p.name = 'Cleo' AND b.title = 'Neuromancer' CREATE (p)-[:READ {rating: 5}]->(b);
MATCH (p:Person), (b:Book) WHERE p.name = 'Cleo' AND b.title = 'Dune'        CREATE (p)-[:READ {rating: 4}]->(b);
MATCH (p:Person), (b:Book) WHERE p.name = 'Dev'  AND b.title = 'Beloved'     CREATE (p)-[:READ {rating: 5}]->(b);
MATCH (p:Person), (b:Book) WHERE p.name = 'Dev'  AND b.title = 'Emma'        CREATE (p)-[:READ {rating: 2}]->(b);
```

And who wrote which book:

```cypher
MATCH (a:Author), (b:Book) WHERE a.name = 'Frank Herbert'  AND b.title = 'Dune'        CREATE (a)-[:WROTE]->(b);
MATCH (a:Author), (b:Book) WHERE a.name = 'Jane Austen'    AND b.title = 'Emma'        CREATE (a)-[:WROTE]->(b);
MATCH (a:Author), (b:Book) WHERE a.name = 'William Gibson' AND b.title = 'Neuromancer' CREATE (a)-[:WROTE]->(b);
MATCH (a:Author), (b:Book) WHERE a.name = 'Toni Morrison'  AND b.title = 'Beloved'     CREATE (a)-[:WROTE]->(b);
```

You can also create new nodes and the relationships between them in a single
statement. Variables tie the pieces together:

```cypher
CREATE (h:Book {title: 'The Hobbit', year: 1937, pages: 310, genre: 'fantasy'}),
       (t:Author {name: 'J. R. R. Tolkien'}),
       (t)-[:WROTE]->(h);
```

> **Tip:** relationships always have a direction when you create them. You can
> ignore the direction when you query, as you'll see in chapter 8.

## 5. Finding things with MATCH

`MATCH` describes a pattern; Cypherlite finds every place in the graph where
it fits and `RETURN` says what to output for each match.

Who read which book?

```cypher
MATCH (p:Person)-[:READ]->(b:Book)
RETURN p.name AS reader, b.title AS book
ORDER BY p.name, b.title;
```

```text
╭────────┬─────────────╮
│ reader │    book     │
╞════════╪═════════════╡
│ Ada    │ Dune        │
│ Ben    │ Dune        │
│ Ben    │ Emma        │
│ Cleo   │ Dune        │
│ Cleo   │ Neuromancer │
│ Dev    │ Beloved     │
│ Dev    │ Emma        │
╰────────┴─────────────╯
```

Relationships have properties too. Put a variable in the relationship
pattern to use them:

```cypher
MATCH (p:Person)-[r:READ]->(b:Book)
RETURN p.name AS reader, b.title AS book, r.rating AS stars
ORDER BY r.rating DESC, p.name;
```

```text
╭────────┬─────────────┬───────╮
│ reader │    book     │ stars │
╞════════╪═════════════╪═══════╡
│ Ada    │ Dune        │     5 │
│ Cleo   │ Neuromancer │     5 │
│ Dev    │ Beloved     │     5 │
│ Ben    │ Emma        │     4 │
│ Cleo   │ Dune        │     4 │
│ Ben    │ Dune        │     3 │
│ Dev    │ Emma        │     2 │
╰────────┴─────────────┴───────╯
```

`RETURN DISTINCT` removes duplicate rows. Which books has anyone read?

```cypher
MATCH (:Person)-[:READ]->(b:Book) RETURN DISTINCT b.title AS title ORDER BY b.title;
```

```text
╭─────────────╮
│    title    │
╞═════════════╡
│ Beloved     │
│ Dune        │
│ Emma        │
│ Neuromancer │
╰─────────────╯
```

Notice the anonymous node `(:Person)`: when you don't need a variable, leave
it out.

Returning a whole node gives you its id, labels and properties as JSON:

```cypher
MATCH (b:Book) WHERE b.title = 'Dune' RETURN b;
```

```text
╭──────────────────────────────────────────────────────────────────────────────────────────────────────────╮
│                                                    b                                                     │
╞══════════════════════════════════════════════════════════════════════════════════════════════════════════╡
│ {"_id":5,"_labels":["Book"],"_props":{"title":"Dune","year":1965,"pages":412,"genre":"science fiction"}} │
╰──────────────────────────────────────────────────────────────────────────────────────────────────────────╯
```

## 6. Filtering with WHERE

`WHERE` keeps only the matches that satisfy a condition. You can compare
with `=`, `<>`, `<`, `<=`, `>` and `>=`, and combine conditions with `AND`,
`OR` and `NOT`:

```cypher
MATCH (p:Person)
WHERE p.city = 'Lisbon' AND p.born >= 1995
RETURN p.name AS name;
```

```text
╭──────╮
│ name │
╞══════╡
│ Cleo │
╰──────╯
```

`IN` tests membership in a list:

```cypher
MATCH (b:Book)
WHERE b.genre IN ['classic', 'literary']
RETURN b.title AS title, b.genre AS genre
ORDER BY b.title;
```

```text
╭─────────┬──────────╮
│  title  │  genre   │
╞═════════╪══════════╡
│ Beloved │ literary │
│ Emma    │ classic  │
╰─────────┴──────────╯
```

A property that a node doesn't have is `null`. Test for it with `IS NULL` and
`IS NOT NULL`. None of the authors has a `born` property, for example:

```cypher
MATCH (a:Author) WHERE a.born IS NULL RETURN count(*) AS authors_without_birth_year;
```

```text
╭────────────────────────────╮
│ authors_without_birth_year │
╞════════════════════════════╡
│                          5 │
╰────────────────────────────╯
```

Conditions can use relationship properties as well. Which books got five
stars, and from whom?

```cypher
MATCH (p:Person)-[r:READ]->(b:Book)
WHERE r.rating = 5
RETURN b.title AS book, p.name AS fan
ORDER BY b.title;
```

```text
╭─────────────┬──────╮
│    book     │ fan  │
╞═════════════╪══════╡
│ Beloved     │ Dev  │
│ Dune        │ Ada  │
│ Neuromancer │ Cleo │
╰─────────────┴──────╯
```

You can also do arithmetic in expressions:

```cypher
MATCH (b:Book)
WHERE b.pages > 300
RETURN b.title AS title, b.pages AS pages, b.pages / 30 AS evenings_at_30_pages
ORDER BY b.pages DESC;
```

```text
╭────────────┬───────┬──────────────────────╮
│   title    │ pages │ evenings_at_30_pages │
╞════════════╪═══════╪══════════════════════╡
│ Emma       │   474 │                   15 │
│ Dune       │   412 │                   13 │
│ Beloved    │   324 │                   10 │
│ The Hobbit │   310 │                   10 │
╰────────────┴───────┴──────────────────────╯
```

## 7. Sorting and paging

`ORDER BY` sorts the results (ascending by default; add `DESC` for
descending). `SKIP` and `LIMIT` page through them. What are the two oldest
books?

```cypher
MATCH (b:Book) RETURN b.title AS title, b.year AS year ORDER BY b.year LIMIT 2;
```

```text
╭────────────┬──────╮
│   title    │ year │
╞════════════╪══════╡
│ Emma       │ 1815 │
│ The Hobbit │ 1937 │
╰────────────┴──────╯
```

And the next two:

```cypher
MATCH (b:Book) RETURN b.title AS title, b.year AS year ORDER BY b.year SKIP 2 LIMIT 2;
```

```text
╭─────────────┬──────╮
│    title    │ year │
╞═════════════╪══════╡
│ Dune        │ 1965 │
│ Neuromancer │ 1984 │
╰─────────────┴──────╯
```

You can sort by several expressions; later ones break ties:

```cypher
MATCH (p:Person) RETURN p.city AS city, p.name AS name ORDER BY p.city, p.name DESC;
```

```text
╭─────────┬──────╮
│  city   │ name │
╞═════════╪══════╡
│ Berlin  │ Ben  │
│ Lisbon  │ Cleo │
│ Lisbon  │ Ada  │
│ Nairobi │ Dev  │
╰─────────┴──────╯
```

> **Note:** in Cypherlite, write the expression in `ORDER BY` (`ORDER BY
> p.born`) rather than the column alias (`ORDER BY born`). Sorting by an alias
> is not supported yet.

## 8. Following relationships

Patterns can be longer than one relationship. Each hop narrows the search.
Which authors has Ada read?

```cypher
MATCH (p:Person)-[:READ]->(b:Book)<-[:WROTE]-(a:Author)
WHERE p.name = 'Ada'
RETURN a.name AS author, b.title AS book;
```

```text
╭───────────────┬──────╮
│    author     │ book │
╞═══════════════╪══════╡
│ Frank Herbert │ Dune │
╰───────────────┴──────╯
```

The arrow `<-[:WROTE]-` points left: the author wrote the book. Arrows can
point either way within the same pattern.

What did Ada's friends read?

```cypher
MATCH (me:Person)-[:KNOWS]->(friend:Person)-[r:READ]->(b:Book)
WHERE me.name = 'Ada'
RETURN friend.name AS friend, b.title AS book, r.rating AS stars
ORDER BY b.title;
```

```text
╭────────┬──────┬───────╮
│ friend │ book │ stars │
╞════════╪══════╪═══════╡
│ Ben    │ Dune │     3 │
│ Ben    │ Emma │     4 │
╰────────┴──────┴───────╯
```

Leave out the arrow head to ignore the direction. `KNOWS` points from Ben to
Cleo, but an undirected pattern finds the friendship from either side:

```cypher
MATCH (p:Person)-[:KNOWS]-(other:Person)
WHERE p.name = 'Cleo'
RETURN other.name AS knows_cleo ORDER BY other.name;
```

```text
╭────────────╮
│ knows_cleo │
╞════════════╡
│ Ben        │
│ Dev        │
╰────────────╯
```

`|` matches any of several relationship types, and a relationship with no
type matches any type:

```cypher
MATCH (p:Person)-[r:KNOWS|READ]->(x)
WHERE p.name = 'Ben'
RETURN type(r) AS relationship, x.name AS person, x.title AS book
ORDER BY type(r), x.name, x.title;
```

```text
╭──────────────┬────────┬──────╮
│ relationship │ person │ book │
╞══════════════╪════════╪══════╡
│ KNOWS        │ Cleo   │      │
│ READ         │        │ Dune │
│ READ         │        │ Emma │
╰──────────────┴────────┴──────╯
```

`type(r)` returns a relationship's type. In this result a person has no
`title` and a book has no `name`, so those cells are empty (`null`).

## 9. Paths of any length

Friends of friends of friends... A variable-length relationship
`-[:KNOWS*1..3]->` matches chains of one to three `KNOWS` relationships.
Who is within three steps of Ada?

```cypher
MATCH (a:Person)-[:KNOWS*1..3]->(b:Person)
WHERE a.name = 'Ada'
RETURN b.name AS reachable ORDER BY b.name;
```

```text
╭───────────╮
│ reachable │
╞═══════════╡
│ Ben       │
│ Cleo      │
│ Dev       │
╰───────────╯
```

`*2` means exactly two hops, so this finds friends of friends:

```cypher
MATCH (a:Person)-[:KNOWS*2]->(b:Person)
WHERE a.name = 'Ada'
RETURN b.name AS friend_of_friend;
```

```text
╭──────────────────╮
│ friend_of_friend │
╞══════════════════╡
│ Cleo             │
╰──────────────────╯
```

Combining a variable-length hop with more pattern answers questions such as
"what do people in Ada's wider circle like?":

```cypher
MATCH (a:Person)-[:KNOWS*1..3]->(p:Person)-[r:READ]->(b:Book)
WHERE a.name = 'Ada' AND r.rating >= 4
RETURN DISTINCT b.title AS recommended ORDER BY b.title;
```

```text
╭─────────────╮
│ recommended │
╞═════════════╡
│ Beloved     │
│ Dune        │
│ Emma        │
│ Neuromancer │
╰─────────────╯
```

## 10. Counting and grouping

Aggregating functions combine many rows into one value: `count`, `sum`,
`avg`, `min`, `max` and `collect` (which gathers values into a list).

How many books are there?

```cypher
MATCH (b:Book) RETURN count(*) AS books;
```

```text
╭───────╮
│ books │
╞═══════╡
│     5 │
╰───────╯
```

When you return aggregates together with other values, Cypher groups by
those other values automatically. There is no `GROUP BY`. Average rating per
book:

```cypher
MATCH (:Person)-[r:READ]->(b:Book)
RETURN b.title AS book, count(*) AS readers, avg(r.rating) AS average, min(r.rating) AS worst, max(r.rating) AS best
ORDER BY b.title;
```

```text
╭─────────────┬─────────┬─────────┬───────┬──────╮
│    book     │ readers │ average │ worst │ best │
╞═════════════╪═════════╪═════════╪═══════╪══════╡
│ Beloved     │       1 │     5.0 │     5 │    5 │
│ Dune        │       3 │     4.0 │     3 │    5 │
│ Emma        │       2 │     3.0 │     2 │    4 │
│ Neuromancer │       1 │     5.0 │     5 │    5 │
╰─────────────┴─────────┴─────────┴───────┴──────╯
```

Everything each person has read, as a list:

```cypher
MATCH (p:Person)-[:READ]->(b:Book)
RETURN p.name AS reader, collect(b.title) AS books
ORDER BY p.name;
```

```text
╭────────┬────────────────────────╮
│ reader │         books          │
╞════════╪════════════════════════╡
│ Ada    │ ["Dune"]               │
│ Ben    │ ["Dune","Emma"]        │
│ Cleo   │ ["Neuromancer","Dune"] │
│ Dev    │ ["Beloved","Emma"]     │
╰────────┴────────────────────────╯
```

`count(DISTINCT ...)` counts different values only. How many different books
have Ada's friends and friends-of-friends read?

```cypher
MATCH (a:Person)-[:KNOWS*1..3]->(p:Person)-[:READ]->(b:Book)
WHERE a.name = 'Ada'
RETURN count(DISTINCT b) AS different_books;
```

```text
╭─────────────────╮
│ different_books │
╞═════════════════╡
│               4 │
╰─────────────────╯
```

### Try it yourself

Which genre has the most pages in total?

<details>
<summary>Solution</summary>

```cypher
MATCH (b:Book)
RETURN b.genre AS genre, sum(b.pages) AS pages
ORDER BY sum(b.pages) DESC
LIMIT 1;
```

```text
╭─────────────────┬───────╮
│      genre      │ pages │
╞═════════════════╪═══════╡
│ science fiction │   683 │
╰─────────────────┴───────╯
```

</details>

## 11. Changing the graph

`SET` changes properties. Use `MATCH` to find what to change:

```cypher
MATCH (p:Person) WHERE p.name = 'Dev' SET p.city = 'Mombasa';
```

Set several properties at once by separating them with commas:

```cypher
MATCH (b:Book) WHERE b.title = 'Dune' SET b.series = 'Dune Chronicles', b.volume = 1;
```

```cypher
MATCH (b:Book) WHERE b.title = 'Dune' RETURN b.series AS series, b.volume AS volume;
```

```text
╭─────────────────┬────────╮
│     series      │ volume │
╞═════════════════╪════════╡
│ Dune Chronicles │      1 │
╰─────────────────┴────────╯
```

`+=` merges a map into the existing properties, leaving the others alone:

```cypher
MATCH (p:Person) WHERE p.name = 'Ben' SET p += {city: 'Hamburg', email: 'ben@example.org'};
```

```cypher
MATCH (p:Person) WHERE p.name = 'Ben' RETURN p.name AS name, p.city AS city, p.email AS email, p.born AS born;
```

```text
╭──────┬─────────┬─────────────────┬──────╮
│ name │  city   │      email      │ born │
╞══════╪═════════╪═════════════════╪══════╡
│ Ben  │ Hamburg │ ben@example.org │ 1985 │
╰──────┴─────────┴─────────────────┴──────╯
```

`SET` can also add a label. Make Ada the club's organiser:

```cypher
MATCH (p:Person) WHERE p.name = 'Ada' SET p:Organiser;
```

```cypher
MATCH (o:Organiser) RETURN o.name AS organiser;
```

```text
╭───────────╮
│ organiser │
╞═══════════╡
│ Ada       │
╰───────────╯
```

`MERGE` creates a node only if no matching node exists, so you can run it
safely more than once:

```cypher
MERGE (:Genre {name: 'science fiction'});
MERGE (:Genre {name: 'science fiction'});
```

```cypher
MATCH (g:Genre) RETURN count(*) AS genres;
```

```text
╭────────╮
│ genres │
╞════════╡
│      1 │
╰────────╯
```

## 12. Deleting

`DELETE` removes relationships. Dev didn't enjoy *Emma*; let's remove that
review:

```cypher
MATCH (p:Person)-[r:READ]->(b:Book)
WHERE p.name = 'Dev' AND b.title = 'Emma'
DELETE r;
```

To delete a node together with all of its relationships, use `DETACH
DELETE`. Let's remove the genre node we just made:

```cypher
MATCH (g:Genre) DETACH DELETE g;
```

```cypher
MATCH (n) RETURN count(*) AS nodes;
```

```text
╭───────╮
│ nodes │
╞═══════╡
│    14 │
╰───────╯
```

> **Note:** use `DETACH DELETE` for nodes. Cypherlite does not yet stop a plain
> `DELETE` from removing a node that still has relationships.

## 13. Transactions

The graph lives in SQLite tables, so SQLite transactions cover it. Nothing
inside a transaction is permanent until `COMMIT`, and `ROLLBACK` undoes it
all:

```sql
BEGIN;
```

```cypher
MATCH (p:Person) WHERE p.name = 'Cleo' DETACH DELETE p;
MATCH (p:Person) RETURN count(*) AS people;
```

```text
╭────────╮
│ people │
╞════════╡
│      3 │
╰────────╯
```

```sql
ROLLBACK;
```

```cypher
MATCH (p:Person) RETURN count(*) AS people;
```

```text
╭────────╮
│ people │
╞════════╡
│      4 │
╰────────╯
```

Cleo, and every relationship she had, is back. Each Cypher statement is also
atomic on its own: if any part of it fails, none of it is applied.

## 14. Parameters

Instead of pasting values into query text, use *parameters*: `$name` in the
query, with the value supplied separately. This avoids quoting mistakes and
injection bugs, and lets you reuse a query. In the shell, set parameters
with `.parameter set`:

```sql
.parameter init
.parameter set $reader 'Ben'
.parameter set $min_stars 4
```

```cypher
MATCH (p:Person)-[r:READ]->(b:Book)
WHERE p.name = $reader AND r.rating >= $min_stars
RETURN b.title AS book, r.rating AS stars;
```

```text
╭──────┬───────╮
│ book │ stars │
╞══════╪═══════╡
│ Emma │     4 │
╰──────┴───────╯
```

In application code you bind them with `sqlite3_bind_*()`, as shown in
[chapter 17](#17-using-cypherlite-from-c).

## 15. Graph and SQL together

Under the hood, Cypherlite stores the graph in two ordinary tables:

- `cypher_nodes(id, labels, properties)`
- `cypher_edges(id, src, dst, type, properties)`

`labels` and `properties` are JSON. You can look at them with plain SQL:

```sql
SELECT id, labels, properties FROM cypher_nodes WHERE labels LIKE '%Author%' ORDER BY id LIMIT 2;
```

```text
╭────┬────────────┬──────────────────────────╮
│ id │   labels   │        properties        │
╞════╪════════════╪══════════════════════════╡
│  9 │ ["Author"] │ {"name":"Frank Herbert"} │
│ 10 │ ["Author"] │ {"name":"Jane Austen"}   │
╰────┴────────────┴──────────────────────────╯
```

Two helper functions make the JSON easy to use from SQL:
`cypher_prop(properties, '$.name')` reads a property, and
`cypher_has_label(labels, 'Book')` tests for a label. SQLite's own JSON
functions work too.

### Joining the graph with your tables

Suppose the club also keeps an ordinary SQL table of library loans:

```sql
CREATE TABLE loans(member TEXT, title TEXT, due DATE);
INSERT INTO loans VALUES
  ('Ada',  'Emma',        '2026-12-20'),
  ('Ben',  'Neuromancer', '2026-12-18'),
  ('Cleo', 'The Hobbit',  '2026-12-30');
```

Join it with the graph like any other table. Who borrowed a book that one of
the people they know has rated highly?

```sql
SELECT l.member, l.title, cypher_prop(friend.properties, '$.name') AS recommended_by
FROM loans l
JOIN cypher_nodes me     ON cypher_prop(me.properties, '$.name') = l.member
JOIN cypher_edges k      ON k.src = me.id AND k.type = 'KNOWS'
JOIN cypher_nodes friend ON friend.id = k.dst
JOIN cypher_edges r      ON r.src = friend.id AND r.type = 'READ'
JOIN cypher_nodes b      ON b.id = r.dst AND cypher_prop(b.properties, '$.title') = l.title
WHERE cypher_prop(r.properties, '$.rating') >= 4;
```

```text
╭────────┬─────────────┬────────────────╮
│ member │    title    │ recommended_by │
╞════════╪═════════════╪════════════════╡
│ Ada    │ Emma        │ Ben            │
│ Ben    │ Neuromancer │ Cleo           │
╰────────┴─────────────┴────────────────╯
```

### Views

A view gives the graph a tabular face for reports and other tools:

```sql
CREATE VIEW books AS
SELECT cypher_prop(properties, '$.title') AS title,
       cypher_prop(properties, '$.year')  AS year,
       cypher_prop(properties, '$.genre') AS genre
FROM cypher_nodes
WHERE cypher_has_label(labels, 'Book');

SELECT genre, count(*) AS books, min(year) AS oldest FROM books GROUP BY genre ORDER BY genre;
```

```text
╭─────────────────┬───────┬────────╮
│      genre      │ books │ oldest │
╞═════════════════╪═══════╪════════╡
│ classic         │     1 │   1815 │
│ fantasy         │     1 │   1937 │
│ literary        │     1 │   1987 │
│ science fiction │     2 │   1965 │
╰─────────────────┴───────┴────────╯
```

### Recursive queries

SQL's recursive common table expressions can walk the graph too. This finds
how many `KNOWS` steps separate Ada from everyone she can reach, the
shortest distance first:

```sql
WITH RECURSIVE reach(id, steps) AS (
  SELECT id, 0 FROM cypher_nodes WHERE cypher_prop(properties, '$.name') = 'Ada'
  UNION
  SELECT e.dst, r.steps + 1 FROM reach r JOIN cypher_edges e ON e.src = r.id AND e.type = 'KNOWS'
)
SELECT cypher_prop(n.properties, '$.name') AS person, min(steps) AS steps
FROM reach JOIN cypher_nodes n ON n.id = reach.id
WHERE steps > 0
GROUP BY reach.id ORDER BY steps;
```

```text
╭────────┬───────╮
│ person │ steps │
╞════════╪═══════╡
│ Ben    │     1 │
│ Cleo   │     2 │
│ Dev    │     3 │
╰────────┴───────╯
```

### Full-text search

SQLite's FTS5 full-text search works on graph data as well. Index the book
titles and genres, then search them:

```sql
CREATE VIRTUAL TABLE book_search USING fts5(title, genre);
INSERT INTO book_search
  SELECT cypher_prop(properties, '$.title'), cypher_prop(properties, '$.genre')
  FROM cypher_nodes WHERE cypher_has_label(labels, 'Book');

SELECT title FROM book_search WHERE book_search MATCH 'science' ORDER BY title;
```

```text
╭─────────────╮
│    title    │
╞═════════════╡
│ Dune        │
│ Neuromancer │
╰─────────────╯
```

## 16. Making queries fast

To find `p.name = 'Ada'`, Cypherlite has to look at every node unless there
is an index. Because properties live in JSON, you index the *expression* that
reads them, exactly as the translator writes it:

```sql
CREATE INDEX node_name ON cypher_nodes(cypher_prop(properties, '$.name'));
CREATE INDEX node_title ON cypher_nodes(cypher_prop(properties, '$.title'));
```

The shell's `.eqp on` shows the query plan of each statement, Cypher
included. The `SEARCH ... USING INDEX` line shows the index at work:

```sql
.eqp on
```

```cypher
MATCH (p:Person) WHERE p.name = 'Ada' RETURN p.born AS born;
```

```text
QUERY PLAN
`--SEARCH n0 USING INDEX node_name (<expr>=?)
╭──────╮
│ born │
╞══════╡
│ 1990 │
╰──────╯
```

```sql
.eqp off
```

The relationship table already has indexes on `(src, type)` and `(dst,
type)`, so following relationships from a known node is fast.

## 17. Using Cypherlite from C

Cypherlite has the full SQLite C API; Cypher statements go through the same
functions as SQL. Include the unchanged `sqlite3.h` and link with
`libcypherlite` (or `cypherlite.dll` / `libcypherlite.lib` on Windows):

```c
#include <stdio.h>
#include "sqlite3.h"

int main(void){
  sqlite3 *db;
  sqlite3_stmt *stmt;
  if( sqlite3_open("bookclub.db", &db)!=SQLITE_OK ) return 1;

  const char *q =
    "MATCH (p:Person)-[r:READ]->(b:Book) "
    "WHERE p.name = $reader "
    "RETURN b.title AS book, r.rating AS stars ORDER BY b.title";
  if( sqlite3_prepare_v2(db, q, -1, &stmt, 0)!=SQLITE_OK ){
    fprintf(stderr, "%s\n", sqlite3_errmsg(db));
    return 1;
  }
  sqlite3_bind_text(stmt, sqlite3_bind_parameter_index(stmt, "$reader"),
                    "Cleo", -1, SQLITE_STATIC);
  while( sqlite3_step(stmt)==SQLITE_ROW ){
    printf("%s: %d stars\n", sqlite3_column_text(stmt, 0),
           sqlite3_column_int(stmt, 1));
  }
  sqlite3_finalize(stmt);
  sqlite3_close(db);
  return 0;
}
```

```sh
cc -I build/cypherlite demo.c build/cypherlite/libcypherlite.a -lm -lpthread -ldl -o demo
./demo
```

Every other SQLite feature (WAL mode, backups, `ATTACH`, user functions) is
available too.

## 18. What Cypherlite does not support yet

Cypherlite implements a subset of openCypher. The test suites measure
exactly how much: run `make test` and open `build/cypherlite/test-report.md`,
or see the latest results on the project's GitHub Actions page. Notable
gaps today:

| Feature | Status |
|---------|--------|
| `OPTIONAL MATCH` | runs but returns wrong (duplicated) rows |
| `WITH`, `UNWIND`, `UNION`, `CALL` | not supported |
| `CASE`, `STARTS WITH`, `ENDS WITH`, `CONTAINS`, `=~` | not supported |
| `REMOVE` | not supported; `SET p.prop = null` stores a null instead |
| `CREATE ... RETURN` | not supported |
| `MERGE` on relationships or with `ON CREATE`/`ON MATCH` | not supported |
| Pattern predicates such as `WHERE (a)-[:KNOWS]->()` | not supported |
| Named paths, `shortestPath()` | not supported; see the recursive CTE in chapter 15 |
| Property maps inside `MATCH` patterns, e.g. `MATCH (p {name: 'Ada'})` | not supported; use `WHERE p.name = 'Ada'` |
| `ORDER BY` a column alias | not supported; order by the expression |
| String, list and type-conversion functions (`toUpper`, `keys`, `toString`, ...) | mostly not supported |
| `count(*)` when `MATCH` finds nothing | returns no row instead of `0` |
| Column names without `AS` | named after the generated SQL; use `AS` |

## 19. Where to go next

- The [openCypher project](https://opencypher.org) publishes the language
  reference: the
  [Cypher Query Language Reference, Version 9](https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf).
  Every example in it is part of Cypherlite's test suite
  (`cypherlite/test/opencypher9/`).
- The [openCypher TCK](https://github.com/opencypher/openCypher/tree/master/tck)
  is the official conformance test suite; it is vendored in
  `cypherlite/test/tck/` and run on every push.
- [`plans/`](../plans/) explains how Cypherlite translates Cypher to SQL.
