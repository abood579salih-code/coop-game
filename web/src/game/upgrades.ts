import { El } from './elements';
import type { Stats } from './combat';

/** Upgrades picked after each won island. Boosts are numbers; evolutions change how your moves work. */
export interface Upgrade { id: string; name: string; desc: string; kind: 'boost' | 'evolution'; apply: (s: Stats) => void }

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
    { id: 'evo1', name: 'Triple Lash', desc: 'Ember Lash splits into three ribbons of flame', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Ring of Fire', desc: 'Finish a Firebreak where you started it to close it into a burning ring', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Flashpoint', desc: 'Flame Jet explodes where you let go', kind: 'evolution', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Water]: [
    { id: 'evo1', name: 'Splitting Stream', desc: 'Your stream crashes into three extra water bolts', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Wake', desc: 'Surfing leaves a trail of puddles (surf through them to go faster)', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Breaker Hop', desc: 'Hopping off your wave splashes down a burst that knocks enemies away', kind: 'evolution', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Earth]: [
    { id: 'evo1', name: 'Rockfall', desc: 'Kicked boulders split into three on their first hit', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Bedrock', desc: 'Stone Step pillars are wider and last longer', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Forked Fissure', desc: 'Fissures fork in two at their end', kind: 'evolution', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Lightning]: [
    { id: 'evo1', name: 'Triangle', desc: 'A third rod; three rods form an electric field', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Afterimage', desc: 'Blink leaves a rod behind', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Jumping Tether', desc: 'Tether jumps to a new enemy when its target dies', kind: 'evolution', apply: (s) => { s.evo3 = true; } },
  ],
  [El.Air]: [
    { id: 'evo1', name: 'Steered Cyclone', desc: 'Your Cyclone follows your crosshair', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Boomerang', desc: 'Cutters fly back to you', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
    { id: 'evo3', name: 'Second Wind', desc: 'Kills refill your hover fuel', kind: 'evolution', apply: (s) => { s.evo3 = true; } },
  ],
};

/** Three offers. Your next evolution is always one of them, so every pick moment feels like growth. */
export function offers(el: El, s: Stats, taken: string[]): Upgrade[] {
  const out: Upgrade[] = [];
  const evo = !s.evo1 ? EVOLUTIONS[el][0] : !s.evo2 ? EVOLUTIONS[el][1] : !s.evo3 ? EVOLUTIONS[el][2] : null;
  if (evo) out.push(evo);
  const pool = BOOSTS.filter((b) => taken.filter((t) => t === b.id).length < 2).sort(() => Math.random() - 0.5);
  while (out.length < 3 && pool.length) out.push(pool.pop()!);
  // the evolution lands in a random slot, never always first
  return out.sort(() => Math.random() - 0.5);
}
