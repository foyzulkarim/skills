# API handler rules

Applies to route handlers and controllers.

- Handlers are thin. A handler does three things only: parse and validate input, call one service function, map the result to a response.
- No business logic in handlers. No database or ORM calls in handlers.
- Validate every input (body, query, params, headers) at the handler boundary with the project schema library before calling a service.
- Use the project's standard error response shape. Do not invent a new error format.
- Map known errors to HTTP status codes in one place (an error middleware or mapper), not in each handler.
- Do not leak internal error messages or stack traces to the client.
- Every new endpoint gets input validation, an auth check, and at least one test for the error path.
- Do not add a new endpoint if an existing one can take an optional parameter.
