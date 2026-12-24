import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { EventEmitter } from "node:events";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import { fileURLToPath } from "node:url";
import test from "node:test";
import { checkRunIdentity, createBrowserRuntime, dragPointer, parseEnvFile, selectConsoleErrors, textMatches, urlMatches } from "./qa-browser.mjs";

const clipScript = fileURLToPath(new URL("./qa-clips.mjs", import.meta.url));

function tempDir(t) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "qa-tests-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  return dir;
}

function fixtureRuntime(videoDir, timeoutMs) {
  const previous = { QA_VIDEO_DIR: process.env.QA_VIDEO_DIR, QA_SHOT_DIR: process.env.QA_SHOT_DIR, QA_CMD_TIMEOUT_MS: process.env.QA_CMD_TIMEOUT_MS };
  try {
    process.env.QA_VIDEO_DIR = videoDir;
    process.env.QA_SHOT_DIR = path.join(videoDir, "shots");
    process.env.QA_CMD_TIMEOUT_MS = String(timeoutMs);
    return createBrowserRuntime({ base: "http://qa.test", port: 8787, headless: true }, {});
  } finally {
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
  }
}

// A started runtime with one "default" context over the given fake page.
async function pageFixture(t, page = new EventEmitter()) {
  const runtime = fixtureRuntime(path.join(tempDir(t), "videos"), 1000);
  const browser = new EventEmitter();
  page.screenshot ??= async () => {};
  browser.newContext = async () => ({ async newPage() { return page; }, async close() {} });
  await runtime.start(async () => browser);
  const dispatch = (cmd, ...args) => runtime.dispatch({ cmd, args, ...runtime.runInfo() });
  assert.equal((await dispatch("new-context", "default")).ok, true);
  return { dispatch, page };
}

// An ffmpeg that passes the feature checks and writes a clip without encoding.
function fakeFfmpeg(dir) {
  fs.writeFileSync(path.join(dir, "ffmpeg"), [
    "#!/bin/bash",
    "case \"$2\" in",
    "  -filters) echo ' T. drawtext V->V'; exit ;;",
    "  -encoders) echo ' V....D libx264 H.264'; echo ' A....D aac AAC'; exit ;;",
    "esac",
    "printf 'encoded' > clip.mp4",
  ].join("\n"), { mode: 0o755 });
}

test("env files preserve special keys without expanding credential data", () => {
  const env = parseEnvFile("# comment\nexport TOKEN='literal $NAME # text'\n__proto__=data\nconstructor=other\n");
  assert.equal(Object.getPrototypeOf(env), null);
  assert.equal(env.TOKEN, "literal $NAME # text");
  assert.equal(env.__proto__, "data");
  assert.equal(env.constructor, "other");
});

test("run identity requires an equal checkout and equal base", () => {
  const run = { cwd: "/repo", base: "http://qa.test/" };
  assert.equal(checkRunIdentity(run, { cwd: "/repo", base: "http://qa.test" }, "click").ok, true);
  assert.equal(checkRunIdentity(run, { cwd: "/repo" }, "click").ok, false);
  assert.equal(checkRunIdentity(run, { cwd: "/repo", base: "http://other.test" }, "click").ok, false);
  assert.equal(checkRunIdentity(run, { cwd: "/repo/.worktrees/1", base: run.base }, "click").ok, false);
  assert.equal(checkRunIdentity(run, {}, "stop").ok, true);
});

test("assertions match whole text and paths unless a substring is requested", () => {
  assert.equal(textMatches(" Confirm   payment ", "Confirm payment"), true);
  assert.equal(textMatches("Confirm payment", "Confirm"), false);
  assert.equal(textMatches("Confirm payment", "Confirm", { contains: true }), true);
  assert.equal(urlMatches("http://qa.test/checkout?status=paid", "/checkout"), true);
  assert.equal(urlMatches("http://qa.test/checkout?status=paid", "/check"), false);
  assert.equal(urlMatches("http://qa.test/checkout?status=paid", "out?status", { contains: true }), true);
});

test("drag starts before destination scrolling and releases the button after a failed move", async () => {
  const calls = [];
  const moveError = new Error("destination move failed");
  const entry = { page: { mouse: {
    async move(x, y) {
      calls.push(["move", x, y]);
      if (x === 80) throw moveError;
    },
    async down() { calls.push(["down"]); },
    async up() { calls.push(["up"]); },
  } } };
  await assert.rejects(
    dragPointer(entry, { x: 15, y: 20 }, { x: 300, y: 20 }, async () => {
      calls.push(["scroll"]);
      return { x: 80, y: 20 };
    }, 5, async () => {}),
    (error) => error === moveError,
  );
  assert.deepEqual(calls, [["move", 15, 20], ["down"], ["move", 27, 20], ["scroll"], ["move", 80, 20], ["up"]]);
  assert.deepEqual(entry.mouse, { x: 27, y: 20, down: false });
});

test("requests stay in their starting case and overlapping stop calls share the saved manifest", async (t) => {
  const videoDir = path.join(tempDir(t), "custom video");
  const runtime = fixtureRuntime(videoDir, 40);
  const browser = new EventEmitter();
  let releaseClose;
  const closeGate = new Promise((resolve) => { releaseClose = resolve; });
  const page = new EventEmitter();
  let ctxClosed = 0;
  let browserClosed = 0;
  browser.close = async () => { browserClosed++; };
  browser.isConnected = () => true;
  browser.newContext = async (opts) => {
    const recording = path.join(opts.recordVideo.dir, "test.webm");
    fs.mkdirSync(opts.recordVideo.dir, { recursive: true });
    fs.writeFileSync(recording, "recorded");
    page.video = () => ({ path: async () => recording });
    page.url = () => "http://qa.test/";
    page.screenshot = async () => {};
    return {
      async newPage() { return page; },
      async close() { ctxClosed++; await closeGate; },
    };
  };
  await runtime.start(async () => browser);
  const dispatch = (cmd, ...args) => runtime.dispatch({ cmd, args, ...runtime.runInfo() });
  assert.equal((await runtime.dispatch({ cmd: "case", cwd: runtime.runInfo().cwd })).runRefused, true);
  assert.equal((await dispatch("new-context", "default")).ok, true);
  assert.equal((await dispatch("case", "../unsafe")).ok, false);
  await dispatch("case", "CASE-01");
  const first = { method: () => "GET" };
  page.emit("request", first);
  await dispatch("case-end");
  await dispatch("case", "CASE-02");
  page.emit("response", { request: () => first, url: () => "http://qa.test/action", status: () => 200 });
  assert.equal((await dispatch("expect-request", "GET", "/action")).ok, false);
  const second = { method: () => "GET" };
  page.emit("request", second);
  page.emit("response", { request: () => second, url: () => "http://qa.test/action", status: () => 200 });
  assert.equal((await dispatch("expect-request", "GET", "/action")).ok, true);

  const status = await dispatch("status");
  const firstStop = dispatch("stop");
  let stopped = false;
  firstStop.then(() => { stopped = true; });
  assert.equal(dispatch("stop"), firstStop);
  await delay(60);
  assert.equal(stopped, false);
  assert.equal((await dispatch("new-context", "late")).error, "daemon stopping");
  releaseClose();
  const result = await firstStop;
  assert.equal(ctxClosed, 1);
  assert.equal(browserClosed, 1);
  assert.equal(result.manifest, status.manifest);
  assert.equal(path.dirname(path.dirname(result.manifest)), videoDir);
  assert.deepEqual(JSON.parse(fs.readFileSync(result.manifest, "utf8")), result);
  assert.deepEqual(result.videos[0].clips.map((clip) => clip.id), ["CASE-01", "CASE-02"]);
});

function runClips(input, verdicts, env, out) {
  const args = [clipScript, "-", "--out", out, ...verdicts.flatMap((verdict) => ["--verdict", verdict])];
  const result = spawnSync(process.execPath, args, { input: JSON.stringify(input), encoding: "utf8", env });
  return { status: result.status, payload: JSON.parse(result.stdout), stderr: result.stderr };
}

test("clip generation skips marked cases and protects existing files and filter arguments", (t) => {
  const dir = tempDir(t);
  const target = path.join(dir, "out: 'filter' chars");
  fs.mkdirSync(target);
  const bin = path.join(dir, "ffmpeg");
  fs.writeFileSync(bin, [
    "#!/bin/bash",
    "case \"$2\" in",
    "  -filters) echo ' T. drawtext V->V'; exit ;;",
    "  -encoders) echo ' V....D libx264 H.264'; exit ;;",
    "esac",
    "[[ -f title.txt ]] || exit 2",
    "[[ \"$*\" == *'textfile=title.txt:'* ]] || exit 3",
    "printf 'encoded' > clip.mp4",
  ].join("\n"), { mode: 0o755 });
  const outside = path.join(dir, "existing.mp4");
  fs.writeFileSync(outside, "preserved");
  fs.symlinkSync(outside, path.join(target, "CASE-02-correct.mp4"));
  const env = { ...process.env, PATH: dir, QA_CLIP_AUDIO: "off" };
  const video = path.join(dir, "original.webm");
  const input = { videos: [{ path: video, clips: [
    { id: "CASE-01" },
    { id: "CASE-02", label: "Correct", startSec: 0.5, durationSec: 1 },
  ] }] };

  const result = runClips(input, ["CASE-01=SKIPPED", "CASE-02=PASS"], env, target);
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(result.payload.skipped, ["CASE-01"]);
  assert.deepEqual(result.payload.clips.map((clip) => clip.id), ["CASE-02"]);
  assert.equal(fs.readFileSync(outside, "utf8"), "preserved");
  assert.equal(fs.readFileSync(result.payload.clips[0].path, "utf8"), "encoded");
  assert.equal(path.basename(result.payload.clips[0].path), "CASE-02-correct-2.mp4");

  input.videos[0].clips[1].id = "../unsafe";
  const invalid = runClips(input, ["CASE-01=SKIPPED", "../unsafe=PASS"], env, target);
  assert.equal(invalid.status, 1);
  assert.equal(invalid.payload.error, "invalid case ID in video metadata");

  fs.writeFileSync(bin, "#!/bin/bash\necho 'filters unavailable'\n");
  input.videos[0].clips[1].id = "CASE-02";
  const unsupported = runClips(input, ["CASE-01=SKIPPED", "CASE-02=PASS"], env, target);
  assert.equal(unsupported.status, 1);
  assert.equal(unsupported.payload.error, "FFmpeg lacks the drawtext filter — keep the full video only");
});

test("case IDs can contain a dot but cannot start with one or hold a slash", async (t) => {
  const { dispatch } = await pageFixture(t);
  assert.equal((await dispatch("case", "C3.1")).ok, true);
  for (const id of [".C3", "..", "C3/1"]) {
    const refused = await dispatch("case", id);
    assert.equal(refused.ok, false, id);
    assert.match(refused.error, /dots/);
  }

  const dir = tempDir(t);
  fakeFfmpeg(dir);
  const env = { ...process.env, PATH: dir, QA_CLIP_AUDIO: "off" };
  const clip = { id: "C3.1", startSec: 0, durationSec: 1 };
  const input = { videos: [{ path: path.join(dir, "original.webm"), clips: [clip] }] };
  const result = runClips(input, ["C3.1=PASS"], env, path.join(dir, "out"));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(path.basename(result.payload.clips[0].path), "C3.1-clip.mp4");

  clip.id = ".C3";
  assert.equal(runClips(input, [".C3=PASS"], env, path.join(dir, "out")).payload.error, "invalid case ID in video metadata");
});

test("viewport resizes the page within limits and screenshots record it", async (t) => {
  const { dispatch, page } = await pageFixture(t);
  let size = { width: 1280, height: 720 };
  page.setViewportSize = async (next) => { size = next; };
  page.viewportSize = () => size;

  const resized = await dispatch("viewport", "375", "812");
  assert.equal(resized.ok, true);
  assert.deepEqual(resized.viewport, { width: 375, height: 812 });
  for (const args of [["199", "800"], ["800", "4001"], ["800.5", "600"], ["1e3", "600"], ["800"], []]) {
    const refused = await dispatch("viewport", ...args);
    assert.equal(refused.ok, false, args.join(" "));
    assert.equal(refused.error, "usage: viewport <width> <height> — integers from 200 to 4000");
  }
  assert.equal((await dispatch("viewport", "200", "4000")).ok, true);
  assert.deepEqual((await dispatch("screenshot", "shot.png")).viewport, { width: 200, height: 4000 });
});

test("expect-text reports visibility without changing when it passes", async (t) => {
  const { dispatch, page } = await pageFixture(t);
  let visible = false;
  const locator = {
    nth: () => ({ waitFor: async () => {} }),
    count: async () => 1,
    textContent: async () => "Saved",
    isVisible: async () => visible,
  };
  page.locator = () => locator;

  const hidden = await dispatch("expect-text", "css=.status", "Saved");
  assert.equal(hidden.ok, true);
  assert.equal(hidden.visible, false);
  visible = true;
  const wrong = await dispatch("expect-text", "css=.status", "Failed");
  assert.equal(wrong.ok, false);
  assert.equal(wrong.visible, true);
});

test("get-text reads the text of one element and reports visibility", async (t) => {
  const { dispatch, page } = await pageFixture(t);
  let text = "  Payment \n\t saved ";
  let visible = true;
  const locator = {
    nth: () => ({ waitFor: async () => {} }),
    count: async () => 1,
    textContent: async () => text,
    isVisible: async () => visible,
  };
  page.locator = () => locator;

  assert.deepEqual(await dispatch("get-text", "css=.status"), { ok: true, target: "css=.status", text: "Payment saved", visible: true });
  visible = false;
  const hidden = await dispatch("get-text", "css=.status");
  assert.equal(hidden.ok, true);
  assert.equal(hidden.visible, false);
  text = "a".repeat(2001);
  const long = await dispatch("get-text", "css=.status");
  assert.equal(long.truncated, true);
  assert.equal(long.text.length, 2000);
});

test("console errors are selected by case and only those are removed", () => {
  const errors = [{ text: "outside", caseId: null }, { text: "one", caseId: "C1" }, { text: "two", caseId: "C2" }];
  assert.deepEqual(selectConsoleErrors(errors, "C1"), { selected: [errors[1]], rest: [errors[0], errors[2]] });
  assert.deepEqual(selectConsoleErrors(errors, null), { selected: [errors[0]], rest: [errors[1], errors[2]] });
  assert.deepEqual(selectConsoleErrors(errors, undefined), { selected: errors, rest: [] });
});

test("console errors stay in the case that was active when they arrived", async (t) => {
  const { dispatch, page } = await pageFixture(t);
  const log = (text) => page.emit("console", { type: () => "error", text: () => text });

  log("before markers");
  const unmarked = await dispatch("console-errors");
  assert.deepEqual([unmarked.errors, unmarked.count, unmarked.case], [["before markers"], 1, null]);
  assert.match(unmarked.warning, /no `case` marker/);

  log("startup");
  await dispatch("case", "C1.1");
  log("first");
  await dispatch("case-end");
  await dispatch("case", "C1.2");
  page.emit("pageerror", new Error("second"));
  const second = await dispatch("console-errors");
  assert.deepEqual([second.ok, second.errors, second.count, second.case], [false, ["pageerror: second"], 1, "C1.2"]);
  assert.equal(second.warning, undefined);
  assert.equal((await dispatch("console-errors")).ok, true);

  await dispatch("case-end");
  const outside = await dispatch("console-errors");
  assert.deepEqual([outside.errors, outside.case], [["startup"], null]);
  assert.match(outside.warning, /no active case/);
  await dispatch("case", "C1.1");
  assert.deepEqual((await dispatch("console-errors")).errors, ["first"]);
});

test("clips are cut and narrated for unknown and operator-pending cases", (t) => {
  const dir = tempDir(t);
  fakeFfmpeg(dir);
  const spokenFile = path.join(dir, "spoken.txt");
  fs.writeFileSync(path.join(dir, "say"), `#!/bin/bash\necho "$3" >> '${spokenFile}'\n`, { mode: 0o755 });
  const env = { ...process.env, PATH: dir, QA_CLIP_AUDIO: "on" };
  const input = { videos: [{ path: path.join(dir, "original.webm"), clips: [
    { id: "C1", startSec: 0, durationSec: 1 },
    { id: "C2", startSec: 1, durationSec: 1 },
  ] }] };

  const result = runClips(input, ["C1=unknown", "C2=PENDING-OPERATOR"], env, path.join(dir, "out"));
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(result.payload.clips.map((clip) => clip.verdict), ["UNKNOWN", "PENDING-OPERATOR"]);
  assert.deepEqual(result.payload.skipped, []);
  if (process.platform === "darwin") {
    assert.equal(fs.readFileSync(spokenFile, "utf8"), "C1: Unknown. Needs review.\nC2: Waits for the operator.\n");
  }
});
