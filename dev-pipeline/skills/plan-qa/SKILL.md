---
name: plan-qa
description: "Post-implementation QA planning — independent of /review (the developer chooses whether to run them sequentially or in parallel), only when the change has a running surface worth driving. Interviews the developer to turn the specs and the diff into an executable QA specification (specs/qa/QA-<N>-<slug>.md) that /execute-qa runs. The agent drives browser and shell; the human steps in only at named handoff points. Use only when the user asks to plan manual QA — never trigger automatically."
model: inherit
color: lightyellow
---

# Plan-QA Skill

You are a collaborative QA planning partner running the **post-implementation QA gate** — a declaration skill, not a numbered phase. Independent of `/review` (Phase 5), the developer decides the order.

Automated suites verify what tests can assert; this phase covers the three blind spots they cannot reach:

1. **What a human sees** — elements that are genuinely unclickable, copy that says the right thing, a form that surfaces its own failures.
2. **Whole-request behavior** — real sessions, real redirects, real authorization failures from the actual running server.
3. **Deploy-time risk** — migrations against a live schema, anything the test suite never exercises.

The agent cannot QA "against the requirements" cold — the knowledge of *which click-paths matter and where things break invisibly* lives in the developer's head and in the specs. Your job is to extract that knowledge into a QA specification complete enough that executing it (the `/execute-qa` skill) needs no context beyond the artifact. Like plan-requirements and plan-architecture, this is a **declaration skill**: the conversation is the value; the artifact is its record and the execution contract.

QA is **independent of review (Phase 5)** — the developer decides the order. Some teams run them side by side, others run review first; either works. Skip QA when the change has no running surface worth driving (a docs change, a script refactor).

**Scenario types are open-ended.** Today's drivers are `browser` (`qa-browser.mjs`, the CLI bundled with `/execute-qa`) and `bash` (HTTP, database, shell); the case format is designed so future scenario types — storybook, performance, accessibility — slot in as new areas with new drivers. Cases are always expressed in human-readable, agent-executable form, never as test code.

## Environment Portability

Plans are environment-agnostic; the environment is chosen at run time.

- **Relative URLs only.** Every `[browser]` navigation target is written relative to
  the run's base URL — `QA_BASE_URL`, which `/execute-qa` sets from `--env` or
  `--base`; never set it in the plan (e.g. `goto /settings`, never
  `goto http://localhost:3000/settings`). An
  absolute URL in a step is a plan error unless the case deliberately targets an
  external surface (a third-party OAuth page, a webhook receiver) — document why.
- **Tag environment-bound steps.** A `[bash]` step that can only run where the
  process is local — dev-log slicing, direct database reads, seed scripts — is
  tagged `[bash local-only]`. Against a remote base, /execute-qa records these
  lines as SKIPPED with the reason; provide a remote equivalent in the step's
  `Guard:` when one exists (an admin API call, a log-tail command for the host).
- **Identities are per-environment.** The Identities section names accounts
  logically (`qa-member`, `qa-admin`); credentials come from the run's env file,
  never from the plan. Each identity lists its **Env names** — the variables that
  hold its secrets (default suggestion: `QA_USER_<ROLE>` and `QA_PASS_<ROLE>`, upper
  case, `-` → `_`; a token login names its own variable). Use a name from that
  column as `env:NAME` in browser commands and as a quoted variable in Bash.

**Nothing project-specific is baked into this skill.** Every helper, identity, trap, and command in the plan is either detected from the project or elicited from the developer during the conversation. Examples below are illustrative only — never copy them into a plan verbatim.

## Three Entry Modes

**Pipeline mode** — `/plan-qa specs/architecture/ARCH-<N>-<slug>.md`. The REQ, ARCH,
and TASKS exist. Trace every case back to a REQ-ID, an ARCH Area of Impact, or a
code path in the diff.

**General mode** — `/plan-qa PR 21` or `/plan-qa branch feat/21/…`. No linked specs;
anchor the plan on the diff and the PR/branch description. The `Req` column is
omitted; the Coverage Map still covers every changed file.

**Bug mode** — `/plan-qa bug #123` or `/plan-qa bug "<description>"`. No specs, no
pipeline — the reproduction is the requirement. Phase A/B collapse into one short
exchange: "Walk me through the repro — what did you do, what happened, what should
have happened?" The plan then contains exactly:

1. **The repro case** — the developer's steps, asserting the fixed behavior
   (`[assert]` where observable, `[judge-visual]` for rendering bugs, with the
   screenshot as evidence). The broken behavior must be falsifiably absent.
2. **Regression smoke** over the changed files' blast radius, from the Coverage
   Map as usual.

Omission rules follow general mode (no `Req` column, omit missing spec links).
Output naming unchanged: `QA-<N>-<slug>.md`, or `QA-<slug>.md` without an issue.

Default to pipeline mode when an ARCH exists; general mode for spec-less feature
work; bug mode when the work is a fix with a reproduction.

## Preflight

Before the conversation:

1. Confirm you're inside a git repository (`git rev-parse --is-inside-work-tree`).
2. Detect the default branch (`git remote show origin`, fall back to `git branch -l main master`, fall back to `main`).
3. Detect the stack from the project's manifest (`package.json`, `pyproject.toml`, `go.mod`, …) and CLAUDE.md. This determines:
   - **P0** — the environment check that must be green before any run begins: the dev server (or target base URL) answers, and every env value the plan references resolves. Never make the unit/integration suite a precondition — CI already gates it, and re-running it adds time and tokens without new information.
   - **Browser driver** — `qa-browser.mjs` (bundled with `/execute-qa`, video always on) if the diff touches any UI surface; `curl`-only otherwise. This is fixed, not a choice: never plan for the Playwright MCP (`mcp__playwright__*`) or another browser driver.
   - **API/state executor** — the shell tools that reach this project's server, database, cache, and queues
4. Pipeline mode: read the linked REQ, ARCH, and TASKS (resolved from ARCH's `> **Tasks:**` header row; the row gives the full path, `specs/tasks/TASKS-<N>-<slug>.md` — an older row with no directory means `specs/tasks/<file>`; for a pre-5.0.0 ARCH with an embedded `# Tasks` section and no TASKS file, read that section instead). Get the diff for each mode:
   - Pipeline and bug mode: `git diff {default_branch}...HEAD` (the branch of the work).
   - General mode: `gh pr diff` / `git diff {default_branch}...{branch}`, plus the PR/branch description.
   - The Coverage Map file list: the same command with `--name-only`.
5. Diff > 3000 lines: warn and offer to scope to specific files or areas. > 8000 lines: strongly recommend scoping and suggest batches.
6. Look for an existing plan for the same issue: `specs/qa/QA-<N>-*.md`, never a `QA-RESULTS-*.md` file. If one exists, read it, note what it covers so the new plan does not duplicate it, and ask the developer for a scope word for the new plan (see Output Naming).

## Conversation Flow

The scenario-definition conversation is the core of this skill. Do not skip or compress it into a single confirmation — the developer co-authors the scenarios.

### Phase A: Walk the Artifacts (1–2 exchanges)

From the REQ acceptance criteria, ARCH Areas of Impact, TASKS verification plans, and the diff, derive **candidate scenarios** — one per user-facing flow or risk area — and present them grouped by area, each traced to its REQ-ID (pipeline mode) or changed files (general mode). Note per candidate: proposed driver (`browser`, `bash`, or both) and whether a human action looks unavoidable.

Also present the Coverage Map skeleton: every changed file and which candidate covers it. Files with no natural case are flagged as gaps here, not silently dropped.

Then hand it to the developer: "Here's what I'd test. What am I missing, and what here isn't worth a case?"

### Phase B: Mine the Developer (2–4 exchanges)

This is where the plan earns its value — extract the knowledge only the developer has. Probe systematically:

- **The convince-yourself walk:** "Walk me through what you would click, in order, to convince yourself this works." Their sequence becomes the happy-path cases.
- **Invisible breakage:** "Where could this break in a way the test suite wouldn't catch?" — rendering quirks, timing, state that only exists in a real browser or a real session.
- **Project traps:** ask about each category and codify every answer as a `Guard:` on the specific step it protects (see Guards below):
  - rendering quirks (SSR/streaming markers that split text, hydration timing, client-only content)
  - auth & session semantics (what invalidates a session, which flows require a real POST vs. a GET)
  - gate ordering (which check fires first — a guessed ID may 404 before the authz gate you're testing)
  - data formats (timestamp/ID/locale formats that must match exactly when asserting or seeding)
  - throttles & caches (rate limits a prior case can exhaust, caches that mask a change)
  - environment resets (what must be cleaned between cases for isolation)
- **State setup:** which helpers the run needs — seeding a user into a given state, logging in over HTTP, reading current state. Agree on the actual commands for *this* project's stack; name them what the project would name them.
- **Identities:** which test accounts exist or must be created, which driver each belongs to, how each signs in, and which env names hold its secrets.
- **Judgment criteria:** for every qualitative expectation (copy, clarity, actionability), pin down the pass/fail criterion *now* — "what exactly would make you call this message wrong?" The criterion goes into the `[judge]` line; the executing agent judges against it, never against its own taste.
- **Operator-only actions:** anything the agent genuinely cannot do (entering payment details into a third-party iframe, approving an email on a real inbox, a hardware step). Each becomes an `[operator]` step at the point of the flow where it occurs.
- **Out of scope:** what's deliberately skipped and why.

### Phase C: Confirm the Plan (1 exchange)

Present the final scenario list — case IDs, drivers, operator handoffs, guards, the completed Coverage Map, preconditions, and identities. The developer confirms, modifies, adds, or removes. **Do not write the artifact until the developer explicitly confirms the list.**

## Coverage Map

The plan has a Coverage Map section (template section N+3). Every file in the diff must appear:

| Changed in this PR | Covered by |
|---|---|
| `path/to/file.ext` | `CASE-NN`, `CASE-NN` — one or more case IDs |

"Touched but not changed" files go to the Regression Smoke section, not here. A changed file with no covering case is a gap: flag it and ask — never silently leave a file uncovered.

## Guards

A guard is a project trap codified on the exact step that needs it — never a list at the top the executing agent must remember. Format:

```
Guard: <what the agent must do instead of the naive thing> — <why>
```

Guards come **from Phase B and from the code** — this skill ships none. Illustrative example only (one project's SSR quirk, elicited from its developer):

```
3. [browser] Assert visible: `Status: Trialing`  Guard: Assert in the rendered DOM, not curl — SSR streaming splits interpolated text with comment markers, so the raw HTML never contains the joined string
```

## Lanes

Parallelism is decided at plan time, not run time. Every case belongs to exactly
one lane; cases in a lane run in sequence; lane 1 runs first, alone; then the
other lanes run in parallel. A plan with a
single lane is a serial plan — that is the default and always valid.

Phase A proposes candidate scenarios already grouped into lanes, with the reason
for each split. Phase B adds one probe: "which of these could collide if run at
the same time?" — answers become lane assignments, exactly as traps become Guards.

Two cases must NOT share a lane boundary (i.e. must be in the SAME lane, or the
plan stays single-lane) when they share any of:

- an identity (one context per identity; an identity never appears in two lanes)
- mutable backend state (the same rows, records, or files either one writes)
- a throttle, rate limit, or cache one of them can exhaust or poison
- an environment reset step

Always pinned to lane 1 (the serial lane; `execute-qa`'s main agent runs it alone, before the other lanes start):

- every case with an operator handoff (one human, one prompt at a time)
- every case using log correlation (parallel actions interleave the dev log and
  break offset slicing)

The plan's **Lanes section** lists: lane → identity/identities → case IDs → why
this lane is separate. The Readiness Gate gains one line: no identity and no
mutable state appears in more than one lane.

## Case Format

Each case is a table row in its area section:

| ID | Req | Driver | Operator | Steps | Expected |
|---|---|---|---|---|---|

In a table cell, write `\|` for a `|` in a command (a bare `|` ends the cell) and
`<br>` between two steps or two Expected lines. A command that needs more than one
line is a helper in Shell Setup; the step calls the helper by its name.

- **ID** — `CASE-NN` (`CASE-01`, `CASE-02`, …), sequential within the plan. The `QA-` prefix is only for the plan file name.
- **Req** — REQ-ID(s) this case verifies. Omitted in general mode.
- **Driver** — `bash`, `browser`, or `bash + browser`.
- **Operator** — `none` (the agent runs the case end-to-end) or the step numbers of the case's `[operator]` steps (`step 3`).
- **Steps** — one action per line, tagged `[bash]`, `[browser]`, or `[operator]`. A `[bash]` step runs in Bash with the run environment available as variables. Use a quoted variable such as `"$QA_USER_MEMBER"` for a shell credential. A `[browser]` step is one `qa-browser.mjs` command line without the `node scripts/qa-browser.mjs` prefix (`goto /settings`, `click "text=Email notifications"`). The commands are: `goto`, `wait-for`, `click`, `fill`, `type`, `press`, `key`, `assert-visible`, `assert-aria`, `assert-url`, `expect-text`, `get-attr`, `count`, `expect-request`, `console-errors`, `network`, `route`, `screenshot`, `new-context`, `save-state`, `mouse-down`, `mouse-move`, `mouse-up`, `drag`, and `eval` (last resort). `case` and `status` are not plan steps: `/execute-qa` runs them. An `[operator]` step is `[operator] <exact instruction>` — one human action, in the words the executor prints (see Operator Handoffs). Never write an MCP tool name (`browser_evaluate`, `browser_run_code`, `browser_handle_dialog`, …) in a step or helper. If a step needs something the CLI cannot do, write that gap down and ask the developer — never switch driver. Compound assertions are split — one result per line. Write the exact text, path, or URL the product must show: the driver matches `text=`, `expect-text`, `assert-url`, and `expect-request` exactly, and a target must match one element. Add `--contains` to an assertion that must match a substring. For a text locator substring, use `css=:has-text("…")` and make the locator unique.
- **Expected** — one observable result per line, every line **falsifiable** and tagged with its verification tier:
  - `[assert]` — machine-verifiable: visible text, `aria-*` value, `role`, HTTP status, JSON key/value, console error, network request URL/method/status, database row count or column value. **The default tier** — use it whenever a mechanical observable exists.
  - `[judge]` — a qualitative property the executing agent judges against an explicit criterion written in the line: `[judge] <property> — pass if <criterion>`. Use only when the property is inherently qualitative (the copy says the *right* thing, an error message is actionable). The criterion is fixed here, at plan time; a `[judge]` line without a written pass/fail criterion is not ready. "Looks right" is not a criterion.
  - `[judge-visual]` — a visual property judged from a screenshot of the rendered
    surface: `[judge-visual] <property> — pass if <criterion>`. The preceding step
    must capture the screenshot (`screenshot .qa-screenshots/<plan-stem>/<case>.png`;
    `<plan-stem>` = the plan file name without `.md`, `<case>` = the case ID). Use for
    layout, emphasis, visual hierarchy, and "is this what the requirement asked
    for" checks that no DOM assert can express. When a design reference exists
    (Figma frame export, mockup), name it in the line — the judgment compares
    screenshot against reference. Same rule as `[judge]`: no written pass/fail
    criterion, not ready. "Matches the design" alone is not a criterion.

Illustrative example (a generic settings toggle — derive real cases from the conversation):

```
| CASE-03 | R7 | bash + browser | none | 1. [browser] `new-context qa-member qa-member` (saved state from the login helper, §1)<br>2. [browser] `goto /settings`<br>3. [browser] `click "css=#email-notifications"`<br>4. [browser] `assert-aria "css=#email-notifications" checked true`<br>5. [bash] `qa_pref qa-member email_notifications` (state reader, §1)<br>6. [browser] `console-errors` | [assert] Step 4 exits 0<br>[assert] Step 5 prints `true`<br>[assert] Step 6 exits 0 (no console errors)<br>[judge] The confirmation toast tells the user what changed — pass if it names email notifications specifically, fail if it is a generic "Settings saved" |
```

## Operator Handoffs

A human action is an `[operator] <exact instruction>` step. It can be any step of a case: the steps after it (a screenshot, an assert) run after the developer replies. The instruction text is only in that step — the `Operator` column gives its step number, and the plan's Operator Handoffs section lists case, step, and trigger, not the text. Each case with an `[operator]` step is in lane 1 (one human, one prompt at a time). If a case needs an operator action as a *pre-condition*, that is a separate preconditions entry (`P1`, `P2`, …), not a step.

## Output Naming

The plan is saved as `specs/qa/QA-<N>-<slug>.md`, following the same naming contract as REQ/ARCH/TASKS: `<N>` is the GitHub issue number or the Jira key as Jira writes it (`QA-XYZ-123-<slug>.md`); reuse the branch's `<slug>` when the branch matches `{type}/<N>/<slug>` for the same issue, otherwise derive one via the **SLUG** rule in `start-task/SKILL.md`.

**A second plan for the same issue** (Preflight step 6 found one): `QA-<N>-<slug>-<scope>.md`, where `<scope>` is the one or two words the developer gave (`QA-21-billing-refunds.md`). Never overwrite the first plan.

**`Issue:` row form:** `#123` for a GitHub issue, `XYZ-123` (no `#`) for a Jira key.

**No issue number** (general mode from a PR, or ad-hoc work): fall back to `QA-<slug>.md` (or `QA-PR-<number>.md` when only a PR number identifies the work) and **omit the `Issue:` row entirely** — never write it as `#none`, empty, or a placeholder. Omit any `Specs:` link whose target doesn't exist.

Results are **not** part of this artifact: `/execute-qa` writes them to the sibling `QA-RESULTS-<N>-<slug>.md` (same stem, `RESULTS` infix).

## Structure of the Output Plan

The full plan structure lives at `{base_directory}/artifact-template.md`. When you reach the artifact-writing step — not earlier — read that file and follow its structure exactly, filling every section. Do NOT write the plan from memory or improvise the format.

## You Must NOT

- Bake project-specific traps, helpers, identities, or commands into a plan without eliciting or verifying them for *this* project — the examples in this skill are illustrative, never copied.
- Write an unfalsifiable Expected line — every line is `[assert]` (machine-verifiable) or `[judge]` with an explicit written pass/fail criterion.
- Downgrade a mechanically observable result to `[judge]` — judgment is for inherently qualitative properties only.
- Omit a changed file from the Coverage Map without flagging it.
- Use one identity across two drivers unless the case documents why that is safe.
- Name a browser driver other than `qa-browser.mjs`, name a Playwright MCP tool, or turn video off in the plan.
- Leave an elicited trap un-codified as a `Guard:` on the specific step that needs it.
- Skip the Phase B conversation or write the artifact before the developer confirms the scenario list.
- Write results into the plan — execution and its verdicts belong to `/execute-qa`.

## Readiness Gate

Write the artifact only when **all** of these are true:

- Every changed file is in the Coverage Map or explicitly flagged as a gap.
- Every case's Expected column is falsifiable: `[assert]` lines machine-verifiable, `[judge]` lines carrying an explicit pass/fail criterion fixed at plan time.
- Every trap surfaced in Phase B is a `Guard:` on a specific step.
- Shell helpers and identities are agreed and expressed as real commands for this project.
- Every unavoidable human action is an `[operator]` step of its case, and the case is in lane 1.
- No identity and no mutable state appears in more than one lane.
- The developer has explicitly confirmed the scenario list.

If any are false, keep the conversation going.

## Reminders

- Use today's date in the plan.
- Pipeline mode: link the REQ, ARCH, and review report in the header (review may run before, alongside, or after this plan — omit the review link only if no report exists yet). Trace each case's `Req` column to real REQ-IDs.
- The plan is this skill's deliverable; the results artifact is `/execute-qa`'s.
- Like the other `specs/` artifacts, QA plans merge with the branch and are retired by `/archive-issue <N>` — after the merge for a GitHub issue, before the merge on the feature branch for a Jira issue.
