#!/usr/bin/env node
/**
 * qa-browser — persistent, headed Playwright session driven one command at a time.
 *
 * THREAT MODEL: the daemon binds 127.0.0.1 only and rejects browser-borne
 * requests (any Origin/Referer header, non-loopback Host, or non-JSON
 * content-type is refused) — never expose it beyond loopback. Any local
 * process can still drive the browser; that is fine on a dev box, surprising
 * in a container/CI with untrusted workloads.
 *
 * Guarantees:
 *  - Browser is VISIBLE (headed by default; --headless to opt out).
 *  - Browser stays OPEN across steps/cases (daemon holds the session).
 *  - ONE browser instance per run; identities are contexts, not new browsers.
 *
 * Usage:
 *   node qa-browser.mjs serve [--headless] [--port 8787] [--base http://localhost:3000] [--qa-env <file>]
 *   node qa-browser.mjs <command> [args...] [--qa-env <file>] [--base <url>] [--ctx <lane>] [--port 8787]
 *   node qa-browser.mjs env-check --qa-env <file> NAME...     local, no daemon: which NAMEs the file lacks
 *   node qa-browser.mjs exec --qa-env <file> [--base <url>]   local, no daemon: run a stdin script (bash -s)
 *                                                                with the file's values in its env
 *
 * Startup: the daemon listens FIRST, then starts the browser, then prints exactly ONE JSON
 *   line to stdout {"ok":true,"serving":<port>,...} (the ready banner — consumers parsing
 *   stdout must skip it). Until then it answers "daemon is starting" (status: up:false).
 *   A busy port exits 1 with no browser started; stderr names the old daemon (pid, base, cwd).
 * Run identity: the daemon serves ONE run = its real cwd (+ its --base). A command from another
 *   cwd, or without the daemon's exact base, is refused before it runs (status and stop always work).
 *   Every answer carries run:{cwd,base}; the client rejects an answer from a daemon with no
 *   `run` (older version) or another run.
 *
 * Target syntax (REQUIRED everywhere a target is taken — no guessing):
 *   text=Save        visible text        css=.error        CSS selector
 *   role=button      ARIA role           (unprefixed targets are rejected with usage)
 *   - `text=` is an EXACT match: whole string, case-sensitive, whitespace-normalised.
 *     "text=Saved" does NOT match "Unsaved changes". For a substring match use a CSS
 *     text filter: css=button:has-text("Sav") (substring, case-insensitive).
 *   - A target must match exactly ONE element. When it matches more, the command fails
 *     with ok:false, "count", and a "remedy". Pick one by appending Playwright selector
 *     chaining:  css=a >> nth=0   text=Save >> nth=1   (any raw selector may follow `>>`).
 *     A target that matches nothing yet keeps waiting (up to 10s) as before. Only `count`
 *     accepts a many-match target (it counts them).
 *
 * Lanes / parallelism:
 *   Contexts are created ONLY by `new-context <name>` — never implicitly. A lane's
 *   first command is always `new-context <lane>`. After that, `--ctx <lane>` routes
 *   a command to that EXISTING context without touching the serial "active" pointer;
 *   an unknown --ctx name fails loudly. Each context has ITS OWN cookies/storage AND
 *   its own console-error and network buffers. Serial runs can ignore --ctx entirely
 *   (commands auto-create and reuse the "default" context, as before).
 *
 * Commands:
 *   goto <url> [--until load|domcontentloaded|networkidle]   navigate (default: networkidle)
 *   wait-for <target>                 wait until target is visible
 *   wait-for --until <load-state>     wait for a load state (e.g. networkidle)
 *   click <target>
 *   fill <target> <value>             clears first; value may be env:NAME → daemon
 *                                     substitutes the secret, never echoed
 *   type <target> <text>              per-character typing (no clear-first); types at
 *                                     the focused cursor — click first to position it
 *   press <target> <key>
 *   assert-visible <target>
 *   assert-aria <target> <attr> <value>
 *   assert-url <path|url> [--contains]
 *                                     EXACT by default (rule picked by the argument):
 *                                       /dashboard            pathname equals it (query ignored)
 *                                       /login?next=/dashboard pathname+query equal it
 *                                       http(s)://host/path    full URL equals it
 *                                     --contains: old behaviour, the full URL contains the text
 *   expect-text <target> <expected> [--contains]
 *                                     textContent equals expected after trim + whitespace
 *                                     collapse on both sides; --contains = substring of it.
 *                                     On failure: expected, actual, mode
 *                                     A text match does not prove that the element is visible
 *                                     (see "visible" in the answer); use assert-visible for that.
 *   get-attr <target> <attr>          read an attribute value
 *   get-text <target>                 read one element's normalised text and report "visible" (judged-check evidence)
 *   count <target>                    number of matches (disambiguation)
 *   expect-request <method> <urlPattern> [status] [--contains]
 *                                     assert a request was captured IN THE CURRENT CASE: only
 *                                     responses recorded at/after the last `case` marker of
 *                                     that context count. With no `case` marker yet, the whole
 *                                     buffer is searched and the answer carries a "warning".
 *                                     urlPattern uses the assert-url rule (exact; --contains
 *                                     = substring of the full URL)
 *   console-errors                    console errors + pageerror: exceptions of the current case
 *                                     not yet returned. Scoped like expect-request: with no
 *                                     active case, only errors from outside a case; with no `case`
 *                                     marker yet, the whole buffer. Both carry a "warning".
 *   network [filter]                  recent requests (method, url, status), with count
 *   route abort <urlPattern>          block matching requests
 *   route mock <urlPattern> <status> <body...>   fulfill with mock JSON response
 *   route list                        show active mocks/aborts on this context
 *   route clear                       remove all routes
 *   viewport <width> <height>         resize the page; integers from 200 to 4000. The recorded
 *                                     video keeps its own size
 *   screenshot <path>                 relative paths resolve against the CALLER's cwd;
 *                                     the returned path is always absolute; the answer carries
 *                                     the "viewport" size
 *   key <key>                         press a keyboard key on the page (no target; e.g.
 *                                     `key Escape` to cancel a native drag in progress)
 *   mouse-down <target> [--at dx,dy]  move the real mouse to the target's centre (+ optional
 *                                     pixel offset) and press the left button. Starts a native
 *                                     HTML5 drag once the mouse moves (dragstart fires on the
 *                                     first mouse-move). The pointer position is kept per context.
 *   mouse-move <dx> <dy> [--steps n]  move the mouse by a pixel delta from its current position
 *   mouse-move --to <target> [--at dx,dy] [--steps n]   move to a target's centre (+ offset)
 *                                     Both forms move in n intermediate steps (default 5) and
 *                                     then wait one animation frame, so rAF-scheduled drag
 *                                     handlers (dragover → onDrag) have run before the next
 *                                     assert or screenshot.
 *   mouse-up                          release the left button (drop, if a drag is active)
 *   drag <from> <to> [--steps n]      one-shot: mouse-down <from>, mouse-move --to <to>, mouse-up.
 *                                     Use the three-step form when a case must assert or
 *                                     screenshot while the button is still held.
 *   eval <js>                         LAST RESORT — prefer the commands above. Args are
 *                                     joined with single spaces: internal whitespace and
 *                                     newlines collapse, so pass simple one-liners only.
 *   case <id> [label...]              mark the start of a test case on this context's timeline.
 *                                     A case segment ends at `case-end`, the next `case`,
 *                                     or context close; it also
 *                                     scopes `expect-request`. With
 *                                     video on (the default), `stop` / `new-context` return
 *                                     clips: [{id,label,startSec,endSec,durationSec}] — offsets
 *                                     into that context's video, for cutting per-case clips
 *   case-end                         end the current case segment before changing contexts
 *   new-context <name> [state]       fresh identity; optional saved auth state to load;
 *                                     REPLACES (and closes) any same-name context
 *   use-context <name>
 *   save-state <name>                 persist cookies+localStorage → .qa-state/<name>.json
 *   status                            daemon liveness: contexts, urls, pid, port, browser
 *   stop                              final command — daemon rejects later commands
 *
 * Environment variables:
 *   QA_BASE_URL        default base for relative goto (same as --base)
 *   QA_BROWSER_PORT    daemon port (default 8787; --port overrides on both sides)
 *   QA_STATE_DIR       saved auth states (default .qa-state)
 *   QA_SHOT_DIR        failure auto-screenshots (default .qa-shots; relative → caller cwd)
 *   QA_CMD_TIMEOUT_MS  per-command timeout guard (default 30000)
 *   QA_NET_BUF         per-context network ring buffer size (default 200)
 *   QA_VIDEO_DIR       record one video per context into <dir>/<run-timestamp>/<context-name>/
 *                      (run-timestamp = daemon start, local time, YYYY-MM-DD_HH-MM-SS; a later
 *                      run never overwrites an earlier one). Video is ON by default (default
 *                      dir .qa-videos; relative → caller cwd); QA_VIDEO_DIR=off turns it
 *                      off. A video is written only when its
 *                      context closes: `stop` and `new-context` (replacing a same-name context)
 *                      return the finished file paths, per-case clip offsets, and manifest path.
 *   env:NAME          in fill/type values: resolved daemon-side, never echoed back
 *
 * Env file (--qa-env <file>; KEY=VALUE lines — `#` comments, blank lines, optional `export `,
 *   one pair of quotes removed, no $-expansion): values never reach a command line or an answer.
 *   Not named --env-file: Node v22 scans the whole argv for --env-file and exits 9 on a missing file.
 *   serve    env:NAME reads the file first, then the daemon's process.env; QA_BASE_URL in the
 *            file is the default base (--base > file > process.env.QA_BASE_URL). A bad file
 *            exits 2 before the port is bound.
 *   env-check prints {"ok","cmd":"env-check","file","missing":[names]}; exit 0 when none are
 *            missing, else 1. Looks in the file only. Never prints a value.
 *   exec     reads the whole step script from stdin, runs `bash -s` with process.env + the file
 *            values (+ QA_BASE_URL when --base is given), exits with the script's exit code.
 *            A bad file: one JSON error line (no values), exit 2.
 *
 * Response envelope: every command prints ONE JSON line and exits 0/1:
 *   {"ok":bool, "cmd":<name>, "elapsedMs":<n>, "run":{cwd,base}, ...payload}
 * Listing commands include "count". Any failed command (except timeouts — the page is
 * stuck then) auto-captures a screenshot and includes its absolute path.
 */
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { spawn } from "node:child_process";
import { parseArgs } from "node:util";
import { fileURLToPath } from "node:url";

/* ------------------------- pure helpers (exported) -------------------------- */
// These are the real matching rules the daemon commands call. They have no
// Playwright and no I/O, so tests import them straight from this file.

// Trim + collapse every whitespace run to one space.
export function normalizeText(s) {
  return String(s ?? "").replace(/\s+/g, " ").trim();
}

// expect-text rule: exact after normalisation; { contains: true } = substring.
export function textMatches(actual, expected, { contains = false } = {}) {
  const a = normalizeText(actual);
  const e = normalizeText(expected);
  return contains ? a.includes(e) : a === e;
}

// assert-url / expect-request URL rule. The expected argument picks the mode:
//   "/path"            → pathname equals it
//   "/path?x=1"        → pathname+search equals it
//   "http(s)://..."    → whole URL equals it (both sides parsed, so "http://h" == "http://h/")
//   anything else      → mode "invalid", ok:false (use --contains for a substring)
// { contains: true } → the whole URL string contains the expected text.
// Returns { ok, mode, actual } — `actual` is the part of the URL that was compared.
export function compareUrl(actualUrl, expected, { contains = false } = {}) {
  const exp = String(expected ?? "");
  if (contains) return { ok: String(actualUrl).includes(exp), mode: "contains", actual: String(actualUrl) };
  const isPath = exp.startsWith("/");
  const isAbsolute = /^https?:\/\//.test(exp);
  if (!isPath && !isAbsolute) return { ok: false, mode: "invalid", actual: String(actualUrl) };
  let u;
  try { u = new URL(actualUrl); } catch { return { ok: false, mode: isPath ? "path" : "absolute", actual: String(actualUrl) }; }
  if (isAbsolute) {
    let e;
    try { e = new URL(exp).href; } catch { return { ok: false, mode: "absolute", actual: u.href }; }
    return { ok: u.href === e, mode: "absolute", actual: u.href };
  }
  if (exp.includes("?")) {
    const actual = u.pathname + u.search;
    return { ok: actual === exp, mode: "path+query", actual };
  }
  return { ok: u.pathname === exp, mode: "path", actual: u.pathname };
}

export function urlMatches(actualUrl, expected, opts) {
  return compareUrl(actualUrl, expected, opts).ok;
}

// expect-request: first buffered response that matches method, URL rule and status.
// Case-scoped matches use the case active when the request started.
export function matchRequest(requests, { method, pattern, status, contains = false, since = 0, caseId } = {}) {
  const m = String(method || "").toUpperCase();
  return requests.find(
    (r) =>
      (caseId === undefined ? r.at >= since : r.caseId === caseId) &&
      r.method === m &&
      urlMatches(r.url, pattern || "", { contains }) &&
      (!status || r.status === Number(status))
  );
}

// console-errors: the errors in one scope, and those that stay buffered.
// caseId undefined selects all; null selects errors that arrived outside a case.
export function selectConsoleErrors(errors, caseId) {
  const selected = [];
  const rest = [];
  for (const e of errors) (caseId === undefined || e.caseId === caseId ? selected : rest).push(e);
  return { selected, rest };
}

// A target is `<text=|css=|role=...>` plus an optional raw Playwright chain after
// the first " >> " (e.g. "text=Save >> nth=0"). chain is null when there is none.
export function splitTarget(target) {
  const i = String(target).indexOf(" >> ");
  if (i === -1) return { base: target, chain: null };
  return { base: target.slice(0, i), chain: target.slice(i + 4).trim() };
}

// A base URL in one comparable form (`new URL(x).href`); null when empty.
// An unparsable value is kept as typed, so it never equals a real base.
export function normalizeBase(b) {
  if (!b) return null;
  try { return new URL(b).href; } catch { return String(b); }
}

// An env file → { KEY: value }. Lines: KEY=VALUE, optional `export `, `#` comments, blank lines.
// The value is trimmed; one pair of matching quotes is removed; nothing is expanded or unescaped
// (the file is data, not shell). A bad line throws with its number only — never its content,
// because a malformed line can still hold a secret.
export function parseEnvFile(text) {
  const out = Object.create(null);
  String(text ?? "").split(/\r?\n/).forEach((raw, i) => {
    const line = raw.trim();
    if (line === "" || line.startsWith("#")) return;
    const eq = line.indexOf("=");
    const key = (eq === -1 ? "" : line.slice(0, eq).replace(/^export\s+/, "")).trim();
    if (eq === -1 || !/^[A-Za-z_][A-Za-z0-9_]*$/.test(key)) throw new Error(`line ${i + 1}: expected KEY=VALUE`);
    let value = line.slice(eq + 1).trim();
    if (value.length >= 2 && (value[0] === '"' || value[0] === "'") && value.at(-1) === value[0]) value = value.slice(1, -1);
    out[key] = value;
  });
  return out;
}

// Run identity: does the client belong to the run the daemon serves?
//   daemon = { cwd, base }  (the daemon's real cwd and normalised base)
//   client = { cwd, base }  (the client's real cwd; base from QA_BASE_URL or null)
// `status` and `stop` are always allowed, so a stale daemon can always be found and stopped.
// The cwd must be EQUAL (real paths) — never "inside": a worktree .worktrees/<N> is inside
// the primary checkout but is another run. The base must also match, including an unset base.
// `port` is optional and only makes the remedy text exact.
export function checkRunIdentity(daemon, client, cmdName, port) {
  if (cmdName === "status" || cmdName === "stop") return { ok: true };
  const d = daemon || {};
  const c = client || {};
  const cwdSame = typeof c.cwd === "string" && c.cwd !== "" && c.cwd === d.cwd;
  const baseSame = normalizeBase(c.base) === normalizeBase(d.base);
  if (cwdSame && baseSame) return { ok: true };
  const side = (x) => `cwd ${JSON.stringify(x.cwd ?? null)}, base ${JSON.stringify(normalizeBase(x.base))}`;
  const remedy = `pass the run's --qa-env or --base to the client; if this is another run, stop its daemon${port ? ` with --port ${port}` : ""} or use a different --port`;
  return {
    ok: false,
    error: `run mismatch: the daemon serves ${side(d)}, but this command comes from ${side(c)} — ${remedy}`,
  };
}

const MAX_BODY = 1_000_000;
const PROTOCOL = 1;
const CASE_ID = /^[A-Za-z0-9][A-Za-z0-9._-]*$/;
const DRAIN_TIMEOUT_MS = 5_000;

// A target matched more than one element: a command must not act on a guess.
class AmbiguousTargetError extends Error {
  constructor(target, count) {
    const remedy = `append " >> nth=0" to the target (Playwright selector chaining, e.g. css=a >> nth=0; use nth=1 for the second match) or use a more specific target`;
    super(`target "${target}" matches ${count} elements, expected exactly 1 — ${remedy}`);
    this.target = target;
    this.count = count;
    this.remedy = remedy;
  }
}

function requireNumber(envName, fallback) {
  const raw = process.env[envName];
  const value = Number(raw === undefined ? fallback : raw);
  if (!Number.isFinite(value) || value < 0 || Math.floor(value) !== value) {
    console.error(JSON.stringify({
      ok: false,
      error: `${envName} must be a non-negative integer (got ${raw === undefined ? "<unset>" : `"${raw}"`})`,
    }));
    process.exit(2);
  }
  return value;
}

// `<flag> <value>` anywhere in `a`: removes both and returns the value
// (undefined when the flag is the last arg); null when the flag is absent.
function takeFlag(a, flag) {
  const i = a.indexOf(flag);
  if (i === -1) return null;
  const value = a[i + 1];
  a.splice(i, 2);
  return value;
}

// Boolean `<flag>` anywhere in `a`: removes it (every occurrence), returns whether it was there.
// Not takeFlag: that one also removes the NEXT arg, which would eat the expected text.
function takeSwitch(a, flag) {
  let found = false;
  for (let i = a.indexOf(flag); i !== -1; i = a.indexOf(flag)) {
    a.splice(i, 1);
    found = true;
  }
  return found;
}

/* ---------------------------------- client --------------------------------- */
// The real path of the caller's cwd (the run identity); the plain cwd when it cannot be resolved.
function realCwd() {
  try { return fs.realpathSync(process.cwd()); } catch { return process.cwd(); }
}

// One `status` command to the daemon on `port`. Resolves with the parsed answer,
// or null when nothing answers in time / the answer is not JSON.
function fetchStatus(port, timeoutMs = 2000) {
  return new Promise((resolve) => {
    let settled = false;
    const done = (v) => { if (!settled) { settled = true; resolve(v); } };
    const req = http.request(
      { host: "127.0.0.1", port, path: "/cmd", method: "POST", headers: { "content-type": "application/json" } },
      (res) => {
        let data = "";
        res.on("data", (c) => (data += c));
        res.on("end", () => { try { done(JSON.parse(data)); } catch { done(null); } });
        res.on("error", () => done(null));
      }
    );
    req.setTimeout(timeoutMs, () => { done(null); req.destroy(); });
    req.on("error", () => done(null));
    req.end(JSON.stringify({ cmd: "status", args: [], ctx: null, cwd: realCwd(), base: null }));
  });
}

// Read + parse an env file. Throws an Error naming the path (read) or the line number (parse) —
// never a value.
function readEnvFile(file) {
  let text;
  try { text = fs.readFileSync(file, "utf8"); } catch (e) { throw new Error(`cannot read env file ${file}: ${e.code || "error"}`); }
  try { return parseEnvFile(text); } catch (e) { throw new Error(`env file ${file}: ${e.message}`); }
}

function loadEnvFileOrExit(file) {
  try { return readEnvFile(file); } catch (e) {
    console.error(JSON.stringify({ ok: false, error: e.message }));
    process.exit(2);
  }
}

// env-check --qa-env <file> NAME... — local, no daemon. Reports names the FILE lacks (process.env
// is not consulted: the check is about the file). Never prints a value.
function runEnvCheck(args) {
  const file = takeFlag(args, "--qa-env");
  if (!file) {
    console.log(JSON.stringify({ ok: false, cmd: "env-check", file: file ?? null, error: "--qa-env <file> is required" }));
    process.exit(1);
  }
  let values;
  try { values = readEnvFile(file); } catch (e) {
    console.log(JSON.stringify({ ok: false, cmd: "env-check", file, error: e.message }));
    process.exit(1);
  }
  const missing = args.filter((n) => !Object.hasOwn(values, n));
  console.log(JSON.stringify({ ok: missing.length === 0, cmd: "env-check", file, missing }));
  process.exit(missing.length === 0 ? 0 : 1);
}

// exec --qa-env <file> [--base <url>] — local, no daemon. The step script comes on stdin (so it
// never sits on a command line); it runs in `bash -s` with the file's values in its env.
function runExec(args) {
  const file = takeFlag(args, "--qa-env");
  const base = takeFlag(args, "--base");
  let fileValues;
  try {
    if (!file) throw new Error("--qa-env <file> is required");
    fileValues = readEnvFile(file);
  } catch (e) {
    console.log(JSON.stringify({ ok: false, cmd: "exec", file: file ?? null, error: e.message }));
    process.exit(2);
  }
  const env = { ...process.env, ...fileValues };
  if (base) env.QA_BASE_URL = base;
  const chunks = [];
  process.stdin.on("data", (c) => chunks.push(c));
  process.stdin.on("end", () => {
    const child = spawn("bash", ["-s"], { env, stdio: ["pipe", "inherit", "inherit"] });
    child.on("error", (e) => {
      console.log(JSON.stringify({ ok: false, cmd: "exec", error: `cannot start bash: ${e.code || "error"}` }));
      process.exit(1);
    });
    child.on("exit", (code) => process.exit(code ?? 1)); // killed by a signal → code null → 1
    child.stdin.on("error", () => { /* the script exited before reading all of stdin */ });
    child.stdin.end(Buffer.concat(chunks));
  });
}

async function runClient(cmd, args, PORT) {
  // --ctx <name> anywhere in args routes the command to that context (lane)
  const ctx = takeFlag(args, "--ctx");
  // --port <n> anywhere in args overrides QA_BROWSER_PORT / 8787
  const portFlag = takeFlag(args, "--port");
  const port = portFlag === null ? PORT : Number(portFlag);
  const base = takeFlag(args, "--base");
  const file = takeFlag(args, "--qa-env");
  if (base === undefined || file === undefined || ctx === undefined || !Number.isInteger(port) || port < 1 || port > 65535) {
    console.log(JSON.stringify({ ok: false, error: "pass a value for each client option and a valid --port" }));
    process.exit(2);
  }
  const fileValues = file === null ? {} : loadEnvFileOrExit(file);
  const me = { cwd: realCwd(), base: base ?? fileValues.QA_BASE_URL ?? process.env.QA_BASE_URL ?? null };
  if (cmd !== "status" && cmd !== "stop") {
    // Check before sending a command to a daemon that may predate the server-side guard.
    const status = await fetchStatus(port);
    const check = checkRunIdentity(status, me, cmd, port);
    if (status?.protocol !== PROTOCOL || !status.up || !check.ok) {
      const error = !status
        ? `no qa-browser daemon answered on port ${port}`
        : status.protocol !== PROTOCOL ? "daemon protocol differs — restart it with the matching qa-browser.mjs"
          : !check.ok ? check.error : "daemon is not ready";
      console.log(JSON.stringify({ ok: false, error }));
      process.exit(1);
    }
  }
  const body = JSON.stringify({ cmd, args, ctx, cwd: me.cwd, base: me.base });
  const req = http.request(
    { host: "127.0.0.1", port, path: "/cmd", method: "POST", headers: { "content-type": "application/json" } },
    (res) => {
      let data = "";
      // A daemon death mid-command must never look like success: without these
      // handlers a cut connection prints nothing and exits 0.
      const lostDaemon = () => {
        console.log(JSON.stringify({ ok: false, error: "daemon closed connection mid-command" }));
        process.exit(1);
      };
      res.on("error", lostDaemon);
      res.on("close", () => { if (!res.complete) lostDaemon(); });
      res.on("data", (chunk) => (data += chunk));
      res.on("end", () => {
        let answer;
        try { answer = JSON.parse(data); } catch { console.log(data); process.exit(1); }
        // Second layer of the run identity: an OLDER daemon has no check of its own,
        // so the client verifies the `run` the daemon echoes in every answer.
        // (An answer with runRefused is the daemon's own refusal: the command did not run.)
        if (cmd !== "status" && cmd !== "stop" && !answer?.runRefused) {
          const mayHaveRun = "the command may have run on that daemon";
          if (!answer?.run) {
            console.log(JSON.stringify({
              ok: false,
              error: `the daemon on port ${port} has no run identity (older qa-browser version?) — stop it and restart serve; ${mayHaveRun}`,
              daemonAnswer: answer,
            }));
            process.exit(1);
          }
          const check = checkRunIdentity(answer.run, me, cmd, port);
          if (!check.ok) {
            console.log(JSON.stringify({ ok: false, error: `${check.error}; ${mayHaveRun}`, daemonAnswer: answer }));
            process.exit(1);
          }
        }
        console.log(data);
        process.exitCode = answer?.ok ? 0 : 1;
      });
    }
  );
  req.on("error", () => {
    console.log(JSON.stringify({ ok: false, error: `daemon not running or connection lost on :${port} — start with: node qa-browser.mjs serve --port ${port}` }));
    process.exit(1);
  });
  req.end(body);
}

/* -------------------------- browser commands ---------------------------- */
const toSec = (ms) => ms / 1000;

export async function dragPointer(entry, start, beforeScroll, locateDestination, steps, waitForFrame) {
  const { mouse } = entry.page;
  const move = async (point, options = undefined) => {
    await mouse.move(point.x, point.y, options);
    entry.mouse = { ...point, down: entry.mouse?.down ?? false };
  };
  await move(start);
  await mouse.down();
  entry.mouse.down = true;
  let failed = false;
  let end;
  try {
    // Start the drag while the source is still visible. Scroll and measure
    // the destination after the browser receives the initial movement.
    const nudge = (delta) => Math.max(-12, Math.min(12, delta / 2));
    await move({ x: start.x + nudge(beforeScroll.x - start.x), y: start.y + nudge(beforeScroll.y - start.y) });
    end = await locateDestination();
    await move(end, { steps });
    await waitForFrame(entry.page);
  } catch (e) {
    failed = true;
    throw e;
  } finally {
    try {
      await mouse.up();
      entry.mouse.down = false;
    } catch (e) {
      if (!failed) throw e;
      console.error(`drag cleanup failed: ${e.message}`);
    }
  }
  await waitForFrame(entry.page);
  return end;
}

function createPageHandlers({ base, fileEnv, resolveShotPath }) {
  const LOAD_STATES = ["load", "domcontentloaded", "networkidle"];

  function resolveUrl(u) {
    if (/^https?:\/\//.test(u)) return u;
    if (!base) throw new Error(`relative url "${u}" but no --base set`);
    return new URL(u, base).href;
  }

  // Mandatory explicit prefixes — no heuristic guessing between text and selectors.
  // `text=` is an EXACT match (whole string, case-sensitive, whitespace-normalised).
  // A raw Playwright chain may follow the first " >> " (e.g. "text=Save >> nth=0").
  function resolveTarget(page, target) {
    if (!target) throw new Error("missing target — use text= / css= / role=");
    const { base, chain } = splitTarget(target);
    let loc;
    if (base.startsWith("text=")) loc = page.getByText(base.slice(5), { exact: true });
    else if (base.startsWith("css=")) loc = page.locator(base.slice(4));
    else if (base.startsWith("role=")) loc = page.getByRole(base.slice(5));
    else throw new Error(`unprefixed target "${target}" — use text= / css= / role= (e.g. css=.error, text=Save, role=button)`);
    if (chain === null) return loc;
    if (!chain) throw new Error(`empty selector after ">>" in target "${target}"`);
    return loc.locator(chain);
  }

  // The locator of a target that must match exactly ONE element. A target that
  // matches nothing yet is waited for (attached, up to 10s) like before; the
  // count is checked after that wait, so a loading page does not fail early.
  // More than one match throws AmbiguousTargetError (the dispatcher turns it
  // into ok:false with the count and the remedy). The returned locator stays
  // strict: if a second element appears before the action, Playwright throws
  // its own strict-mode error — still a failure, never a silent first match.
  async function resolveUnique(page, target) {
    const loc = resolveTarget(page, target);
    await loc.nth(0).waitFor({ state: "attached", timeout: 10_000 }); // wait only; the count below decides
    const count = await loc.count();
    if (count > 1) throw new AmbiguousTargetError(target, count);
    return loc;
  }

  // --- mouse helpers (mouse-down / mouse-move / mouse-up / drag) ---
  // `--at dx,dy` → pixel offset from the target's centre; removed from args.
  function takeOffset(a) {
    const raw = takeFlag(a, "--at");
    if (raw === null) return null;
    const [dx, dy] = String(raw ?? "").split(",").map(Number);
    if (!Number.isFinite(dx) || !Number.isFinite(dy)) throw new Error("--at expects dx,dy (e.g. --at 10,-5)");
    return { dx, dy };
  }
  // `--steps n` → intermediate mouse moves (default 5); removed from args.
  function takeSteps(a) {
    const raw = takeFlag(a, "--steps");
    if (raw === null) return 5;
    const n = Number(raw);
    if (!Number.isInteger(n) || n < 1) throw new Error("--steps expects a positive integer");
    return n;
  }
  // Centre of the target's box (+ offset), in page viewport pixels; scrolls it into view first.
  async function locatorPoint(loc, target, at) {
    const box = await loc.boundingBox();
    if (!box) throw new Error(`target "${target}" has no bounding box (hidden or detached)`);
    return { x: box.x + box.width / 2 + (at?.dx ?? 0), y: box.y + box.height / 2 + (at?.dy ?? 0) };
  }
  async function scrollToPoint(loc, target, at) {
    await loc.scrollIntoViewIfNeeded({ timeout: 10_000 });
    return locatorPoint(loc, target, at);
  }
  async function targetPoint(page, target, at) {
    return scrollToPoint(await resolveUnique(page, target), target, at);
  }
  // One animation frame on the page, so rAF-scheduled handlers run before we return.
  async function nextFrame(page) {
    try {
      await page.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));
    } catch { /* page navigating or gone — the caller's next command will report it */ }
  }

  // env:NAME → secret substituted daemon-side, never echoed back
  function expandEnv(v) {
    if (typeof v === "string" && v.startsWith("env:")) {
      const name = v.slice(4);
      if (Object.hasOwn(fileEnv, name)) return fileEnv[name];
      if (!(name in process.env)) throw new Error(`env var ${name} not set on daemon or in --qa-env`);
      return process.env[name];
    }
    return v;
  }

  // What a fill/type response may reveal about the value: env refs echo the
  // reference; literals echo length + short fingerprint — never the value.
  function valueEcho(raw) {
    if (raw.startsWith("env:")) return raw;
    return { length: raw.length, sha256: crypto.createHash("sha256").update(raw).digest("hex").slice(0, 8) };
  }

  // Handlers receive the request's resolved context entry (null for commands
  // that need no page: status, stop, new-context) and the caller's cwd.
  return {
    async goto(args, entry) {
      const a = [...args];
      const until = takeFlag(a, "--until") ?? "networkidle";
      if (!LOAD_STATES.includes(until)) return { ok: false, error: `--until must be ${LOAD_STATES.join("|")}` };
      if (!a[0]) return { ok: false, error: "usage: goto <url> [--until load|domcontentloaded|networkidle]" };
      const res = await entry.page.goto(resolveUrl(a[0]), { waitUntil: until });
      return { ok: true, url: entry.page.url(), status: res?.status() ?? null };
    },
    async "wait-for"(args, entry) {
      const a = [...args];
      const state = takeFlag(a, "--until");
      if (state !== null) {
        if (!LOAD_STATES.includes(state)) return { ok: false, error: `--until must be ${LOAD_STATES.join("|")}` };
        await entry.page.waitForLoadState(state, { timeout: 10_000 });
        return { ok: true, waited: state };
      }
      if (!a[0]) return { ok: false, error: "usage: wait-for <target> | --until <load-state>" };
      const loc = await resolveUnique(entry.page, a[0]);
      await loc.waitFor({ state: "visible", timeout: 10_000 });
      return { ok: true, visible: a[0] };
    },
    async click([target], entry) {
      await (await resolveUnique(entry.page, target)).click({ timeout: 10_000 });
      return { ok: true, clicked: target };
    },
    async fill([target, ...rest], entry) {
      const raw = rest.join(" ");
      await (await resolveUnique(entry.page, target)).fill(expandEnv(raw), { timeout: 10_000 });
      return { ok: true, filled: target, value: valueEcho(raw) };
    },
    async type([target, ...rest], entry) {
      const raw = rest.join(" ");
      await (await resolveUnique(entry.page, target)).pressSequentially(expandEnv(raw), { timeout: 10_000 });
      return { ok: true, typed: target, value: valueEcho(raw) };
    },
    async press([target, key], entry) {
      await (await resolveUnique(entry.page, target)).press(key, { timeout: 10_000 });
      return { ok: true, pressed: key };
    },
    async key([k], entry) {
      if (!k) return { ok: false, error: "usage: key <key>  (e.g. key Escape)" };
      await entry.page.keyboard.press(k);
      return { ok: true, key: k };
    },
    // --- real mouse (outside the page) — the only way to drive native HTML5 drag and drop.
    // A page-side dispatchEvent / eval cannot start a native drag; Playwright's mouse can
    // (Chromium: verified with a Pragmatic drag-and-drop probe, 2026-10-06 — dragstart,
    // dragover, drop, dragend all arrive, the drag survives idle time between daemon
    // calls, and Escape mid-drag ends it as a cancel).
    async "mouse-down"(args, entry) {
      const a = [...args];
      const at = takeOffset(a);
      if (!a[0]) return { ok: false, error: "usage: mouse-down <target> [--at dx,dy]" };
      const pos = await targetPoint(entry.page, a[0], at);
      await entry.page.mouse.move(pos.x, pos.y);
      await entry.page.mouse.down();
      entry.mouse = { ...pos, down: true };
      return { ok: true, target: a[0], x: pos.x, y: pos.y };
    },
    async "mouse-move"(args, entry) {
      const a = [...args];
      const steps = takeSteps(a);
      const at = takeOffset(a);
      let pos;
      const target = takeFlag(a, "--to");
      if (target !== null) {
        if (!target) return { ok: false, error: "usage: mouse-move --to <target> [--at dx,dy] [--steps n]" };
        pos = await targetPoint(entry.page, target, at);
      } else {
        const dx = Number(a[0]), dy = Number(a[1]);
        if (!Number.isFinite(dx) || !Number.isFinite(dy)) {
          return { ok: false, error: "usage: mouse-move <dx> <dy> [--steps n] | mouse-move --to <target> [--at dx,dy] [--steps n]" };
        }
        if (!entry.mouse) return { ok: false, error: "no known pointer position — use mouse-down or mouse-move --to first" };
        pos = { x: entry.mouse.x + dx, y: entry.mouse.y + dy };
      }
      await entry.page.mouse.move(pos.x, pos.y, { steps });
      await nextFrame(entry.page);
      entry.mouse = { ...pos, down: entry.mouse?.down ?? false };
      return { ok: true, x: pos.x, y: pos.y, steps, buttonDown: entry.mouse.down };
    },
    async "mouse-up"(_args, entry) {
      await entry.page.mouse.up();
      await nextFrame(entry.page);
      const wasDown = entry.mouse?.down ?? false;
      if (entry.mouse) entry.mouse.down = false;
      return { ok: true, released: wasDown, x: entry.mouse?.x ?? null, y: entry.mouse?.y ?? null };
    },
    async drag(args, entry) {
      const a = [...args];
      const steps = takeSteps(a);
      const [from, to] = a;
      if (!from || !to) return { ok: false, error: "usage: drag <from-target> <to-target> [--steps n]" };
      const destination = await resolveUnique(entry.page, to);
      const start = await targetPoint(entry.page, from, null);
      const beforeScroll = await locatorPoint(destination, to, null);
      const end = await dragPointer(entry, start, beforeScroll, () => scrollToPoint(destination, to, null), steps, nextFrame);
      return { ok: true, from, to, start, end, steps };
    },
    async "assert-visible"([target], entry) {
      // Wait up to 10s for visibility, then assert — isVisible() alone returns
      // immediately (its timeout option is ignored) and false-fails async UI.
      try {
        const loc = await resolveUnique(entry.page, target);
        await loc.waitFor({ state: "visible", timeout: 10_000 });
        return { ok: true, target, visible: true };
      } catch (e) {
        if (e instanceof AmbiguousTargetError) throw e; // not "not visible": the target is wrong
        return { ok: false, target, visible: false };
      }
    },
    async "assert-aria"([target, attr, expected], entry) {
      const loc = await resolveUnique(entry.page, target);
      const actual = await loc.getAttribute(`aria-${attr.replace(/^aria-/, "")}`);
      return { ok: actual === expected, target, expected, actual };
    },
    async "assert-url"(args, entry) {
      const a = [...args];
      const contains = takeSwitch(a, "--contains");
      const expected = a[0];
      if (!expected) return { ok: false, error: "usage: assert-url <path|url> [--contains]" };
      const url = entry.page.url();
      const { ok, mode, actual } = compareUrl(url, expected, { contains });
      const out = { ok, url, expected, actual, mode };
      if (mode === "invalid") {
        out.error = `assert-url needs a path starting with "/" or an absolute http(s) URL — add --contains for a substring match`;
      }
      return out;
    },
    async "expect-text"(args, entry) {
      const a = [...args];
      const contains = takeSwitch(a, "--contains");
      const [target, ...rest] = a;
      const expected = rest.join(" ");
      const loc = await resolveUnique(entry.page, target);
      const actual = normalizeText(await loc.textContent({ timeout: 10_000 }));
      const visible = await loc.isVisible();
      return { ok: textMatches(actual, expected, { contains }), expected: normalizeText(expected), actual: actual.slice(0, 200), mode: contains ? "contains" : "exact", visible };
    },
    async "get-attr"([target, attr], entry) {
      const loc = await resolveUnique(entry.page, target);
      const value = await loc.getAttribute(attr, { timeout: 10_000 });
      return { ok: true, target, attr, value };
    },
    async "get-text"([target], entry) {
      const loc = await resolveUnique(entry.page, target);
      const text = normalizeText(await loc.textContent({ timeout: 10_000 }));
      const visible = await loc.isVisible();
      return { ok: true, target, text: text.slice(0, 2000), visible, ...(text.length > 2000 && { truncated: true }) };
    },
    async count([target], entry) {
      return { ok: true, target, count: await resolveTarget(entry.page, target).count() };
    },
    async "expect-request"(args, entry) {
      const a = [...args];
      const contains = takeSwitch(a, "--contains");
      const [method, pattern, status] = a;
      const reqMethod = (method || "").toUpperCase();
      // Scope by the case active when the request started, including earlier
      // segments of this case if it returned to the same context.
      const lastCase = entry.activeCase;
      const caseId = lastCase?.id ?? (entry.cases.length ? null : undefined);
      const scope = { case: lastCase ? lastCase.id : null, mode: contains ? "contains" : "exact" };
      const warning = lastCase ? undefined : entry.cases.length
        ? "no active case on this context — searched only requests started outside a case"
        : "no `case` marker on this context — searched the whole buffer, so the request may come from an earlier step";
      const hit = matchRequest(entry.requests, { method: reqMethod, pattern, status, contains, caseId });
      if (hit) return { ok: true, request: hit, ...scope, ...(warning && { warning }) };
      return {
        ok: false,
        error: `no ${reqMethod} ${pattern}${status ? ` → ${status}` : ""} captured${lastCase ? ` for case ${lastCase.id}` : ""}`,
        ...scope,
        ...(warning && { warning }),
        recent: entry.requests.slice(-10),
      };
    },
    async "console-errors"(_args, entry) {
      const lastCase = entry.activeCase;
      const caseId = lastCase?.id ?? (entry.cases.length ? null : undefined);
      const warning = lastCase ? undefined : entry.cases.length
        ? "no active case on this context — returned only errors that arrived outside a case"
        : "no `case` marker on this context — returned the whole buffer, so an error may come from an earlier step";
      const { selected, rest } = selectConsoleErrors(entry.consoleErrors, caseId);
      entry.consoleErrors = rest;
      const errors = selected.map((e) => e.text);
      return { ok: errors.length === 0, errors, count: errors.length, case: lastCase ? lastCase.id : null, ...(warning && { warning }) };
    },
    async network([filter], entry) {
      const list = filter ? entry.requests.filter((r) => r.url.includes(filter)) : entry.requests;
      return { ok: true, requests: list.slice(-30), count: list.length };
    },
    async viewport([w, h], entry) {
      const [width, height] = [w, h].map(Number);
      if (![w, h].every((v) => /^\d+$/.test(v ?? "")) || ![width, height].every((n) => n >= 200 && n <= 4000)) {
        return { ok: false, error: "usage: viewport <width> <height> — integers from 200 to 4000" };
      }
      await entry.page.setViewportSize({ width, height });
      return { ok: true, viewport: { width, height } };
    },
    async screenshot([p], entry, callerCwd) {
      const abs = resolveShotPath(p, callerCwd);
      fs.mkdirSync(path.dirname(abs), { recursive: true });
      await entry.page.screenshot({ path: abs, fullPage: true });
      return { ok: true, path: abs, viewport: entry.page.viewportSize() };
    },
    async eval(a, entry) {
      const result = await entry.page.evaluate(a.join(" "));
      return { ok: true, result };
    },
    async "case"([id, ...label], entry) {
      if (!id || !CASE_ID.test(id)) {
        return { ok: false, error: "case ID must start with a letter or digit and contain only letters, digits, dots, hyphens, or underscores" };
      }
      const at = Date.now();
      const marker = { id, label: label.join(" "), at };
      entry.cases.push(marker);
      entry.activeCase = marker;
      return { ok: true, case: id, offsetSec: toSec(at - entry.startedAt) };
    },
    async "case-end"(_args, entry) {
      const marker = entry.activeCase;
      if (!marker) return { ok: false, error: "no active case to end on this context" };
      marker.endAt = Date.now();
      entry.activeCase = null;
      return { ok: true, case: marker.id };
    },
  };
}

/* --------------------------- browser runtime ----------------------------- */
export function createBrowserRuntime(values, fileEnv) {
  // The run this daemon serves: real cwd and normalised base (see checkRunIdentity).
  const runCwd = realCwd();
  const runBase = normalizeBase(values.base);
  const runInfo = () => ({ cwd: runCwd, base: runBase });

  const STATE_DIR = process.env.QA_STATE_DIR || ".qa-state";
  const SHOT_DIR = process.env.QA_SHOT_DIR || ".qa-shots";
  // Video is on by default; QA_VIDEO_DIR=off disables it ("" means off below).
  const VIDEO_DIR = process.env.QA_VIDEO_DIR === "off" ? "" : process.env.QA_VIDEO_DIR || ".qa-videos";
  // One timestamp folder per daemon run (local time), so a later run never
  // overwrites the videos or clips of an earlier one.
  const VIDEO_RUN = (() => {
    const d = new Date();
    const p = (n) => String(n).padStart(2, "0");
    return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}_${p(d.getHours())}-${p(d.getMinutes())}-${p(d.getSeconds())}-${d.getMilliseconds()}-${process.pid}`;
  })();
  const VIDEO_SIZE = { width: 1280, height: 720 }; // matches the default viewport; Playwright's own default is a smaller 800x800 fit
  const NET_BUF = requireNumber("QA_NET_BUF", 200);
  const CMD_TIMEOUT_MS = requireNumber("QA_CMD_TIMEOUT_MS", 30000);

  // Path helpers: reject traversal and absolute escapes so a compromised plan
  // cannot read/write arbitrary files via screenshot/save-state/new-context.
  function ensureInside(base, target) {
    const realBase = path.resolve(base);
    const realTarget = path.resolve(target);
    const rel = path.relative(realBase, realTarget);
    if (rel.startsWith("..") || path.isAbsolute(rel)) {
      throw new Error(`path "${target}" escapes allowed directory "${base}"`);
    }
  }

  function resolveShotPath(p, callerCwd) {
    if (!p) throw new Error("screenshot <path>");
    const abs = path.resolve(callerCwd || ".", p);
    ensureInside(callerCwd || ".", abs);
    return abs;
  }

  // A configured directory: absolute as given, relative to the CALLER's cwd otherwise.
  function fromCaller(dir, callerCwd) {
    return path.isAbsolute(dir) ? dir : path.resolve(callerCwd || ".", dir);
  }

  function resolveStatePath(name, callerCwd) {
    if (!name || /[\\/]/.test(name) || name === ".." || name.startsWith(".")) {
      throw new Error(`invalid state name "${name}"`);
    }
    const dir = fromCaller(STATE_DIR, callerCwd);
    const p = path.join(dir, `${name}.json`);
    ensureInside(dir, p);
    return p;
  }

  let browser = null; // launched after listen; `ready` turns true once it is up
  let ready = false;
  const contexts = new Map();
  const pendingContexts = new Map();
  const pendingCommands = new Set();
  const finalizingContexts = new WeakMap();
  const replacedVideos = [];
  const recordingNotes = new Set();
  let active = "default";
  let browserDead = false;
  let startup;
  let shutdownResult;

  function withTimeout(p, cmdName, ms = CMD_TIMEOUT_MS) {
    let timer;
    const timeout = new Promise((_, rej) => {
      timer = setTimeout(() => rej(new Error(`${cmdName} timed out after ${ms}ms`)), ms);
    });
    const watched = p.finally(() => clearTimeout(timer));
    // Swallow late rejections of the watched promise once the race has been
    // decided by the timeout — otherwise they become unhandled rejections.
    watched.catch(() => {});
    return Promise.race([watched, timeout]);
  }

  const videoRoot = VIDEO_DIR ? path.join(fromCaller(VIDEO_DIR, runCwd), VIDEO_RUN) : null;
  const manifestPath = videoRoot ? path.join(videoRoot, "stop.json") : null;

  // Close one context and return its finished video path (null when video is off).
  // The video file is complete only after ctx.close() resolves.
  async function closeContext(entry) {
    const video = entry.page.video();
    try {
      await entry.ctx.close();
      if (!video) return null;
      const file = await video.path();
      const stats = fs.statSync(file, { throwIfNoEntry: false });
      if (!stats?.isFile() || stats.size === 0) throw new Error(`missing or empty recording at ${file}`);
      return file;
    } catch (e) {
      const message = `context finalization failed: ${e.message}`;
      console.error(message);
      recordingNotes.add(message);
      return null;
    }
  }

  // Clip list for one context. Open segments end at the next marker or endMs.
  // Offsets are seconds into the video.
  function clipsOf(entry, endMs) {
    return entry.cases.map((c, i) => {
      const end = c.endAt ?? entry.cases[i + 1]?.at ?? endMs;
      const startSec = toSec(c.at - entry.startedAt);
      const endSec = toSec(end - entry.startedAt);
      return { id: c.id, label: c.label, startSec, endSec, durationSec: toSec(end - c.at) };
    });
  }

  // Ring buffer: keep the newest NET_BUF items.
  function pushBounded(arr, item) {
    arr.push(item);
    if (arr.length > NET_BUF) arr.shift();
  }

  // Close a context, then return its finished video path and its case clips.
  function finishContext(entry) {
    let finalization = finalizingContexts.get(entry);
    if (!finalization) {
      const endMs = Date.now();
      finalization = closeContext(entry).then((videoPath) => ({ path: videoPath, clips: clipsOf(entry, endMs) }));
      finalizingContexts.set(entry, finalization);
    }
    return finalization;
  }

  async function makeContext(name, stateName, callerCwd) {
    const opts = {};
    if (stateName) {
      const p = resolveStatePath(stateName, callerCwd);
      if (!fs.existsSync(p)) throw new Error(`no saved state "${stateName}"`);
      opts.storageState = p;
    }
    if (videoRoot) {
      const encoded = encodeURIComponent(name);
      const directory = ["", ".", "..", "stop.json", "stop.json.tmp"].includes(encoded.toLowerCase())
        ? `%${encoded.replaceAll(".", "%2E")}`
        : encoded;
      opts.recordVideo = { dir: path.join(videoRoot, directory), size: VIDEO_SIZE };
    }
    let ctx;
    try {
      ctx = await browser.newContext(opts);
      const page = await ctx.newPage();
      if (shutdownResult) throw new Error("daemon stopping");
      // startedAt is taken after newPage resolves: the video starts at page
      // creation, so offsets measured from here fall at or just after the true
      // start — a clip starts slightly early, never late.
      const entry = { ctx, page, consoleErrors: [], requests: [], routes: [], startedAt: Date.now(), cases: [], activeCase: null };
      const pushError = (text) => pushBounded(entry.consoleErrors, { text, caseId: entry.activeCase?.id ?? null });
      page.on("console", (m) => {
        if (m.type() !== "error") return;
        pushError(m.text());
      });
      page.on("pageerror", (e) => pushError(`pageerror: ${e.message}`));
      const requestCases = new WeakMap();
      page.on("request", (request) => requestCases.set(request, entry.activeCase?.id ?? null));
      page.on("response", (response) => {
        const request = response.request();
        pushBounded(entry.requests, {
          method: request.method(),
          url: response.url(),
          status: response.status(),
          at: Date.now(),
          caseId: requestCases.get(request) ?? null,
        });
      });
      contexts.set(name, entry);
      return entry;
    } catch (e) {
      if (ctx) try { ctx.close().catch(() => {}); } catch { /* ignore */ }
      throw e;
    }
  }

  // Serialize context creation per name so concurrent serial commands (or lanes
  // that accidentally omit --ctx) cannot create duplicate contexts for the same
  // name and orphan the first one.
  async function getOrCreateContext(name, callerCwd) {
    const existing = contexts.get(name);
    if (existing) return existing;
    let pending = pendingContexts.get(name);
    if (!pending) {
      pending = makeContext(name, null, callerCwd).finally(() => pendingContexts.delete(name));
      pendingContexts.set(name, pending);
    }
    return pending;
  }

  const handlers = {
    ...createPageHandlers({ base: values.base, fileEnv, resolveShotPath }),
    async "new-context"([name = "default", stateName], _entry, callerCwd) {
      const old = contexts.get(name);
      let replaced = null;
      if (old) {
        replaced = await finishContext(old);
        if (replaced.path) replacedVideos.push({ context: name, ...replaced });
        contexts.delete(name);
      }
      await makeContext(name, stateName, callerCwd);
      active = name;
      const out = { ok: true, context: name, state: stateName ?? null };
      if (replaced?.path) {
        out.replacedVideo = replaced.path;
        out.replacedClips = replaced.clips;
      }
      return out;
    },
    async "use-context"([name]) {
      if (!contexts.has(name)) return { ok: false, error: `no context "${name}"` };
      active = name;
      return { ok: true, context: name };
    },
    async "save-state"([name], entry, callerCwd) {
      if (!name) return { ok: false, error: "save-state <name>" };
      const p = resolveStatePath(name, callerCwd);
      fs.mkdirSync(path.dirname(p), { recursive: true });
      await entry.ctx.storageState({ path: p });
      return { ok: true, saved: p };
    },
    async route([action, pattern, status, ...body], entry) {
      if (action === "clear") {
        await entry.ctx.unrouteAll({ behavior: "ignoreErrors" });
        entry.routes = [];
        return { ok: true, routes: "cleared" };
      }
      if (action === "list") {
        return { ok: true, routes: entry.routes, count: entry.routes.length };
      }
      if (action === "abort") {
        await entry.ctx.route(`**${pattern}**`, (r) => r.abort());
        entry.routes.push({ action: "abort", pattern });
        return { ok: true, aborting: pattern };
      }
      if (action === "mock") {
        const payload = body.join(" ");
        const code = Number(status) || 200;
        await entry.ctx.route(`**${pattern}**`, (r) =>
          r.fulfill({ status: code, contentType: "application/json", body: payload })
        );
        entry.routes.push({ action: "mock", pattern, status: code });
        return { ok: true, mocking: pattern, status: code };
      }
      return { ok: false, error: `route abort|mock|clear|list` };
    },
    async status() {
      return {
        ok: true,
        up: ready && !browserDead && !shutdownResult,
        ...(ready ? {} : { starting: true }),
        protocol: PROTOCOL,
        pid: process.pid,
        headed: !values.headless,
        base: runBase,
        cwd: runCwd,
        port: Number(values.port),
        videoDir: videoRoot,
        videoRun: videoRoot ? VIDEO_RUN : null,
        manifest: manifestPath,
        browser: browser ? browser.isConnected() : false,
        contexts: [...contexts.keys()].map((n) => {
          let url = null;
          try { url = contexts.get(n).page.url(); } catch { /* context closed */ }
          return { name: n, url };
        }),
      };
    },
  };

  const NO_AUTOSHOT = new Set(["screenshot", "console-errors"]);
  const NO_CONTEXT = new Set(["new-context", "use-context"]);

  function shutdown() {
    if (!shutdownResult) shutdownResult = finalizeRun();
    return shutdownResult;
  }

  async function finalizeRun() {
    // Timed-out commands still own their operations. Give them a bounded drain
    // before closing their contexts, which also cancels unfinished page calls.
    await Promise.allSettled([startup]);
    try {
      await withTimeout(Promise.allSettled(pendingCommands), "drain commands", DRAIN_TIMEOUT_MS);
    } catch (e) {
      console.error(e.message);
    }
    const videos = new Map();
    for (const [name, entry] of contexts) {
      try {
        const video = await finishContext(entry);
        if (video.path) videos.set(video.path, { context: name, ...video });
      } catch (e) {
        const message = `cannot finalize context ${name}: ${e.message}`;
        console.error(message);
        recordingNotes.add(message);
      }
    }
    contexts.clear();
    for (const video of replacedVideos) videos.set(video.path, video);
    const result = {
      ok: true, stopped: true, videos: [...videos.values()], manifest: manifestPath,
      ...(recordingNotes.size > 0 && { notes: [...recordingNotes] }),
    };
    if (manifestPath) {
      try {
        fs.mkdirSync(videoRoot, { recursive: true });
        fs.writeFileSync(`${manifestPath}.tmp`, `${JSON.stringify(result)}\n`);
        fs.renameSync(`${manifestPath}.tmp`, manifestPath);
      } catch (e) {
        console.error(`cannot save clip manifest: ${e.message}`);
        result.ok = false;
        result.error = `cannot save clip manifest: ${e.message}`;
      }
    }
    try { await browser?.close(); } catch (e) { console.error(`browser close failed: ${e.message}`); }
    return result;
  }

  function start(launch) {
    startup = launch().then((instance) => {
      browser = instance;
      browser.on("disconnected", () => {
        browserDead = true;
        if (!shutdownResult) console.error(JSON.stringify({ ok: false, error: "browser disconnected" }));
      });
      ready = true;
    });
    return startup;
  }

  // Loopback contract: the bundled Node client sends no Origin/Referer, a
  // loopback Host, and content-type application/json. Anything else is a
  // browser-borne cross-origin probe (no-cors text/plain POST from a page
  // — loopback is mixed-content-exempt) or DNS rebinding — reject before
  // parsing. Local processes remain allowed; that risk is documented.
  function isLocalClient(req) {
    const host = String(req.headers.host || "").toLowerCase();
    const hostOk =
      host === `127.0.0.1:${values.port}` ||
      host === `localhost:${values.port}` ||
      host === `[::1]:${values.port}`;
    return !req.headers.origin && !req.headers.referer && hostOk && req.headers["content-type"] === "application/json";
  }

  // The context a command runs on: --ctx names an EXISTING context (loud
  // error otherwise); no --ctx uses the serial active pointer, auto-creating
  // "default" on first use (legacy path). Returns { entry } or { error }.
  async function resolveEntry(ctxName, callerCwd) {
    if (ctxName) {
      const entry = contexts.get(ctxName);
      if (!entry) return { error: `no context "${ctxName}" — create it first with: new-context ${ctxName}` };
      return { entry };
    }
    // Capture the name BEFORE the await: a concurrent new-context /
    // use-context could otherwise rebind `active` mid-resolution and
    // route this serial command onto a lane's context. getOrCreateContext
    // serializes creation per name so two concurrent serial commands
    // cannot create duplicate contexts for the same active name.
    const name = active;
    return { entry: await getOrCreateContext(name, callerCwd) };
  }

  // Evidence for a failed command without an extra call; returns the file path.
  // Short guard: the page may be stuck in the navigation that just failed.
  async function autoScreenshot(entry, cmdName, callerCwd) {
    const dir = fromCaller(SHOT_DIR, callerCwd);
    fs.mkdirSync(dir, { recursive: true });
    const p = path.join(dir, `fail-${Date.now()}-${cmdName}.png`);
    await withTimeout(entry.page.screenshot({ path: p, fullPage: true }), "auto-shot", 5_000);
    return p;
  }

  function dispatch({ cmd, args = [], ctx = null, cwd, base }) {
    if (cmd === "status") return handlers.status();
    if (cmd === "stop") return shutdown();
    if (!ready) return { ok: false, error: "daemon is starting" };
    const identity = checkRunIdentity(runInfo(), { cwd, base }, cmd, Number(values.port));
    if (!identity.ok) return { ...identity, runRefused: true };
    if (shutdownResult) return { ok: false, error: "daemon stopping" };
    if (browserDead) return { ok: false, error: "browser process gone — restart the daemon" };
    if (!Object.hasOwn(handlers, cmd)) return { ok: false, error: `unknown command "${cmd}"` };
    if (!Array.isArray(args) || args.some((arg) => typeof arg !== "string")) {
      return { ok: false, error: "command arguments must be strings" };
    }

    const operation = async () => {
      const resolved = NO_CONTEXT.has(cmd) ? {} : await resolveEntry(ctx, cwd);
      if (resolved.error) return { ok: false, error: resolved.error };
      const entry = resolved.entry ?? null;
      let result;
      try {
        result = await handlers[cmd](args, entry, cwd);
      } catch (e) {
        console.error(e.stack || e.message);
        result = { ok: false, error: e.message };
        if (e instanceof AmbiguousTargetError) Object.assign(result, { target: e.target, count: e.count, remedy: e.remedy });
      }
      if (!result.ok && !NO_AUTOSHOT.has(cmd) && entry && !browserDead) {
        try { result.screenshot = await autoScreenshot(entry, cmd, cwd); }
        catch (e) { console.error(`failure screenshot unavailable: ${e.message}`); }
      }
      return result;
    };
    const task = operation();
    pendingCommands.add(task);
    const removeTask = () => pendingCommands.delete(task);
    task.then(removeTask, removeTask);
    return withTimeout(task, cmd);
  }

  return { runInfo, isLocalClient, dispatch, shutdown, start };
}

/* ---------------------------- HTTP transport ---------------------------- */
function createCommandServer({ runInfo, isLocalClient, dispatch }) {
  const server = http.createServer((req, res) => {
    const send = (out, status = 200) => {
      res.writeHead(status, { "content-type": "application/json" });
      let payload;
      try { payload = JSON.stringify({ ...out, run: runInfo() }); }
      catch { payload = JSON.stringify({ ok: false, error: "response not serializable (eval result?)", run: runInfo() }); }
      res.end(payload);
    };
    if (!isLocalClient(req)) {
      send({ ok: false, error: "rejected: daemon accepts only its local client (loopback Host, no Origin/Referer, content-type application/json)" }, 403);
      req.resume();
      return;
    }
    let bytes = 0;
    const chunks = [];
    req.on("data", (chunk) => {
      if (bytes > MAX_BODY) return;
      bytes += chunk.length;
      if (bytes > MAX_BODY) send({ ok: false, error: `request body too large (>${MAX_BODY} bytes)` }, 413);
      else chunks.push(chunk);
    });
    req.on("error", (e) => console.error(`command request failed: ${e.message}`));
    req.on("end", async () => {
      if (bytes > MAX_BODY) return;
      const started = Date.now();
      let cmd;
      try {
        const parsed = JSON.parse(Buffer.concat(chunks).toString("utf8"));
        cmd = parsed.cmd;
        const answer = await dispatch(parsed);
        send({ ...answer, cmd, elapsedMs: Date.now() - started });
      } catch (e) {
        console.error(e.stack || e.message);
        send({ ok: false, cmd, elapsedMs: Date.now() - started, error: e.message,
          ...(/timed out after \d+ms$/.test(e.message) && { timedOut: true }) });
      }
      // close() waits for in-flight responses, including other callers of stop().
      if (cmd === "stop" && server.listening) server.close();
    });
  });
  return server;
}

async function serve(args, PORT) {
  let values;
  try {
    ({ values } = parseArgs({
      args,
      options: {
        headless: { type: "boolean", default: false },
        port: { type: "string", default: String(PORT) },
        base: { type: "string" },
        browser: { type: "string", default: "chromium" },
        "qa-env": { type: "string" },
      },
    }));
  } catch (e) {
    console.error(`qa-browser serve: ${e.message}`);
    console.error("usage: qa-browser.mjs serve [--headless] [--port 8787] [--base <url>] [--browser chromium|firefox|webkit] [--qa-env <file>]");
    process.exit(2);
  }

  // Parse the env file first: a bad file must fail before the port is bound or a browser starts.
  const fileEnv = values["qa-env"] === undefined ? {} : loadEnvFileOrExit(values["qa-env"]);
  // Base precedence: --base > QA_BASE_URL in the env file > QA_BASE_URL in process.env.
  if (values.base === undefined) values.base = fileEnv.QA_BASE_URL ?? process.env.QA_BASE_URL ?? "";

  // Order: options -> listen -> Playwright -> browser -> ready banner. A busy port
  // must fail before any browser exists, and without Playwright installed.
  if (!["chromium", "firefox", "webkit"].includes(values.browser)) {
    console.error(JSON.stringify({
      ok: false,
      error: `unknown --browser "${values.browser}" — use chromium, firefox, or webkit`,
    }));
    process.exit(2);
  }

  const runtime = createBrowserRuntime(values, fileEnv);
  const server = createCommandServer(runtime);

  // 1. listen. A busy port ends here: no Playwright import, no browser.
  const port = Number(values.port);
  try {
    await new Promise((resolve, reject) => {
      server.once("error", reject);
      server.listen(port, "127.0.0.1", () => { server.off("error", reject); resolve(); });
    });
  } catch (e) {
    if (e.code === "EADDRINUSE") {
      const st = await fetchStatus(port);
      const stopCmd = `node scripts/qa-browser.mjs stop --port ${port}`;
      if (st && st.ok === true && st.pid) {
        console.error(JSON.stringify({
          ok: false,
          error: `port ${port} is already used by a qa-browser daemon (pid ${st.pid}, base ${JSON.stringify(st.base ?? null)}, cwd ${JSON.stringify(st.cwd ?? null)}) — no new daemon started`,
          port, pid: st.pid, base: st.base ?? null, cwd: st.cwd ?? null,
          remedy: `stop the old daemon with: ${stopCmd} — or start this one on another port with --port`,
        }));
      } else {
        console.error(JSON.stringify({
          ok: false,
          error: `port ${port} is already used by an unknown process (it gave no answer to a qa-browser status command) — no new daemon started`,
          port,
          remedy: `free the port, or start this daemon on another port with --port`,
        }));
      }
    } else {
      console.error(JSON.stringify({ ok: false, error: `server error: ${e.message}` }));
    }
    process.exit(1);
  }
  server.on("error", (e) => {
    console.error(JSON.stringify({ ok: false, error: `server error: ${e.message}` }));
    process.exit(1);
  });

  let interrupted = false;
  for (const sig of ["SIGINT", "SIGTERM"]) {
    process.on(sig, async () => {
      interrupted = true;
      const result = await runtime.shutdown();
      if (!result.ok) process.exitCode = 1;
      if (server.listening) server.close();
    });
  }

  // Requests are rejected while Playwright starts. The shutdown operation can wait for launch.
  try {
    await runtime.start(async () => {
      let pw;
      try {
        pw = await import("playwright");
      } catch (e) {
        throw new Error("playwright not found — copy this script into the target project, then: npm i -D playwright && npx playwright install chromium", { cause: e });
      }
      return pw[values.browser].launch({ headless: values.headless });
    });
  } catch (e) {
    console.error(JSON.stringify({ ok: false, error: `browser launch failed: ${e.message}` }));
    process.exitCode = 1;
    if (server.listening) server.close();
    return;
  }

  // 3. ready: the one startup banner
  if (!interrupted) {
    console.log(JSON.stringify({ ok: true, serving: port, headed: !values.headless, base: values.base || null }));
  }
}


/* ----------------------------------- main ----------------------------------- */
async function main() {
  const PORT = requireNumber("QA_BROWSER_PORT", 8787);
  const [, , cmd, ...args] = process.argv;
  if (!cmd) {
    console.error("usage: qa-browser.mjs serve|<command> [args...]");
    process.exit(2);
  }
  // env-check and exec are local: no daemon, no HTTP, no Playwright.
  if (cmd === "env-check") runEnvCheck(args);
  else if (cmd === "exec") runExec(args);
  else if (cmd !== "serve") await runClient(cmd, args, PORT);
  else await serve(args, PORT);
}

// Run only as the entry point: importing this file (tests) starts no client
// and no daemon, and never exits.
function isEntryPoint() {
  if (!process.argv[1]) return false;
  try {
    return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url));
  } catch {
    return false;
  }
}

if (isEntryPoint()) await main();
