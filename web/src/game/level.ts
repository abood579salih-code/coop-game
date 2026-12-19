/**
 * Level 1 layout: "The Shattered Isles".
 * A chain of floating islands. Each island teaches or tests one thing, then a gate opens.
 * The storm spire on the boss island is visible from the start, so players always know where to go.
 *
 *   0 Landing      safe; pick element, practice on crystal dummies
 *   1 Tide Pools   first fight; water pools soak enemies, so every element can trigger a combo
 *   2 Pillar Court spitters shoot from range, pillars give cover
 *   3 The Rise     brute introduction on a high plateau, reached by a launch pad
 *   4 Stormheart   boss arena
 *
 * Coordinates: forward is -z. All shapes are flat circles or straight bridges, so walking,
 * enemy movement and networking stay simple and cheap.
 */

export interface Island { name: string; x: number; z: number; r: number; y: number; theme: number }
export interface Bridge { ax: number; az: number; bx: number; bz: number; w: number; ay: number; by: number; gate: number }
export interface Pool { x: number; z: number; r: number; island: number }
export interface Pillar { x: number; z: number; r: number; h: number; island: number }
export interface Pad { x: number; z: number; island: number; tx: number; tz: number; gate: number }

export const ISLANDS: Island[] = [
  { name: 'Landing', x: 0, z: 0, r: 11, y: 0, theme: 0 },
  { name: 'Tide Pools', x: 0, z: -44, r: 17, y: 1, theme: 1 },
  { name: 'Pillar Court', x: 30, z: -92, r: 19, y: 3, theme: 2 },
  { name: 'The Rise', x: 2, z: -146, r: 17, y: 7, theme: 3 },
  { name: 'Stormheart', x: 0, z: -206, r: 26, y: 9, theme: 4 },
];

/** Bridges. `gate` = index of the island whose fight must be won before this bridge opens (-1 = always open). */
export const BRIDGES: Bridge[] = [
  { ax: 0, az: -10, bx: 0, bz: -28, w: 4.5, ay: 0, by: 1, gate: -1 },
  { ax: 9, az: -58, bx: 22, bz: -75, w: 4, ay: 1, by: 3, gate: 1 },
  { ax: 1, az: -162, bx: 0, bz: -181, w: 6, ay: 7, by: 9, gate: 3 },
];

export const PADS: Pad[] = [
  // Launch pad at the far edge of Pillar Court throws you up onto The Rise.
  { x: 24, z: -108, island: 2, tx: 6, tz: -136, gate: 2 },
];

export const POOLS: Pool[] = [
  { x: 5, z: -3, r: 2.6, island: 0 },
  { x: -6, z: -40, r: 3.6, island: 1 },
  { x: 7, z: -48, r: 3, island: 1 },
  { x: 2, z: -35, r: 2.2, island: 1 },
  { x: 36, z: -88, r: 2.6, island: 2 },
  { x: -4, z: -150, r: 3, island: 3 },
];

export const PILLARS: Pillar[] = [
  { x: 22, z: -86, r: 1.6, h: 6, island: 2 },
  { x: 38, z: -98, r: 1.8, h: 7, island: 2 },
  { x: 30, z: -80, r: 1.3, h: 5, island: 2 },
  { x: 34, z: -104, r: 1.4, h: 5.5, island: 2 },
  { x: 20, z: -98, r: 1.2, h: 4.5, island: 2 },
  { x: -6, z: -140, r: 1.6, h: 5, island: 3 },
  { x: 10, z: -152, r: 1.8, h: 6, island: 3 },
  { x: -10, z: -200, r: 2, h: 7, island: 4 },
  { x: 11, z: -212, r: 2, h: 7, island: 4 },
];

/** Practice crystals on the landing island (they don't fight back and regrow). */
export const DUMMIES = [{ x: 5, z: -3 }, { x: -5, z: -4 }, { x: 0, z: -7 }];

export const BOSS_SPIRE = { x: 0, z: -224, y: 9 };

/** Where players appear when they join or after falling, per checkpoint (last cleared island). */
export function spawnPoint(checkpoint: number): { x: number; z: number; y: number } {
  const i = ISLANDS[Math.max(0, Math.min(checkpoint, ISLANDS.length - 1))];
  return checkpoint === 0 ? { x: 0, z: 4, y: 0 } : { x: i.x, z: i.z + i.r * 0.6, y: i.y };
}

/** Stone pillars raised by Earth players: temporary cover and platforms. Managed by zones.ts. */
export const DYN_PILLARS: { id: number; x: number; z: number; r: number; top: number }[] = [];

/**
 * Ground height at (x, z), or null if there is nothing to stand on. `open(gate)` says if a gated bridge is open.
 * Pass `y` (feet height) so raised pillars count as ground only when you are on top of them.
 */
export function groundAt(x: number, z: number, open: (gate: number) => boolean, y = -1e9): number | null {
  let best: number | null = null;
  for (const p of DYN_PILLARS) {
    if ((x - p.x) ** 2 + (z - p.z) ** 2 <= p.r * p.r && y >= p.top - 1.2) best = Math.max(best ?? -1e9, p.top);
  }
  for (const i of ISLANDS) {
    const dx = x - i.x, dz = z - i.z;
    if (dx * dx + dz * dz <= i.r * i.r) best = Math.max(best ?? -1e9, i.y);
  }
  for (const b of BRIDGES) {
    if (b.gate >= 0 && !open(b.gate)) continue;
    const t = segT(x, z, b.ax, b.az, b.bx, b.bz);
    const px = b.ax + (b.bx - b.ax) * t, pz = b.az + (b.bz - b.az) * t;
    if (Math.hypot(x - px, z - pz) <= b.w / 2) best = Math.max(best ?? -1e9, b.ay + (b.by - b.ay) * t);
  }
  return best;
}

/** Which island (index) a point is over, or -1 on a bridge or in the air. */
export function islandAt(x: number, z: number): number {
  for (let k = 0; k < ISLANDS.length; k++) {
    const i = ISLANDS[k];
    if ((x - i.x) ** 2 + (z - i.z) ** 2 <= i.r * i.r) return k;
  }
  return -1;
}

/** Pushes a circle of radius `r` out of pillars. Mutates and returns p. */
export function pushOutOfPillars(p: { x: number; z: number }, r: number, y = -1e9): { x: number; z: number } {
  const push = (c: { x: number; z: number; r: number }) => {
    const dx = p.x - c.x, dz = p.z - c.z;
    const d = Math.hypot(dx, dz), min = c.r + r;
    if (d < min && d > 1e-4) { p.x = c.x + (dx / d) * min; p.z = c.z + (dz / d) * min; }
  };
  for (const c of PILLARS) push(c);
  for (const c of DYN_PILLARS) if (y < c.top - 0.3) push(c);
  return p;
}

export function inPool(x: number, z: number): boolean {
  for (const p of POOLS) if ((x - p.x) ** 2 + (z - p.z) ** 2 < p.r * p.r) return true;
  return false;
}

export function segT(x: number, z: number, ax: number, az: number, bx: number, bz: number): number {
  const vx = bx - ax, vz = bz - az;
  const l2 = vx * vx + vz * vz;
  return l2 ? Math.max(0, Math.min(1, ((x - ax) * vx + (z - az) * vz) / l2)) : 0;
}

// ---- Encounters ------------------------------------------------------------

export enum Foe { Grunt = 0, Spitter = 1, Brute = 2, Boss = 3 }

/** Waves per island. Counts are for 1 player; more players add more foes and health. */
export const ENCOUNTERS: Record<number, Foe[][]> = {
  1: [
    [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
  ],
  2: [
    [Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Spitter, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Spitter, Foe.Spitter],
  ],
  3: [
    [Foe.Brute, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Brute, Foe.Brute, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt],
  ],
  4: [[Foe.Boss]],
};
