# Performance Check

_Read `_protocol.md` first._

**Scope:** service layer, query code, data processing, request handlers.
**Report section title:** `Performance`

## Severity Calibration

- 🔴 Critical: O(n²)/O(n³) on unbounded input, unbounded memory growth, API list response with no pagination
- 🟠 High: Non-DB N+1 in hot path, large payload buffered in memory
- 🟡 Medium: Unnecessary deep clone
- 💭 Low: Minor optimization opportunity, cosmetic efficiency improvement
- ⚠️ Manual: Cannot verify from code — developer must check manually

**This check owns unbounded in-memory growth** (arrays and maps that grow without limit). The runtime-behavior check does not flag it.

**Owned by other checks — do not flag them here:** all database/ORM items, including N+1, unbounded queries, indexes, repeated queries, and connection pools (database-patterns); event-loop blocking, including sync operations in a request handler, and listeners, timers, and closures (runtime-behavior); sequential `await` and `Promise.all` (async-patterns); swallowed errors and resource cleanup in an error path (error-handling); middleware order (express-patterns); re-renders (react-patterns); the bundle size of a new dependency (config-dependencies).

## Focus Areas

### Algorithm & Complexity

- Time complexity of algorithms — flag O(n²), O(n³) patterns
- Space complexity and memory usage
- Unnecessary computations inside loops
- Large data structure operations (deep clones, large array copies)
- Batch processing opportunities (individual API calls that could be batched)

### N+1 Patterns (Non-Database)

- Repeated identical API calls or computation inside a loop when a single call/batch would work
- Note: **database/ORM N+1 is owned by the database-patterns check** — this check handles non-DB N+1 only (pure API call loops, repeated computation, etc.)

### API Responses (if applicable)

- Large payloads streamed rather than buffered in memory
- Response compression enabled for large responses

### Memory & Resources

- No unbounded in-memory collections (arrays/maps that grow without limit)

### Caching & Network

- Cache-friendly patterns where appropriate (HTTP cache headers, memoization)
- External API calls have timeouts configured

## Check-Specific Rules

- False-positive addition: sequential patterns may be intentional (ordering guarantees) — check comments before flagging.
- For each finding, estimate impact: how would this behave with 10x, 100x, 1000x data?
- Findings table adds an **Impact** column (e.g., "N queries per request, N = list size") between Issue and Recommendation.

## Comment Guidance

- Quantify the impact: "With N records, this means N queries per request."
