import { El, ELEMENTS } from './game/elements';

/**
 * The save format shared by the cloud save (cloud.ts) and backup files (backup.ts), with its validation and
 * the MERGE RULES. Pure: no storage, no DOM, no network (unit-tested in node).
 *
 * Merge rules (merge(a, b), symmetric in effect):
 *  - Shards: the save with more lifetime `earned` is the base; earned never decreases. Talents bought only in
 *    the other save are kept and their cost is taken off the base's Shards (never below 0), so two computers
 *    that played apart end up with exactly what was earned minus what was spent.
 *  - Talents and learned combos: union (never lost).
 *  - Per-element stats: runs / wins / best island = max, best time = the fastest non-zero.
 *  - Saved solo run: the newest (savedAt) wins, unless a run was finished or abandoned after it (runCleared).
 *  - Settings and key bindings: the most recently changed copy wins (settingsAt / bindingsAt).
 * Anything unreadable is dropped field by field, never thrown.
 */

export const SAVE_VERSION = 1;

export interface ElStats { runs: number; wins: number; bestTime: number; bestIsland: number }
export interface ProfileData {
  v: number; shards: number; earned: number; talents: string[]; learned: string[]; stats: Record<number, ElStats>;
  /** When the saved run was last finished or abandoned (ms), so an older copy of it is not brought back. */
  runCleared: number;
}
/** A solo run saved at an island checkpoint. Upgrades are replayed from `taken` (robust to stat changes). */
export interface SavedRun {
  v: number; el: El; checkpoint: number; picksGiven: number; pickNo: number;
  hp: number; ult: number; taken: string[]; embers: number; stones: number;
  runShards: number; killAcc: number; time: number; second: boolean; savedAt: number;
}
/** Everything that follows a player between computers. */
export interface Payload {
  v: number;
  name: string;
  savedAt: number;
  profile: ProfileData;
  run: SavedRun | null;
  settings: Record<string, unknown> | null;
  settingsAt: number;
  bindings: Record<string, string> | null;
  bindingsAt: number;
}

export const num = (x: unknown, d = 0, lo = -Infinity, hi = Infinity): number => (typeof x === 'number' && Number.isFinite(x) ? Math.min(hi, Math.max(lo, x)) : d);
export const strs = (x: unknown): string[] => (Array.isArray(x) ? x.filter((s): s is string => typeof s === 'string' && s.length < 80).slice(0, 500) : []);
const isObj = (x: unknown): x is Record<string, unknown> => !!x && typeof x === 'object' && !Array.isArray(x);

export const emptyProfile = (): ProfileData => ({ v: SAVE_VERSION, shards: 0, earned: 0, talents: [], learned: [], stats: {}, runCleared: 0 });

export function sanitizeProfile(raw: unknown): ProfileData {
  const d = emptyProfile();
  if (!isObj(raw)) return d;
  d.shards = Math.floor(num(raw.shards, 0, 0, 1e7));
  d.earned = Math.max(d.shards, Math.floor(num(raw.earned, d.shards, 0, 1e8)));
  d.talents = [...new Set(strs(raw.talents))];
  d.learned = [...new Set(strs(raw.learned))];
  d.runCleared = num(raw.runCleared, 0, 0);
  const st = isObj(raw.stats) ? raw.stats : {};
  for (const el of ELEMENTS) {
    const s = st[el];
    if (isObj(s)) d.stats[el] = { runs: num(s.runs, 0, 0), wins: num(s.wins, 0, 0), bestTime: num(s.bestTime, 0, 0), bestIsland: num(s.bestIsland, 0, 0, 99) };
  }
  // future versions: migrate here (raw.v < SAVE_VERSION)
  return d;
}

export function sanitizeRun(raw: unknown): SavedRun | null {
  if (!isObj(raw) || raw.v !== SAVE_VERSION) return null;
  const el = num(raw.el, -1);
  if (!ELEMENTS.includes(el as El)) return null;
  const checkpoint = Math.floor(num(raw.checkpoint, 0, 0, 20));
  if (checkpoint < 1) return null;
  return {
    v: SAVE_VERSION, el: el as El, checkpoint,
    picksGiven: Math.floor(num(raw.picksGiven, 0, 0, 50)), pickNo: Math.floor(num(raw.pickNo, 0, 0, 100)),
    hp: num(raw.hp, 1, 1, 10000), ult: num(raw.ult, 0, 0, 1), taken: strs(raw.taken),
    embers: Math.floor(num(raw.embers, 0, 0, 500)), stones: Math.floor(num(raw.stones, 0, 0, 20)),
    runShards: Math.floor(num(raw.runShards, 0, 0, 1e5)), killAcc: num(raw.killAcc, 0, 0, 1e5),
    time: num(raw.time, 0, 0, 1e7), second: raw.second === true, savedAt: num(raw.savedAt, 0),
  };
}

function sanitizeSettings(x: unknown): Record<string, unknown> | null {
  if (!isObj(x)) return null;
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(x).slice(0, 100)) {
    if (k.length < 40 && (typeof v === 'number' ? Number.isFinite(v) : typeof v === 'boolean' || (typeof v === 'string' && v.length < 40))) out[k] = v;
  }
  return out;
}
function sanitizeBindings(x: unknown): Record<string, string> | null {
  if (!isObj(x)) return null;
  const out: Record<string, string> = {};
  for (const [k, v] of Object.entries(x).slice(0, 100)) if (k.length < 40 && typeof v === 'string' && v.length < 40) out[k] = v;
  return out;
}

/**
 * Reads a save from untrusted JSON (cloud document or backup file). Returns null when it isn't a save at all
 * (wrong shape, corrupt) or comes from a NEWER save format than this build understands ('newer').
 */
export function parsePayload(raw: unknown): Payload | null | 'newer' {
  if (typeof raw === 'string') { try { raw = JSON.parse(raw); } catch { return null; } }
  if (!isObj(raw) || !isObj(raw.profile)) return null;
  const v = num(raw.v, 0);
  if (v < 1) return null;
  if (v > SAVE_VERSION) return 'newer';
  return {
    v: SAVE_VERSION,
    name: typeof raw.name === 'string' ? raw.name.slice(0, 32) : '',
    savedAt: num(raw.savedAt, 0, 0),
    profile: sanitizeProfile(raw.profile),
    run: sanitizeRun(raw.run),
    settings: sanitizeSettings(raw.settings),
    settingsAt: num(raw.settingsAt, 0, 0),
    bindings: sanitizeBindings(raw.bindings),
    bindingsAt: num(raw.bindingsAt, 0, 0),
  };
}

export function mergeProfile(a: ProfileData, b: ProfileData, cost: (talentId: string) => number): ProfileData {
  const [base, other] = a.earned >= b.earned ? [a, b] : [b, a];
  const extra = other.talents.filter((t) => !base.talents.includes(t));
  const extraCost = extra.reduce((s, t) => s + Math.max(0, cost(t) || 0), 0);
  const stats: Record<number, ElStats> = {};
  for (const el of ELEMENTS) {
    const x = a.stats[el], y = b.stats[el];
    if (!x && !y) continue;
    if (!x || !y) { stats[el] = { ...(x ?? y)! }; continue; }
    const times = [x.bestTime, y.bestTime].filter((t) => t > 0);
    stats[el] = { runs: Math.max(x.runs, y.runs), wins: Math.max(x.wins, y.wins), bestIsland: Math.max(x.bestIsland, y.bestIsland), bestTime: times.length ? Math.min(...times) : 0 };
  }
  return {
    v: SAVE_VERSION,
    shards: Math.max(0, base.shards - extraCost),
    earned: Math.max(a.earned, b.earned),
    talents: [...base.talents, ...extra],
    learned: [...new Set([...base.learned, ...other.learned])],
    stats,
    runCleared: Math.max(a.runCleared, b.runCleared),
  };
}

export function mergeRun(a: SavedRun | null, b: SavedRun | null, runCleared: number): SavedRun | null {
  const r = !a ? b : !b ? a : (b.savedAt > a.savedAt ? b : a);
  return r && r.savedAt > runCleared ? { ...r, taken: [...r.taken] } : null;
}

/** Merges two saves (see the rules at the top). `a` is usually this computer, `b` the cloud or a backup file. */
export function merge(a: Payload, b: Payload, cost: (talentId: string) => number): Payload {
  const profile = mergeProfile(a.profile, b.profile, cost);
  const newer = <T>(x: T | null, xAt: number, y: T | null, yAt: number): [T | null, number] => {
    if (x && (!y || xAt >= yAt)) return [x, xAt];
    if (y) return [y, yAt];
    return [null, Math.max(xAt, yAt)];
  };
  const [settings, settingsAt] = newer(a.settings, a.settingsAt, b.settings, b.settingsAt);
  const [bindings, bindingsAt] = newer(a.bindings, a.bindingsAt, b.bindings, b.bindingsAt);
  return {
    v: SAVE_VERSION,
    name: a.name || b.name,
    savedAt: Math.max(a.savedAt, b.savedAt),
    profile,
    run: mergeRun(a.run, b.run, profile.runCleared),
    settings: settings ? { ...settings } : null, settingsAt,
    bindings: bindings ? { ...bindings } : null, bindingsAt,
  };
}

/** A stable string of a save's content (ignores savedAt and list order): equal means nothing to upload. */
export function canon(p: Payload): string {
  const sortObj = (o: Record<string, unknown> | null) => (o ? Object.fromEntries(Object.entries(o).sort(([x], [y]) => (x < y ? -1 : 1))) : null);
  const pr = p.profile;
  return JSON.stringify({
    profile: { shards: pr.shards, earned: pr.earned, talents: [...pr.talents].sort(), learned: [...pr.learned].sort(), runCleared: pr.runCleared, stats: ELEMENTS.map((el) => pr.stats[el] ?? null) },
    run: p.run, settings: sortObj(p.settings), settingsAt: p.settingsAt, bindings: sortObj(p.bindings), bindingsAt: p.bindingsAt,
  });
}

/** Cloud document id for a name: lowercase, trimmed; a-z 0-9 and '-' kept, anything else as _hex_. '' = no name. */
export function nameKey(name: string): string {
  const n = name.trim().toLowerCase().slice(0, 32);
  let out = '';
  for (const ch of n) out += /[a-z0-9-]/.test(ch) ? ch : `_${ch.codePointAt(0)!.toString(16)}_`;
  return out;
}
