import { Foe, growLevel, rimSteps, terrace } from '../game/level';
import type { Island } from '../game/level';
import type { LevelData } from './index';
import { El } from '../game/elements';

/**
 * Level 2: "Rimefall Pass". A frozen mountain pass at sunset, walked from a snowy camp up to the Crown.
 * One connected route like level 1 (no floating islands): wide snow paths climb between flat areas,
 * canyon walls of blue granite with snow ledges all around.
 *
 *   0 Camp            snowy camp at the foot of the pass
 *   1 Frozen Lake     ice pools: fire melts them into water that soaks; fliers hunt over the ice
 *   2 Shattered Halls broken ice halls; crystal pillars for cover, shields and mirrors
 *   3 Avalanche Ridge a long ridge; armoured rollers come down it
 *   4 The Crown       the summit; the Rime Colossus
 */
const ISL: Island[] = [
    { name: 'Camp', x: 0, z: 0, r: 14, y: 0, theme: 0 },
    { name: 'Frozen Lake', x: -6, z: -46, r: 19, y: 1, theme: 1 },
    { name: 'Shattered Halls', x: 22, z: -98, r: 19, y: 4, theme: 2 },
    { name: 'Avalanche Ridge', x: 0, z: -150, r: 17, y: 8, theme: 3 },
    { name: 'The Crown', x: 6, z: -210, r: 26, y: 11, theme: 4 },
    // side map: a frozen mirror hall west of the ridge, sealed in by cliffs
    { name: 'Mirror Duel', x: -56, z: -120, r: 13, y: 6, theme: 2, side: true },
  ];

export const FROST: LevelData = {
  name: 'Rimefall Pass',
  islands: ISL,

  bridges: [
    { ax: 0, az: -8, bx: -4, bz: -30, w: 11, ay: 0, by: 1, gate: -1 },
    { ax: -2, az: -62, bx: 16, bz: -82, w: 10, ay: 1, by: 4, gate: 1 },
    { ax: 18, az: -115, bx: 6, bz: -136, w: 10, ay: 4, by: 8, gate: 2 },
    { ax: 2, az: -164, bx: 5, bz: -186, w: 12, ay: 8, by: 11, gate: 3 },
  ],
  pools: [
    { x: -11, z: -42, r: 4, island: 1, frozen: true },
    { x: 1, z: -50, r: 3.4, island: 1, frozen: true },
    { x: -14, z: -53, r: 2.8, island: 1, frozen: true },
    { x: -3, z: -37, r: 2.4, island: 1, frozen: true },
    { x: 29, z: -92, r: 2.6, island: 2, frozen: true },
    { x: -6, z: -154, r: 3, island: 3, frozen: true },
    { x: 14, z: -200, r: 3.2, island: 4, frozen: true },
    { x: -6, z: -218, r: 3.2, island: 4, frozen: true },
  ],
  pillars: [
    { x: 14, z: -92, r: 1.6, h: 6, island: 2 },
    { x: 30, z: -104, r: 1.8, h: 7, island: 2 },
    { x: 22, z: -86, r: 1.3, h: 5, island: 2 },
    { x: 26, z: -111, r: 1.4, h: 5.5, island: 2 },
    { x: 12, z: -104, r: 1.2, h: 4.5, island: 2 },
    { x: -7, z: -143, r: 1.6, h: 5, island: 3 },
    { x: 9, z: -157, r: 1.8, h: 6, island: 3 },
    { x: -5, z: -204, r: 2, h: 7, island: 4 },
    { x: 18, z: -216, r: 2, h: 7, island: 4 },
    // Mirror Duel: crystal columns to break the champion's line of sight
    { x: -52, z: -116, r: 1.3, h: 6, island: 5 },
    { x: -60, z: -124, r: 1.3, h: 6, island: 5 },
    // colliders for the Crown's giant crystals (drawn by env2/frost.ts around bossSpire)
    { x: 6, z: -232, r: 4.5, h: 40, island: 4, hidden: true },
    { x: -1, z: -230, r: 3.2, h: 30, island: 4, hidden: true },
    { x: 13, z: -230, r: 3.2, h: 30, island: 4, hidden: true },
  ],
  walls: [
    // Camp: a log fence and an ice wall to try
    { ax: -10, az: -3, bx: -7, bz: -7, t: 0.7, h: 2.4, mat: 'wood', island: 0 },
    { ax: 8, az: -3, bx: 10, bz: -7, t: 1, h: 2.6, mat: 'ice', island: 0 },
    // Frozen Lake: ice ridges pushed up on the lake, a fishing hut wall
    { ax: 4, az: -39, bx: 7, bz: -44, t: 1, h: 2.6, mat: 'ice', island: 1 },
    { ax: -18, az: -44, bx: -18, bz: -48, t: 1, h: 2.6, mat: 'ice', island: 1 },
    { ax: -9, az: -57, bx: -5, bz: -59, t: 1, h: 2.6, mat: 'ice', island: 1 },
    { ax: 6, az: -52, bx: 9, bz: -48, t: 0.7, h: 2.4, mat: 'wood', island: 1 },
    // Shattered Halls: roofless stone halls with frozen-over doorways and an iron grate
    { ax: 15, az: -99, bx: 21, bz: -98, t: 1.1, h: 3, mat: 'stone', island: 2 },
    { ax: 28, az: -92, bx: 34, bz: -94, t: 1.1, h: 3, mat: 'stone', island: 2 },
    { ax: 34, az: -94, bx: 36, bz: -99, t: 1, h: 3, mat: 'ice', island: 2 },
    { ax: 18, az: -106, bx: 21, bz: -108, t: 0.5, h: 2.8, mat: 'metal', island: 2 },
    { ax: 8, az: -96, bx: 9, bz: -100, t: 1, h: 2.8, mat: 'ice', island: 2 },
    // Avalanche Ridge: snow fences and a buried wall
    { ax: -13, az: -145, bx: -11, bz: -150, t: 0.7, h: 2.5, mat: 'wood', island: 3 },
    { ax: 6, az: -146, bx: 11, bz: -145, t: 0.7, h: 2.5, mat: 'wood', island: 3 },
    { ax: -3, az: -143, bx: 1, bz: -142, t: 1.1, h: 2.8, mat: 'stone', island: 3 },
    { ax: 13, az: -151, bx: 14, bz: -156, t: 1, h: 2.6, mat: 'ice', island: 3 },
    // The Crown: iron rods
    { ax: -11, az: -210, bx: -10, bz: -207, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
    { ax: 22, az: -206, bx: 23, bz: -209, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
    { ax: -4, az: -196, bx: -2, bz: -194, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
    { ax: 13, az: -193, bx: 16, bz: -194, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
  ],
  platforms: [
    { x: -9, z: 6, r: 2.2, h: 1.2, island: 0, kind: 'rock' },
    // Frozen Lake: a tilted ice floe and a rock shelf
    { x: -15, z: -38, w: 5, d: 4, yaw: 0.3, h: 1.4, island: 1, kind: 'ice' },
    { x: 8, z: -56, w: 4, d: 4, h: 2.4, island: 1, kind: 'rock' },
    ...rimSteps(ISL, 1, [[1.2, 1.2], [1.55, 2.4], [1.9, 3.4]], 'ice'),
    // upper tier: a rock walkway above the lake shore, steps up its inner face
    ...terrace(ISL, 1, -2.69, 12, 4.2, 'rock'),
    // Shattered Halls: rooftops and a tower
    { x: 31, z: -86, w: 5, d: 4, yaw: 0.2, h: 3, island: 2, kind: 'ruin' },
    { x: 12, z: -110, w: 4, d: 5, h: 2.6, island: 2, kind: 'ruin' },
    { x: 33, z: -104, r: 2, h: 5, island: 2, kind: 'ruin', climb: false },
    // upper tier: a broken gallery along the hall wall
    ...terrace(ISL, 2, -1.04, 12, 4.2, 'ruin'),
    // Avalanche Ridge
    ...rimSteps(ISL, 3, [[-1.8, 1.2], [-2.18, 2.4], [-2.55, 3.6]], 'rock'),
    { x: 12, z: -142, w: 4, d: 4, h: 3.6, island: 3, kind: 'rock', climb: false },
    // The Crown: ice floes to hop onto
    { x: -12, z: -218, r: 2.5, h: 1.4, island: 4, kind: 'ice' },
    { x: 22, z: -214, r: 2.5, h: 1.4, island: 4, kind: 'ice' },
    // Mirror Duel: four low ice daises round the hall, to dodge the champion's lanes from above
    ...rimSteps(ISL, 5, [[0.8, 1.3], [2.37, 1.3], [3.94, 1.3], [5.5, 1.3]], 'ice'),
  ],
  dummies: [],
  bossSpire: { x: 6, z: -230, y: 11 },
  side: { kind: 'duel', island: 5, door: { x: -12, z: -140, island: 3 }, exit: { x: -56, z: -125 } },
  encounters: {
    1: [
      [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Skywing, Foe.Skywing],
      [Foe.Skywing, Foe.Skywing, Foe.Skywing, Foe.Shellback, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    ],
    2: [
      [Foe.Bulwark, Foe.Prism, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
      [Foe.Bulwark, Foe.Bulwark, Foe.Skywing, Foe.Skywing, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
      [Foe.Brute, Foe.Prism, Foe.Prism, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    ],
    3: [
      [Foe.Shellback, Foe.Shellback, Foe.Shellback, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
      [Foe.Prism, Foe.Bulwark, Foe.Skywing, Foe.Skywing, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
      [Foe.Brute, Foe.Brute, Foe.Shellback, Foe.Shellback, Foe.Skywing, Foe.Skywing, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    ],
    4: [[Foe.Boss]],
    // Mirror Duel: one champion (a Prism grown huge; see enemies.ts champion)
    5: [[Foe.Prism]],
  },
  // tougher than the valley; frost, blizzard and ember foes (Lightning, Fire and Water each have prey here)
  rules: { hp: 1.35, dmg: 1.25, attunes: [El.Water, El.Air, El.Fire], attuneChance: 0.45, specials: [Foe.Bulwark, Foe.Shellback, Foe.Skywing, Foe.Prism], bossAttune: El.Water },
  boss: 'Rime Colossus',
};
growLevel(FROST);
