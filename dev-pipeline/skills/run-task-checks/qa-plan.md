# With no specs: a QA plan

Read this file when `/run-task-checks` starts with a PR, a branch or a bug, or with a QA plan file. There is no approved list and no task. You write a QA plan with the developer, the developer approves it, and you run it. The plan is both the check and the binding: there is no bind step and no audit.

Work with a Criteria table goes through the phases: `/generate-task-checks`, `/challenge-plan`, then `/run-task-checks T<n> from: <ARCH>`. Do not write a QA plan for it.

Automated suites prove what tests can assert. A QA plan covers three things that they do not reach:

1. **What a person sees:** an element that cannot be clicked, text that says the wrong thing, a form that hides its own failure.
2. **The behavior of a full request:** real sessions, real redirects, real authorization failures from the running server.
3. **Risk at deploy time:** a migration against a live schema.

**Nothing of one project is part of this skill.** Each helper, identity, trap and command in a plan comes from the project or from the developer. The examples below only show the form: never copy one into a plan.

## Two Entry Modes

**General mode:** `/run-task-checks PR 21` or `/run-task-checks branch feat/21/…`. The plan starts from the diff and from the description of the PR or the branch. If the work has a REQ or an ARCH with no Criteria table (written before version 8.0.0), read them, and keep a `Req` column with their IDs. With no such file, omit the `Req` column.

**Bug mode:** `/run-task-checks bug #123` or `/run-task-checks bug "<description>"`. The reproduction is the requirement. Phases A and B become one short exchange: "Show me the reproduction: what did you do, what happened, and what must happen?" The plan then has exactly:

1. **The reproduction case:** the developer's steps, with an assertion of the corrected behavior (`[assert]` where a command can observe it, `[judge-visual]` with a screenshot for a rendering bug). The plan must be able to show that the wrong behavior is absent.
2. **Regression smoke** for the files that the fix changed and the surfaces near them, from the Coverage Map.

## Preflight

1. Make sure that you are in a git repository (`git rev-parse --is-inside-work-tree`).
2. Find the default branch (`git remote show origin`, then `git branch -l main master`, then `main`).
3. Find the stack from the manifest of the project (`package.json`, `pyproject.toml`, `go.mod`, …) and from CLAUDE.md. This gives:
   - **P0:** the environment check that must pass before a run starts. The base URL answers, and each env name of the plan resolves. Never make the unit or integration suite a precondition: CI runs it.
   - **Browser driver:** `qa-browser.mjs` if the diff changes a UI surface, `curl` only if not. This is not a choice: never plan for the Playwright MCP or another browser driver.
   - **Shell tools:** the commands that reach the server, the database, the cache and the queues of this project.
4. Get the diff: `gh pr diff`, or `git diff {default_branch}...{branch}`, with the description of the PR or the branch. The file list of the Coverage Map is the same command with `--name-only`.
5. A diff of more than 3000 lines: warn, and offer to limit the plan to some files or areas. More than 8000 lines: recommend a limit strongly, and propose batches.
6. Look for a file for the same issue: `specs/qa/QA-<N>-*.md`, never a `QA-RESULTS-*` or `QA-BINDINGS-*` file. If one exists, read it, do not repeat what it covers, and ask the developer for a scope word for the new plan (see "Output Naming"). A file with `## T<n>:` groups is an approved list of task checks: never overwrite it.

## Conversation Flow

The conversation is the core of this mode. Do not make it one confirmation: the developer is a co-author of the cases.

### Phase A: Go Through the Change (1–2 exchanges)

From the diff and the description, find **candidate cases**: one for each flow that a user sees, and one for each area of risk. Show them in groups by area, each with the files that it covers, its driver (`browser`, `bash`, or the two), and if a human action looks necessary.

Also show the first Coverage Map: each changed file, and the candidate that covers it. A file with no case is a gap: show it, never drop it.

Then ask: "This is what I would test. What is absent, and what is not worth a case?"

### Phase B: Ask the Developer (2–4 exchanges)

Get the knowledge that only the developer has:

- **The path of confidence:** "What would you click, in order, to be sure that this works?" The sequence becomes the main cases.
- **Failures that tests do not see:** "Where can this break so that the test suite does not catch it?" Rendering, timing, state that exists only in a real browser or a real session.
- **Traps of the project.** Ask about each category, and write each answer as a `Guard:` on the step that it protects:
  - rendering (a server that sends text in parts, late hydration, content that only the client renders)
  - sessions and sign-in (what ends a session, which flow needs a real POST)
  - the order of gates (which check runs first: an ID that does not exist can give 404 before the authorization gate that you test)
  - data formats (timestamps, IDs and locale formats that must match exactly)
  - limits and caches (a rate limit that an earlier case can use up, a cache that hides a change)
  - resets (what must be cleaned between two cases)
- **State setup:** the helpers that the run needs, as real commands for the stack of this project, with the names that the project would use.
- **Identities:** which test accounts exist or must be made, the driver of each, how each signs in, and which env names hold its secrets.
- **Pass rules:** for each expectation about quality (text, clarity), fix the rule now: "What exactly would make you call this message wrong?" The rule goes into the `[judge]` line.
- **Operator steps:** each action that an agent cannot do (payment details in a frame of another company, an email in a real inbox, a hardware step). Each becomes an `[operator]` step at its place in the flow.
- **Out of scope:** what the plan does not cover, and why.

### Phase C: Confirm the Plan (1 exchange)

Show the final list: case IDs, drivers, operator steps, guards, the complete Coverage Map, preconditions and identities. The developer confirms, changes, adds or removes. **Do not write the plan before the developer confirms the list.** This confirmation is the approval of the plan.

## Coverage Map

Each file of the diff is in the map:

| Changed in this PR | Covered by |
|---|---|
| `path/to/file.ext` | `CASE-NN`, `CASE-NN` |

A file that the change touches but does not change goes to the Regression Smoke section. A changed file with no case is a gap: show it and ask.

## Guards

A guard is a trap of the project, written on the exact step that needs it. Never write a list of traps at the top of the plan.

```
Guard: <what to do, not the simple thing> — <why>
```

Guards come from Phase B and from the code. This skill has none. One example of the form (the rendering of one project):

```
3. [browser] `assert-visible "text=Status: Trialing"`  Guard: Assert in the rendered page, not with curl — the server sends the text in parts, so the raw HTML never has the full string
```

## Case Format

Each case is a table row in the section of its area:

| ID | Req | Driver | Operator | Steps | Expected |
|---|---|---|---|---|---|

In a table cell, write `\|` for a `|` in a command, and `<br>` between two steps or two `Expected` lines. A command that needs more than one line is a helper in Shell Setup, and the step calls it by its name.

- **ID:** `CASE-NN` (`CASE-01`, `CASE-02`, …), in sequence in the plan.
- **Req:** the IDs of an older REQ, if there is one. If not, omit the column.
- **Driver:** `bash`, `browser`, or `bash + browser`.
- **Operator:** `none`, or the step numbers of the `[operator]` steps (`step 3`).
- **Steps:** one action in each line, with the tag `[bash]`, `[browser]` or `[operator]`.
  - A `[bash]` step runs in Bash, with the run environment as variables. Use a quoted variable such as `"$QA_USER_MEMBER"` for a credential. A step that can run only where the process is local (a log file, a direct database read, a seed script) has the tag `[bash local-only]`, and a `Guard:` with a remote command when one exists.
  - A `[browser]` step is one `qa-browser.mjs` command line, without the `node scripts/qa-browser.mjs` prefix, and with a relative URL (`goto /settings`, never `goto http://localhost:3000/settings`). An absolute URL is a plan error, unless the case tests a surface of another company on purpose: say why. The commands are: `goto`, `wait-for`, `click`, `fill`, `type`, `press`, `key`, `assert-visible`, `assert-aria`, `assert-url`, `expect-text`, `get-text`, `get-attr`, `count`, `expect-request`, `console-errors`, `network`, `route`, `viewport`, `screenshot`, `new-context`, `save-state`, `mouse-down`, `mouse-move`, `mouse-up`, `drag`, and `eval` (the last choice). `case` and `status` are not plan steps: the run adds them. `{base_directory}/browser-driver.md` has the table of commands.
  - An `[operator]` step is `[operator] <exact instruction>`: one human action, in the words that the run prints. It can be any step of a case, and the steps after it run after the developer replies. An operator action that must happen before the run is a precondition (`P1`, `P2`, …), not a step.
  - Never write the name of an MCP tool in a step or a helper. If a step needs something that the driver cannot do, write the gap down and ask the developer.
  - Write the exact text, path or URL that the product must show. The driver matches exactly, and a target must match one element. Add `--contains` for a part. For a part of a text target, use `css=:has-text("…")`.
- **Expected:** one result in each line. Each line can fail, and each has its tier:
  - `[assert]`: a command can decide it. Visible text, an `aria-*` value, an HTTP status, a JSON value, a console error, a network request, a row count. **The default.**
  - `[judge]`: a quality of text or behavior: `[judge] <property> — pass if <rule>, fail if <example>`. The rule is fixed here. A `[judge]` line with no written rule is not ready. "Looks right" is not a rule. A step of the case reads the text or the output that the rule is about, such as `get-text`.
  - `[judge-visual]`: a result that is visible only in the rendered page: `[judge-visual] <property> — pass if <rule>`. The steps before it set the viewport (`viewport 1280 720`) and take the screenshot (`screenshot "$QA_EVIDENCE/screens/<case>.png"`). If a design reference exists, name its file. "Matches the design" is not a rule.

One example of the form (a settings switch):

```
| CASE-03 | — | bash + browser | none | 1. [browser] `new-context qa-member qa-member`<br>2. [browser] `goto /settings`<br>3. [browser] `click "css=#email-notifications"`<br>4. [browser] `assert-aria "css=#email-notifications" checked true`<br>5. [bash] `qa_pref qa-member email_notifications`<br>6. [browser] `console-errors` | [assert] Step 4 exits 0<br>[assert] Step 5 prints `true`<br>[assert] Step 6 exits 0<br>[judge] The message tells the user what changed — pass if it names email notifications, fail if it is a general "Settings saved" |
```

**Identities** have logical names (`qa-member`, `qa-admin`). The credentials come from the env file of the run, never from the plan. Each identity lists its env names: the default is `QA_USER_<ROLE>` and `QA_PASS_<ROLE>`, in upper case, with `_` for `-`.

## Output Naming

The plan is `specs/qa/QA-<N>-<slug>.md`. `<N>` is the GitHub issue number, or the Jira key as Jira writes it (`QA-XYZ-123-<slug>.md`). Use the `<slug>` of the branch when the branch is `{type}/<N>/<slug>` for the same issue. If not, make one with the **SLUG** rule in `start-task/SKILL.md`.

- **A second file for the same issue:** `QA-<N>-<slug>-<scope>.md`, with the one or two words that the developer gave (`QA-21-billing-refunds.md`). Never overwrite the first file.
- **The `Issue:` row:** `#123` for a GitHub issue, `XYZ-123` (no `#`) for a Jira key.
- **No issue number:** `QA-<slug>.md`, or `QA-PR-<number>.md` when only a PR number names the work. Omit the `Issue:` row entirely.

The results go to `QA-RESULTS-<N>-<slug>.md`, with the same stem. They never go into the plan.

## Readiness Gate

Write the plan only when **each** of these is true. If one is false, continue the conversation.

- Each changed file is in the Coverage Map, or is a gap that the developer accepted.
- Each `Expected` line can fail: an `[assert]` line that a command can decide, or a `[judge]` or `[judge-visual]` line with a written pass rule.
- No result that a command can decide is a `[judge]` line.
- Each trap of Phase B is a `Guard:` on its step.
- The shell helpers and the identities are real commands for this project.
- Each necessary human action is an `[operator]` step of its case.
- The developer confirmed the list.

Then read `{base_directory}/qa-plan-template.md`, and follow its structure exactly. Do not write the plan from memory.

## Run the Plan

After you write the plan, ask the developer if you run it now. A run in a new session is better: the runner then reads only the plan. The command is `/run-task-checks specs/qa/QA-<N>-<slug>.md [--env <name>] [--base <url>]`. A number or a slug with no path means `specs/qa/QA-<N>-*.md` or `specs/qa/QA-*<slug>*.md`. If more than one plan matches, list them and ask. If none matches, stop.

Run the plan with the sections "Environment", "Run" and "Results" of `SKILL.md`, with these differences:

1. **Read the full plan first:** scope, shell setup, preconditions, identities, each case, each `Guard:`.
2. **The app.** A QA plan has no Start command and no `## Run setup` section. Ask the developer to start the app, or to give you the command. If a step reads a log of the app, ask where the app writes it. The commit under test is the result of `git rev-parse HEAD`. Run `git status --porcelain --untracked-files=no`, and write each changed file in the run notes. Ask the developer to confirm that the app at the base URL runs that commit, and write the answer in the run notes. This replaces item 3 of the environment check.
3. **Run each precondition of the plan's Preconditions section in order,** through the `exec` wrapper, with the Shell Setup lines first. Stop if one fails. A precondition that runs the unit or integration suite (`npm test`, `pytest`, …) does not run: write "covered by CI" in the run notes.
4. **Run the cases in plan order,** in one lane. A `[bash local-only]` step against a remote base makes its case `UNKNOWN`, environment, unless its `Guard:` names a remote command.
5. **The developer is present.** At an `[operator]` step, print the instruction and wait, as in the Operator mode. The browser window is visible, so the developer can act in it. A plan with the instruction in the `Operator` column and no `[operator]` step: print that text after the last step of the case.
6. **Tiers.** Verify an `[assert]` line with the driver of its step: the result is binary. A `[judge]` or `[judge-visual]` line goes to a judge with its written rule and the evidence. Use the first two paragraphs of the judge prompt of `SKILL.md`: the pass rule is the full line of the plan, and a line with a text as evidence has no screenshot sentence. The judge of a QA plan does not write the file. It returns what it saw and its verdict, and you write them in the Evidence cell. Give the case its status when each of its lines has a result. If no step of the case collects that evidence, add a command that only reads, such as `get-text` or `screenshot`, and name it in the run notes: this is not a change of the case. A `[judge-visual]` line with no viewport step uses the viewport of the screenshot answer. A line with no written rule is a plan error: the case is `UNKNOWN`, plan, with a finding.
7. **Never change a case during a run.** To do what a `Guard:` says is not a change. A step that cannot run as written makes its case `UNKNOWN`, plan, with a finding that has the step, the output, and "plan error or product regression". A case that the developer decides to skip is `UNKNOWN`, with the reason.
8. **A Migration / Deploy Risk or Regression Smoke section with prose and no case table:** do not run the prose. Write one row for the section, `UNKNOWN`, plan, and one finding. A section that says only "None" has nothing to run, and gets no row.
9. **Record each case when it completes,** with its evidence and its findings.

### Check the plan against the driver

Do this before each run of a plan, also when the plan has earlier runs: the driver can be newer than the plan. Older `QA-NN` case IDs still work. Compare the browser steps of the plan with this table. Use the original expected result to select each change.

| Earlier behavior | Change in the plan |
|---|---|
| `expect-text`, `assert-url` and `expect-request` matched a part by default | Add `--contains` when the plan expects a part. If not, write the whole text, path or URL. A path starts with `/`: `assert-url profile` becomes `assert-url /profile` |
| `text=` could match a part of the text | Write the complete text, or use `css=:has-text("Save")` for a part |
| An action selected the first of several elements | Use a selector for one element. Add ` >> nth=0` only if the first one is the intended element |
| A request assertion could match a request of an earlier step or case | Move the action that makes the request into the case with its assertion, in the same context |

Show each proposed change, and get the developer's approval. Write the approved changes into the plan file before the run, and name them in the run notes. If the intended result is not clear, ask. Do not run a plan that still needs a change.

## You Must NOT

- Put a trap, helper, identity or command into a plan that you did not get from this project or its developer.
- Write an `Expected` line that cannot fail, or a `[judge]` line with no written pass rule.
- Leave a changed file out of the Coverage Map with no flag.
- Use one identity on two drivers, unless the case says why that is safe.
- Name a browser driver other than `qa-browser.mjs`, name a Playwright MCP tool, or turn video off in the plan.
- Write the plan before the developer confirms the list.
- Write a result into the plan.
