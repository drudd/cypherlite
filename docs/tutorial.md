# <img src="../cypherlite-icon.png" alt="A SQL table joined to three graph nodes" width="80" align="middle"> Cypherlite tutorial: graphs inside SQLite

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
11. [Expressions: CASE, text and lists](#11-expressions-case-text-and-lists)
12. [Changing the graph](#12-changing-the-graph)
13. [Deleting](#13-deleting)
14. [Transactions](#14-transactions)
15. [Parameters](#15-parameters)
16. [Graph and SQL together](#16-graph-and-sql-together)
17. [Making queries fast](#17-making-queries-fast)
18. [Using Cypherlite from your programs](#18-using-cypherlite-from-your-programs)
19. [What Cypherlite does not support yet](#19-what-cypherlite-does-not-support-yet)
20. [Where to go next](#20-where-to-go-next)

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

[![The book-club graph. Ada knows Ben, Ben knows Cleo, and Cleo knows Dev. READ arrows show each member’s rating for a book. WROTE arrows connect the four authors to their books.](diagrams/book-club.svg)](diagrams/book-club.svg)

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
Without `AS`, the column is named after the expression as you wrote it
(`p.name`). We'll look at `MATCH` and `ORDER BY` in detail soon.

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

### Matching text

`STARTS WITH`, `ENDS WITH` and `CONTAINS` compare parts of strings:

```cypher
MATCH (p:Person)
WHERE p.name STARTS WITH 'C' OR p.city ENDS WITH 'bi'
RETURN p.name AS name, p.city AS city ORDER BY name;
```

```text
╭──────┬─────────╮
│ name │  city   │
╞══════╪═════════╡
│ Cleo │ Lisbon  │
│ Dev  │ Nairobi │
╰──────┴─────────╯
```

`=~` matches a regular expression against the whole string. These
comparisons are case-sensitive; compare `toLower(...)` to ignore case:

```cypher
MATCH (b:Book)
WHERE b.title =~ '[A-E].*' OR toLower(b.title) CONTAINS 'hobbit'
RETURN b.title AS title ORDER BY title;
```

```text
╭────────────╮
│   title    │
╞════════════╡
│ Beloved    │
│ Dune       │
│ Emma       │
│ The Hobbit │
╰────────────╯
```

### Missing values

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

### Filtering on patterns

A pattern in `WHERE` is true when it exists. Who doesn't know anyone (yet)?

```cypher
MATCH (p:Person) WHERE NOT (p)-[:KNOWS]->() RETURN p.name AS loner;
```

```text
╭───────╮
│ loner │
╞═══════╡
│ Dev   │
╰───────╯
```

### Arithmetic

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

`ORDER BY` can use the names you gave columns with `AS`:

```cypher
MATCH (p:Person) RETURN p.name AS name, 2026 - p.born AS age ORDER BY age DESC;
```

```text
╭──────┬─────╮
│ name │ age │
╞══════╪═════╡
│ Dev  │  47 │
│ Ben  │  41 │
│ Ada  │  36 │
│ Cleo │  28 │
╰──────┴─────╯
```

Missing values (`null`) sort after everything else, and first when you sort
with `DESC`.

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

### Optional matches

`MATCH` drops the rows it cannot match. `OPTIONAL MATCH` keeps them and fills
the missing parts with `null`, like an outer join in SQL. Everyone, and whom
they know:

```cypher
MATCH (p:Person)
OPTIONAL MATCH (p)-[:KNOWS]->(f:Person)
RETURN p.name AS person, f.name AS knows ORDER BY person;
```

```text
╭────────┬───────╮
│ person │ knows │
╞════════╪═══════╡
│ Ada    │ Ben   │
│ Ben    │ Cleo  │
│ Cleo   │ Dev   │
│ Dev    │       │
╰────────┴───────╯
```

Combined with `count`, it reports zeros too. How many people read each book?

```cypher
MATCH (b:Book)
OPTIONAL MATCH (p:Person)-[:READ]->(b)
RETURN b.title AS book, count(p) AS readers ORDER BY readers DESC, book;
```

```text
╭─────────────┬─────────╮
│    book     │ readers │
╞═════════════╪═════════╡
│ Dune        │       3 │
│ Emma        │       2 │
│ Beloved     │       1 │
│ Neuromancer │       1 │
│ The Hobbit  │       0 │
╰─────────────┴─────────╯
```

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

### Named paths and shortest paths

Give a whole match a name with `p = ...`. `length(p)` counts its
relationships, and `nodes(p)` and `relationships(p)` list what it passes
through:

```cypher
MATCH p = (:Person {name: 'Ada'})-[:KNOWS*]->(:Person {name: 'Dev'})
RETURN length(p) AS hops, [n IN nodes(p) | n.name] AS chain;
```

```text
╭──────┬────────────────────────────╮
│ hops │           chain            │
╞══════╪════════════════════════════╡
│    3 │ ["Ada","Ben","Cleo","Dev"] │
╰──────┴────────────────────────────╯
```

`shortestPath()` keeps only the shortest way between two nodes (and
`allShortestPaths()` all ways of that length). How is Ada connected to the
book *Emma*, over any relationships, in either direction?

```cypher
MATCH p = shortestPath((:Person {name: 'Ada'})-[*]-(:Book {title: 'Emma'}))
RETURN length(p) AS hops, [n IN nodes(p) | coalesce(n.name, n.title)] AS route;
```

```text
╭──────┬──────────────────────╮
│ hops │        route         │
╞══════╪══════════════════════╡
│    2 │ ["Ada","Ben","Emma"] │
╰──────┴──────────────────────╯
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

### Chaining steps with WITH

`WITH` ends one part of a query and passes its results to the next, like a
pipe. It works like `RETURN`, so it can aggregate, sort and limit, and a
`WHERE` after it filters the results. Books read by more than one person,
with their average rating:

```cypher
MATCH (p:Person)-[r:READ]->(b:Book)
WITH b, count(*) AS readers, avg(r.rating) AS average
WHERE readers > 1
RETURN b.title AS book, readers, average ORDER BY average DESC;
```

```text
╭──────┬─────────┬─────────╮
│ book │ readers │ average │
╞══════╪═════════╪═════════╡
│ Dune │       3 │     4.0 │
│ Emma │       2 │     3.0 │
╰──────┴─────────┴─────────╯
```

The next part can `MATCH` again from what `WITH` passed on. Who is the most
active reader (by name, if there is a tie), and whom do they know?

```cypher
MATCH (p:Person)-[:READ]->(b:Book)
WITH p, count(b) AS books ORDER BY books DESC, p.name LIMIT 1
MATCH (p)-[:KNOWS]->(f:Person)
RETURN p.name AS reader, books, f.name AS knows;
```

```text
╭────────┬───────┬───────╮
│ reader │ books │ knows │
╞════════╪═══════╪═══════╡
│ Ben    │     2 │ Cleo  │
╰────────┴───────┴───────╯
```

### Lists: UNWIND and collect

`UNWIND` turns a list into rows, the opposite of `collect`. It is handy for
checking a list of values against the graph:

```cypher
UNWIND ['Dune', 'Emma', 'Ulysses'] AS wanted
OPTIONAL MATCH (b:Book {title: wanted})
RETURN wanted, b IS NOT NULL AS in_library ORDER BY wanted;
```

```text
╭─────────┬────────────╮
│ wanted  │ in_library │
╞═════════╪════════════╡
│ Dune    │ true       │
│ Emma    │ true       │
│ Ulysses │ false      │
╰─────────┴────────────╯
```

`IS NOT NULL` is a boolean, shown as `true` or `false`.

### Try it yourself

Which genre has the most pages in total?

<details>
<summary>Solution</summary>

```cypher
MATCH (b:Book)
RETURN b.genre AS genre, sum(b.pages) AS pages
ORDER BY pages DESC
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

## 11. Expressions: CASE, text and lists

`CASE` picks a value by condition, like `if` / `else if` / `else`:

```cypher
MATCH (b:Book)
RETURN b.title AS title,
       CASE WHEN b.pages > 400 THEN 'long' WHEN b.pages > 300 THEN 'medium' ELSE 'short' END AS length
ORDER BY b.pages DESC;
```

```text
╭─────────────┬────────╮
│    title    │ length │
╞═════════════╪════════╡
│ Emma        │ long   │
│ Dune        │ long   │
│ Beloved     │ medium │
│ The Hobbit  │ medium │
│ Neuromancer │ short  │
╰─────────────┴────────╯
```

String functions work as you would expect. `split` returns a list, and `[0]`
takes its first element; Cypher counts positions from 0:

```cypher
MATCH (a:Author)
RETURN a.name AS name, toUpper(a.name) AS shouting, size(a.name) AS letters,
       split(a.name, ' ')[0] AS first_name, substring(a.name, 0, 1) AS initial
ORDER BY name;
```

```text
╭──────────────────┬──────────────────┬─────────┬────────────┬─────────╮
│       name       │     shouting     │ letters │ first_name │ initial │
╞══════════════════╪══════════════════╪═════════╪════════════╪═════════╡
│ Frank Herbert    │ FRANK HERBERT    │      13 │ Frank      │ F       │
│ J. R. R. Tolkien │ J. R. R. TOLKIEN │      16 │ J.         │ J       │
│ Jane Austen      │ JANE AUSTEN      │      11 │ Jane       │ J       │
│ Toni Morrison    │ TONI MORRISON    │      13 │ Toni       │ T       │
│ William Gibson   │ WILLIAM GIBSON   │      14 │ William    │ W       │
╰──────────────────┴──────────────────┴─────────┴────────────┴─────────╯
```

`+` joins strings (and lists); `toString`, `toInteger` and `toFloat` convert
values, and `coalesce` picks the first value that is not `null`:

```cypher
MATCH (p:Person)
RETURN p.name + ' (' + toString(p.born) + ')' AS member, coalesce(p.email, 'no email') AS email
ORDER BY member;
```

```text
╭─────────────┬──────────╮
│   member    │  email   │
╞═════════════╪══════════╡
│ Ada (1990)  │ no email │
│ Ben (1985)  │ no email │
│ Cleo (1998) │ no email │
│ Dev (1979)  │ no email │
╰─────────────┴──────────╯
```

Lists have their own tools: `range`, `head`, `last`, slices such as
`n[1..3]`, and *list comprehensions*, which filter and transform a list in
one expression:

```cypher
WITH [1, 2, 3, 4, 5] AS n
RETURN range(1, 10, 3) AS stepped, [x IN n WHERE x % 2 = 0 | x * 10] AS evens_times_10,
       head(n) AS first, last(n) AS last, n[1..3] AS middle;
```

```text
╭────────────┬────────────────┬───────┬──────┬────────╮
│  stepped   │ evens_times_10 │ first │ last │ middle │
╞════════════╪════════════════╪═══════╪══════╪════════╡
│ [1,4,7,10] │ [20,40]        │     1 │    5 │ [2,3]  │
╰────────────┴────────────────┴───────┴──────┴────────╯
```

`all`, `any`, `none` and `single` test a condition on every element. Did
everyone who read *Dune* like it, and did anyone love it?

```cypher
MATCH (:Person)-[r:READ]->(:Book {title: 'Dune'})
WITH collect(r.rating) AS ratings
RETURN all(x IN ratings WHERE x >= 3) AS everyone_liked_it,
       any(x IN ratings WHERE x = 5) AS someone_loved_it;
```

```text
╭───────────────────┬──────────────────╮
│ everyone_liked_it │ someone_loved_it │
╞═══════════════════╪══════════════════╡
│ true              │ true             │
╰───────────────────┴──────────────────╯
```

A *map projection* builds a map from a node: `.name` copies a property,
`key: expression` adds a value, and `.*` would copy every property. A
*pattern comprehension* collects something for each match of a pattern:

```cypher
MATCH (p:Person {name: 'Ben'})
RETURN p {.name, .city, books: [(p)-[:READ]->(b:Book) | b.title]} AS profile;
```

```text
╭────────────────────────────────────────────────────────╮
│                        profile                         │
╞════════════════════════════════════════════════════════╡
│ {"name":"Ben","city":"Berlin","books":["Dune","Emma"]} │
╰────────────────────────────────────────────────────────╯
```

`reduce` folds a list into one value, and `EXISTS { ... }` asks whether a
pattern (with its own `WHERE`) has any match:

```cypher
MATCH (p:Person)-[r:READ]->(:Book)
WITH p, collect(r.rating) AS ratings
RETURN p.name AS reader, reduce(total = 0, x IN ratings | total + x) AS stars
ORDER BY reader;
```

```text
╭────────┬───────╮
│ reader │ stars │
╞════════╪═══════╡
│ Ada    │     5 │
│ Ben    │     7 │
│ Cleo   │     9 │
│ Dev    │     7 │
╰────────┴───────╯
```

```cypher
MATCH (b:Book)
WHERE EXISTS { MATCH (:Person)-[r:READ]->(b) WHERE r.rating = 5 }
RETURN b.title AS loved ORDER BY loved;
```

```text
╭─────────────╮
│    loved    │
╞═════════════╡
│ Beloved     │
│ Dune        │
│ Neuromancer │
╰─────────────╯
```

### Dates, times and durations

`date`, `localtime`, `time`, `localdatetime`, `datetime` and `duration`
make temporal values from ISO 8601 text or from a map of fields. They have
components such as `.year` and `.hour`, and durations add to them:

```cypher
RETURN date('2026-12-04') + duration('P2W') AS due,
       duration.between(date('1990-05-01'), date('2026-12-04')) AS age,
       date({year: 2026, week: 49, dayOfWeek: 5}) AS from_week;
```

```text
╭────────────┬──────────┬────────────╮
│    due     │   age    │ from_week  │
╞════════════╪══════════╪════════════╡
│ 2026-12-18 │ P36Y7M3D │ 2026-12-04 │
╰────────────┴──────────┴────────────╯
```

```cypher
WITH datetime('2026-12-04T19:30+01:00') AS meeting
RETURN meeting.hour AS hour, date(meeting) AS day,
       meeting + duration({hours: 2, minutes: 30}) AS ends;
```

```text
╭──────┬────────────┬────────────────────────╮
│ hour │    day     │          ends          │
╞══════╪════════════╪════════════════════════╡
│   19 │ 2026-12-04 │ 2026-12-04T22:00+01:00 │
╰──────┴────────────┴────────────────────────╯
```

Stored in a property, a list or a map, a temporal value keeps its type: it
compares and sorts as a date or time, durations add to it, and it has its
components (`n.joined.year`).
Use a named zone when a date and time should follow local clock changes.
For example, `datetime('2024-03-09T12:00[America/New_York]') + duration('P1D')`
is noon the next day, after the switch to daylight saving time. Adding
`duration('PT24H')` gives 13:00. In a spring gap the clock advances by the
size of the gap. In an autumn overlap an unqualified local time selects the
earlier instant. An explicit offset can select the later one.

## 12. Changing the graph

`SET` changes properties. Use `MATCH` to find what to change:

```cypher
MATCH (p:Person) WHERE p.name = 'Dev' SET p.city = 'Mombasa';
```

Set several properties at once by separating them with commas. A write can
end with `RETURN` to show what it changed:

```cypher
MATCH (b:Book) WHERE b.title = 'Dune'
SET b.series = 'Dune Chronicles', b.volume = 1
RETURN b.series AS series, b.volume AS volume;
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

`REMOVE` takes properties and labels away again. (Setting a property to
`null` removes it too.)

```cypher
MATCH (p:Person) WHERE p.name = 'Ben' REMOVE p.email RETURN p.name AS name, keys(p) AS properties;
```

```text
╭──────┬────────────────────────╮
│ name │       properties       │
╞══════╪════════════════════════╡
│ Ben  │ ["name","born","city"] │
╰──────┴────────────────────────╯
```

```cypher
MATCH (p:Person) WHERE p.name = 'Ada' REMOVE p:Organiser RETURN labels(p) AS labels;
```

```text
╭────────────╮
│   labels   │
╞════════════╡
│ ["Person"] │
╰────────────╯
```

`CREATE` can return what it made, too:

```cypher
CREATE (g:Genre {name: 'fantasy'}) RETURN g.name AS name, labels(g) AS labels;
```

```text
╭─────────┬───────────╮
│  name   │  labels   │
╞═════════╪═══════════╡
│ fantasy │ ["Genre"] │
╰─────────┴───────────╯
```

`MERGE` finds a pattern or, if it does not exist, creates it, so you can run
it safely more than once. `ON CREATE SET` and `ON MATCH SET` say what to do
in each case:

```cypher
MERGE (g:Genre {name: 'science fiction'})
ON CREATE SET g.note = 'added'
ON MATCH SET g.note = 'already there'
RETURN g.name AS genre, g.note AS note;
```

```text
╭─────────────────┬───────╮
│      genre      │ note  │
╞═════════════════╪═══════╡
│ science fiction │ added │
╰─────────────────┴───────╯
```

```cypher
MERGE (g:Genre {name: 'science fiction'})
ON CREATE SET g.note = 'added'
ON MATCH SET g.note = 'already there'
RETURN g.name AS genre, g.note AS note;
```

```text
╭─────────────────┬───────────────╮
│      genre      │     note      │
╞═════════════════╪═══════════════╡
│ science fiction │ already there │
╰─────────────────┴───────────────╯
```

```cypher
MATCH (g:Genre) RETURN count(*) AS genres;
```

```text
╭────────╮
│ genres │
╞════════╡
│      2 │
╰────────╯
```

`MERGE` files each book under its genre once. The path `p` refers to the
book and its genre whether the relationship already exists or the query
creates it. Counting these paths gives the number of books in each genre.

```cypher
MATCH (b:Book), (g:Genre) WHERE b.genre = g.name
MERGE p = (b)-[:IN_GENRE]->(g)
RETURN g.name AS genre, count(p) AS books ORDER BY genre;
```

```text
╭─────────────────┬───────╮
│      genre      │ books │
╞═════════════════╪═══════╡
│ fantasy         │     1 │
│ science fiction │     2 │
╰─────────────────┴───────╯
```

### Subqueries and loops

`CALL { ... }` runs a subquery for each row. `WITH p` at its start brings in
a variable from outside; what the subquery returns joins the row:

```cypher
MATCH (p:Person)
CALL { WITH p MATCH (p)-[r:READ]->() RETURN avg(r.rating) AS average }
RETURN p.name AS reader, average ORDER BY reader;
```

```text
╭────────┬─────────╮
│ reader │ average │
╞════════╪═════════╡
│ Ada    │     5.0 │
│ Ben    │     3.5 │
│ Cleo   │     4.5 │
│ Dev    │     3.5 │
╰────────┴─────────╯
```

`EXISTS { ... }`, `COUNT { ... }` and `COLLECT { ... }` evaluate full
read subqueries (including `WITH`, `UNWIND`, `OPTIONAL MATCH`, `UNION`,
`ORDER BY`, `LIMIT` and aggregation) as expressions:

```cypher
MATCH (p:Person)
WHERE EXISTS {
  MATCH (p)-[r:READ]->(b:Book)
  WITH avg(r.rating) AS avg_rating
  WHERE avg_rating >= 4.5
  RETURN avg_rating
}
RETURN p.name AS reader,
       COLLECT {
         MATCH (p)-[r:READ]->(b:Book)
         WITH b.title AS title, r.rating AS rating
         ORDER BY rating DESC, title
         RETURN title
       } AS books
ORDER BY reader;
```

```text
╭────────┬────────────────────────╮
│ reader │         books          │
╞════════╪════════════════════════╡
│ Ada    │ ["Dune"]               │
│ Cleo   │ ["Neuromancer","Dune"] │
╰────────┴────────────────────────╯
```

`FOREACH` runs updates for each element of a list. Mark everyone on the
chain of friends from Ada to Dev, check, and remove the mark again:

```cypher
MATCH p = (:Person {name: 'Ada'})-[:KNOWS*]->(:Person {name: 'Dev'})
FOREACH (n IN nodes(p) | SET n.on_chain = true);
```

```cypher
MATCH (p:Person) WHERE p.on_chain RETURN count(p) AS on_chain;
MATCH (p:Person) REMOVE p.on_chain;
```

```text
╭──────────╮
│ on_chain │
╞══════════╡
│        4 │
╰──────────╯
```

## 13. Deleting

`DELETE` removes relationships. Dev didn't enjoy *Emma*; let's remove that
review:

```cypher
MATCH (p:Person)-[r:READ]->(b:Book)
WHERE p.name = 'Dev' AND b.title = 'Emma'
DELETE r;
```

A node that still has relationships cannot be deleted on its own; Cypherlite
refuses, so no relationship is left pointing at nothing:

<!-- not-tested -->
```cypher
MATCH (g:Genre {name: 'fantasy'}) DELETE g;
```

```text
Error near line 1: Cannot delete node<15>, because it still has relationships. To delete this node, you must first delete its relationships or use DETACH DELETE.
```

Delete the relationships in the same `DELETE`, or use `DETACH DELETE`, which
removes a node together with all of its relationships. Let's remove the
genre nodes we made:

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


## 14. Transactions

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

## 15. Parameters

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
[chapter 18](#18-using-cypherlite-from-your-programs).

## 16. Graph and SQL together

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

SQLite's JSON functions read it: `json_extract(properties, '$.name')`
reads a property (this is exactly what Cypher's `p.name` compiles to), and
Cypherlite's `cypher_has_label(labels, 'Book')` tests for a label.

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
SELECT l.member, l.title, json_extract(friend.properties, '$.name') AS recommended_by
FROM loans l
JOIN cypher_nodes me     ON json_extract(me.properties, '$.name') = l.member
JOIN cypher_edges k      ON k.src = me.id AND k.type = 'KNOWS'
JOIN cypher_nodes friend ON friend.id = k.dst
JOIN cypher_edges r      ON r.src = friend.id AND r.type = 'READ'
JOIN cypher_nodes b      ON b.id = r.dst AND json_extract(b.properties, '$.title') = l.title
WHERE json_extract(r.properties, '$.rating') >= 4;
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
SELECT json_extract(properties, '$.title') AS title,
       json_extract(properties, '$.year')  AS year,
       json_extract(properties, '$.genre') AS genre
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
  SELECT id, 0 FROM cypher_nodes WHERE json_extract(properties, '$.name') = 'Ada'
  UNION
  SELECT e.dst, r.steps + 1 FROM reach r JOIN cypher_edges e ON e.src = r.id AND e.type = 'KNOWS'
)
SELECT json_extract(n.properties, '$.name') AS person, min(steps) AS steps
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
  SELECT json_extract(properties, '$.title'), json_extract(properties, '$.genre')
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

### Your own procedures

Cypher's `CALL` runs procedures. Besides the built-in ones (`CALL
db.labels()` lists the labels), you can define your own with an SQL
query: a `cypher_procedure` virtual table, named after the procedure, takes
the procedure's signature and a `SELECT` whose parameters (`:member`) are
the arguments.

```sql
CREATE VIRTUAL TABLE "club.loans" USING cypher_procedure(
  '(member :: STRING?) :: (title :: STRING?, due :: STRING?)',
  'SELECT title, due FROM loans WHERE member = :member ORDER BY due');
```

Now Cypher can call it, and its arguments can come from the graph. Which
books do the people Ben knows have on loan?

```cypher
MATCH (:Person {name: 'Ben'})-[:KNOWS]->(friend)
CALL club.loans(friend.name) YIELD title, due
RETURN friend.name AS friend, title, due;
```

```text
╭────────┬────────────┬────────────╮
│ friend │   title    │    due     │
╞════════╪════════════╪════════════╡
│ Cleo   │ The Hobbit │ 2026-12-30 │
╰────────┴────────────┴────────────╯
```

## 17. Making queries fast

To find `p.name = 'Ada'`, Cypherlite has to look at every node unless there
is an index. Create one with Cypher's `CREATE INDEX`:

```cypher
CREATE INDEX person_name FOR (p:Person) ON (p.name);
CREATE INDEX book_title FOR (b:Book) ON (b.title);
```

Properties live in JSON, so this creates an SQL index on the *expression*
that reads the property, exactly as the translator writes it. The shell's
`.eqp on` shows the query plan of each statement, Cypher included. The
`SEARCH ... USING INDEX` line shows the index at work:

```sql
.eqp on
```

```cypher
MATCH (p:Person) WHERE p.name = 'Ada' RETURN p.born AS born;
```

```text
QUERY PLAN
`--SEARCH n1 USING INDEX person_name (<expr>=?)
╭──────╮
│ born │
╞══════╡
│ 1990 │
╰──────╯
```

```sql
.eqp off
```

`CREATE INDEX FOR (p:Person) ON (p.name)` indexes only `:Person` nodes, so
SQLite searches `person_name` without reading `cypher_node_labels` first.
For queries without a property index, `(n:Label)` uses
`cypher_node_labels`, a table of (label, node) pairs that Cypherlite keeps up
to date, so that a label alone is enough to find nodes quickly.

`EXPLAIN` and `EXPLAIN QUERY PLAN` work in front of Cypher statements too,
and `cypher_sql()` shows the SQL a Cypher statement compiles to:

```sql
.mode list
SELECT cypher_sql('MATCH (b:Book) WHERE b.year < 1900 RETURN b.title') AS sql;
.mode box
```

```text
sql
SELECT cypher_get(n1.properties,'title',1) AS "b.title" FROM cypher_nodes n1 WHERE 1 AND (n1.id IN (SELECT node_id FROM cypher_node_labels WHERE label='Book')) AND ((cypher_get(n1.properties,'year') < 1900 AND cypher_isnum(cypher_get(n1.properties,'year'))))
```

`b.title` became `cypher_get(properties, 'title', 1)` (the `1` marks a
value the query returns), `:Book` a lookup in `cypher_node_labels`, and
`b.year < 1900` a comparison that also checks that the year is a number,
because in Cypher values of different types are not ordered.

A *uniqueness constraint* stops two nodes with the same label from having
the same value for a property:

```cypher
CREATE CONSTRAINT unique_title FOR (b:Book) REQUIRE b.title IS UNIQUE;
```

<!-- not-tested -->
```cypher
CREATE (:Book {title: 'Dune'});
```

```text
Error near line 1: ConstraintVerificationFailed: UNIQUE constraint failed: index 'unique_title'
```

`DROP INDEX name` and `DROP CONSTRAINT name` remove them again:

```cypher
DROP CONSTRAINT unique_title;
```

The relationship table already has indexes on `(src, type)`, `(dst, type)`
and `(type, src)`, so following relationships from a known node, and finding
the relationships of one type, is fast. To read a node's relationships in
the order of a property, index them in one direction:

```cypher
CREATE INDEX read_rating FOR ()-[r:READ]->() ON (r.rating);
MATCH (:Person {name: 'Ben'})-[r:READ]->(b)
RETURN b.title AS book, r.rating AS stars ORDER BY r.rating DESC;
```

```text
╭──────┬───────╮
│ book │ stars │
╞══════╪═══════╡
│ Emma │     4 │
│ Dune │     3 │
╰──────┴───────╯
```

Each person's `READ` relationships are now kept in rating order, so when a
query starts from one node, SQLite reads them already sorted.
`()<-[r:READ]-()` keeps each book's `READ` relationships in order instead,
and `()-[r:READ]-()` indexes the rating alone.

`shortestPath()` and `allShortestPaths()` search breadth-first, from both
ends when both nodes are known, and stop at the first length that connects
them. A minimum length above 1, properties in the relationship pattern, or a
`WHERE` that names the path or its relationships decide which paths count,
so with those Cypherlite walks the paths one by one instead.

For a property you filter on a lot, `CREATE PROPERTY COLUMN FOR (n) ON
(n.title)` adds a generated column `prop_title` to `cypher_nodes`. Cypherlite
then compares the column instead of reading the JSON, `CREATE INDEX FOR`
indexes the column, and plain SQL can use it too.

A quantifier (`all()`, `any()`, `none()`, `single()`) over a literal list of
up to 8 elements tests each element directly, without building the list as
JSON, and one over `range(...)` reads the integers as it goes. Either way the
answer is the same as for any other list.

## 18. Using Cypherlite from your programs

### From C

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

### From Python and Node.js

`bindings/python/cypherlite.py` is a small module with no dependencies. It
loads the Cypherlite library and returns rows with Cypher values as Python
values (booleans, lists, maps; nodes as dicts):

```python
import cypherlite                      # bindings/python/cypherlite.py

db = cypherlite.connect("bookclub.db")
for row in db.execute("MATCH (p:Person) WHERE p.born < $year RETURN p.name AS name",
                      {"year": 1990}):
    print(row["name"])
```

`bindings/node/cypherlite.js` does the same for Node.js, through the
`cypherlite` shell:

```js
const cypherlite = require('./bindings/node/cypherlite');
const db = cypherlite.open('bookclub.db');
console.log(db.query("MATCH (b:Book) RETURN b.title AS title ORDER BY title"));
```

### Loading data in bulk

`cypherlite/tool/cypher-import.py` loads CSV, JSON or JSON-lines files. It
sends the rows in batches to one `UNWIND $rows AS row CREATE ...` statement,
inside one transaction:

```sh
python3 cypherlite/tool/cypher-import.py bookclub.db nodes members.csv --label Person
python3 cypherlite/tool/cypher-import.py bookclub.db relationships knows.csv \
        --type KNOWS --from Person:name --to Person:name
```

The same pattern works from any program: pass a list of maps as one
parameter and `UNWIND` it.

### Loading CSV files with LOAD CSV

Cypher's `LOAD CSV` reads a CSV file into rows, one per line. Reading files
from a query is off by default, because an application may run queries that
contain untrusted input. For the same reason no SQL or Cypher statement can
turn it on: the program that opens the database names the directory that
queries may read from. In the `cypherlite` shell, set the environment
variable `CYPHERLITE_IMPORT_DIR` when you start it (this also works for the
Node.js binding, which runs the shell):

```sh
CYPHERLITE_IMPORT_DIR=/home/me/bookclub-import ./build/cypherlite/cypherlite bookclub.db
```

Only the shell reads that variable; the library ignores its environment.
From Python, call `db.set_import_dir("/home/me/bookclub-import")`
(`set_import_dir(None)` turns it off), and from C,
`cypherlite_set_import_dir(db, "/home/me/bookclub-import")`, declared in
`cypherlite/src/cypher.h`. A URL `file:///members.csv` then means
`/home/me/bookclub-import/members.csv`. Only `file:` URLs are read, and a
path that leads out of the directory (through `..` or a symbolic link) is
refused. Given this `members.csv`:

```csv
name,born,city
Eva,1993,Lisbon
Finn,,Oslo
```

`WITH HEADERS` makes each row a map keyed by the first line:

<!-- not-tested -->
```cypher
LOAD CSV WITH HEADERS FROM 'file:///members.csv' AS row
RETURN row.name AS name, row.born AS born, row.city AS city;
```

```text
╭──────┬──────┬────────╮
│ name │ born │  city  │
╞══════╪══════╪════════╡
│ Eva  │ 1993 │ Lisbon │
│ Finn │      │ Oslo   │
╰──────┴──────┴────────╯
```

Every value is a string, and an empty field is `null` (a quoted empty field,
`""`, is the empty string). Convert values as you store them:

<!-- not-tested -->
```cypher
LOAD CSV WITH HEADERS FROM 'file:///members.csv' AS row
MERGE (p:Person {name: row.name})
SET p.born = toInteger(row.born);
```

Without `WITH HEADERS`, each row is a list of strings, and
`FIELDTERMINATOR` sets another delimiter, such as `FIELDTERMINATOR '|'` or
`FIELDTERMINATOR '\t'`. Quoted fields may contain the delimiter, line breaks
and doubled quotes (`""`), and a UTF-8 byte order mark is skipped.
`linenumber()`, `file()` and `USING PERIODIC COMMIT` are not supported.

## 19. What Cypherlite does not support yet

Cypherlite runs every example in the openCypher 9 reference: every clause
(`MATCH`, `OPTIONAL MATCH`, `MANDATORY MATCH`, `WHERE`, `WITH`, `UNWIND`, `RETURN`, `UNION`, `CALL { }`,
`CREATE`, `MERGE` with `ON CREATE`/`ON MATCH`, `SET`, `REMOVE`, `DELETE`,
`DETACH DELETE`, `FOREACH`), named and shortest paths, list and pattern
comprehensions, map projections, quantifiers, `reduce`, full read subqueries in
`EXISTS { }`, `COUNT { }` and `COLLECT { }`,
temporal values, `NaN` (`0.0 / 0.0` stays `NaN` in comparisons, sorting,
aggregates and stored properties), and the string, list, number, statistics
and conversion functions. The test suites measure exactly how much: run `make test` and open
`build/cypherlite/test-report.md`, or see the latest results on the project's
GitHub Actions page.

Notable gaps today:

| Feature | Status |
|---------|--------|
| Procedures that change the graph | a procedure you define is a `SELECT` (see [Your own procedures](#your-own-procedures)), so it can read but not write; the only built-in one that writes is the reference's example `addNodeToIndex()` |
| Some type errors (such as `1 + true` in a few places) | not always raised |
| Variable-length relationships (`*`) | correct, but they enumerate every path; give an upper bound such as `*1..5` on large, densely connected graphs |

## 20. Where to go next

- The [openCypher project](https://opencypher.org) publishes the language
  reference: the
  [Cypher Query Language Reference, Version 9](https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf).
  Every example in it is part of Cypherlite's test suite
  (`cypherlite/test/opencypher9/`).
- The [openCypher TCK](https://github.com/opencypher/openCypher/tree/master/tck)
  is the official conformance test suite; it is vendored in
  `cypherlite/test/tck/` and run on every push.
- [`plans/`](../plans/) explains how Cypherlite translates Cypher to SQL.
