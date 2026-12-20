import { El } from './elements';
import type { Stats } from './combat';
import { KS } from './flow';
import { TRANSFORMERS } from './kits/mods';
import { COMBOS } from './kits/combos';

/**
 * Upgrades picked after each won island (and from Echo drops). Four classes:
 *  - boost: numbers ("Stat boost", common)
 *  - evolution: your element's next step, changes how a move works ("Changes ability", rare)
 *  - transformer: from kits/mods.ts, swaps how one move works ("Changes ability", rare; kind is 'evolution')
 *  - keystone: element-agnostic, big power with a built-in cost ("Keystone: tradeoff", epic)
 */
export interface Upgrade {
  id: string; name: string; desc: string; kind: 'boost' | 'evolution' | 'keystone'; apply: (s: Stats) => void;
  /** Optional: which ability it changes ('Basic', 'Technique', 'Move', 'Slide', 'Ultimate'...), shown on the card. */
  slot?: string;
  /** Keystones: the cost, shown in red on the card. */
  cost?: string;
}

export type UpgradeClass = 'boost' | 'evolution' | 'transformer' | 'keystone';

// Each boost does two things, so it stands up next to an evolution: no pick is the obvious one.
export const BOOSTS: Upgrade[] = [
  { id: 'power', name: 'Power', desc: '+30% damage', kind: 'boost', apply: (s) => { s.dmg *= 1.3; } },
  { id: 'tempo', name: 'Tempo', desc: '+30% attack speed and +10% move speed', kind: 'boost', apply: (s) => { s.rate *= 1.3; s.speed *= 1.1; } },
  { id: 'focus', name: 'Focus', desc: 'Technique recharges 35% faster, ultimate 10% faster', kind: 'boost', apply: (s) => { s.cd *= 0.65; s.ultGain *= 1.1; } },
  { id: 'vigor', name: 'Vigor', desc: '+50 max health, and 4% of the damage you deal heals you', kind: 'boost', apply: (s) => { s.maxHp += 50; s.leech += 0.04; } },
  { id: 'reach', name: 'Reach', desc: 'Blasts and projectiles 40% bigger, +10% damage', kind: 'boost', apply: (s) => { s.size *= 1.4; s.dmg *= 1.1; } },
  { id: 'swift', name: 'Swift', desc: '+20% move speed and one extra movement charge', kind: 'boost', apply: (s) => { s.speed *= 1.2; s.extraCharges += 1; } },
  { id: 'momentum', name: 'Momentum', desc: 'Up to +45% damage while you move fast', kind: 'boost', apply: (s) => { s.momentum += 0.45; } },
  { id: 'battery', name: 'Battery', desc: 'Ultimate charges 35% faster, technique 15% faster', kind: 'boost', apply: (s) => { s.ultGain *= 1.35; s.cd *= 0.85; } },
];

/** Three per element, taken in order. Each changes what an ability does, not just its numbers. */
export const EVOLUTIONS: Record<El, Upgrade[]> = {
  [El.Fire]: [
    { id: 'evo1', name: 'Triple Lash', desc: 'Ember Lash splits into three ribbons of flame', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Ring of Fire', desc: 'Finish a Firebreak where you started it to close it into a burning ring', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Flashpoint', desc: 'Flame Jet explodes where you let go', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Water]: [
    { id: 'evo1', name: 'Splitting Stream', desc: 'Your stream crashes into three extra water bolts', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Wake', desc: 'Surfing leaves a trail of puddles (surf through them to go faster)', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Breaker Hop', desc: 'Hopping off your wave splashes down a burst that knocks enemies away', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Earth]: [
    { id: 'evo1', name: 'Rockfall', desc: 'Kicked boulders split into three on their first hit', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Bedrock', desc: 'Stone Step pillars are wider and last longer', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Forked Fissure', desc: 'Fissures fork in two at their end', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Lightning]: [
    { id: 'evo1', name: 'Triangle', desc: 'A third rod; three rods form an electric field', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Afterimage', desc: 'Blink leaves a rod behind', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Jumping Tether', desc: 'Tether jumps to a new enemy when its target dies', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Air]: [
    { id: 'evo1', name: 'Steered Cyclone', desc: 'Your Cyclone follows your crosshair', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Boomerang', desc: 'Cutters fly back to you', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Second Wind', desc: 'Kills refill your hover fuel', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo3 = true; } },
  ],
};

/** Big power with a built-in cost. Element-agnostic, each taken once. Their ids live in stats.mods. */
export const KEYSTONES: Upgrade[] = [
  { id: KS.glass, name: 'Glass Core', desc: '+60% damage', cost: '-40% max health', kind: 'keystone',
    apply: (s) => { s.dmg *= 1.6; s.maxHp = Math.round(s.maxHp * 0.6); s.mods.add(KS.glass); } },
  { id: KS.overflow, name: 'Overflow', desc: 'Flow never drops below Surge', cost: 'Ultimate charges 30% slower', kind: 'keystone',
    apply: (s) => { s.ultGain *= 0.7; s.mods.add(KS.overflow); } },
  { id: KS.restless, name: 'Restless', desc: 'Every Flow tier bonus is doubled', cost: 'Standing still drains Flow fast', kind: 'keystone',
    apply: (s) => { s.mods.add(KS.restless); } },
  { id: KS.trigger, name: 'Hair Trigger', desc: 'Technique and movement recharge 35% faster, +20% attack speed', cost: '-15% move speed', kind: 'keystone',
    apply: (s) => { s.cd *= 0.65; s.rate *= 1.2; s.speed *= 0.85; s.mods.add(KS.trigger); } },
  { id: KS.daredevil, name: 'Daredevil', desc: '+50% damage while at Torrent or higher', cost: 'Getting hit costs much more Flow', kind: 'keystone',
    apply: (s) => { s.mods.add(KS.daredevil); } },
  { id: KS.purist, name: 'Purist', desc: 'Combos give double Flow and ultimate charge', cost: 'Repeated moves go stale faster', kind: 'keystone',
    apply: (s) => { s.mods.add(KS.purist); } },
];

/** Which of the four classes an upgrade belongs to (transformers carry kind 'evolution'). */
export function classOf(u: Upgrade, el: El): UpgradeClass {
  if (u.kind === 'keystone') return 'keystone';
  if (u.kind === 'boost') return 'boost';
  return TRANSFORMERS[el].some((t) => t.id === u.id) ? 'transformer' : 'evolution';
}

const shuffle = <T>(a: T[]): T[] => { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };

/**
 * Three cards. Rules:
 *  - at least one ability-changing card (your next evolution or a transformer) while any are left
 *  - a keystone on every third pick (pickNo 2, 5, 8...) while any are left
 *  - boosts fill the rest (at most two of the same boost per run)
 *  - `avoid`: ids on the screen being rerolled, kept out when there is anything else to offer
 */
export function offers(el: El, s: Stats, taken: string[], pickNo = 0, avoid: string[] = []): Upgrade[] {
  const out: Upgrade[] = [];
  const prefer = (list: Upgrade[]) => { const f = list.filter((u) => !avoid.includes(u.id)); return f.length ? f : list; };

  const evo = !s.evo1 ? EVOLUTIONS[el][0] : !s.evo2 ? EVOLUTIONS[el][1] : !s.evo3 ? EVOLUTIONS[el][2] : null;
  const transformers = TRANSFORMERS[el].filter((t) => !s.mods.has(t.id) && !taken.includes(t.id));
  const changers = shuffle(prefer([...(evo ? [evo] : []), ...transformers]));
  const hasCombos = COMBOS[el].length > 0;
  const keystones = shuffle(prefer(KEYSTONES.filter((k) => !s.mods.has(k.id) && (k.id !== KS.purist || hasCombos))));
  const boosts = shuffle(prefer(BOOSTS.filter((b) => taken.filter((t) => t === b.id).length < 2)));

  if (pickNo % 3 === 2 && keystones.length) out.push(keystones[0]);
  if (changers.length) out.push(changers.shift()!);
  // a second ability card now and then, when there are several to choose from
  if (out.length < 3 && changers.length && Math.random() < 0.35) out.push(changers.shift()!);
  while (out.length < 3 && boosts.length) out.push(boosts.pop()!);
  while (out.length < 3 && changers.length) out.push(changers.shift()!);
  // the special cards land in random slots, never always first
  return shuffle(out);
}
