# Design principles

Report a finding only when you can point at a line or a function. Each entry
gives the signal to look for and the usual remedy.

## SOLID

- **SRP** — the module has more than one reason to change (validation +
  persistence + email in one function or class). Remedy: split by reason to change.
- **OCP** — a `switch`/`if` chain on a type field that grows with each new
  type. Remedy: a map of handlers or a strategy (see `patterns.md`).
- **LSP** — a subclass or implementation throws "not supported", or changes
  the contract (returns `null` where the parent never did, accepts less input).
  Remedy: fix the hierarchy, or stop inheriting.
- **ISP** — a wide interface where implementers leave methods empty or
  throwing. Remedy: split into role interfaces.
- **DIP** — a high-level module constructs its own low-level dependency
  (`new Db()`, `new HttpClient()`), or imports a concrete client where an
  interface should be. Remedy: inject the dependency.

## DRY

- The same **knowledge** (a business rule, a formula, a mapping) lives in two
  places that must change together. Remedy: one owner, others call it.
- Not DRY: code that only *looks* similar but changes for different reasons.
  Merging it couples two things — leave it.

## KISS

- Clever code where plain code works: nested ternaries, a `reduce` doing three
  jobs, a regex where a string method works, metaprogramming, dynamic keys.
- Remedy: the plainest form a new team member reads at first sight.

## YAGNI

- An interface, factory, generic helper, config option, or parameter with one
  concrete use in this change.
- A parameter that every caller passes the same value for.
- Not YAGNI: an interface with one production implementation and a test
  double (a fake or an in-memory implementation). Search the tests for
  implementations before you report it. For services, `layers/services.md`
  takes precedence.
- Remedy: inline it; add the abstraction when the second use arrives.

## Law of Demeter (tell, don't ask)

- Chains that reach through objects: `order.customer.address.country.code`, or
  `a.getB().getC().doThing()`.
- Code that reads an object's state, decides, then writes the object's state.
- Remedy: ask the owner to do it (`order.shippingCountry()`).

## Composition over inheritance

- Inheritance used only to share code, not to model "is a".
- A hierarchy deeper than 2 levels, or a subclass that overrides a method to
  turn off parent behaviour.
- Remedy: compose small parts; pass behaviour in as a function or object.

## Separation of concerns / command–query separation

- A function that returns data **and** changes state.
- I/O mixed into pure calculation, so the calculation cannot be tested alone.
- Remedy: split the query from the command; keep the calculation pure and do
  the I/O at the edge.

## Layering and architecture

- Business logic in a controller, route handler, UI component, or database trigger.
- A dependency pointing outward: a service imports from the API or UI layer.
- Circular imports between modules.
- Leaky abstraction: the caller must know internals to use the function correctly.
- A domain object shaped like a database row or an HTTP response.
- A new endpoint, table, or module where an existing one could be extended —
  report only: endpoint and schema design is a project decision.

The per-layer rules are in `layers/*.md`.

## When principles conflict

DRY against YAGNI, OCP against KISS: prefer the version with fewer moving
parts today. A principle is a tool to make the code simpler — if applying it
adds more concepts than it removes, it is not a finding.
