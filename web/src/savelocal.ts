import { profile } from './game/profile';
import { talents } from './game/talents';
import { changed, onSettings, settings } from './settings';
import { bindings, onBindings, setBindings } from './input/bindings';
import { canon, merge, SAVE_VERSION, type Payload } from './savedata';

/**
 * This computer's side of the save: builds a Payload (savedata.ts) from the browser save, and applies a
 * merged one back. Remembers when settings / key bindings were last changed so the newest copy wins.
 */

const META_KEY = 'shardborn.sync';
interface Meta { settingsAt: number; bindingsAt: number }
const meta: Meta = (() => {
  try {
    const m = JSON.parse(localStorage.getItem(META_KEY) ?? 'null') as Partial<Meta> | null;
    return { settingsAt: Number(m?.settingsAt) || 0, bindingsAt: Number(m?.bindingsAt) || 0 };
  } catch { return { settingsAt: 0, bindingsAt: 0 }; }
})();
const saveMeta = () => { try { localStorage.setItem(META_KEY, JSON.stringify(meta)); } catch { /* storage off */ } };

/** Talent cost for the merge (talents bought only on the other computer are paid for). */
export const talentCost = (id: string): number => talents.get(id)?.cost ?? 0;

/** The name from the older 'player' key (main.ts), for file names. */
export function playerName(): string {
  try { return String((JSON.parse(localStorage.getItem('player') ?? 'null') as { name?: string } | null)?.name ?? ''); } catch { return ''; }
}

let applying = false;
const subs = new Set<(kind: 'profile' | 'run' | 'settings') => void>();
let started = false;
/** Starts tracking changes (call once, after settings and bindings loaded). fn gets what changed. */
export function trackChanges(fn: (kind: 'profile' | 'run' | 'settings') => void): () => void {
  subs.add(fn);
  if (!started) {
    started = true;
    let first = true;
    onSettings(() => {
      if (first) { first = false; return; } // onSettings calls right away
      if (applying) return;
      meta.settingsAt = Date.now(); saveMeta(); emit('settings');
    });
    onBindings(() => { if (applying) return; meta.bindingsAt = Date.now(); saveMeta(); emit('settings'); });
    let lastRun = JSON.stringify(profile.savedRun());
    profile.onChange(() => {
      const r = JSON.stringify(profile.savedRun());
      const runChanged = r !== lastRun; lastRun = r;
      if (!applying) emit(runChanged ? 'run' : 'profile');
    });
  }
  return () => subs.delete(fn);
}
const emit = (k: 'profile' | 'run' | 'settings') => { for (const f of subs) { try { f(k); } catch (e) { console.error(e); } } };

/** Everything on this computer as one save. */
export function gather(name: string): Payload {
  const s = profile.snapshot();
  return {
    v: SAVE_VERSION, name, savedAt: Date.now(), profile: s.profile, run: s.run,
    settings: { ...settings } as unknown as Record<string, unknown>, settingsAt: meta.settingsAt,
    bindings: { ...bindings }, bindingsAt: meta.bindingsAt,
  };
}

/** Puts a (merged) save into this browser. Settings only when `withSettings` and they differ. Fires profile.onChange. */
export function apply(p: Payload, withSettings = true): void {
  const local = gather(p.name);
  applying = true;
  try {
    if (withSettings && p.settings && JSON.stringify(p.settings) !== JSON.stringify(local.settings)) {
      // only known settings of the same type (an old or odd copy can't break the game)
      const s = settings as unknown as Record<string, unknown>;
      for (const [k, v] of Object.entries(p.settings)) if (k in s && typeof s[k] === typeof v) s[k] = v;
      changed();
    }
    if (withSettings && p.bindings && JSON.stringify(p.bindings) !== JSON.stringify(local.bindings)) setBindings(p.bindings);
    if (withSettings) { meta.settingsAt = Math.max(meta.settingsAt, p.settingsAt); meta.bindingsAt = Math.max(meta.bindingsAt, p.bindingsAt); saveMeta(); }
    // profile.onChange still reaches every screen; only the change tracking above stays quiet
    if (canon({ ...local, profile: p.profile, run: p.run }) !== canon(local)) profile.replace(p.profile, p.run);
  } finally { applying = false; }
}

/** Merges another save into this computer (settings by newest-wins unless withSettings is false). Returns the result. */
export function mergeIn(other: Payload, name: string, withSettings = true): Payload {
  const m = merge(gather(name), other, talentCost);
  apply(m, withSettings);
  return m;
}
