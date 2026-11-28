# dev-pipeline — Ideas Backlog

> **Date:** 2026-10-16
> **Baseline:** v6.2.1 (`3b8ccca`)
> **Status:** Brainstorm. **Nothing here is decided.** Each open question has a *leaning*,
> recorded so the thinking isn't lost. Re-open any of them when the item becomes an issue.
> Each item is sized to become one `/start-task` issue.

## Contents

1. [How to read this](#how-to-read-this)
2. [At a glance](#at-a-glance)
3. [Part 1 — Cleanup](#part-1--cleanup)
4. [Part 2 — Features](#part-2--features)
5. [Part 3 — Principles for ambient AI](#part-3--principles-for-ambient-ai)
6. [Part 4 — Cross-cutting questions](#part-4--cross-cutting-questions)
7. [Part 5 — Suggested sequencing](#part-5--suggested-sequencing)
8. [Appendix — Mods reference](#appendix--mods-reference)

---

## How to read this

The plugin's job is a structured, artifact-driven path from intent to merged code:

```
REQ → ARCH → TASKS → implement → review ∥ QA → PR → merge → archive
```

Each idea is judged by whether it closes a gap in that path, makes a phase more
trustworthy, or lowers the cost of running the pipeline.

- **Cleanup** items (`C#`) come first, with confirmed problems before decisions.
- **Features** (`F#`) are grouped into themes and ordered by dependency: foundations first.
- **Surface** says where a feature lives: *skill*, *script*, or *mod*. A mod can draw in a
  pane, a band above the prompt, the status line, a toast, or a transcript line, and it can
  react through hooks. See the [Appendix](#appendix--mods-reference).
- **Merged from** lists earlier draft IDs (B#, C#, D#), so nothing was lost in the dedup.

### Question format

Each open question sits directly under its idea:

> ❓ **The question?**
> → **Leaning:** the answer that currently looks best. *Why it looks best.* `👤`

| Mark | Meaning |
|------|---------|
| `👤` | Leaning chosen by you in the Q&A on 2026-10-16 |
| `🤖` | Leaning chosen by Claude, as you delegated the rest of the Q&A |
| `⚠️` | You chose differently from Claude's suggestion; Claude's alternative is noted |

---

## At a glance

### Cleanup

| ID | Item | Type | Leaning |
|----|------|------|---------|
| C1 | Broken `file-tree.sh` path in `plan-requirements` | 🐞 Confirmed bug | Drop the hint, delete `dev-pipeline/scripts/` |
| C2 | `sync-skills` can't run from an installed plugin | 🐞 Confirmed bug | Move back to repo-local |
| C3 | `dev-pipeline/rules/` is orphaned | 🧹 Dead code | Delete |
| C4 | Stale docs (`CLAUDE.md` / `README.md` trees) | 📄 Docs | Fix after C1–C3 |
| C5 | Observability skills inside a pipeline plugin | 🤔 Decision | Keep for now |
| C6 | Pre-5.0.0 legacy paths | 🤔 Decision | Remove in next major |

### Features

| ID | Feature | Theme | Surface | Depends on |
|----|---------|-------|---------|------------|
| F1 | Tests & evals | Foundation | CI | — |
| F2 | Pipeline status & navigator | Foundation | script + mod | — |
| F3 | Handoff & resume | Flow | skill + mod | F2 |
| F4 | Safety hooks | Guardrails | mod (hooks) | — |
| F5 | TDD indicator | Guardrails | mod | — |
| F6 | Spec fidelity: amendments + drift | Guardrails | skill + mod | F2 |
| F7 | `/open-pr` + PR story | Close the loop | skill | — |
| F8 | `/address-review` + live findings | Close the loop | skill + mod | — |
| F9 | Live QA board | Close the loop | mod | — |
| F10 | Risk map | Ambient AI | mod | F2 |
| F11 | One question per task | Ambient AI | mod | F2 |
| F12 | Background app scout | Ambient AI | skill + mod | — |
| F13 | Low-confidence markers | Ambient AI | skill + mod | — |
| F14 | Decision journal | Memory | skill + mod | — |
| F15 | Past-issue recall | Memory | mod | F14 |
| F16 | Lessons become rules | Memory | skill | F8 |
| F17 | Estimate calibration | Memory | skill | F16 |
| F18 | Cost per issue & budget | Cost | script + mod | C5 |
| F19 | Live waste alerts | Cost | mod | C5 |
| F20 | Weekly craft recap | Reflection | skill + mod | F18 |
| F21 | Issue replay | Reflection | skill | F14, F18 |

---

## Part 1 — Cleanup

### C1. Broken `file-tree.sh` path in `plan-requirements` 🐞

`plan-requirements/SKILL.md:154` tells the agent to run `./dev-pipeline/scripts/file-tree.sh`.
That path exists only inside this repo, so it doesn't resolve for anyone who installed the
plugin. The shared copies in `dev-pipeline/scripts/` have also fallen out of sync with the
bundled copies in `plan-architecture/`; for example, they lack the absolute-path fix from
`7594c22`.

| Option | Tradeoff |
|--------|----------|
| **Drop the hint, delete `dev-pipeline/scripts/`** | Smallest change; the skill already says "don't survey the codebase" |
| Bundle into `plan-requirements/` via `{base_directory}` | Works everywhere; a third copy of the script |
| One shared copy referenced by both skills | One source; depends on unverified path resolution |

> ❓ **How should the broken path be fixed?**
> → **Leaning:** Drop the hint and delete the folder. *The hint contradicts the skill's own
> no-survey rule, and deleting removes the drifted copies.* `👤`

### C2. `sync-skills` can't run from an installed plugin 🐞

The skill drives `scripts/sync-skills.sh` and `scripts/sync-targets.json` at the repo root.
Neither is part of the plugin.

| Option | Tradeoff |
|--------|----------|
| **Move back to repo-local (`.claude/skills/`)** | Accurate scope; it leaves the plugin |
| Bundle the script into the skill | Works for everyone, but syncs *installed* skills, which is a different job |
| Keep it, with a maintainer-only preflight | Least change; a dead skill for most users |

> ❓ **What should happen to `sync-skills`?**
> → **Leaning:** Move back to repo-local. *It syncs this repo's working copy, which is
> maintainer tooling.* `👤`

### C3. `dev-pipeline/rules/` is orphaned 🧹

No skill reads it; the only reference is the tree in `README.md:128`. Its `paths:`
frontmatter is the project-rules format, which a plugin doesn't install. Its content
overlaps with the review checks `express-patterns`, `database-patterns`, `error-handling`
and `test-coverage`.

> ❓ **Delete, wire into `/review`, or keep as a seed for F16?**
> → **Leaning:** Delete. *Nothing that loads today is lost, and git history keeps the content
> if F16 ever wants examples.* `👤`

### C4. Stale docs 📄

- The `CLAUDE.md` tree omits `session-audit` and the five `artifact-template.md` files, and
  still lists `rules/` and `scripts/` as live.
- Update the `README.md` tree in the same pass.
- Local only, untracked: an empty `dev-pipeline/proposals/` and an empty `.worktrees/`.

No open questions. Do this in the same PR as C1–C3.

### C5. Observability skills inside a pipeline plugin 🤔

`session-stats`, `session-audit` and `setup-cost-tracking` aren't pipeline phases, and they
bring the only Node dependency. The marketplace already supports more than one plugin.

> ❓ **Keep them in `dev-pipeline`, or split them into a `session-tools` plugin?**
> → **Leaning:** Keep for now. *Splitting is a breaking change nobody has asked for.* `👤`

> ❓ **When should this be revisited?**
> → **Leaning:** When F18/F19 start. *That's when the plugin boundary actually affects where
> code goes.* `🤖`

### C6. Pre-5.0.0 legacy paths 🤔

`implement` (6 mentions), `review` (4) and `plan-qa` (1) carry branches for un-prefixed
`REQ-<slug>.md` files and ARCH docs with an embedded `# Tasks` section. `CLAUDE.md` promises
these are "read indefinitely".

> ❓ **Keep, deprecate, or remove?**
> → **Leaning:** Remove in the next major version, announced in the changelog, with
> `/generate-tasks` as the migration path. *`/archive-issue` clears specs after merge, so
> few legacy docs remain; shorter skills save tokens on every call.* `👤`

> ❓ **Do any active repos still hold pre-5.0.0 artifacts?**
> → **Leaning:** Check your own repos for un-prefixed `specs/` files before the release.
> *Make it a release checklist item rather than a blocker.* `🤖`

---

## Part 2 — Features

### Theme A — Foundation

#### F1. Tests & evals

**Why:** the repo has no tests, and the scripts that change git state have regressed before
(`aceeb4b` worktree race, `8489dcc`, `d8067cc` heredoc expansion).

- **Script tests:** throwaway git repos asserting what the scripts promise: sensitive-file
  exclusion, embedded-gitlink unstaging, the `..` path rejection, and refusal on a dirty
  tree. Run in CI on macOS and Linux, which checks the "portable bash" claim.
- **Skill evals** (`claude plugin eval`): every task gets a verification mode, `/review`
  never fixes code, and skills stay quiet when they shouldn't trigger.

> ❓ **Should CI block merges?**
> → **Leaning:** Script tests block; skill evals report only. *Script tests are
> deterministic, so red means a real bug; model-driven evals can be flaky.* `👤`

> ❓ **Which skills get evals first?**
> → **Leaning:** `implement` + `review`. *Most used and most behaviour-heavy; the mutating
> scripts are covered by the script tests.* `👤`

#### F2. Pipeline status & navigator

**Why:** pipeline state is spread across six `specs/` folders, the branch, the PR and the
worktrees, so resuming means rediscovering it by hand.
**Merged from:** B3, C1, C2, C3, D2

| Surface | What the user sees |
|---------|--------------------|
| `/pipeline-status` (script) | Which artifacts exist, TASKS progress, review and QA verdicts, PR state, lane, and the **next command** |
| Pane | The same, kept up to date |
| Band above the prompt | `#42 · Phase 4 · T3/7 · tdd`, plus a warning when the branch doesn't match the TASKS file |
| Lanes view | Every `.worktrees/<N>` with its phase and PR state, and whether it's ready for `/finish-worktree` |
| Ghost text in the prompt | The next command, already typed; Tab accepts it |

> ❓ **What should it show with no arguments?**
> → **Leaning:** The current branch's issue; on the default branch, every in-flight issue.
> *Matches what you're looking at in each place.* `👤`

> ❓ **When should the next command appear as ghost text?**
> → **Leaning:** Only when the next step is certain. At forks (review vs QA), the pane shows
> both. *A wrong suggestion one Tab away erodes trust, and the gate order is deliberately
> left to you.* `👤`

### Theme B — Flow: resume without friction

#### F3. Handoff & resume

**Why:** this applies the cache-TTL rule in your global CLAUDE.md. Clearing the session
should be free, because nothing is lost.
**Merged from:** C9, C10, D1, D3

- **Cache meter:** the status line counts down the 5-minute cache window. Once you've been
  idle past it, the band says the cache is cold.
- **`/handoff`:** writes the current pipeline state into `specs/context/<id>.md`.
- **Auto handoff:** the note is already written when you go idle.
- **Resume card:** the next session opens on one line, for example "Stopped at T4. The test
  was red because the empty-cart case returns null. Next: `/implement T4`."

> ❓ **Overwrite `specs/context/<id>.md` or append to it?**
> → **Leaning:** Append a dated section; the resume card reads only the latest one. *Keeps
> `start-task`'s original context and builds a trail of sessions.* `👤`

> ❓ **When should the resume card appear?**
> → **Leaning:** Only on branches linked to an issue. *That's where there's real state; it
> would be noise elsewhere.* `👤`

> ❓ **Should idle trigger the handoff automatically or only offer it?**
> → **Leaning:** Write it automatically. *The value is that it's already there; it's a local
> note, not code or a spec, so "propose, never impose" still holds.* `👤`

### Theme C — Guardrails in the flow

#### F4. Safety hooks

**Merged from:** C6 (mod list)

Block force-pushes and committing `.env.qa.*` files, and guard deleting `specs/` files
before `/archive-issue`. These are rules the bundled scripts already enforce; the hooks
would apply them to every tool call.

> ❓ **Block or warn?**
> → **Leaning:** Block what can't be undone (force-push, secrets); warn on what git can
> recover (deleting `specs/` files). *A leaked secret can't be taken back; a deleted file
> can.* `👤`

> ❓ **Can projects extend the list?**
> → **Leaning:** Add only, no removal. *Projects can guard their own traps but can't switch
> off the built-in safety rules.* `👤`

#### F5. TDD indicator

**Merged from:** C4 (mod list)

The status line shows RED or GREEN from test runs during tdd tasks, and warns when
implementation code is edited before a failing test exists.

> ❓ **Should it also run during test-after tasks?**
> → **Leaning:** One reminder at task end if no test was added. *test-after writes code
> first by design, so mid-task warnings would be wrong.* `👤`

> ❓ **Should the RED/GREEN history be saved as evidence for `/review`?**
> → **Leaning:** No, display only. *Keeps the indicator lightweight with no new artifact.*
> `👤` `⚠️` *Claude suggested saving it, so the static-only task-completion check would gain
> evidence it can verify; worth revisiting if review trust becomes an issue.*

#### F6. Spec fidelity: amendments + drift

**Why:** ARCH drifts from the code without anyone noticing, and pipeline-mode `/review` then
judges the code against a stale spec.
**Merged from:** B5, C5, D5

- **Amendments:** `/implement` appends an entry to an `## Amendments` section in ARCH (what
  changed, why, which task found it). `/review` reads approved amendments as accepted
  deviations, not findings.
- **Footprint guard:** an edit outside ARCH's change footprint logs a line in the transcript.
- **Drift indicator:** turns from clear to cloudy as the code moves away from ARCH. It never
  blocks.

> ❓ **Does an amendment need your approval?**
> → **Leaning:** Logged immediately, confirmed in a batch at task end. *Doesn't break your
> flow, and every deviation is still approved before review accepts it.* `👤`

> ❓ **How precise should the footprint guard be?**
> → **Leaning:** Per file for edits; new files are fine inside directories ARCH named.
> *ARCH can't predict every helper file, and strict checks train you to ignore them.* `👤`

> ❓ **Should heavy drift show up in `/review`'s triage?**
> → **Leaning:** Yes. *It helps scope which checks to run.* `👤`

### Theme D — Close the loop to merge

#### F7. `/open-pr` + PR story

**Why:** the pipeline diagram says Phase 5 outputs a PR, but no skill creates one.
**Merged from:** B1, D17

Opens or updates the PR for the current branch. The body is assembled from the artifacts:
the REQ problem, an ARCH summary, the TASKS checklist with verification modes, the review
verdict, the QA verdict, and `Closes #N`. Zero-confirmation by default, with `ask` to
preview the body, matching `/commit`.

> ❓ **Draft or ready?**
> → **Leaning:** Draft until the applicable gates pass, then flipped to ready. *The PR state
> tells reviewers the truth.* `👤`

> ❓ **What happens to the body on re-runs?**
> → **Leaning:** Only the sections it generated are refreshed; manual edits are kept.
> *Status stays current without wiping what humans wrote.* `👤`

> ❓ **Is the demo clip from the QA run in v1?**
> → **Leaning:** Later. *It needs `/execute-qa` to record runs, which it doesn't do today.*
> `👤`

#### F8. `/address-review` + live findings

**Why:** `/review` deliberately doesn't fix code, so findings and their fixes aren't
connected.
**Merged from:** B2, C8, D4

- **The skill:** triages each finding as fix, won't fix (with a reason) or defer. Fixes go
  through `/implement`'s verification modes, and a "Resolution" section is appended so a
  re-review checks only what changed.
- **Pane:** findings by severity, ticked off as they're resolved.
- **Early review:** likely findings appear while tasks finish, before `/review` runs.

> ❓ **What should it read?**
> → **Leaning:** The CODE-REVIEW report plus GitHub PR comments. *Human reviewers leave their
> findings as PR comments.* `👤`

> ❓ **What happens to a deferred finding?**
> → **Leaning:** Offer to open an issue, with one yes/no per batch. *Tracked without
> flooding the tracker.* `👤`

> ❓ **How do early findings relate to the real `/review`?**
> → **Leaning:** Fully independent: `/review` never reads them and re-checks everything.
> *No shared blind spots; early findings just make review come back clean.* `👤`

#### F9. Live QA board

**Merged from:** C7 (mod list)

A pane showing per-lane case progress and PASS/FAIL counts during `/execute-qa`, and a toast
when an operator handoff is waiting for you.

> ❓ **Should handoffs also push to your phone?**
> → **Leaning:** Handoffs only. *A handoff blocks the run until you act; progress can stay in
> the pane.* `👤`

### Theme E — Ambient AI: noticing things for you

Every item here follows [Part 3](#part-3--principles-for-ambient-ai). Every signal flows into
QA the same way: as **suggested cases** in the `/plan-qa` interview, never as auto-added ones.

#### F10. Risk map

**Merged from:** D6

Each changed file gets a quiet colour for how likely it is to break something.

> ❓ **Should it feed `/plan-qa`?**
> → **Leaning:** As suggested cases you accept or drop. *Uses the signal without breaking
> plan-qa's interview-first design.* `👤`

> ❓ **Should it appear in `/review`?**
> → **Leaning:** In triage only, not the report. *An unverified score in the report would
> read like a finding.* `👤`

#### F11. One question per task

**Merged from:** D7

At a natural pause, it asks the one question you didn't think of ("What happens when two
users accept the same invite?"). It asks rather than answers.

> ❓ **Should your answers be saved into ARCH?**
> → **Leaning:** Only when the answer reveals a real edge case; then offer to add it to
> ARCH's edge-case rows. *requirement-coverage will then check it; throwaway answers aren't
> saved.* `👤`

> ❓ **How often should it ask?**
> → **Leaning:** Once per task, with a mute for the session. *Rare enough to stay welcome.*
> `👤`

#### F12. Background app scout

**Merged from:** D8

While tests or CI run, it explores the running app and comes back with "the empty state on
`/orders` looks broken (screenshot)".

> ❓ **Which environments may it touch without asking?**
> → **Leaning:** Local only. *Exploring creates data; on shared environments that affects
> other people.* `👤`

> ❓ **What happens to its findings?**
> → **Leaning:** They become suggested QA cases, the same path as F10. `👤`

#### F13. Low-confidence markers

**Merged from:** D9

Code the AI wrote with low confidence is quietly marked, so your review effort goes where it
was guessing.

> ❓ **Where should the markers show up?**
> → **Leaning:** In the pane while you work, and handed to `/review`'s triage. Not in the
> report. *They're useful when acting on them is cheap; in the report they'd read like
> findings.* `👤`

### Theme F — Memory: it gets smarter about your repo

#### F14. Decision journal

**Merged from:** D10

Captures the "why" from the session without asking ("chose polling over websockets because
of the proxy"). Months later, someone touching that code sees: "decided on Sep 4, here's
why."

> ❓ **Where do decisions live, and do they survive `/archive-issue`?**
> → **Leaning:** A decisions log in the repo, outside `specs/` (for example
> `docs/decisions/`). *It travels with the code and isn't removed by archiving.* `👤`

#### F15. Past-issue recall

**Merged from:** D11

"This looks like the worktree race in #31; here's how you fixed it."

> ❓ **How wide should recall reach?**
> → **Leaning:** This repo only. *Relevant matches, and nothing leaks between client or
> employer repos.* `👤`

> ❓ **What should it draw on?**
> → **Leaning:** The wiki archive, the F14 decisions log, and git history. *Together they
> cover the specs, the whys, and the fixes.* `👤`

#### F16. Lessons become rules

**Merged from:** B6, B8, D13

- **`/retro`:** after archiving, compares ARCH's footprint estimate with the files actually
  touched and lists review findings and QA FAILs. It proposes up to 3 edits, each approved
  separately.
- **Bring-your-own review checks:** `/review` also discovers `.claude/review-checks/*.md` in
  the target repo. This answers the Node-heavy bias, where 3 of the 17 checks are
  stack-specific.
- **Promotion:** a finding that repeats is proposed as a project check or a CLAUDE.md line.

> ❓ **Where should promoted lessons go?**
> → **Leaning:** It depends on the lesson. Checkable patterns become review checks (enforced);
> conventions and context go to CLAUDE.md (read every session). `👤`

> ❓ **Should `rules/` seed the first example checks?**
> → **Leaning:** No. *C3 deletes `rules/`; git history keeps it if examples are ever wanted.*
> `👤`

#### F17. Estimate calibration

**Merged from:** D12

"Your ARCH estimates undercount database changes by about 40%." No judgement; it improves
the next plan.

> ❓ **How many finished issues before it shows anything?**
> → **Leaning:** 5. *Enough to see a pattern without waiting months.* `👤`

> ❓ **Should `/plan-architecture` apply it?**
> → **Leaning:** Mention it only, during the footprint walk. *You adjust the estimate; the
> skill doesn't silently inflate it.* `👤`

### Theme G — Cost

#### F18. Cost per issue & budget

**Merged from:** B7, C12, D15

Links session costs to issues by branch name and to phases by the skill invoked. Shown as a
per-issue table, a status-line figure, and a budget gauge that warns *before* you go over.

> ❓ **How is a session covering two issues split?**
> → **Leaning:** By time on each branch. *Accurate when you switch lanes mid-session.* `👤`

> ❓ **Should cost appear on the `/archive-issue` wiki page?**
> → **Leaning:** Yes. *The wiki page is the issue's permanent record, and it feeds F17 and
> F20.* `👤`

> ❓ **Where does the budget come from?**
> → **Leaning:** Learned from similar issues, which you can override. *Works with zero setup.*
> `👤`

#### F19. Live waste alerts

**Merged from:** C11

A few `session-audit` rules applied live instead of only after the fact.

> ❓ **Which patterns should alert live?**
> → **Leaning:** Repeated reads (the same file read 3 or more times) and huge tool outputs.
> *Common, cheap to fix in the moment, and low on false alarms; retry-loop detection is
> harder to judge live.* `👤`

### Theme H — Reflection: reasons to come back

#### F20. Weekly craft recap

**Merged from:** D14

Issues shipped, critical bugs caught before QA, how many tasks really went red before green,
and cost per issue against your usual. About getting better at the craft, not streaks and
badges.

> ❓ **Where is it delivered?**
> → **Leaning:** In the pane during the first session of the week. *Where you already are.*
> `👤`

> ❓ **One repo or all of them?**
> → **Leaning:** All repos, kept private in `~/.claude`. *The recap is about your craft, not
> one project. It's shown only to you, so F15's cross-repo leakage concern doesn't apply.*
> `🤖`

#### F21. Issue replay

**Merged from:** D16

Scrub through how an issue changed from REQ to merge: decisions, red/green moments, review
fixes. For retros, onboarding and case studies.

> ❓ **v1 or later?**
> → **Leaning:** Later. *It mostly re-presents data from F14 and F18; build those first and
> replay becomes cheap.* `🤖`

---

## Part 3 — Principles for ambient AI

These rules apply to every ambient feature (F8 early review, F10–F15, F19).

| Principle | Meaning |
|-----------|---------|
| **Speak at natural pauses** | When a task finishes, tests are running, or you're idle. Never mid-edit. |
| **One thing at a time** | Extra items wait in a queue rather than piling up. |
| **Evidence or silence** | Every claim comes with a file and line, a screenshot, or a past issue. |
| **Quiet to dismiss, learns from it** | If the same kind of note is ignored three times, it stops showing it. |
| **Propose, never impose** | It never changes code or specs without approval. Local notes (F3) are the only exception. |
| **One path into QA** | Signals from F10 and F12 become *suggested* cases in `/plan-qa`, never auto-added ones. |
| **Triage, not verdicts** | Ambient signals (F6, F10, F13) inform `/review`'s triage, never its report. |

**Where the stickiness comes from:** F3 + F14 + F15 + F16. The plugin builds up memory of
your repo and your habits, so leaving would mean losing that.

---

## Part 4 — Cross-cutting questions

All leanings in this part are `🤖`. Several are *research first*, not opinions.

> ❓ **How do mods ship inside a plugin? Is the mod directory auto-scanned like skills?**
> → **Leaning:** Research first, in the official mods docs, before F2's mod surface starts.
> *A packaging limit could change whether mod features live in this plugin at all.*

> ❓ **What happens on other harnesses?** Mods are Claude Code-specific.
> → **Leaning:** Each feature works as a plain skill or script; the mod is an extra layer.
> On other harnesses you get `/pipeline-status` without the pane. *Keeps the
> multi-harness promise.*

> ❓ **Can a mod see which skill is running?** F2's band and F6's footprint guard depend on it.
> → **Leaning:** Research first. *If it can't, fall back to inferring the phase from which
> artifacts exist, which F2's script does anyway.*

> ❓ **One source of truth for pipeline state?**
> → **Leaning:** Yes. Every mod renders F2's script output rather than reading `specs/`
> itself. *One parser to test (F1), and skills, mods and other harnesses all agree.*

> ❓ **Terminal vs Desktop: which display spots should features rely on?**
> → **Leaning:** The pane, the band above the prompt, and transcript lines, which the docs
> say work in both. The status line and toasts are extras. *Nothing important should
> exist only in one app.*

> ❓ **Where does memory live?**
> → **Leaning:** By who it serves:
>
> | Data | Location | Why |
> |------|----------|-----|
> | Decisions (F14) | Repo, outside `specs/` | Travels with the code; survives archiving |
> | Archived specs, per-issue cost (F15, F18) | GitHub wiki | The permanent record of each issue |
> | Calibration, recap, waste stats (F17, F19, F20) | `~/.claude` | About you, not the project; private |

---

## Part 5 — Suggested sequencing

Built from the leanings above. Re-order freely.

| Stage | Items | Rationale |
|-------|-------|-----------|
| **0. Hygiene** | C1, C2, C3, C4 | One PR: fixes real breakage and removes dead code |
| **1. Trust** | F1 | Script tests before touching the mutating scripts again |
| **2. Foundation** | F2, F4 | F2 is the base most mod features need; F4 depends on nothing |
| **3. Close the loop** | F7, F8, F3 | Completes the path to merge, and makes resuming free |
| **4. Guardrails** | F5, F6, F9 | Keeps the pipeline honest in the flow |
| **5. Memory** | F14 → F15 → F16 → F17 | Where the stickiness comes from |
| **6. Cost** | Revisit C5, then F18, F19 | Plugin boundary decided before cost code lands |
| **7. Ambient AI** | F10, F11, F12, F13 | After Part 3's principles are tested on F8 |
| **8. Reflection** | F20, F21 | Built on data from stages 5–6 |
| **Next major** | C6 | Ship with the release checklist check for legacy artifacts |

---

## Appendix — Mods reference

Mods became available to all users on 2026-10-01 (v2.1.287, according to third-party
posts). A mod runs inside Claude Code and draws on **render sites**: a side pane (it sits
beside the transcript only in terminals at least 144 columns wide), a band above the prompt,
the status line, a toast, the spinner, and transcript log lines. Mods react to turn hooks
and timers, can add slash commands, and can hook tool calls. Scaffold with the
`plugin-authoring` skill.

**Sources**

- [Claude Code docs — Mods](https://code.claude.com/docs/en/plugins/mods)
- [Claude Code docs — Mods interface / render sites](https://code.claude.com/docs/en/plugins/mods/interface)
- [Better Stack — Claude Code Mods guide](https://betterstack.com/community/guides/ai/claude-code-mods.md)
- [Level Up Coding — Claude Code just got mods](https://levelup.gitconnected.com/claude-code-just-got-mods-6491f4b45049)
