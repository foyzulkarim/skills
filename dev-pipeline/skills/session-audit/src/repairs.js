import { homedir } from 'node:os';
import { toolCalls, toolResults } from './parser.js';
import { errorClass, notFoundName, hookBlock, FORM_ERRORS, PAIRABLE_ERRORS } from './errors.js';
import { attemptCoster } from './rules.js';

export const REPAIRS_FORMAT = 2;

/**
 * Repeated repairs: a Bash command spelled one way fails with a form error
 * (command not found, module not found, script not found, permission denied,
 * usage error), and later in the same session a different spelling of the same
 * tool works (`pytest` → `python -m pytest`, `tsc` → `npx tsc`). When the same
 * failure comes back across sessions of one project, the project keeps paying
 * to rediscover one fact. That fact belongs in the project's CLAUDE.md.
 *
 * After TokenEconomizer's micro-skills (github.com/microsoft/TokenEconomizer,
 * `tokeneconomizer/microskills/observe.py` and `envfacts.py:355-396`),
 * re-implemented and simplified: no intent classifier, no cwd tracking, no
 * promotion or retirement. This module only counts and reports; it injects
 * nothing.
 *
 * ## Content exception (approved by the skill owner, 2026-11-17)
 *
 * Rows carry command FORMS: the executable plus at most two subcommand words,
 * home directory shown as `~`, no arguments, no paths after the executable.
 * A row cannot name a fact without them. Everything else stays metadata-only.
 */

const HOME = homedir();
const WRAPPERS = new Set(['sudo', 'env', 'time', 'nohup', 'exec', 'command', 'nice']);
// Segments that only move around or look: never the tool that failed.
const SKIP = new Set(['cd', 'pushd', 'popd', 'export', 'unset', 'set', 'source', '.', 'echo', 'printf',
  'true', 'false', ':', 'pwd', 'sleep', 'ls', 'cat', 'head', 'tail', 'wc', 'which', 'type', 'test', '[', 'exit']);
const ONE_WORD = new Set(['npx', 'bunx', 'pnpx', 'go', 'cargo', 'dotnet', 'make', 'docker', 'gh', 'git', 'kubectl', 'brew', 'pip', 'pip3']);
const RUNNERS = new Set(['npm', 'pnpm', 'yarn', 'bun', 'uv', 'poetry', 'pipenv', 'hatch', 'pdm']);
const RUN_WORDS = new Set(['run', 'exec', 'dlx', 'x']);
const INTERPRETER = /^(python(\d(\.\d+)?)?|node|ruby|perl)$/;

/** Split a command into segments on `&& || ; |` and newlines, outside quotes. A heredoc body is dropped. */
export function splitSegments(command) {
  let cmd = String(command ?? '');
  const heredoc = cmd.search(/<<-?\s*['"]?\w+/);
  const bodyStart = heredoc >= 0 ? cmd.indexOf('\n', heredoc) : -1;
  if (bodyStart >= 0) cmd = cmd.slice(0, bodyStart);
  const out = [];
  let cur = '', quote = null;
  for (let i = 0; i < cmd.length; i++) {
    const ch = cmd[i];
    if (ch === '\\' && quote !== "'" && i + 1 < cmd.length) {
      cur += ch + cmd[++i];
      continue;
    }
    if (quote) { cur += ch; if (ch === quote) quote = null; continue; }
    if (ch === '"' || ch === "'") { quote = ch; cur += ch; continue; }
    const two = cmd.slice(i, i + 2);
    if (two === '&&' || two === '||') { out.push(cur); cur = ''; i++; continue; }
    if (ch === ';' || ch === '|' || ch === '\n') { out.push(cur); cur = ''; continue; }
    cur += ch;
  }
  out.push(cur);
  return out.map((s) => s.trim()).filter(Boolean);
}

// Shell words: a quoted part stays inside its word, so `Q="node a.mjs"` is one
// word (an assignment), not `Q="node` and `a.mjs"`.
const words = (seg) => seg.match(/(?:[^\s"']+|"[^"]*"|'[^']*')+/g) ?? [];
const basename = (w) => w.replace(/\/+$/, '').split('/').pop();
// Only skip options with known argument counts for this command.
const VALUE_FLAGS = new Map([
  ['git', ['-C', '-c', '--git-dir', '--work-tree']], ['make', ['-C']],
  ['npm', ['--prefix']], ['pnpm', ['-C', '--dir', '--filter']],
  ['yarn', ['--cwd']], ['kubectl', ['--context', '--namespace', '-n']],
  ['sudo', ['--user', '-u', '--group', '-g']], ['env', ['--unset', '-u']],
]);
const SWITCH_FLAGS = new Map([
  ['npx', ['--yes', '-y', '--no-install']], ['bunx', ['--bun']],
  ['git', ['--no-pager', '--paginate', '-p']], ['uv', ['--no-project', '--no-sync']],
  ['sudo', ['-n', '-E', '-H', '--non-interactive']], ['env', ['-i', '--ignore-environment']],
]);
// A form word is a plain tool or subcommand name. A value (`--token abc`, a URL,
// a word from a substitution) is not a name: it ends the form.
const NAME = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,39}$/;
// A subcommand word may also have `:` (`npm run build:css`). A URL still fails: it has `/`.
const SUB = /^[A-Za-z0-9][A-Za-z0-9._:+-]{0,39}$/;
// Executable: the same name on the base name; the directories before it use plain path characters only.
const EXE_DIRS = /^[A-Za-z0-9._+~/-]*$/;
function skipOptions(ws, i, command) {
  while (ws[i]?.startsWith('-')) {
    const arg = ws[i++];
    if (arg === '--') return i;
    const eq = arg.indexOf('=');
    const flag = eq === -1 ? arg : arg.slice(0, eq);
    if (VALUE_FLAGS.get(command)?.includes(flag)) {
      if (eq === -1) i++;
    } else if (!SWITCH_FLAGS.get(command)?.includes(arg)) {
      return -1;
    }
  }
  return i;
}

function nextWord(ws, i, command) {
  const j = skipOptions(ws, i, command);
  return SUB.test(ws[j] ?? '') ? j : -1;
}

/**
 * The form of one segment: the executable and the words that choose the tool,
 * nothing else. `VAR=1 python3 -m pytest -x tests/` → `python3 -m pytest`;
 * `npm run lint -- --fix` → `npm run lint`; `npx tsc --noEmit` → `npx tsc`.
 * Null for a segment that only looks or moves (`cd`, `ls`, `echo`).
 */
export function formOf(segment) {
  const ws = words(segment);
  let i = 0;
  while (i < ws.length && /^[A-Za-z_][A-Za-z0-9_]*=/.test(ws[i])) i++;
  while (i < ws.length && WRAPPERS.has(ws[i])) {
    i = skipOptions(ws, i + 1, ws[i]);
    if (i < 0) return null;
    while (i < ws.length && /^[A-Za-z_][A-Za-z0-9_]*=/.test(ws[i])) i++;
  }
  if (ws[i] === 'timeout') {
    i = skipOptions(ws, i + 1, 'timeout');
    if (i < 0 || !/^\d+(\.\d+)?[smhd]?$/.test(ws[i] ?? '')) return null;
    i++;
  }
  if (i >= ws.length) return null;
  const exe = ws[i].replace(HOME, '~');
  const base = basename(exe);
  // A subshell, a quoted string or a variable (`$Q`) is not an executable name.
  if (SKIP.has(base) || /^[("'{$]/.test(exe)) return null;
  // Nor is a word that is not a plain name (a leftover of a substitution: `SYNTHETIC-SUBST-VALUE)`).
  if (!NAME.test(base) || !EXE_DIRS.test(exe)) return null;
  const form = [exe];
  if (INTERPRETER.test(base)) {
    if (base.startsWith('python') && ws[i + 1] === '-m' && NAME.test(ws[i + 2] ?? '')) form.push('-m', ws[i + 2]);
  } else if (ONE_WORD.has(base)) {
    const j = nextWord(ws, i + 1, base);
    if (j > 0) form.push(ws[j]);
  } else if (RUNNERS.has(base)) {
    const j = nextWord(ws, i + 1, base);
    if (j > 0) {
      form.push(ws[j]);
      if (RUN_WORDS.has(ws[j])) {
        const k = nextWord(ws, j + 1, base);
        if (k > 0) form.push(ws[k]);
      }
    }
  }
  return form.join(' ');
}

/**
 * The tool a form runs, for pairing a failure with its repair: the last word,
 * as a basename, with every Python spelling folded to `python`. `pytest`,
 * `python -m pytest` and `uv run pytest` share `pytest`; `tsc`, `npx tsc` and
 * `./node_modules/.bin/tsc` share `tsc`; `python` and `python3` share `python`.
 */
export function coreOf(form) {
  const last = basename(form.split(' ').pop());
  return INTERPRETER.test(last) && last.startsWith('python') ? 'python' : last;
}

/**
 * Which segment a failure belongs to: the one whose executable the "not found"
 * line names, else the last segment that has a form.
 */
function failingForm(forms, text) {
  const named = notFoundName(text);
  if (named) {
    const hit = forms.find((f) => basename(f.split(' ')[0]) === basename(named));
    if (hit) return hit;
  }
  return forms.at(-1) ?? null;
}

/**
 * One session's failures, repairs and successes. Returns
 * `{ failures: [{ form, cls, callId }], repairs: [{ form, cls, fix }], worked: Set<form> }`.
 * A failure is repaired by the first later successful call that runs the same
 * core tool under a different form; `usage_error` is never paired (FORM_ERRORS).
 */
export function sessionRepairs(entries) {
  const results = new Map(toolResults(entries).map((r) => [r.toolUseId, r]));
  const failures = [], repairs = [], worked = new Set();
  const open = new Map();
  for (const c of toolCalls(entries)) {
    if (c.name !== 'Bash') continue;
    const r = results.get(c.id);
    if (!r) continue;
    const forms = splitSegments(c.input?.command).map(formOf).filter(Boolean);
    if (!forms.length) continue;
    if (r.isError) {
      const cls = errorClass(r.errorHead);
      if (!FORM_ERRORS.has(cls)) continue;
      const form = failingForm(forms, r.errorHead);
      if (!form) continue;
      const f = { form, cls, callId: c.id };
      failures.push(f);
      if (PAIRABLE_ERRORS.has(cls)) {
        const core = coreOf(form);
        if (!open.has(core)) open.set(core, new Map());
        const byForm = open.get(core);
        if (!byForm.has(form)) byForm.set(form, []);
        byForm.get(form).push({ failure: f, order: failures.length });
      }
      continue;
    }
    const repaired = [];
    for (const fix of forms) {
      worked.add(fix);
      const core = coreOf(fix);
      const byForm = open.get(core);
      if (!byForm || (byForm.size === 1 && byForm.has(fix))) continue;
      for (const [form, rows] of byForm) {
        if (form === fix) continue;
        for (const row of rows) repaired.push({ ...row, fix });
        byForm.delete(form);
      }
      if (byForm.size === 0) open.delete(core);
    }
    repaired.sort((a, b) => b.order - a.order);
    for (const { failure, fix } of repaired) repairs.push({ form: failure.form, cls: failure.cls, fix });
  }
  return { failures, repairs, worked };
}

/**
 * Tool calls a PreToolUse hook refused in one session: `[{ tool, hook, reason, callId }]`.
 * Any tool, not only Bash. The reason is an opaque fingerprint (src/errors.js).
 */
export function sessionBlocks(entries) {
  const out = [];
  for (const r of toolResults(entries)) {
    if (!r.isError) continue;
    const b = hookBlock(r.errorHead);
    if (b) out.push({ ...b, callId: r.toolUseId });
  }
  return out;
}

/**
 * Accumulates `sessionRepairs` and `sessionBlocks` across an audit, keyed by
 * project. `add` once per session; `snapshot` at the end.
 */
export class RepairLedger {
  constructor() {
    this.byKey = new Map();
    this.worked = new Map(); // project + form → sessions where it ran without error
    this.blocks = new Map(); // project + tool + hook + reason → row
  }

  add({ project, sessionId, entries, price, rate }) {
    const { failures, repairs, worked } = sessionRepairs(entries);
    for (const form of worked) {
      const key = `${project}\u0000${form}`;
      if (!this.worked.has(key)) this.worked.set(key, new Set());
      this.worked.get(key).add(sessionId);
    }
    // Cost of the failed attempts: the API turn that issued each failing call.
    // A floor: the reasoning after the failure is not counted (thinking is unmeasured).
    const failureCost = attemptCoster(entries, price);
    const bySessionKey = new Map();
    for (const f of failures) {
      const key = `${project}\u0000${f.form}\u0000${f.cls}`;
      if (!bySessionKey.has(key)) bySessionKey.set(key, { f, ids: [] });
      bySessionKey.get(key).ids.push(f.callId);
    }
    for (const [key, { f, ids }] of bySessionKey) {
      const row = this.#row(key, project, f);
      row.sessions.add(sessionId);
      row.failures += ids.length;
      const cost = failureCost(ids);
      row.estWasteTokens += cost;
      if (rate !== null && rate !== undefined) row.wasteUsd += cost * rate;
    }
    for (const r of repairs) {
      const row = this.byKey.get(`${project}\u0000${r.form}\u0000${r.cls}`);
      if (!row) continue;
      if (!row.fixes.has(r.fix)) row.fixes.set(r.fix, new Set());
      row.fixes.get(r.fix).add(sessionId);
    }
    const blockIds = new Map();
    for (const b of sessionBlocks(entries)) {
      const key = `${project}\u0000${b.tool}\u0000${b.hook}\u0000${b.reason}`;
      if (!this.blocks.has(key)) {
        this.blocks.set(key, { project, tool: b.tool, hook: b.hook, reason: b.reason,
          sessions: new Set(), calls: 0, estWasteTokens: 0, wasteUsd: 0 });
      }
      if (!blockIds.has(key)) blockIds.set(key, []);
      blockIds.get(key).push(b.callId);
    }
    for (const [key, ids] of blockIds) {
      const row = this.blocks.get(key);
      const cost = failureCost(ids);
      row.sessions.add(sessionId);
      row.calls += ids.length;
      row.estWasteTokens += cost;
      if (rate !== null && rate !== undefined) row.wasteUsd += cost * rate;
    }
  }

  #row(key, project, f) {
    if (!this.byKey.has(key)) {
      this.byKey.set(key, {
        project, form: f.form, errorClass: f.cls, sessions: new Set(), failures: 0,
        fixes: new Map(), estWasteTokens: 0, wasteUsd: 0,
      });
    }
    return this.byKey.get(key);
  }

  /** Rows shown from `minSessions` sessions; the best fix is the one seen in the most sessions. */
  rows({ minSessions, confirmSessions }) {
    const out = [];
    for (const row of this.byKey.values()) {
      if (row.sessions.size < minSessions) continue;
      const [fix, fixSessions] = [...row.fixes].sort((a, b) => b[1].size - a[1].size)[0] ?? [null, new Set()];
      out.push({
        project: row.project, form: row.form, errorClass: row.errorClass,
        sessions: row.sessions.size, failures: row.failures,
        fix, fixSessions: fixSessions.size,
        status: fix && fixSessions.size >= confirmSessions ? 'confirmed' : fix ? 'candidate' : 'no fix seen',
        // Sessions where this same form ran without error: the fact depends on
        // something (cwd, an activated env), and the report must say so.
        workedSessions: this.worked.get(`${row.project}\u0000${row.form}`)?.size ?? 0,
        estWasteTokens: Math.round(row.estWasteTokens),
        wasteUsd: Number(row.wasteUsd.toFixed(4)),
        sessionIds: [...row.sessions].slice(0, 5),
      });
    }
    return out.sort((a, b) => b.sessions - a.sessions || b.estWasteTokens - a.estWasteTokens);
  }

  /** Hook refusals seen in `minSessions` sessions of one project, most sessions first. */
  blockedRows({ minSessions }) {
    return [...this.blocks.values()]
      .filter((r) => r.sessions.size >= minSessions)
      .map((r) => ({
        project: r.project, tool: r.tool, hook: r.hook, reason: r.reason,
        sessions: r.sessions.size, calls: r.calls,
        estWasteTokens: Math.round(r.estWasteTokens), wasteUsd: Number(r.wasteUsd.toFixed(4)),
        sessionIds: [...r.sessions].slice(0, 5),
      }))
      .sort((a, b) => b.sessions - a.sessions || b.calls - a.calls);
  }

  /** The `repairs.json` artifact. */
  snapshot({ minSessions, confirmSessions }) {
    return { format: REPAIRS_FORMAT, repairs: this.rows({ minSessions, confirmSessions }), blocked: this.blockedRows({ minSessions }) };
  }
}
