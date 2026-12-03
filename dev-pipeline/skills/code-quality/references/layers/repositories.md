# Repository rules

Applies to data access code. A rule marked **(report only)** describes a fix
that changes behaviour: put it under "Report only". Query safety (injection)
belongs to `/review`.

- A repository exposes domain operations (`findActiveUsers`, `saveOrder`), not query builders. Callers never see SQL, ORM query objects, or table names.
- No business rules in repositories. A repository does not decide if an order is valid. It stores and loads.
- Map database rows to domain objects inside the repository. Do not return raw rows.
- A query that can return many rows with no limit or pagination parameter is **(report only)**: a limit changes the results.
- Do not add a generic `query(sql)` escape hatch to the repository interface.
- A multi-step write outside a transaction is **(report only)**: a transaction changes the result of a partial failure.
- Index assumptions are documented in a comment above the query that depends on them.
