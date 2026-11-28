import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';

/**
 * L0 parsing.
 * The JSONL format is undocumented and version-dependent: parse tolerantly,
 * treat every field as optional, never throw on a bad line.
 */

export function parseLines(text) {
  const entries = [];
  for (const line of text.split('\n')) {
    const trimmed = line.trim();
    if (!trimmed) continue;
    try {
      const e = JSON.parse(trimmed);
      if (e && typeof e === 'object') entries.push(e);
    } catch {
      // malformed line — skip
    }
  }
  return entries;
}

export function parseSessionFile(path) {
  return parseLines(readFileSync(path, 'utf8'));
}

export function usageOf(entry) {
  return entry?.message?.usage ?? null;
}

/** Total context processed by one API call (all three input components). */
export function totalContext(usage) {
  return (
    (usage?.input_tokens ?? 0) +
    (usage?.cache_read_input_tokens ?? 0) +
    (usage?.cache_creation_input_tokens ?? 0)
  );
}

const requestKey = (entry) => entry.requestId ?? entry.message?.id ?? entry.uuid;

/**
 * One record per API request, deduped by requestId (invariant 4).
 * Last occurrence wins. Returned sorted by timestamp so turn
 * ordinals are usable for prefix-persistence weighting.
 */
export function apiTurns(entries) {
  const byRequest = new Map();
  for (const e of entries) {
    if (e.type !== 'assistant') continue;
    const usage = usageOf(e);
    if (!usage) continue;
    byRequest.set(requestKey(e) ?? e, e);
  }
  return [...byRequest.values()]
    .map((e) => ({
      requestId: e.requestId ?? e.message?.id ?? null,
      uuid: e.uuid ?? null,
      timestamp: e.timestamp ?? null,
      model: e.message?.model ?? null,
      usage: usageOf(e),
    }))
    .sort((a, b) => (Date.parse(a.timestamp) || 0) - (Date.parse(b.timestamp) || 0));
}

/** All tool_use blocks, deduped by block id, in file order. */
export function toolCalls(entries) {
  const seen = new Set();
  const calls = [];
  for (const e of entries) {
    if (e.type !== 'assistant') continue;
    const content = e.message?.content;
    if (!Array.isArray(content)) continue;
    for (const block of content) {
      if (block?.type !== 'tool_use' || !block.id || seen.has(block.id)) continue;
      seen.add(block.id);
      calls.push({
        id: block.id,
        name: block.name ?? '?',
        input: block.input ?? {},
        timestamp: e.timestamp ?? null,
        uuid: e.uuid ?? null,
      });
    }
  }
  return calls;
}

/**
 * Bytes of an errored result's text kept in memory for the rules that classify
 * a failure (FAILURE_LOOP's signature, the repeated-repair error class). It is
 * read by `src/errors.js` and never written to an artifact: findings carry a
 * hash or a class name, not the text (invariant 1).
 */
export const ERROR_HEAD_BYTES = 4000;

/** All tool_result blocks from user entries, deduped by tool_use_id. */
export function toolResults(entries) {
  const seen = new Set();
  const results = [];
  for (const e of entries) {
    if (e.type !== 'user') continue;
    const content = e.message?.content;
    if (!Array.isArray(content)) continue;
    for (const block of content) {
      if (block?.type !== 'tool_result' || !block.tool_use_id || seen.has(block.tool_use_id)) continue;
      seen.add(block.tool_use_id);
      const isError = block.is_error === true;
      results.push({
        toolUseId: block.tool_use_id,
        isError,
        bytes: contentBytes(block.content),
        timestamp: e.timestamp ?? null,
        errorHead: isError ? contentText(block.content).slice(0, ERROR_HEAD_BYTES) : null,
      });
    }
  }
  return results;
}

/** Plain text of a content field: a string, or the text blocks of an array. */
export function contentText(content) {
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return '';
  return content.map((b) => (typeof b?.text === 'string' ? b.text : '')).join('\n');
}

/**
 * True for a user entry that a person typed (or a slash command sent): the
 * start of a prompt-turn. Tool results, meta entries (caveats, reminders) and
 * sidechain entries are not prompts.
 */
export function isPrompt(e) {
  if (e?.type !== 'user' || e.isMeta || e.isSidechain || e.toolUseResult !== undefined) return false;
  const c = e.message?.content;
  if (typeof c === 'string') return c.trim().length > 0;
  if (!Array.isArray(c) || c.some((b) => b?.type === 'tool_result')) return false;
  return c.some((b) => b?.type === 'text' && typeof b.text === 'string' && b.text.trim().length > 0);
}

/**
 * Prompt-turns: the agent's work on one prompt, from that prompt to the next.
 * Returns `[{ index, uuid, timestamp, callIds }]` in file order; `uuid` is the
 * prompt entry's (null for tool calls before the first prompt, as in a resumed
 * session). Tool calls are deduped by block id, as in `toolCalls`.
 */
export function promptTurns(entries) {
  const turns = [];
  const seen = new Set();
  let current = null;
  for (const e of entries) {
    if (isPrompt(e)) {
      current = { index: turns.length, uuid: e.uuid ?? null, timestamp: e.timestamp ?? null, callIds: [] };
      turns.push(current);
      continue;
    }
    if (e.type !== 'assistant' || !Array.isArray(e.message?.content)) continue;
    for (const block of e.message.content) {
      if (block?.type !== 'tool_use' || !block.id || seen.has(block.id)) continue;
      seen.add(block.id);
      if (!current) {
        current = { index: 0, uuid: null, timestamp: e.timestamp ?? null, callIds: [] };
        turns.push(current);
      }
      current.callIds.push(block.id);
    }
  }
  return turns;
}

/**
 * The API request that issued each tool call: tool_use block id → requestId.
 * A call's assistant entry is one of several that share a requestId, so the
 * usage of the call's turn is found through the id, not the entry.
 */
export function callRequests(entries) {
  const out = new Map();
  for (const e of entries) {
    if (e.type !== 'assistant' || !Array.isArray(e.message?.content)) continue;
    const req = requestKey(e);
    for (const block of e.message.content) {
      if (block?.type === 'tool_use' && block.id && !out.has(block.id)) out.set(block.id, req);
    }
  }
  return out;
}

export const BYTES_PER_TOKEN = 4;
const IMAGE_TOKEN_CAP = 1600;      // API downsizes; ~1600 tokens max per image
const IMAGE_TOKEN_FALLBACK = 1000; // when dimensions can't be read

/**
 * Content size in text-byte equivalents. Image blocks are converted via the
 * estimate tokens ≈ (w×h)/750, expressed as bytes (tokens × 4) so
 * downstream bytes→tokens math stays uniform. (Fixes: image blocks were
 * previously counted as 0.)
 */
export function contentBytes(content) {
  if (typeof content === 'string') return Buffer.byteLength(content);
  if (!Array.isArray(content)) return 0;
  let n = 0;
  for (const b of content) {
    if (typeof b?.text === 'string') n += Buffer.byteLength(b.text);
    else if (b?.type === 'image') n += imageTokens(b) * BYTES_PER_TOKEN;
  }
  return n;
}

function imageTokens(block) {
  const src = block?.source;
  if (src?.type !== 'base64' || typeof src.data !== 'string') return IMAGE_TOKEN_FALLBACK;
  const dims = pngDims(src.data);
  if (!dims) return IMAGE_TOKEN_FALLBACK;
  return Math.min(IMAGE_TOKEN_CAP, Math.ceil((dims.w * dims.h) / 750));
}

/** Read width/height from a base64 PNG header; null for non-PNG. */
function pngDims(b64) {
  try {
    const head = Buffer.from(b64.slice(0, 48), 'base64');
    if (head.length < 24 || head.readUInt32BE(0) !== 0x89504e47) return null;
    return { w: head.readUInt32BE(16), h: head.readUInt32BE(20) };
  } catch {
    return null;
  }
}

/**
 * Normalized hash of a tool invocation (param_hash): identical
 * hash = mechanically duplicate call. Normalization keeps only the
 * cost-relevant parts of the input.
 */
const NORMALIZERS = {
  // A range (offset/limit, or PDF pages) is part of the input: chunks of one
  // file are different reads. A Read without a range keeps its old hash.
  Read: (i) => (i.offset == null && i.limit == null && i.pages == null
    ? (i.file_path ?? '')
    : [i.file_path, i.offset, i.limit, i.pages].map((v) => v ?? '').join('\u0000')),
  Bash: (i) => (i.command ?? '').trim(),
  Grep: (i) => [i.pattern, i.path, i.glob, i.output_mode].map((v) => v ?? '').join(''),
  Glob: (i) => [i.pattern, i.path].map((v) => v ?? '').join(''),
};

export function paramHash(name, input) {
  const normalize = NORMALIZERS[name];
  let norm;
  try {
    norm = normalize ? normalize(input ?? {}) : JSON.stringify(input ?? {});
  } catch {
    norm = '';
  }
  return createHash('sha1').update(`${name}${norm}`).digest('hex').slice(0, 12);
}
