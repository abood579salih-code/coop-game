import { El } from './elements';
import type { Stats } from './combat';

/** Upgrades picked after each won island. Boosts are numbers; evolutions change how your moves work. */
export interface Upgrade { id: string; name: string; desc: string; kind: 'boost' | 'evolution'; apply: (s: Stats) => void }

const BOOSTS: Upgrade[] = [
  { id: 'power', name: 'Power', desc: '+25% damage', kind: 'boost', apply: (s) => { s.dmg *= 1.25; } },
  { id: 'tempo', name: 'Tempo', desc: '+25% attack speed', kind: 'boost', apply: (s) => { s.rate *= 1.25; } },
  { id: 'focus', name: 'Focus', desc: 'Technique recharges 30% faster', kind: 'boost', apply: (s) => { s.cd *= 0.7; } },
  { id: 'vigor', name: 'Vigor', desc: '+40 max health, fully healed', kind: 'boost', apply: (s) => { s.maxHp += 40; } },
  { id: 'reach', name: 'Reach', desc: 'Blasts and projectiles 35% bigger', kind: 'boost', apply: (s) => { s.size *= 1.35; } },
  { id: 'swift', name: 'Swift', desc: '+15% move speed, movement power recharges faster', kind: 'boost', apply: (s) => { s.speed *= 1.15; } },
  { id: 'battery', name: 'Battery', desc: 'Ultimate charges 50% faster', kind: 'boost', apply: (s) => { s.ultGain *= 1.5; } },
];

export const EVOLUTIONS: Record<El, [Upgrade, Upgrade]> = {
  [El.Fire]: [
    { id: 'evo1', name: 'Twin Flames', desc: 'Your fire darts fly in pairs', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Nova', desc: 'Flare Burst becomes a ring of fire all around you', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
  ],
  [El.Water]: [
    { id: 'evo1', name: 'Wave Lash', desc: 'Lashes become wide waves that sweep crowds away', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Riptide', desc: 'Tide Ring pulses three times', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
  ],
  [El.Earth]: [
    { id: 'evo1', name: 'Shatter', desc: 'Boulders burst into flying shards', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Spire Line', desc: 'Stone Spire erupts in a line of four', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
  ],
  [El.Lightning]: [
    { id: 'evo1', name: 'Fork', desc: 'Bolts jump to 3 more enemies', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Sky Strike', desc: 'Every 5th bolt calls lightning from the sky', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
  ],
  [El.Air]: [
    { id: 'evo1', name: 'Twin Blades', desc: 'Your wind blades fly in pairs', kind: 'evolution', apply: (s) => { s.evo1 = true; } },
    { id: 'evo2', name: 'Cyclone', desc: 'Tornadoes are bigger and last longer', kind: 'evolution', apply: (s) => { s.evo2 = true; } },
  ],
};

/** Three offers. Your next evolution is always one of them, so every pick moment feels like growth. */
export function offers(el: El, s: Stats, taken: string[]): Upgrade[] {
  const out: Upgrade[] = [];
  const evo = !s.evo1 ? EVOLUTIONS[el][0] : !s.evo2 ? EVOLUTIONS[el][1] : null;
  if (evo) out.push(evo);
  const pool = BOOSTS.filter((b) => taken.filter((t) => t === b.id).length < 2).sort(() => Math.random() - 0.5);
  while (out.length < 3 && pool.length) out.push(pool.pop()!);
  return out;
}
