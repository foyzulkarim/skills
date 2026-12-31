# Mode: ui — Implement, Then Verify by Eye with Evidence

For visual and UX work — layout, styling, interaction feel — where the judge is a human eyeball, not an assertion. The task's Verification Checklist is the contract: each item names something observable and the expected observation.

## The Loop

1. **Read the Verification Checklist** and any design references in the task spec. If a checklist item isn't observable ("looks clean"), tighten it with the developer before implementing. **Unattended:** do not edit the item; decide what to observe, and record it in `## Decisions`.
2. **Implement** against the task's pattern references and the project's component conventions.
3. **Self-verify and gather evidence.** Run the app or component workbench (Storybook or similar if the project has one). Walk every checklist item and capture evidence — screenshots at the states and viewport sizes the checklist names; capture with `scripts/qa-browser.mjs` when the project has it (the `/run-task-checks` setup step copies it there) — never the Playwright MCP — otherwise describe exactly what to check and where. Save each screenshot to `specs/tasks/evidence/<N>-<slug>/T<n>-<k>.png` (`<N>-<slug>` = the TASKS file stem, or the ARCH file stem on the legacy path; `T<n>` = the task number, `<k>` = the checklist item number).
4. **Cover the testable seams.** Assert what automation *can* judge: the component renders without errors, conditional states appear (loading/empty/error), handlers fire, accessibility basics (roles, labels, focus order) — using the project's existing component-test setup. Do not attempt to assert visual aesthetics.
5. **Present the checklist with evidence** — item by item: expected vs. observed, with the screenshot or reproduction steps. **Unattended:** no `awaiting confirmation` and no developer confirmation; gather the evidence and write the `### Evidence` block, and `/run-task-checks` judges the task. **Collaborative:** the developer confirms each session of checklist items. **Autonomous:** the checklist WITH evidence is the end-of-task summary, and the task gets Status `awaiting confirmation`, not `done`. The developer confirms it in the "Confirm `ui` tasks" step at the end of the run (see `SKILL.md`) — a ui task is never silently self-approved. In each setting, record the same evidence in the task's `### Evidence` block in the TASKS file before the commit — see "Completing" step 4 in `task-procedure.md`.

## Mode-Specific Rules

- The checklist is verified against a **running** app or workbench — never from reading the code.
- If substantial logic appears mid-task (calculations, branching state), that logic deserved its own `tdd`/`test-after` task — extract or flag it; don't bury logic in a ui task without tests.
- Respect the design system/tokens the project already uses; a checklist pass that violates project conventions is not a pass.
- Note the browsers/viewports actually verified; don't claim coverage you didn't observe.
