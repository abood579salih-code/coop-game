import { BOSS_SPIRE, clearProps, BRIDGES, DUMMIES, ENCOUNTERS, Foe, ISLANDS, LEVEL, PILLARS, PLATFORMS, POOLS, SIDE, WALLS } from '../game/level';
import type { Bridge, Island, Pillar, Platform, Pool, SideMap, Wall } from '../game/level';
import { FROST } from './frost';

/**
 * The run's levels, played in order. Level data lives in plain tables; loadLevel() copies one into the
 * shared arrays in game/level.ts (in place, so every module that imported them sees the new level).
 */
export interface LevelData {
  name: string;
  islands: Island[]; bridges: Bridge[]; pools: Pool[]; pillars: Pillar[]; walls: Wall[]; platforms: Platform[];
  dummies: { x: number; z: number }[];
  bossSpire: { x: number; z: number; y: number };
  encounters: Record<number, Foe[][]>;
  rules: { hp: number; dmg: number; attunes: number[]; attuneChance: number; specials: Foe[]; bossAttune: number };
  /** The boss's name, for banners and the health bar. */
  boss: string;
  /** The optional side map (see SideMap). */
  side: SideMap;
}

const copy = <T>(a: T[]): T[] => a.map((o) => ({ ...o }));

/** Level 1 as defined in game/level.ts, captured before anything changes it. */
const VALLEY: LevelData = {
  name: 'Sunreach Valley',
  islands: copy(ISLANDS), bridges: copy(BRIDGES), pools: copy(POOLS), pillars: copy(PILLARS), walls: copy(WALLS), platforms: copy(PLATFORMS), dummies: copy(DUMMIES),
  bossSpire: { ...BOSS_SPIRE },
  encounters: Object.fromEntries(Object.entries(ENCOUNTERS).map(([k, v]) => [k, v.map((w) => [...w])])),
  rules: { hp: LEVEL.hp, dmg: LEVEL.dmg, attunes: [...LEVEL.attunes], attuneChance: LEVEL.attuneChance, specials: [...LEVEL.specials], bossAttune: LEVEL.bossAttune },
  boss: 'Stormheart',
  side: { ...SIDE, door: { ...SIDE.door }, exit: { ...SIDE.exit } },
};

export const LEVELS: LevelData[] = [VALLEY, FROST];

const fill = <T>(dst: T[], src: T[]) => { dst.length = 0; for (const o of src) dst.push(typeof o === 'object' ? { ...o } : o); };

/** Put every wall of the current level back up (a new run). */
export function resetWalls(): void { fill(WALLS, LEVELS[LEVEL.index].walls); }

/** Make level `i` the current one (data only; the world's visuals are rebuilt by World.setLevel). */
export function loadLevel(i: number): LevelData {
  const L = LEVELS[Math.max(0, Math.min(LEVELS.length - 1, i))];
  fill(ISLANDS, L.islands); fill(BRIDGES, L.bridges); fill(POOLS, L.pools); fill(PILLARS, L.pillars); fill(WALLS, L.walls); fill(PLATFORMS, L.platforms); fill(DUMMIES, L.dummies);
  Object.assign(BOSS_SPIRE, L.bossSpire);
  clearProps(); // the new world's build registers its own
  Object.assign(SIDE, { ...L.side, door: { ...L.side.door }, exit: { ...L.side.exit } });
  for (const k of Object.keys(ENCOUNTERS)) delete ENCOUNTERS[Number(k)];
  for (const [k, v] of Object.entries(L.encounters)) ENCOUNTERS[Number(k)] = v.map((w) => [...w]);
  Object.assign(LEVEL, { index: LEVELS.indexOf(L), name: L.name, boss: L.boss, ...L.rules, attunes: [...L.rules.attunes], specials: [...L.rules.specials] });
  return L;
}
