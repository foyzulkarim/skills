# Design patterns

Two kinds of finding: a pattern **used wrongly**, and a pattern **missing**
where its signal is present. Prefer the lightest form of a pattern — in
JS/TS a function, a map, or a small object usually beats a class hierarchy.

## Opportunities — signal → pattern

Suggest a pattern only when **both** the signal and its threshold are met.
For each suggestion, show a before → after sketch in 3–8 lines.

| Signal in the code | Pattern | Suggest only when |
|---|---|---|
| `switch`/`if` chain on a type or kind field, growing with each type | Strategy, or a map of handlers | 3+ branches, or the same chain in 2+ places |
| Behaviour depends on a status field; transition rules are spread over `if` chains | State | 3+ states with different behaviour |
| `new ConcreteX()` chosen by a condition, repeated in several callers | Factory function | the same creation logic in 2+ places |
| Constructor or function with many optional parameters, or several booleans | Options object; Builder only if construction has steps | 5+ parameters, several optional |
| The same before/after code (logging, timing, retry, auth check) around many functions | Decorator / middleware / higher-order function | 3+ wrapped call sites |
| Callers use a third-party API shape directly in many places | Adapter | 2+ call sites, or a current problem with the vendor shape (two versions in use, a migration in progress) |
| Many callers repeat the same multi-step sequence against one subsystem | Facade | 3+ call sites repeat the sequence |
| A publisher imports and calls every consumer when something changes | Observer / event emitter | 2+ consumers that the publisher should not know |
| Actions must be queued, retried, undone, or logged as data | Command | the need exists in this change, not as a future idea |
| Several functions or classes repeat one algorithm skeleton with different steps | A function that takes the varying steps (or Template Method) | 2+ copies of the skeleton |
| Leaves and groups of a tree are handled with type checks | Composite | a recursive structure is present |
| The same pure, expensive result is computed again with the same inputs | Memoization | the repeat is visible in a hot path (see `performance.md`) |

## Used wrongly

- Singleton used as a global for convenience — hides dependencies, blocks tests.
- Factory that returns exactly one concrete type — pure indirection.
- Strategy objects that still contain a `switch` on type — the pattern is not applied.
- Observer or event listener that is never unsubscribed — a leak.
- Repository that leaks ORM or SQL to the service layer, or holds business rules.
- Decorator or middleware chain where order matters but is not documented.
- Builder for an object with 2–3 fields.
- Adapter where the caller still references the adapted type.
- Generic abstraction with one concrete implementation in this change — YAGNI.
  A test double counts as an implementation.
- Pattern named in a class name (`UserServiceFactoryImpl`) with no pattern behaviour.
