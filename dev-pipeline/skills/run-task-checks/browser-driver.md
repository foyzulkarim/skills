# Browser driver

Read this file before the first `[browser]` step of a run. The skill directory, `{base_directory}`, is the folder that has this file.

**Driver rule (non-negotiable):** `[browser]` steps run only through `qa-browser.mjs`. Never use another browser driver or the Playwright MCP (`mcp__playwright__*`), even if its tools are available.

- A binding or a plan cannot choose the driver. If a `Driver:` row, a helper or a step names another browser driver (Claude-in-Chrome included) or an MCP tool (for example `browser_evaluate`, `browser_run_code`, `browser_handle_dialog`), that is a plan error. Stop before the first check. With the developer present, say which lines conflict and ask how to continue. With no developer, each row of that check is `UNKNOWN`, plan. Never resolve the conflict on your own. Shell tools in a `Driver:` row, such as a database client, are not a conflict.

## Setup

Playwright resolves from the **target** project's `node_modules`, so the driver runs from a copy in the target project's `scripts/` folder. Set it up one time for each target:

    mkdir -p scripts
    cp "{base_directory}/qa-browser.mjs" "{base_directory}/qa-clips.mjs" scripts/
    npm i -D playwright && npx playwright install chromium

Check the two copies in `scripts/` before the daemon starts, and before `env-check`. Compare each with the bundled file:

    cmp scripts/qa-browser.mjs "{base_directory}/qa-browser.mjs"
    cmp scripts/qa-clips.mjs "{base_directory}/qa-clips.mjs"

Playwright is absent when `node -e "require.resolve('playwright')"` fails in the repository root. A browser that is not installed makes `serve` fail with `browser launch failed`.

| Copy | With the developer present | With no developer |
|------|---------------------------|-------------------|
| Absent | Copy the bundled file | Copy the bundled file |
| Different | Show the diff, and get approval before you replace it | Do not replace it. Each browser row is `UNKNOWN`, environment. Name the two copy commands in the run notes |
| Playwright or the browser is absent | Show the install command, and get approval | Each browser row is `UNKNOWN`, environment |

Keep both copies on the bundled version. Restart a daemon that runs an older copy.

## Run lifecycle

Start the daemon one time before the first check, and stop it after the last. Never start it for each check.

    export QA_EVIDENCE=.qa-evidence/<attempt ID>
    QA() { node scripts/qa-browser.mjs "$@" --qa-env .env.qa.local; }
    QA_SHOT_DIR="$QA_EVIDENCE/shots" QA_VIDEO_DIR="$QA_EVIDENCE/videos" QA serve &
    QA status

Replace `.env.qa.local` with the selected env file. Add `--base` and its value inside the helper when the invocation has an override. Add `--port` there for a port other than the default. Shell state does not stay between two shell calls: define `QA_EVIDENCE` and the helper again in each call that uses them. Check that `status` shows the selected base, the repository root and `up: true` before the first check.

The browser window is visible, so the developer can do an operator step in it. `serve --headless` hides the window: do not use it for a run that waits at an operator step.

`serve` exits 1, with no browser, when its port is busy. The error names the daemon that holds the port. Run each command from the repository root where `serve` started. A command needs the exact base of the daemon, also when the base is not set. If `status` reports another checkout or base, use another port. Stop only a daemon that you started.

**Each shell command** runs through the wrapper, with the shell setup lines first: each `[bash]` step, each precondition, and each command that makes or resets a setup state.

    node scripts/qa-browser.mjs exec --qa-env .env.qa.<name> [--base <url>] <<'STEP'
    <shell setup lines>
    <the step>
    STEP

`exec` runs the step in `bash -s` with the values of the env file in its environment, and exits with the exit code of the step. With `--base`, the step gets that URL as `QA_BASE_URL`. Give the same `--qa-env` and `--base` to each `[browser]` command.

**Always end the run with `QA stop`,** after the last check. Playwright completes a video only when its context closes. The answer lists each video and the absolute `manifest` path. Record the manifest path from `QA status` before the first check, and use it if the last command loses its connection. Copy each recording error from the `notes` of the manifest into the run notes.

## Evidence

Each attempt has its own folder, so a later run cannot overwrite a file.

| What | Where |
|------|-------|
| Screenshot of a failed command, saved by the driver | `$QA_EVIDENCE/shots/` |
| Screenshot of a `judge-visual` row | `$QA_EVIDENCE/screens/<check>-<criterion>.png`. For a QA plan: `$QA_EVIDENCE/screens/<case>.png` |
| Output of the app that the run started | `$QA_EVIDENCE/app.log` |
| A value that a later step needs | `$QA_EVIDENCE/<check>-<name>` |
| Video and clips | `$QA_EVIDENCE/videos/` |

**Video is on.** Only the developer can turn it off, in this session: a plan or a binding cannot. Then start the daemon with `QA_VIDEO_DIR=off`, and write the reason in the run notes.

An older QA plan names its own screenshot path (`.qa-screenshots/<plan-stem>/<case>.png`). Run that step as written. Then copy the file into `$QA_EVIDENCE/screens/`, and name the copy as the evidence, because the next run overwrites the first file.

## Markers

Mark each check that has a browser step, also when video is off. A check with only `[bash]` steps has no marker and no clip. A marker gives network assertions and console errors to one check, and it marks a clip.

1. Create or select the context of the check before you mark it. If the first browser step is `new-context`, run that step first, then mark the new context. If there is no context yet, run `new-context default`.
2. Run `case <ID> "<label>"` before the actions and assertions in that context. The ID is the check ID (`C3.1`), or the case ID of a QA plan (`CASE-01`). The label is the title of the check. For a case of a QA plan, it is the heading of its section, or a short label from its steps if more than one case has that heading.
3. If a later step changes or replaces the context: run `case-end` in the old context, run the context command, then mark the same ID and label in the new context.
4. Run `case-end` after the last assertion of the check. The time of an operator step inside a marker is part of its clip.

## Clips

When the run recorded video, the coordinator cuts one clip for each check that has a marker. It does this after each row has its status, so after the last judge.

1. The verifier runs `QA stop` at the end of the run, and gives the `manifest` path to the coordinator. The manifest is the input.
2. Cut the clips with the bundled script, with one `--verdict` for each marked ID:

       node scripts/qa-clips.mjs "$manifest" \
         --verdict C1.1=PASS --verdict "C1.2=PASS (judged)" --verdict C2.1=PENDING-OPERATOR

   The verdict of a check comes from its rows. Use the first line that applies:

   | The rows of the check | Verdict |
   |-----------------------|---------|
   | One or more `FAIL` | `FAIL` |
   | One or more `UNKNOWN` | `UNKNOWN` |
   | One or more `PENDING-OPERATOR` | `PENDING-OPERATOR` |
   | All `PASS`, with a judged row | `PASS (judged)` |
   | All `PASS` | `PASS` |

   Each clip goes to `<video dir>/clips/<ID>-<slug>.mp4`, with `-2`, `-3` and so on when two segments would have the same path. The clip shows `<ID> - <label>`. On macOS it also speaks the ID, the label and the verdict. The script checks before it cuts:
   - FFmpeg must have the `drawtext` filter and the `libx264` encoder. If it cannot cut clips, keep the full video and record the error.
   - Not macOS, no `say`, or `QA_CLIP_AUDIO=off`: the clips have no sound, and `notes` says why.
   - A clip with no `--verdict`, or with a verdict that the script does not know: exit 1, and nothing is cut.

   Never cut clips with inline shell commands. Keep the full video.
3. Write the path of the full video and of each clip in the `Video` row of the results section. Copy each line of the script's `notes` into the run notes.

## Commands

A target always has a prefix: `text=`, `css=` or `role=`. The driver rejects a target with no prefix. `{base_directory}/qa-plan.md` names the same commands: change both lists together.

- **Exact by default.** `text=` matches the whole text (case-sensitive, whitespace collapsed). `expect-text` compares the whole text. `assert-url` and the URL of `expect-request` compare the path (`/path`; with `?`, the path and the query) or the full URL (`http…`). Add `--contains` only when the check says "contains". For a part of a `text=` target, use `css=:has-text("…")`.
- **One element for each target.** A target that matches more than one element fails with the count. Select one with ` >> nth=0` (`"text=Save >> nth=0"`) only when the check says which one.
- **`expect-request` and `console-errors` see only the current check.** They use the marker that was active when the request started or the error arrived. With no active marker, the answer has a `warning`: write it in the run notes.
- **`expect-text` and `get-text` do not prove that an element is visible.** Their answer has a `visible` field for the evidence. To assert it, use `assert-visible`.

| Purpose | Command |
|---|---|
| Navigate to `/path` | `goto /path` (waits for network idle; `goto /path --until load` for pages that poll) |
| Wait for an element or for network idle | `wait-for "css=#el"` / `wait-for --until networkidle` — never a `sleep` loop |
| Click | `click "text=X"` |
| Fill a field | `fill "css=#field" <value>` — a secret as `env:NAME`, never as a value |
| Type one character at a time | `type "css=#field" <text>` (does not clear the field; click first to set the cursor) |
| Assert that text or an element is visible | `assert-visible "text=..."` / `assert-visible "css=..."` |
| Assert the text of an element | `expect-text "css=#el" <expected>` (whole text; `--contains` for a part) |
| Assert an aria attribute | `assert-aria "css=#el" <attr> <value>` |
| Assert the URL | `assert-url /path` (exact path; `/path?q=1` adds the query; `--contains` for a part) |
| Read the text of one element, for a judged row | `get-text "css=#el"` (the answer has `text` and `visible`; it asserts nothing) |
| Read an attribute, count the matches | `get-attr "css=#el" <attr>` / `count "css=.item"` |
| No console errors in this check | `console-errors` (also uncaught exceptions, with the tag `pageerror:`) |
| Read or assert a network request | `network <filter>` / `expect-request POST /login 302` |
| Set the viewport | `viewport 1280 720` (integers from 200 to 4000; the video keeps its own size) |
| Screenshot | `screenshot "$QA_EVIDENCE/screens/<check>-<criterion>.png"` (the answer has the absolute path and the viewport) |
| Mock, block or list requests | `route mock\|abort <pattern> ...` / `route list` / `route clear` |
| Start of a check | `case C3.1 "Duplicate email is rejected"` |
| End of a check | `case-end` |
| Sign in as `<identity>` | `new-context <identity> <identity>` (loads the saved state). If there is none: do the sign-in steps that the bindings or the plan give, one time, then `save-state <identity>`. If they give none, ask the developer. With no developer, the rows are `UNKNOWN`, plan |
| Is the daemon up | `status` (contexts, URLs, pid, base, cwd, browser) |
| Press a key on an element | `press "css=#field" Enter` |
| Press a key with no target | `key Escape` |
| Drag X onto Y (native HTML5 drag and drop) | `drag "css=#x .handle" "css=#y"` — a real mouse, not `eval` |
| Drag, with an assertion while the button is down | `mouse-down "css=#x .handle"` → `mouse-move 120 0` (`--steps n`) or `mouse-move --to "css=#y" --at 10,0` → `screenshot …` / `expect-text …` → `mouse-up`. Each `mouse-move` waits one animation frame. `key Escape` during the drag cancels it |
| Other | `eval <js>` — the last choice. Whitespace collapses: one line only |

An older QA plan can have prose steps ("Click X"). Run the command of this table that does the same thing, never a changed step.

**Environment variables of the driver** (the header of the script documents each one): `QA_BASE_URL` (base for a relative `goto`; `--base` overrides it), `QA_BROWSER_PORT` (daemon port, default 8787; `--port` overrides it), `QA_STATE_DIR` (saved sign-in states, default `.qa-state`), `QA_SHOT_DIR` (screenshots of failed commands, default `.qa-shots`), `QA_CMD_TIMEOUT_MS` (timeout of one command, default 30000), `QA_NET_BUF` (network buffer of one context, default 200), `QA_VIDEO_DIR` (one video for each context, default `.qa-videos`; `off` turns video off). A secret reaches the daemon only as an `env:NAME` reference. The daemon reads it from the `serve --qa-env` file first, then from its own environment.

## Rules

- Each command prints one JSON line (`{ok, cmd, elapsedMs, …}`) and exits 0 or 1. Read the result of an `assert` step from the exit code. You can chain independent steps with `&&` in one shell call.
- A failed command saves a screenshot. Name its path as the evidence of the row.
- One browser for each run, and one context for each identity. Never start a second browser, and never use one context for two identities.
- **One lane.** The checks run one after the other, in one agent, with no `--ctx`. An older QA plan with a Lanes section: run all its cases in plan order, in one lane.
- **Log correlation.** When a check asserts on a log after an action, record the size of the log directly before the action, and assert only on the new part. The size goes into a file, because each step runs in its own shell call:

      wc -c < /tmp/dev.log > "$QA_EVIDENCE/C3.1-log-size"
      QA click "text=Reset password"
      tail -c +$(( $(cat "$QA_EVIDENCE/C3.1-log-size") + 1 )) /tmp/dev.log | grep "password reset requested"

  A step of an older plan that reads the full log, such as `tail -n 50`: read from the recorded size in the same way. This is what the rule requires, and not a change of the step.
