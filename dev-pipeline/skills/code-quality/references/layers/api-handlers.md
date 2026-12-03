# API handler rules

Applies to route handlers and controllers. A rule marked **(report only)**
describes a fix that changes behaviour: put it under "Report only". Security
(authentication, authorization, injection, error leaks) belongs to `/review`.

- Handlers are thin. A handler does three things only: parse and validate input, call one service function, map the result to a response.
- No business logic in handlers. No database or ORM calls in handlers.
- Validation lives at the handler boundary and uses the project schema library. Duplicated or scattered validation is a finding. Missing validation is **(report only)**: adding it changes which requests succeed.
- Use the project's standard error response shape. A handler with its own error format is **(report only)**: a fix changes the response.
- Map known errors to HTTP status codes in one place (an error middleware or mapper), not in each handler. Keep every status code the same when you move the mapping.
- Every endpoint has at least one test for the error path.
- A new endpoint where an existing one could take an optional parameter is **(report only)**: endpoint design is a project decision.
