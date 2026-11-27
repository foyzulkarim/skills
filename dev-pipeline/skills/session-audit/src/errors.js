import { createHash } from 'node:crypto';

/**
 * Failure classification over an errored tool result's head text.
 *
 * Both ideas come from TokenEconomizer (github.com/microsoft/TokenEconomizer,
 * read 2026-11-17 at commit fb85398), re-implemented here, not imported:
 *   - the failure signature: `tokeneconomizer/loopguard/state.py` (`ERR_RE`,
 *     `_failure_sig`, lines 20-28 and 124-138);
 *   - the error classes: `tokeneconomizer/microskills/observe.py`
 *     (`ERROR_CLASSES`, `_NOT_FOUND_NAME_RE`, `FORM_ERRORS`, lines 124-148).
 *
 * Neither function returns text from the result: a signature is a hash, a class
 * is a fixed name. That keeps findings metadata-only (invariant 1).
 */

// The first line that looks like a failure. Python's ERR_RE is one pattern with
// an inline case-sensitive group (`(?-i:...)`); JavaScript has no inline flags,
// so the case-sensitive Go/TAP part is a second pattern.
const ERR_LINE_I = new RegExp([
  'Traceback \\(most recent call last\\)', '\\b\\w*Error\\b', '\\bFAILED\\b', '\\bassert\\b',
  'Exception', 'errors during collection',
  '^# fail [1-9]', '^not ok \\d', '\\b[1-9]\\d* (?:failing|failures?)\\b', 'Failures: [1-9]',
].join('|'), 'i');
const ERR_LINE_CS = /^(?:--- FAIL: |FAIL\t|FAIL$)/;

/** Lines scanned for the failure line; a head is at most ERROR_HEAD_BYTES. */
const MAX_LINES = 200;

/**
 * A short hash of the first failing line, with numbers, hex addresses and
 * paths removed, so two attempts that fail the same way hash the same even
 * when the command, the line number or the temp path changed. Null when no
 * line looks like a failure (a `grep` that found nothing exits 1 with no
 * error line, and is not a failure loop).
 */
export function failureSignature(text) {
  if (!text) return null;
  const lines = text.split('\n', MAX_LINES);
  const first = lines.find((ln) => ERR_LINE_I.test(ln) || ERR_LINE_CS.test(ln));
  if (first === undefined) return null;
  const norm = first.replace(/0x[0-9a-f]+|\d+|\/\S+/gi, '').trim();
  return createHash('md5').update(norm).digest('hex').slice(0, 10);
}

/** First match wins, as in observe.py. Network classes are kept so they are not misread as form errors. */
const ERROR_CLASSES = [
  ['module_missing', /ModuleNotFoundError|No module named|Cannot find module|ERR_MODULE_NOT_FOUND/i],
  // zsh's `eval` reports a quoted command line it cannot run as a missing file:
  // `(eval):1: no such file or directory: node scripts/qa.mjs`. Not in observe.py.
  ['command_missing', /command not found|: not found\b|is not recognized|^\(eval\):\d+: no such file or directory: /im],
  ['script_missing', /can't open file .*No such file or directory/i],
  ['permission_denied', /Permission denied|EACCES/i],
  ['usage_error', /^usage:|unrecognized arguments|no such option|error: argument|unknown option/im],
  ['connection_refused', /Connection refused|Failed to connect to|couldn't connect to|Could not connect|ECONNREFUSED/i],
  ['name_resolution', /Could not resolve host|Temporary failure in name resolution|Name or service not known|getaddrinfo|nodename nor servname|ENOTFOUND/i],
  ['unreachable', /Network is unreachable|No route to host|Connection timed out|Operation timed out|timed out after|ETIMEDOUT/i],
];

/**
 * Classes where the command's spelling is what failed (the wrong executable,
 * a missing module, a missing script): a different spelling can repair them.
 * `usage_error` is a form error too, but its repair is in the arguments, which
 * a command form leaves out, so it is counted and never paired with a fix.
 */
export const FORM_ERRORS = new Set(['module_missing', 'command_missing', 'script_missing', 'usage_error', 'permission_denied']);
export const PAIRABLE_ERRORS = new Set(['module_missing', 'command_missing', 'script_missing', 'permission_denied']);

/** The error class of a failed result's text, or null. */
export function errorClass(text) {
  if (!text) return null;
  for (const [name, re] of ERROR_CLASSES) if (re.test(text)) return name;
  return null;
}

const NOT_FOUND_NAME = /([^\s:'"]+):\s+(?:command\s+)?not found\b(?!:)|command not found:\s+(\S+)|'([^']+)' is not recognized|^\(eval\):\d+: no such file or directory: (\S+)/im;

/**
 * The executable a "not found" line names: `bash: ruff: command not found`,
 * `/bin/sh: 1: ruff: not found`, `zsh: command not found: ruff`,
 * `(eval):1: no such file or directory: node scripts/x.mjs` (→ `node`). Null otherwise.
 */
export function notFoundName(text) {
  const m = NOT_FOUND_NAME.exec(text ?? '');
  return m ? (m[1] ?? m[2] ?? m[3] ?? m[4] ?? null) : null;
}

const HOOK_BLOCK = /PreToolUse:(\S+) hook error: \[([^\]]+)\]: BLOCKED: ([^\n]*)/;

/**
 * A tool call that a PreToolUse hook refused: `{ tool, hook, reason }`, or null.
 * Not in TokenEconomizer. Every refused call costs one API turn and changes
 * nothing, so a reason that repeats across sessions is a fact the project's
 * CLAUDE.md should state ("do not use `$(...)` in Bash").
 *
 * `hook` is the script's file name. `reason` is the hook's own message cut at
 * its first `(`, `.` or `:`, with quoted values replaced by `<x>`, so a host
 * or a path in the message does not reach an artifact (invariant 1).
 */
export function hookBlock(text) {
  const m = HOOK_BLOCK.exec(text ?? '');
  if (!m) return null;
  const hook = m[2].trim().split(/\s+/).pop().split('/').pop();
  const reason = m[3]
    .replace(/'[^']*'|"[^"]*"|`[^`]*`/g, '<x>')
    .split(/[(.:]/)[0]
    .trim()
    .slice(0, 80);
  return { tool: m[1], hook, reason };
}
