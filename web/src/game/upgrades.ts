import { El } from './elements';
import type { Stats } from './combat';
import { KS } from './flow';
import { TRANSFORMERS } from './kits/mods';
import { COMBOS } from './kits/combos';
import { POWERS } from './kits/powerdefs';

/**
 * Upgrades from treasure chests (won islands) and Shardstones. The old stat boosts are gone. Classes:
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

/** Three per element. Each changes what an ability does, not just its numbers. Only the ids in ROLL are ever offered. */
export const EVOLUTIONS: Record<El, Upgrade[]> = {
  [El.Fire]: [
    { id: 'evo1', name: 'Triple Ball', desc: 'Fireball splits into three balls in a fan', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Ring of Fire', desc: 'Close a Firebreak where it started to make a burning ring', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Flashpoint', desc: 'Flame Jet explodes where you let go', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Water]: [
    { id: 'evo1', name: 'Splitting Stream', desc: 'Your stream crashes into three extra water bolts', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Wake', desc: 'Surfing leaves puddles that speed you up', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Breaker Hop', desc: 'Hopping off your wave splashes and knocks enemies back', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Earth]: [
    { id: 'evo1', name: 'Rockfall', desc: 'Kicked boulders split in three on their first hit', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Bedrock', desc: 'Stone Step pillars are wider and last longer', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Forked Fissure', desc: 'Fissures fork in two at their end', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Lightning]: [
    { id: 'evo1', name: 'Triangle', desc: 'A third rod; three rods make an electric field', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Afterimage', desc: 'Blink leaves a rod behind', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Forked Bolt', desc: 'Headshot chains jump 3 times', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Air]: [
    { id: 'evo1', name: 'Steered Cyclone', desc: 'Your Cyclone follows your crosshair', kind: 'evolution', slot: 'Technique', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Boomerang', desc: 'Cutters fly back to you', kind: 'evolution', slot: 'Basic', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Second Wind', desc: 'Kills refill your hover fuel', kind: 'evolution', slot: 'Move', apply: (s) => { s.evo3 = true; } },
  ],
};

/** Big power with a built-in cost. Element-agnostic, each taken once. Their ids live in stats.mods. */
export const KEYSTONES: Upgrade[] = [
  { id: KS.glass, name: 'Glass Core', desc: 'Your first hit on each enemy deals triple damage', cost: '-40% max health', kind: 'keystone',
    apply: (s) => { s.maxHp = Math.round(s.maxHp * 0.6); s.mods.add(KS.glass); } },
  { id: KS.overflow, name: 'Overflow', desc: 'Your skill meter never drops below Surge', cost: 'Ultimate charges 30% slower', kind: 'keystone',
    apply: (s) => { s.ultGain *= 0.7; s.mods.add(KS.overflow); } },
  { id: KS.restless, name: 'Restless', desc: 'Every skill tier bonus is doubled', cost: 'Standing still drains your skill meter fast', kind: 'keystone',
    apply: (s) => { s.mods.add(KS.restless); } },
  { id: KS.trigger, name: 'Hair Trigger', desc: 'Using Shift cuts your technique cooldown by 2 s', cost: '-15% move speed', kind: 'keystone',
    apply: (s) => { s.speed *= 0.85; s.mods.add(KS.trigger); } },
  { id: KS.daredevil, name: 'Daredevil', desc: '+50% damage at Torrent skill or higher', cost: 'Getting hit costs twice the skill', kind: 'keystone',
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
 * What can roll, per hero: 7 ability changers (one on the Basic slot each), and 3 shared
 * keystones. Everything else stays defined (kits check c.hasMod(id)) but never rolls. Old saves that hold a
 * removed id still load: upgradeById replays whatever it knows and ignores the rest.
 */
export const ROLL: Record<El, string[]> = {
  [El.Fire]: ['evo2', 'evo3', 'fire.afterburner', 'fire.backdraft', 'fire.starburst', 'fire.cinder_rain', 'fire.cluster'],
  [El.Water]: ['evo1', 'evo3', 'water.spring_tide', 'water.geyser', 'water.maelstrom', 'water.surf_volley', 'water.undertow'],
  [El.Earth]: ['evo1', 'evo2', 'earth.quarry', 'earth.grinder', 'earth.skystone', 'earth.sentinel', 'earth.shard_storm'],
  [El.Lightning]: ['evo1', 'evo2', 'lightning.magnet_rods', 'lightning.phase_step', 'lightning.capacitor', 'lightning.thunderclap', 'lightning.live_wire'],
  [El.Air]: ['evo1', 'evo3', 'air.wind_wall', 'air.twin_cyclone', 'air.tailwind', 'air.storm_slam', 'air.slipstream'],
};
const KEYSTONE_ROLL: string[] = [KS.glass, KS.daredevil, KS.trigger];
const evoOwned = (s: Stats, id: string): boolean => (id === 'evo1' ? s.evo1 : id === 'evo2' ? s.evo2 : id === 'evo3' ? s.evo3 : false);

/**
 * Three cards, all ability changers, a new F power or a keystone:
 *  - a keystone on every third island pick (pickNo 2, 5, 8...) while any are left
 *  - while you have no F power, one is offered
 *  - `avoid`: ids on the screen being rerolled, kept out when there is anything else to offer
 *  - `shard`: a Shardstone pick: no keystones
 */
export function offers(el: El, s: Stats, taken: string[], pickNo = 0, avoid: string[] = [], shard = false, allow: (id: string) => boolean = () => true): Upgrade[] {
  const out: Upgrade[] = [];
  const prefer = (list: Upgrade[]) => { const f = list.filter((u) => !avoid.includes(u.id)); return f.length ? f : list; };

  const evos = EVOLUTIONS[el].filter((e) => ROLL[el].includes(e.id) && !evoOwned(s, e.id));
  const transformers = TRANSFORMERS[el].filter((t) => ROLL[el].includes(t.id) && !s.mods.has(t.id) && !taken.includes(t.id) && allow(t.id));
  const changers = shuffle(prefer([...evos, ...transformers]));
  const powers = shuffle(prefer(POWER_CARDS[el].filter((p) => p.id !== s.power)));
  const hasCombos = COMBOS[el].length > 0;
  const keystones = shuffle(prefer(KEYSTONES.filter((k) => KEYSTONE_ROLL.includes(k.id) && !s.mods.has(k.id) && allow(k.id) && (k.id !== KS.purist || hasCombos))));

  if (!shard && pickNo % 3 === 2 && keystones.length) out.push(keystones[0]);
  if (powers.length && (!s.power || Math.random() < 0.3)) out.push(powers.shift()!);
  while (out.length < 3 && changers.length) out.push(changers.shift()!);
  while (out.length < 3 && powers.length) out.push(powers.shift()!);
  while (out.length < 3 && keystones.length && !shard) { const k = keystones.pop()!; if (!out.includes(k)) out.push(k); }
  // the special cards land in random slots, never always first
  return shuffle(out);
}

/** Start-of-run pick (Prepared talent): three transformers you could take. */
export function transformerOffers(el: El, s: Stats, taken: string[], avoid: string[] = [], allow: (id: string) => boolean = () => true): Upgrade[] {
  const all = TRANSFORMERS[el].filter((t) => ROLL[el].includes(t.id) && !s.mods.has(t.id) && !taken.includes(t.id) && allow(t.id));
  // fresh cards first (a reroll shows new ones while there are any), then the rest
  return [...shuffle(all.filter((u) => !avoid.includes(u.id))), ...shuffle(all.filter((u) => avoid.includes(u.id)))].slice(0, 3);
}

/** Any upgrade of this element by id (to replay a saved run's picks). */
export function upgradeById(el: El, id: string): Upgrade | null {
  return EVOLUTIONS[el].find((u) => u.id === id) ?? TRANSFORMERS[el].find((u) => u.id === id)
    ?? KEYSTONES.find((u) => u.id === id) ?? POWER_CARDS[el].find((u) => u.id === id) ?? null;
}
