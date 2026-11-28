import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, utimesSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { InventoryLedger, sessionInventory } from '../src/inventory.js';
import { formOf, sessionRepairs, splitSegments } from '../src/repairs.js';
import { failureLoop } from '../src/rules.js';

const timestamp = '2026-01-01T00:00:00.000Z';
const model = 'claude-opus-4-6';
const usage = { cache_read_input_tokens: 100, cache_creation_input_tokens: 20 };
const prompt = { type: 'user', uuid: 'prompt', timestamp, message: { content: 'Run the checks' } };

function bashCall(id, command, error, requestId = id, ts = timestamp) {
  return [
    {
      type: 'assistant', uuid: `assistant-${id}`, requestId, timestamp: ts,
      message: { model, usage, content: [{ type: 'tool_use', id, name: 'Bash', input: { command } }] },
    },
    {
      type: 'user', timestamp: ts,
      message: {
        content: [{ type: 'tool_result', tool_use_id: id, is_error: error !== null, content: error ?? 'ok' }],
      },
    },
  ];
}

test('repairs use the first successful alternative and omit unknown option values', () => {
  assert.equal(formOf('kubectl --token privateword get pods'), 'kubectl');
  assert.equal(formOf('sudo --unknown privateword pytest'), null);
  assert.equal(formOf('node -m privateword'), 'node');
  assert.equal(formOf('pnpm run --unknown privateword lint'), 'pnpm run');
  assert.equal(formOf('git -C fixture status --short'), 'git status');
  assert.equal(formOf('npm --prefix=fixture run lint'), 'npm run lint');
  assert.equal(formOf('npx --yes tsc'), 'npx tsc');
  assert.deepEqual(splitSegments(String.raw`kubectl --token private\;word get && status`),
    [String.raw`kubectl --token private\;word get`, 'status']);

  const { repairs } = sessionRepairs([
    ...bashCall('a', 'pytest', 'pytest: command not found'),
    ...bashCall('b', 'npx tsc', 'tsc: command not found'),
    ...bashCall('c', 'uv run pytest', 'pytest: command not found'),
    ...bashCall('d', 'pytest && python -m pytest && tsc && uv run pytest', null),
  ]);
  assert.deepEqual(repairs, [
    { form: 'uv run pytest', cls: 'command_missing', fix: 'pytest' },
    { form: 'npx tsc', cls: 'command_missing', fix: 'tsc' },
    { form: 'pytest', cls: 'command_missing', fix: 'python -m pytest' },
  ]);
});

test('failure-loop attempts count requests and exclude the whole first request from cost', () => {
  const error = 'Error: check failed';
  const first = [
    prompt,
    ...bashCall('a', 'check one', error, 'request-1'),
    ...bashCall('b', 'check two', error, 'request-1'),
    ...bashCall('c', 'check three', error, 'request-1'),
  ];
  assert.deepEqual(failureLoop({ sessionId: 'session', entries: first }), []);

  const entries = [
    ...first,
    ...bashCall('d', 'check four', error, 'request-2'),
    ...bashCall('e', 'check five', error, 'request-2'),
    ...bashCall('f', 'check six', error, 'request-3'),
  ];
  const [finding] = failureLoop({ sessionId: 'session', entries });
  assert.equal(finding.evidenceStats.failures, 6);
  assert.equal(finding.evidenceStats.attempts, 3);
  assert.equal(finding.estWasteTokens, 70);
});

test('inventory assigns namespaced descriptions and counts only strictly later turns', () => {
  const names = ['plain', 'dev-pipeline:review'];
  const plain = '- plain: Plain description';
  const namespaced = '- dev-pipeline:review: Plugin description\n  Continuation';
  const entries = [
    {
      type: 'attachment', timestamp,
      attachment: { type: 'skill_listing', names, content: `${plain}\n${namespaced}` },
    },
    { type: 'assistant', timestamp: '2025-12-31T23:59:59.000Z', requestId: 'before', message: { usage } },
    { type: 'assistant', timestamp, requestId: 'equal', message: { usage } },
    { type: 'assistant', timestamp: '2026-01-01T00:00:01.000Z', requestId: 'after-1', message: { usage } },
    { type: 'assistant', timestamp: '2026-01-01T00:00:02.000Z', requestId: 'after-2', message: { usage } },
    { type: 'user', timestamp, message: { content: '<command-name>/dev-pipeline:review</command-name>' } },
  ];
  const items = sessionInventory(entries);
  assert.equal(items.get('skill\0plain').bytes, Buffer.byteLength(plain) + 1);
  const review = items.get('skill\0dev-pipeline:review');
  assert.equal(review.bytes, Buffer.byteLength(namespaced) + 1);
  assert.equal(review.used, true);

  const ledger = new InventoryLedger();
  ledger.add({ project: '__proto__', entries, price: { read: 1, write: 1 }, rate: null });
  const snapshot = ledger.snapshot().items.find((item) => item.name === review.name);
  assert.equal(snapshot.carryTokens, Math.round(review.bytes / 4 * 2));
  assert.deepEqual(snapshot.projects.__proto__, { listed: 1, used: 1 });
  assert.equal(Object.getPrototypeOf(snapshot.projects), null);
});

test('audit writes redacted artifacts and separates failure-loop costs', (t) => {
  const fixture = mkdtempSync(join(tmpdir(), 'session-audit-fixture-'));
  t.after(() => rmSync(fixture, { recursive: true, force: true }));
  const projects = join(fixture, 'projects');
  const workdir = join(fixture, 'artifacts');
  const project = join(projects, 'constructor');
  mkdirSync(project, { recursive: true });

  const header = 'ruff: command not found\n';
  const largeError = header.padEnd(40000, 'x');
  const privateValue = 'privatefixturevalue';
  const privatePath = '/private/fixture/path';
  const hookError = `PreToolUse:Bash hook error: [hooks/policy.sh]: BLOCKED: ${privateValue} ${privatePath}`;
  const entries = [
    prompt,
    ...bashCall('a', 'ruff', largeError),
    ...bashCall('b', 'ruff', largeError),
    ...bashCall('c', 'ruff', largeError),
    ...bashCall('d', 'uv run ruff', null),
    ...bashCall('e', `kubectl --token ${privateValue} get`, hookError),
    ...bashCall('f', 'check one', 'Error: check failed'),
    ...bashCall('g', 'check two', 'Error: check failed'),
    ...bashCall('h', 'check three', 'Error: check failed'),
    {
      type: 'attachment', timestamp,
      attachment: { type: 'skill_listing', names: ['plugin:check'], content: '- plugin:check: Check the project' },
    },
  ];
  for (const id of ['session-1', 'session-2']) {
    const transcript = join(project, `${id}.jsonl`);
    writeFileSync(transcript, entries.map((entry) => JSON.stringify(entry)).join('\n'));
    const stamp = new Date(2000, 0, 1);
    utimesSync(transcript, stamp, stamp);
  }
  const audit = fileURLToPath(new URL('../bin/audit.js', import.meta.url));
  const env = { ...process.env, AUDIT_PROJECTS_DIR: projects, AUDIT_WORKDIR: workdir };
  const run = execFileSync(process.execPath, [audit, 'run'], { env, encoding: 'utf8' });
  assert.match(run, /audited 2 sessions/);
  const artifacts = {};
  for (const name of ['manifest', 'overview', 'l1_findings', 'inventory', 'repairs']) {
    const contents = readFileSync(join(workdir, `${name}.json`), 'utf8');
    assert.ok(!contents.includes(privateValue));
    assert.ok(!contents.includes(privatePath));
    artifacts[name] = JSON.parse(contents);
  }
  assert.equal(artifacts.manifest.sessionsAudited, 2);
  assert.equal(artifacts.overview.projects.constructor.wasteTokens, 75000);
  assert.equal(artifacts.overview.projects.constructor.separateWasteTokens, 140);
  assert.equal(artifacts.inventory.items[0].projects.constructor.listed, 2);
  assert.equal(artifacts.repairs.repairs[0].errorClass, 'command_missing');
  assert.equal(artifacts.repairs.repairs[0].fix, 'uv run ruff');
  assert.equal(artifacts.repairs.repairs[0].sessions, 2);
  assert.match(artifacts.repairs.blocked[0].reason, /^reason-[a-f0-9]{16}$/);
  assert.equal(artifacts.repairs.blocked[0].sessions, 2);
  const views = execFileSync(process.execPath, [audit, 'views'], { env, encoding: 'utf8' });
  assert.ok(views.includes(artifacts.repairs.blocked[0].reason));
  assert.ok(!views.includes(privateValue));
  assert.ok(!views.includes(privatePath));

  writeFileSync(join(workdir, 'repairs.json'), JSON.stringify({ blocked: [{ reason: privateValue }] }));
  const old = execFileSync(process.execPath, [audit, 'views'], { env, encoding: 'utf8' });
  assert.match(old, /Generate a current repairs\.json/);
  assert.ok(!old.includes(privateValue));
});
