# Repository rules

Applies to data access code.

- A repository exposes domain operations (`findActiveUsers`, `saveOrder`), not query builders. Callers never see SQL, ORM query objects, or table names.
- No business rules in repositories. A repository does not decide if an order is valid. It stores and loads.
- Map database rows to domain objects inside the repository. Do not return raw rows.
- Every query that can return many rows takes a limit or pagination parameter.
- Never build SQL by string concatenation with user input. Use parameters.
- Do not add a generic `query(sql)` escape hatch to the repository interface.
- Wrap multi-step writes in a transaction. Do not leave partial writes possible.
- Index assumptions are documented in a comment above the query that depends on them.
