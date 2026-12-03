# Review: `code-quality` skill

**Scope:** `dev-pipeline/skills/code-quality/` only — `SKILL.md` (192 lines) and its 9 reference files. Nothing else in the repo was consulted.
**Date:** 2026-12-03

## Overall

Strong, unusually disciplined skill. It correctly identifies the two failure modes of LLM refactor passes — inventing findings to look useful, and pattern-pushing — and builds explicit antidotes: line-pointable findings only, confidence tiering, "an empty run is a valid run", numeric suggest-only-when thresholds, and a principles-conflict rule that prefers fewer moving parts. The report-first / approve-by-number / copy-restore flow respects the repo working agreement and protects uncommitted work better than a git-based undo would.

The issues below are structural and calibration gaps, not design failures. The most important one: Phase D — the safety-critical phase — is the least clearly written part of the skill.

## What works (keep)

- Behaviour-as-spec contract plus a frozen public surface (`SKILL.md:15-16, 34-35`).
- Baseline gate and per-group copy-restore with an explicit ban on git undo (`SKILL.md:111-152`). The `cp -p` copy preserves the developer's uncommitted work; `git checkout` would destroy it.
- Characterisation tests pin suspicious behaviour instead of fixing it (`SKILL.md:126-129`) — the right call for a refactor pass.
- Anti-fabrication: empty sections write "none"; low-confidence items go to Observations, not the numbered list (`SKILL.md:69-70, 102-103`).
- `patterns.md:9-25`: every opportunity has a numeric gate; "a pattern with one concrete use is YAGNI" is enforced consistently in three places.
- `performance.md`: flag only when a lower bound is achievable **and** input can be large; premature optimisation is itself a finding (`performance.md:36-40`).
- `principles.md:73-77`: a principle that adds more concepts than it removes is not a finding.
- `tests.md`: don't mock what you own, failure-path coverage, one behaviour per test.
- Clear boundary with `/review`; opt-in only; never commits.

## Issues, ranked

### 1. Phase D's group structure is ambiguous — and renders worse than it reads (`SKILL.md:117-139`)

"Each numbered item below is one group" is followed by **two** numbered lists: 1–3 (Copy first / Apply / Run tests) and 1–8 (Coverage first … Performance).

- In raw markdown, the referent of "each numbered item" is unclear: is the per-group protocol itself three groups?
- In CommonMark renderers, the blank line between the lists does not start a new list — the second continues the first, rendering as items 4–11. The rendered skill then claims 11 groups, including "Copy first" and "Run the tests".

This is the phase that edits files and performs restores; its structure should be the least ambiguous text in the skill.

**Fix:** make the per-group protocol an unnumbered sub-protocol ("For each group: copy → apply → test") and keep exactly one numbered list — the 8 categories. Also reconsider "Coverage first" as a group: it applies no approved finding, it is a precondition. Folding it into the protocol ("before fixing an untested function, pin it") removes a group that has no finding numbers.

### 2. Phase A and Phase D disagree on what a red baseline blocks (`SKILL.md:32-33` vs `114`)

Phase A: "A red baseline or `tests none` … blocks Phase D." Phase D gate: "The baseline tests exist and are green (`none` or red → stop)." If lint or types are red but tests are green, Phase A says blocked and the gate says proceed. Pick one: either the gate checks all three baseline results, or Phase A says "a red **test** baseline". As written, an agent can legitimately do either.

### 3. Phase E reports after-lint/types that no phase runs (`SKILL.md:124, 173-175`)

Phase D step 3 says "Run the tests" — only tests. Phase E's Tool output section requires before/after lint, types, **and** tests. A rename or simplification can introduce a type error the suite doesn't catch; the skill would report an "after" value it never measured.

**Fix:** Phase D runs the same checks the baseline ran (lint, types, tests) after each group, and the revert trigger is any of them going red — not just tests.

### 4. The `tests none` gate blocks the skill's own remedy for missing coverage (`SKILL.md:30-33, 114, 126-129`)

`tests none` is recorded when no runner exists **or no test covers the files in scope**; it blocks Phase D entirely. But group 1's characterisation tests exist precisely to create coverage before fixing. The remedy is reachable only in the middle case: suite exists, covers some scope files, specific touched functions untested. For a fully untested module — where characterisation tests have the most value — the skill refuses to act.

Defensible conservatism, but a real cost the skill never states. Either:

- (a) say explicitly "this skill does not bootstrap tests for untested code; that is a separate task", or
- (b) allow an approved characterisation-only path: write pins, go green, then re-enter the gate.

(b) changes the safety posture; it is a decision, not a bug fix.

### 5. "Style the configured linter accepts" has no boundary (`SKILL.md:189` vs `smells.md:7-11`, `react-components.md:6-7`)

The Must-NOT rule forbids flagging style the linter accepts. The references then give numeric, style-ish thresholds: ~30-line functions, >4 parameters, nesting >2, components <150 lines, props ≤7. If ESLint has no `max-lines` rule, is a 45-line function a finding? Silence is not acceptance, but an agent can read it that way and suppress every structural smell — or ignore the rule and flag formatter nits.

**Fix:** one sentence defining the boundary, e.g. "Linter-accepted means a configured rule passes. Structural smells are findings even when no linter rule covers them; formatter-level style (whitespace, quotes, import order) is never a finding."

## Minor notes

- **Concurrent edits during Phase D.** The restore copies files back wholesale; if the developer edits a file mid-group, the restore clobbers that edit. When announcing the copy folder, add: "do not edit these files until the run finishes." (`SKILL.md:120-122`)
- **Clean-tree scope gap.** Phase A asks which files to check only when there is no git and no paths. A clean git tree with no args yields zero scope files silently. Ask in that case too. (`SKILL.md:22-25`)
- **Verdict criteria undefined.** `CLEAN | NEEDS DECISION` (`SKILL.md:177`) — no rule says when each applies, or what the verdict is when Phase D was blocked. One line each.
- **No `argument-hint` in frontmatter.** Phase A accepts path args, but the frontmatter doesn't surface them to the UI.
- **JS/TS/React centre of gravity.** All examples, three of four layer files, and the dispatch paths (`src/api/**`, `*.tsx`) are JS-ecosystem. Fine for the intended audience; the skill is not language-neutral in practice.
- **Shotgun surgery is unobservable.** `smells.md:15` defines it by edit history ("forced edits in many files"), but the skill never reads history. Drop it, or name `git log` as the signal source.
- **House rules presented as universal.** `api-handlers.md:11-12` ("every new endpoint gets an auth check", "do not add an endpoint if an existing one can take an optional parameter") are project opinions; public endpoints and resource clarity argue against them in general. The CLAUDE.md override (`SKILL.md:27-28`) mitigates this, but the references could mark which rules are defaults vs house style.
- **Running tests is not strictly read-only.** Phases A–C are declared read-only, but suites can write artifacts (coverage, snapshots, seeded state). Prefer scope-narrowed, side-effect-free invocations where the runner supports it.

## Convention compliance (per AGENTS.md)

- Frontmatter: `name`, one-line `description`, `model`, `color` ✓
- `{base_directory}/references/...` paths throughout ✓
- Explicit phases, "You Must NOT" section, gate before edits ✓
- No bundled scripts needed; no plugin/marketplace registration needed ✓
- Report-first flow matches the repo working agreement (no edits without explicit approval) ✓
- English, imperative voice directed at the agent ✓

## Bottom line

The design is right. The execution has one structural defect (Phase D numbering), two internal inconsistencies (red-baseline scope, unmeasured after-values), and two calibration decisions left implicit (zero-coverage refusal, style/smell boundary). Fixing those five makes the skill trustworthy end to end; none require rethinking the approach.
