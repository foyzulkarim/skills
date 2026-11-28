# Review Report

## Metadata

| Field | Value |
|-------|-------|
| **Review Mode** | PR #54 |
| **Target** | [Upgrade dev-pipeline task workflows, QA, and session auditing](https://github.com/foyzulkarim/skills/pull/54), head `9fbdedc`, base `3b8ccca` |
| **Date** | 2026-11-28 17:08 AEDT |
| **Tech Stack** | Bash, Node.js, Python, Markdown, Git, GitHub CLI, Jira CLI, Confluence CLI, Playwright, FFmpeg |
| **Checks Run** | Security, Error Handling & Observability, Test Coverage & Quality, Runtime Behavior, Async Patterns, Performance, Configuration & Dependencies, Code Quality & Conventions, Documentation, Migration & Breaking Changes |
| **Checks Skipped** | Task completion and requirement coverage use pipeline mode. No TypeScript, React, Express, database, or accessibility changes matched those checks. |
| **Files Changed** | 76 |
| **Lines Changed** | +5,609 / −900 |

## Review Process

- [x] Preflight checks passed
- [x] Diff gathered (76 files, 9,182 diff lines)
- [x] Tech stack detected
- [x] Context read (`CLAUDE.md`, PR description, and eight commit subjects)
- [x] Triage proposed and developer confirmed
- [x] Ten checks dispatched in three parallel assignments
- [x] Results collected and deduplicated
- [x] Report compiled
- [x] Verdict determined
- [x] Report saved to `specs/reviews/`

The security agent used `gpt-6.2-astra` at high effort to assess publication, data exposure, and destructive operations. It also covered error handling and test coverage. The runtime and quality agents used `gpt-6.2-sol` at medium effort for the remaining focused checks.

| Verification | Exit | Result |
|---|---:|---|
| `git diff --check 3b8ccca...9fbdedc` | 0 | No whitespace errors. |
| `python3 -` syntax driver with `bash -n`, `node --check`, `ast.parse`, and `json.loads` | 0 | Parsed all 24 changed script and data files. |
| `node --input-type=module` QA fixtures | 0 | Confirmed checkout-only run identity and changed matching for all three legacy substring assertions. |
| `bash -euo pipefail` disposable context and worktree fixtures | 0 | Confirmed loss of an earlier note and an unignored worktree after fast-forward. |
| `node dev-pipeline/skills/execute-qa/qa-clips.mjs --verdict CASE-01=SKIPPED stdin` | 1 | `unknown verdict "SKIPPED" — use one of: PASS, PASS (judged), FAIL, PARTIAL` |
| `node dev-pipeline/skills/session-audit/bin/audit.js run` with temporary `AUDIT_PROJECTS_DIR` and `AUDIT_WORKDIR` | 0 | Audited one synthetic session and produced five JSON artifacts. Corrected `jq -e` queries confirmed both session counts. |
| Synthetic Node.js timing fixtures for repairs and inventory | 0 | Timing increased about fifteenfold when both input dimensions increased fourfold. See Performance. |

The first QA matcher fixture omitted the request timestamp and exited 1 with `AssertionError [ERR_ASSERTION]: Expected values to be strictly equal:` and `false !== true`. The corrected fixture passed. The first audit fixture queried the wrong manifest field. Its `jq -e` assertion exited 1 without error text. The corrected assertion passed.

## Verdict: REQUEST CHANGES

The PR expands tracker intake, browser evidence, and session diagnostics. Existing QA plans can change verdict after an upgrade, and context refresh can discard previously saved information. The review also found publication and output path risks and two unbounded audit loops.

### Finding Counts

| Category | 🔴 | 🟠 | 🟡 | 💭 | ⚠️ |
|----------|-----|-----|-----|-----|-----|
| Security | 0 | 2 | 4 | 0 | 0 |
| Error Handling & Observability | 2 | 2 | 1 | 0 | 0 |
| Test Coverage & Quality | 1 | 2 | 1 | 0 | 0 |
| Runtime Behavior | 0 | 1 | 2 | 1 | 0 |
| Async Patterns | 0 | 1 | 1 | 0 | 0 |
| Performance | 2 | 0 | 0 | 0 | 0 |
| Configuration & Dependencies | 0 | 0 | 0 | 0 | 0 |
| Code Quality & Conventions | 0 | 2 | 0 | 0 | 0 |
| Documentation | 0 | 0 | 4 | 0 | 0 |
| Migration & Breaking Changes | 1 | 0 | 0 | 0 | 0 |
| **Total** | **6** | **10** | **13** | **1** | **0** |

## Prioritized Action Items

### Must Fix (🔴 Critical / 🟠 High)

1. Preserve existing QA assertion semantics or provide a migration before execution. [Browser assertions](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L897)
2. Preserve notes and Jira comments across refresh and retrieval errors. Install completed context files atomically. [Context writer](../../dev-pipeline/skills/start-task/start-task-lib.sh#L76) · [Jira comments](../../dev-pipeline/skills/start-task/jira-start-task.sh#L96)
3. Require approval for each Confluence attachment and keep clip output inside its intended directory. [Attachment upload](../../dev-pipeline/skills/archive-issue/SKILL.md#L355) · [Clip paths](../../dev-pipeline/skills/execute-qa/qa-clips.mjs#L177)
4. Index repair candidates and count later turns without rescanning timestamps for each item. Use safe project dictionaries. [Repairs](../../dev-pipeline/skills/session-audit/src/repairs.js#L174) · [Inventory](../../dev-pipeline/skills/session-audit/src/inventory.js#L154) · [Audit](../../dev-pipeline/skills/session-audit/bin/audit.js#L169)
5. Preserve the clip manifest through shutdown and release mouse state on drag failure. Separate HTTP dispatch and browser lifecycle where they need independent handling. [Shutdown](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L1056) · [Drag](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L862)
6. Let an autonomous task resume the exact high-risk step that the developer approved. [Stop conditions](../../dev-pipeline/skills/implement/task-procedure.md#L58)
7. Add focused regression coverage for Git safeguards, browser command contracts, and Jira refresh failure. [Commit guard](../../dev-pipeline/skills/commit/commit.sh#L70) · [Browser test seams](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L168) · [Jira comments](../../dev-pipeline/skills/start-task/jira-start-task.sh#L96)

### Should Address (🟡 Medium)

- Bind case commands to the selected QA run and handle skipped cases during clip generation. [Run identity](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L268) · [Clip verdicts](../../dev-pipeline/skills/execute-qa/qa-clips.mjs#L36)
- Check the updated default branch's ignore rules before creating the worktree. [Fast-forward](../../dev-pipeline/skills/move-to-worktree/move-to-worktree.sh#L166)
- Apply the sensitive-data rules to previews, recursive search, and audit repair reports. [Security](#security)
- Make repeated shutdown requests share a result. Update the public documentation and add an audit artifact fixture. [Async Patterns](#async-patterns) · [Documentation](#documentation) · [Test Coverage & Quality](#test-coverage--quality)

### Nice to Have (💭 Low)

- Use a dictionary that preserves all accepted environment names. [Environment parser](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L245)

## Manual Checks Required

- [ ] Exercise GitHub and Jira intake and archival in authorized test destinations.
- [ ] Run a complete Playwright QA plan with an operator handoff, a skipped case, and video finalization.
- [ ] Compare the model pricing data with each provider's current prices before relying on cost estimates.

## Security

**Counts:** 🔴 0 · 🟠 2 · 🟡 4 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Risk | Recommendation |
|---|---|---|---:|---|---|---|
| 1 | 🟠 High | `dev-pipeline/skills/archive-issue/SKILL.md` | 355 | The workflow uploads every local image reference. The developer approved only the selected files at line 266. | A reference in Markdown can publish unapproved local files, including files outside the repository, to Confluence. | Resolve referenced paths, including symlinks. Upload only approved regular image files inside the repository. |
| 2 | 🟠 High | `dev-pipeline/skills/execute-qa/qa-clips.mjs` | 177 | The clip filename includes an unchecked case ID from captured JSON. The driver also accepts any nonempty ID at `qa-browser.mjs:969`. | A case ID containing path separators can make the title writer or encoder overwrite files outside the intended clip directory. | Validate IDs before processing. Require each resolved output path to reside inside the selected directory. |
| 3 | 🟡 Medium | `dev-pipeline/skills/commit/gather.sh` | 198 | The new sensitive-path preview filter checks the link name. The existing trimmed reader still follows the link. | A neutral symlink to a sensitive file puts target contents in the model's commit preview. | Detect symlinks before counting or opening untracked files. Preview only the link metadata. |
| 4 | 🟡 Medium | `dev-pipeline/skills/plan-architecture/search-codebase.sh` | 63 | The sensitive exclusions use filename patterns. Recursive searches still enter sensitive directories containing ordinary filenames. | Values in a credentials directory can appear in search output, even though the commit rule excludes the full path. | Apply sensitive directory exclusions to all three recursive searches. |
| 5 | 🟡 Medium | `dev-pipeline/skills/session-audit/src/errors.js` | 104 | Hook reason extraction retains unquoted text before the first punctuation delimiter. This includes unquoted paths and credential values. | A recurring message carries private values into `repairs.json` and the audit report at `src/views.js:237`. | Store a fixed reason class or fingerprint for unmatched reasons. |
| 6 | 🟡 Medium | `dev-pipeline/skills/session-audit/src/repairs.js` | 80 | An unknown option's lowercase value can pass the subcommand filter. Line 112 then retains the value in the command form. | Repeated failures can copy a credential argument into the repair ledger and printed report. | Stop command-form extraction at unknown options. Recognize value-taking options and supported switches explicitly. |

### Review Comments

1. The workflow uploads every local image reference. The developer approved only the selected files at line 266. Resolve referenced paths, including symlinks. Upload only approved regular image files inside the repository.
2. The clip filename includes an unchecked case ID from captured JSON. The driver also accepts any nonempty ID at `qa-browser.mjs:969`. Validate IDs before processing. Require each resolved output path to reside inside the selected directory.
3. The new sensitive-path preview filter checks the link name. The existing trimmed reader still follows the link. Detect symlinks before counting or opening untracked files. Preview only the link metadata.
4. The sensitive exclusions use filename patterns. Recursive searches still enter sensitive directories containing ordinary filenames. Apply sensitive directory exclusions to all three recursive searches.
5. Hook reason extraction retains unquoted text before the first punctuation delimiter. This includes unquoted paths and credential values. Store a fixed reason class or fingerprint for unmatched reasons.
6. An unknown option's lowercase value can pass the subcommand filter. Line 112 then retains the value in the command form. Stop command-form extraction at unknown options. Recognize value-taking options and supported switches explicitly.

### Coverage Checklist

- [x] `archive-issue/SKILL.md` — publishing selection, Confluence attachment inputs → #1.
- [x] `commit/commit.sh`, `commit/sensitive.sh`, `commit/gather.sh` — pathspecs, rename pairs, and preview disclosure → #3.
- [x] `execute-qa/qa-browser.mjs`, `execute-qa/qa-clips.mjs` — request origin, environment file parsing, case input, and output paths → #2.
- [x] `plan-architecture/search-codebase.sh` — filename and directory exclusions → #4.
- [x] `start-task/gh-start-task.sh`, `start-task/jira-start-task.sh`, `start-task/start-task-lib.sh`, `start-task/adf-to-md.py` — identifiers, shell interpolation, and tracker data handling.
- [x] `finish-worktree/finish-worktree.sh`, `move-to-worktree/move-to-worktree.sh` — input and deletion guards.
- [x] `session-audit/src/parser.js`, `errors.js`, `repairs.js`, `inventory.js`, `rules.js`, `views.js`, `bin/audit.js` — retained fields, error classification, aggregation, and report output → #5, #6.
- [x] `session-audit/data/model-prices.json`, `session-stats/dashboard.sh` — configuration and displayed session data.

## Error Handling & Observability

**Counts:** 🔴 2 · 🟠 2 · 🟡 1 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Recommendation |
|---|---|---|---:|---|---|
| 1 | 🔴 Critical | `dev-pipeline/skills/start-task/jira-start-task.sh` | 99 | Failure of both comment retrieval paths becomes an empty result. Line 169 writes `_No comments._`, replacing previously fetched comments on refresh. Normal mode then commits and pushes this incorrect record. | Distinguish confirmed empty results from retrieval errors. If the fallback fails, report the error and stop before replacing the context. |
| 2 | 🟠 High | `dev-pipeline/skills/start-task/start-task-lib.sh` | 98 | Redirection truncates the existing context before the copy completes. An interrupted or failed copy can lose developer notes. Earlier failures also leave temporary files behind. | Create the replacement beside the destination, clean it on exit, and rename it over the destination after all writes succeed. |
| 3 | 🟠 High | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 870 | After mouse-down succeeds, a failing move skips mouse-up. The shared browser context can carry the pressed button into the next QA case. | Release the mouse in a finally block and synchronize the stored mouse state, while preserving the original error. |
| 4 | 🔴 Critical | `dev-pipeline/skills/start-task/start-task-lib.sh` | 76 | Refresh identifies the last exact Notes heading as the start of developer notes. A second such heading in the notes silently discards all preceding developer text. The local fixture returned success after the loss. | Give the notes section a unique stable marker. Preserve existing content or stop when legacy headings are ambiguous. |
| 5 | 🟡 Medium | `dev-pipeline/skills/move-to-worktree/move-to-worktree.sh` | 166 | The script checks the local default branch's ignore rules before creating the worktree. A later fast-forward can remove the rule. A disposable Git fixture left `.worktrees/` untracked after a successful run. | Fast-forward and verify the resulting ignore rules before creating the nested worktree. |

### Review Comments

1. Failure of both comment retrieval paths becomes an empty result. Line 169 writes `_No comments._`, replacing previously fetched comments on refresh. Normal mode then commits and pushes this incorrect record. Distinguish confirmed empty results from retrieval errors. If the fallback fails, report the error and stop before replacing the context.
2. Redirection truncates the existing context before the copy completes. An interrupted or failed copy can lose developer notes. Earlier failures also leave temporary files behind. Create the replacement beside the destination, clean it on exit, and rename it over the destination after all writes succeed.
3. After mouse-down succeeds, a failing move skips mouse-up. The shared browser context can carry the pressed button into the next QA case. Release the mouse in a finally block and synchronize the stored mouse state, while preserving the original error.
4. Refresh identifies the last exact Notes heading as the start of developer notes. A second such heading in the notes silently discards all preceding developer text. The local fixture returned success after the loss. Give the notes section a unique stable marker. Preserve existing content or stop when legacy headings are ambiguous.
5. The script checks the local default branch's ignore rules before creating the worktree. A later fast-forward can remove the rule. A disposable Git fixture left `.worktrees/` untracked after a successful run. Fast-forward and verify the resulting ignore rules before creating the nested worktree.

### Coverage Checklist

- [x] `dev-pipeline/skills/move-to-worktree/move-to-worktree.sh` — Orchestrator fixture confirmed Finding #5.
- [x] `start-task/jira-start-task.sh`, `start-task/adf-to-md.py` — JSON conversion, plain-text fallback, failure status, and diagnostics → #1.
- [x] `start-task/start-task-lib.sh`, `start-task/gh-start-task.sh` — context refresh, temporary file handling, Git failure propagation, and branch restoration → #2, #4.
- [x] `execute-qa/qa-browser.mjs`, `execute-qa/qa-clips.mjs` — async commands, cleanup, child-process errors, and failure reporting → #3.
- [x] `commit/commit.sh`, `commit/gather.sh`, `commit/sensitive.sh` — exit traps, Git operations, and preview errors.
- [x] `finish-worktree/finish-worktree.sh`, `move-to-worktree/move-to-worktree.sh` — failed queries, recovery, cleanup, and diagnostic messages.
- [x] `plan-architecture/file-tree.sh`, `plan-architecture/search-codebase.sh`, `session-stats/dashboard.sh` — shell error boundaries and diagnostics.
- [x] `session-audit/bin/audit.js`, `src/discover.js`, `src/parser.js`, `src/errors.js`, `src/repairs.js`, `src/inventory.js`, `src/pricing.js`, `src/rules.js`, `src/views.js` — error classification, unavailable metadata, and output diagnostics.

## Test Coverage & Quality

**Counts:** 🔴 1 · 🟠 2 · 🟡 1 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Recommendation |
|---|---|---|---:|---|---|
| 1 | 🔴 Critical | `dev-pipeline/skills/commit/commit.sh` | 70 | No tracked regression tests cover sensitive-path exclusion or destructive worktree guards. The shared branch detector cites an absent `tests/contracts-d.test.sh` at `start-task/start-task-lib.sh:34`. | Add temporary-repository tests. Check that a sensitive rename stays unstaged and teardown preserves an ignored file without explicit approval. |
| 2 | 🟠 High | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 168 | The driver documents importable test seams. No tracked tests exercise run identity, case-scoped requests, or per-case clip outcomes. | Test that a mismatched run refuses commands, a prior case's response fails the assertion, and a skipped case permits other clips. |
| 3 | 🟠 High | `dev-pipeline/skills/start-task/jira-start-task.sh` | 96 | No tracked test exercises comment retrieval failure during context refresh. | Add `comment_refresh_failure_preserves_context` with stubbed Jira responses. Assert failure status, unchanged context bytes, and preserved developer notes. |
| 4 | 🟡 Medium | `dev-pipeline/skills/session-audit/bin/audit.js` | 234 | There is no transcript-fixture test for new audit artifacts, metadata filtering, or separate token totals. | Use two synthetic sessions with repeated failures. Assert the repair class, omitted private values, and the exact headline token total. |

### Review Comments

1. No tracked regression tests cover sensitive-path exclusion or destructive worktree guards. The shared branch detector cites an absent `tests/contracts-d.test.sh` at `start-task/start-task-lib.sh:34`. Add temporary-repository tests. Check that a sensitive rename stays unstaged and teardown preserves an ignored file without explicit approval.
2. The driver documents importable test seams. No tracked tests exercise run identity, case-scoped requests, or per-case clip outcomes. Test that a mismatched run refuses commands, a prior case's response fails the assertion, and a skipped case permits other clips.
3. No tracked test exercises comment retrieval failure during context refresh. Add `comment_refresh_failure_preserves_context` with stubbed Jira responses. Assert failure status, unchanged context bytes, and preserved developer notes.
4. There is no transcript-fixture test for new audit artifacts, metadata filtering, or separate token totals. Use two synthetic sessions with repeated failures. Assert the repair class, omitted private values, and the exact headline token total.

### Coverage Checklist

- [x] Searched the full PR tree for test directories and `.test` or `.spec` files. The tree contains review instructions and no executable regression tests.
- [x] `commit/commit.sh`, `commit/gather.sh`, `commit/sensitive.sh` — index filtering, previews, and rename handling → #1.
- [x] `finish-worktree/finish-worktree.sh`, `move-to-worktree/move-to-worktree.sh`, `start-task/start-task-lib.sh` — teardown, recovery, and branch detection → #1, #3.
- [x] `execute-qa/qa-browser.mjs`, `execute-qa/qa-clips.mjs` — matching, identity, environment loading, case markers, verdicts, and clip generation → #2.
- [x] `start-task/jira-start-task.sh`, `start-task/gh-start-task.sh`, `start-task/adf-to-md.py` — comment retrieval, conversion, labels, and refresh → #3.
- [x] `session-audit/bin/audit.js`, `data/model-prices.json`, `src/discover.js`, `src/errors.js`, `src/inventory.js`, `src/parser.js`, `src/pricing.js`, `src/repairs.js`, `src/rules.js`, `src/views.js` — discovery, grouping, classification, metadata output, cost totals, and rendering → #4.
- [x] `plan-architecture/file-tree.sh`, `plan-architecture/search-codebase.sh`, `session-stats/dashboard.sh` — tree-depth display, search exclusions, and request deduplication have no tracked fixtures.

## Runtime Behavior
**Counts:** 🔴 0 · 🟠 1 · 🟡 2 · 💭 1 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Recommendation |
|---|----------|------|------|-------|----------------|
| 1 | 🟠 High | `dev-pipeline/skills/session-audit/bin/audit.js` | 169 | Discovery uses a directory name as the project key. An inherited name such as `constructor` makes the new `turnStats` lookup return a function, so `.push()` aborts the entire audit. The new inventory accumulator also writes through inherited project keys at `src/inventory.js:186`. | Use `Map` or null-prototype objects for project-keyed accumulators. Convert to JSON objects when writing artifacts. |
| 2 | 💭 Low | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 255 | The parser accepts `__proto__` as an environment variable name, but assigning its string value to an ordinary object invokes the inherited setter. The variable is silently omitted from `serve`, `exec`, and `env-check`. | Initialize the environment dictionary with `Object.create(null)`. |
| 3 | 🟡 Medium | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 273 | A client without `QA_BASE_URL` can use any daemon in the same checkout. The documented browser commands omit the base even when the daemon is started for a named environment. | Send the resolved base or a run identifier with each browser command. Require it to match the daemon before running a case command. |
| 4 | 🟡 Medium | `dev-pipeline/skills/execute-qa/qa-clips.mjs` | 36 | The executor defines `SKIPPED` as a case verdict. The clip CLI rejects that verdict and stops before cutting any clips. | Accept `SKIPPED` or exclude skipped case markers before validating the verdict list. |

### Review Comments

1. Discovery uses a directory name as the project key. An inherited name such as `constructor` makes the new `turnStats` lookup return a function, so `.push()` aborts the entire audit. The new inventory accumulator also writes through inherited project keys at `src/inventory.js:186`. Use `Map` or null-prototype objects for project-keyed accumulators. Convert to JSON objects when writing artifacts.
2. The parser accepts `__proto__` as an environment variable name, but assigning its string value to an ordinary object invokes the inherited setter. The variable is silently omitted from `serve`, `exec`, and `env-check`. Initialize the environment dictionary with `Object.create(null)`.
3. A client without `QA_BASE_URL` can use any daemon in the same checkout. The documented browser commands omit the base even when the daemon is started for a named environment. Send the resolved base or a run identifier with each browser command. Require it to match the daemon before running a case command.
4. The executor defines `SKIPPED` as a case verdict. The clip CLI rejects that verdict and stops before cutting any clips. Accept `SKIPPED` or exclude skipped case markers before validating the verdict list.

### Coverage Checklist

- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — Orchestrator fixture confirmed Finding #3.
- [x] `dev-pipeline/skills/execute-qa/qa-clips.mjs` — Orchestrator fixture confirmed Finding #4.
- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — Listener lifecycles and timeout cleanup reviewed. Environment dictionary → Finding #2.
- [x] `dev-pipeline/skills/execute-qa/qa-clips.mjs` — Synchronous child processes scoped to the one-shot CLI. No listener accumulation.
- [x] `dev-pipeline/skills/session-audit/bin/audit.js` — Project keys and CLI execution reviewed → Finding #1.
- [x] `dev-pipeline/skills/session-audit/src/discover.js` — Project-name source traced → Finding #1.
- [x] `dev-pipeline/skills/session-audit/src/errors.js` — Bounded text and regular expression processing reviewed.
- [x] `dev-pipeline/skills/session-audit/src/inventory.js` — Reference ownership and project keys reviewed → Finding #1.
- [x] `dev-pipeline/skills/session-audit/src/parser.js` — Per-call result, prompt, and request data reviewed.
- [x] `dev-pipeline/skills/session-audit/src/pricing.js` — Model data and cache multiplier object ownership reviewed.
- [x] `dev-pipeline/skills/session-audit/src/repairs.js` — Per-session maps, sets, and reference lifetimes reviewed.
- [x] `dev-pipeline/skills/session-audit/src/rules.js` — Rule state, set mutation, and captured attempt-cost data reviewed.
- [x] `dev-pipeline/skills/session-audit/src/views.js` — Synchronous artifact reads scoped to the one-shot renderer.

### Tracing Notes

- `run`, `session-audit/bin/audit.js` — CLI dispatch invokes it once per audit. `discoverSessions` supplies the raw directory names. `InventoryLedger.add` and `outlierTurns` use the project groups.
- `InventoryLedger.add`, `session-audit/src/inventory.js` — `run` calls it synchronously once per session. `sessionInventory` supplies the items. `snapshot` serializes the accumulated project data.
- `parseEnvFile`, `execute-qa/qa-browser.mjs` — `readEnvFile` calls it synchronously under `serve`, `runEnvCheck`, and `runExec`. It runs once per invocation.
- `makeContext`, `execute-qa/qa-browser.mjs` — The creation and replacement paths await it. It attaches page listeners once per context and records requests with a `WeakMap`. `finishContext` closes the owning browser context.

## Async Patterns
**Counts:** 🔴 0 · 🟠 1 · 🟡 1 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Recommendation |
|---|----------|------|------|-------|----------------|
| 1 | 🟠 High | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 1169 | The generic 30-second deadline now applies to `stop`, which waits for video finalization before returning the only clip manifest. If that deadline wins, shutdown continues and exits with no way to recover the manifest. | Give shutdown a separate lifecycle. Persist the manifest after finalization and before exit, or keep the same shutdown result available across client retries. |
| 2 | 🟡 Medium | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 1159 | A second `stop` is accepted while the first is awaiting context closure. Both read and clear the same context map, so the second can report a partial manifest or exit while the first still needs to respond. | Share one shutdown promise. Stop admitting work, settle pending context operations, and send the same complete manifest to each waiting caller. |

### Review Comments

1. The generic 30-second deadline now applies to `stop`, which waits for video finalization before returning the only clip manifest. If that deadline wins, shutdown continues and exits with no way to recover the manifest. Give shutdown a separate lifecycle. Persist the manifest after finalization and before exit, or keep the same shutdown result available across client retries.
2. A second `stop` is accepted while the first is awaiting context closure. Both read and clear the same context map, so the second can report a partial manifest or exit while the first still needs to respond. Share one shutdown promise. Stop admitting work, settle pending context operations, and send the same complete manifest to each waiting caller.

### Coverage Checklist

- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — Checked the entry point, promise handling, context lifecycle, command deadlines, and shutdown concurrency → Findings #1–2. Existing same-name creation race excluded from findings.
- [x] Other changed JavaScript and MJS files — No async functions or promise-based code in the changed paths.

### Tracing Notes

- `stop`, `execute-qa/qa-browser.mjs` — The HTTP request-end handler awaits the `withTimeout` race. The QA skill saves the CLI response for clip generation. Shutdown calls `finishContext` for each context before returning. Normally once per run.
- `withTimeout`, `execute-qa/qa-browser.mjs` — The request-end handler and `autoScreenshot` await its returned race. It handles a late rejection but does not stop the underlying work. Runs per command.
- `finishContext`, `execute-qa/qa-browser.mjs` — `stop` and `new-context` await it. It calls `closeContext` for the video path and `clipsOf` for markers. Runs at shutdown or replacement.
- `serve`, `execute-qa/qa-browser.mjs` — The CLI entry point and `main` await it. Listens before launching Playwright. Startup runs once per daemon.

## Performance
**Counts:** 🔴 2 · 🟠 0 · 🟡 0 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Impact | Recommendation |
|---|----------|------|------|-------|--------|----------------|
| 1 | 🔴 Critical | `dev-pipeline/skills/session-audit/src/repairs.js` | 174 | Every successful Bash command rescans all unmatched failures, even when it runs an unrelated executable. The transcript has no per-session call limit. | N unmatched failures followed by N unrelated successes require N² checks. The synthetic run took 183 ms at 1,000 per group and 2,691 ms at 4,000 per group. | Index unmatched failures by normalized executable and command form. Visit only the matching executable's failures. |
| 2 | 🔴 Critical | `dev-pipeline/skills/session-audit/src/inventory.js` | 156 | Every inventory item reparses every API turn timestamp and allocates a filtered array only to count later turns. Neither input has a defined cap. | I items and T turns require I × T timestamp parses. The synthetic run took 24 ms at 500 of each and 365 ms at 2,000 of each. | Parse the sorted turn timestamps once. Use binary search or a merged scan to count later turns. |

### Review Comments

1. Every successful Bash command rescans all unmatched failures, even when it runs an unrelated executable. The transcript has no per-session call limit. Index unmatched failures by normalized executable and command form. Visit only the matching executable's failures.
2. Every inventory item reparses every API turn timestamp and allocates a filtered array only to count later turns. Neither input has a defined cap. Parse the sorted turn timestamps once. Use binary search or a merged scan to count later turns.

### Coverage Checklist

- [x] `dev-pipeline/skills/session-audit/src/repairs.js` — Failure-pairing complexity and aggregation → Finding #1.
- [x] `dev-pipeline/skills/session-audit/src/inventory.js` — Timestamp scan, inventory lookups, and aggregate storage → Finding #2.
- [x] `dev-pipeline/skills/session-audit/bin/audit.js` — Full-corpus iteration, retained metadata, and artifact serialization reviewed.
- [x] `dev-pipeline/skills/session-audit/src/discover.js` — Discovery and sort reviewed.
- [x] `dev-pipeline/skills/session-audit/src/errors.js` — Input window and text transformations reviewed.
- [x] `dev-pipeline/skills/session-audit/src/parser.js` — Data extraction and temporary allocations reviewed.
- [x] `dev-pipeline/skills/session-audit/src/pricing.js` — Model rates and cache aggregation reviewed.
- [x] `dev-pipeline/skills/session-audit/src/rules.js` — Prompt grouping, cache scans, and project quantile reviewed.
- [x] `dev-pipeline/skills/session-audit/src/views.js` — Artifact reads, filtering, and rendering reviewed.
- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — HTTP payload buffering, bounded request history, and run-scoped metadata reviewed.
- [x] `dev-pipeline/skills/execute-qa/qa-clips.mjs` — File processing and FFmpeg calls reviewed.
- [x] `dev-pipeline/skills/commit/commit.sh` — Git scans and per-path checks reviewed.
- [x] `dev-pipeline/skills/commit/gather.sh` — Git scans, diff sizing, and per-path invocations reviewed.
- [x] `dev-pipeline/skills/commit/sensitive.sh` — Streaming path filter reviewed.
- [x] `dev-pipeline/skills/finish-worktree/finish-worktree.sh` — Status and remote calls reviewed.
- [x] `dev-pipeline/skills/move-to-worktree/move-to-worktree.sh` — Status and remote calls reviewed.
- [x] `dev-pipeline/skills/plan-architecture/file-tree.sh` — Bounded-depth directory scans reviewed.
- [x] `dev-pipeline/skills/plan-architecture/search-codebase.sh` — Search scans and output bounds reviewed.
- [x] `dev-pipeline/skills/session-stats/dashboard.sh` — Request deduplication and transcript buffering reviewed.
- [x] `dev-pipeline/skills/start-task/adf-to-md.py` — ADF tree traversal, table conversion, and input buffering reviewed.
- [x] `dev-pipeline/skills/start-task/gh-start-task.sh` — Tracker calls and JSON transforms reviewed.
- [x] `dev-pipeline/skills/start-task/jira-start-task.sh` — Tracker calls and document conversion reviewed.
- [x] `dev-pipeline/skills/start-task/start-task-lib.sh` — Status and remote calls reviewed.

## Configuration & Dependencies
**Counts:** 🔴 0 · 🟠 0 · 🟡 0 · 💭 0 · ⚠️ 0
**Result:** ✅ No findings.
**Files reviewed:** `dev-pipeline/skills/session-audit/data/model-prices.json`, `dev-pipeline/skills/execute-qa/qa-browser.mjs`, `dev-pipeline/skills/execute-qa/qa-clips.mjs`, `dev-pipeline/skills/execute-qa/SKILL.md`

### Coverage Checklist

- [x] `dev-pipeline/skills/session-audit/data/model-prices.json` — configuration shape and local consumers ✅. Current provider list prices were outside the local verification.
- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — `QA_VIDEO_DIR` default and override documented ✅
- [x] `dev-pipeline/skills/execute-qa/qa-clips.mjs` — optional `QA_CLIP_AUDIO` and host tools documented ✅
- [x] `dev-pipeline/skills/execute-qa/SKILL.md` — environment setup, existing Playwright install, and FFmpeg fallback documented ✅
- [x] Changed files — package manifests, dependency locks, CI/CD, and container configuration have no changes ✅

## Code Quality & Conventions
**Counts:** 🔴 0 · 🟠 2 · 🟡 0 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Recommendation |
|---|----------|------|------|-------|----------------|
| 1 | 🟠 High | `dev-pipeline/skills/implement/task-procedure.md` | 58 | Every whole-plan subagent must stop before a high-risk or irreversible step. The new subagent receives the approval in `Re-run:` but must apply the same stop condition again. See `implement/SKILL.md:78` and `:82`. | Pass the approved task and step explicitly. Allow that step after checking the developer's sign-off. |
| 2 | 🟠 High | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 476 | The 1,310-line module now contains an 806-line `serve()` function. It owns startup, HTTP dispatch, browser and context lifecycle, browser actions, and recording. | Extract HTTP dispatch and context management from `serve()`. Give command groups only the dependencies they use. Preserve the single-file distribution if needed. |

### Review Comments

1. Every whole-plan subagent must stop before a high-risk or irreversible step. The new subagent receives the approval in `Re-run:` but must apply the same stop condition again. See `implement/SKILL.md:78` and `:82`. Pass the approved task and step explicitly. Allow that step after checking the developer's sign-off.
2. The 1,310-line module now contains an 806-line `serve()` function. It owns startup, HTTP dispatch, browser and context lifecycle, browser actions, and recording. Extract HTTP dispatch and context management from `serve()`. Give command groups only the dependencies they use. Preserve the single-file distribution if needed.

### Coverage Checklist
- [x] `dev-pipeline/skills/commit/commit.sh` — staging helper reuse, control flow, and conventions ✅
- [x] `dev-pipeline/skills/commit/gather.sh` — staging helper reuse, control flow, and conventions ✅
- [x] `dev-pipeline/skills/commit/sensitive.sh` — staging helper reuse, control flow, and conventions ✅
- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — command structure, recording lifecycle, and module boundaries ⚠️ → Finding #2
- [x] `dev-pipeline/skills/execute-qa/qa-clips.mjs` — command structure, recording lifecycle, and module boundaries ✅
- [x] `dev-pipeline/skills/finish-worktree/finish-worktree.sh` — preflight structure, cleanup sequencing, and conventions ✅
- [x] `dev-pipeline/skills/implement/SKILL.md` — stop conditions, resume control flow, and ownership ✅
- [x] `dev-pipeline/skills/implement/task-procedure.md` — stop conditions, resume control flow, and ownership ⚠️ → Finding #1
- [x] `dev-pipeline/skills/move-to-worktree/move-to-worktree.sh` — preflight structure, branch sequencing, and conventions ✅
- [x] `dev-pipeline/skills/plan-architecture/file-tree.sh` — traversal structure, reuse, and conventions ✅
- [x] `dev-pipeline/skills/plan-architecture/search-codebase.sh` — traversal structure, reuse, and conventions ✅
- [x] `dev-pipeline/skills/session-audit/bin/audit.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/discover.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/errors.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/inventory.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/parser.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/pricing.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/repairs.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/rules.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-audit/src/views.js` — module boundaries, command flow, and aggregation structure ✅
- [x] `dev-pipeline/skills/session-stats/dashboard.sh` — output structure and script conventions ✅
- [x] `dev-pipeline/skills/start-task/adf-to-md.py` — shared Git flow, conversion structure, and script conventions ✅
- [x] `dev-pipeline/skills/start-task/gh-start-task.sh` — shared Git flow, conversion structure, and script conventions ✅
- [x] `dev-pipeline/skills/start-task/jira-start-task.sh` — shared Git flow, conversion structure, and script conventions ✅
- [x] `dev-pipeline/skills/start-task/start-task-lib.sh` — shared Git flow, conversion structure, and script conventions ✅

## Documentation
**Counts:** 🔴 0 · 🟠 0 · 🟡 4 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Recommendation |
|---|----------|------|------|-------|----------------|
| 1 | 🟡 Medium | `README.md` | 98 | The archive entry gives only the post-merge GitHub workflow. Jira archival requires the feature branch before merge. The plugin README and canonical `CLAUDE.md` repeat the GitHub-only instructions. | Document both archive paths and their required timing in the skill lists and archival instructions. |
| 2 | 🟡 Medium | `dev-pipeline/README.md` | 84 | The README says a failed automated suite prevents QA. `execute-qa/SKILL.md:24` now skips unit and integration suite preconditions, including those in older plans. `CLAUDE.md:149` has the same stale guidance. | Name the environment check as P0. State that execution skips unit and integration suite preconditions. |
| 3 | 🟡 Medium | `README.md` | 92 | The skill table omits the new public `/code-quality` command. The plugin README also omits it. | Add the command, its approval requirement, and a link to its skill file. |
| 4 | 🟡 Medium | `dev-pipeline/README.md` | 106 | The README describes the Git tag as the only release baseline. `release-notes/SKILL.md:29` requires a choice when the changelog is ahead and supports a user-selected changelog baseline. | Document the mismatch check and the developer's baseline choice. |

### Review Comments

1. The archive entry gives only the post-merge GitHub workflow. Jira archival requires the feature branch before merge. The plugin README and canonical `CLAUDE.md` repeat the GitHub-only instructions. Document both archive paths and their required timing in the skill lists and archival instructions.
2. The README says a failed automated suite prevents QA. `execute-qa/SKILL.md:24` now skips unit and integration suite preconditions, including those in older plans. `CLAUDE.md:149` has the same stale guidance. Name the environment check as P0. State that execution skips unit and integration suite preconditions.
3. The skill table omits the new public `/code-quality` command. The plugin README also omits it. Add the command, its approval requirement, and a link to its skill file.
4. The README describes the Git tag as the only release baseline. `release-notes/SKILL.md:29` requires a choice when the changelog is ahead and supports a user-selected changelog baseline. Document the mismatch check and the developer's baseline choice.

### Coverage Checklist
- [x] `dev-pipeline/skills/archive-issue/SKILL.md` — archive timing, platform routing, and CLI prerequisites ⚠️ → Finding #1
- [x] `dev-pipeline/skills/code-quality/SKILL.md` — skill discoverability and bundled references ⚠️ → Finding #3
- [x] `dev-pipeline/skills/code-quality/references/layers/api-handlers.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/layers/react-components.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/layers/repositories.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/layers/services.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/patterns.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/performance.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/principles.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/smells.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/code-quality/references/tests.md` — reference path and consistency with the skill ✅
- [x] `dev-pipeline/skills/commit/SKILL.md` — staging and in-progress Git command contract ✅
- [x] `dev-pipeline/skills/commit/commit.sh` — staging and in-progress Git command contract ✅
- [x] `dev-pipeline/skills/commit/gather.sh` — staging and in-progress Git command contract ✅
- [x] `dev-pipeline/skills/commit/sensitive.sh` — staging and in-progress Git command contract ✅
- [x] `dev-pipeline/skills/execute-qa/SKILL.md` — driver setup, command reference, env controls, and QA preconditions ⚠️ → Finding #2
- [x] `dev-pipeline/skills/execute-qa/artifact-template.md` — driver setup, command reference, env controls, and QA preconditions ✅
- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — driver setup, command reference, env controls, and QA preconditions ✅
- [x] `dev-pipeline/skills/execute-qa/qa-clips.mjs` — driver setup, command reference, env controls, and QA preconditions ✅
- [x] `dev-pipeline/skills/finish-worktree/SKILL.md` — worktree teardown preconditions and CLI guidance ✅
- [x] `dev-pipeline/skills/finish-worktree/finish-worktree.sh` — worktree teardown preconditions and CLI guidance ✅
- [x] `dev-pipeline/skills/generate-tasks/SKILL.md` — task paths, bugfix entry point, and evidence fields ✅
- [x] `dev-pipeline/skills/generate-tasks/artifact-template.md` — task paths, bugfix entry point, and evidence fields ✅
- [x] `dev-pipeline/skills/implement/SKILL.md` — task inputs, evidence paths, and cross-references ✅
- [x] `dev-pipeline/skills/implement/modes/checklist.md` — task inputs, evidence paths, and cross-references ✅
- [x] `dev-pipeline/skills/implement/modes/ui.md` — task inputs, evidence paths, and cross-references ✅
- [x] `dev-pipeline/skills/implement/task-procedure.md` — task inputs, evidence paths, and cross-references ✅
- [x] `dev-pipeline/skills/move-to-worktree/SKILL.md` — worktree preconditions and CLI guidance ✅
- [x] `dev-pipeline/skills/move-to-worktree/move-to-worktree.sh` — worktree preconditions and CLI guidance ✅
- [x] `dev-pipeline/skills/plan-architecture/SKILL.md` — artifact paths, headings, and helper guidance ✅
- [x] `dev-pipeline/skills/plan-architecture/artifact-template.md` — artifact paths, headings, and helper guidance ✅
- [x] `dev-pipeline/skills/plan-architecture/file-tree.sh` — artifact paths, headings, and helper guidance ✅
- [x] `dev-pipeline/skills/plan-architecture/search-codebase.sh` — artifact paths, headings, and helper guidance ✅
- [x] `dev-pipeline/skills/plan-qa/SKILL.md` — QA command reference, preconditions, and artifact instructions ✅
- [x] `dev-pipeline/skills/plan-qa/artifact-template.md` — QA command reference, preconditions, and artifact instructions ✅
- [x] `dev-pipeline/skills/plan-requirements/SKILL.md` — artifact paths, bugfix intake, and downstream entry point ✅
- [x] `dev-pipeline/skills/plan-requirements/artifact-template.md` — artifact paths, bugfix intake, and downstream entry point ✅
- [x] `dev-pipeline/skills/release-notes/SKILL.md` — release baseline and fallback instructions ⚠️ → Finding #4
- [x] `dev-pipeline/skills/review/SKILL.md` — dispatch paths, triage, and report contract ✅
- [x] `dev-pipeline/skills/review/report-template.md` — dispatch paths, triage, and report contract ✅
- [x] `dev-pipeline/skills/review/sub-skills/_protocol.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/async-patterns.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/code-quality.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/config-dependencies.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/database-patterns.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/documentation.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/error-handling.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/express-patterns.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/migration.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/performance.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/react-patterns.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/requirement-coverage.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/runtime-behavior.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/security.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/task-completion.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/test-coverage.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/review/sub-skills/typescript-strictness.md` — check scope, ownership, and protocol reference ✅
- [x] `dev-pipeline/skills/session-audit/SKILL.md` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/bin/audit.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/data/model-prices.json` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/discover.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/errors.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/inventory.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/parser.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/pricing.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/repairs.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/rules.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-audit/src/views.js` — audit artifacts, command guidance, and data notes ✅
- [x] `dev-pipeline/skills/session-stats/SKILL.md` — dashboard command, output guidance, and skill instructions ✅
- [x] `dev-pipeline/skills/session-stats/dashboard.sh` — dashboard command, output guidance, and skill instructions ✅
- [x] `dev-pipeline/skills/start-task/SKILL.md` — Jira and GitHub invocation, linked scripts, and context files ✅
- [x] `dev-pipeline/skills/start-task/adf-to-md.py` — Jira and GitHub invocation, linked scripts, and context files ✅
- [x] `dev-pipeline/skills/start-task/gh-start-task.sh` — Jira and GitHub invocation, linked scripts, and context files ✅
- [x] `dev-pipeline/skills/start-task/jira-start-task.sh` — Jira and GitHub invocation, linked scripts, and context files ✅
- [x] `dev-pipeline/skills/start-task/start-task-lib.sh` — Jira and GitHub invocation, linked scripts, and context files ✅
- [x] `specs/ideas/IDEAS-2026-10-16-next-features-and-cleanup.md` — backlog references and status ✅

## Migration & Breaking Changes
**Counts:** 🔴 1 · 🟠 0 · 🟡 0 · 💭 0 · ⚠️ 0

### Findings

| # | Severity | File | Line | Issue | Recommendation |
|---|----------|------|------|-------|----------------|
| 1 | 🔴 Critical | `dev-pipeline/skills/execute-qa/qa-browser.mjs` | 897 | Existing QA plans can rely on substring matching or the first matching element. The bundled driver now requires exact matching and unique targets. The executor requires upgraded driver copies and forbids changing existing steps during execution. See `execute-qa/SKILL.md:42` and `:94`. | Document an upgrade procedure before the run, or give existing plans a versioned compatibility mode. Cover substring commands, ambiguous locators, and driver copies. |

### Review Comments

1. Existing QA plans can rely on substring matching or the first matching element. The bundled driver now requires exact matching and unique targets. The executor requires upgraded driver copies and forbids changing existing steps during execution. See `execute-qa/SKILL.md:42` and `:94`. Document an upgrade procedure before the run, or give existing plans a versioned compatibility mode. Cover substring commands, ambiguous locators, and driver copies.

### Coverage Checklist

- [x] `dev-pipeline/skills/execute-qa/qa-browser.mjs` — command semantics and saved plans ⚠️ → Finding #1. Affects existing QA plans and direct CLI consumers. External consumer count is unknown. The new command reference lists replacement syntax, but it gives no plan upgrade procedure.
- [x] `dev-pipeline/skills/execute-qa/qa-clips.mjs` — additive CLI and new output ✅
- [x] `dev-pipeline/skills/start-task/start-task-lib.sh` — new helper library and shell caller contracts ✅
- [x] `dev-pipeline/skills/commit/sensitive.sh` — new helper library and shell caller contracts ✅
- [x] `dev-pipeline/skills/session-audit/src/discover.js` — retained session discovery result contract and internal callers ✅
- [x] `dev-pipeline/skills/session-audit/src/errors.js` — additive internal exports ✅
- [x] `dev-pipeline/skills/session-audit/src/inventory.js` — additive internal exports ✅
- [x] `dev-pipeline/skills/session-audit/src/parser.js` — additive helper exports and in-repo callers ✅
- [x] `dev-pipeline/skills/session-audit/src/pricing.js` — retained pricing exports and internal consumers ✅
- [x] `dev-pipeline/skills/session-audit/src/repairs.js` — additive internal exports ✅
- [x] `dev-pipeline/skills/session-audit/src/rules.js` — internal rule contracts and callers ✅
- [x] `dev-pipeline/skills/session-audit/src/views.js` — internal rendering and artifact consumers ✅
- [x] `dev-pipeline/skills/session-audit/data/model-prices.json` — updated prices, optional model field ✅

---
*Generated by Review — 2026-11-28 17:08 AEDT*
