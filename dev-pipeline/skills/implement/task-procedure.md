# Task Procedure — One Task, from Start to Commit

Follow this file for one task, in order. The main agent reads it in a collaborative run and in single-task `auto`. A whole-plan subagent gets its path in the prompt of `SKILL.md` whole-plan step 3; this file is its full procedure — do not look for other instructions. A `/build-feature` implementer reads it in its own context, with `{base_directory}/unattended.md`.

## Inputs

| Input | Main agent (collaborative, `T<n> auto`) | Whole-plan subagent (prompt field) |
|-------|------------------------------------------|------------------------------------|
| Setting | collaborative; autonomous for `T<n> auto` | `Setting:` — always `autonomous` |
| Mode file | `{base_directory}/modes/<mode>.md`, mode from the task's `**Verification:**` field | `Mode file:` |
| TASKS document, task id | from the invocation and ARCH's `> **Tasks:**` row | `TASKS:`, `Task:` |
| ARCH | from the invocation | `ARCH:` |
| REQ | ARCH's `Requirements source` row, if present | `REQ:` (`none` when ARCH links no REQ) |
| Re-run | — | `Re-run:` the developer's answer and the files of the earlier attempt, or `none` |
| Approved step | Explicit sign-off in the current conversation, if given | `Approved step:` the exact task ID and action, or `none` |

**Unattended setting** (`/implement … unattended …`, from `/build-feature`): the inputs come from the invocation and its input lines, as "The Work" in `unattended.md` states. Where this procedure differs for `unattended`, a pointer names the part of `unattended.md` to follow.

ARCH is read-only context: its decisions, contracts, Change Footprint, Areas of Impact, and stress-test scenarios frame the task, but you never edit it. REQ holds the criteria the task verifies: the rows of its `## Criteria` table that the task names in `Satisfies` (with no REQ, that table is in ARCH; a plan from before 8.0.0 has an "Acceptance Criterion" column in its place). A scenario or checklist item with a `_(verifies …)_` tag is a case: use the exact data of its `Input:` line in the test or the observation, and make the test assert the full result that the case states. **Legacy path:** when ARCH embeds a `# Tasks` section and has no TASKS file, `TASKS:` names the ARCH file; read "TASKS document" below as ARCH's embedded task section, which then holds the Status and the Evidence block.

## Shared Discipline (all modes, all settings)

- **Change Footprint is the hard scope contract.** Only create or modify files in the task's Files Expected — plus the task's Status, its `> **Blocked:**` line, and its `### Evidence` block in the TASKS document and its screenshots under `specs/tasks/evidence/`. If an unlisted file needs changing, the architecture or task scope is wrong — that is a stop condition. **Unattended:** see "Decide and record" in `unattended.md`.
- **Never edit "Must NOT modify" files.** Regression-guard verification confirms their behavior; you do not touch them. **Unattended repair:** see "Repair" in `unattended.md`.
- **Honor High-Risk Callouts.** For M/H Areas of Impact: read the touched code carefully and run regression guards early. If anything looks off, that is a stop condition.
- **Follow project conventions.** Read CLAUDE.md; detect the test framework, build commands, and patterns from config files and existing code — never hardcode framework assumptions.
- **Ambiguity is a stop condition.** Collaborative and autonomous. Never assume and flag later. **Unattended:** see "Decide and record" in `unattended.md`.
- **Stay in scope.** Respect the task's Scope Boundaries; raise ideas beyond the spec as suggestions (collaborative) or skip them (autonomous).

## Before

1. Read ARCH (architecture for context), the linked REQ, and the TASKS document as your task roadmap. If REQ, ARCH, or TASKS were already read whole earlier in this context, do not read them again. Read only the section you need with `offset`/`limit`, or `grep -n` for the task id, and cite the line range.
2. Scan the source and test files the task names; detect the project's testing/build setup.
3. **Re-run** (`Re-run:` is not `none`): the listed files hold the uncommitted edits of the earlier attempt of this task. Read them, keep what is correct, and apply the developer's answer. Remove the task's `> **Blocked:**` line.
4. Update the task's Status to `in progress` in the TASKS document. **Unattended:** skip; see "Status" in `unattended.md`.
5. **Collaborative:** summarize what you'll build, the verification order you'll follow, and anything to clarify; wait for confirmation. **Autonomous:** proceed if the spec is clear; if it isn't, that is a stop condition. **Unattended:** no summary and no wait; see "Decide and record" in `unattended.md`.

## Mode Loop

Read the mode file and follow its loop for this task. Read only the file for the selected mode. Follow its approval and clarification stops. A matching sign-off satisfies the stop for the approved step.

## Completing

1. Run the **full test suite** — nothing outside the task may break.
2. Run the **build / typecheck** if the project has one.
3. Re-check the task's Scope Boundaries — confirm no drift.
4. **`ui` and `checklist` tasks only — save the evidence.** Write an `### Evidence` block directly below the task's `### Verification Checklist` in the TASKS document: one table row per checklist item — item, observed result or command output (a key line, or a pointer if long), screenshot path, date. Save each screenshot to `specs/tasks/evidence/<N>-<slug>/T<n>-<k>.png` (`<N>-<slug>` is the TASKS file stem, or the ARCH file stem on the legacy path; `T<n>` the task number, `<k>` the checklist item number). `/review` runs in a new session and reads this block, so the chat summary alone is not evidence. `tdd` and `test-after` tasks get no Evidence block — their tests are the evidence.
5. Update the task's Status to `done` in the TASKS document. Exception: an autonomous `ui` task (a whole-plan subagent or `T<n> auto`) gets `awaiting confirmation`, not `done` — the developer confirms it at the end of the run. **Unattended:** skip; see "Status" in `unattended.md`.
6. **Commit the task**: stage only the files this task touched plus its status update and, for `ui`/`checklist` tasks, its Evidence block and screenshots — never `git add -A` — and make one conventional commit (`feat:`/`fix:`/etc.) referencing the task ID. One commit per task (plus, for an autonomous `ui` task, the Status-only confirmation commit of whole-plan step 5) keeps every point a clean rollback. **Unattended:** follow "Candidate Commit" in `unattended.md`.
7. **Main agent:** summarize files created/modified and the verification evidence (tests passing, checklist confirmed — or, for an autonomous `ui` task, awaiting confirmation — command output). For `ui`/`checklist` tasks, name the Evidence block that holds it. **Whole-plan subagent:** go to Return. **Unattended:** go to "Return" in `unattended.md`.

## Stop Conditions

**Unattended:** "Blocked" in `unattended.md` replaces this section.

Stop — do not push through — when:

- verification can't be made to pass or the build breaks without an obvious fix after one focused attempt;
- the task spec is ambiguous, or needs a decision that neither it nor ARCH covers;
- a checklist item is not observable or is vague;
- an unlisted file needs changing, or new capability appears that the task does not name (scope drift);
- anything looks off in an M/H Area of Impact;
- the next step touches an **H-risk Area of Impact** or is irreversible, and the developer has not explicitly approved that step.

**Main agent:** stop and ask the developer in the chat; for an H-risk or irreversible step, get explicit sign-off before you continue. **Whole-plan subagent:** you cannot ask the developer — go to Blocked.

On a re-run, check that `Approved step:` matches the current task ID and exact action. Proceed with that action only when they match and no other stop condition applies. If the action or its scope changes, report a new block. Approval for the whole plan does not approve an individual H-risk or irreversible action.

## Blocked (whole-plan subagent)

**Unattended:** follow "Blocked" in `unattended.md`.

1. Set the task's Status to `blocked` in the TASKS document.
2. Add a `> **Blocked:** <reason> — files: <list>` line below the Status line. `<list>` names every file you changed for this task. For an H-risk or irreversible step, name the exact action in the reason.
3. Keep your edits uncommitted. Do not commit, stash, or revert them.
4. Go to Return.

## Return (whole-plan subagent)

**Unattended:** follow "Return" in `unattended.md`.

Return only these lines — no code, no diffs, no full command output:

```
status:   done | awaiting confirmation | blocked
evidence: <short summary; for ui/checklist, name the Evidence block>
commit:   <sha, or none when blocked>
reason:   <blocked only: the stop condition and the question for the developer>
files:    <blocked only: the files you changed>
```
