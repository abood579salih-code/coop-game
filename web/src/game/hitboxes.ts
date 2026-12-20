import { Foe } from './level';
import { CHAMP_SCALE, FL } from './enemies';
import type { EnemyView, SeenFoe } from './enemyView';

/**
 * Precise hit volumes for every foe, and the weak point that takes critical damage.
 *
 * body: a vertical cylinder from `y` to `y + h` above the foe's feet, radius `r` (tighter than the old
 *       "radius + 0.35 m" hit tests, which let near misses land).
 * crit: a sphere in foe-local space (x right, y up from the feet, z forward along the foe's facing), turned
 *       by the foe's yaw. A hit that passes through it lands a critical: damage x `mul`, a big gold number, the
 *       label, a crosshair mark and a ping. Values are measured from the meshes in enemyView.ts.
 *
 * Champions are drawn CHAMP_SCALE bigger, so their boxes are too. Fliers and casters bob: the bob is the same
 * formula enemyView uses, so the box sits where the mesh is drawn.
 */
export interface Box { body: { y: number; r: number; h: number }; crit: { x: number; y: number; z: number; r: number; mul: number; label: string } }

export const HITBOX: Record<Foe, Box> = {
  // a hunched rock: the head is the top of the boulder, the glowing eye slit at the front
  [Foe.Grunt]: { body: { y: 0, r: 0.62, h: 1.45 }, crit: { x: 0, y: 1.12, z: 0.25, r: 0.28, mul: 2, label: 'HEADSHOT' } },
  // floating spindle: the glowing eye
  [Foe.Spitter]: { body: { y: 0.4, r: 0.5, h: 2.0 }, crit: { x: 0, y: 1.65, z: 0.36, r: 0.3, mul: 2, label: 'HEADSHOT' } },
  // big body, small head on top
  [Foe.Brute]: { body: { y: 0, r: 1.15, h: 3.0 }, crit: { x: 0, y: 2.6, z: 0.25, r: 0.45, mul: 1.75, label: 'HEADSHOT' } },
  // the heart on its chest (it opens when the plates are cracked off; the host still applies the plate rules)
  [Foe.Boss]: { body: { y: 0, r: 2.9, h: 7.6 }, crit: { x: 0, y: 5.2, z: 1.9, r: 1.0, mul: 1.5, label: 'CORE' } },
  // head above the shield (from the front the shield still takes the hit: the host decides that)
  [Foe.Bulwark]: { body: { y: 0, r: 0.95, h: 2.4 }, crit: { x: 0, y: 2.15, z: 0.08, r: 0.4, mul: 1.75, label: 'HEADSHOT' } },
  // low dome; the head pokes out at the front (flipped: the soft belly, see critPoint)
  [Foe.Shellback]: { body: { y: 0, r: 1.05, h: 1.25 }, crit: { x: 0, y: 0.45, z: 1.05, r: 0.38, mul: 1.75, label: 'HEADSHOT' } },
  // a dart with wide wings: the body box includes the wings, the head is the eyes at the front
  [Foe.Skywing]: { body: { y: -0.4, r: 0.8, h: 0.85 }, crit: { x: 0, y: 0.08, z: 0.5, r: 0.3, mul: 2, label: 'HEADSHOT' } },
  // the crystal core in its chest
  [Foe.Prism]: { body: { y: 0.6, r: 0.55, h: 2.0 }, crit: { x: 0, y: 1.75, z: 0.36, r: 0.3, mul: 2, label: 'CORE' } },
  // the floating tip
  [Foe.Pylon]: { body: { y: 0, r: 0.9, h: 4.6 }, crit: { x: 0, y: 4.0, z: 0, r: 0.5, mul: 1.5, label: 'CORE' } },
};

/** A flipped Shellback shows its belly. */
const BELLY = { x: 0, y: 1.15, z: 0, r: 0.75 };

/** Vertical bob of a foe's mesh, exactly as enemyView draws it. */
export function bobOf(f: SeenFoe): number {
  const t = performance.now() / 1000;
  if (f.type === Foe.Spitter) return Math.sin(t * 3 + f.id) * 0.2;
  if (f.type === Foe.Prism) return Math.sin(t * 2.2 + f.id) * 0.15 + 0.25;
  if (f.type === Foe.Skywing) return (f.flags & FL.Exposed) ? 0.35 : Math.sin(t * 2.5 + f.id) * 0.25;
  return 0;
}

/** The world-space shape of one foe this frame. Reused object: read it before the next call. */
export interface Shape { bx: number; bz: number; y0: number; y1: number; r: number; cx: number; cy: number; cz: number; cr: number; mul: number; label: string }
const shapeOut: Shape = { bx: 0, bz: 0, y0: 0, y1: 0, r: 0, cx: 0, cy: 0, cz: 0, cr: 0, mul: 1, label: '' };

/** Shape of target `o` (needs the view for type and facing; falls back to the target's own cylinder). */
export function shapeOf(view: EnemyView, o: { id: number; x: number; y: number; z: number; r: number; h: number }): Shape {
  const s = shapeOut;
  const f = view.foes?.get(o.id);
  const box = f ? HITBOX[f.type] : undefined;
  s.bx = o.x; s.bz = o.z;
  if (!f || !box) {
    s.y0 = o.y; s.y1 = o.y + o.h; s.r = o.r; s.cx = o.x; s.cy = o.y + o.h * 0.8; s.cz = o.z; s.cr = 0; s.mul = 1; s.label = '';
    return s;
  }
  const k = f.flags & FL.Champion ? CHAMP_SCALE : 1, base = o.y + bobOf(f) * k;
  s.y0 = base + box.body.y * k; s.y1 = s.y0 + box.body.h * k; s.r = box.body.r * k;
  const c = f.type === Foe.Shellback && (f.flags & FL.Exposed) ? BELLY : box.crit;
  const cs = Math.cos(f.yaw), sn = Math.sin(f.yaw);
  s.cx = o.x + (c.x * cs + c.z * sn) * k; s.cz = o.z + (-c.x * sn + c.z * cs) * k; s.cy = base + c.y * k; s.cr = c.r * k;
  s.mul = box.crit.mul; s.label = c === BELLY ? 'WEAK POINT' : box.crit.label;
  // the boss's heart is a weak point only once its plates are cracked off (plates left: flag bits 8-10)
  if (f.type === Foe.Boss && ((f.flags >> 8) & 7) > 0) s.cr = 0;
  return s;
}

/** Result of a hit test: distance along the ray (0..1 of the segment for sweeps), crit or not, and where. */
export interface HitTest { t: number; crit: boolean; x: number; y: number; z: number }
const testOut: HitTest = { t: 0, crit: false, x: 0, y: 0, z: 0 };

/** Ray (unit dir) against a vertical cylinder grown by padH sideways and padV up and down. Entry t or -1. */
function rayCyl(ox: number, oy: number, oz: number, dx: number, dy: number, dz: number, maxT: number, cx: number, cz: number, r: number, y0: number, y1: number): number {
  const fx = ox - cx, fz = oz - cz;
  const a = dx * dx + dz * dz, b = fx * dx + fz * dz, c = fx * fx + fz * fz - r * r;
  let t0 = 0, t1 = maxT;
  if (a < 1e-9) { if (c > 0) return -1; }
  else {
    const disc = b * b - a * c;
    if (disc < 0) return -1;
    const q = Math.sqrt(disc);
    t0 = Math.max(t0, (-b - q) / a); t1 = Math.min(t1, (-b + q) / a);
    if (t0 > t1) return -1;
  }
  // slab in y
  if (Math.abs(dy) < 1e-9) { if (oy < y0 || oy > y1) return -1; }
  else {
    let s0 = (y0 - oy) / dy, s1 = (y1 - oy) / dy;
    if (s0 > s1) { const tmp = s0; s0 = s1; s1 = tmp; }
    t0 = Math.max(t0, s0); t1 = Math.min(t1, s1);
    if (t0 > t1) return -1;
  }
  return t0;
}

/** Ray (unit dir) against a sphere. Entry t (0 if inside) or -1. */
function raySphere(ox: number, oy: number, oz: number, dx: number, dy: number, dz: number, maxT: number, cx: number, cy: number, cz: number, r: number): number {
  const fx = ox - cx, fy = oy - cy, fz = oz - cz;
  const b = fx * dx + fy * dy + fz * dz, c = fx * fx + fy * fy + fz * fz - r * r;
  if (c <= 0) return 0;
  if (b > 0) return -1;
  const disc = b * b - c;
  if (disc < 0) return -1;
  const t = -b - Math.sqrt(disc);
  return t <= maxT ? t : -1;
}

/**
 * Does the ray from (ox, oy, oz) along unit (dx, dy, dz), up to maxT, hit this shape? `padH` / `padV` grow the
 * body (the attack's own width and height); `padC` grows the weak point. A weak point only counts when the ray
 * reaches it before passing the body's middle (a shot can't crit a face through the back of a boulder).
 */
export function rayShape(s: Shape, ox: number, oy: number, oz: number, dx: number, dy: number, dz: number, maxT: number, padH = 0, padV = 0, padC = 0): HitTest | null {
  const tb = rayCyl(ox, oy, oz, dx, dy, dz, maxT, s.bx, s.bz, s.r + padH, s.y0 - padV, s.y1 + padV);
  // the weak point is looked for a little past the end of a short segment (a projectile's step that only just
  // reached the body would otherwise never see the head it is flying into)
  const reach = tb >= 0 ? maxT + 2 * (s.r + padH) : maxT;
  let tc = s.cr > 0 ? raySphere(ox, oy, oz, dx, dy, dz, reach, s.cx, s.cy, s.cz, s.cr + padC) : -1;
  if (tb < 0 && tc > maxT) tc = -1;
  if (tb < 0 && tc < 0) return null;
  const crit = tc >= 0 && (tb < 0 || tc <= tb + s.r + padH);
  const t = tb < 0 ? tc : tb;
  const o = testOut;
  o.t = t; o.crit = crit; o.x = ox + dx * t; o.y = oy + dy * t; o.z = oz + dz * t;
  return o;
}
/**
 * Sweep a segment a -> b (a projectile's step, a blade's path) against target `o`. Returns the hit with t as a
 * fraction of the segment, or null. Pads as in rayShape.
 */
export function sweep(view: EnemyView, o: { id: number; x: number; y: number; z: number; r: number; h: number }, ax: number, ay: number, az: number, bx: number, by: number, bz: number, padH = 0, padV = 0, padC = 0): HitTest | null {
  let dx = bx - ax, dy = by - ay, dz = bz - az;
  const l = Math.hypot(dx, dy, dz);
  const s = shapeOf(view, o);
  if (l < 1e-6) {
    // not moving: a point test
    const inBody = (ax - s.bx) ** 2 + (az - s.bz) ** 2 <= (s.r + padH) ** 2 && ay >= s.y0 - padV && ay <= s.y1 + padV;
    const inCrit = s.cr > 0 && (ax - s.cx) ** 2 + (ay - s.cy) ** 2 + (az - s.cz) ** 2 <= (s.cr + padC) ** 2;
    if (!inBody && !inCrit) return null;
    const out = testOut; out.t = 0; out.crit = inCrit; out.x = ax; out.y = ay; out.z = az; return out;
  }
  dx /= l; dy /= l; dz /= l;
  const h = rayShape(s, ax, ay, az, dx, dy, dz, l, padH, padV, padC);
  if (h) h.t /= l;
  return h;
}

/** Final crit multiplier for an attack with crit weight `k` (1 = a precise single-target hit, 0 = no crit). */
export const critMul = (mul: number, k: number): number => 1 + (mul - 1) * k;
