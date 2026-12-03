# Service layer rules

Applies to business logic.

- One service module owns one domain concept. If a service touches two domains, split it or move the logic to the owning service.
- Services depend on repository interfaces, not on database clients, ORMs, or HTTP clients. Receive dependencies through the constructor or function parameters.
- Do not `new` a repository, client, or logger inside a service. Inject it.
- A repository interface with one production implementation and a test double is correct. It is not YAGNI.
- Do not import from `src/api/` or any UI layer. Dependencies point inward only.
- A `switch` or `if/else` chain on a type field that grows with each new type: use a map of handlers or a strategy object when the Strategy threshold in `patterns.md` is met (3+ branches, or the same chain in 2+ places).
- Do not use singletons for convenience. If something must be a single instance, create it once at composition root and inject it.
- Services return domain objects, not raw database rows and not HTTP response shapes.
- Every public service function has tests that use fake repositories, not mocks of every internal call.
