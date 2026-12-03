# Performance

## Complexity (Big-O)

For each function in scope with loops, recursion, or collection operations:

1. State its time complexity in named inputs — `O(n·m)` where
   `n = orders.length`, `m = refunds.length`. Add space complexity when it matters.
2. Find the lowest bound achievable **with the same output**.
3. Flag it only when the achievable bound is lower **and** the input can be
   large (unbounded collections, user data, query results). When `n` is small
   and fixed (enum values, a config list), there is no finding. Put only
   flagged functions in the report table, with their input size.

Hidden costs to look for:

| Code | Cost | Usually achievable |
|---|---|---|
| `includes` / `indexOf` / `find` / `filter` on an array inside a loop | O(n·m) | O(n + m) with a `Set` or `Map` built once |
| Nested loops that match items by a key | O(n·m) | O(n + m + k) by indexing one side in a `Map` of lists, `k` = matched pairs |
| `{ ...acc, [k]: v }` or `[...acc, x]` inside `reduce` | O(n²) | O(n) by mutating a local accumulator |
| `array.shift()` / `unshift()` in a loop | O(n²) | O(n) with an index pointer, or `push` + one `reverse` |
| `sort` inside a loop | O(k · n log n) | sort once outside the loop |
| `arr.filter(...).length > 0` to test existence | O(n), no early exit | `some` (stops at the first match) |
| Recursion over overlapping subproblems with no memo | exponential | polynomial with memoization |
| Repeated `JSON.parse(JSON.stringify(x))` deep clone in a hot path | O(size) per call | clone once outside the loop, only when no iteration changes the clone |

Before you classify a change as safe, check that the output is the same:

- Duplicates and order. A join must keep every matched pair, in the same order.
- Which match wins. `find` returns the first match, so an index must keep the
  first entry for each key.
- Value types. `structuredClone` is not a safe swap for a JSON round trip: it
  keeps `Date`, `Map`, and `undefined` values that JSON converts or drops.
- Shared state. One clone reused across iterations shares mutations.

Write the suggestion as "O(n²) → O(n) with a `Set` of ids", and show the change in 3–8 lines.

## Data access

- N+1 query: a query inside a loop. Batch or join.
- Loading a full collection to count it or to check existence.
- Unbounded query with no limit or pagination — report only: a limit changes
  the results.

## Premature optimisation

- Caching or micro-optimisation with no measurement and no stated need is
  itself a finding (KISS). Do not suggest an optimisation that makes the code
  harder to read unless the complexity gain is real for realistic input sizes.
