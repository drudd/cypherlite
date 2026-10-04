Cypherlite is a graph engine on top of SQLite that supports both SQL and Cypher queries. Users can enjoy the traditional SQLite features as well as using Cypher graph language in addition to SQL langauge to extract records and update them (https://s3.amazonaws.com/artifacts.opencypher.org/openCypher9.pdf)

## Layout

- `sqlite/` - SQLite source tree (public domain), imported from upstream check-in 431b85963f, with the Cypher extension under `sqlite/ext/cypher/`.
- `plans/` - design notes.

## License

Cypherlite's own code is licensed under the Apache License 2.0 (see `LICENSE`). The SQLite source it builds on is in the public domain.
