# Error Handling & Observability Check

_Read `_protocol.md` first._

**Scope:** service layer, middleware, async handlers, logging calls.
**Report section title:** `Error Handling & Observability`

## Severity Calibration

- 🔴 Critical: Swallowed error causing silent data corruption or incorrect state
- 🟠 High: Missing resource cleanup in error path (resource leak)
- 🟡 Medium: Poor error message quality
- 💭 Low: Minor logging improvement, additional context opportunity
- ⚠️ Manual: Cannot verify from code — developer must test manually (e.g., observe log output at runtime)

**This check owns resource leaks in an error path** (async and sync) **and swallowed errors.** The async-patterns, code-quality, performance, and database-patterns checks do not flag them.

**Owned by other checks — do not flag them here:** unhandled rejections (async-patterns); sensitive data in logs and internal details in an error response (security).

## Focus Areas

- **Try-catch appropriateness and specificity:** Is the right scope being caught? Are specific error types caught rather than swallowing everything?
- **Error message clarity:** Do error messages include enough context to diagnose the issue in production?
- **Logging quality:** Appropriate levels used (debug for trace, info for events, warn for recoverable issues, error for failures)
- **Graceful degradation:** When a dependency fails, does the code degrade gracefully or crash?
- **Retry logic and circuit breakers:** Are transient failures handled with retries where appropriate? An operation that the diff retries is idempotent.
- **Error propagation:** Are errors properly bubbled up, or silently dropped? Does the caller know something went wrong?
- **Stack trace preservation:** Are errors re-thrown correctly (not `throw err.message`)? Is the original error wrapped, not replaced?
- **Resource cleanup in error paths:** Are files, streams, connections, and locks released even when an error occurs?

## Check-Specific Rules

- False-positive addition: the project may have a centralized error-handling pattern (documented in CLAUDE.md) — a handler delegating to it is not a finding.
- Checklist protocol addition: per file, identify async functions, try-catch blocks, error boundaries, and logging calls as your todo items.
