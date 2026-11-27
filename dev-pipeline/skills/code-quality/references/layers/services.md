# Service layer rules

Applies to business logic.

- One service module owns one domain concept. If a service touches two domains, split it or move the logic to the owning service.
- Services depend on repository interfaces, not on database clients, ORMs, or HTTP clients. Receive dependencies through the constructor or function parameters.
- Do not `new` a repository, client, or logger inside a service. Inject it.
- Do not import from `src/api/` or any UI layer. Dependencies point inward only.
- Do not use a growing `switch` or `if/else` chain on a type field. If there are 3 or more cases, use a map of handlers or a strategy object.
- Do not use singletons for convenience. If something must be a single instance, create it once at composition root and inject it.
- Services return domain objects, not raw database rows and not HTTP response shapes.
- Every public service function has tests that use fake repositories, not mocks of every internal call.
