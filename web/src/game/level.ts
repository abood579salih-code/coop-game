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

/** `side`: an optional side map (reached only through its hidden door, never part of the main route). */
export interface Island { name: string; x: number; z: number; r: number; y: number; theme: number; side?: boolean }

/**
 * The level's optional side map: a hidden door in area `door.island` leads to the side area `island`
 * (enclosed by cliffs, no path in). `kind` is its twist: 'tide' = the water rises while you fight, climb or
 * drown; 'duel' = one champion that mirrors the move you lean on. Clearing it pays out a boss's loot twice.
 */
export interface SideMap { kind: 'tide' | 'duel'; island: number; door: { x: number; z: number; island: number }; exit: { x: number; z: number } }
export const SIDE: SideMap = { kind: 'tide', island: 5, door: { x: 15, z: -98, island: 2 }, exit: { x: -48, z: -100 } };
/** Index of the boss area: the last area on the main route. */
export const bossIsland = (): number => { let k = 0; ISLANDS.forEach((i, j) => { if (!i.side) k = j; }); return k; };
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
/**
 * Raised ground you can stand on: rooftops of ruins, rock shelves, cliff ledges, ice floes.
 * A circle (`r`) or a box (`w` x `d`, turned by `yaw`), whose flat top is `h` above its area's floor.
 * Its sides block like walls until your feet are near the top. `climb: false` marks a sheer face that the
 * universal mantle can't take (element moves only). `kind` picks the look.
 */
export interface Platform { x: number; z: number; r?: number; w?: number; d?: number; yaw?: number; h: number; island: number; kind: 'ruin' | 'rock' | 'ice' | 'wood'; climb?: boolean; /** part of an upper tier (terrace): ranged foes post up there; no loose stones at its foot */ tier?: boolean }
/** Highest a ledge can be above your feet for the everyone-can-do-it mantle. */
export const MANTLE = 2.6;

export type WallMat = 'wood' | 'stone' | 'metal' | 'ice';
export interface Wall { ax: number; az: number; bx: number; bz: number; t: number; h: number; mat: WallMat; island: number; down?: number; burn?: number; charge?: number }

export const ISLANDS: Island[] = [
  { name: 'Landing', x: 0, z: 0, r: 14, y: 0, theme: 0 },
  { name: 'Tide Pools', x: 0, z: -44, r: 17, y: 1, theme: 1 },
  { name: 'Pillar Court', x: 30, z: -92, r: 19, y: 3, theme: 2 },
  { name: 'The Rise', x: 2, z: -146, r: 17, y: 7, theme: 3 },
  { name: 'Stormheart', x: 0, z: -206, r: 26, y: 9, theme: 4 },
  // side map: a flooded sunken court west of Pillar Court, sealed in by cliffs
  { name: 'Rising Tide', x: -48, z: -96, r: 13, y: 2, theme: 2, side: true },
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

/**
 * A staircase of ledges along an area's rim: one box per [angle, height], angle measured from +z toward +x,
 * long side along the rim. Gives each area a high route you can run around above the fight.
 */
export function rimSteps(islands: Island[], island: number, steps: [number, number][], kind: Platform['kind'], climb = true): Platform[] {
  const i = islands[island];
  return steps.map(([a, h]) => ({ x: i.x + Math.sin(a) * (i.r - 3), z: i.z + Math.cos(a) * (i.r - 3), w: 4.4, d: 3.4, yaw: a, h, island, kind, climb: climb ? undefined : false }));
}

export const GROW = { pos: 1.25, rad: 1.4 };

/**
 * An upper tier (user, 2026-12-20: "layers, you have to go up"): a long walkway `len` m along the rim at
 * angle `a`, `h` m up, with a staircase of 0.525 m steps (walkable, no jump) hugging its inner face and rising
 * toward one end. Ranged foes post up on it (tier platforms), so fights happen across heights.
 */
export function terrace(islands: Island[], island: number, a: number, len: number, h: number, kind: Platform['kind'], inset = 4.2): Platform[] {
  // laid out at grown size (growLevel scales offsets from the area's centre by GROW.rad, not box sizes),
  // so offsets are divided by GROW.rad here and the steps stay flush after growing
  const G = GROW.rad, i = islands[island], R = (i.r * G - inset) / G, cx = i.x + Math.sin(a) * R, cz = i.z + Math.cos(a) * R;
  const tx = Math.cos(a) / G, tz = -Math.sin(a) / G, ox = Math.sin(a) / G, oz = Math.cos(a) / G; // along the rim, outward
  const D = 4.2, out: Platform[] = [{ x: cx, z: cz, w: len, d: D, yaw: a, h, island, kind, tier: true }];
  const n = Math.round(h / 0.525), sw = Math.min(1.3, (len - 1) / n), sd = 2.6;
  for (let k = 0; k < n - 1; k++) {
    const along = -len / 2 + sw * (k + 0.5), inward = D / 2 + sd / 2;
    out.push({ x: cx + tx * along - ox * inward, z: cz + tz * along - oz * inward, w: sw + 0.02, d: sd, yaw: a, h: (h * (k + 1)) / n, island, kind, tier: true });
  }
  // the top landing beside the walkway's end, level with it
  const along = -len / 2 + sw * (n - 0.5) + 0.6;
  out.push({ x: cx + tx * along - ox * (D / 2 + sd / 2), z: cz + tz * along - oz * (D / 2 + sd / 2), w: sw + 1.2, d: sd, yaw: a, h, island, kind, tier: true });
  return out;
}

/** A climb: `n` ledges in a ring of radius `rad` around an area's centre, each `da` further round and `dh` higher. */
export function spiral(islands: Island[], island: number, rad: number, n: number, da: number, h0: number, dh: number, kind: Platform['kind']): Platform[] {
  const i = islands[island], out: Platform[] = [];
  for (let k = 0; k < n; k++) {
    const a = 0.4 + k * da;
    out.push({ x: i.x + Math.sin(a) * rad, z: i.z + Math.cos(a) * rad, w: 6, d: 3.4, yaw: a, h: h0 + k * dh, island, kind });
  }
  return out;
}

/** Raised ground per area (positions are in the original, ungrown layout; growLevel moves them). */
export const PLATFORMS: Platform[] = [
  // Landing: a step and a shelf to learn the mantle on
  { x: -8, z: 6, r: 2.4, h: 1.2, island: 0, kind: 'rock' },
  { x: -11.5, z: 9, w: 4, d: 3.5, yaw: 0.3, h: 2.4, island: 0, kind: 'rock' },
  // Tide Pools: cliff shelves above the water, and a sheer stack only element moves can top
  { x: -12, z: -36, w: 5, d: 4, yaw: 0.4, h: 2.2, island: 1, kind: 'rock' },
  ...rimSteps(ISLANDS, 1, [[0.85, 1.2], [1.2, 2.4], [1.55, 3.5], [1.9, 2.4]], 'rock'),
  { x: -8, z: -55, w: 4, d: 4, yaw: 0.2, h: 4.6, island: 1, kind: 'rock', climb: false },
  // upper tier: a cliff walkway with steps cut into it (ranged foes post up there)
  ...terrace(ISLANDS, 1, -1.44, 12, 4.2, 'rock'),
  // Pillar Court: ruin rooftops and a broken tower
  ...rimSteps(ISLANDS, 2, [[0.95, 1.4], [1.35, 2.8], [1.75, 4], [2.15, 2.8]], 'ruin'),
  { x: 19, z: -88, w: 4, d: 5, yaw: 0.3, h: 2.6, island: 2, kind: 'ruin' },
  { x: 33, z: -86, r: 2, h: 5, island: 2, kind: 'ruin', climb: false },
  // upper tier: a ruined rampart with a stair up its inner face
  ...terrace(ISLANDS, 2, 0.51, 12, 4.2, 'ruin'),
  // The Rise: cliff ledges
  ...rimSteps(ISLANDS, 3, [[-0.85, 1.2], [-1.2, 2.4], [-1.55, 3.6]], 'rock'),
  { x: -8, z: -155, w: 4, d: 4, yaw: -0.2, h: 2.2, island: 3, kind: 'rock' },
  { x: 14, z: -148, r: 2.2, h: 3.8, island: 3, kind: 'rock', climb: false },
  // Rising Tide: a spiral of broken ruin ledges climbing out of the flood (about 1.1 m per step)
  ...spiral(ISLANDS, 5, 8.3, 10, 0.6, 1.1, 1.15, 'ruin'),
  { x: -48, z: -96, r: 2.2, h: 0.9, island: 5, kind: 'ruin' },
  // Stormheart: two low rocks to hop onto over the boss's rings
  { x: -16, z: -214, r: 2.5, h: 1.4, island: 4, kind: 'rock' },
  { x: 18, z: -212, r: 2.5, h: 1.4, island: 4, kind: 'rock' },
];

/**
 * Bigger areas (user, 2026-12-20): every level is laid out at its original size, then grown here. Area
 * centres move out by `pos` and areas get `rad` times wider; everything inside an area (pools, pillars,
 * walls, dummies, the boss spire) moves out with it, so paths between areas stay about as long as before
 * while every fight gets more room. Walls keep their length (more gaps to move through).
 */
export function growLevel(d: { islands: Island[]; bridges: Bridge[]; pools: Pool[]; pillars: Pillar[]; walls: Wall[]; platforms: Platform[]; dummies: { x: number; z: number }[]; bossSpire: { x: number; z: number }; side?: SideMap }): void {
  const old = d.islands.map((i) => ({ ...i }));
  const home = (x: number, z: number) => { let k = 0, b = 1e9; old.forEach((i, j) => { const dd = Math.hypot(x - i.x, z - i.z) - i.r; if (dd < b) { b = dd; k = j; } }); return k; };
  const move = (o: { x: number; z: number }, k = home(o.x, o.z)) => {
    const i = old[k], n = d.islands[k];
    o.x = n.x + (o.x - i.x) * GROW.rad; o.z = n.z + (o.z - i.z) * GROW.rad;
  };
  for (const i of d.islands) { i.x *= GROW.pos; i.z *= GROW.pos; i.r *= GROW.rad; }
  for (const b of d.bridges) {
    const a = { x: b.ax, z: b.az }, c = { x: b.bx, z: b.bz };
    move(a); move(c); b.ax = a.x; b.az = a.z; b.bx = c.x; b.bz = c.z; b.w *= 1.15;
  }
  for (const p of d.pools) { move(p, p.island); p.r *= 1.2; }
  for (const p of d.pillars) move(p, p.island);
  for (const w of d.walls) {
    const m = { x: (w.ax + w.bx) / 2, z: (w.az + w.bz) / 2 }, hx = (w.bx - w.ax) / 2, hz = (w.bz - w.az) / 2;
    move(m, w.island); w.ax = m.x - hx; w.az = m.z - hz; w.bx = m.x + hx; w.bz = m.z + hz;
  }
  for (const p of d.platforms) move(p, p.island);
  for (const p of d.dummies) move(p, 0);
  let boss = 0; old.forEach((i, j) => { if (!i.side) boss = j; });
  move(d.bossSpire, boss);
  if (d.side) { move(d.side.door, d.side.door.island); move(d.side.exit, d.side.island); }
}
growLevel({ islands: ISLANDS, bridges: BRIDGES, pools: POOLS, pillars: PILLARS, walls: WALLS, platforms: PLATFORMS, dummies: DUMMIES, bossSpire: BOSS_SPIRE, side: SIDE });

/** Where players appear when they join or after falling, per checkpoint (last cleared island). */
export function spawnPoint(checkpoint: number): { x: number; z: number; y: number } {
  const i = ISLANDS[Math.max(0, Math.min(checkpoint, ISLANDS.length - 1))];
  return checkpoint === 0 ? { x: 0, z: 4, y: 0 } : { x: i.x, z: i.z + i.r * 0.6, y: i.y };
}

/** Stone pillars raised by Earth players: temporary cover and platforms. Managed by zones.ts. */
export const DYN_PILLARS: { id: number; x: number; z: number; r: number; top: number }[] = [];

/**
 * Solid scenery the env builders register as they place it (boulders, cliff slabs, fallen drums and stones,
 * crystal clusters, ice spires...): circles nobody walks through, players and enemies alike. A low one
 * (top within 0.6 m of your feet) you step onto. Only props within reach of the walkable ground are kept.
 * Cleared when a level loads (loadLevel), refilled by that level's world build.
 */
export interface Prop { x: number; z: number; r: number; base: number; top: number }
export const PROPS: Prop[] = [];
const PROP_CELL = 8;
const propGrid = new Map<number, Prop[]>();
const cellKey = (cx: number, cz: number) => (cx + 1000) * 4096 + (cz + 1000);
export function addProp(x: number, z: number, r: number, base: number, top: number): void {
  if (top - base < 0.5 || r < 0.2) return; // knee-high pebbles and roots: walk over them
  if (regionAt(x, z, () => true).d > r + 0.6) return; // up on the canyon walls: out of everyone's way
  const p = { x, z, r, base, top };
  PROPS.push(p);
  for (let cx = Math.floor((x - r) / PROP_CELL); cx <= Math.floor((x + r) / PROP_CELL); cx++)
    for (let cz = Math.floor((z - r) / PROP_CELL); cz <= Math.floor((z + r) / PROP_CELL); cz++) {
      const k = cellKey(cx, cz);
      let l = propGrid.get(k); if (!l) propGrid.set(k, (l = []));
      l.push(p);
    }
}
export function clearProps(): void { PROPS.length = 0; propGrid.clear(); }
/** Props whose circle could touch a point (x, z) with radius `pad`. */
function propsNear(x: number, z: number, pad: number): Prop[] {
  if (!PROPS.length) return [];
  const out: Prop[] = [];
  for (let cx = Math.floor((x - pad) / PROP_CELL); cx <= Math.floor((x + pad) / PROP_CELL); cx++)
    for (let cz = Math.floor((z - pad) / PROP_CELL); cz <= Math.floor((z + pad) / PROP_CELL); cz++) {
      const l = propGrid.get(cellKey(cx, cz)); if (l) for (const p of l) if (!out.includes(p)) out.push(p);
    }
  return out;
}

/** Is (x, z) on this platform's footprint (grown by `pad`)? */
export function onPlatform(p: Platform, x: number, z: number, pad = 0): boolean {
  // `r` platforms are drawn as blocks 2r across (env/platforms.ts), so they collide as squares too
  const hw = p.r ?? p.w! / 2, hd = p.r ?? p.d! / 2;
  const c = Math.cos(p.yaw ?? 0), s = Math.sin(p.yaw ?? 0), dx = x - p.x, dz = z - p.z;
  const lx = dx * c - dz * s, lz = dx * s + dz * c;
  return Math.abs(lx) <= hw + pad && Math.abs(lz) <= hd + pad;
}
/** Absolute height of a platform's top. */
export const platformTop = (p: Platform): number => ISLANDS[p.island].y + p.h;

/** Highest platform top under (x, z) that feet at `y` stand on (within 0.6 below the top), or null. */
export function platformAt(x: number, z: number, y: number): number | null {
  let best: number | null = null;
  for (const p of PLATFORMS) {
    const top = platformTop(p);
    if (y >= top - 0.6 && (best === null || top > best) && onPlatform(p, x, z)) best = top; // step up 0.6 m; higher needs a jump or a mantle
  }
  return best;
}

/**
 * For climbing (gameplay thread): the nearest platform edge in front of you that you could pull yourself
 * onto. Probes `reach` metres along (dirX, dirZ) from (x, z); returns the top height and a standing point
 * just inside the edge, or null. Only ledges 0.4..MANTLE above the feet, and only climbable ones, unless
 * `any` (element moves that scale sheer faces, e.g. Earth steps) asks for every face up to `maxUp`.
 */
export function ledgeAt(x: number, z: number, feetY: number, dirX: number, dirZ: number, reach = 0.9, any = false, maxUp = MANTLE): { top: number; x: number; z: number } | null {
  const l = Math.hypot(dirX, dirZ) || 1, ux = dirX / l, uz = dirZ / l;
  let best: { top: number; x: number; z: number } | null = null;
  for (const p of PLATFORMS) {
    if (!any && p.climb === false) continue;
    const top = platformTop(p), up = top - feetY;
    if (up < 0.4 || up > maxUp) continue;
    for (let k = 0.3; k <= reach + 0.45; k += 0.15) {
      const px = x + ux * k, pz = z + uz * k;
      if (onPlatform(p, px, pz)) {
        if (!best || top < best.top) best = { top, x: x + ux * (k + 0.45), z: z + uz * (k + 0.45) };
        break;
      }
    }
  }
  return best;
}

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
  const pt = platformAt(x, z, y);
  if (pt !== null) best = Math.max(best ?? -1e9, pt);
  // low props you stepped onto (the middle of their top: the lumpy rim is not a floor)
  for (const c of propsNear(x, z, 0)) if (y >= c.top - 0.6 && (x - c.x) ** 2 + (z - c.z) ** 2 <= (c.r * 0.7) ** 2) best = Math.max(best ?? -1e9, c.top);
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

/** Would a body of radius `r` with feet at `y` overlap anything solid at (x, z)? (blink and dash paths) */
export function solidAt(x: number, z: number, r: number, y: number): boolean {
  const q = { x, z };
  pushOutOfPillars(q, r, y);
  return Math.abs(q.x - x) + Math.abs(q.z - z) > 1e-3;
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
  for (const c of propsNear(p.x, p.z, r + 0.1)) if (y < c.top - 0.6) push(c);
  for (const q of PLATFORMS) {
    if (y >= platformTop(q) - 0.3 || !onPlatform(q, p.x, p.z, r)) continue;
    {
      // out through the nearest side of the box (round ones are drawn as square blocks)
      const hw = q.r ?? q.w! / 2, hd = q.r ?? q.d! / 2;
      const c = Math.cos(q.yaw ?? 0), s = Math.sin(q.yaw ?? 0), dx = p.x - q.x, dz = p.z - q.z;
      let lx = dx * c - dz * s, lz = dx * s + dz * c;
      const ex = hw + r - Math.abs(lx), ez = hd + r - Math.abs(lz);
      if (ex < ez) lx = Math.sign(lx || 1) * (hw + r); else lz = Math.sign(lz || 1) * (hd + r);
      p.x = q.x + lx * c + lz * s; p.z = q.z - lx * s + lz * c;
    }
  }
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
  /** Elite foes per wave (enemies.ts ELITE), from the second area on. */
  elites: number;
}
// Retuned 2026-12-20 after playtests found Normal (and its boss) too easy: every tier hits harder, attacks
// sooner, leads its shots a little and brings elites (twists, not just health).
export const DIFFICULTIES: Difficulty[] = [
  { id: 'normal', name: 'Normal', blurb: 'The way the game is meant to be learned.', unlock: -1, hp: 1.15, dmg: 1.25, cd: 0.9, attune: 0.1, swap: 0.1, reward: 1, lead: 0.25, smart: false, elites: 1 },
  { id: 'hard', name: 'Hard', blurb: 'Tougher foes that attack more often, aim ahead of you and bring more specialists.', unlock: 0, hp: 1.45, dmg: 1.5, cd: 0.78, attune: 0.25, swap: 0.25, reward: 1.5, lead: 0.6, smart: false, elites: 2 },
  { id: 'nightmare', name: 'Nightmare', blurb: 'Foes adapt fast, regrow shields, dive in pairs and roll twice. No mercy.', unlock: 1, hp: 1.8, dmg: 1.8, cd: 0.66, attune: 0.35, swap: 0.4, reward: 2.2, lead: 1, smart: true, elites: 3 },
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
  // Rising Tide: fliers and casters harass you while the water climbs; grunts leap up the ledges after you
  5: [
    [Foe.Skywing, Foe.Skywing, Foe.Skywing, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Skywing, Foe.Skywing, Foe.Prism, Foe.Spitter, Foe.Spitter, Foe.Grunt, Foe.Grunt, Foe.Grunt],
    [Foe.Skywing, Foe.Skywing, Foe.Skywing, Foe.Skywing, Foe.Prism, Foe.Prism, Foe.Grunt, Foe.Grunt, Foe.Grunt, Foe.Grunt],
  ],
};

/**
 * Difficulty for the number of players: enemy count and health grow with every extra player.
 * 1 player: x1 / x1 / x1. 2: x1.5 foes, x1.35 hp, boss x1.6. 4: x2.5 foes, x2.05 hp, boss x2.8.
 */
export function partyScale(players: number): { count: number; hp: number; boss: number } {
  const k = Math.max(0, Math.min(3, players - 1));
  return { count: 1 + 0.5 * k, hp: 1 + 0.35 * k, boss: 1 + 0.85 * k };
}
