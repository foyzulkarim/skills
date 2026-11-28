import {
  apiTurns, toolCalls, toolResults, totalContext, paramHash, promptTurns, callRequests, BYTES_PER_TOKEN,
} from './parser.js';
import { CACHE } from './pricing.js';
import { failureSignature } from './errors.js';

/**
 * L1 deterministic rule pack.
 * Findings carry metadata only — never content (invariant 1).
 * Waste math anchors on cache fields + content bytes (invariant 3).
 *
 * Changes vs v0.1:
 * - Unified waste model (PRICE): waste = actual cost − counterfactual cost,
 *   in input-token-cost equivalents.
 * - Prefix-persistence weighting: payload cost = write once (1.25×)
 *   + cache-read (0.1×) on every remaining turn of the session.
 * - DUP_TOOL_CALL: a mutating call (Write/Edit/Bash on the same path) between
 *   two Reads resets the duplicate group — re-reads after edits are legit.
 * - Headline without double-counting: bytes claimed by DUP_TOOL_CALL are
 *   excluded from BIG_TOOL_OUTPUT (which prices only the excess over threshold)
 *   and from RETRY_STORM's price. The headline sums every rule except
 *   SEPARATE_RULES. CACHE_TTL_EXPIRY and the payload rules add up correctly
 *   on the turn after a gap: a payload rule prices that turn as a read (0.1×),
 *   CACHE_TTL_EXPIRY adds the rewrite (1.15×), together one write (1.25×).
 *   CACHE_MISS_RATE prices all creation again, so it is separate.
 * - CACHE_MISS_RATE denominator no longer includes untrusted input_tokens.
 * - CACHE_TTL_EXPIRY classifies the gap as user_idle vs tool_runtime; only
 *   user_idle is priced as habit waste.
 */

export const THRESHOLDS = {
  ttlGapSeconds: 300,
  ttlMinCreation: 10_000,
  bigOutputBytes: 30_000,
  cacheMissRatio: 0.5,
  minTurnsForMissRate: 5,
  contextCeiling: 200_000,
  ceilingShare: 0.8,
  retryErrorCount: 3,
  noSubagentReadCount: 15,
  bytesPerToken: BYTES_PER_TOKEN,
  // FAILURE_LOOP: this many API requests with the same failure signature
  // in one prompt-turn, across at least two different inputs.
  loopRepeatCount: 3,
  // OUTLIER_TURN: a project's usual prompt-turn is p90 × margin tool calls
  // (TokenEconomizer's envelope, loopguard/envelope.py:339-345), computed once
  // the project has this many prompt-turns with a tool call.
  envelopeMinSamples: 20,
  envelopeQuantile: 0.9,
  envelopeMargin: 1.25,
  outlierFactor: 2,
  outlierMinCalls: 30,
  // Repeated repairs (src/repairs.js): a failing form shown from this many
  // sessions of one project; "confirmed" from this many with the same fix
  // (TokenEconomizer's K_PROMOTE, microskills/lifecycle.py:17).
  repairMinSessions: 2,
  repairConfirmSessions: 3,
  // Harness inventory (src/inventory.js): an item listed in this many sessions
  // of a project and used in none is shown as unused.
  inventoryMinSessions: 5,
};

/**
 * Relative cost per input token: cache write 1.25×, cache read 0.1×, plain 1×.
 * Defined once in `data/model-prices.json` and re-exported here — the same
 * multipliers also underpin the dollar conversion, and two copies of a number
 * this load-bearing is how the two layers quietly stop agreeing.
 */
export const PRICE = CACHE;

/**
 * Rules that price a *different counterfactual* than the rest and must never be
 * summed into the headline. NO_SUBAGENT costs "delegate the
 * phase"; DUP/BIG cost "read less, read once" — over the same bytes. You can do
 * one fix or the other, not both, so adding them inflates the total.
 *
 * CACHE_MISS_RATE prices an upper bound: all cache creation of the session
 * read at 0.1× instead of written at 1.25×. The first write of each prefix is
 * required, so the bound is never reachable. It also covers the same tokens as
 * CACHE_TTL_EXPIRY (the rewrite after a gap) and the payload write inside
 * DUP/BIG/RETRY. Summing it with them counts those tokens twice.
 *
 * Single source: `bin/audit.js` splits session waste on it and `src/views.js`
 * renders it apart. Two copies of this set is how the split silently drifts.
 */
export const SEPARATE_RULES = new Set(['NO_SUBAGENT', 'FAILURE_LOOP', 'CACHE_MISS_RATE']);

function finding(rule, severity, sessionId, turnPointers, evidenceStats, estWasteTokens) {
  return { rule, severity, sessionId, turnPointers, evidenceStats, estWasteTokens: Math.round(estWasteTokens) };
}

const secs = (a, b) => (Date.parse(b) - Date.parse(a)) / 1000;
const toTokens = (bytes, t) => bytes / t.bytesPerToken;

/**
 * Prefix-persistence weight: a payload landing at time ts is
 * cache-written once, then cache-read on every later API turn. Returns the
 * multiplier to apply to the payload's token count.
 */
function persistenceWeight(ts, turns, P = PRICE) {
  if (!ts) return P.write;
  const t = Date.parse(ts);
  let remaining = 0;
  for (const turn of turns) if ((Date.parse(turn.timestamp) || 0) > t) remaining++;
  return P.write + P.read * remaining;
}

/**
 * The session's cache multipliers: `session.price` when the runner set it from
 * the session's model mix (`sessionCache` in src/pricing.js), else the default.
 */
const priceOf = (session) => session.price ?? PRICE;

/**
 * Classify the dominant time gap between two api-turn timestamps by walking
 * the raw entries: if the largest inter-entry delta ends at a tool_result,
 * the wait was tool runtime, not user idle.
 */
function classifyGap(entries, fromTs, toTs) {
  const from = Date.parse(fromTs), to = Date.parse(toTs);
  const within = entries
    .filter((e) => {
      const t = Date.parse(e.timestamp);
      return t >= from && t <= to;
    })
    .sort((a, b) => Date.parse(a.timestamp) - Date.parse(b.timestamp));
  let best = 0, kind = 'user_idle';
  for (let i = 1; i < within.length; i++) {
    const d = Date.parse(within[i].timestamp) - Date.parse(within[i - 1].timestamp);
    if (d <= best) continue;
    best = d;
    const later = within[i];
    const isToolResult = later.type === 'user'
      && Array.isArray(later.message?.content)
      && later.message.content.some((b) => b?.type === 'tool_result');
    kind = isToolResult ? 'tool_runtime' : 'user_idle';
  }
  return kind;
}

/** gap > TTL followed by a cache_creation spike = full prefix rewrite (CACHE_TTL_EXPIRY). */
export function cacheTtlExpiry(session, t = THRESHOLDS) {
  const P = priceOf(session);
  const turns = apiTurns(session.entries).filter((x) => x.timestamp);
  const out = [];
  for (let i = 1; i < turns.length; i++) {
    const gap = secs(turns[i - 1].timestamp, turns[i].timestamp);
    const u = turns[i].usage;
    const creation = u.cache_creation_input_tokens ?? 0;
    const read = u.cache_read_input_tokens ?? 0;
    if (!(gap > t.ttlGapSeconds && creation >= t.ttlMinCreation && creation > read)) continue;
    const gapKind = classifyGap(session.entries, turns[i - 1].timestamp, turns[i].timestamp);
    // counterfactual: unexpired prefix would have been read at 0.1× instead
    // of rewritten at 1.25× → waste = creation × 1.15. Tool-runtime gaps are
    // not a habit issue: report at low severity, zero habit waste.
    const waste = gapKind === 'user_idle' ? creation * (P.write - P.read) : 0;
    out.push(finding('CACHE_TTL_EXPIRY', gapKind === 'user_idle' ? 'medium' : 'low',
      session.sessionId, [turns[i].uuid],
      { gapSeconds: Math.round(gap), gapKind, cacheCreation: creation, cacheRead: read }, waste));
  }
  return out;
}

const MUTATORS = new Set(['Write', 'Edit', 'MultiEdit', 'NotebookEdit']);

/**
 * Same tool + same normalized input called more than once (DUP_TOOL_CALL),
 * with generation tracking: a Write/Edit (or a Bash command mentioning the
 * path) between two Reads of the same file resets the group, so re-reads
 * after mutations are not flagged.
 * Returns { findings, claimedIds } — claimedIds are the repeat tool_use ids,
 * used by bigToolOutput and retryStorm to avoid double-counting.
 */
export function dupToolCall(session, t = THRESHOLDS) {
  const P = priceOf(session);
  const calls = toolCalls(session.entries); // file order ≈ chronological
  const results = new Map(toolResults(session.entries).map((r) => [r.toolUseId, r]));
  const turns = apiTurns(session.entries);
  const generation = new Map(); // path → generation counter
  const groups = new Map();

  const bump = (path) => generation.set(path, (generation.get(path) ?? 0) + 1);

  for (const c of calls) {
    if (MUTATORS.has(c.name) && c.input?.file_path) bump(c.input.file_path);
    if (c.name === 'Bash') {
      const cmd = c.input?.command ?? '';
      for (const path of generation.keys()) if (cmd.includes(path)) bump(path);
      // also invalidate any previously-read path mentioned in the command
      for (const key of groups.keys()) {
        const p = key.split('\u0000')[2];
        if (p && cmd.includes(p)) bump(p);
      }
    }
    const path = c.name === 'Read' ? (c.input?.file_path ?? '') : '';
    const gen = path ? (generation.get(path) ?? 0) : 0;
    const key = `${paramHash(c.name, c.input)}\u0000${gen}\u0000${path}`;
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(c);
  }

  const findings = [];
  const claimedIds = new Set();
  for (const group of groups.values()) {
    if (group.length < 2) continue;
    let waste = 0, bytes = 0;
    for (const c of group.slice(1)) {
      claimedIds.add(c.id);
      const r = results.get(c.id);
      if (!r) continue;
      bytes += r.bytes;
      waste += toTokens(r.bytes, t) * persistenceWeight(r.timestamp, turns, P);
    }
    findings.push(finding('DUP_TOOL_CALL', group.length > 2 ? 'high' : 'medium', session.sessionId,
      group.map((c) => c.uuid),
      { tool: group[0].name, count: group.length, repeatBytes: bytes }, waste));
  }
  return { findings, claimedIds };
}

/**
 * tool_result larger than threshold (BIG_TOOL_OUTPUT). Prices only the
 * excess over threshold (the avoidable part), persistence-weighted.
 * Results already claimed by DUP_TOOL_CALL are skipped.
 */
export function bigToolOutput(session, t = THRESHOLDS, claimedIds = new Set()) {
  return bigToolOutputWithClaims(session, t, claimedIds).findings;
}

function bigToolOutputWithClaims(session, t, claimedIds) {
  const P = priceOf(session);
  const names = new Map(toolCalls(session.entries).map((c) => [c.id, c.name]));
  const turns = apiTurns(session.entries);
  const findings = [];
  const claimedBytes = new Map();
  for (const r of toolResults(session.entries)) {
    const excess = r.bytes - t.bigOutputBytes;
    if (excess <= 0 || claimedIds.has(r.toolUseId)) continue;
    claimedBytes.set(r.toolUseId, excess);
    const waste = toTokens(excess, t) * persistenceWeight(r.timestamp, turns, P);
    findings.push(finding('BIG_TOOL_OUTPUT', r.bytes > 4 * t.bigOutputBytes ? 'high' : 'medium',
      session.sessionId, [r.toolUseId],
      { tool: names.get(r.toolUseId) ?? '?', bytes: r.bytes, excessBytes: excess }, waste));
  }
  return { findings, claimedBytes };
}

/**
 * ≥N errored calls of the same normalized invocation (RETRY_STORM).
 * `errorCount` and the group threshold count every errored call. The price
 * skips results priced by DUP_TOOL_CALL and deducts the excess priced by
 * BIG_TOOL_OUTPUT, so the headline pays for each byte once.
 */
export function retryStorm(session, t = THRESHOLDS, claimedIds = new Set(), claimedBytes = new Map()) {
  const P = priceOf(session);
  const results = new Map(toolResults(session.entries).map((r) => [r.toolUseId, r]));
  const turns = apiTurns(session.entries);
  const errorGroups = new Map();
  for (const c of toolCalls(session.entries)) {
    if (!results.get(c.id)?.isError) continue;
    const key = paramHash(c.name, c.input);
    if (!errorGroups.has(key)) errorGroups.set(key, []);
    errorGroups.get(key).push(c);
  }
  const out = [];
  for (const group of errorGroups.values()) {
    if (group.length < t.retryErrorCount) continue;
    let waste = 0;
    for (const c of group) {
      if (claimedIds.has(c.id)) continue;
      const r = results.get(c.id);
      const remainingBytes = r.bytes - (claimedBytes.get(c.id) ?? 0);
      waste += toTokens(remainingBytes, t) * persistenceWeight(r.timestamp, turns, P);
    }
    out.push(finding('RETRY_STORM', 'high', session.sessionId, group.map((c) => c.uuid),
      { tool: group[0].name, errorCount: group.length }, waste));
  }
  return out;
}

/**
 * Returns `(callIds) => cost` for one session: the cost of the API turns that
 * issued those tool calls, each turn counted once — its prefix read at `read`×
 * plus what it wrote to the cache at `write`×. Only cache fields are used
 * (invariant 3). This is the price of one more attempt: every attempt re-sends
 * the whole conversation so far. Shared with src/repairs.js.
 */
export function attemptCoster(entries, P = PRICE, reqOf = callRequests(entries)) {
  const usageOf = new Map(apiTurns(entries).map((x) => [x.requestId ?? x.uuid, x.usage]));
  return (callIds) => {
    let cost = 0;
    for (const req of new Set(callIds.map((id) => reqOf.get(id)).filter(Boolean))) {
      const u = usageOf.get(req);
      if (u) cost += (u.cache_read_input_tokens ?? 0) * P.read + (u.cache_creation_input_tokens ?? 0) * P.write;
    }
    return cost;
  };
}

/**
 * The same failure, again and again, inside one prompt-turn (FAILURE_LOOP).
 *
 * RETRY_STORM keys on the exact input, so it misses the loop that changes the
 * command each time and fails the same way. This rule keys on the failure
 * itself: the signature of the first failing line, numbers and paths removed
 * (src/errors.js, after TokenEconomizer's loop guard). It fires when one
 * signature repeats across `loopRepeatCount` API requests in one prompt-turn
 * over at least two different inputs. Parallel calls in one request are one
 * attempt.
 *
 * Counterfactual: stop after the first failure and change approach. Waste is
 * what each later attempt's API turn cost (`attemptCost`). That is a different
 * counterfactual from "read less", so the rule is in SEPARATE_RULES. Evidence
 * holds the signature hash, never the error text (invariant 1).
 */
export function failureLoop(session, t = THRESHOLDS) {
  const P = priceOf(session);
  const results = new Map(toolResults(session.entries).map((r) => [r.toolUseId, r]));
  const calls = new Map(toolCalls(session.entries).map((c) => [c.id, c]));
  const reqOf = callRequests(session.entries);
  const attemptCost = attemptCoster(session.entries, P, reqOf);
  const out = [];
  for (const pt of promptTurns(session.entries)) {
    const groups = new Map();
    for (const id of pt.callIds) {
      const r = results.get(id);
      const request = reqOf.get(id);
      if (!r?.isError || request == null) continue;
      const sig = failureSignature(r.errorHead);
      if (!sig) continue;
      if (!groups.has(sig)) groups.set(sig, new Map());
      const attempts = groups.get(sig);
      if (!attempts.has(request)) attempts.set(request, []);
      attempts.get(request).push(id);
    }
    for (const [sig, attempts] of groups) {
      if (attempts.size < t.loopRepeatCount) continue;
      const batches = [...attempts.values()];
      const ids = batches.flat();
      const group = ids.map((id) => calls.get(id)).filter(Boolean);
      const distinctInputs = new Set(group.map((c) => paramHash(c.name, c.input))).size;
      if (distinctInputs < 2) continue;
      out.push(finding('FAILURE_LOOP', attempts.size >= 2 * t.loopRepeatCount ? 'high' : 'medium',
        session.sessionId, group.map((c) => c.uuid),
        { signature: sig, failures: ids.length, attempts: attempts.size, distinctInputs, tools: [...new Set(group.map((c) => c.name))],
          promptTurn: pt.index, promptUuid: pt.uuid, turnToolCalls: pt.callIds.length },
        attemptCost(batches.slice(1).map(([id]) => id))));
    }
  }
  return out;
}

/**
 * Per prompt-turn tool-call and failure counts for one session, the input to
 * `outlierTurns`. Turns with no tool call are left out: a plain question and
 * answer says nothing about how long this project's work usually runs.
 */
export function promptTurnStats(session) {
  const results = new Map(toolResults(session.entries).map((r) => [r.toolUseId, r]));
  return promptTurns(session.entries)
    .filter((pt) => pt.callIds.length > 0)
    .map((pt) => ({
      sessionId: session.sessionId, index: pt.index, uuid: pt.uuid, toolCalls: pt.callIds.length,
      errors: pt.callIds.filter((id) => results.get(id)?.isError).length,
    }));
}

/** The q-quantile of a list of numbers (nearest rank). */
function quantile(values, q) {
  const v = [...values].sort((a, b) => a - b);
  return v[Math.min(v.length - 1, Math.ceil(q * v.length) - 1)];
}

/**
 * Prompt-turns far longer than usual for their project (OUTLIER_TURN).
 *
 * After TokenEconomizer's envelope (loopguard/envelope.py:339-345): a project's
 * usual turn is p90 × 1.25 of its tool calls per prompt-turn. A turn above
 * `outlierFactor` × that, and above `outlierMinCalls`, is flagged. Unlike the
 * loop guard there is no "resolved" filter, because a finished log does not say
 * whether a turn ended well; hence the extra factor.
 *
 * An amplifier, like CONTEXT_GROWTH: zero direct waste. It is a pointer for L2,
 * and its `errors` count separates a long build from a long struggle.
 * Input: `{ [project]: promptTurnStats[] }`. Output: findings with `project`.
 */
export function outlierTurns(statsByProject, t = THRESHOLDS) {
  const out = [];
  for (const [project, stats] of Object.entries(statsByProject)) {
    if (stats.length < t.envelopeMinSamples) continue;
    const p90 = quantile(stats.map((s) => s.toolCalls), t.envelopeQuantile);
    const envelope = Math.round(p90 * t.envelopeMargin);
    const limit = Math.max(t.outlierMinCalls, envelope * t.outlierFactor);
    for (const s of stats) {
      if (s.toolCalls < limit) continue;
      out.push({
        ...finding('OUTLIER_TURN', s.errors >= t.loopRepeatCount ? 'high' : 'medium', s.sessionId,
          s.uuid ? [s.uuid] : [],
          { toolCalls: s.toolCalls, errors: s.errors, promptTurn: s.index, envelope, p90, samples: stats.length }, 0),
        project,
      });
    }
  }
  return out;
}

/**
 * Session-level cache hit ratio below threshold (CACHE_MISS_RATE).
 * Denominator uses only trusted cache fields (invariant 3) —
 * input_tokens removed. An upper bound, kept out of the headline
 * (SEPARATE_RULES): it overlaps CACHE_TTL_EXPIRY and the payload rules.
 */
export function cacheMissRate(session, t = THRESHOLDS) {
  const P = priceOf(session);
  const turns = apiTurns(session.entries);
  if (turns.length < t.minTurnsForMissRate) return [];
  let read = 0, creation = 0;
  for (const { usage } of turns) {
    read += usage.cache_read_input_tokens ?? 0;
    creation += usage.cache_creation_input_tokens ?? 0;
  }
  const total = read + creation;
  if (total === 0) return [];
  const ratio = read / total;
  if (ratio >= t.cacheMissRatio) return [];
  // counterfactual: created tokens read at 0.1× instead of written at 1.25×
  return [finding('CACHE_MISS_RATE', ratio < t.cacheMissRatio / 2 ? 'high' : 'medium',
    session.sessionId, [],
    { ratio: Number(ratio.toFixed(3)), turns: turns.length, cacheRead: read, cacheCreation: creation },
    creation * (P.write - P.read))];
}

/** Max context near the 200K ceiling (CONTEXT_GROWTH). Amplifier — no direct waste. */
export function contextGrowth(session, t = THRESHOLDS) {
  const turns = apiTurns(session.entries);
  let peak = 0, peakUuid = null;
  for (const turn of turns) {
    const total = totalContext(turn.usage);
    if (total > peak) { peak = total; peakUuid = turn.uuid; }
  }
  if (peak < t.contextCeiling * t.ceilingShare) return [];
  return [finding('CONTEXT_GROWTH', peak > t.contextCeiling * 0.95 ? 'high' : 'medium',
    session.sessionId, [peakUuid],
    { peakContext: peak, ceilingShare: Number((peak / t.contextCeiling).toFixed(2)), turns: turns.length }, 0)];
}

/**
 * Heavy inline scanning with no delegation (NO_SUBAGENT). Counterfactual:
 * a subagent returns a summary, so scan bytes never persist in the main
 * prefix — waste is the persistence-weighted read cost of the scans.
 */
export function noSubagent(session, t = THRESHOLDS) {
  if (session.hasSubagents) return [];
  const P = priceOf(session);
  const scans = toolCalls(session.entries).filter((c) => ['Read', 'Grep', 'Glob'].includes(c.name));
  if (scans.length < t.noSubagentReadCount) return [];
  const results = new Map(toolResults(session.entries).map((r) => [r.toolUseId, r]));
  const turns = apiTurns(session.entries);
  let bytes = 0, waste = 0;
  for (const c of scans) {
    const r = results.get(c.id);
    if (!r) continue;
    bytes += r.bytes;
    waste += toTokens(r.bytes, t) * persistenceWeight(r.timestamp, turns, P);
  }
  return [finding('NO_SUBAGENT', 'low', session.sessionId, [],
    { scanCalls: scans.length, scanBytes: bytes }, waste)];
}

/**
 * Run all per-session rules with double-count prevention: DUP_TOOL_CALL
 * claims its repeat results first; BIG_TOOL_OUTPUT skips them. NO_SUBAGENT
 * and FAILURE_LOOP overlap them by design (they price different
 * counterfactuals), and CACHE_MISS_RATE prices an upper bound over the same
 * cache writes — report them in their own section, not summed into the
 * headline waste total. RETRY_STORM prices only bytes the earlier rules
 * did not claim.
 * OUTLIER_TURN needs every session of a project, so the
 * runner calls `outlierTurns` after this, once per audit.
 */
export function runRules(session, thresholds = THRESHOLDS) {
  const dup = dupToolCall(session, thresholds);
  const big = bigToolOutputWithClaims(session, thresholds, dup.claimedIds);
  const findings = [
    ...dup.findings,
    ...big.findings,
    ...cacheTtlExpiry(session, thresholds),
    ...retryStorm(session, thresholds, dup.claimedIds, big.claimedBytes),
    ...failureLoop(session, thresholds),
    ...cacheMissRate(session, thresholds),
    ...contextGrowth(session, thresholds),
    ...noSubagent(session, thresholds),
  ];
  return findings.sort((a, b) => b.estWasteTokens - a.estWasteTokens);
}
