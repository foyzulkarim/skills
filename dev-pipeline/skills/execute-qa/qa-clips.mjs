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
 *   --verdict     one per clip: CASE-01=PASS, CASE-02="PASS (judged)", CASE-03=FAIL, CASE-04=PARTIAL.
 *                 A clip without a verdict, or an unknown verdict, is a usage error —
 *                 a clip never speaks a wrong verdict or no verdict.
 *   --out <dir>   write clips here instead of <video dir>/clips/.
 *
 * Each clip: the case's slice of the video, "<ID> - <label>" burned in at the
 * bottom, and a spoken "<ID>: <label>. <verdict text>." at the start.
 *
 * Checks before any work:
 *   - ffmpeg missing → exit 1, nothing cut (keep the full video).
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
import path from "node:path";

// Verdict names as in SKILL.md's verdict table → spoken text. Matched
// case-insensitively; the output keeps the SKILL.md spelling.
const VERDICTS = [
  ["PASS", "Passed."],
  ["PASS (judged)", "Passed, by judgment."],
  ["FAIL", "Failed."],
  ["PARTIAL", "Partial. Needs review."],
];
const SPOKEN = Object.fromEntries(VERDICTS);
const canonical = (v) => VERDICTS.find(([k]) => k.toUpperCase() === v.toUpperCase())?.[0];
const FONT = "/System/Library/Fonts/Supplemental/Arial.ttf";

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
      if (!verdict) fail(`unknown verdict "${v.slice(eq + 1)}" — use one of: PASS, PASS (judged), FAIL, PARTIAL`);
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
  for (const line of raw.split("\n").filter((l) => l.trim())) {
    let o;
    try { o = JSON.parse(line); } catch (e) {
      console.error(`skipping non-JSON line in ${file}: ${e.message}`);
      continue;
    }
    for (const v of o.videos || []) if (v.path) videos.push({ path: v.path, clips: v.clips || [] });
    if (o.replacedVideo) videos.push({ path: o.replacedVideo, clips: o.replacedClips || [] });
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

if (!onPath("ffmpeg")) fail("ffmpeg not found — keep the full video only and say so in the run notes");

let audio = true;
if (process.env.QA_CLIP_AUDIO === "off") { audio = false; notes.push("audio off: QA_CLIP_AUDIO=off"); }
else if (process.platform !== "darwin") { audio = false; notes.push(`audio off: needs macOS, this is ${process.platform}`); }
else if (!onPath("say")) { audio = false; notes.push("audio off: `say` not found on PATH"); }
const probe = onPath("ffprobe");
if (audio && !probe) notes.push("ffprobe not found: narration length is not checked");

const videos = inputs.flatMap(readVideos);
if (!videos.length) fail("no videos in the input — was video off (QA_VIDEO_DIR=off)?");

// Every clip needs a verdict before anything is cut.
const missing = videos.flatMap((v) => v.clips).filter((c) => !verdicts.has(c.id)).map((c) => c.id);
if (missing.length) fail(`no --verdict for: ${missing.join(", ")}`);

// Cut one case's slice of `video` into `dir`, with the title burned in and
// (when audio is on) the spoken verdict. Returns the clip's result entry;
// a failed cut carries `error` and no `audio`.
function cutClip(video, c, verdict, clipBase) {
  const clipPath = `${clipBase}.mp4`;
  const titleFile = `${clipBase}.txt`;
  // A text file avoids drawtext escaping of ':' and '\''.
  fs.writeFileSync(titleFile, c.label ? `${c.id} - ${c.label}` : c.id);
  const font = fs.existsSync(FONT) ? `fontfile=${FONT}:` : "";
  const vf = `drawtext=${font}textfile=${titleFile}:expansion=none:fontcolor=white:fontsize=28:box=1:boxcolor=black@0.6:boxborderw=8:x=(w-text_w)/2:y=h-text_h-30`;
  const entry = { id: c.id, verdict, path: clipPath, audio: false };
  try {
    const args = ["-loglevel", "error", "-y", "-ss", String(c.startSec), "-t", String(c.durationSec), "-i", video.path];
    if (audio) {
      const voice = `${clipBase}.aiff`;
      const spoken = `${c.id}: ${c.label ? `${c.label}. ` : ""}${SPOKEN[verdict]}`;
      execFileSync("say", ["-o", voice, spoken]);
      entry.narrationSec = probe ? durationSec(voice) : null;
      if (entry.narrationSec && entry.narrationSec > c.durationSec) {
        notes.push(`${c.id}: narration ${entry.narrationSec.toFixed(1)}s is longer than the clip ${c.durationSec}s — the end is cut`);
      }
      // -ss before the first -i moves only the video; apad + -shortest end at the video's end.
      args.push("-i", voice, "-map", "0:v", "-map", "1:a", "-vf", vf, "-af", "apad",
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac", "-shortest", clipPath);
    } else {
      args.push("-vf", vf, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-an", clipPath);
    }
    execFileSync("ffmpeg", args, { stdio: ["ignore", "ignore", "pipe"] });
    entry.audio = audio;
  } catch (e) {
    const msg = e.stderr?.toString().trim() || e.message;
    console.error(`${c.id}: ${msg}`);
    entry.error = msg.slice(0, 300);
  }
  return entry;
}

const results = [];
const clipBases = new Set();
for (const video of videos) {
  const dir = out ? path.resolve(out) : path.join(path.dirname(video.path), "clips");
  fs.mkdirSync(dir, { recursive: true });
  for (const c of video.clips) {
    const base = path.join(dir, `${c.id}-${slug(c.label || "")}`);
    let clipBase = base;
    for (let segment = 2; clipBases.has(clipBase); segment++) {
      clipBase = `${base}-${segment}`;
    }
    clipBases.add(clipBase);
    results.push(cutClip(video, c, verdicts.get(c.id), clipBase));
  }
}
const failed = results.filter((r) => r.error).length;

console.log(JSON.stringify({ ok: failed === 0, audio, clips: results, notes }));
process.exit(failed ? 1 : 0);
