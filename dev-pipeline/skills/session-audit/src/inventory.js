import { homedir } from 'node:os';
import { apiTurns, toolCalls, BYTES_PER_TOKEN } from './parser.js';

/**
 * Harness inventory: what the harness put into each session's context on its
 * own, before and beside the work — skill listings, MCP servers (their
 * deferred tool lines and their instructions), deferred built-in tools, agent
 * types, CLAUDE.md and memory files — and whether the session used any of it.
 *
 * The idea is TokenEconomizer's tool pruning (github.com/microsoft/
 * TokenEconomizer, `tokeneconomizer/toolprune/stage.py:190-194`, and
 * `trace/claude.py:366-381` for the `deferred_tools_delta` attachment): an
 * item that is loaded in session after session and never used is a cost with
 * no return. TokenEconomizer edits the agent's settings to drop it. This module
 * only reports; the person decides what to turn off.
 *
 * Read from `attachment` entries, metadata only (names and byte counts).
 *
 * NOT in the session log, so not measured: the system prompt, and the full
 * schemas of tools that load eagerly (Read, Bash, Edit, ... and any MCP tool
 * that is not deferred). A deferred tool shows only its listing line; its
 * schema enters the context when ToolSearch loads it, and that cost is in
 * ToolSearch's result bytes ("Tools by bytes").
 */

const HOME = homedir();
export const KINDS = ['skill', 'mcp-server', 'tool', 'agent', 'memory'];

const bytesOf = (s) => (typeof s === 'string' ? Buffer.byteLength(s) + 1 : 0);
const mcpServerOfTool = (name) => /^mcp__(.+?)__/.exec(name)?.[1] ?? null;
// MCP instruction blocks name the server as the user sees it (`claude.ai Context7`);
// its tools carry the wire form (`mcp__claude_ai_Context7__...`).
const wireName = (server) => String(server).replace(/[^A-Za-z0-9_-]/g, '_');

/**
 * Skill and slash-command uses in one session, by name → count: `Skill` tool
 * calls and `<command-name>` tags in user entries.
 */
export function sessionSkills(entries) {
  const counts = new Map();
  for (const e of entries) {
    const content = e.message?.content;
    if (e.type === 'assistant' && Array.isArray(content)) {
      for (const b of content) {
        if (b?.type === 'tool_use' && b.name === 'Skill' && typeof b.input?.skill === 'string') {
          counts.set(b.input.skill, (counts.get(b.input.skill) ?? 0) + 1);
        }
      }
    }
    if (e.type === 'user') {
      const text = typeof content === 'string' ? content
        : Array.isArray(content) ? content.map((b) => (typeof b?.text === 'string' ? b.text : '')).join(' ') : '';
      const m = text.match(/<command-name>\/?([\w:./-]+)<\/command-name>/);
      if (m) counts.set(m[1], (counts.get(m[1]) ?? 0) + 1);
    }
  }
  return counts;
}

/** Bytes per skill in a `skill_listing` content: each `- name: ...` line and its continuation lines. */
function skillLineBytes(content, names) {
  const out = new Map();
  const known = new Set(names);
  let current = null;
  for (const line of String(content ?? '').split('\n')) {
    const m = /^- (\S+):(?:\s|$)/.exec(line);
    if (m) current = known.has(m[1]) ? m[1] : null;
    if (current) out.set(current, (out.get(current) ?? 0) + bytesOf(line));
  }
  return out;
}

/** `plugin:skill` and `skill` name the same skill; so do `dir:skill` listings. */
const skillTail = (name) => name.split(':').pop();

/**
 * One session's inventory: `items` maps `kind\0name` → `{ kind, name, bytes, ts, used, tools? }`.
 * `used` is null for memory files: they are always read, and the question
 * for them is size, not use.
 */
export function sessionInventory(entries) {
  const items = new Map();
  const put = (kind, name, bytes, ts) => {
    const key = `${kind}\u0000${name}`;
    const it = items.get(key) ?? { kind, name, bytes: 0, ts: ts ?? null, used: false };
    it.bytes = Math.max(it.bytes, bytes);
    items.set(key, it);
    return it;
  };
  const servers = new Map(); // wire name → { lines bytes, instructions bytes, tools Set, ts }
  const server = (wire, ts) => {
    if (!servers.has(wire)) servers.set(wire, { lines: 0, instructions: 0, tools: new Set(), ts: ts ?? null });
    return servers.get(wire);
  };

  for (const e of entries) {
    const a = e.attachment;
    if (e.type !== 'attachment' || !a) continue;
    const ts = e.timestamp;
    if (a.type === 'skill_listing' && Array.isArray(a.names)) {
      const names = a.names.filter((n) => typeof n === 'string');
      const bytes = skillLineBytes(a.content, names);
      for (const n of names) put('skill', n, bytes.get(n) ?? 0, ts);
    } else if (a.type === 'deferred_tools_delta' && Array.isArray(a.addedNames)) {
      a.addedNames.forEach((n, i) => {
        if (typeof n !== 'string') return;
        const b = bytesOf(a.addedLines?.[i] ?? n);
        const wire = mcpServerOfTool(n);
        if (wire) { const s = server(wire, ts); s.lines += b; s.tools.add(n); } else put('tool', n, b, ts);
      });
    } else if (a.type === 'mcp_instructions_delta' && Array.isArray(a.addedNames)) {
      a.addedNames.forEach((n, i) => {
        if (typeof n === 'string') server(wireName(n), ts).instructions += bytesOf(a.addedBlocks?.[i]);
      });
    } else if (a.type === 'agent_listing_delta' && Array.isArray(a.addedTypes)) {
      a.addedTypes.forEach((n, i) => {
        if (typeof n === 'string') put('agent', n, bytesOf(a.addedLines?.[i] ?? n), ts);
      });
    } else if (a.type === 'instructions' && Array.isArray(a.files)) {
      for (const f of a.files) {
        if (typeof f?.path === 'string') put('memory', f.path.replace(HOME, '~'), bytesOf(f.content), ts).used = null;
      }
    } else if (a.type === 'nested_memory' && typeof a.path === 'string') {
      put('memory', a.path.replace(HOME, '~'), bytesOf(a.content?.content), ts).used = null;
    }
  }
  for (const [wire, s] of servers) {
    const it = put('mcp-server', wire, s.lines + s.instructions, s.ts);
    it.tools = s.tools;
  }

  const calls = toolCalls(entries);
  const usedTools = new Set(calls.map((c) => c.name));
  const usedSkills = new Set(Array.from(sessionSkills(entries).keys(), skillTail));
  const usedAgents = new Set(calls
    .filter((c) => (c.name === 'Agent' || c.name === 'Task') && typeof c.input?.subagent_type === 'string')
    .map((c) => c.input.subagent_type));
  const serverTools = new Map();
  for (const tool of usedTools) {
    const serverName = mcpServerOfTool(tool);
    if (!serverName) continue;
    if (!serverTools.has(serverName)) serverTools.set(serverName, new Set());
    serverTools.get(serverName).add(tool);
  }
  for (const it of items.values()) {
    if (it.kind === 'skill') it.used = usedSkills.has(skillTail(it.name));
    else if (it.kind === 'tool') it.used = usedTools.has(it.name);
    else if (it.kind === 'agent') it.used = usedAgents.has(it.name);
    else if (it.kind === 'mcp-server') {
      it.toolsUsed = serverTools.get(it.name);
      it.used = it.toolsUsed !== undefined;
    }
  }
  return items;
}

/**
 * What carrying `bytes` from time `ts` costs for the rest of the session, in
 * input-token equivalents: written to the cache once, then read on every later
 * API turn. A floor: a TTL expiry rewrites it again, and that is counted under
 * CACHE_TTL_EXPIRY, not here.
 */
function carryTokens(bytes, ts, turnTimes, P) {
  const t = Date.parse(ts) || 0;
  let lo = 0;
  let hi = turnTimes.length;
  while (lo < hi) {
    const mid = Math.floor((lo + hi) / 2);
    if (turnTimes[mid] <= t) lo = mid + 1;
    else hi = mid;
  }
  const later = turnTimes.length - lo;
  return (bytes / BYTES_PER_TOKEN) * (P.write + P.read * Math.max(0, later - 1));
}

/** Accumulates `sessionInventory` across an audit. `add` once per session; `snapshot` at the end. */
export class InventoryLedger {
  constructor() {
    this.items = new Map();
    this.sources = Object.fromEntries(KINDS.map((k) => [k, { sessions: 0, bytes: 0, carryTokens: 0, carryUsd: 0 }]));
  }

  add({ project, entries, price, rate }) {
    const turnTimes = apiTurns(entries).map((turn) => Date.parse(turn.timestamp) || 0);
    const seenKinds = new Set();
    for (const it of sessionInventory(entries).values()) {
      const carry = carryTokens(it.bytes, it.ts, turnTimes, price);
      const usd = rate === null || rate === undefined ? 0 : carry * rate;
      const src = this.sources[it.kind];
      if (!seenKinds.has(it.kind)) { src.sessions++; seenKinds.add(it.kind); }
      src.bytes += it.bytes; src.carryTokens += carry; src.carryUsd += usd;

      const key = `${it.kind}\u0000${it.name}`;
      const agg = this.items.get(key) ?? {
        kind: it.kind, name: it.name, sessionsListed: 0, sessionsUsed: 0, bytes: 0,
        carryTokens: 0, carryUsd: 0, unusedCarryTokens: 0, unusedCarryUsd: 0,
        projects: Object.create(null), toolsListed: new Set(), toolsUsed: new Set(),
      };
      agg.sessionsListed++; agg.bytes += it.bytes; agg.carryTokens += carry; agg.carryUsd += usd;
      if (it.used) agg.sessionsUsed++;
      if (it.used === false) { agg.unusedCarryTokens += carry; agg.unusedCarryUsd += usd; }
      const p = (agg.projects[project] ??= { listed: 0, used: 0 });
      p.listed++; if (it.used) p.used++;
      for (const n of it.tools ?? []) agg.toolsListed.add(n);
      for (const n of it.toolsUsed ?? []) agg.toolsUsed.add(n);
      this.items.set(key, agg);
    }
  }

  /** JSON-ready totals by kind and per-item rows, unused carry cost first. */
  snapshot() {
    const round = (x) => Math.round(x);
    const items = [...this.items.values()].map((a) => ({
      kind: a.kind, name: a.name, sessionsListed: a.sessionsListed,
      sessionsUsed: a.kind === 'memory' ? null : a.sessionsUsed,
      avgBytes: round(a.bytes / a.sessionsListed),
      carryTokens: round(a.carryTokens), carryUsd: Number(a.carryUsd.toFixed(4)),
      unusedCarryTokens: round(a.unusedCarryTokens), unusedCarryUsd: Number(a.unusedCarryUsd.toFixed(4)),
      projects: a.projects,
      ...(a.kind === 'mcp-server' ? { toolsListed: a.toolsListed.size, toolsUsed: a.toolsUsed.size } : {}),
    })).sort((x, y) => y.unusedCarryTokens - x.unusedCarryTokens || y.carryTokens - x.carryTokens);
    const sources = Object.fromEntries(Object.entries(this.sources).map(([k, v]) => [k, {
      sessions: v.sessions, avgBytes: v.sessions ? round(v.bytes / v.sessions) : 0,
      carryTokens: round(v.carryTokens), carryUsd: Number(v.carryUsd.toFixed(4)),
    }]));
    return { sources, items };
  }
}
