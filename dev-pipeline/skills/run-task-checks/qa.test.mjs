import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { EventEmitter } from "node:events";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import { fileURLToPath } from "node:url";
import test from "node:test";
import { checkRunIdentity, createBrowserRuntime, dragPointer, parseEnvFile, textMatches, urlMatches } from "./qa-browser.mjs";

const clipScript = fileURLToPath(new URL("./qa-clips.mjs", import.meta.url));

function tempDir(t) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "qa-tests-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  return dir;
}

function fixtureRuntime(videoDir, timeoutMs) {
  const previous = { QA_VIDEO_DIR: process.env.QA_VIDEO_DIR, QA_CMD_TIMEOUT_MS: process.env.QA_CMD_TIMEOUT_MS };
  try {
    process.env.QA_VIDEO_DIR = videoDir;
    process.env.QA_CMD_TIMEOUT_MS = String(timeoutMs);
    return createBrowserRuntime({ base: "http://qa.test", port: 8787, headless: true }, {});
  } finally {
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key];
      else process.env[key] = value;
    }
  }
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
