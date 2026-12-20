import { El } from './elements';
import type { Stats } from './combat';
import { KS } from './flow';
import { TRANSFORMERS } from './kits/mods';
import { COMBOS } from './kits/combos';
import { POWERS } from './kits/powerdefs';

/**
 * Upgrades picked after each won island (and from Shardstones). Five classes:
 *  - boost: numbers ("Stat boost", rare on the screen: at most one per pick, often none)
 *  - evolution: your element's next step, changes how a move works ("Changes ability")
 *  - transformer: from kits/mods.ts, changes how one move works ("Changes ability"; kind is 'evolution')
 *  - power: a new active ability on F, from kits/powerdefs.ts ("New power"; one slot, a new one replaces it)
 *  - keystone: element-agnostic, a new rule with a built-in cost ("Keystone: tradeoff")
 */
export interface Upgrade {
  id: string; name: string; desc: string; kind: 'boost' | 'evolution' | 'keystone' | 'power'; apply: (s: Stats) => void;
  /** Optional: which ability it changes ('Basic', 'Technique', 'Move', 'Slide', 'Ultimate'...), shown on the card. */
  slot?: string;
  /** Keystones: the cost, shown in red on the card. */
  cost?: string;
  /** Optional card rarity; defaults from its class (boost common, evolution/transformer rare, keystone epic). */
  rarity?: 'common' | 'rare' | 'epic' | 'legendary';
  /** Optional short category shown on the card ("Damage", "Survival"...); defaults from the boost id or slot. */
  tag?: string;
}

export type UpgradeClass = 'boost' | 'evolution' | 'transformer' | 'keystone' | 'power';

/** New powers as upgrade cards (taking one replaces the power you had). */
export const POWER_CARDS: Record<El, Upgrade[]> = Object.fromEntries(Object.entries(POWERS).map(([el, list]) => [el, list.map((p): Upgrade => ({
  id: p.id, name: p.name, desc: p.desc, kind: 'power', slot: 'F', apply: (s) => { s.power = p.id; },
}))])) as Record<El, Upgrade[]>;

// Each boost does two things, so it stands up next to an evolution: no pick is the obvious one.
export const BOOSTS: Upgrade[] = [
  { id: 'power', name: 'Power', desc: '+30% damage', kind: 'boost', apply: (s) => { s.dmg *= 1.3; } },
  { id: 'tempo', name: 'Tempo', desc: '+30% attack speed and +10% move speed', kind: 'boost', apply: (s) => { s.rate *= 1.3; s.speed *= 1.1; } },
  { id: 'focus', name: 'Focus', desc: 'Technique recharges 35% faster, ultimate 10% faster', kind: 'boost', apply: (s) => { s.cd *= 0.65; s.ultGain *= 1.1; } },
  { id: 'vigor', name: 'Vigor', desc: '+40 max health, and 1.5% of the damage you deal heals you (at most 4 per second)', kind: 'boost', apply: (s) => { s.maxHp += 40; s.leech += 0.015; } },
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
  { id: KS.glass, name: 'Glass Core', desc: 'Your first hit on every enemy lands for triple damage: open each fight with your heaviest move', cost: '-40% max health', kind: 'keystone',
    apply: (s) => { s.maxHp = Math.round(s.maxHp * 0.6); s.mods.add(KS.glass); } },
  { id: KS.overflow, name: 'Overflow', desc: 'Your skill meter never drops below Surge', cost: 'Ultimate charges 30% slower', kind: 'keystone',
    apply: (s) => { s.ultGain *= 0.7; s.mods.add(KS.overflow); } },
  { id: KS.restless, name: 'Restless', desc: 'Every skill tier bonus is doubled', cost: 'Standing still drains your skill meter fast', kind: 'keystone',
    apply: (s) => { s.mods.add(KS.restless); } },
  { id: KS.trigger, name: 'Hair Trigger', desc: 'Every time you use your movement power (Shift), your technique cooldown drops by 2 s: weave them together', cost: '-15% move speed', kind: 'keystone',
    apply: (s) => { s.speed *= 0.85; s.mods.add(KS.trigger); } },
  { id: KS.daredevil, name: 'Daredevil', desc: '+50% damage while at Torrent or higher', cost: 'Getting hit costs twice as much skill', kind: 'keystone',
    apply: (s) => { s.mods.add(KS.daredevil); } },
  { id: KS.purist, name: 'Purist', desc: 'Combos give double skill and ultimate charge', cost: 'Combo cooldowns are 50% longer', kind: 'keystone',
    apply: (s) => { s.mods.add(KS.purist); } },
];

/** Which class an upgrade belongs to (transformers carry kind 'evolution'). */
export function classOf(u: Upgrade, el: El): UpgradeClass {
  if (u.kind === 'keystone') return 'keystone';
  if (u.kind === 'boost') return 'boost';
  if (u.kind === 'power') return 'power';
  return TRANSFORMERS[el].some((t) => t.id === u.id) ? 'transformer' : 'evolution';
}

const shuffle = <T>(a: T[]): T[] => { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };

/**
 * Three cards. The point of a pick is to play differently, so numbers are the exception:
 *  - at most ONE stat boost per screen, and only on about a third of them (never on a Shardstone pick)
 *  - a keystone on every third island pick (pickNo 2, 5, 8...) while any are left
 *  - everything else is an ability changer (your next evolution, a transformer) or a new F power
 *  - while you have no F power, one is always offered
 *  - `avoid`: ids on the screen being rerolled, kept out when there is anything else to offer
 *  - `shard`: a Shardstone pick: only ability changers and new powers
 */
export function offers(el: El, s: Stats, taken: string[], pickNo = 0, avoid: string[] = [], shard = false, allow: (id: string) => boolean = () => true): Upgrade[] {
  const out: Upgrade[] = [];
  const prefer = (list: Upgrade[]) => { const f = list.filter((u) => !avoid.includes(u.id)); return f.length ? f : list; };

  const evo = !s.evo1 ? EVOLUTIONS[el][0] : !s.evo2 ? EVOLUTIONS[el][1] : !s.evo3 ? EVOLUTIONS[el][2] : null;
  const transformers = TRANSFORMERS[el].filter((t) => !s.mods.has(t.id) && !taken.includes(t.id) && allow(t.id));
  const changers = shuffle(prefer([...(evo ? [evo] : []), ...transformers]));
  const powers = shuffle(prefer(POWER_CARDS[el].filter((p) => p.id !== s.power)));
  const hasCombos = COMBOS[el].length > 0;
  const keystones = shuffle(prefer(KEYSTONES.filter((k) => !s.mods.has(k.id) && allow(k.id) && (k.id !== KS.purist || hasCombos))));
  const boosts = shuffle(prefer(BOOSTS.filter((b) => taken.filter((t) => t === b.id).length < 2)));

  if (!shard && pickNo % 3 === 2 && keystones.length) out.push(keystones[0]);
  if (powers.length && (!s.power || Math.random() < 0.45)) out.push(powers.shift()!);
  if (!shard && out.length < 3 && boosts.length && Math.random() < 0.35) out.push(boosts.pop()!);
  while (out.length < 3 && changers.length) out.push(changers.shift()!);
  while (out.length < 3 && powers.length) out.push(powers.shift()!);
  // only when every ability changer is taken: numbers fill the gap
  while (out.length < 3 && boosts.length && !out.some((u) => u.kind === 'boost')) out.push(boosts.pop()!);
  while (out.length < 3 && keystones.length > 1 && !shard) { const k = keystones.pop()!; if (!out.includes(k)) out.push(k); }
  while (out.length < 3 && boosts.length) out.push(boosts.pop()!);
  // the special cards land in random slots, never always first
  return shuffle(out);
}

/** Start-of-run pick (Prepared talent): three transformers you could take. */
export function transformerOffers(el: El, s: Stats, taken: string[], avoid: string[] = [], allow: (id: string) => boolean = () => true): Upgrade[] {
  const all = TRANSFORMERS[el].filter((t) => !s.mods.has(t.id) && !taken.includes(t.id) && allow(t.id));
  // fresh cards first (a reroll shows new ones while there are any), then the rest
  return [...shuffle(all.filter((u) => !avoid.includes(u.id))), ...shuffle(all.filter((u) => avoid.includes(u.id)))].slice(0, 3);
}

/** Any upgrade of this element by id (to replay a saved run's picks). */
export function upgradeById(el: El, id: string): Upgrade | null {
  return BOOSTS.find((u) => u.id === id) ?? EVOLUTIONS[el].find((u) => u.id === id) ?? TRANSFORMERS[el].find((u) => u.id === id)
    ?? KEYSTONES.find((u) => u.id === id) ?? POWER_CARDS[el].find((u) => u.id === id) ?? null;
}
