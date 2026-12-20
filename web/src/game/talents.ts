import { El, ELEMENTS } from './elements';
import { COMBOS } from './kits/combos';
import { TRANSFORMERS } from './kits/mods';
import { KS } from './flow';

/**
 * TALENT TREE: permanent unlocks bought with Shards (earned by playing, kept in the profile, see profile.ts).
 * Mostly unlocks and sidegrades, with only small power: the game must not get easier just by grinding.
 *
 * ---- API for the tree screen (UI thread) ----
 *   import { talents } from './game/talents';
 *   import { profile } from './game/profile';
 *   talents.list()            -> every node (core tree + all five element trees)
 *   talents.list('core')      -> the shared Core tree only
 *   talents.list(El.Fire)     -> one element's tree only
 *   talents.get(id)           -> one node or null
 *   talents.starterCombo(el)  -> the combo id each hero starts with (not a node: always unlocked)
 *   profile.shards            -> Shards to spend
 *   profile.has(id)           -> bought?
 *   profile.canBuy(id)        -> 'ok' | 'owned' | 'locked' (a required node is missing) | 'poor' (not enough Shards) | 'unknown'
 *   profile.buy(id)           -> true if bought (spends Shards, saves, fires change listeners)
 *   profile.onChange(fn)      -> fn() after any change (buy, Shards earned, stats); returns an unsubscribe function
 *
 * ---- Node shape ----
 *   id        unique, stable (saved in profiles: never rename)
 *   name      short title
 *   desc      one sentence: what it does
 *   cost      Shards
 *   requires  ids that must be bought first (ALL of them); [] = a root
 *   el        element trees only (absent on Core nodes)
 *   kind      'combo' (unlocks a combo) | 'unlock' (adds cards to the pick pool) | 'sidegrade' (a different way to
 *             play, not stronger) | 'power' (start-of-run choice) | 'stat' (small number)
 *   icon      icon hint: one of 'combo' 'card' 'keystone' 'heart' 'reroll' 'gem' 'drop' 'shield' 'bolt' 'star' 'power' 'clock'
 *   row, col  layout hint: row 0 = roots, deeper rows need the rows above; col 0..2 left to right
 *   combo     (kind 'combo') the combo id it unlocks (kits/combos.ts)
 *   cards     (kind 'unlock') the upgrade ids it adds to the pick pool
 */

export type TalentKind = 'combo' | 'unlock' | 'sidegrade' | 'power' | 'stat';
export interface TalentNode {
  id: string; name: string; desc: string; cost: number; requires: string[]; el?: El; kind: TalentKind; icon: string;
  row: number; col: number;
  combo?: string;
  cards?: string[];
}

/** Core node ids (game code checks these with profile.has). */
export const T = {
  vital1: 'core.vital1', vital2: 'core.vital2', second: 'core.second_chance',
  reroll: 'core.reroll', prepared: 'core.prepared', codex: 'core.codex',
  scavenger: 'core.scavenger', prospector: 'core.prospector', steady: 'core.steady', headstart: 'core.headstart',
  comboCd: 'core.combo_cd',
} as const;

/** Per-element node ids. */
export const elId = (el: El, what: 'power' | 'attune') => `${EL_KEY[el]}.${what}`;
const EL_KEY: Record<El, string> = { [El.Fire]: 'fire', [El.Water]: 'water', [El.Earth]: 'earth', [El.Lightning]: 'lightning', [El.Air]: 'air' };

/** The combo each hero starts with: the simplest input of its three, so the first one teaches the idea. */
const STARTER: Record<El, string> = {
  [El.Fire]: 'fire.kindling',        // LMB, LMB, wait for the flare, LMB
  [El.Water]: 'water.whirlpool',     // hold RMB, sweep a full circle
  [El.Earth]: 'earth.avalanche',     // slide, RMB
  [El.Lightning]: 'lightning.ricochet', // tether until it peaks, Shift
  [El.Air]: 'air.twister',           // Cutter, RMB while it flies
};

/** Transformers that start locked (two per element): the most situational ones, so a new player's picks stay readable. */
const LOCKED_TF: Record<El, [string, string]> = {
  [El.Fire]: ['fire.cinder_rain', 'fire.starburst'],
  [El.Water]: ['water.surf_volley', 'water.maelstrom'],
  [El.Earth]: ['earth.skystone', 'earth.sentinel'],
  [El.Lightning]: ['lightning.magnet_rods', 'lightning.capacitor'],
  [El.Air]: ['air.twin_cyclone', 'air.storm_slam'],
};
/** Keystones that start locked: the four that play off the skill meter (learn the meter first). */
const LOCKED_KS = [KS.overflow, KS.restless, KS.daredevil, KS.purist];

const CORE: TalentNode[] = [
  { id: T.vital1, name: 'Hardy', desc: '+5% max health', cost: 20, requires: [], kind: 'stat', icon: 'heart', row: 0, col: 0 },
  { id: T.reroll, name: 'Second Look', desc: 'One more reroll on every pick screen (2 instead of 1)', cost: 30, requires: [], kind: 'unlock', icon: 'reroll', row: 0, col: 1 },
  { id: T.scavenger, name: 'Scavenger', desc: 'Enemies you hit sometimes leave an extra drop, for you only (6%)', cost: 25, requires: [], kind: 'stat', icon: 'drop', row: 0, col: 2 },
  { id: T.vital2, name: 'Sturdy', desc: '+10% max health (instead of +5%)', cost: 45, requires: [T.vital1], kind: 'stat', icon: 'heart', row: 1, col: 0 },
  { id: T.prepared, name: 'Prepared', desc: 'Start every run by choosing one of three transformers', cost: 50, requires: [T.reroll], kind: 'sidegrade', icon: 'card', row: 1, col: 1 },
  { id: T.steady, name: 'Steady Nerves', desc: 'Taking a hit costs 10 skill instead of 15', cost: 35, requires: [T.scavenger], kind: 'stat', icon: 'shield', row: 1, col: 2 },
  { id: T.headstart, name: 'Head Start', desc: 'Start every run with 30% ultimate charge', cost: 30, requires: [T.vital1], kind: 'stat', icon: 'bolt', row: 2, col: 0 },
  { id: T.codex, name: 'Keystone Codex', desc: 'Overflow, Restless, Daredevil and Purist join the keystone pool', cost: 40, requires: [T.prepared], kind: 'unlock', icon: 'keystone', row: 2, col: 1, cards: [...LOCKED_KS] },
  { id: T.prospector, name: 'Prospector', desc: 'Elites you hit have an extra 8% chance to leave you a Shardstone', cost: 45, requires: [T.scavenger], kind: 'stat', icon: 'gem', row: 2, col: 2 },
  { id: T.second, name: 'Second Chance', desc: 'Solo only: once per run, when you go down you get back up with 35% health', cost: 60, requires: [T.vital2], kind: 'stat', icon: 'star', row: 3, col: 0 },
  { id: T.comboCd, name: 'Muscle Memory', desc: 'Combo cooldowns are 15% shorter', cost: 50, requires: [T.codex], kind: 'stat', icon: 'clock', row: 3, col: 1 },
];

function elementTree(el: El): TalentNode[] {
  const k = EL_KEY[el];
  const combos = COMBOS[el].filter((c) => c.id !== STARTER[el]);
  const tf = LOCKED_TF[el].map((id) => TRANSFORMERS[el].find((t) => t.id === id));
  const out: TalentNode[] = [];
  const [c1, c2] = combos;
  if (c1) out.push({ id: `combo:${c1.id}`, name: c1.name, desc: `Unlock the ${c1.name} combo: ${c1.input}`, cost: 40, requires: [], el, kind: 'combo', icon: 'combo', row: 0, col: 0, combo: c1.id });
  if (c2) out.push({ id: `combo:${c2.id}`, name: c2.name, desc: `Unlock the ${c2.name} combo: ${c2.input}`, cost: 70, requires: c1 ? [`combo:${c1.id}`] : [], el, kind: 'combo', icon: 'combo', row: 1, col: 0, combo: c2.id });
  const [t1, t2] = tf;
  if (t1) out.push({ id: `${k}.tf1`, name: t1.name, desc: `${t1.name} joins your pick pool (${t1.slot}): ${t1.desc}`, cost: 25, requires: [], el, kind: 'unlock', icon: 'card', row: 0, col: 2, cards: [t1.id] });
  if (t2) out.push({ id: `${k}.tf2`, name: t2.name, desc: `${t2.name} joins your pick pool (${t2.slot}): ${t2.desc}`, cost: 35, requires: t1 ? [`${k}.tf1`] : [], el, kind: 'unlock', icon: 'card', row: 1, col: 2, cards: [t2.id] });
  out.push({ id: elId(el, 'power'), name: 'Chosen Power', desc: 'Start every run by choosing your F power', cost: 35, requires: t1 ? [`${k}.tf1`] : [], el, kind: 'power', icon: 'power', row: 1, col: 1 });
  out.push({ id: elId(el, 'attune'), name: 'Attunement', desc: '+5% damage with this hero', cost: 60, requires: [...(c1 ? [`combo:${c1.id}`] : []), elId(el, 'power')], el, kind: 'stat', icon: 'star', row: 2, col: 1 });
  return out;
}

const ALL: TalentNode[] = [...CORE, ...ELEMENTS.flatMap(elementTree)];
const BY_ID = new Map(ALL.map((n) => [n.id, n]));

export const talents = {
  /** No argument: every node. 'core': the shared tree. An element: its tree. */
  list(which?: El | 'core'): TalentNode[] {
    if (which === undefined) return ALL;
    if (which === 'core') return CORE;
    return ALL.filter((n) => n.el === which);
  },
  get(id: string): TalentNode | null { return BY_ID.get(id) ?? null; },
  starterCombo(el: El): string { return STARTER[el]; },
  /** Talent node that unlocks a combo ('' for a starter combo or an unknown id). */
  comboNode(comboId: string): TalentNode | null { return BY_ID.get(`combo:${comboId}`) ?? null; },
  /** Upgrade ids kept out of the pick pool until a node adds them. */
  lockedCards(el: El): string[] { return [...LOCKED_TF[el], ...LOCKED_KS]; },
};
