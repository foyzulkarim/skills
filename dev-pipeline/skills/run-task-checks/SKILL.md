---
name: run-task-checks
description: "Proves the work against the approved task checks of specs/qa/QA-<N>-<slug>.md: binds each check one time to exact commands (QA-BINDINGS-<N>-<slug>.md), has a fresh agent audit each binding, runs the bindings on a commit, and writes QA-RESULTS-<N>-<slug>.md; with no specs (a PR, a branch, a bug) it writes a QA plan with the developer and runs it. Use only when the user asks to run the task checks or to plan or run QA, or when /build-feature starts it — never trigger automatically."
model: inherit
color: lightyellow
---

# Run-Task-Checks Skill

You prove that the work does what the plan says. The rule is: **approve one time, bind one time, replay on each commit.**

| Layer | Content | Who writes it | Frozen by |
|-------|---------|---------------|-----------|
| WHAT | The task checks, in product terms | Phases 1 to 5, with the developer | The `Approved` row of the QA file |
| HOW | The binding: the exact commands and assertions of a check | The verifier, the first time it runs a task | Its audit |
| PROOF | A result row with its commit | A run of the binding, and one judge for each judged row | The commit in the run header |

You never change the WHAT. You write the HOW one time. You make a new PROOF for each commit.

## Your Input

`/run-task-checks <what> [--env <name>] [--base <url>]`

| `<what>` | Mode | What runs |
|----------|------|-----------|
| `T3 from: specs/architecture/ARCH-<N>-<slug>.md` | Task | The checks of the named tasks (`T3 T4` for more than one). The first time for a task: bind and audit |
| `all from: specs/architecture/ARCH-<N>-<slug>.md` | All | Each bound check of the list, in the order of the QA file |
| `operator from: specs/architecture/ARCH-<N>-<slug>.md` | Operator | Each check with a `PENDING-OPERATOR` row, with the developer present |
| `specs/qa/QA-<N>-<slug>.md`, a file with no `## T<n>:` group | QA plan | The cases of the QA plan. Read `{base_directory}/qa-plan.md`, section "Run the Plan" |
| `PR 21`, `branch <name>`, `bug #123`, `bug "<description>"` | No specs | Read `{base_directory}/qa-plan.md` and follow it: write a QA plan with the developer first |

In the modes Task, All and Operator, the ARCH header names the REQ (optional) and the TASKS file. The approved list is `specs/qa/QA-<N>-<slug>.md`, with the stem of the ARCH file name. The bindings are in `specs/qa/QA-BINDINGS-<N>-<slug>.md`, and the results in `specs/qa/QA-RESULTS-<N>-<slug>.md`.

**Precondition for these three modes.** The QA file has an `> **Approved:**` row. If it has none, stop: the developer runs `/challenge-plan` first. This skill does not calculate the plan hash again. `/build-feature` does that.

## Who Does What

Four roles do the work. Each role other than the coordinator is a separate agent with no conversation context (a subagent), so that it reads only what its row names.

| Role | Gets | Writes | Must not |
|------|------|--------|----------|
| Coordinator: the agent that the developer or `/build-feature` started | This skill, and the result of each other agent | The clip paths in the `Video` row, and the completion word of a `manual` section. Nothing in the bindings or in a result row | Bind, run or judge a check itself. Tell another agent what the implementer intended |
| Verifier | The path of this skill directory, the mode, the task numbers, the ARCH path, the commit under test, the diff command, the station, the attempt ID, `--env` and `--base` | The bindings (the first time for a task), the result rows, the evidence | Get the reasoning of the implementer. Add, remove, change or replace a check. Give a status to a `judge` or `judge-visual` row |
| Audit agent | One approved check, its binding, and the `## Run setup` section of the bindings file | The `Audit:` result of the binding | Read the results. Change the steps of a binding |
| Judge: one for each `judge` and `judge-visual` row | Only the pass rule and the evidence of its row, and the place of the row in the results file | What it saw and the status, in its row | Excuse a failed row as minor. Read the code. Use the other rows |

The coordinator starts the verifier, then one audit agent for each new binding, then the judges. After the last judge, it cuts the clips. No agent starts another agent. In a `/build-feature` run, the controller is the coordinator: it gives the station (`A`, `B` or `operator`) and the attempt ID. With no controller, the station is `manual` and the attempt ID is `manual-<YYYYMMDD-HHMMSS>`.

If the harness cannot start a separate agent: run this skill in a session that did not implement the task, and do the verifier's work there. Give the developer the audit prompt and each judge prompt to run in new sessions. Write in the run notes that the agents were not separate.

In the QA plan mode, the developer is present and the plan is both the check and the binding. There is no bind step, no audit and no negative control. The role table does not apply: one agent does the work of the coordinator and of the verifier. It still starts a judge for each judged line, when the harness can start one.

## Environment

`--env <name>` names the credentials file `.env.qa.<name>` in the repository root. Git ignores this file. No `--env` means `--env local`. `--base <url>` changes the URL only. The credentials still come from the `--env` file.

    QA_BASE_URL=https://uat.yourapp.com
    QA_USER_MEMBER=qa-member@example.com
    QA_PASS_MEMBER=...

- **Never run against production,** or against an environment that shares production data. In the modes Task, All and Operator, `--env` must name an environment that "Verification Access" in the ARCH lists. If it does not, stop. With a QA plan, ask the developer when you are not sure.
- **Never read, print or save a value from `.env.qa.*`.** Do not `cat`, `grep`, `source` or `Read` the file. The driver loads it: `serve --qa-env .env.qa.<name>` for the browser, and the `exec` wrapper for each shell command. `{base_directory}/browser-driver.md` has both commands.
- **Remove secrets from evidence** before you save it. A secret in a command is an error: use `env:NAME` in a browser command, and a quoted variable such as `"$QA_USER_MEMBER"` in Bash.
- **Evidence stays local.** Each attempt has its own folder: `.qa-evidence/<attempt ID>/`. A later run must not overwrite a file of an earlier run. Run `git check-ignore -q .qa-evidence/`, with the `/` at the end. If git does not ignore the folder, stop before the first check, and name the line that `.gitignore` needs. Do not edit `.gitignore` yourself.

**The environment check, before the first check, in this order.** Each failure is a hard failure: each row that needs the environment is `UNKNOWN`, environment, and the run notes name exactly what is absent and how to correct it.

1. For a run with a browser step: the driver copies are current (`{base_directory}/browser-driver.md`, "Setup").
2. The `.env.qa.<name>` file exists, and it has each env name that the run needs: `node scripts/qa-browser.mjs env-check --qa-env .env.qa.<name> NAME…`. The command prints only the absent names, never a value. Give it each name that must come from the env file: the names of the Identities table, each `env:NAME` of a step, and each `QA_…` variable of a step, a helper or a precondition. `QA_EVIDENCE` is not one of them.
3. **The app runs the commit under test.** Start or restart the app in the background, with the Start command of `## Run setup`. Send its output to `$QA_EVIDENCE/app.log`, and record its process ID. Wait until the base URL answers, for 60 seconds at most. The commit is proved when `git rev-parse HEAD` gives the commit under test, `git status --porcelain --untracked-files=no` shows no changed product file, and you started the app from this checkout in this run. If the project can show its running revision, read it too. If you cannot prove the commit, each row that needs the app is `UNKNOWN`, environment. A plan with "Start: none" needs no app.
4. Each precondition of `## Run setup` passes, in order. P0 is always: the base URL answers.

## Bind

The verifier binds a task the first time that it runs the task. Read `{base_directory}/bindings-template.md` now, and follow its structure and its rules exactly.

1. Read the groups of the named tasks in the QA file, and its `## Setup` section. Read the tier and the pass rule of each criterion: the Criteria table is in the REQ, or in the ARCH when there is no REQ, and the `AC` criteria are below `## Architecture Criteria` in the ARCH. Read "Verification Access" in the ARCH, and the named tasks in TASKS with their cases. Read the diff of the commit under test to find the routes, the selectors and the commands.
2. Do not add, remove, change or replace a check, a step, an input or an `Expected` line. If a check cannot run as written, do not repair it: each of its rows is `UNKNOWN`, plan.
3. If the bindings file does not exist, create it with its `## Run setup` section: the Start command, the shell setup, the preconditions, the identities and the setup states. They come from "Verification Access" and from the `## Setup` table of the QA file.
4. Write one `## C<n>.<m>` section for each check, with one table row for each `Expected` line. The row ID is the check and the criterion: `C3.1 / R1.1`. The rows of one check are one sequence of steps.
5. For a check of a task with `Verification: ui` in TASKS, and with a browser step: add `console-errors` as the last browser step of the check, before an `[operator]` step.
6. Run each new binding on the commit under test (see "Run").
7. At the first `PASS` of an `assert` row, run its negative control. Record the baseline pass and the control failure in the evidence. A control that does not fail rejects the binding, in the same way as the audit.
8. Give the coordinator the IDs of the new bindings, the status of each row, the path of the results file, and the manifest path of the video.

`judge` and `judge-visual` rows have no negative control. Their steps collect the evidence, and the pass rule is the assertion.

**An operator row.** Bind it with the other rows of its check. Its steps contain the `[operator]` step. Its negative control runs at its first `PASS`, if the control needs no operator step. If it does, write `none: operator`.

## Audit

The coordinator starts one audit agent for each new binding, with this prompt and nothing else:

> Read the approved check `<check ID>` in `<QA file>`, its binding in `<bindings file>`, and the `## Run setup` section of that file. In the QA file, use only the group of that check. Do not read other files. Do not change the steps of the binding.
>
> Answer one question: **which wrong code would pass this binding?** Examine each row: the element that the step reaches, the values that it compares, and what it does not observe.
>
> Then check these rules. (1) Each row observes the product: the running app, a command, or stored data. A test that the implementer wrote is not the only evidence. (2) Each property that the `Expected` line or a step of the check names has its own assertion: "the error is visible below the field" needs the correct element, its visibility and its text. (3) Each assertion uses the exact values of the `Expected` line, and no assertion is weaker than it. (4) Each `assert` row has a negative control that breaks only the behavior of that row, or `none: operator` for an operator row. A judged row has `none: judged`. (5) No step, input or `Expected` line of the approved check is absent or changed. In a `[browser]` step, `expect-text`, `assert-url` and `expect-request` compare the whole text, path or URL, unless the step has `--contains`.
>
> If a wrong code passes, or a rule fails: replace `pending` in the `Audit:` field of the binding with `REJECTED, YYYY-MM-DD — <the wrong code or the rule>`. If not: replace it with `PASS, YYYY-MM-DD`. Change nothing else. If you found more than one reason, write the most important one in the field, and give the others in your reply. If the approved check itself is weak, do not reject the binding for that: say it in your reply.

| Audit result | Action |
|--------------|--------|
| `PASS` | The binding is frozen. Do not change it |
| `REJECTED`, the first time | The rows that this binding made do not count. The coordinator gives the reason to the verifier, with a new attempt ID. The verifier writes the binding again and runs it in a new section. A new audit agent reads it |
| `REJECTED`, the second time | Each row of the check is `UNKNOWN`, plan |

A result row counts only when its binding has `Audit: PASS`.

**A frozen binding that no longer resolves,** such as a selector that a later change renamed: a fresh verifier decides if the product is wrong or the binding is old. Only the verifier can write the binding again, one time, with a `Rebound:` line that gives the reason, and with a new audit. A wrong product is a `FAIL`, not a new binding.

## Run

1. **Run the environment check** (see "Environment").
2. **Make the setup states,** then run the checks in the order of the QA file. Make a state before the first check that needs it. After each check and after each negative control, run the Reset of each state that it changed, and make the state again before the next check that needs it. After the last check, reset each state. One lane: the checks run one after the other, never at the same time.
3. **Run each step as the binding states it.** A `[bash]` step is a shell command. A `[browser]` step is one driver command: read `{base_directory}/browser-driver.md` before the first one. A `Guard:` is part of its step: do what it says. Never change a step, a selector or an assertion during a run: a selector that a regression broke looks the same as a wrong selector.
4. **Mark each check that has a browser step** with `case <check ID> "<title>"` before its first browser action, and `case-end` after its last. The marker gives network assertions and console errors to one check. If the `console-errors` step of a `ui` task reports an error, each row of that check that ran is `FAIL`, and the evidence quotes the error.
5. **Use only the new part of a log.** Record the size of the log before the action, and assert only on the part after it.
6. **Write the evidence before the status:** the command and its output, or the path of the screenshot. A failed browser command saves a screenshot: name its path in the row.
7. **Judged rows.** The verifier collects the evidence: `get-text` for a text, a screenshot for a `judge-visual` row. It writes the evidence in the row, with `pending` in the Status cell. After the verifier ends, the coordinator starts one fresh judge for each row, with the prompt below. A row of a check that has a failed `assert` row gets no judge: the verifier writes `FAIL` for it, with "not judged: `<row ID>` failed". If a step of the judged row itself fails, such as `assert-visible`, the row is `FAIL`, with no judge.
8. **An `[operator]` step.** In the modes Task and All, do not wait. Run the steps before it. Each `Expected` line with the `[operator]` mark is `PENDING-OPERATOR`. A line with no mark gets a normal result. In the Operator mode, run each open check from its first step, and at the `[operator]` step print this, then stop and wait for the reply:

   > "**Operator required.** Please do this step, then reply done: [the text of the `[operator]` step, word for word]."

   After the reply, continue with the next step. If no step after the operator step can observe the result, ask the developer what happened, and quote the answer as the evidence: the row is `PASS` only when the answer states the result of the `Expected` line. The result of an operator row is valid only for its commit. A later code change makes the row `PENDING-OPERATOR` again.
9. **One failed check does not stop the run,** unless it breaks the environment for the checks after it.
10. **End the run:** `QA stop` for the browser, then stop the app that you started, by its process ID.

The judge prompt, with nothing else:

> You judge one row. The pass rule is: `<the pass rule of the criterion, word for word>`. The evidence is: `<the quoted text or output>`, or the screenshot at `<path>`, taken at the viewport `<width>x<height>`. Open the screenshot and look at it.
>
> First decide what you see in the evidence that the rule is about. Then decide the status: `PASS` if the evidence meets the rule, `FAIL` if it does not. There is no "minor" exception, and "close" is `FAIL`. If the evidence does not show what the rule needs, the status is `UNKNOWN, plan`, with the reason.
>
> Then open `<results file>`. In the section `## Run <attempt ID>`, find the row `<row ID>`. Add `Seen: <one sentence about what you saw>` at the end of its Evidence cell, and replace `pending` in its Status cell with your status. Change nothing else. Do not use the other rows, and do not read other files.

## Results

Read `{base_directory}/artifact-template.md` when you write the first result row, not earlier, and follow its structure exactly.

| Status | Meaning | What follows |
|--------|---------|--------------|
| `PASS` | The evidence meets the criterion | — |
| `FAIL` | The evidence does not meet it. No "minor" exception | A repair of the task |
| `UNKNOWN`, environment | The app, the env file or a driver failed, or the commit is not proved | Correct the environment, then run again |
| `UNKNOWN`, plan | The check cannot run as written, or no binding passes its audit | The plan needs an amendment: back to its phase, then `/challenge-plan`. For a QA plan: correct the plan with the developer |
| `PENDING-OPERATOR` | The `Expected` line has the `[operator]` mark, and the step needs the developer | The Operator mode |

- Each run is a new section. Never change or remove an earlier section.
- **Station B of a `/build-feature` run.** Before the first check, run the build and the full test suite, with the commands of `Suite` in "Verification Access". Save each output in `$QA_EVIDENCE/build.log` and `$QA_EVIDENCE/suite.log`. Write two rows first: `build` and `suite`, each with the command, the exit code and the path of the output, and `PASS` or `FAIL`. A failed build stops the run of the section: write no other row. A failed suite does not: run each check. In each other station and mode, do not run them.
- The verifier writes the rows. Each judge writes the status of its row. `pending` is not a status: it is in the Status cell of a judged row only until its judge writes.
- The completion word of a section is `complete` when each check of the run has its rows, and `stopped` when the run ended before that. In a `/build-feature` run, only `chain.sh record` writes it. In a `manual` section, the coordinator writes it. A `manual` section is not a pass of a `/build-feature` run.
- An idea for a new check, or a weak check that an audit agent reports, is a suggestion in the run notes. It does not change a status.
- A task passes when each row that an agent can run is `PASS`.

## You Must NOT

- Run against production, or against an environment that shares production data.
- Read, print or save a value from an `.env.qa.*` file.
- Add, remove, change, replace, skip or reorder a check.
- Change a binding after its audit, except through the one `Rebound:` path.
- Change a step, a selector or an assertion during a run.
- Use a test that the implementer wrote as the only evidence of a row.
- Judge a row against something other than its written pass rule.
- Write a status before its evidence, or give a status to a `judge-visual` row before a judge opened its screenshot.
- Excuse a failed row as minor, or write `PASS` for a row that did not run.
- Wait for the developer in the modes Task and All.
- Use a browser driver other than `qa-browser.mjs`.
- Write a result, a binding or a note into the QA file.
- Write a file with a fixed name in a temporary folder that another agent can use. Make your own folder with `mktemp -d`, or write in `$QA_EVIDENCE`. Never overwrite a file that you did not create.
- Change product code. The one exception is the temporary change of a negative control, in its own worktree. Never commit it.

## Reminders

- Use today's date and the commit under test in the section header.
- When done, tell the coordinator, or the developer, the status of each row and the path of the results file. For a failed row, give the row ID and its evidence: the check ID gives the task number (`C3.1` belongs to T3).
- In a `/build-feature` run, read the QA file with the read tool or `grep`. The deny rule for its edit can also refuse a shell command that only reads it, such as `sed -n`.
- This skill does not commit. In a `/build-feature` run, `chain.sh record` commits the bindings and the results. With no controller, the developer decides.
- The bindings and the results are in `specs/qa/` with the other artifacts. `/archive-issue <N>` retires them.
