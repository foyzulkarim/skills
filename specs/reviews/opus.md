# Review: `code-quality` skill

- **Date:** 2026-12-03
- **Reviewer:** Claude Opus 5.5
- **Scope:** `dev-pipeline/skills/code-quality/` (10 files, all read in full)
- **Not read:** any other file in the repo. Items marked "?" use only the project `CLAUDE.md` text or the session skill list.

## Verdict

The core design is good: report first, approve by number, behaviour is the specification, and pattern thresholds that stop over-engineering.
The skill is not ready as it is. Six high-severity issues can cause behaviour changes, edits in a "read-only" phase, or a wrong restore.

| Severity | Count |
|---|---|
| High | 6 |
| Medium | 8 |
| Low | 12 |
| Repo-level (?) | 3 |

## What works well

| Item | Where | Why it is good |
|---|---|---|
| Behaviour is the specification | `SKILL.md:15-16` | One clear invariant. Every other rule can refer to it. |
| Frozen public surface | `SKILL.md:34-35` | Gives an objective test for "safe" vs "needs decision". |
| "Suggest only when" thresholds | `patterns.md:12-25` | Stops the agent from adding a pattern for one use. This is the main failure of other quality tools. |
| Conflict rule | `principles.md:73-77` | Gives a tie-break when principles disagree. |
| Empty run is valid | `SKILL.md:102-103` | Reduces invented findings. |
| Copy-based restore, no git undo | `SKILL.md:150-152` | Correct reason: git undo destroys the developer's uncommitted work. |
| Characterisation tests, pin suspicious behaviour | `SKILL.md:126-129`, `:170-171` | Correct order: pin first, then change. Does not "fix" bugs in a refactor pass. |
| Exact approval line | `SKILL.md:107` | Easy to parse. Clear stop point. |

## Findings

### High

| # | Where | Problem | Fix |
|---|---|---|---|
| H1 | `api-handlers.md:7`, `:11`, `:12`; `repositories.md:8`, `:9`, `:11`; `performance.md:34` vs `SKILL.md:184`, `:190` | Some reference rules have a fix that changes behaviour or is a security fix. Examples: add input validation (new 400 responses), add an auth check, add a query limit (fewer rows), add a transaction (different failure result), SQL parameterisation (security). `SKILL.md:190` says security is `/review`'s job. `SKILL.md:184` forbids behaviour changes. | Add one rule in Phase B: "A finding whose fix changes accepted input, output, status codes, query results, or failure behaviour is always **needs decision**." Move the security lines to `/review`, or mark them "report only". |
| H2 | `SKILL.md:29-30` vs `:182` | Phase A is "read-only", but it runs project scripts. Many `lint` scripts run `eslint --fix` or `prettier --write`. Jest and Vitest write new snapshot files when they are not in CI mode. Test scripts can reach a database or the network. | Read each script body before you run it. Run the non-writing form (no `--fix`, add `--ci`). Compare `git status --porcelain` before and after the baseline. If it changed, stop and report. Ask before a script that reaches the network. |
| H3 | `SKILL.md:117-139` | Two numbered lists follow each other (1-3, then 1-8). "Each numbered item below is one group" can refer to either list. In CommonMark, the two lists merge into one list numbered 1-11 when rendered. | Use two sub-headings: "Group order" (1-8) and "Per-group procedure" (letters a-c or bullets). |
| H4 | `SKILL.md:124`, `:141`, `:175` | After each group, the skill runs only the tests. Type and lint errors appear only in the Phase E "after" line, and no rule handles them. Vitest and babel-jest do not type-check, so a broken rename can pass all tests. | After each group, run the type checker and the focused tests. Treat a new type or lint error as a failed group. Run the full suite once at the end. |
| H5 | `SKILL.md:126-129`, `:146-147` | If the characterisation tests for a function fail and the group is restored, the skill continues. Later groups then edit that function with no test that pins its behaviour. | After group 1, mark each finding whose functions have no passing pinned test as "skipped — no coverage". Do not apply it. |
| H6 | `principles.md:36-37`, `patterns.md:37` vs `principles.md:17-19`, `services.md:6-7` | YAGNI flags "an interface with one concrete use". DIP and `services.md:6` require a repository interface, which usually has one production implementation. The conflict rule (`principles.md:75-77`) picks "fewer moving parts", so it recommends removal of the interface that `services.md` requires. | Add an exception: a test fake counts as a second implementation. An injection seam for tests is not YAGNI. |

### Medium

| # | Where | Problem | Fix |
|---|---|---|---|
| M1 | `SKILL.md:120-122` | The command `cp -p <file> "$d/"` puts all files in one flat folder. Two files named `index.ts` overwrite each other. The prose says "keep the path", so the command and the prose disagree. A new `mktemp -d` per group conflicts with "tell the folder path once". `$d` does not persist between Bash calls in Claude Code. Files that a group edits but did not plan (for example, the target file of a Layer move) have no copy. | See decision D2. Minimum: `mkdir -p "$d/$(dirname "$f")" && cp -p "$f" "$d/$f"`, one folder per run with one subfolder per group, and the rule "copy a file before its first edit". |
| M2 | `SKILL.md:22-26` | Scope gaps. (a) A clean tree gives an empty scope, and no rule handles it. No branch diff against the default branch. (b) `git diff --name-only` lists deleted files. (c) No filter for lockfiles, generated files, vendored code, snapshots, or migrations, and "read in full" then reads `package-lock.json`. (d) No size limit. | Add the branch diff (`git diff --name-only $(git merge-base HEAD <default>)`). Add `--diff-filter=d`. Add an exclude list. Add a file-count limit, and ask the developer to narrow the scope above it. |
| M3 | `smells.md:12`, `:17`, `:36-37`; `principles.md:69` vs `SKILL.md:26` | Some checks need a search of the whole codebase: unused exports, an existing helper, one verb across the codebase, an existing endpoint to extend. The procedure reads only the files in scope. Without a search, an "unused export" finding is a guess. | Add a Phase B step: "Search the repo before you report dead code, duplication, or naming drift. If you did not search, the finding is Low confidence." |
| M4 | `SKILL.md:31-32`, `:114`, `:126` | "No test covers the files in scope" and "a function that has no test" have no definition. The agent cannot decide these in a repeatable way. | Define it. Example: a test file imports the module (search for the import), or a coverage report includes the line. |
| M5 | `principles.md:10`, `patterns.md:14`, `services.md:9`; `smells.md:7` vs `react-components.md:6` | One `switch` on a type field matches three rules, so it can give three findings. A 100-line component is a "long function" (`smells.md:7`, more than 30 lines) but passes `react-components.md:6` (less than 150). No precedence rule. | Add: "One finding per location. The most specific reference wins: layer, then patterns, then principles, then smells." |
| M6 | `SKILL.md:177` | The verdict has only `CLEAN` and `NEEDS DECISION`. There is no verdict for "Phase D stopped, tests red after restore" (`SKILL.md:147-148`). `CLEAN` has no definition when some findings were not approved. | Add `STOPPED`. Define each verdict in one line. |
| M7 | `SKILL.md:130-131`, `:186`; `tests.md:18-19` | Removal of a function that only its tests use breaks those tests. Deletion of the tests is forbidden, so the group always fails and is restored. An approved rename of an export needs import updates in tests. The skill does not say if that is a "changed test". | Classify "used only by tests" as needs decision. If approved, allow deletion of those tests. Allow mechanical import updates for an approved rename. |
| M8 | `SKILL.md:130-131` vs `:132-133` | The Remove group lists "unused parameters" and "debug logging" with no exception. An unused parameter of an exported function is a signature change. Removal of a log line changes observable output in a CLI. The Name group has the "non-exported only" exception. The Remove group does not. | Add "non-exported only" to parameters. Define debug logging (temporary prints), not operational logs. |

### Low

| # | Where | Problem | Fix |
|---|---|---|---|
| L1 | `performance.md:19-26`, `tests.md:13-14`, `SKILL.md:48-51` | The examples are JS/TS only, but the description is language-neutral. Go table-driven tests use a `for` loop, so `tests.md:13` flags them. The layer paths (`src/api/**`) are one project layout. | Add one line: "Examples are JS/TS. Apply the equivalent idiom in the language in scope." |
| L2 | `patterns.md:19` vs `:22` | The Adapter threshold "or the vendor is likely to change" is a future guess. The Command row says "the need exists in this change, not as a future idea". | Remove the "likely to change" clause. |
| L3 | `SKILL.md:113-114` | `none` has two meanings in two adjacent gate lines: the developer reply and `tests none`. | Use `tests none` every time for the test state. |
| L4 | `SKILL.md:107`, `:115` | The approval grammar does not define a combination, for example `all safe, 4, 7`. It does not define a plain `all`. | Allow `all safe` plus numbers. Treat `all` as "ask again". |
| L5 | `SKILL.md:189` | "Style that the configured linter accepts" has no definition. A lint config without `max-depth` "accepts" deep nesting, so the rule can suppress `smells.md:11`. | Define style: formatting, quotes, semicolons, import order, name case. |
| L6 | `SKILL.md:69-70` | The skill does not define confidence levels. | Example: High = you read every call site; Low = the finding depends on code you did not read. |
| L7 | `performance.md:12-13`, `SKILL.md:94-96` | The complexity table can list every function, including non-findings. For a large scope, the table is long and adds little. | List only functions with super-linear complexity. |
| L8 | `SKILL.md:79-92` | The layer rules have no report section. | Say "layer findings go under Design principles", or add a Layering section. |
| L9 | `SKILL.md:124` | A full test suite per group is slow on a large repo. | Focused tests per group, full suite at the end (same as H4). |
| L10 | `SKILL.md:141-148` | One bad finding restores the whole group, for example all renames. A flaky test can cause a restore with no real failure. | Run the failed test once more before the restore. Keep group-level restore for simplicity. |
| L11 | `SKILL.md:156-178` | Phase E does not list the new characterisation test files. The developer must review them before a commit. | Add a "Tests added" section. |
| L12 | `SKILL.md:120-122` | The skill does not say what happens to the copy folder after a green run. | Tell the developer the folder path and that they can delete it. |

### Repo-level (outside the skill folder, not verified)

| # | Source | Problem |
|---|---|---|
| R1 | Project `CLAUDE.md`, "Plugin structure" tree | The tree does not list `code-quality/`. "Supporting skills" lists it. |
| R2 | Session skill list; global `CLAUDE.md` | This session shows two skills named `code-quality`: `code-quality` ("Coding pitfalls checklist") and `dev-pipeline:code-quality`. The global `CLAUDE.md` says "use the code-quality skill". This can select the wrong skill. ? I did not check where the other skill lives. If it lives in `~/.claude/skills/code-quality`, then `scripts/sync-skills.sh push code-quality` stops on an unmanaged folder, or overwrites it with `--force`. |
| R3 | Project `CLAUDE.md` lists `dev-pipeline/rules/{api,service,database}.md` | `references/layers/*.md` can repeat those rules. ? I did not read `rules/`. Two copies of one rule set can drift. |

## Decisions for you

### D1 — Fixes when a test runner exists but no test covers the files (`SKILL.md:31-33`, `:126-129`)

| Option | Effect | Tradeoff |
|---|---|---|
| A. Keep current (block) | No fixes on uncovered files. | Safest. But the skill does nothing on untested code, where cleanup is most needed. The characterisation step then helps only partly covered files. |
| B. Allow; group 1 must pass first | Write characterisation tests. They must pass on the unchanged code. Then continue. | Useful on legacy code. One normal input and one error input give weak protection. |
| C. B, plus per-file approval | As B, but ask before each uncovered file. | More control. More prompts. |

**Recommendation: B.** Also require boundary inputs (empty, one item, many items) in the characterisation tests, not one normal input only. Was the current block intended as a hard rule?

### D2 — Copy and restore mechanism (`SKILL.md:120-148`)

| Option | Effect | Tradeoff |
|---|---|---|
| A. Inline shell, fixed text | Correct the command in `SKILL.md`. | No new file. The agent still writes shell commands for each group, and each command can be wrong. |
| B. Bundled script | `snapshot.sh save <run> <group> <files…>` and `snapshot.sh restore <run> <group>`. | Same pattern as `commit.sh` and `move-to-worktree.sh` (scripts own all mutation, per project `CLAUDE.md`). You can test it in `tests/`. One more script to maintain. |

**Recommendation: B.** The restore is the only protection for uncommitted work. It must be deterministic and tested.

### D3 — Save the Phase C report to a file

| Option | Effect | Tradeoff |
|---|---|---|
| A. Chat only (current) | No file writes in Phases A-C. | The finding numbers are lost after `/clear` or a cold resume. |
| B. Write `specs/reviews/CODE-QUALITY-<scope>.md` with the date | Phase D reads the numbers from the file. | Survives `/clear`. Same pattern as `/review` reports. One non-code file write before approval. |

**Recommendation: B.** The skill stops and waits at Phase C. That gap is often longer than the 5-minute cache window.

## Suggested fix order

1. H1 — behaviour-changing and security rules in the references.
2. H2 — writes during the "read-only" baseline.
3. H3 + M1 — Phase D structure and the copy command (or D2-B).
4. H4 + H5 — per-group type check, and skip uncovered findings.
5. H6 — YAGNI exception for injection seams.
6. Medium items, then Low items.
