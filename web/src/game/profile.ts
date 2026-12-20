import { El, ELEMENTS } from './elements';
import { talents } from './talents';

/**
 * The player's saved progress on this computer (localStorage). Each player in co-op has their own.
 *
 *  - Shards: currency earned by playing, spent in the talent tree (talents.ts)
 *  - talents bought (which also unlock combos: a combo is unlocked if it is the hero's starter or its node is bought)
 *  - learned combos (landed at least once; the move book highlights them)
 *  - per-element stats: runs, wins, best time, best island reached
 *  - one saved SOLO run (separate key), resumed from the title screen
 *
 * Versioned and defensive: anything unreadable is dropped field by field, never thrown. The hero name and
 * element live in the older 'player' key (main.ts) and are left there.
 */

const KEY = 'shardborn.profile';
const RUN_KEY = 'shardborn.run';
const OLD_COMBO_PREFIX = 'shardborn.combo.';
const VERSION = 1;

export interface ElStats { runs: number; wins: number; bestTime: number; bestIsland: number }
interface Data { v: number; shards: number; earned: number; talents: string[]; learned: string[]; stats: Record<number, ElStats> }

/** A solo run saved at an island checkpoint. Upgrades are replayed from `taken` (robust to stat changes). */
export interface SavedRun {
  v: number; el: El; checkpoint: number; picksGiven: number; pickNo: number;
  hp: number; ult: number; taken: string[]; embers: number; stones: number;
  runShards: number; killAcc: number; time: number; second: boolean; savedAt: number;
}

const num = (x: unknown, d = 0, lo = -Infinity, hi = Infinity): number => (typeof x === 'number' && Number.isFinite(x) ? Math.min(hi, Math.max(lo, x)) : d);
const strs = (x: unknown): string[] => (Array.isArray(x) ? x.filter((s): s is string => typeof s === 'string' && s.length < 80).slice(0, 500) : []);
const emptyStats = (): ElStats => ({ runs: 0, wins: 0, bestTime: 0, bestIsland: 0 });

function read(key: string): unknown {
  try { const s = localStorage.getItem(key); return s ? JSON.parse(s) : null; } catch { return null; }
}
function write(key: string, v: unknown): void {
  try { localStorage.setItem(key, JSON.stringify(v)); } catch { /* storage full or off: progress stays in memory */ }
}

function load(): Data {
  const raw = read(KEY) as Partial<Data> | null;
  const d: Data = { v: VERSION, shards: 0, earned: 0, talents: [], learned: [], stats: {} };
  if (raw && typeof raw === 'object') {
    d.shards = Math.floor(num(raw.shards, 0, 0, 1e7));
    d.earned = Math.floor(num(raw.earned, d.shards, 0, 1e8));
    d.talents = [...new Set(strs(raw.talents))];
    d.learned = [...new Set(strs(raw.learned))];
    const st = raw.stats && typeof raw.stats === 'object' ? raw.stats as Record<string, Partial<ElStats>> : {};
    for (const el of ELEMENTS) {
      const s = st[el];
      if (s && typeof s === 'object') d.stats[el] = { runs: num(s.runs, 0, 0), wins: num(s.wins, 0, 0), bestTime: num(s.bestTime, 0, 0), bestIsland: num(s.bestIsland, 0, 0, 99) };
    }
    // future versions: migrate here (raw.v < VERSION)
  }
  // migrate the old per-combo keys (shardborn.combo.<id> = '1')
  try {
    const old: string[] = [];
    for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (k?.startsWith(OLD_COMBO_PREFIX)) old.push(k); }
    for (const k of old) {
      if (localStorage.getItem(k) === '1') { const id = k.slice(OLD_COMBO_PREFIX.length); if (!d.learned.includes(id)) d.learned.push(id); }
    }
    if (old.length) { write(KEY, d); for (const k of old) localStorage.removeItem(k); }
  } catch { /* storage off */ }
  return d;
}

function loadRun(): SavedRun | null {
  const r = read(RUN_KEY) as Partial<SavedRun> | null;
  if (!r || typeof r !== 'object' || r.v !== VERSION) return null;
  const el = num(r.el, -1);
  if (!ELEMENTS.includes(el as El)) return null;
  const checkpoint = Math.floor(num(r.checkpoint, 0, 0, 20));
  if (checkpoint < 1) return null;
  return {
    v: VERSION, el: el as El, checkpoint,
    picksGiven: Math.floor(num(r.picksGiven, 0, 0, 50)), pickNo: Math.floor(num(r.pickNo, 0, 0, 100)),
    hp: num(r.hp, 1, 1, 10000), ult: num(r.ult, 0, 0, 1), taken: strs(r.taken),
    embers: Math.floor(num(r.embers, 0, 0, 500)), stones: Math.floor(num(r.stones, 0, 0, 20)),
    runShards: Math.floor(num(r.runShards, 0, 0, 1e5)), killAcc: num(r.killAcc, 0, 0, 1e5),
    time: num(r.time, 0, 0, 1e7), second: r.second === true, savedAt: num(r.savedAt, 0),
  };
}

class Profile {
  private d = load();
  private run: SavedRun | null = loadRun();
  private subs = new Set<() => void>();

  constructor() {
    // another tab changed it: reload
    try { addEventListener('storage', (e) => { if (e.key === KEY || e.key === RUN_KEY) { this.d = load(); this.run = loadRun(); this.emit(); } }); } catch { /* no window */ }
  }

  get shards(): number { return this.d.shards; }
  /** Shards earned over all time. */
  get totalEarned(): number { return this.d.earned; }

  onChange(fn: () => void): () => void { this.subs.add(fn); return () => this.subs.delete(fn); }
  private emit(): void { for (const f of this.subs) { try { f(); } catch (e) { console.error(e); } } }
  private save(): void { write(KEY, this.d); this.emit(); }

  // ---- talents
  has(id: string): boolean { return this.d.talents.includes(id); }
  canBuy(id: string): 'ok' | 'owned' | 'locked' | 'poor' | 'unknown' {
    const n = talents.get(id);
    if (!n) return 'unknown';
    if (this.has(id)) return 'owned';
    if (!n.requires.every((r) => this.has(r))) return 'locked';
    if (this.d.shards < n.cost) return 'poor';
    return 'ok';
  }
  buy(id: string): boolean {
    if (this.canBuy(id) !== 'ok') return false;
    this.d.shards -= talents.get(id)!.cost;
    this.d.talents.push(id);
    this.save();
    return true;
  }
  /** Debug / tests: forget every talent and refund nothing. */
  resetTalents(): void { this.d.talents = []; this.save(); }

  // ---- combos
  comboUnlocked(el: El, comboId: string): boolean {
    if (talents.starterCombo(el) === comboId) return true;
    const node = talents.comboNode(comboId);
    return node ? this.has(node.id) : true; // a combo with no node (added later by a kit) is free
  }
  isLearned(id: string): boolean { return this.d.learned.includes(id); }
  /** Returns true the first time. */
  learn(id: string): boolean {
    if (this.isLearned(id)) return false;
    this.d.learned.push(id); this.save();
    return true;
  }

  // ---- shards and stats
  addShards(n: number): void {
    n = Math.floor(n);
    if (n <= 0) return;
    this.d.shards += n; this.d.earned += n; this.save();
  }
  stats(el: El): ElStats { return this.d.stats[el] ?? emptyStats(); }
  private st(el: El): ElStats { return this.d.stats[el] ?? (this.d.stats[el] = emptyStats()); }
  runStarted(el: El): void { this.st(el).runs++; this.save(); }
  reachedIsland(el: El, island: number): void { const s = this.st(el); if (island > s.bestIsland) { s.bestIsland = island; this.save(); } }
  won(el: El, seconds: number): void {
    const s = this.st(el); s.wins++;
    if (seconds > 0 && (!s.bestTime || seconds < s.bestTime)) s.bestTime = seconds;
    this.save();
  }

  // ---- saved solo run
  savedRun(): SavedRun | null { return this.run; }
  saveRun(r: Omit<SavedRun, 'v' | 'savedAt'>): void {
    this.run = { ...r, v: VERSION, savedAt: Date.now() };
    write(RUN_KEY, this.run);
    this.emit();
  }
  clearRun(): void {
    if (!this.run && read(RUN_KEY) === null) return;
    this.run = null;
    try { localStorage.removeItem(RUN_KEY); } catch { /* storage off */ }
    this.emit();
  }

  /** Debug / tests. */
  dump(): unknown { return { ...this.d, run: this.run }; }
}

export const profile = new Profile();
