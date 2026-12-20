import * as THREE from 'three/webgpu';
import type { Aim, Combat, Crit, Input, MoveBody, Target } from '../combat';
import { El, INFO } from '../elements';
import { AirFx, Swarm, type Center, type Cone, type Storm } from './air-fx';
import { pushTracker } from './air-push';
import { type Kit, type KitRes, slamDmg, slamK, slamSize } from './kit';
import { ComboCds } from './combos';
import { airWallRise } from './climb';
import { cue } from './sfx';

/**
 * AIR, "The Drifter": mobility, grouping, spreading other elements. Stay aloft, gather enemies, carry other elements.
 *  LMB       Cutter: a thin, fast aimed wind slice (60 m/s), crits on heads, pierces one extra foe, no shove unless it crits.
 *            AIR BONUS: thrown while airborne it is +35% damage, crits a wider weak spot, shoves, and refunds hover fuel. (evo2 Boomerang: it flies back.)
 *  RMB       Cyclone: a 5 s tornado ahead that drifts forward, pulls enemies in and picks up fire/water/shock it crosses.
 *            (evo1 Steered Cyclone: it follows your crosshair.)
 *  Shift     Gust Leap: 3 charges. A spiral updraft whips up around you and lifts you, then you ride a wind
 *            stream along your look (hold Shift to ride it longer, look down to dive, up to climb). Works in the air.
 *  Space     Hold in the air to hover on a 2.5 s fuel meter (refills on the ground). One extra air jump per airtime.
 *            (evo3 Second Wind: kills refill hover fuel.)
 *  C         Downburst: a short drop pulls enemies to you; a long one blows them outward.
 *  LIFT      Air's momentum (0-100): it builds while you are off the ground (faster when moving fast) and drains
 *            within a second of standing on it. Every hit and push from Air is up to 40% harder and 60% stronger
 *            in knockback at full lift: the Drifter fights best never touching the ground.
 *  Q         Eye of the Storm: a 13 m cyclone at the crosshair lifts every non-boss enemy for 4 s and swallows any element thrown in.
 * Combos (combos.ts): Twister Seed (one lone Cutter, then RMB while it flies: it blooms into a bigger Cyclone),
 * Cyclone Dash (slide into your own Cyclone, then Shift: a spinning gust dash that bats enemies aside),
 * Pressure Drop (slam from 5 m+ into your own Cyclone: air sucked in around you, then blasted skyward).
 * Transformers (mods.ts): air.lensing (cutters curve onto the foe nearest your crosshair),
 * air.wind_wall (sliding leaves a wall of wind that shoves back enemies who touch it),
 * air.fan (each Cutter is a fan of three smaller blades), air.twin_cyclone (Cyclone splits into two twisters),
 * air.tailwind (Gust Leap blasts enemies back from your take-off), air.storm_slam (Eye of the Storm ends in a slam).
 */

const TAP = 0.2;
const GALE_MAX = 3;
const HOVER_MAX = 2.5;
const CUT_RANGE = 42;
const CUT_SPEED = 60;
/** Cutter blade: half width and half thickness of its hit sweep (m, times its size). */
const CUT_HALF = 0.2, CUT_THICK = 0.18;
/** Air bonus: blades thrown while airborne hit this much harder, reach a bigger weak spot, and refund hover fuel. */
const AIR_DMG = 1.35, AIR_CRIT_PAD = 0.2, GROUND_CRIT_PAD = 0.06, AIR_REFUND = 0.22, AIR_STREAK_LIFT = 0.08, CUT_PIERCE = 2;
/** Cutter rate multiplier on the element rate (5/s -> 4.5/s: each throw should be worth aiming). */
const CUT_RATE = 0.8, CUT_DMG = 1.25;
/** Gust Leap: updraft time, wind-stream speed, and how long you ride it (tap / holding Shift). */
const LIFT_T = 0.18, RIDE_SPEED = 16, RIDE_MIN = 0.7, RIDE_MAX = 1.6;
/**
 * Combos. Twister Seed: a LONE Cutter (no LMB for SEED_LONE before it, none after), then RMB while it flies.
 * Cyclone Dash: slide into your own Cyclone, then Shift within CDASH_LATE. Pressure Drop: slam (C) down into your
 * own Cyclone from at least PD_H metres up.
 */
const CDASH_SPEED = 24, CDASH_T = 0.55, SEED_WINDOW = 0.9, SEED_LONE = 0.6, CDASH_LATE = 0.6, PD_H = 5;
/** Lift: gain per second airborne, extra when fast (over LIFT_FAST m/s), grace on the ground, drain on it; bonus at full. */
const LIFT_AIR = 0.32, LIFT_SPEED = 0.25, LIFT_FAST = 12, LIFT_GRACE = 0.3, LIFT_DRAIN = 1.1, LIFT_DMG = 0.2, LIFT_KNOCK = 0.3;

const AIR_GLOW = INFO[El.Air].glow;
// streak tints: wind, fire, water, shock
const TINTS: Record<string, [number, number, number]> = {
  none: [1, 1, 1], fire: [2.2, 0.75, 0.25], water: [0.45, 0.9, 1.6], shock: [1.2, 1.0, 2.2],
};

interface Cutter { trailAt: number; k: number; tg: number; live: boolean; mine: boolean; x: number; y: number; z: number; dx: number; dy: number; dz: number; d: number; back: boolean; backT: number; boom: boolean; air: boolean; hits: number; roll: number; s: number; ox: number; oy: number; oz: number; hit: Set<number> }
interface Cyc { live: boolean; id: number; mine: boolean; ctr: Center; vx: number; vz: number; t: number; life: number; r: number; steer: boolean; reT: number; carry: string; carryT: number; zapT: number }
interface Trail { t: number; x: number; y: number; z: number; vx: number; vy: number; vz: number }
interface Peer { ctr: Center; seen: number; cone: Cone | null; hx: number; hy: number; hz: number; dx: number; dy: number; dz: number; gSeen: number }

export function airKit(c: Combat, remote: boolean): Kit {
  const fx = new AirFx(c.scene, (x, z) => c.groundY(x, z));
  const S = fx.streaks, L = fx.leaves, B = fx.bits;
  const nid = (Math.random() * 1e6) | 0;
  const rnd = Math.random;
  const v = new THREE.Vector3();

  // ------------------------------------------------------------------ small fx helpers
  const streak = (x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, w: number, len: number, drag = 0, tint = TINTS.none) =>
    Swarm.tint(S.add(x, y, z, vx, vy, vz, life, w, len, drag), tint[0], tint[1], tint[2]);
  const leaf = (x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, size = 0.14) => {
    const p = L.add(x, y, z, vx, vy, vz, life, size * (0.7 + rnd() * 0.6), 1, 1.2, 3);
    p.spin = 8 + rnd() * 10;
    const k = rnd();
    return k < 0.6 ? Swarm.tint(p, 1, 1, 1) : k < 0.85 ? Swarm.tint(p, 1.25, 1.15, 0.6) : Swarm.tint(p, 1.6, 0.9, 0.45);
  };
  const sand = (x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, size = 0.05) => {
    const p = B.add(x, y, z, vx, vy, vz, life, size * (0.6 + rnd() * 0.8), 1, 1.5, 6);
    p.spin = 10;
    return Swarm.tint(p, 1.1, 1.05, 0.95);
  };
  /** A flat ring of streaks blowing outward from a point, perpendicular to (nx, ny, nz). */
  const ringBurst = (x: number, y: number, z: number, nx: number, ny: number, nz: number, n: number, speed: number, len: number) => {
    // two axes perpendicular to n
    let ax = -nz, ay = 0, az = nx;
    if (Math.abs(ny) > 0.9) { ax = 1; ay = 0; az = 0; }
    const al = Math.hypot(ax, ay, az) || 1; ax /= al; ay /= al; az /= al;
    const bx = ny * az - nz * ay, by = nz * ax - nx * az, bz = nx * ay - ny * ax;
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2 + rnd() * 0.3, ca = Math.cos(a), sa = Math.sin(a);
      const ox = ax * ca + bx * sa, oy = ay * ca + by * sa, oz = az * ca + bz * sa;
      const sp = speed * (0.8 + rnd() * 0.4);
      streak(x + ox * 0.4, y + oy * 0.4, z + oz * 0.4, ox * sp - nx * 3, oy * sp - ny * 3, oz * sp - nz * 3, 0.3 + rnd() * 0.15, 0.09, len, 4);
    }
  };
  const dustRing = (x: number, y: number, z: number, r: number, n: number, out: number) => {
    for (let i = 0; i < n; i++) {
      const a = rnd() * Math.PI * 2, ca = Math.cos(a), sa = Math.sin(a);
      c.vfx.dust.add(x + ca * r, y + 0.25, z + sa * r, ca * out * (0.7 + rnd() * 0.6), 0.4 + rnd() * 0.6, sa * out * (0.7 + rnd() * 0.6), 0.7 + rnd() * 0.4, 0.45 + rnd() * 0.35, -0.2, 2.4, 1.8);
    }
  };

  // ------------------------------------------------------------------ hits (Second Wind tracks who I hit)
  const recent = new Map<number, number>();
  let clock = 0;
  // ---- LIFT: Air hits harder the longer you stay off the ground
  let lift = 0, groundT = 0, liftFxT = 0;
  const res: KitRes = { v: 0, label: 'LIFT', state: 0, hand: 0 };
  const cds = new ComboCds();
  const dmgMul = () => 1 + LIFT_DMG * lift, knockMul = () => 1 + LIFT_KNOCK * lift;
  const hit = (id: number, dmg: number, knock: number, sx: number, sz: number, x: number, y: number, z: number, up = 0) => {
    c.dealt(id, dmg * dmgMul(), knock * knockMul(), sx, sz, x, y, z, up * (1 + 0.3 * lift));
    if (c.stats.evo3) recent.set(id, clock);
  };
  /** Pushes with poise (foes brace after a couple of hits) and impact damage when they slam into something. */
  const pusher = pushTracker(c, { streak, sand });
  const push = (o: Target, dmg: number, knock: number, dx: number, dz: number, y: number, up = 0, crit: Crit | null = null) => {
    const e = pusher.push(o, dmg * dmgMul(), knock * knockMul(), dx, dz, y, up, crit);
    if (c.stats.evo3) recent.set(o.id, clock);
    return e;
  };
  /** Pull an enemy toward (cx, cz): knock is applied away from sx/sz, so put that point on the enemy's far side. */
  const pullHit = (o: { id: number; x: number; y: number; z: number; h: number }, cx: number, cz: number, dmg: number, knock: number, up = 0) => {
    const dx = o.x - cx, dz = o.z - cz, d = Math.hypot(dx, dz) || 1;
    hit(o.id, dmg, knock, o.x + (dx / d) * 2, o.z + (dz / d) * 2, o.x, o.y + o.h, o.z, up);
  };

  // ------------------------------------------------------------------ Cutter
  const cutters: Cutter[] = [];
  for (let i = 0; i < 28; i++) cutters.push({ trailAt: 0, k: 1, tg: -1, live: false, mine: false, x: 0, y: 0, z: 0, dx: 0, dy: 0, dz: 1, d: 0, back: false, backT: 0, boom: false, air: false, hits: 0, roll: 0, s: 1, ox: 0, oy: 0, oz: 0, hit: new Set() });
  let rollSign = 1;
  const spawnCutter = (mine: boolean, x: number, y: number, z: number, dx: number, dy: number, dz: number, roll: number, boom: boolean, s: number, air = false) => {
    const cu = cutters.find((q) => !q.live) ?? cutters[0];
    cu.live = true; cu.mine = mine; cu.x = x; cu.y = y; cu.z = z; cu.dx = dx; cu.dy = dy; cu.dz = dz; cu.d = 0; cu.trailAt = 3;
    cu.k = 1; cu.tg = -1; cu.back = false; cu.backT = 0; cu.boom = boom; cu.air = air; cu.hits = 0; cu.roll = roll; cu.s = s; cu.ox = x; cu.oy = y; cu.oz = z; cu.hit.clear();
    // release puff at the hand
    for (let i = 0; i < 5; i++) streak(x, y, z, dx * 14 + (rnd() - 0.5) * 6, dy * 14 + (rnd() - 0.5) * 3, dz * 14 + (rnd() - 0.5) * 6, 0.18, 0.06, 0.9, 6);
    return cu;
  };
  const turnBack = (cu: Cutter) => { cu.back = true; cu.backT = 0; cu.hits = 0; cu.hit.clear(); };
  let airStreak = 0, airStreakT = 0;
  const endCutter = (cu: Cutter) => {
    cu.live = false;
    ringBurst(cu.x, cu.y, cu.z, cu.dx, cu.dy, cu.dz, 8, 7, 0.8);
  };
  const tickCutters = (dt: number) => {
    fx.bladesBegin();
    let targets: ReturnType<typeof c.foes.targets> | null = null;
    for (const cu of cutters) {
      if (!cu.live) continue;
      const px = cu.x, py = cu.y, pz = cu.z;
      let sp = CUT_SPEED;
      if (cu.back) {
        // fly back to the thrower's hand (remote copies return to where it was thrown from)
        cu.backT += dt;
        const tx = cu.mine ? c.body.pos.x : cu.ox, ty = cu.mine ? c.body.pos.y + 1.3 : cu.oy, tz = cu.mine ? c.body.pos.z : cu.oz;
        let ex = tx - cu.x, ey = ty - cu.y, ez = tz - cu.z;
        const l = Math.hypot(ex, ey, ez) || 1;
        if (l < 1.4 || cu.backT > 2) { cu.live = false; ringBurst(cu.x, cu.y, cu.z, cu.dx, cu.dy, cu.dz, 6, 5, 0.7); continue; }
        ex /= l; ey /= l; ez /= l;
        const k = Math.min(1, dt * 10);
        cu.dx += (ex - cu.dx) * k; cu.dy += (ey - cu.dy) * k; cu.dz += (ez - cu.dz) * k;
        const dl = Math.hypot(cu.dx, cu.dy, cu.dz) || 1; cu.dx /= dl; cu.dy /= dl; cu.dz /= dl;
        sp = CUT_SPEED * 1.05;
      }
      // Lensing Cutter: the blade bends onto its target
      if (cu.tg >= 0 && !cu.back) {
        targets ??= c.foes.targets();
        let o: Target | null = null;
        for (const q of targets) if (q.id === cu.tg) { o = q; break; }
        if (!o || cu.hit.has(o.id)) cu.tg = -1;
        else {
          let ex = o.x - cu.x, ey = o.y + o.h * 0.6 - cu.y, ez = o.z - cu.z;
          const l = Math.hypot(ex, ey, ez) || 1; ex /= l; ey /= l; ez /= l;
          const k = Math.min(1, dt * 7);
          cu.dx += (ex - cu.dx) * k; cu.dy += (ey - cu.dy) * k; cu.dz += (ez - cu.dz) * k;
          const dl = Math.hypot(cu.dx, cu.dy, cu.dz) || 1; cu.dx /= dl; cu.dy /= dl; cu.dz /= dl;
          if (rnd() < 0.7) streak(cu.x, cu.y, cu.z, -cu.dx * 3, -cu.dy * 3, -cu.dz * 3, 0.35, 0.07, 1.4, 2, TINTS.none);
        }
      }
      cu.x += cu.dx * sp * dt; cu.y += cu.dy * sp * dt; cu.z += cu.dz * sp * dt;
      cu.d += sp * dt;
      const gy = c.groundY(cu.x, cu.z);
      // Slipstream Blades: an airborne throw leaves a slowing wind trail on the ground below it every 3 m
      if (cu.mine && cu.air && !cu.back && cu.d >= cu.trailAt && gy > -50 && cu.y - gy < 4 && c.hasMod('air.slipstream')) {
        cu.trailAt = cu.d + 3;
        c.zone('mud', cu.x, cu.z, 1.2 * c.stats.size, 1.6, gy);
      }
      // ground or wall: kick dust, then end (or come back)
      if (gy < -50 || cu.y < gy + 0.15) {
        const ky = Math.max(cu.y, gy > -50 ? gy : cu.y);
        dustRing(cu.x, ky, cu.z, 0.3, 4, 3);
        for (let i = 0; i < 4; i++) sand(cu.x, ky + 0.2, cu.z, (rnd() - 0.5) * 5, 3 + rnd() * 3, (rnd() - 0.5) * 5, 0.8);
        if (cu.boom && !cu.back) { turnBack(cu); cu.y = Math.max(cu.y, gy + 0.4); }
        else { endCutter(cu); continue; }
      }
      if (!cu.back && cu.d > CUT_RANGE) { if (cu.boom) turnBack(cu); else { endCutter(cu); continue; } }
      // hits: the blade's path this frame against each foe's hit volume. It is a flat blade: wide sideways (it used
      // to reach 1.05 m + the foe's radius off its line at any height near the foe), thin up and down.
      if (cu.mine) {
        const half = CUT_HALF * cu.s;
        targets ??= c.foes.targets();
        for (const o of targets) {
          if (cu.hit.has(o.id)) continue;
          const h = c.sweepHit(o, px, py, pz, cu.x, cu.y, cu.z, half, CUT_THICK, cu.air ? AIR_CRIT_PAD : GROUND_CRIT_PAD);
          if (!h) continue;
          cu.hit.add(o.id);
          const hl = Math.hypot(cu.dx, cu.dz) || 1;
          const crit = c.critFrom(o, h, cu.k < 1 ? 0.6 : 1);
          // no shove on a plain hit: knockback comes from a crit or the air bonus
          const kb = crit ? 5 : cu.air ? 3 : 0;
          push(o, c.info.basic.dmg * CUT_DMG * cu.k * (cu.air ? AIR_DMG : 1) * (cu.back ? 0.8 : 1), kb, cu.dx / hl, cu.dz / hl, h.y + 0.3, 0, crit);
          if (cu.air) {
            // a run of airborne hits keeps you up: refund hover fuel, and lift on every other one
            airStreak = clock - airStreakT < 1.6 ? airStreak + 1 : 1; airStreakT = clock;
            hoverFuel = Math.min(HOVER_MAX, hoverFuel + AIR_REFUND * (airStreak > 1 ? 1.4 : 1));
            if (airStreak > 1) lift = Math.min(1, lift + AIR_STREAK_LIFT);
          }
          if (++cu.hits >= CUT_PIERCE && !(cu.boom && !cu.back)) { endCutter(cu); break; }
          if (cu.boom && !cu.back && cu.hits >= CUT_PIERCE) { turnBack(cu); break; }
          c.vfx.impact(El.Air, h.x, h.y, h.z, 0.5, 0.4);
          for (let i = 0; i < 4; i++) c.vfx.dust.add(o.x + (rnd() - 0.5), o.y + 0.2, o.z + (rnd() - 0.5), cu.dx * 2, 0.6, cu.dz * 2, 0.5, 0.3 + rnd() * 0.2, -0.3, 2.5, 1.6);
          ringBurst(h.x, h.y, h.z, cu.dx, cu.dy, cu.dz, 6, 6, 0.7);
        }
      }
      // draw: blade + two afterimages
      const s = cu.s * 0.62, f0 = cu.air ? 2 : 1;
      fx.blade(cu.x, cu.y, cu.z, cu.dx, cu.dy, cu.dz, cu.roll, s, f0);
      fx.blade(cu.x - cu.dx * 0.9, cu.y - cu.dy * 0.9, cu.z - cu.dz * 0.9, cu.dx, cu.dy, cu.dz, cu.roll * 0.8, s * 0.88, 0.4 * f0);
      fx.blade(cu.x - cu.dx * 1.9, cu.y - cu.dy * 1.9, cu.z - cu.dz * 1.9, cu.dx, cu.dy, cu.dz, cu.roll * 0.6, s * 0.74, 0.18 * f0);
      // streak lines peeling off both tips and the middle
      const rx = cu.dz, rz = -cu.dx, rl = Math.hypot(rx, rz) || 1;
      for (const side of [-1, 1]) {
        const tx = cu.x + (rx / rl) * side * s * 1.1 - cu.dx * 0.5, tz = cu.z + (rz / rl) * side * s * 1.1 - cu.dz * 0.5;
        streak(tx, cu.y - cu.dy * 0.5, tz, -cu.dx * 4 + (rx / rl) * side * 2, -cu.dy * 4, -cu.dz * 4 + (rz / rl) * side * 2, 0.22, 0.05, 1.6, 3);
      }
      if (rnd() < 0.6) streak(cu.x - cu.dx, cu.y + (rnd() - 0.5) * 0.3, cu.z - cu.dz, -cu.dx * 2, 0, -cu.dz * 2, 0.25, 0.06, 2.2);
      // low over the ground: grass and dust get flicked up along its path
      if (gy > -50 && cu.y - gy < 1.8) {
        const side = (rnd() - 0.5) * 2 * s;
        const gx = cu.x + (rx / rl) * side, gz = cu.z + (rz / rl) * side;
        const p = L.add(gx, gy + 0.1, gz, cu.dx * 6 + (rnd() - 0.5) * 2, 2.5 + rnd() * 3, cu.dz * 6 + (rnd() - 0.5) * 2, 0.6, 0.07 + rnd() * 0.05, 1, 2, 7);
        p.spin = 14;
        if (rnd() < 0.35) c.vfx.dust.add(gx, gy + 0.15, gz, cu.dx * 3, 0.5, cu.dz * 3, 0.5, 0.3, -0.2, 2.5, 1.5);
      }
    }
    fx.bladesEnd();
  };

  // ------------------------------------------------------------------ Gale (visuals shared by local and remote)
  const galeFx = (hx: number, hy: number, hz: number, dx: number, dy: number, dz: number, dt: number) => {
    const n = Math.round(dt * 90 + rnd());
    for (let i = 0; i < n; i++) {
      const t = 0.5 + rnd() * 2, j = 0.25 + t * 0.3;
      streak(hx + dx * t + (rnd() - 0.5) * j, hy + dy * t + (rnd() - 0.5) * j, hz + dz * t + (rnd() - 0.5) * j,
        dx * 30 + (rnd() - 0.5) * 7, dy * 30 + (rnd() - 0.5) * 4, dz * 30 + (rnd() - 0.5) * 7, 0.28 + rnd() * 0.12, 0.06 + rnd() * 0.04, 1.8 + rnd() * 1.4, 1.5);
    }
    if (rnd() < dt * 14) { const t = 1.5 + rnd() * 3; leaf(hx + dx * t + (rnd() - 0.5), hy + dy * t + (rnd() - 0.5), hz + dz * t + (rnd() - 0.5), dx * 16 + (rnd() - 0.5) * 4, dy * 16 + 1 + rnd() * 2, dz * 16 + (rnd() - 0.5) * 4, 0.9); }
    if (rnd() < dt * 40) { const t = 1 + rnd() * 4; sand(hx + dx * t + (rnd() - 0.5) * 0.8, hy + dy * t + (rnd() - 0.5) * 0.8, hz + dz * t + (rnd() - 0.5) * 0.8, dx * 20 + (rnd() - 0.5) * 3, dy * 20 + rnd(), dz * 20 + (rnd() - 0.5) * 3, 0.7); }
    // where the stream meets the ground, sand and dust are swept along it
    if (rnd() < dt * 14) {
      const t = 2 + rnd() * 8, x = hx + dx * t, z = hz + dz * t, gy = c.groundY(x, z);
      if (gy > -50 && hy + dy * t - gy < 2.5) {
        c.vfx.dust.add(x, gy + 0.2, z, dx * 9, 0.5, dz * 9, 0.6, 0.35 + rnd() * 0.25, -0.3, 1.8, 1.8);
        for (let i = 0; i < 2; i++) sand(x, gy + 0.15, z, dx * 12 + (rnd() - 0.5) * 3, 1.5 + rnd() * 2, dz * 12 + (rnd() - 0.5) * 3, 0.7);
      }
    }
  };

  // ------------------------------------------------------------------ Cyclone and Eye of the Storm (visuals)
  const cycs: Cyc[] = [];
  for (let i = 0; i < 6; i++) cycs.push({ live: false, id: 0, mine: false, ctr: { x: 0, y: 0, z: 0 }, vx: 0, vz: 0, t: 0, life: 0, r: 2, steer: false, reT: 0, carry: 'none', carryT: 0, zapT: 0 });
  const carryAt = (x: number, z: number): string => {
    const zn = c.zoneAt(x, z, ['wind']) as { carry?: string | null } | null;
    return zn?.carry ?? 'none';
  };
  /** Ribbons, debris and the carried element whirling around a funnel. `big` = Eye of the Storm. */
  const funnelFx = (ctr: Center, r: number, h: number, dt: number, carry: string, big: boolean, cy: { zapT: number }) => {
    const tint = TINTS[carry] ?? TINTS.none;
    const ns = Math.round(dt * (big ? 260 : 80) + rnd());
    for (let i = 0; i < ns; i++) {
      const hh = rnd() * h, rad = r * (0.35 + (hh / h) * 0.85) * (0.85 + rnd() * 0.35);
      const p = S.add(0, 0, 0, 0, 0, 0, 0.4 + rnd() * 0.35, (big ? 0.12 : 0.08) + rnd() * 0.04, (big ? 2.6 : 1.6) + rnd() * 1.2);
      Swarm.orbit(p, ctr, rnd() * Math.PI * 2, rad, (big ? 3.5 : 7) + rnd() * 3, 0, hh, 1 + rnd() * 2);
      const tk = carry !== 'none' && rnd() < 0.6 ? tint : TINTS.none;
      Swarm.tint(p, tk[0], tk[1], tk[2]);
    }
    if (rnd() < dt * (big ? 40 : 14)) {
      const p = L.add(0, 0, 0, 0, 0, 0, 1.4 + rnd(), 0.13 + rnd() * 0.08, 1);
      p.spin = 12;
      Swarm.orbit(p, ctr, rnd() * 6.28, r * (0.5 + rnd() * 0.5), (big ? 3 : 6) + rnd() * 2, big ? 1.2 : 0.4, rnd() * 1.5, big ? 3.5 : 2.5);
    }
    if (rnd() < dt * (big ? 34 : 10)) {
      const p = B.add(0, 0, 0, 0, 0, 0, 1.2 + rnd(), (big ? 0.12 : 0.06) + rnd() * (big ? 0.2 : 0.06), 1);
      p.spin = 9;
      Swarm.orbit(p, ctr, rnd() * 6.28, r * (0.35 + rnd() * 0.5), (big ? 2.8 : 6) + rnd() * 2, big ? 1 : 0.3, rnd(), big ? 4 : 2.2);
    }
    // dust skirt at the base
    if (rnd() < dt * (big ? 30 : 12)) {
      const a = rnd() * 6.28, ca = Math.cos(a), sa = Math.sin(a), rr = r * (big ? 1 : 0.8);
      c.vfx.dust.add(ctr.x + ca * rr, ctr.y + 0.25, ctr.z + sa * rr, -sa * 5 - ca * 1.5, 0.6, ca * 5 - sa * 1.5, 0.8, (big ? 0.9 : 0.5) + rnd() * 0.4, -0.5, 1.6, 1.7);
    }
    // the carried element whirls with it (Swirl)
    if (carry === 'fire' && rnd() < dt * (big ? 60 : 30)) {
      const a = rnd() * 6.28, hh = rnd() * h * 0.8, rad = r * (0.4 + (hh / h) * 0.8);
      c.vfx.flames.add(ctr.x + Math.cos(a) * rad, ctr.y + hh, ctr.z + Math.sin(a) * rad, -Math.sin(a) * 6, 2.5, Math.cos(a) * 6, 0.45, 0.35 + rnd() * 0.3, -3, 1.5);
      if (rnd() < 0.3) c.vfx.smoke.add(ctr.x + Math.cos(a) * rad, ctr.y + hh + 1, ctr.z + Math.sin(a) * rad, 0, 2, 0, 1.2, 0.4, -0.8, 1.2, 2);
    } else if (carry === 'water' && rnd() < dt * (big ? 80 : 40)) {
      const a = rnd() * 6.28, hh = rnd() * h * 0.8, rad = r * (0.4 + (hh / h) * 0.8);
      c.vfx.drops.add(ctr.x + Math.cos(a) * rad, ctr.y + hh, ctr.z + Math.sin(a) * rad, -Math.sin(a) * 8 + Math.cos(a) * 3, 2 + rnd() * 2, Math.cos(a) * 8 + Math.sin(a) * 3, 0.7, 0.07 + rnd() * 0.08, 10);
    } else if (carry === 'shock' && (cy.zapT -= dt) <= 0) {
      cy.zapT = big ? 0.05 : 0.12;
      const a = rnd() * 6.28, b = a + 1 + rnd() * 2, h1 = rnd() * h * 0.8, h2 = rnd() * h * 0.8;
      const r1 = r * (0.4 + (h1 / h) * 0.8), r2 = r * (0.4 + (h2 / h) * 0.8);
      c.vfx.bolt(ctr.x + Math.cos(a) * r1, ctr.y + h1, ctr.z + Math.sin(a) * r1, ctr.x + Math.cos(b) * r2, ctr.y + h2, ctr.z + Math.sin(b) * r2, 0.05);
    }
  };

  const startCyc = (mine: boolean, id: number, x: number, y: number, z: number, vx: number, vz: number, life: number, r: number, steer: boolean) => {
    let cy = cycs.find((q) => q.live && q.id === id);
    if (!cy) {
      cy = cycs.find((q) => !q.live) ?? cycs[0];
      cy.live = true; cy.id = id; cy.t = 0; cy.carry = 'none'; cy.carryT = 0; cy.zapT = 0;
      // birth: a dust ring sucked inward and a twist of streaks
      dustRing(x, y, z, r * 1.6, 12, -4);
      for (let i = 0; i < 24; i++) Swarm.orbit(S.add(0, 0, 0, 0, 0, 0, 0.5, 0.09, 1.8), cy.ctr, (i / 24) * 6.28, r * 2.2, 8, -r * 2.5, rnd() * 2, 2);
    }
    cy.mine = mine; cy.ctr.x = x; cy.ctr.y = y; cy.ctr.z = z; cy.vx = vx; cy.vz = vz; cy.life = cy.t + life; cy.r = r; cy.steer = steer; cy.reT = 0.3;
  };
  const tickCycs = (dt: number, aim: Aim | null) => {
    for (const cy of cycs) {
      if (!cy.live) continue;
      cy.t += dt;
      cy.ctr.x += cy.vx * dt; cy.ctr.z += cy.vz * dt;
      const gy = c.groundY(cy.ctr.x, cy.ctr.z);
      if (gy > -50) cy.ctr.y += (gy - cy.ctr.y) * Math.min(1, dt * 6);
      if ((cy.carryT -= dt) <= 0) { cy.carryT = 0.25; const k = carryAt(cy.ctr.x, cy.ctr.z); if (k !== 'none') cy.carry = k; }
      funnelFx(cy.ctr, cy.r, 7, dt, cy.carry, false, cy);
      // evo1: the tornado chases the crosshair; re-issue a short-lived zone moving toward it
      if (cy.mine && cy.steer && aim && (cy.reT -= dt) <= 0) {
        cy.reT = 0.3;
        let tx = aim.ax - cy.ctr.x, tz = aim.az - cy.ctr.z;
        const l = Math.hypot(tx, tz), sp = Math.min(7, l * 1.6);
        if (l > 0.01) { tx /= l; tz /= l; } else { tx = 0; tz = 0; }
        cy.vx = tx * sp; cy.vz = tz * sp;
        if (cy.t < cy.life - 0.2) c.zone('wind', cy.ctr.x, cy.ctr.z, cy.r, 0.5, undefined, cy.vx, cy.vz);
        c.send('cyc', [cy.id, cy.ctr.x, cy.ctr.y, cy.ctr.z, cy.vx, cy.vz, cy.life - cy.t, cy.r]);
      }
      if (cy.t >= cy.life || gy < -50) {
        cy.live = false;
        dustRing(cy.ctr.x, cy.ctr.y, cy.ctr.z, 0.5, 8, 6);
        ringBurst(cy.ctr.x, cy.ctr.y + 1, cy.ctr.z, 0, 1, 0, 14, 9, 1.4);
      }
    }
  };

  const storms: { s: Storm; carry: string; carryT: number; zapT: number }[] = fx.storms.map((s) => ({ s, carry: 'none', carryT: 0, zapT: 0 }));
  const startStorm = (x: number, y: number, z: number, dur: number) => {
    c.vfx.juice.hit(El.Air, x, y, z, 6); // juice.ts: flash, debris, decal, linger, shake
    const st = storms.find((q) => !q.s.active) ?? storms[0];
    st.s.start(x, y, z, dur); st.carry = 'none'; st.carryT = 0;
    // anticipation: the air rushes in from far around, then a blast of debris
    dustRing(x, y, z, 11, 26, -9);
    for (let i = 0; i < 60; i++) Swarm.orbit(S.add(0, 0, 0, 0, 0, 0, 0.7, 0.14, 3), st.s.ctr, (i / 60) * 6.28, 13, 3, -12, rnd() * 4, 3);
    for (let i = 0; i < 16; i++) { const a = rnd() * 6.28, d = rnd() * 6; const p = B.add(x + Math.cos(a) * d, y + 0.3, z + Math.sin(a) * d, (rnd() - 0.5) * 4, 8 + rnd() * 8, (rnd() - 0.5) * 4, 1.8, 0.15 + rnd() * 0.25, 1, 0.5, 9); p.spin = 6; }
    c.vfx.burst(x, y + 0.3, z, 13, AIR_GLOW, 0.6, true);
  };
  const tickStorms = (dt: number) => {
    for (const st of storms) {
      if (!st.s.active) continue;
      if ((st.carryT -= dt) <= 0) { st.carryT = 0.25; const k = carryAt(st.s.ctr.x, st.s.ctr.z); if (k !== 'none') st.carry = k; }
      const e = Math.min(1, st.s.t / 0.45);
      funnelFx(st.s.ctr, 6.5 * e, 14, dt, st.carry, true, st);
    }
  };

  // ------------------------------------------------------------------ Gust Leap trails, hover, peers
  const trails: Trail[] = [];
  for (let i = 0; i < 6; i++) trails.push({ t: 9, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0 });
  /** The updraft: a funnel of streaks spiralling up around you, dust and leaves sucked in and thrown up. */
  const updraftCtr: Center = { x: 0, y: 0, z: 0 };
  const updraftFx = (x: number, y: number, z: number, local: boolean) => {
    const ctr = local ? leapCtr : updraftCtr;
    ctr.x = x; ctr.y = y; ctr.z = z;
    // wide enough to be seen from inside (the near fade hides anything hugging the camera)
    for (let i = 0; i < 26; i++) {
      const p = S.add(0, 0, 0, 0, 0, 0, 0.4 + rnd() * 0.2, 0.06 + rnd() * 0.03, 0.9 + rnd() * 0.6);
      Swarm.orbit(p, ctr, (i / 26) * Math.PI * 2 * 2, 2.8 + rnd() * 0.6, 6 + rnd() * 2, -1.8, -0.3 + (i / 26) * 1.4, 6 + rnd() * 3);
    }
    for (let i = 0; i < 10; i++) { const p = L.add(0, 0, 0, 0, 0, 0, 1 + rnd() * 0.5, 0.13 + rnd() * 0.06, 1); p.spin = 12; Swarm.orbit(p, ctr, rnd() * 6.28, 2.4 + rnd(), 6 + rnd() * 2, -1, 0.1, 5 + rnd() * 3); }
    const gy = c.groundY(x, z);
    if (gy > -50 && y - gy < 2.5) { dustRing(x, gy, z, 2.2, 14, -3); for (let i = 0; i < 6; i++) sand(x + (rnd() - 0.5) * 3, gy + 0.2, z + (rnd() - 0.5) * 3, (rnd() - 0.5) * 3, 6 + rnd() * 5, (rnd() - 0.5) * 3, 1.1); }
    ringBurst(x, y + 0.2, z, 0, 1, 0, 18, 8, 1.3);
    c.vfx.burst(x, y + 0.1, z, 2.8, AIR_GLOW, 0.3, true);
  };
  /**
   * Riding the stream: a current of streaks flowing ahead of you and below your eye line (what you ride on),
   * two long rails at your sides, and a wake behind you. During the lift the spiral keeps whirling round you.
   */
  const rideFx = (x: number, y: number, z: number, ux: number, ly: number, uz: number, vx: number, vy: number, vz: number, dt: number, lifting: boolean) => {
    const sp = Math.hypot(vx, vy, vz) || 1, dx = vx / sp, dy = vy / sp, dz = vz / sp;
    if (lifting) {
      if (rnd() < dt * 45) Swarm.orbit(S.add(0, 0, 0, 0, 0, 0, 0.35, 0.06, 1.1), leapCtr, rnd() * 6.28, 2.6 + rnd() * 0.5, 7, -1.5, -0.4 + rnd() * 0.8, 6);
      return;
    }
    const n = Math.round(dt * 70 + rnd());
    for (let i = 0; i < n; i++) {
      const d = 3 + rnd() * 7, sd = (rnd() - 0.5) * 2.6, h = 0.2 + rnd() * 0.9;
      streak(x + ux * d - uz * sd, y + h + ly * d * 0.6, z + uz * d + ux * sd, dx * (sp + 9), dy * (sp + 9), dz * (sp + 9), 0.32 + rnd() * 0.12, 0.07 + rnd() * 0.04, 2.4 + rnd() * 1.6, 0.5);
    }
    if (rnd() < dt * 26) for (const side of [-1, 1]) streak(x + ux * 2.5 - uz * side * 1.9, y + 1.2 + (rnd() - 0.5) * 0.6, z + uz * 2.5 + ux * side * 1.9, dx * (sp + 5), dy * (sp + 5), dz * (sp + 5), 0.4, 0.06, 4, 0.3);
    trailFx(x, y + 0.9, z, vx, vy, vz);
    if (rnd() < dt * 6) leaf(x + ux * 4 + (rnd() - 0.5) * 3, y + 0.4, z + uz * 4 + (rnd() - 0.5) * 3, dx * (sp + 4), dy * sp + 1, dz * (sp + 4), 0.8);
  };
  const trailFx = (x: number, y: number, z: number, vx: number, vy: number, vz: number) => {
    for (let i = 0; i < 2; i++) {
      const a = rnd() * 6.28;
      streak(x + Math.cos(a) * 0.5, y + (rnd() - 0.3) * 1.2, z + Math.sin(a) * 0.5, -vx * 0.25, -vy * 0.25, -vz * 0.25, 0.3, 0.06, 1.8 + rnd(), 2);
    }
  };
  const tickTrails = (dt: number) => {
    for (const tr of trails) {
      if (tr.t > 0.4) continue;
      tr.t += dt;
      tr.vy -= 20 * dt;
      tr.x += tr.vx * dt; tr.y += tr.vy * dt; tr.z += tr.vz * dt;
      trailFx(tr.x, tr.y, tr.z, tr.vx, tr.vy, tr.vz);
    }
  };
  const hoverFx = (ctr: Center, dt: number) => {
    if (rnd() < dt * 40) streak(ctr.x + (rnd() - 0.5) * 0.6, ctr.y - 0.1, ctr.z + (rnd() - 0.5) * 0.6, (rnd() - 0.5) * 1.5, -7, (rnd() - 0.5) * 1.5, 0.3, 0.05, 1.2);
    if (rnd() < dt * 30) Swarm.orbit(S.add(0, 0, 0, 0, 0, 0, 0.35, 0.05, 0.9), ctr, rnd() * 6.28, 0.7, 9, 0.8, -0.1, -1.2);
    const gy = c.groundY(ctr.x, ctr.z);
    if (gy > -50 && ctr.y - gy < 5 && rnd() < dt * 10) dustRing(ctr.x, gy, ctr.z, 0.6 + (ctr.y - gy) * 0.2, 1, 3);
  };
  const jumpFx = (x: number, y: number, z: number) => {
    c.vfx.juice.hit(El.Air, x, y, z, 1); // juice.ts: flash, debris, decal, linger, shake
    ringBurst(x, y + 0.1, z, 0, 1, 0, 16, 7, 1.1);
    for (let i = 0; i < 8; i++) streak(x + (rnd() - 0.5) * 0.8, y, z + (rnd() - 0.5) * 0.8, (rnd() - 0.5) * 2, -10, (rnd() - 0.5) * 2, 0.3, 0.06, 1.6);
    c.vfx.burst(x, y + 0.1, z, 1.8, AIR_GLOW, 0.25, true);
  };

  const downFx = (x: number, y: number, z: number, r: number, out: boolean) => {
    c.vfx.juice.hit(El.Air, x, y, z, r * 0.8); // juice.ts: flash, debris, decal, linger, shake
    // the downdraft: a column of streaks hammering down
    for (let i = 0; i < 26; i++) { const a = rnd() * 6.28, d = rnd() * 1.6; streak(x + Math.cos(a) * d, y + 4 + rnd() * 4, z + Math.sin(a) * d, 0, -30, 0, 0.25, 0.08, 2.6); }
    c.vfx.burst(x, y + 0.2, z, out ? r : r * 0.5, AIR_GLOW, 0.4, true);
    if (out) {
      // blow out: a flat shock ring of streaks, dust and leaves thrown wide
      ringBurst(x, y + 0.4, z, 0, 1, 0, 40, 22, 2.4);
      ringBurst(x, y + 1.2, z, 0, 1, 0, 24, 16, 1.8);
      dustRing(x, y, z, 1, 26, 12);
      for (let i = 0; i < 14; i++) { const a = rnd() * 6.28; leaf(x + Math.cos(a), y + 0.3, z + Math.sin(a), Math.cos(a) * 12, 3 + rnd() * 4, Math.sin(a) * 12, 1.5); }
      for (let i = 0; i < 12; i++) { const a = rnd() * 6.28; const p = B.add(x, y + 0.3, z, Math.cos(a) * 9, 5 + rnd() * 5, Math.sin(a) * 9, 1.2, 0.1 + rnd() * 0.12, 1, 0.5, 18); p.spin = 8; }
    } else {
      // pull in: streaks and dust converge from the rim, then a pop at the centre
      for (let i = 0; i < 36; i++) {
        const a = (i / 36) * 6.28, ca = Math.cos(a), sa = Math.sin(a);
        streak(x + ca * r, y + 0.4 + rnd() * 1.2, z + sa * r, -ca * r * 3, 0, -sa * r * 3, 0.3, 0.08, 2);
      }
      dustRing(x, y, z, r, 20, -r * 1.6);
      ringBurst(x, y + 0.8, z, 0, 1, 0, 14, 6, 1);
      for (let i = 0; i < 10; i++) { const a = rnd() * 6.28; leaf(x + Math.cos(a) * r, y + 0.3, z + Math.sin(a) * r, -Math.cos(a) * 10, 2 + rnd() * 3, -Math.sin(a) * 10, 0.9); }
    }
  };

  // other players' held effects (gale stream, hover), keyed by their kit id
  const peers = new Map<number, Peer>();
  const peer = (id: number): Peer => {
    let p = peers.get(id);
    if (!p) { p = { ctr: { x: 0, y: 0, z: 0 }, seen: 9, cone: null, hx: 0, hy: 0, hz: 0, dx: 0, dy: 0, dz: 1, gSeen: 9 }; peers.set(id, p); }
    return p;
  };
  const freeCone = (): Cone | null => {
    for (const cn of fx.cones) { let used = false; for (const p of peers.values()) if (p.cone === cn && p.gSeen < 0.5) used = true; if (!used && cn.seen > 0.5) return cn; }
    return null;
  };
  const tickPeers = (dt: number) => {
    for (const p of peers.values()) {
      p.seen += dt; p.gSeen += dt;
      if (p.seen < 0.2) hoverFx(p.ctr, dt);
      if (p.gSeen < 0.2) {
        if (!p.cone) p.cone = freeCone();
        p.cone?.show(p.hx + p.dx * 0.6, p.hy + p.dy * 0.6, p.hz + p.dz * 0.6, p.dx, p.dy, p.dz);
        galeFx(p.hx, p.hy, p.hz, p.dx, p.dy, p.dz, dt);
      } else if (p.cone && p.gSeen > 0.5) p.cone = null;
    }
  };

  const tickAll = (dt: number, aim: Aim | null) => {
    clock += dt;
    if (!remote) pusher.tick(dt, null);
    tickCutters(dt);
    tickCycs(dt, aim);
    tickStorms(dt);
    tickTrails(dt);
    tickPeers(dt);
    tickPosts(dt);
    fx.update(dt);
  };

  // ------------------------------------------------------------------ local state
  let holdT = 0, galing = false, galeFuel = GALE_MAX, galeIdle = 0, galeTick = 0, galeSend = 0;
  let hoverFuel = HOVER_MAX, hovering = false, hoverSend = 0, jumpPrev = false, wasGrounded = true, airPresses = 0, extraUsed = false;
  let leapT = 9, riding = 0, rideSend = 0;
  const leapCtr: Center = { x: 0, y: 0, z: 0 };
  let eye: { x: number; y: number; z: number; t: number; tick: number } | null = null;
  const hoverCtr: Center = { x: 0, y: 0, z: 0 };
  const myCone = fx.cones[0];
  // ---- combo state
  const pl = c.body as MoveBody & { sliding?: number };
  let lonePress = -9, loneOk = false, seedCue = false, cycSlideAt = -9, cycCue = false, pdCue = false, cueGlow = 0;
  /** Cyclones (any owner's copy here) within `r` of (x, z) end now, quietly (Pressure Drop swallows them). */
  const endCycsNear = (x: number, z: number, r: number) => { for (const cy of cycs) if (cy.live && (cy.ctr.x - x) ** 2 + (cy.ctr.z - z) ** 2 < r * r) cy.live = false; };
  /** My live cyclone at (x, z), with `pad` metres of slack, or null. */
  const myCycAt = (x: number, z: number, pad: number): Cyc | null => {
    for (const cy of cycs) if (cy.live && cy.mine && (cy.ctr.x - x) ** 2 + (cy.ctr.z - z) ** 2 < (cy.r + pad) ** 2) return cy;
    return null;
  };
  /** A combo window opened: a twist of wind wraps the hands, and a soft ping. */
  const handCue = (aim: Aim) => {
    for (let i = 0; i < 10; i++) { const a = (i / 10) * 6.28; streak(aim.hx + Math.cos(a) * 0.35, aim.hy, aim.hz + Math.sin(a) * 0.35, -Math.sin(a) * 4, 1.5, Math.cos(a) * 4, 0.25, 0.05, 0.6, 2); }
    cue(1180);
    cueGlow = 0.35;
  };
  let lastCut: Cutter | null = null, cutAt = -9, hoverAt = -9, cdashT = 0, cdx = 0, cdz = 1, cdSend = 0, pdT = -1, pdX = 0, pdY = 0, pdZ = 0, wallT = 0;
  const cdHit = new Set<number>();

  /** Cyclone Dash: a tight spiral of wind wraps you as you shoot along the ground; dust and leaves torn up behind. */
  const cdashFx = (x: number, y: number, z: number, dx: number, dz: number, n: number) => {
    // a spiral of short gusts wound round you (front and sides only: nothing streams back over the camera)
    for (let i = 0; i < n; i++) {
      const a = (rnd() - 0.5) * 3.6, ca = Math.cos(a), sa = Math.sin(a);
      const ox = dx * ca - dz * sa, oz = dz * ca + dx * sa, h = 0.2 + rnd() * 1.6;
      streak(x + ox * 1.5, y + h, z + oz * 1.5, dx * 24 - oz * 9, 2.5, dz * 24 + ox * 9, 0.14, 0.07, 0.9, 1);
    }
    // dust thrown out to both sides (not back into the camera), leaves, and short rails of wind along you
    const g = c.groundY(x, z), sd = rnd() < 0.5 ? -1 : 1;
    if (g > -50 && rnd() < 0.8) c.vfx.dust.add(x - dz * sd * 0.9, g + 0.15, z + dx * sd * 0.9, -dz * sd * 5 - dx, 0.5, dx * sd * 5 - dz, 0.5, 0.3 + rnd() * 0.15, -0.2, 2.4, 1.5);
    if (rnd() < 0.5) leaf(x - dz * sd * 1.2, y + 0.3, z + dx * sd * 1.2, -dz * sd * 6, 3 + rnd() * 3, dx * sd * 6, 0.8);
    for (const side of [-1, 1]) streak(x - dz * side * 1.3 + dx * 2, y + 0.7, z + dx * side * 1.3 + dz * 2, -dx * 20, 0, -dz * 20, 0.12, 0.06, 1.8, 0.5);
  };
  const tickCdash = (dt: number) => {
    if (cdashT <= 0) return;
    const b = c.body;
    cdashT -= dt;
    b.vel.x = cdx * CDASH_SPEED * c.stats.speed; b.vel.z = cdz * CDASH_SPEED * c.stats.speed;
    cdashFx(b.pos.x, b.pos.y, b.pos.z, cdx, cdz, 3);
    if ((cdSend -= dt) <= 0) { cdSend = 0.05; c.send('cds', [b.pos.x, b.pos.y, b.pos.z, cdx, cdz]); }
    for (const o of c.foes.targets()) {
      if (cdHit.has(o.id) || (o.x - b.pos.x) ** 2 + (o.z - b.pos.z) ** 2 > (2.6 + o.r) ** 2 || Math.abs(o.y - b.pos.y) > 2.5) continue;
      cdHit.add(o.id);
      // batted aside: away from your line, and up
      const side = (o.x - b.pos.x) * -cdz + (o.z - b.pos.z) * cdx >= 0 ? 1 : -1;
      const nx = -cdz * side * 0.8 + cdx * 0.6, nz = cdx * side * 0.8 + cdz * 0.6;
      hit(o.id, 26, 10, o.x - nx * 2, o.z - nz * 2, o.x, o.y + o.h, o.z, 5);
      ringBurst(o.x, o.y + o.h * 0.6, o.z, cdx, 0, cdz, 10, 8, 1);
    }
    if (cdashT <= 0) ringBurst(b.pos.x + cdx, b.pos.y + 0.8, b.pos.z + cdz, cdx, 0, cdz, 14, 8, 1);
  };
  const cycloneDash = () => {
    const b = c.body, look = b.look(v), hl = Math.hypot(look.x, look.z) || 1;
    cdx = look.x / hl; cdz = look.z / hl; cdashT = CDASH_T; cdHit.clear();
    cds.start('air.cyclone_dash');
    riding = 0;
    ringBurst(b.pos.x, b.pos.y + 0.8, b.pos.z, cdx, 0, cdz, 18, 10, 1.4);
    c.vfx.burst(b.pos.x, b.pos.y + 0.1, b.pos.z, 2.4, AIR_GLOW, 0.25, true);
    c.vfx.shake = Math.max(c.vfx.shake, 0.15);
    c.combo('air.cyclone_dash');
  };

  /** Twister Seed: the flying blade blooms into a cyclone where it is. */
  const twister = (cu: Cutter): boolean => {
    const gy = c.groundY(cu.x, cu.z);
    if (gy < -50 || cu.y - gy > 7 || !cds.ok(c, 'air.twister')) return false;
    if (!c.useTech()) return false;
    cds.start('air.twister');
    const r = 2.9 * c.stats.size, id = (Math.random() * 1e9) | 0, vx = cu.dx * 2, vz = cu.dz * 2;
    endCutter(cu);
    ringBurst(cu.x, cu.y, cu.z, 0, 1, 0, 22, 12, 1.6);
    c.zone('wind', cu.x, cu.z, r, 5.5, gy, vx, vz);
    startCyc(true, id, cu.x, gy, cu.z, vx, vz, 5.5, r, false);
    c.send('cyc', [id, cu.x, gy, cu.z, vx, vz, 5.5, r]);
    c.send('tws', [cu.x, cu.y, cu.z]);
    c.area(cu.x, cu.z, r + 1.5, 30, 0, gy, 6);
    c.vfx.burst(cu.x, gy + 0.2, cu.z, r * 1.6, AIR_GLOW, 0.4, true);
    c.combo('air.twister');
    return true;
  };

  /** Pressure Drop: first the air is sucked in from all around (a contracting ring), then it blasts straight up. */
  const pdInFx = (x: number, y: number, z: number, r: number, local: boolean) => {
    // the rim streams inward; on my own screen the part of the ring behind me (where the camera is) is left out
    const look = c.body.look(v), hl = Math.hypot(look.x, look.z) || 1, lx = look.x / hl, lz = look.z / hl;
    for (let i = 0; i < 48; i++) {
      const a = (i / 48) * 6.28, ca = Math.cos(a), sa = Math.sin(a);
      if (local && ca * lx + sa * lz < -0.35) continue;
      streak(x + ca * r, y + 0.3 + rnd() * 1.4, z + sa * r, -ca * r * 2.4, 0, -sa * r * 2.4, 0.38, 0.09, 2.4, 0.5);
      // dust only rolls part of the way in (it would pile up on the camera at the centre), only ahead on my screen
      if (i % 2 === 0 && (!local || ca * lx + sa * lz > 0.3)) c.vfx.dust.add(x + ca * r, y + 0.25, z + sa * r, -ca * r * 0.9, 0.4, -sa * r * 0.9, 0.6, 0.3 + rnd() * 0.2, -0.2, 2.4, 1.2);
    }
    for (let i = 0; i < 12; i++) { const a = rnd() * 6.28; leaf(x + Math.cos(a) * r, y + 0.3, z + Math.sin(a) * r, -Math.cos(a) * r * 2, 1.5, -Math.sin(a) * r * 2, 0.6); }
  };
  const pdOutFx = (x: number, y: number, z: number, r: number, local = false) => {
    c.vfx.juice.hit(El.Air, x, y, z, r); // juice.ts: flash, debris, decal, linger, shake
    for (let i = 0; i < 40; i++) { const a = rnd() * 6.28, d = rnd() * r * 0.6; streak(x + Math.cos(a) * d, y + 0.2, z + Math.sin(a) * d, Math.cos(a) * 2, 22 + rnd() * 10, Math.sin(a) * 2, 0.45, 0.1, 3.2, 1); }
    ringBurst(x, y + 0.3, z, 0, 1, 0, 24, 12, 1.4);
    if (!local) dustRing(x, y, z, 1, 10, 6); // on my own screen the dust would blow straight through the camera
    for (let i = 0; i < 14; i++) { const a = rnd() * 6.28; const p = B.add(x + Math.cos(a) * 2, y + 0.3, z + Math.sin(a) * 2, Math.cos(a) * 2, 12 + rnd() * 8, Math.sin(a) * 2, 1.6, 0.1 + rnd() * 0.15, 1, 0.5, 12); p.spin = 9; }
    c.vfx.burst(x, y + 0.2, z, r * 0.8, AIR_GLOW, 0.4, true);
  };
  const tickPd = (dt: number) => {
    if (pdT < 0) return;
    pdT -= dt;
    if (pdT > 0) return;
    pdT = -1;
    const r = 5.5 * c.stats.size;
    pdOutFx(pdX, pdY, pdZ, r, true);
    c.send('pd', [pdX, pdY, pdZ, r, 1]);
    c.area(pdX, pdZ, r, 45, 3, pdY, 13);
    c.vfx.shake = Math.max(c.vfx.shake, 0.4);
  };

  /** Wind Wall: posts of rising wind left along the slide; foes that touch it are shoved back off it. */
  const posts: { x: number; y: number; z: number; t: number; mine: boolean }[] = Array.from({ length: 24 }, () => ({ x: 0, y: 0, z: 0, t: 0, mine: false }));
  let postI = 0;
  const wallHit = new Map<number, number>();
  const addPost = (x: number, y: number, z: number, mine: boolean) => {
    const p = posts[postI]; postI = (postI + 1) % posts.length;
    p.x = x; p.y = y; p.z = z; p.t = 3; p.mine = mine;
    dustRing(x, y, z, 0.3, 2, 2);
  };
  const tickPosts = (dt: number) => {
    let targets: Target[] | null = null;
    for (const p of posts) {
      if (p.t <= 0) continue;
      p.t -= dt;
      if (rnd() < dt * 9) streak(p.x + (rnd() - 0.5) * 0.6, p.y + 0.1, p.z + (rnd() - 0.5) * 0.6, (rnd() - 0.5) * 0.6, 7 + rnd() * 4, (rnd() - 0.5) * 0.6, 0.4, 0.06, 1.8, 1.5);
      if (rnd() < dt * 3) sand(p.x, p.y + 0.2, p.z, (rnd() - 0.5) * 2, 4 + rnd() * 3, (rnd() - 0.5) * 2, 0.8);
      if (!p.mine) continue;
      targets ??= c.foes.targets();
      for (const o of targets) {
        if ((o.x - p.x) ** 2 + (o.z - p.z) ** 2 > (1.2 + o.r) ** 2 || Math.abs(o.y - p.y) > 3) continue;
        if (clock - (wallHit.get(o.id) ?? -9) < 0.6) continue;
        wallHit.set(o.id, clock);
        const dx = o.x - p.x, dz = o.z - p.z, d = Math.hypot(dx, dz) || 1;
        push(o, 8, 9, dx / d, dz / d, o.y + o.h);
        ringBurst(o.x, o.y + o.h * 0.5, o.z, dx / d, 0, dz / d, 8, 6, 0.9);
      }
    }
  };
  if (!remote) c.body.canGlide = true;

  const aimDir3 = (aim: Aim): [number, number, number] => {
    const dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz, l = Math.hypot(dx, dy, dz) || 1;
    return [dx / l, dy / l, dz / l];
  };

  const fireCutter = (aim: Aim) => {
    const [dx, dy, dz] = aimDir3(aim);
    rollSign = -rollSign;
    const roll = rollSign * (0.18 + rnd() * 0.2), boom = c.stats.evo2, s = c.stats.size;
    const fan = c.hasMod('air.fan');
    const air = !c.body.grounded;
    lastCut = spawnCutter(true, aim.hx, aim.hy, aim.hz, dx, dy, dz, roll, boom, fan ? s * 0.7 : s, air);
    c.send('cut', [aim.hx, aim.hy, aim.hz, dx, dy, dz, roll, boom ? 1 : 0, fan ? s * 0.7 : s, air ? 1 : 0]);
    if (fan) {
      // Fan of Blades: two more, smaller blades spreading out to the sides (each hits for 55%)
      lastCut.k = 0.55;
      for (const a of [-0.3, 0.3]) {
        const cs = Math.cos(a), sn = Math.sin(a), fx1 = dx * cs - dz * sn, fz1 = dx * sn + dz * cs;
        spawnCutter(true, aim.hx, aim.hy, aim.hz, fx1, dy, fz1, -roll, boom, s * 0.6, air).k = 0.55;
        c.send('cut', [aim.hx, aim.hy, aim.hz, fx1, dy, fz1, -roll, boom ? 1 : 0, s * 0.6, air ? 1 : 0]);
      }
    }
    cutAt = clock;
    if (lastCut && c.hasMod('air.lensing')) {
      // the foe closest to the crosshair, within a narrow cone
      let best = -1, bs = 0.3;
      for (const o of c.foes.targets()) {
        const ox = o.x - aim.hx, oy = o.y + o.h * 0.5 - aim.hy, oz = o.z - aim.hz, t = ox * dx + oy * dy + oz * dz;
        if (t < 1 || t > CUT_RANGE) continue;
        const off = Math.hypot(ox - dx * t, oy - dy * t, oz - dz * t) / t;
        if (off < bs) { bs = off; best = o.id; }
      }
      lastCut.tg = best;
    }
    c.verb('basic');
  };

  const tickGale = (dt: number, aim: Aim, on: boolean) => {
    if (!on) {
      if (galing) { galing = false; galeIdle = 0; }
      galeIdle += dt;
      if (galeIdle > 0.4) galeFuel = Math.min(GALE_MAX, galeFuel + dt * 1.25);
      return;
    }
    if (!galing) { galing = true; c.io.cast('basic'); galeTick = 0; c.verb('air.gale'); }
    galeFuel = Math.max(0, galeFuel - dt);
    const [dx, dy, dz] = aimDir3(aim);
    myCone.show(aim.hx + dx * 0.6, aim.hy + dy * 0.6, aim.hz + dz * 0.6, dx, dy, dz);
    galeFx(aim.hx, aim.hy, aim.hz, dx, dy, dz, dt);
    if ((galeTick -= dt) <= 0) {
      galeTick = 0.12;
      const reach = 10 * c.stats.size;
      for (const o of c.foes.targets()) {
        const rx = o.x - aim.hx, ry = o.y + o.h * 0.5 - aim.hy, rz = o.z - aim.hz;
        const t = rx * dx + ry * dy + rz * dz;
        if (t < 0 || t > reach + o.r) continue;
        const px = rx - dx * t, py = ry - dy * t, pz = rz - dz * t;
        if (Math.hypot(px, py, pz) > 0.9 + t * 0.42 + o.r) continue;
        // stronger up close; knock is away from a point behind the enemy along the stream
        const hl = Math.hypot(dx, dz) || 1;
        push(o, 3, 5 * (1.2 - t / (reach * 1.6)), dx / hl, dz / hl, o.y + o.h);
      }
    }
    if ((galeSend -= dt) <= 0) { galeSend = 0.08; c.send('gale', [nid, aim.hx, aim.hy, aim.hz, dx, dy, dz]); }
  };

  const tickMovement = (dt: number, inp: Input) => {
    const b = c.body;
    // ---- Hover fuel and the extra air jump
    if (b.grounded) { hoverFuel = Math.min(HOVER_MAX, hoverFuel + dt * 4); airPresses = 0; extraUsed = false; }
    const press = inp.jump && !jumpPrev;
    if (press && !b.grounded) {
      if (wasGrounded) { /* the ground jump itself */ }
      else if (b.riding) { /* not used */ }
      else {
        airPresses++;
        // the first air press is the body's own double jump; the next one (once per airtime) is Air's third jump
        if (airPresses >= 2 && !extraUsed) {
          extraUsed = true;
          b.impulse(b.vel.x, Math.max(b.vel.y, 7.5), b.vel.z, true);
          jumpFx(b.pos.x, b.pos.y, b.pos.z);
          c.send('jmp', [b.pos.x, b.pos.y, b.pos.z]);
        }
      }
    }
    jumpPrev = inp.jump;
    wasGrounded = b.grounded;
    // Wall Updraft (kits/climb.ts): hovering against a face rides the wind up it instead of sinking
    const wallRise = airWallRise(c);
    hovering = !b.grounded && inp.jump && (b.vel.y <= 0 || (wallRise !== null && b.vel.y < wallRise)) && b.vel.y > -5 && hoverFuel > 0;
    if (hovering) {
      if (clock - hoverAt > 0.3) c.verb('air.hover');
      hoverAt = clock;
      hoverFuel = Math.max(0, hoverFuel - dt);
      // hold altitude with a gentle sink instead of just falling slowly
      b.vel.y += ((wallRise ?? -0.35) - b.vel.y) * Math.min(1, dt * 12);
      hoverCtr.x = b.pos.x; hoverCtr.y = b.pos.y; hoverCtr.z = b.pos.z;
      hoverFx(hoverCtr, dt);
      if ((hoverSend -= dt) <= 0) { hoverSend = 0.1; c.send('hov', [nid, b.pos.x, b.pos.y, b.pos.z]); }
    }
    b.canGlide = hoverFuel > 0;

    // ---- Shift: Gust Leap. Phase 1: a spiral updraft lifts you. Phase 2: you ride a wind stream along your look.
    // combo: slide into your own Cyclone, then Shift = Cyclone Dash (instead of a Gust Leap)
    const slidingNow = (pl.sliding ?? 0) > 0 && b.grounded;
    if (slidingNow && myCycAt(b.pos.x, b.pos.z, 0.8)) { cycSlideAt = clock; if (!cycCue && cds.ok(c, 'air.cyclone_dash')) { cycCue = true; handCue(inp.aim); } }
    if (!slidingNow && clock - cycSlideAt > CDASH_LATE) cycCue = false;
    if (inp.moveDown && clock - cycSlideAt < CDASH_LATE && cdashT <= 0 && cds.ok(c, 'air.cyclone_dash') && c.useCharge()) { c.verb('move'); cycSlideAt = -9; cycloneDash(); }
    else if (inp.moveDown && cdashT <= 0 && c.useCharge()) {
      c.verb('move');
      const look = b.look(v), p = b.pos;
      const hl = Math.hypot(look.x, look.z) || 1;
      // the updraft takes most of your speed and turns it upward, nudging you the way you look
      const keep = 0.35;
      b.impulse(b.vel.x * keep + (look.x / hl) * 4, Math.max(b.vel.y, 0) * 0.3 + 12.5, b.vel.z * keep + (look.z / hl) * 4, true);
      c.area(p.x, p.z, 3.5, 8, 10, p.y, 3);
      updraftFx(p.x, p.y, p.z, true);
      c.send('leap', [p.x, p.y, p.z, look.x, look.y, look.z]);
      if (c.hasMod('air.tailwind')) {
        // Tailwind: the take-off blasts the ground around you, throwing enemies back
        const g = c.groundY(p.x, p.z), gy = g > -50 ? g : p.y;
        c.area(p.x, p.z, 5.5, 18, 14, gy, 4);
        downFx(p.x, gy, p.z, 5.5, true);
        c.send('down', [p.x, gy, p.z, 5.5, 1]);
      }
      c.vfx.shake = Math.max(c.vfx.shake, 0.12);
      leapT = 0; riding = 1;
    }
    if (riding) {
      leapT += dt;
      leapCtr.x = b.pos.x; leapCtr.y = b.pos.y; leapCtr.z = b.pos.z;
      const look = b.look(v), hl = Math.hypot(look.x, look.z) || 1, ux = look.x / hl, uz = look.z / hl;
      if (riding === 1 && leapT > LIFT_T) riding = 2;
      if (riding === 2) {
        // carried by the stream: speed builds along your look, a gentle glide you can dive or climb
        const sp = RIDE_SPEED * c.stats.speed, k = Math.min(1, dt * 3.5);
        b.vel.x += (ux * sp - b.vel.x) * k; b.vel.z += (uz * sp - b.vel.z) * k;
        const ty = Math.max(-7, Math.min(4.5, look.y * 9 + 0.6));
        b.vel.y += 24 * dt * 0.85; // the stream holds you up (most of your weight)
        b.vel.y += (ty - b.vel.y) * Math.min(1, dt * 3);
        if ((rideSend -= dt) <= 0) { rideSend = 0.1; c.send('ride', [nid, b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y, b.vel.z]); }
      }
      rideFx(b.pos.x, b.pos.y, b.pos.z, ux, look.y, uz, b.vel.x, b.vel.y, b.vel.z, dt, riding === 1);
      const maxT = inp.move ? RIDE_MAX : RIDE_MIN;
      if (leapT > maxT || (b.grounded && leapT > 0.3)) {
        riding = 0;
        ringBurst(b.pos.x, b.pos.y + 0.9, b.pos.z, ux, 0, uz, 10, 6, 1);
      }
    }
  };

  const tickSecondWindAndCombos = (dt: number) => {
    tickCdash(dt);
    tickPd(dt);
    const b = c.body;
    if (c.hasMod('air.wind_wall') && (pl.sliding ?? 0) > 0 && b.grounded && (wallT -= dt) <= 0) {
      wallT = 0.1;
      const g = c.groundY(b.pos.x, b.pos.z);
      if (g > -50) { addPost(b.pos.x, g, b.pos.z, true); c.send('ww', [b.pos.x, g, b.pos.z]); }
    }
  };
  const tickSecondWind = () => {
    if (!c.stats.evo3 || recent.size === 0) return;
    const targets = c.foes.targets();
    for (const [id, t] of recent) {
      if (clock - t > 1.5) { recent.delete(id); continue; }
      let alive = false;
      for (const o of targets) if (o.id === id) { alive = true; break; }
      if (!alive) {
        recent.delete(id);
        hoverFuel = HOVER_MAX;
        const p = c.body.pos;
        ringBurst(p.x, p.y + 1, p.z, 0, 1, 0, 10, 5, 1);
      }
    }
  };

  const tickEye = (dt: number) => {
    const e = eye;
    if (!e) return;
    e.t += dt;
    if ((e.tick -= dt) <= 0) {
      e.tick = 0.5;
      for (const o of c.foes.targets()) {
        if ((o.x - e.x) ** 2 + (o.z - e.z) ** 2 > 7.5 * 7.5 || Math.abs(o.y - e.y) > 14) continue;
        pullHit(o, e.x, e.z, 10, 3, 8);
      }
    }
    if (e.t >= 4.2) {
      eye = null;
      if (c.hasMod('air.storm_slam')) {
        // Storm Slam: everything the eye held is hurled into the ground
        for (const o of c.foes.targets()) if ((o.x - e.x) ** 2 + (o.z - e.z) ** 2 < 9 * 9 && Math.abs(o.y - e.y) < 14) hit(o.id, 55, 4, e.x, e.z, o.x, o.y + o.h, o.z);
        downFx(e.x, e.y, e.z, 8, true);
        c.send('down', [e.x, e.y, e.z, 8, 1]);
        c.vfx.shake = Math.max(c.vfx.shake, 0.5);
      }
    }
  };

  /** Lift builds in the air and drains on the ground; at high lift wind streams wrap around you. */
  const tickLift = (dt: number) => {
    const b = c.body, hs = Math.hypot(b.vel.x, b.vel.z);
    if (b.grounded && !b.riding) {
      groundT += dt;
      if (groundT > LIFT_GRACE) lift = Math.max(0, lift - dt * LIFT_DRAIN);
    } else {
      groundT = 0;
      lift = Math.min(1, lift + dt * (LIFT_AIR + (hs > LIFT_FAST ? LIFT_SPEED : 0)));
    }
    if (lift > 0.35 && (liftFxT -= dt) <= 0) {
      liftFxT = 0.16 - lift * 0.1;
      // a ribbon of wind circling your waist (front and sides only: nothing streams over the camera)
      const look = b.look(v), hl = Math.hypot(look.x, look.z) || 1, lx = look.x / hl, lz = look.z / hl;
      const a = (rnd() - 0.5) * 3.4, ca = Math.cos(a), sa = Math.sin(a), ox = lx * ca - lz * sa, oz = lz * ca + lx * sa;
      streak(b.pos.x + ox * 0.9, b.pos.y + 0.6 + rnd() * 0.8, b.pos.z + oz * 0.9, -oz * 7 + b.vel.x * 0.8, 0.6, ox * 7 + b.vel.z * 0.8, 0.22, 0.045 + lift * 0.03, 0.8 + lift, 1);
    }
  };

  return {
    resource() {
      res.v = lift; res.label = 'LIFT';
      res.state = lift >= 0.75 ? 1 : 0;
      res.hand = cueGlow > 0 ? 1 : lift * 0.5;
      return res;
    },
    update(dt, inp: Input) {
      if (remote) return;
      const aim = inp.aim;
      cds.tick(dt);
      tickLift(dt);
      cueGlow = Math.max(0, cueGlow - dt);
      // LMB: tap = Cutter (on press), hold = Gale. Twister Seed wants a lone cutter: no other press just before or after.
      if (inp.fireDown) {
        holdT = 0;
        const lone = clock - lonePress >= SEED_LONE;
        lonePress = clock;
        loneOk = false; seedCue = false;
        if (c.useFire(CUT_RATE)) { fireCutter(aim); loneOk = lone; }
      }
      if (loneOk && !seedCue && lastCut && lastCut.live && !lastCut.back && lastCut.d > 5 && clock - cutAt < SEED_WINDOW && c.techCd <= 0 && cds.ok(c, 'air.twister')) { seedCue = true; handCue(aim); }
      // Pressure Drop: high over my own cyclone, a cue says a slam now would land in it
      { const b = c.body, g = c.groundY(b.pos.x, b.pos.z);
        const over = !b.grounded && g > -50 && b.pos.y - g >= PD_H && myCycAt(b.pos.x, b.pos.z, 1.5) !== null;
        if (over && !pdCue && cds.ok(c, 'air.pressure_drop')) { pdCue = true; handCue(aim); }
        if (b.grounded) pdCue = false; }
      if (inp.fire) holdT += dt; else holdT = 0;
      const galeOn = false; // the Gale hold stream is gone: LMB is tap-to-aim blades only
      tickGale(dt, aim, galeOn);
      // combo: Cutter, then RMB while it flies = Twister Seed (the cyclone blooms where the blade is)
      let seeded = false;
      if (inp.techDown && loneOk && lastCut && lastCut.live && lastCut.mine && !lastCut.back && lastCut.d > 5 && clock - cutAt < SEED_WINDOW && c.techCd <= 0) seeded = twister(lastCut);
      if (seeded) { lastCut = null; c.verb('tech'); }
      // RMB: Cyclone
      else if (inp.techDown || (inp.tech && c.techCd <= 0)) {
        const fx0 = aim.ax - aim.px, fz0 = aim.az - aim.pz, fl = Math.hypot(fx0, fz0) || 1, dx = fx0 / fl, dz = fz0 / fl;
        let x = aim.px + dx * 4.5, z = aim.pz + dz * 4.5, gy = c.groundY(x, z);
        if (gy < -50) { x = aim.px + dx * 2; z = aim.pz + dz * 2; gy = c.groundY(x, z); }
        if (gy > -50 && c.useTech()) {
          const r = 2.2 * c.stats.size, steer = c.stats.evo1, id = (Math.random() * 1e9) | 0;
          const vx = dx * 2.5, vz = dz * 2.5;
          if (c.hasMod('air.twin_cyclone')) {
            // Twin Cyclone: two smaller twisters drifting apart
            for (const a of [-0.55, 0.55]) {
              const cs = Math.cos(a), sn = Math.sin(a), tx = (dx * cs - dz * sn) * 3.2, tz = (dx * sn + dz * cs) * 3.2, id2 = (Math.random() * 1e9) | 0, r2 = r * 0.8;
              const x2 = x + (a < 0 ? dz : -dz) * 1.2, z2 = z + (a < 0 ? -dx : dx) * 1.2;
              c.zone('wind', x2, z2, r2, steer ? 0.5 : 5, gy, tx, tz);
              startCyc(true, id2, x2, gy, z2, tx, tz, 5, r2, steer);
              c.send('cyc', [id2, x2, gy, z2, tx, tz, 5, r2]);
            }
          } else {
            if (!steer) c.zone('wind', x, z, r, 5, gy, vx, vz);
            else c.zone('wind', x, z, r, 0.5, gy, vx, vz);
            startCyc(true, id, x, gy, z, vx, vz, 5, r, steer);
            c.send('cyc', [id, x, gy, z, vx, vz, 5, r]);
          }
          c.verb('tech');
          c.area(x, z, r + 1, c.info.tech.dmg, 0, gy, 4);
        }
      }
      tickMovement(dt, inp);
      tickSecondWindAndCombos(dt);
      tickSecondWind();
      tickEye(dt);
      c.charge = !c.body.grounded ? 0.6 + 0.4 * lift : hovering ? hoverFuel / HOVER_MAX : 0;
      tickAll(dt, aim);
    },

    ultimate(aim) {
      // at the crosshair, kept within 40 m of you and on solid ground
      let x = aim.ax, z = aim.az;
      const fx0 = x - aim.px, fz0 = z - aim.pz, d = Math.hypot(fx0, fz0);
      if (d > 40) { x = aim.px + (fx0 / d) * 40; z = aim.pz + (fz0 / d) * 40; }
      let y = c.groundY(x, z);
      if (y < -50) { x = aim.px + (fx0 / (d || 1)) * 8; z = aim.pz + (fz0 / (d || 1)) * 8; y = c.groundY(x, z); }
      if (y < -50) { x = aim.px; z = aim.pz; y = aim.py; }
      c.zone('wind', x, z, 6.5 * c.stats.size, 6, y, 0, 0);
      for (const o of c.foes.targets()) {
        if ((o.x - x) ** 2 + (o.z - z) ** 2 > 8 * 8 || Math.abs(o.y - y) > 8) continue;
        pullHit(o, x, z, 30, 4, 11);
      }
      eye = { x, y, z, t: 0, tick: 0.5 };
      c.verb('ult');
      startStorm(x, y, z, 4.8);
      c.send('eye', [x, y, z, 4.8]);
      c.vfx.shake = Math.max(c.vfx.shake, 0.6);
    },

    slam(x, y, z, fall) {
      // combo: slam down into your own Cyclone from high up = Pressure Drop (suck in, then blast up)
      const fromH = (fall * fall) / 52; // fall = sqrt(2 g h), g = 26 (player.ts)
      if (fromH >= PD_H && myCycAt(x, z, 1.5) && cds.ok(c, 'air.pressure_drop')) {
        pdCue = false;
        cds.start('air.pressure_drop');
        const r = 9 * c.stats.size;
        pdInFx(x, y, z, r, true);
        endCycsNear(x, z, 4); // the cyclone you dropped into collapses into the drop
        c.send('pd', [x, y, z, r, 0]);
        for (const o of c.foes.targets()) {
          if ((o.x - x) ** 2 + (o.z - z) ** 2 > (r + o.r) ** 2 || Math.abs(o.y - y) > 4) continue;
          pullHit(o, x, z, 14, 10, 0);
        }
        pdT = 0.4; pdX = x; pdY = y; pdZ = z;
        c.combo('air.pressure_drop');
        return;
      }
      const out = slamK(fall) > 0.45;
      const size = c.stats.size * slamSize(fall);
      if (out) {
        const r = 6.5 * size;
        c.area(x, z, r, 60 * slamDmg(fall) * dmgMul(), 18 * knockMul(), y, 6);
        downFx(x, y, z, r, true);
        c.send('down', [x, y, z, r, 1]);
      } else {
        const r = 6 * size;
        for (const o of c.foes.targets()) {
          if ((o.x - x) ** 2 + (o.z - z) ** 2 > (r + o.r) ** 2 || Math.abs(o.y - y) > 4) continue;
          pullHit(o, x, z, 34 * slamDmg(fall), 11, 3);
        }
        downFx(x, y, z, r, false);
        c.send('down', [x, y, z, r, 0]);
      }
    },

    remote(t, d) {
      if (pusher.remote(t, d)) return;
      if (t === 'cut') spawnCutter(false, d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7] > 0, d[8] || 1, d[9] > 0);
      else if (t === 'gale') { const p = peer(d[0]); p.gSeen = 0; p.hx = d[1]; p.hy = d[2]; p.hz = d[3]; p.dx = d[4]; p.dy = d[5]; p.dz = d[6]; }
      else if (t === 'hov') { const p = peer(d[0]); p.seen = 0; p.ctr.x = d[1]; p.ctr.y = d[2]; p.ctr.z = d[3]; }
      else if (t === 'cyc') startCyc(false, d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], false);
      else if (t === 'leap') updraftFx(d[0], d[1], d[2], false);
      else if (t === 'ride') { const tr = trails.find((q) => q.t > 0.4) ?? trails[0]; tr.t = 0.25; tr.x = d[1]; tr.y = d[2] + 0.9; tr.z = d[3]; tr.vx = d[4]; tr.vy = d[5] + 2; tr.vz = d[6]; }
      else if (t === 'jmp') jumpFx(d[0], d[1], d[2]);
      else if (t === 'down') downFx(d[0], d[1], d[2], d[3], d[4] > 0);
      else if (t === 'eye') startStorm(d[0], d[1], d[2], d[3]);
      else if (t === 'cds') cdashFx(d[0], d[1], d[2], d[3], d[4], 6);
      else if (t === 'tws') ringBurst(d[0], d[1], d[2], 0, 1, 0, 22, 12, 1.6);
      else if (t === 'pd') { if (d[4] > 0) pdOutFx(d[0], d[1], d[2], d[3]); else { pdInFx(d[0], d[1], d[2], d[3], false); endCycsNear(d[0], d[2], 4); } }
      else if (t === 'ww') addPost(d[0], d[1], d[2], false);
    },
    tickRemote(dt) { tickAll(dt, null); },
  };
}
export const _airEl = El.Air;
