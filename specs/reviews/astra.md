# Review of the code-quality skill

**Recommendation.** Keep the numbered review and approval process. Correct the rollback and test instructions before relying on the skill to edit a working tree.

I reviewed `SKILL.md` and all nine references it lists. I checked the backup command with temporary files. The other findings come from tracing the written instructions.

## Findings

### 1. High. The backup command can lose an original file

Phase D says to preserve paths, but its command copies each file directly into the backup directory. I tested it with `api/index.ts` and `services/index.ts`. Even with both subdirectories present, the backup contained only `index.ts` with the second file’s contents. A failed fix could therefore overwrite the developer’s uncommitted work during restoration. [Backup step](../../dev-pipeline/skills/code-quality/SKILL.md#L120) · [Restore step](../../dev-pipeline/skills/code-quality/SKILL.md#L141)

Copy each file to its full repository-relative path under the backup directory. Verify every backup before the first edit. Test restoration with two modified files that share a name.

### 2. High. A fix can proceed after its characterisation test fails

Consider a scope with one tested function and one untested function. The existing tests pass. Phase D adds a test for the untested function. If that test fails, the rollback removes it. The existing tests pass again, so the skill continues. A later group can now change the function without the test that justified the edit. [Coverage step](../../dev-pipeline/skills/code-quality/SKILL.md#L126) · [Continuation rule](../../dev-pipeline/skills/code-quality/SKILL.md#L143)

Link each new test to its dependent findings. If the test fails against the original implementation, skip those findings and report the failed prerequisite.

### 3. High. Numbered approval has two meanings for changes to public behaviour

The skill promises to preserve current behaviour. Phase B assigns uncertain changes and public interface changes to the same approval category. Phase D accepts their numbers. The final constraints forbid behaviour changes but permit an approved change to an exported return shape or error type. A caller that catches the original error type can observe that change. [Skill contract](../../dev-pipeline/skills/code-quality/SKILL.md#L15) · [Classification](../../dev-pipeline/skills/code-quality/SKILL.md#L64) · [Approval exception](../../dev-pipeline/skills/code-quality/SKILL.md#L184)

Keep the behaviour-preserving contract. Make known public behaviour changes report-only. For uncertain changes, require evidence of equivalent behaviour before applying the approved fix.

### 4. Medium. The checks that can block edits differ from the checks that can accept them

Phase A treats a red baseline as a blocker. The Phase D gate names only tests. Each edit group also runs only tests, although the final report requests lint and type results. An edit that passes tests and introduces a type error can therefore reach the final report as fixed. [Baseline](../../dev-pipeline/skills/code-quality/SKILL.md#L29) · [Edit gate and checks](../../dev-pipeline/skills/code-quality/SKILL.md#L111) · [Final results](../../dev-pipeline/skills/code-quality/SKILL.md#L173)

Use one list of applicable checks for the baseline, edit gate, and final verification. Identify the responsible group before marking a finding fixed. Record unavailable checks explicitly.

### 5. Medium. Several performance examples need conditions for equivalent output

A nested join can emit every matching pair. With duplicate keys on both sides, the output itself can contain `n × m` pairs. A map that stores one value per key drops matches. A map that retains all matches still needs time to emit them. The reference gives `O(n + m)` without accounting for this case. [Complexity rule and join examples](../../dev-pipeline/skills/code-quality/references/performance.md#L7)

State the key and output assumptions. For an indexed join, give expected time as `O(n + m + k)`, where `k` counts emitted pairs. Check ordering and duplicates before classifying the change as safe.

The deep-clone example also needs a condition. A JSON round trip converts a valid JavaScript `Date` to a string. `structuredClone` preserves the `Date`. Moving a clone outside a loop can also cause iterations to share mutable state. [Clone example](../../dev-pipeline/skills/code-quality/references/performance.md#L26)

### 6. Medium. Layer rules can produce findings outside the review scope

The API checklist requires authentication for every new endpoint. A deliberately public endpoint would receive a finding even when it implements its contract. Adding authentication would change which requests succeed. The repository checklist also calls for a SQL security check, although the main skill assigns security review elsewhere. [API rule](../../dev-pipeline/skills/code-quality/references/layers/api-handlers.md#L11) · [Repository rule](../../dev-pipeline/skills/code-quality/references/layers/repositories.md#L9) · [Scope boundary](../../dev-pipeline/skills/code-quality/SKILL.md#L190)

Remove mandatory security-policy checks from this skill. Keep quality findings about existing checks, such as duplicated validation or inconsistent ownership of error mapping.

### 7. Medium. Default file discovery includes deleted paths

Both Git diff commands can list a deleted tracked file. The next instruction requires reading every listed file in full. A staged deletion therefore gives the reviewer a path it cannot open in the working tree. [Discovery and read steps](../../dev-pipeline/skills/code-quality/SKILL.md#L22)

Build the review list from existing files. Report deleted paths separately. If the only changes are deletions, report that there are no current files to analyse.

### 8. Medium. Two references can give opposite advice about the same dependency

The service rules require repository interfaces. The YAGNI rule recommends removing an interface with one concrete use in the change. Consider a service that accepts a repository and tests that supply an in-memory fake. Reviewing only the production change can hide the reason for that interface. [Service dependencies](../../dev-pipeline/skills/code-quality/references/layers/services.md#L6) · [YAGNI rule](../../dev-pipeline/skills/code-quality/references/principles.md#L36) · [Test doubles](../../dev-pipeline/skills/code-quality/references/tests.md#L7)

Check existing callers and test doubles before recommending removal. If the allowed scope prevents that check, record the uncertainty as an observation.

## What to retain

- **Numbered approval.** The developer can select individual findings. Low-confidence observations stay outside that selection. [Classification](../../dev-pipeline/skills/code-quality/SKILL.md#L69) · [Approval prompt](../../dev-pipeline/skills/code-quality/SKILL.md#L102)
- **The duplication test.** The principles reference asks whether two rules must change together. That question protects independently evolving code from an unnecessary shared helper. [DRY guidance](../../dev-pipeline/skills/code-quality/references/principles.md#L21)
- **Concrete pattern proposals.** The patterns reference asks for an observable signal and a short sketch. Apply the same evidence standard to numeric limits for function length, component length, and prop count. Treat those limits as prompts to inspect the code. Require a specific maintenance cost before reporting a finding. [Pattern criteria](../../dev-pipeline/skills/code-quality/references/patterns.md#L7) · [Function length](../../dev-pipeline/skills/code-quality/references/smells.md#L7) · [Component limits](../../dev-pipeline/skills/code-quality/references/layers/react-components.md#L6)
