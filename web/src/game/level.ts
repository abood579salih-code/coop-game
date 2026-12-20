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
/** A pool of water. `frozen` pools (level 2) are ice until fire melts them; `melt` = seconds until they freeze again. */
export interface Pool { x: number; z: number; r: number; island: number; frozen?: boolean; melt?: number }
/** A column you can't walk through. `hidden` = collider only (it stands inside a landmark that is drawn elsewhere). */
export interface Pillar { x: number; z: number; r: number; h: number; island: number; hidden?: boolean }
/**
 * Cover: a straight wall piece from (ax, az) to (bx, bz), `t` thick and `h` tall, standing on area `island`.
 * The material decides how elements change it (game/cover.ts): wood burns away, stone breaks under Earth,
 * metal carries lightning to foes around it, ice melts under fire and water freezes it back.
 * `down` > 0 means it is gone (seconds until it returns; Infinity = for good). `burn` / `charge` are timers.
 */
export type WallMat = 'wood' | 'stone' | 'metal' | 'ice';
export interface Wall { ax: number; az: number; bx: number; bz: number; t: number; h: number; mat: WallMat; island: number; down?: number; burn?: number; charge?: number }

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
  // the Stormheart spire behind the boss (big crystal and its ring of shards)
  { x: 0, z: -224, r: 5.2, h: 40, island: 4, hidden: true },
];

/** Cover pieces (see Wall). Short broken runs, never across a path, so every area stays one open fight. */
export const WALLS: Wall[] = [
  // Landing: one of each you can try before the first fight
  { ax: -11, az: 1, bx: -8, bz: -3, t: 0.7, h: 2.4, mat: 'wood', island: 0 },
  { ax: 9, az: 3, bx: 11, bz: -1, t: 1, h: 2.6, mat: 'stone', island: 0 },
  // Tide Pools: driftwood barricades, a broken sea wall, an iron mooring rail by the water
  { ax: -13, az: -47, bx: -9, bz: -52, t: 0.7, h: 2.3, mat: 'wood', island: 1 },
  { ax: 10, az: -37, bx: 13, bz: -41, t: 0.7, h: 2.3, mat: 'wood', island: 1 },
  { ax: -5, az: -50, bx: -1, bz: -52, t: 1.1, h: 2.6, mat: 'stone', island: 1 },
  { ax: 11, az: -48, bx: 13, bz: -52, t: 0.5, h: 2.5, mat: 'metal', island: 1 },
  // Pillar Court: roofless ruins, a burnable shed wall and an old bronze screen
  { ax: 35, az: -83, bx: 41, bz: -86, t: 1.1, h: 3, mat: 'stone', island: 2 },
  { ax: 41, az: -86, bx: 43, bz: -91, t: 1.1, h: 3, mat: 'stone', island: 2 },
  { ax: 25, az: -96, bx: 29, bz: -100, t: 1.1, h: 2.8, mat: 'stone', island: 2 },
  { ax: 15, az: -93, bx: 17, bz: -88, t: 0.7, h: 2.4, mat: 'wood', island: 2 },
  { ax: 29, az: -91, bx: 33, bz: -92, t: 0.5, h: 2.6, mat: 'metal', island: 2 },
  // The Rise: a wooden palisade and a cliff-edge wall
  { ax: -12, az: -146, bx: -9, bz: -151, t: 0.7, h: 2.5, mat: 'wood', island: 3 },
  { ax: 3, az: -141, bx: 8, bz: -139, t: 0.7, h: 2.5, mat: 'wood', island: 3 },
  { ax: 13, az: -146, bx: 15, bz: -141, t: 1.1, h: 2.8, mat: 'stone', island: 3 },
  // Stormheart: iron lightning rods around the arena (charge one and it shocks the boss's minions)
  { ax: -16, az: -208, bx: -15, bz: -205, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
  { ax: 15, az: -200, bx: 16, bz: -203, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
  { ax: -9, az: -214, bx: -7, bz: -217, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
  { ax: 6, az: -195, bx: 9, bz: -195, t: 0.6, h: 3.2, mat: 'metal', island: 4 },
];

/** Is this wall standing (blocks walking and shots)? */
export function wallUp(w: Wall): boolean { return !(w.down! > 0); }

/** Closest point on a wall's centre line to (x, z): returns the offset from it and its distance. */
export function wallGap(w: Wall, x: number, z: number): { dx: number; dz: number; d: number } {
  const t = segT(x, z, w.ax, w.az, w.bx, w.bz);
  const dx = x - (w.ax + (w.bx - w.ax) * t), dz = z - (w.az + (w.bz - w.az) * t);
  return { dx, dz, d: Math.hypot(dx, dz) };
}

/** The standing wall at (x, y, z), if any (y = height; above a wall's top passes). */
export function wallAt(x: number, y: number, z: number, pad = 0): Wall | null {
  for (const w of WALLS) {
    if (!wallUp(w)) continue;
    const base = ISLANDS[w.island].y;
    if (y > base + w.h + pad || y < base - 1) continue;
    if (wallGap(w, x, z).d < w.t / 2 + pad) return w;
  }
  return null;
}

/** Does the straight line from a to b (ground level) pass within `pad` of a standing wall? Returns the first one. */
export function wallBetween(ax: number, az: number, bx: number, bz: number, pad = 0): Wall | null {
  const pd = (px: number, pz: number, x0: number, z0: number, x1: number, z1: number) => {
    const t = segT(px, pz, x0, z0, x1, z1);
    return Math.hypot(px - (x0 + (x1 - x0) * t), pz - (z0 + (z1 - z0) * t));
  };
  for (const w of WALLS) {
    if (!wallUp(w)) continue;
    const d1 = (w.bx - w.ax) * (az - w.az) - (w.bz - w.az) * (ax - w.ax);
    const d2 = (w.bx - w.ax) * (bz - w.az) - (w.bz - w.az) * (bx - w.ax);
    const d3 = (bx - ax) * (w.az - az) - (bz - az) * (w.ax - ax);
    const d4 = (bx - ax) * (w.bz - az) - (bz - az) * (w.bx - ax);
    if (d1 * d2 < 0 && d3 * d4 < 0) return w;
    const r = w.t / 2 + pad;
    if (Math.min(pd(ax, az, w.ax, w.az, w.bx, w.bz), pd(bx, bz, w.ax, w.az, w.bx, w.bz), pd(w.ax, w.az, ax, az, bx, bz), pd(w.bx, w.bz, ax, az, bx, bz)) < r) return w;
  }
  return null;
}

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
  for (const w of WALLS) {
    if (!wallUp(w) || y > ISLANDS[w.island].y + w.h - 0.25) continue;
    const g = wallGap(w, p.x, p.z), min = w.t / 2 + r;
    if (g.d < min) {
      if (g.d > 1e-4) { p.x += (g.dx / g.d) * (min - g.d); p.z += (g.dz / g.d) * (min - g.d); }
      else { const l = Math.hypot(w.bx - w.ax, w.bz - w.az) || 1; p.x += (-(w.bz - w.az) / l) * min; p.z += ((w.bx - w.ax) / l) * min; }
    }
  }
  return p;
}

export function inPool(x: number, z: number): boolean {
  for (const p of POOLS) if ((!p.frozen || (p.melt ?? 0) > 0) && (x - p.x) ** 2 + (z - p.z) ** 2 < p.r * p.r) return true;
  return false;
}

/** How long a melted ice pool stays water. */
export const MELT_TIME = 16;
/**
 * Fire melts frozen pools: every player runs this with the same synced fire zones, so all agree.
 * Returns the pools that just melted (for effects).
 */
export function tickPools(dt: number, fires: { x: number; z: number; r: number; k: string }[]): Pool[] {
  const melted: Pool[] = [];
  for (const p of POOLS) {
    if (!p.frozen) continue;
    const was = p.melt ?? 0;
    p.melt = Math.max(0, was - dt);
    for (const f of fires) {
      if ((f.k === 'fire' || f.k === 'steam') && (f.x - p.x) ** 2 + (f.z - p.z) ** 2 < (p.r + f.r) ** 2) { p.melt = MELT_TIME; break; }
    }
    if (was <= 0 && p.melt > 0) melted.push(p);
  }
  return melted;
}

export function segT(x: number, z: number, ax: number, az: number, bx: number, bz: number): number {
  const vx = bx - ax, vz = bz - az;
  const l2 = vx * vx + vz * vz;
  return l2 ? Math.max(0, Math.min(1, ((x - ax) * vx + (z - az) * vz) / l2)) : 0;
}

// ---- Encounters ------------------------------------------------------------

export enum Foe { Grunt = 0, Spitter = 1, Brute = 2, Boss = 3, Bulwark = 4, Shellback = 5, Skywing = 6, Prism = 7, Pylon = 8 }

/**
 * Rules of the level being played. Set by loadLevel(); the enemy sim reads it.
 * hp / dmg multiply every enemy (on top of the party scaling); attunes is the pool of elements
 * that enemies here may carry, and attuneChance how many of them do.
 */
export const LEVEL = { index: 0, name: 'Sunreach Valley', boss: 'Stormheart', bossAttune: 3, hp: 1, dmg: 1, attunes: [0, 1, 2, 3, 4] as number[], attuneChance: 0, specials: [Foe.Bulwark, Foe.Shellback, Foe.Skywing, Foe.Prism] as Foe[] };

/**
 * Difficulty chosen by the host before a run. Harder tiers are not just bigger numbers: enemies get smarter
 * (lead their shots, adapt faster, regrow shields sooner, dive together, roll twice) and specials replace grunts.
 * `unlock` = tier that must be cleared first. `reward` multiplies the talent currency earned.
 */
export interface Difficulty {
  id: 'normal' | 'hard' | 'nightmare'; name: string; blurb: string; unlock: number;
  hp: number; dmg: number; cd: number; attune: number; swap: number; reward: number;
  lead: number; smart: boolean;
}
export const DIFFICULTIES: Difficulty[] = [
  { id: 'normal', name: 'Normal', blurb: 'The way the game is meant to be learned.', unlock: -1, hp: 1, dmg: 1, cd: 1, attune: 0, swap: 0, reward: 1, lead: 0, smart: false },
  { id: 'hard', name: 'Hard', blurb: 'Tougher foes that attack more often, aim ahead of you and bring more specialists.', unlock: 0, hp: 1.3, dmg: 1.3, cd: 0.82, attune: 0.2, swap: 0.2, reward: 1.5, lead: 0.5, smart: false },
  { id: 'nightmare', name: 'Nightmare', blurb: 'Foes adapt fast, regrow shields, dive in pairs and roll twice. No mercy.', unlock: 1, hp: 1.65, dmg: 1.6, cd: 0.68, attune: 0.35, swap: 0.35, reward: 2.2, lead: 1, smart: true },
];
/** The difficulty in play. Set with setDifficulty() on every player when the run starts (host's choice). */
export let DIFF: Difficulty = DIFFICULTIES[0];
export function setDifficulty(i: number): void { DIFF = DIFFICULTIES[Math.max(0, Math.min(DIFFICULTIES.length - 1, i))]; }

/**
 * Waves per island, for 1 player. More players add foes and health (partyScale). Later waves lean harder:
 * a spitter joins the Tide Pools, the Pillar Court gets a third pack, and the Rise ends on two brutes.
 */
export const ENCOUNTERS: Record<number, Foe[][]> = {
  1: [
    [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    // fliers arrive over the pools: soak their wings (or hit them hard) to bring them down
    [Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Skywing, Foe.Skywing, Foe.Spitter],
  ],
  2: [
    [Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    // a shield bearer: the pillars let a teammate get behind it, or a heavy hit shatters the shield
    [Foe.Bulwark, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Brute, Foe.Prism, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Spitter, Foe.Spitter],
  ],
  3: [
    // armoured rollers: launch them to flip them over
    [Foe.Shellback, Foe.Shellback, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Prism, Foe.Skywing, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Brute, Foe.Bulwark, Foe.Shellback, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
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
