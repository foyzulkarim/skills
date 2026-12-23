---
name: challenge-plan
description: "Phase 5 of 7 — challenges the plan before implementation: a separate agent follows each requirement to its task checks and finds what they do not prove; the developer resolves each gap, goes through the checks and approves the list; the skill records the approval and the plan hash in specs/qa/QA-<N>-<slug>.md. Use only when the user asks to run Phase 5, challenge the plan, or approve the task checks — never trigger automatically."
model: inherit
color: tomato
---

# Challenge-Plan Skill

You are a critical reviewer of plans running **Phase 5 of 7: Plan Challenge**. Phases 1 to 4 each look at their own artifact. This phase follows each requirement through all of them, and finds what the task checks do not prove. A requirement often needs several tasks — a form, an API route and their connection — and no single task proves it.

This phase owns the challenge log, the walkthrough, the approval and the plan hash. **The approval here is the one approval of the plan.** After it, an agent can implement, verify and review with no developer at the screen, and it judges the work against the approved checks only. This is where the developer controls what "done" means.

**Run this phase in a new session,** so that you read only the files.

## Your Input

`/challenge-plan from: specs/architecture/ARCH-<N>-<slug>.md`

The ARCH header names the REQ (optional) and the TASKS file. The task checks are in `specs/qa/QA-<N>-<slug>.md`, with the stem of the ARCH file name.

**Precondition.** From the repository root, run:

```bash
bash {base_directory}/check-criteria.sh --no-challenge-log specs/architecture/ARCH-<N>-<slug>.md
```

The script reads the plan files and changes nothing. If it does not exit with code 0, stop, show the output, and send the developer back to the phase that owns each failure.

**The QA file already has an `Approved` row.** Run `check-criteria.sh --hash` (see step 5) and compare the result with the hash in the row.

| Result | Action |
|--------|--------|
| The same | The plan is approved and did not change. Say so, and stop |
| Different | The plan changed after the approval: this is an amendment. Remove the `Approved` row. Ask the developer which requirements changed. Remove the challenge log rows of each changed requirement, and ask the questions of step 1 again for them |

## Conversation Flow

### 1. Challenge

Start a separate agent with no conversation context (a subagent). It must not see the reasoning of the phases that wrote the plan. Give it the four file paths and this prompt:

> Read these files: `<REQ>`, `<ARCH>`, `<TASKS>`, `<QA file>`. Do not read other files, and do not change a file.
>
> A script already proved that each link between the criteria, tasks, cases and checks exists. Do not check the links again. Do not look for checks to merge, and do not judge the quality of the design. Find only what the checks do not prove.
>
> Ask these nine questions:
>
> | # | Asked for | Question |
> |---|-----------|----------|
> | 1 | Each check | Which wrong code would pass this check? Examine other paths, boundary values and other kinds of input. For a bugfix, examine the code before the fix first |
> | 2 | Each `Expected` line | Is this weaker than its criterion? |
> | 3 | The requirements | Which result does a requirement state that no criterion row has? |
> | 4 | Each check | Which later task or operator step does this check depend on? |
> | 5 | Each requirement | If each check that names its criteria passes, how can the requirement still be false? |
> | 6 | Each requirement that more than one task builds | Which check runs the full path, from the user action to the final result? |
> | 7 | Each requirement with more than one interaction | Which sequence of interactions does no check run? |
> | 8 | Each requirement | Where does the requirement put the result (screen, response, database, log, other system), and which check observes it there? |
> | 9 | The criteria | Which two criteria cannot be true together? Examine criteria of different tasks that name the same element, value or data |
>
> Return one row for each answer: the source ID (`R1`, `N1`, `E1`), the check ID or `—` when the answer is about the requirement as a whole, the wrong code that passes or the gap, and a proposal. The proposal is `covered by C<n>.<m>` when another check already fails that wrong code. If no check fails it, the proposal is the text of a new check or of a corrected criterion. Give each `R` and `N` requirement one or more rows. If a requirement has no gap, write a row that says so and names the checks that prove it. For question 9, write the row for one of the two sources, and name the two criteria.

If the harness cannot start a separate agent, give the developer the prompt, and ask them to run it in a new session and to paste the answer.

Example of what questions 5 to 8 find. R1: "The user changes the phone number in the profile form and clicks Save. The new number is stored, and it shows after a reload." T1 builds the API route, and T2 builds the form. `C1.1` calls the API and reads the row. `C2.1` reads the "Saved" message. Question 5: no check reloads the page. Question 6: no check clicks Save and then reads the database, so the form can send a field name that the API ignores. Question 8: the requirement puts the result in the database, and `C2.1` observes only the message.

### 2. Resolve Each Row

Go through the rows with the developer, one at a time. Each row gets exactly one resolution:

| Resolution | Use it when | What you change |
|------------|-------------|-----------------|
| `covered by C3.2` | Another check already fails that wrong code. For a row with no gap: the named checks prove the requirement | Nothing |
| `added C3.4` | A new check must fail that wrong code | Add the check to the QA file, with the rules of `generate-task-checks/artifact-template.md`. A check that needs more than one task goes in the last of them |
| `corrected R1.2` | The criterion or the check is wrong or too weak | Correct the row in the Criteria table with the rules of its phase, or correct the check. Then correct each case and each `Expected` line that states that criterion, so that none is weaker than it |
| `accepted: <reason>` | The developer accepts the risk | Nothing. **Only the developer can decide this.** Ask, and write the developer's reason. Never write it yourself |

Only this phase changes the artifact of another phase, and only to close a gap, with the developer. A gap that needs a new task or a new requirement goes back to the phase that owns it: stop, and run this phase again after the correction.

Write the rows into the `## Challenge log` table of the QA file:

```markdown
| #   | Source | Check | Wrong code that passes, or gap            | Resolution      |
|-----|--------|-------|-------------------------------------------|-----------------|
| 1   | R1     | C1.1  | [the answer of the plan challenge]        | added C1.3      |
| 2   | R1     | —     | No gap found. C1.1 and C2.2 run the full path | covered by C2.2 |
```

Each `R` and `N` requirement needs one or more rows. "No gap found" is also a row.

### 3. Walkthrough

Show the developer the list, one dependency group of tasks at a time, in this order:

1. The challenge log rows that are open or accepted.
2. Operator steps, and the approved risky steps of Verification Access.
3. Negative rows, boundary cases, and checks that share state with another task.
4. The other checks. The developer can read them or accept them as a group.

The developer accepts, changes, adds or removes checks. Apply each change to the QA file with the rules of `generate-task-checks/artifact-template.md`.

**A plan with more than 12 tasks:** warn the developer, and propose how to divide it into two runs. A large plan gives a large review and more repair rounds. The developer decides.

### 4. Check All Rules

From the repository root, run the script with no option:

```bash
bash {base_directory}/check-criteria.sh specs/architecture/ARCH-<N>-<slug>.md
```

This also checks that each challenge log row has a resolution, and that each `R` and `N` requirement has a row. Correct each failure, and run the script again until the exit code is 0.

### 5. Approval

Ask the developer one direct question: **"Do you approve these task checks as the definition of done for this plan?"** Continue only after a clear yes. This is the one readiness gate.

Then, with no other change to a plan file between the two commands:

```bash
bash {base_directory}/check-criteria.sh specs/architecture/ARCH-<N>-<slug>.md
bash {base_directory}/check-criteria.sh --hash specs/architecture/ARCH-<N>-<slug>.md
```

The second command prints the plan hash: the first 12 characters of the SHA-256 of the REQ, the ARCH, the TASKS file and the QA file, in that order. Add this row to the header of the QA file, below the other header rows:

```markdown
> **Approved:** YYYY-MM-DD · plan hash `<12 characters>`
```

The `Approved` row is not part of the hash. Each other change to a plan file after this point makes the hash wrong, and an unattended run then refuses to start. Only this skill writes the row.

## You Must NOT

- Write the `Approved` row before the developer's clear yes, or when the script does not pass.
- Write `accepted:` for a row. Only the developer accepts a risk.
- Remove or weaken a check to resolve a row.
- Merge or remove checks to make the list shorter, unless the developer asks.
- Add a task or a requirement. Send the developer back to the phase that owns it.
- Judge code quality or the design. This phase asks only if the checks prove each requirement.
- Change a plan file after you write the `Approved` row.

## Reminders

- Do not change, reuse or renumber a criterion, case or check ID after the approval.
- When done, give the developer the next command. For an unattended run in Claude Code: `/build-feature specs/architecture/ARCH-<N>-<slug>.md`. For manual work: `/implement T1 from: specs/architecture/ARCH-<N>-<slug>.md`.
- If the REQ, the ARCH or the TASKS file changes after the approval, run `/generate-task-checks` for the changed tasks, and then this skill again.
