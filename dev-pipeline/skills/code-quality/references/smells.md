# Code smells

## Structure

- Long function: more than ~30 lines, or more than one responsibility.
- God object / large module: one module that knows about many domains.
- Long parameter list: more than 4 parameters, or several booleans.
- Boolean flag parameter that switches behaviour (`save(user, true)`) — split into two functions.
- Deep nesting: more than 2 levels of `if`/`for`/`try`.
- Dead code: unused functions, exports, branches, feature flags that are always on.
  An unused export, or an export that only tests use, is report only (it is
  public surface).
- Magic numbers and strings without a named constant.
- Feature envy: a function uses another object's data more than its own.
- Shotgun surgery: one small concept forced edits in many files — a module is missing.
- Duplicated logic: the same block in two places that will change together.

## Types

- Primitive obsession: raw string/number for money, IDs, email, status, dates.
  Use a type alias, enum, union, or small value object.
- Failure signalled by `null`/`-1`/`undefined` instead of a typed error or a result type.

## State and side effects

- Hidden side effect: a read-named function (`get`, `find`, `is`) writes something.
- Mutating input arguments.
- Shared mutable global or module-level state.
- Temporal coupling: `init()` must run before `run()`, not enforced by types or the constructor.
- Swallowed exception: empty `catch`, or a `catch` that only logs and continues.
- Catch-all that hides programming errors together with expected errors.

## Naming

- One verb per action across the codebase: `get` for reads; `create`,
  `update`, `delete` for writes. Do not mix `fetch`, `load`, `retrieve` for the same thing.
- Boolean names start with `is`, `has`, `can`, or `should`.
- Generic names (`data`, `result`, `item`, `tmp`) where a domain name exists.

## Comments

- Comment *why*, not *what*. A comment that restates the code is a smell —
  rename or split instead.
- `TODO` without a ticket reference.
