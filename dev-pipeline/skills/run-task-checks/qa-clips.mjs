#!/usr/bin/env node
/**
 * qa-clips — cut one titled, narrated clip per QA case from qa-browser videos.
 *
 * Usage:
 *   node qa-clips.mjs <stop.json>... --verdict <ID>=<VERDICT>... [--out <dir>]
 *
 *   <stop.json>   the JSON line printed by `qa-browser.mjs stop` ({"videos":[...]}),
 *                 or by a `new-context` that replaced a context ({"replacedVideo",
 *                 "replacedClips"}). Pass "-" to read one from stdin.
 *   --verdict     one per case: PASS, PASS (judged), FAIL, PARTIAL, UNKNOWN,
 *                 PENDING-OPERATOR, or SKIPPED.
 *                 Skipped case segments are listed without producing a clip.
 *                 A clip without a verdict, or an unknown verdict, is a usage error —
 *                 a clip never speaks a wrong verdict or no verdict.
 *   --out <dir>   write clips here instead of <video dir>/clips/.
 *
 * Each clip: the case's slice of the video, "<ID> - <label>" burned in at the
 * bottom, and a spoken "<ID>: <label>. <verdict text>." at the start.
 *
 * Checks before any work:
 *   - FFmpeg, drawtext, or requested codecs unavailable → exit 1, keep the full video.
 *   - audio needs macOS (process.platform darwin) and `say` on PATH; otherwise,
 *     or with QA_CLIP_AUDIO=off, clips are cut silent and a note says why.
 *
 * No shell is used: say/ffmpeg/ffprobe run with argument arrays (execFileSync),
 * so zsh/bash quoting and expansion cannot change any argument.
 *
 * Output: ONE JSON line {"ok", "audio", "clips":[{id,verdict,path,audio,narrationSec}],
 * "notes":[...]} and exit 0, or exit 1 when any clip failed.
 */
import { execFileSync, spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

// Verdict names as in SKILL.md's verdict table → spoken text. Matched
// case-insensitively; the output keeps the SKILL.md spelling.
const VERDICTS = [
  ["PASS", "Passed."],
  ["PASS (judged)", "Passed, by judgment."],
  ["FAIL", "Failed."],
  ["PARTIAL", "Partial. Needs review."],
  ["UNKNOWN", "Unknown. Needs review."],
  ["PENDING-OPERATOR", "Waits for the operator."],
  ["SKIPPED", null],
];
const SPOKEN = Object.fromEntries(VERDICTS);
const canonical = (v) => VERDICTS.find(([k]) => k.toUpperCase() === v.toUpperCase())?.[0];
const FONT = "/System/Library/Fonts/Supplemental/Arial.ttf";
const CASE_ID = /^[A-Za-z0-9][A-Za-z0-9._-]*$/;

function fail(error) {
  console.log(JSON.stringify({ ok: false, error }));
  process.exit(1);
}

function onPath(cmd) {
  return spawnSync("/usr/bin/which", [cmd], { stdio: "ignore" }).status === 0;
}

function parseArgs(argv) {
  const inputs = [];
  const verdicts = new Map();
  let out = null;
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--verdict") {
      const v = argv[++i] || "";
      const eq = v.indexOf("=");
      if (eq < 1) fail(`bad --verdict "${v}" — use <ID>=<VERDICT>`);
      const verdict = canonical(v.slice(eq + 1).trim().replace(/\s+/g, " "));
      if (!verdict) fail(`unknown verdict "${v.slice(eq + 1)}" — use one of: ${VERDICTS.map(([name]) => name).join(", ")}`);
      verdicts.set(v.slice(0, eq).trim(), verdict);
    } else if (a === "--out") {
      out = argv[++i];
      if (!out) fail("--out needs a directory");
    } else {
      inputs.push(a);
    }
  }
  if (!inputs.length) fail("usage: node qa-clips.mjs <stop.json>... --verdict <ID>=<VERDICT>... [--out <dir>]");
  return { inputs, verdicts, out };
}

// Normalize stop output and new-context replacement output to [{path, clips}].
function readVideos(file) {
  let raw;
  try {
    raw = file === "-" ? fs.readFileSync(0, "utf8") : fs.readFileSync(file, "utf8");
  } catch (e) {
    fail(`cannot read ${file}: ${e.message}`);
  }
  // A captured stdout can hold more than one JSON line; use the ones that carry videos.
  const videos = [];
  const addVideo = (filename, clips) => {
    if (typeof filename !== "string" || !Array.isArray(clips)) fail(`invalid video metadata in ${file}`);
    videos.push({ path: path.resolve(filename), clips });
  };
  for (const line of raw.split("\n").filter((l) => l.trim())) {
    let o;
    try { o = JSON.parse(line); } catch (e) {
      console.error(`skipping non-JSON line in ${file}: ${e.message}`);
      continue;
    }
    if (!o || typeof o !== "object") continue;
    if (o.videos !== undefined && !Array.isArray(o.videos)) fail(`invalid video metadata in ${file}`);
    for (const video of o.videos || []) {
      if (video?.path) addVideo(video.path, video.clips ?? []);
    }
    if (o.replacedVideo) addVideo(o.replacedVideo, o.replacedClips ?? []);
  }
  return videos;
}

function slug(s) {
  return s.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "") || "clip";
}

function durationSec(file) {
  try {
    const s = execFileSync("ffprobe", ["-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", file], { encoding: "utf8" });
    return Number(s.trim());
  } catch (e) {
    console.error(`ffprobe failed on ${file}: ${e.message}`);
    return null;
  }
}

const { inputs, verdicts, out } = parseArgs(process.argv.slice(2));
const notes = [];

let audio = true;
if (process.env.QA_CLIP_AUDIO === "off") { audio = false; notes.push("audio off: QA_CLIP_AUDIO=off"); }
else if (process.platform !== "darwin") { audio = false; notes.push(`audio off: needs macOS, this is ${process.platform}`); }
else if (!onPath("say")) { audio = false; notes.push("audio off: `say` not found on PATH"); }
const probe = onPath("ffprobe");
if (audio && !probe) notes.push("ffprobe not found: narration length is not checked");

const videos = [...new Map(inputs.flatMap(readVideos).map((video) => [video.path, video])).values()];
if (!videos.length) fail("no videos in the input — was video off (QA_VIDEO_DIR=off)?");

// Validate every segment before creating files. A skipped segment needs no usable duration.
const caseIds = new Set();
for (const video of videos) {
  for (const clip of video.clips) {
    if (typeof clip?.id !== "string" || !CASE_ID.test(clip.id)) fail("invalid case ID in video metadata");
    caseIds.add(clip.id);
    if (verdicts.get(clip.id) === "SKIPPED") continue;
    if (clip.label !== undefined && typeof clip.label !== "string") fail(`invalid clip label for ${clip.id}`);
    if (!Number.isFinite(clip.startSec) || clip.startSec < 0 || !Number.isFinite(clip.durationSec) || clip.durationSec <= 0) {
      fail(`invalid clip offsets for ${clip.id}`);
    }
  }
}
const missing = [...caseIds].filter((id) => !verdicts.has(id));
if (missing.length) fail(`no --verdict for: ${missing.join(", ")}`);
const skipped = [...caseIds].filter((id) => verdicts.get(id) === "SKIPPED");
if (skipped.length) notes.push(`no clip for skipped cases: ${skipped.join(", ")}`);

function ffmpegFeatures(kind) {
  const result = spawnSync("ffmpeg", ["-hide_banner", `-${kind}`], { encoding: "utf8" });
  if (result.error?.code === "ENOENT") fail("ffmpeg not found — keep the full video only");
  if (result.error || result.status !== 0) fail(`cannot inspect FFmpeg ${kind}: ${result.error?.message || result.stderr.trim()}`);
  return result.stdout;
}

if (caseIds.size > skipped.length) {
  const filters = ffmpegFeatures("filters");
  const encoders = ffmpegFeatures("encoders");
  if (!/^\s*\S+\s+drawtext\s/m.test(filters)) fail("FFmpeg lacks the drawtext filter — keep the full video only");
  if (!/^\s*V\S*\s+libx264\s/m.test(encoders)) fail("FFmpeg lacks the libx264 encoder — keep the full video only");
  if (audio && !/^\s*A\S*\s+aac\s/m.test(encoders)) {
    audio = false;
    notes.push("audio off: FFmpeg lacks the AAC encoder");
  }
}

// Cut one case's slice of `video` into `dir`, with the title burned in and
// (when audio is on) the spoken verdict. Returns the clip's result entry;
// a failed cut carries `error` and no `audio`.
function cutClip(video, c, verdict, outputPath) {
  const entry = { id: c.id, verdict, path: outputPath, audio: false };
  let workDir;
  try {
    workDir = fs.mkdtempSync(path.join(os.tmpdir(), "qa-clip-"));
    // FFmpeg parses filter arguments even without a shell. A fixed relative
    // filename keeps user-supplied path characters outside the filter grammar.
    fs.writeFileSync(path.join(workDir, "title.txt"), c.label ? `${c.id} - ${c.label}` : c.id);
    const font = fs.existsSync(FONT) ? `fontfile=${FONT}:` : "";
    const vf = `drawtext=${font}textfile=title.txt:expansion=none:fontcolor=white:fontsize=28:box=1:boxcolor=black@0.6:boxborderw=8:x=(w-text_w)/2:y=h-text_h-30`;
    const args = ["-loglevel", "error", "-y", "-ss", String(c.startSec), "-t", String(c.durationSec), "-i", video.path];
    if (audio) {
      const voice = path.join(workDir, "voice.aiff");
      const spoken = `${c.id}: ${c.label ? `${c.label}. ` : ""}${SPOKEN[verdict]}`;
      execFileSync("say", ["-o", voice, spoken]);
      entry.narrationSec = probe ? durationSec(voice) : null;
      if (entry.narrationSec && entry.narrationSec > c.durationSec) {
        notes.push(`${c.id}: narration ${entry.narrationSec.toFixed(1)}s is longer than the clip ${c.durationSec}s — the end is cut`);
      }
      // -ss before the first -i moves only the video; apad + -shortest end at the video's end.
      args.push("-i", voice, "-map", "0:v", "-map", "1:a", "-vf", vf, "-af", "apad",
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac", "-shortest", "clip.mp4");
    } else {
      args.push("-vf", vf, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-an", "clip.mp4");
    }
    execFileSync("ffmpeg", args, { cwd: workDir, stdio: ["ignore", "ignore", "pipe"] });
    fs.copyFileSync(path.join(workDir, "clip.mp4"), outputPath, fs.constants.COPYFILE_EXCL);
    entry.audio = audio;
  } catch (e) {
    const msg = e.stderr?.toString().trim() || e.message;
    console.error(`${c.id}: ${msg}`);
    entry.error = msg.slice(0, 300);
  } finally {
    if (workDir) fs.rmSync(workDir, { recursive: true, force: true });
  }
  return entry;
}

const results = [];

function availableFile(dir, name) {
  let suffix = "";
  for (let segment = 2; ; segment++) {
    const candidate = path.resolve(dir, `${name}${suffix}.mp4`);
    if (path.dirname(candidate) !== dir) throw new Error("clip path escapes output directory");
    if (!fs.lstatSync(candidate, { throwIfNoEntry: false })) return candidate;
    suffix = `-${segment}`;
  }
}

for (const video of videos) {
  const clips = video.clips.filter((clip) => verdicts.get(clip.id) !== "SKIPPED");
  if (!clips.length) continue;
  const outputDir = out ? path.resolve(out) : path.join(path.dirname(video.path), "clips");
  try {
    fs.mkdirSync(outputDir, { recursive: true });
    if (fs.lstatSync(outputDir).isSymbolicLink()) throw new Error("clip output directory is a symbolic link");
    const dir = fs.realpathSync(outputDir);
    for (const clip of clips) {
      const file = availableFile(dir, `${clip.id}-${slug(clip.label || "")}`);
      results.push(cutClip(video, clip, verdicts.get(clip.id), file));
    }
  } catch (e) {
    fail(`cannot write clips to ${outputDir}: ${e.message}`);
  }
}
const failed = results.filter((r) => r.error).length;

console.log(JSON.stringify({ ok: failed === 0, audio, clips: results, skipped, notes }));
process.exit(failed ? 1 : 0);
