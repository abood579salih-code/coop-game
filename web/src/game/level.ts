/**
 * Level 1 layout: "Sunreach Valley".
 * One connected place you walk through: a beach cove, tide pools, old ruins, a cliff terrace
 * and the storm summit. Wide paths join the areas; a rock gate blocks each path until the
 * area before it is won. Canyon walls surround everything, so there is nothing to fall off.
 *
 *   0 Landing      beach cove; pick element, practice on crystal dummies
 *   1 Tide Pools   first fight; water pools soak enemies, so every element can trigger a combo
 *   2 Pillar Court ruins; spitters shoot from range, columns give cover
 *   3 The Rise     cliff terrace, brute introduction
 *   4 Stormheart   boss arena on the summit
 *
 * Coordinates: forward is -z. Areas are flat; paths are ramps between them.
 */

export interface Island { name: string; x: number; z: number; r: number; y: number; theme: number }
/** A walkable path (ramp) between areas. `gate` = area whose fight opens it (-1 = always open). */
export interface Bridge { ax: number; az: number; bx: number; bz: number; w: number; ay: number; by: number; gate: number }
export interface Pool { x: number; z: number; r: number; island: number }
export interface Pillar { x: number; z: number; r: number; h: number; island: number }

export const ISLANDS: Island[] = [
  { name: 'Landing', x: 0, z: 0, r: 14, y: 0, theme: 0 },
  { name: 'Tide Pools', x: 0, z: -44, r: 17, y: 1, theme: 1 },
  { name: 'Pillar Court', x: 30, z: -92, r: 19, y: 3, theme: 2 },
  { name: 'The Rise', x: 2, z: -146, r: 17, y: 7, theme: 3 },
  { name: 'Stormheart', x: 0, z: -206, r: 26, y: 9, theme: 4 },
];

/** Paths. Each starts inside one area and ends inside the next, so the ground is continuous. */
export const BRIDGES: Bridge[] = [
  { ax: 0, az: -8, bx: 0, bz: -32, w: 11, ay: 0, by: 1, gate: -1 },
  { ax: 6, az: -54, bx: 24, bz: -78, w: 10, ay: 1, by: 3, gate: 1 },
  { ax: 24, az: -105, bx: 8, bz: -134, w: 10, ay: 3, by: 7, gate: 2 },
  { ax: 1, az: -158, bx: 0, bz: -186, w: 12, ay: 7, by: 9, gate: 3 },
];

/** Where each gated path leaves its area: the rock gate stands here, across the path. */
export function gateSpot(b: Bridge): { x: number; z: number; y: number; yaw: number } {
  const isl = ISLANDS[b.gate];
  const len = Math.hypot(b.bx - b.ax, b.bz - b.az);
  const dx = (b.bx - b.ax) / len, dz = (b.bz - b.az) / len;
  // walk along the path until we leave the area circle
  let t = 0;
  while (t < len && (b.ax + dx * t - isl.x) ** 2 + (b.az + dz * t - isl.z) ** 2 < (isl.r - 0.5) ** 2) t += 0.5;
  return { x: b.ax + dx * t, z: b.az + dz * t, y: b.ay + (b.by - b.ay) * (t / len), yaw: Math.atan2(dx, dz) };
}

/** Smooth value noise in [-1, 1], shared by walking and visuals so edges match exactly. */
export function noise2(x: number, z: number): number {
  const xi = Math.floor(x), zi = Math.floor(z), xf = x - xi, zf = z - zi;
  const h = (a: number, b: number) => { const n = Math.sin(a * 127.1 + b * 311.7) * 43758.5453; return (n - Math.floor(n)) * 2 - 1; };
  const u = xf * xf * (3 - 2 * xf), v = zf * zf * (3 - 2 * zf);
  const a = h(xi, zi), b = h(xi + 1, zi), c = h(xi, zi + 1), d = h(xi + 1, zi + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}

/** Wobble added to every edge so areas are not perfect circles. */
export function edgeWobble(x: number, z: number): number {
  return noise2(x * 0.11, z * 0.11) * 2.2 + noise2(x * 0.31 + 7, z * 0.31) * 0.8;
}

/**
 * Distance outside the walkable ground (negative = inside) and the height of the nearest walkable piece.
 * Closed gated paths are left out.
 */
export function regionAt(x: number, z: number, open: (gate: number) => boolean): { d: number; y: number } {
  let d = 1e9, y = 0;
  for (const i of ISLANDS) {
    const di = Math.hypot(x - i.x, z - i.z) - i.r;
    if (di < d) { d = di; y = i.y; }
  }
  for (const b of BRIDGES) {
    if (b.gate >= 0 && !open(b.gate)) continue;
    const t = segT(x, z, b.ax, b.az, b.bx, b.bz);
    const px = b.ax + (b.bx - b.ax) * t, pz = b.az + (b.bz - b.az) * t;
    const di = Math.hypot(x - px, z - pz) - b.w / 2;
    if (di < d) { d = di; y = b.ay + (b.by - b.ay) * t; }
  }
  return { d: d - edgeWobble(x, z), y };
}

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
 * Ground height at (x, z), or null outside the walkable ground (canyon walls: you can't go there). `open(gate)` says if a gated bridge is open.
 * Pass `y` (feet height) so raised pillars count as ground only when you are on top of them.
 */
export function groundAt(x: number, z: number, open: (gate: number) => boolean, y = -1e9): number | null {
  let best: number | null = null;
  for (const p of DYN_PILLARS) {
    if ((x - p.x) ** 2 + (z - p.z) ** 2 <= p.r * p.r && y >= p.top - 1.2) best = Math.max(best ?? -1e9, p.top);
  }
  const r = regionAt(x, z, open);
  if (r.d <= 0) best = Math.max(best ?? -1e9, r.y);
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

/**
 * Waves per island, for 1 player. More players add foes and health (partyScale). Later waves lean harder:
 * a spitter joins the Tide Pools, the Pillar Court gets a third pack, and the Rise ends on two brutes.
 */
export const ENCOUNTERS: Record<number, Foe[][]> = {
  1: [
    [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Spitter],
  ],
  2: [
    [Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Spitter, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Brute, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Spitter, Foe.Spitter],
  ],
  3: [
    [Foe.Brute, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Spitter, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Brute, Foe.Brute, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
  ],
  4: [[Foe.Boss]],
};

/**
 * Difficulty for the number of players: enemy count and health grow with every extra player.
 * 1 player: x1 / x1 / x1. 2: x1.5 foes, x1.35 hp, boss x1.6. 4: x2.5 foes, x2.05 hp, boss x2.8.
 */
export function partyScale(players: number): { count: number; hp: number; boss: number } {
  const k = Math.max(0, Math.min(3, players - 1));
  return { count: 1 + 0.5 * k, hp: 1 + 0.35 * k, boss: 1 + 0.6 * k };
}
