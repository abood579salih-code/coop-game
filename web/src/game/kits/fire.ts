import * as THREE from 'three/webgpu';
import type { Aim, Combat, Input, MoveBody, Target } from '../combat';
import type { HitTest } from '../hitboxes';
import { El, INFO } from '../elements';
import { FireFx } from './fire-fx';
import { type Kit, type KitRes, slamDmg, slamSize } from './kit';
import { ComboCds } from './combos';
import { cue, hiss } from './sfx';
import { statusFx } from './status';

/**
 * FIRE, "The Kiln": aimed fireballs, heat and damage over time. (The old lash/stream kit is kits/classic/fire.ts, `?classic`.)
 *  LMB tap   Fireball: a fast (55 m/s) ball of flame that flies where you aim. A small hit radius, a small burst where it lands
 *            (25% damage, no crit). A hit on the head or weak spot is a critical. About 3 a second.
 *  LMB hold  Charged Fireball: hold 0.6 s (the palms flare) and let go: a big slow ball (38 m/s) with a 2.5 m blast. Costs a chunk of heat.
 *            Let go early and you throw a normal ball. Detonates burn stacks: each stack on the foe it hits adds damage.
 *  HEAT      Every ball adds heat (0-100): hotter = bigger, harder balls (up to +25% damage). A ball that HITS vents a little heat,
 *            a miss does not. Heat falls back after a pause. At 100 you overheat: 1.5 s vent (no LMB), then it falls back to 20.
 *            So mashing and missing overheats; picking your shots stays cool. Flame Jet and Firebreak dump the stored heat.
 *  RMB       Firebreak: hold and sweep the crosshair to draw up to 10 m of standing fire on the ground (6 s). A ball that flies
 *            through your own Firebreak catches fire: bigger, +40% damage.
 *  Shift     Flame Jet: hold to fly low on flame thrusters (hands and feet), steering with your aim; look up to climb.
 *            A strong kick on ignition; fuel = the movement meter in seconds; let go and you keep your momentum.
 *            Leaves a burning trail on the ground below you.
 *  C         Meteor Drop: come down like a comet; a 5 m crater of fire and a ring of flame rolls outward.
 *  Q         Wildfire: a 6 m wide breaking wave of flame rolls 30 m forward, igniting everything it crosses.
 * Evolutions: evo1 Triple Ball (three fireballs in a fan, 70% damage each); evo2 Ring of Fire (close the firebreak near its start
 * for a ring that keeps burning what stands on it); evo3 Flashpoint (the jet ends in an explosion).
 *
 * Combos (learned, see combos.ts): Kindling (two quick balls, wait for the flare, a third: a white-hot ball that scorches a line of
 * burning ground along its flight and hits hard), Flame Wheel (slide through your own Firebreak, then LMB: a spinning kick of fire),
 * Meteor Dive (climb on the jet, let go, RMB at the peak: dive onto the crosshair as a comet).
 * BURN (on-hit): every Fire hit adds a burn stack (max 5, one per 0.25 s per foe, 3 s): ~3 damage/s per stack.
 * Transformers (mods.ts): fire.slow_burn (a ball that lands plants a seed that erupts into a flame pillar),
 * fire.afterburner (Flame Jet drops ember mines that blow up on contact; the jet burns fuel faster),
 * fire.pressure_valve (an overheat blows out as a fireball at the crosshair, shorter vent),
 * fire.backdraft (a finished Firebreak inhales: enemies near the line are dragged onto it, the flames flare),
 * fire.starburst (Wildfire: six shorter waves burst out from you), fire.cinder_rain (Meteor Drop throws cinders).
 * More tags: bd (backdraft line).
 *
 * Network tags (c.send): fbl (fireball launched), fbx (fireball burst), vent, fb (firebreak point), ring, jet (on/kick/off), boom, comet, met, wf,
 * kin (kindling burst), dive (meteor dive crater), whl (flame wheel), seed, emine.
 */

/** Fireball: speed, damage, hit radius, burst radius and the share of damage the burst deals. */
const BALL_SPEED = 55, BALL_DMG = 26, BALL_R = 0.22, BALL_SPLASH = 1.1, SPLASH_K = 0.25, BALL_LIFE = 1.5;
/** Charged fireball: hold time, speed, damage, hit radius, burst radius and share, heat cost, rate multiple after it, bonus damage per burn stack. */
const CHARGE_T = 0.6, CHARGE_SPEED = 38, CHARGE_DMG = 80, CHARGE_R = 0.5, CHARGE_SPLASH = 2.5, CHARGE_K = 0.5, CHARGE_HEAT = 0.35, CHARGE_RATE = 0.55, DETONATE = 9;
/** Heat (0..1): per ball, per Kindling, vented by a hit; cooling delay and rate; overheat vent; damage bonus at full; size bonus at full. */
const HEAT_BALL = 0.12, HEAT_KIN = 0.1, HEAT_HIT = 0.05, COOL_DELAY = 0.45, COOL_RATE = 0.3, VENT = 1.5, VENT_TO = 0.2, HEAT_DMG = 0.25, HEAT_SIZE = 0.3;
const BREAK_CD = 8, BREAK_LEN = 10, BREAK_GAP = 1.25, BREAK_LIFE = 6, BREAK_REACH = 24;
/** Flame Jet: cruise speed, ignition kick, fuel to start, cost of the kick, height it holds over the ground. */
const JET_SPEED = 17, JET_KICK = 21, JET_MIN = 0.35, JET_KICK_COST = 0.25, JET_ALT = 1.7;
const WILD_LEN = 30, WILD_W = 6, WILD_SPEED = 15;
/**
 * Combos. Kindling: a quick double lash (the 2nd within KIN_FAST of the 1st), then a pause until the palms flare
 * (KIN_FLARE after the 2nd) and a 3rd lash before KIN_LATE. Clicking at any steady pace can't fit both gaps, and a
 * press before the flare spoils it. Meteor Dive: after letting go of a climbing jet, RMB at the top of the arc
 * (let go while climbing faster than DIVE_CLIMB; |vertical speed| < DIVE_APEX, DIVE_H over the ground, within DIVE_WINDOW).
 * Flame Wheel: the first LMB of a slide that has passed through your own Firebreak.
 */
const KIN_FAST = 0.6, KIN_FLARE = 0.75, KIN_LATE = 1.3, DIVE_SPEED = 38, DIVE_REACH = 26, DIVE_WINDOW = 1.6, DIVE_APEX = 3.5, DIVE_CLIMB = 4, DIVE_H = 5, WHEEL_R = 4.6;
/** BURN (Fire's on-hit identity): stacks per enemy, one per BURN_GAP per enemy, BURN_DMG per stack every BURN_TICK, BURN_T after the last hit. */
const BURN_MAX = 5, BURN_GAP = 0.25, BURN_DMG = 1.5, BURN_TICK = 0.5, BURN_T = 3;
const TAU = Math.PI * 2;

interface Ball { live: boolean; slot: number; x: number; y: number; z: number; vx: number; vy: number; vz: number; life: number; r: number; dmg: number; splash: number; sk: number; size: number; charged: boolean; kin: boolean; lit: boolean; trail: number; mark: number; ox: number; oy: number; oz: number }
/** A flame jet in flight (mine, or a teammate's drawn from their updates). */
interface Jet { x: number; y: number; z: number; vx: number; vy: number; vz: number; seen: number; zoneT: number; id: number }
interface Ring { x: number; y: number; z: number; t: number; dur: number; max: number; live: boolean; hit: Set<number>; sheet: number; floor: number }
interface Wild { x: number; y: number; z: number; dx: number; dz: number; d: number; len: number; w: number; live: boolean; hit: Set<number>; mark: number; sheet: number; h: number }
interface FireRing { pts: number[]; t: number; tick: number; cx: number; cz: number; r: number }
/** A Slow Burn seed or an Afterburner ember mine on the ground. */
interface Seed { x: number; y: number; z: number; t: number; live: boolean; mine: boolean; pulse: number }

export function fireKit(c: Combat, remote: boolean): Kit {
  const fx = new FireFx(c.scene, (x, z) => c.groundY(x, z), 0);
  const v = new THREE.Vector3();
  const rnd = Math.random;
  const glow = INFO[El.Fire].glow;

  // ------------------------------------------------------------ Fireballs
  const balls: Ball[] = Array.from({ length: 14 }, () => ({ live: false, slot: -1, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, life: 0, r: 0, dmg: 0, splash: 0, sk: 0, size: 1, charged: false, kin: false, lit: false, trail: 0, mark: 0, ox: 0, oy: 0, oz: 0 }));
  /** The shape of a ball's burst where it lands: flame, embers, a scorch on the ground and a puff of smoke. Charged = a real blast. */
  const ballBurst = (x: number, y: number, z: number, r: number, charged: boolean) => {
    const g = c.groundY(x, z), floor = g > -50 ? g : y;
    if (charged) {
      c.vfx.juice.hit(El.Fire, x, y, z, r * 0.7); // juice.ts: flash, debris, decal, linger, shake
      fx.explode(x, y + 0.2, z, r * 0.7, floor);
      c.vfx.burst(x, y + 0.1, z, r * 1.3, glow, 0.35, true);
      if (g > -50 && y - g < 2) fx.scorch.add(x, g, z, r * 0.8, 8, 1.1);
      for (let i = 0; i < 2; i++) c.vfx.smoke.add(x, y + 0.6, z, (rnd() - 0.5) * 2, 1.5 + rnd() * 2, (rnd() - 0.5) * 2, 1.4, 0.45, -1, 1.2, 2.4);
      return;
    }
    for (let i = 0; i < 7; i++) { const a = rnd() * TAU, sp = 2.5 + rnd() * 3; fx.flames.add(x, y + 0.1, z, Math.cos(a) * sp, 0.8 + rnd() * 2.2, Math.sin(a) * sp, 0.28 + rnd() * 0.2, 0.13 + rnd() * 0.08, -2, 2.6, 1.8, floor); }
    for (let i = 0; i < 9; i++) { const a = rnd() * TAU, sp = 3 + rnd() * 5; fx.embers.add(x, y + 0.1, z, Math.cos(a) * sp, 1.5 + rnd() * 4, Math.sin(a) * sp, 0.4 + rnd() * 0.4, 0.03, 8, 1); }
    c.vfx.sparksAt(x, y, z, El.Fire, 6, 6, 0.05);
    c.vfx.burst(x, y, z, r * 0.9, glow, 0.16, false);
    if (g > -50 && y - g < 1.2) fx.scorch.add(x, g, z, 0.6, 5, 0.9);
    c.vfx.smoke.add(x, y + 0.2, z, (rnd() - 0.5), 1.4, (rnd() - 0.5), 0.9, 0.22, -1, 1.5, 2.4);
  };
  const bh: HitTest = { t: 0, crit: false, x: 0, y: 0, z: 0 };
  const killBall = (b: Ball) => { b.live = false; fx.balls.free(b.slot); b.slot = -1; };
  const spawnBall = (x: number, y: number, z: number, vx: number, vy: number, vz: number, size: number, charged: boolean, kin: boolean): Ball | null => {
    const b = balls.find((q) => !q.live);
    if (!b) return null;
    const slot = fx.balls.take();
    if (slot < 0) return null;
    b.live = true; b.slot = slot; b.x = x; b.y = y; b.z = z; b.vx = vx; b.vy = vy; b.vz = vz;
    b.life = charged ? 2.2 : BALL_LIFE; b.size = size; b.charged = charged; b.kin = kin; b.lit = false; b.trail = 0; b.mark = 0;
    b.ox = x; b.oy = y; b.oz = z;
    return b;
  };
  /** Cast a ball from the hand toward the crosshair. `yaw` fans extra balls out (Triple Ball). */
  const launch = (aim: Aim, charged: boolean, kin: boolean, yaw: number, dmgMul: number) => {
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1;
    dx /= l; dy /= l; dz /= l;
    if (yaw) { const cs = Math.cos(yaw), sn = Math.sin(yaw); [dx, dz] = [dx * cs - dz * sn, dx * sn + dz * cs]; }
    const hotK = vent > 0 ? 0 : heat, grow = 1 + HEAT_SIZE * hotK + (kin ? 0.3 : 0);
    const sp = charged ? CHARGE_SPEED : BALL_SPEED, r = (charged ? CHARGE_R : BALL_R) * grow * c.stats.size;
    const size = r * 2;
    const b = spawnBall(aim.hx + dx * 0.5, aim.hy + dy * 0.5, aim.hz + dz * 0.5, dx * sp, dy * sp, dz * sp, size, charged, kin);
    if (!b) return;
    b.r = r;
    b.dmg = (charged ? CHARGE_DMG : BALL_DMG) * heatMul() * dmgMul * (kin ? 1.7 : 1);
    b.splash = (charged ? CHARGE_SPLASH : BALL_SPLASH) * grow * c.stats.size;
    b.sk = charged ? CHARGE_K : SPLASH_K;
    c.send('fbl', [b.x, b.y, b.z, b.vx, b.vy, b.vz, size, charged ? 1 : 0, kin ? 1 : 0]);
    // the throw: a lick of flame and sparks off the hand
    for (let i = 0; i < (charged ? 10 : 4); i++) fx.flames.add(aim.hx, aim.hy, aim.hz, dx * 5 + (rnd() - 0.5) * 2, dy * 5 + rnd() * 1.5, dz * 5 + (rnd() - 0.5) * 2, 0.2, 0.09, -2, 3, 1.5);
    c.vfx.sparksAt(aim.hx, aim.hy, aim.hz, El.Fire, charged ? 8 : 3, 6, 0.05);
    if (charged) { c.vfx.shake = Math.max(c.vfx.shake, 0.1); hiss(0.25, 0.08); }
  };
  /** What a ball does where it stops: the direct hit (with a crit on the head), the little burst, scorch, Slow Burn, Kindling. */
  const land = (b: Ball, x: number, y: number, z: number, o: Target | null, h: HitTest | null, ground: boolean) => {
    const sx = b.x - b.vx * 0.05, sz = b.z - b.vz * 0.05;
    if (o && h) {
      let dmg = b.dmg;
      if (b.charged) {
        // a charged ball detonates the burn on a foe: every stack adds damage and is spent
        const bu = burns.get(o.id);
        if (bu && bu.n > 0) { dmg += DETONATE * bu.n * heatMul(); burns.delete(o.id); sfx.setBurn(o.id, 0); c.send('brn', [o.id, 0, 0]); c.vfx.sparksAt(x, y, z, El.Fire, 14, 9, 0.07); }
      }
      if (b.kin) { c.combo('fire.kindling'); kindleFx(x, y, z); c.send('kin', [x, y, z]); }
      c.dealt(o.id, dmg, b.charged ? 7 : 2.2, sx, sz, h.x, h.y + 0.2, h.z, b.charged ? 1.5 : 0, c.critFrom(o, h, 1));
      c.verb('basic');
      if (vent <= 0) heat = Math.max(0, heat - HEAT_HIT * (b.charged ? 2 : 1)); // a hit vents a little heat; a miss does not
    }
    if (b.splash > 0) {
      for (const q of c.foes.targets()) {
        if (o && q.id === o.id) continue;
        if ((q.x - x) ** 2 + (q.z - z) ** 2 > (b.splash + q.r) ** 2 || Math.abs(q.y + q.h * 0.5 - y) > b.splash + q.h * 0.5 + 0.5) continue;
        c.dealt(q.id, b.dmg * b.sk, b.charged ? 4 : 1.5, x, z, q.x, q.y + q.h * 0.6, q.z);
      }
    }
    ballBurst(x, y, z, b.splash, b.charged);
    c.send('fbx', [x, y, z, b.splash, b.charged ? 1 : 0]);
    // Cluster Ball: a plain ball splits into three small bursts around where it landed
    if (!b.charged && !b.kin && c.hasMod('fire.cluster')) {
      const a0 = rnd() * TAU, cr = 0.9 * c.stats.size;
      for (let i = 0; i < 3; i++) {
        const a = a0 + i * 2.094, cx = x + Math.cos(a) * 1.8, cz = z + Math.sin(a) * 1.8;
        c.area(cx, cz, 1.1 * c.stats.size, b.dmg * 0.3, 2.5, y, 1);
        ballBurst(cx, y, cz, cr, false);
        c.send('clu', [cx, y, cz, cr]);
      }
    }
    const g = c.groundY(x, z);
    if (g > -50 && y - g < 2.5) {
      if (b.charged) c.zone('fire', x, z, 1.7 * c.stats.size, 3, g);
      // Slow Burn: where a ball lands it plants a seed of fire that erupts a moment later
      if (c.hasMod('fire.slow_burn') && !b.charged) { plantSeed(seeds, x, g, z, 0.75, true); c.send('seed', [x, g, z]); }
    }
    if (b.charged) c.vfx.shake = Math.max(c.vfx.shake, 0.3);
    killBall(b);
  };
  /** Move every ball: draw the flame head, its trail of embers and smoke, and (for my balls) hit what it flies into. */
  const tickBalls = (dt: number) => {
    for (const b of balls) {
      if (!b.live) continue;
      const ax = b.x, ay = b.y, az = b.z;
      b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt;
      b.life -= dt;
      const sp = Math.hypot(b.vx, b.vy, b.vz) || 1, ux = b.vx / sp, uy = b.vy / sp, uz = b.vz / sp;
      if (!remote) {
        // a ball that flies through my own standing Firebreak catches fire
        if (!b.lit) for (const q of myBreak) {
          if (q.t > 0 && (q.x - b.x) ** 2 + (q.z - b.z) ** 2 < 1.7 && b.y - c.groundY(q.x, q.z) < 2.6) {
            b.lit = true; b.dmg *= 1.4; b.r *= 1.2; b.size *= 1.25;
            for (let i = 0; i < 8; i++) fx.flames.add(b.x, b.y, b.z, (rnd() - 0.5) * 4, 1 + rnd() * 3, (rnd() - 0.5) * 4, 0.35, 0.18, -2, 2, 2);
            for (let i = 0; i < 8; i++) fx.embers.add(b.x, b.y, b.z, (rnd() - 0.5) * 6, 2 + rnd() * 4, (rnd() - 0.5) * 6, 0.5, 0.035, 6, 1);
            break;
          }
        }
        let best: Target | null = null, bt = 2;
        const pad = b.r * 0.85;
        for (const o of c.foes.targets()) {
          const h = c.sweepHit(o, ax, ay, az, b.x, b.y, b.z, pad, pad, pad * 0.5);
          if (h && h.t < bt) { bt = h.t; best = o; bh.t = h.t; bh.crit = h.crit; bh.x = h.x; bh.y = h.y; bh.z = h.z; }
        }
        if (best) { land(b, bh.x, bh.y, bh.z, best, bh, false); continue; }
        const gy = c.groundY(b.x, b.z);
        if ((gy > -50 && b.y < gy + 0.05) || c.coverAt(b.x, b.y, b.z)) { land(b, b.x - ux * 0.2, Math.max(b.y, gy + 0.15), b.z - uz * 0.2, null, null, true); continue; }
        if (b.life <= 0) { land(b, b.x, b.y, b.z, null, null, false); continue; }
        // Kindling: the white-hot ball scorches the ground it flies over
        if (b.kin && (b.mark -= sp * dt) <= 0 && gy > -50 && b.y - gy < 2.6) {
          b.mark = 2.2;
          c.zone('fire', b.x, b.z, 1.15 * c.stats.size, 3.5, gy);
        }
      } else if (b.life <= -0.3) { killBall(b); continue; }
      if (b.kin && b.slot >= 0 && rnd() < dt * 22) {
        const g = c.groundY(b.x, b.z);
        if (g > -50 && b.y - g < 2.6) { fx.tongues.add(b.x + (rnd() - 0.5) * 0.4, g, b.z + (rnd() - 0.5) * 0.4, 0.5, 1 + rnd() * 0.8, 2.6); fx.scorch.add(b.x, g, b.z, 0.9, 5, 1); }
      }
      // the body: a tapered flame, head forward
      fx.balls.place(b.slot, b.x, b.y, b.z, ux, uy, uz, b.size, b.charged ? 1.15 : 1);
      // the trail: licks of flame left behind, hot sparks, and dark smoke curling away
      const s = b.size, n = Math.floor(dt * 110 + rnd());
      for (let i = 0; i < n; i++) {
        const back = rnd() * s * 1.6, o = s * 0.2;
        fx.flames.add(b.x - ux * back + (rnd() - 0.5) * o, b.y - uy * back + (rnd() - 0.5) * o, b.z - uz * back + (rnd() - 0.5) * o, -ux * 2.5 + (rnd() - 0.5) * 1.2, -uy * 2.5 + 0.8 + rnd(), -uz * 2.5 + (rnd() - 0.5) * 1.2, 0.26 + rnd() * 0.2, s * (0.2 + rnd() * 0.12), -2, 2.2, 1.2);
      }
      if (rnd() < dt * 50) fx.embers.add(b.x - ux * s, b.y - uy * s, b.z - uz * s, -ux * 5 + (rnd() - 0.5) * 3, 1 + rnd() * 2, -uz * 5 + (rnd() - 0.5) * 3, 0.45 + rnd() * 0.4, 0.028, 5, 1);
      if (rnd() < dt * 16) c.vfx.smoke.add(b.x - ux * s * 2, b.y - uy * s * 2, b.z - uz * s * 2, (rnd() - 0.5) * 0.6, 0.8 + rnd(), (rnd() - 0.5) * 0.6, 0.9, s * 0.45, -0.5, 1.2, 2.2);
    }
  };
  /** A teammate's ball (draw only; it ends when their 'fbx' says it landed). */
  const remoteBall = (d: number[]) => {
    const b = spawnBall(d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7] > 0, d[8] > 0);
    if (b) b.life = 2.4;
  };
  const remoteBurst = (d: number[]) => {
    let best: Ball | null = null, bd = 25;
    for (const b of balls) if (b.live) { const q = (b.x - d[0]) ** 2 + (b.y - d[1]) ** 2 + (b.z - d[2]) ** 2; if (q < bd) { bd = q; best = b; } }
    if (best) killBall(best);
    ballBurst(d[0], d[1], d[2], d[3], d[4] > 0);
  };

  // ------------------------------------------------------------ Heat
  let heat = 0, vent = 0, idleT = 9, handT = 0;
  const heatMul = () => 1 + HEAT_DMG * heat;
  const res: KitRes = { v: 0, label: 'HEAT', state: 0, hand: 0 };
  const cds = new ComboCds();
  /** Steam and smoke bursting off the hands, with a ring of heat shimmer (around the hands, never over the view). */
  const overheatFx = (x: number, y: number, z: number) => {
    for (let i = 0; i < 16; i++) { const a = rnd() * TAU; c.vfx.foam.add(x + Math.cos(a) * 0.25, y, z + Math.sin(a) * 0.25, Math.cos(a) * 2.6, 1.8 + rnd() * 1.8, Math.sin(a) * 2.6, 1.0, 0.22 + rnd() * 0.16, -1.5, 2, 2.6); }
    for (let i = 0; i < 4; i++) c.vfx.smoke.add(x, y + 0.2, z, (rnd() - 0.5) * 1.5, 2 + rnd(), (rnd() - 0.5) * 1.5, 1.2, 0.2, -1, 1.5, 2.4);
    for (let i = 0; i < 12; i++) { const a = rnd() * TAU; fx.embers.add(x, y, z, Math.cos(a) * 5, 1 + rnd() * 4, Math.sin(a) * 5, 0.5 + rnd() * 0.3, 0.03, 6, 1); }
  };
  const overheat = (aim: Aim) => {
    vent = VENT; holdT = 0; chargeReady = false;
    overheatFx(aim.hx, aim.hy, aim.hz);
    c.send('ovh', [aim.hx, aim.hy, aim.hz]);
    hiss(VENT, 0.1);
    c.vfx.burst(aim.hx, aim.hy, aim.hz, 0.8, [2.4, 2.4, 2.4], 0.3);
    if (c.hasMod('fire.pressure_valve')) {
      // Pressure Valve: the built-up heat blows out as a fireball where you aim (within 16 m)
      vent = VENT * 0.45;
      let ex = aim.ax, ey = aim.ay, ez = aim.az;
      const ll = Math.hypot(ex - aim.hx, ey - aim.hy, ez - aim.hz), R = 16 * c.stats.size;
      if (ll > R) { const k = R / ll; ex = aim.hx + (ex - aim.hx) * k; ey = aim.hy + (ey - aim.hy) * k; ez = aim.hz + (ez - aim.hz) * k; }
      for (let i = 1; i <= 8; i++) { const k = i / 8; fx.flames.add(aim.hx + (ex - aim.hx) * k, aim.hy + (ey - aim.hy) * k, aim.hz + (ez - aim.hz) * k, 0, 1, 0, 0.3, 0.25 + k * 0.2, -2, 2, 2); }
      boom(ex, ey, ez, 4.2);
      c.send('boom', [ex, ey, ez, 4.2]);
      c.area(ex, ez, 4.2 * c.stats.size, 55, 8, ey, 4);
      const g = c.groundY(ex, ez);
      if (g > -50 && ey - g < 3) c.zone('fire', ex, ez, 2.6, 4, g);
      c.vfx.shake = Math.max(c.vfx.shake, 0.3);
    }
  };
  const addHeat = (k: number, aim: Aim) => {
    if (vent > 0) return;
    heat = Math.min(1, heat + k); idleT = 0;
    if (heat >= 1) overheat(aim);
  };
  /** The palms carry the heat: licks of flame that grow, then white-hot sparks near the top. */
  const handHeat = (dt: number, x: number, y: number, z: number) => {
    if (heat < 0.08 || vent > 0) return;
    handT -= dt;
    if (handT > 0) return;
    handT = 0.11 - heat * 0.08;
    fx.flames.add(x + (rnd() - 0.5) * 0.12, y, z + (rnd() - 0.5) * 0.12, (rnd() - 0.5) * 0.4, 0.8 + heat * 1.6, (rnd() - 0.5) * 0.4, 0.28 + heat * 0.2, 0.04 + heat * 0.06, -2, 2, 1.4);
    if (heat > 0.65) fx.embers.add(x, y + 0.05, z, (rnd() - 0.5) * 2, 1 + rnd() * 2, (rnd() - 0.5) * 2, 0.35, 0.02 + heat * 0.015, 2, 1);
  };

  // ------------------------------------------------------------ Venting and charging
  let holdT = 0, chargeReady = false, pend = 0, pendT = 0, chargeFxT = 0;
  const ventFx = (x: number, y: number, z: number) => {
    // white steam rolling off the hands while they vent
    for (let i = 0; i < 4; i++) { const a = rnd() * TAU; c.vfx.foam.add(x + Math.cos(a) * 0.3, y + rnd() * 0.2, z + Math.sin(a) * 0.3, Math.cos(a) * 1.4, 1.6 + rnd() * 1.4, Math.sin(a) * 1.4, 0.8 + rnd() * 0.3, 0.2 + rnd() * 0.14, -1.2, 1.8, 2.4); }
    for (let i = 0; i < 4; i++) c.vfx.smoke.add(x + (rnd() - 0.5) * 0.3, y, z + (rnd() - 0.5) * 0.3, (rnd() - 0.5) * 1.2, 1.5 + rnd() * 1.5, (rnd() - 0.5) * 1.2, 1.1, 0.18, -1, 1.5, 2.4);
    for (let i = 0; i < 3; i++) fx.embers.add(x, y, z, (rnd() - 0.5) * 3, 2 + rnd() * 2, (rnd() - 0.5) * 3, 0.5, 0.03, 5, 1);
  };
  let ventSendT = 0;

  // ------------------------------------------------------------ Firebreak
  let drawing = false, drawT = 0, drawLen = 0, lastX = 0, lastZ = 0, firstX = 0, firstZ = 0;
  const breakPts: number[] = [];
  /** Points of my standing Firebreaks (seconds left), for Flame Wheel. */
  const myBreak: { x: number; z: number; t: number }[] = [];
  const fireRings: FireRing[] = [];
  /** Heat dumped into the firebreak being drawn (0..1), and who its flare already hit. */
  let breakHeat = 0;
  const breakHit = new Set<number>();
  const breakPoint = (x: number, y: number, z: number, life: number, hot = 0) => {
    // flames stand up in sequence along the line; charred ground under them (taller and more of them when hot)
    for (let i = 0; i < 3 + Math.round(hot * 2); i++) fx.tongues.add(x + (rnd() - 0.5) * 0.7, y, z + (rnd() - 0.5) * 0.7, 0.55 + rnd() * 0.35 + hot * 0.2, (1.3 + rnd() * 1.1) * (1 + hot * 0.6), life - rnd() * 0.5, i * 0.05);
    if (hot > 0.3) for (let i = 0; i < 4; i++) fx.embers.add(x, y + 0.3, z, (rnd() - 0.5) * 3, 3 + rnd() * 4, (rnd() - 0.5) * 3, 0.7, 0.035, 5, 1);
    fx.scorch.add(x, y, z, 1.25, life + 4, 0.7);
    for (let i = 0; i < 5; i++) fx.flames.add(x, y + 0.2, z, (rnd() - 0.5) * 2, 2 + rnd() * 2, (rnd() - 0.5) * 2, 0.45, 0.2, -3, 2, 2.2, y);
  };
  const placeBreak = (x: number, z: number) => {
    const y = c.groundY(x, z);
    if (y < -50) return;
    breakPts.push(x, z);
    const life = BREAK_LIFE * (1 + 0.6 * breakHeat), r = 1.05 * c.stats.size * (1 + 0.3 * breakHeat);
    const mp = myBreak.find((q) => q.t <= 0) ?? (myBreak.length < 40 ? (myBreak[myBreak.length] = { x: 0, z: 0, t: 0 }) : myBreak[0]);
    mp.x = x; mp.z = z; mp.t = life;
    breakPoint(x, y, z, life, breakHeat);
    c.zone('fire', x, z, r, life, y);
    c.send('fb', [x, y, z, life, breakHeat]);
    // the line flares as it stands up: every enemy it touches is scorched once (much harder with stored heat)
    for (const o of c.foes.targets()) {
      if (breakHit.has(o.id) || (o.x - x) ** 2 + (o.z - z) ** 2 > (r + 0.4 + o.r) ** 2 || Math.abs(o.y - y) > 3) continue;
      breakHit.add(o.id);
      c.dealt(o.id, 6 + 30 * breakHeat, 1, x, z, o.x, o.y + o.h * 0.5, o.z);
    }
  };
  const ringFlare = (cx: number, cy: number, cz: number, r: number) => {
    c.vfx.juice.hit(El.Fire, cx, cy, cz, r * 0.6); // juice.ts: flash, debris, decal, linger, shake
    fx.tongues.flare(cx, cz, r + 1.5, 1.7);
    c.vfx.burst(cx, cy + 0.5, cz, r + 1, glow, 0.5, true);
    for (let i = 0; i < 24; i++) { const a = (i / 24) * Math.PI * 2; fx.flames.add(cx + Math.cos(a) * r, cy + 0.3, cz + Math.sin(a) * r, 0, 4 + rnd() * 2, 0, 0.7, 0.35, -2, 1.5, 2.5, cy); }
  };
  const endBreak = () => {
    drawing = false;
    const n = breakPts.length / 2;
    if (c.stats.evo2 && n >= 5 && drawLen >= 5 && Math.hypot(lastX - firstX, lastZ - firstZ) < 3.2) {
      // Ring of Fire: close the loop and keep burning what stands on it
      const gap = Math.hypot(firstX - lastX, firstZ - lastZ);
      const steps = Math.floor(gap / BREAK_GAP);
      for (let i = 1; i <= steps; i++) placeBreak(lastX + (firstX - lastX) * (i / (steps + 1)), lastZ + (firstZ - lastZ) * (i / (steps + 1)));
      breakPts.push(firstX, firstZ);
      let cx = 0, cz = 0; const m = breakPts.length / 2;
      for (let i = 0; i < m; i++) { cx += breakPts[i * 2]; cz += breakPts[i * 2 + 1]; }
      cx /= m; cz /= m;
      let r = 0; for (let i = 0; i < m; i++) r += Math.hypot(breakPts[i * 2] - cx, breakPts[i * 2 + 1] - cz); r /= m;
      const cy = c.groundY(cx, cz);
      fireRings.push({ pts: breakPts.slice(), t: BREAK_LIFE, tick: 0, cx, cz, r });
      ringFlare(cx, cy, cz, r);
      c.send('ring', [cx, cy, cz, r]);
      c.area(cx, cz, r + 1, 30, 0, cy);
      c.vfx.shake = Math.max(c.vfx.shake, 0.15);
    }
    if (c.hasMod('fire.backdraft') && breakPts.length >= 4 && backdrafts.length < 3) backdrafts.push({ t: 1, pts: breakPts.slice() });
    breakPts.length = 0;
  };
  /** Backdraft: the line flares and drags enemies near it onto it. */
  const backdrafts: { t: number; pts: number[] }[] = [];
  const backdraftFx = (pts: number[]) => {
    for (let k = 0; k + 1 < pts.length; k += 2) {
      const x = pts[k], z = pts[k + 1], y = c.groundY(x, z);
      if (y < -50) continue;
      for (let i = 0; i < 2; i++) fx.tongues.add(x + (rnd() - 0.5) * 0.6, y, z + (rnd() - 0.5) * 0.6, 0.7 + rnd() * 0.3, 2.2 + rnd() * 1.2, 0.9, i * 0.04);
      // flame sucked in from both sides
      for (let i = 0; i < 3; i++) { const a = rnd() * TAU, d = 3 + rnd(); fx.flames.add(x + Math.cos(a) * d, y + 0.4, z + Math.sin(a) * d, -Math.cos(a) * d * 2.2, 1.5, -Math.sin(a) * d * 2.2, 0.45, 0.22, -2, 1, 2, y); }
    }
  };
  const tickBackdrafts = (dt: number) => {
    for (let i = backdrafts.length - 1; i >= 0; i--) {
      const bd = backdrafts[i];
      if ((bd.t -= dt) > 0) continue;
      backdrafts.splice(i, 1);
      backdraftFx(bd.pts);
      c.send('bd', bd.pts);
      for (const o of c.foes.targets()) {
        // nearest point on the line
        let best = 1e9, bx = 0, bz = 0;
        for (let k = 0; k + 3 < bd.pts.length; k += 2) {
          const ax = bd.pts[k], az = bd.pts[k + 1], vx = bd.pts[k + 2] - ax, vz = bd.pts[k + 3] - az, l2 = vx * vx + vz * vz || 1;
          const u = Math.max(0, Math.min(1, ((o.x - ax) * vx + (o.z - az) * vz) / l2)), px = ax + vx * u, pz = az + vz * u, d2 = (o.x - px) ** 2 + (o.z - pz) ** 2;
          if (d2 < best) { best = d2; bx = px; bz = pz; }
        }
        if (best > 16) continue;
        // pull: knock away from a point on the far side of the foe
        c.dealt(o.id, 26, best > 1 ? 8 : 0, o.x + (o.x - bx), o.z + (o.z - bz), o.x, o.y + o.h, o.z);
      }
      c.vfx.shake = Math.max(c.vfx.shake, 0.15);
    }
  };
  const tickFireRings = (dt: number) => {
    for (let i = fireRings.length - 1; i >= 0; i--) {
      const fr = fireRings[i];
      fr.t -= dt; fr.tick -= dt;
      if (fr.tick <= 0) {
        fr.tick = 0.5;
        const seen = new Set<number>();
        for (let k = 0; k + 3 < fr.pts.length; k += 2) for (const o of c.inLine(fr.pts[k], fr.pts[k + 1], fr.pts[k + 2], fr.pts[k + 3], 2)) {
          if (seen.has(o.id)) continue;
          seen.add(o.id);
          c.dealt(o.id, 8, 0, fr.cx, fr.cz, o.x, o.y + o.h, o.z);
        }
      }
      if (fr.t <= 0) fireRings.splice(i, 1);
    }
  };

  // ------------------------------------------------------------ Flame Jet
  // Thrusters: flame jets pour from both feet (and lick off the hands), pointing against your travel and down.
  const jets: Jet[] = Array.from({ length: 4 }, () => ({ x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, seen: 9, zoneT: 0, id: -1 }));
  const jetFor = (id: number): Jet => jets.find((q) => q.id === id && q.seen < 0.5) ?? jets.find((q) => q.seen >= 0.5) ?? jets[0];
  const exhaust = (j: Jet, dt: number, local: boolean) => {
    const sp = Math.hypot(j.vx, j.vz) || 1, ux = j.vx / sp, uz = j.vz / sp, rx = -uz, rz = ux;
    const g = c.groundY(j.x, j.z);
    const n = Math.round(dt * 70 + rnd());
    for (let i = 0; i < n; i++) {
      // feet: two cones blasting back and down
      const side = i % 2 ? 1 : -1;
      const fx0 = j.x + rx * side * 0.18 - ux * 0.15, fz0 = j.z + rz * side * 0.18 - uz * 0.15, fy = j.y + 0.15;
      fx.flames.add(fx0, fy, fz0, j.vx * 0.55 - ux * 9 + (rnd() - 0.5) * 2, -7 - rnd() * 4, j.vz * 0.55 - uz * 9 + (rnd() - 0.5) * 2, 0.16 + rnd() * 0.1, 0.11 + rnd() * 0.07, 0, 3, 1.6, g);
      if (rnd() < 0.35) fx.embers.add(fx0, fy, fz0, -ux * 8 + (rnd() - 0.5) * 4, -4 - rnd() * 3, -uz * 8 + (rnd() - 0.5) * 4, 0.35 + rnd() * 0.25, 0.025 + rnd() * 0.02, 4, 1.2);
    }
    // hands: thin streams licking back past you (for others to see; nearFade hides them in your own view)
    if (!local && rnd() < dt * 40) for (const side of [-1, 1]) fx.flames.add(j.x + rx * side * 0.45 + ux * 0.3, j.y + 1.15, j.z + rz * side * 0.45 + uz * 0.3, j.vx * 0.5 - ux * 6, -1.5, j.vz * 0.5 - uz * 6, 0.18, 0.08, 0, 3, 1.2);
    // heat haze / smoke curling off the trail
    if (rnd() < dt * 14) fx.flames.add(j.x - ux * 0.6, j.y, j.z - uz * 0.6, (rnd() - 0.5), 1 + rnd(), (rnd() - 0.5), 0.6 + rnd() * 0.3, 0.22, -2, 1.5, 2.4, g);
    // burning trail on the ground under you
    j.zoneT -= dt;
    if (j.zoneT <= 0 && g > -50 && j.y - g < 3.2) {
      j.zoneT = 0.07;
      fx.tongues.add(j.x, g, j.z, 0.5, 0.7 + rnd() * 0.6, 1.6 + rnd() * 0.6, 0.03);
      fx.scorch.add(j.x, g, j.z, 0.85, 4, 0.6);
      if (local && rnd() < 0.3) c.zone('fire', j.x, j.z, 1.2 * c.stats.size, 2.2, g);
      // the blast scours the ground: a ring of fire and dust kicked out where the jets hit
      if (j.y - g < 1.9) for (let i = 0; i < 2; i++) { const a = rnd() * Math.PI * 2; fx.flames.add(j.x, g + 0.15, j.z, Math.cos(a) * 4, 0.6, Math.sin(a) * 4, 0.3, 0.14, -1, 3, 1.8, g); }
    }
  };
  const ignite = (x: number, y: number, z: number, dx: number, dz: number) => {
    c.vfx.juice.hit(El.Fire, x, y, z, 1.6); // juice.ts: flash, debris, decal, linger, shake
    // ignition: a flash ring on the ground, a rolling bloom of flame behind you and a spray of embers
    const g = c.groundY(x, z), gy = g > -50 && y - g < 2.5 ? g : y;
    c.vfx.burst(x, gy + 0.1, z, 2.6, glow, 0.28, true);
    for (let i = 0; i < 16; i++) { const a = rnd() * Math.PI * 2, sp = 3 + rnd() * 4; fx.flames.add(x - dx * 0.5, y + 0.3, z - dz * 0.5, Math.cos(a) * sp - dx * 6, rnd() * 3, Math.sin(a) * sp - dz * 6, 0.35 + rnd() * 0.25, 0.22 + rnd() * 0.12, -2, 3, 2.2, gy); }
    for (let i = 0; i < 18; i++) { const a = rnd() * Math.PI * 2; fx.embers.add(x, y + 0.4, z, Math.cos(a) * 7 - dx * 5, 2 + rnd() * 5, Math.sin(a) * 7 - dz * 5, 0.5 + rnd() * 0.4, 0.03 + rnd() * 0.02, 7, 1); }
  };
  const flameout = (x: number, y: number, z: number) => {
    for (let i = 0; i < 8; i++) fx.flames.add(x, y + 0.3, z, (rnd() - 0.5) * 2, 0.8 + rnd(), (rnd() - 0.5) * 2, 0.7 + rnd() * 0.4, 0.2 + rnd() * 0.1, -1.5, 1.6, 2.4);
  };
  const tickJets = (dt: number) => {
    for (const j of jets) {
      if (j.seen >= 0.5) continue;
      j.seen += dt;
      if (j.id !== 0) { j.x += j.vx * dt; j.y += j.vy * dt; j.z += j.vz * dt; }
      if (j.seen < 0.15) exhaust(j, dt, j.id === 0);
    }
  };
  const boom = (x: number, y: number, z: number, r: number) => {
    c.vfx.juice.hit(El.Fire, x, y, z, r); // juice.ts: flash, debris, decal, linger, shake
    const g = c.groundY(x, z);
    // rolling flame and smoke with a shockwave ring; no flat glowing ball
    fx.explode(x, y + 0.6, z, r * 0.8, g);
    c.vfx.burst(x, g + 0.1, z, r * 1.2, glow.map((v) => v * 0.5) as [number, number, number], 0.4, true);
    fx.scorch.add(x, g, z, r * 0.9, 7, 1);
    for (let i = 0; i < 4; i++) c.vfx.smoke.add(x, y + 1, z, (rnd() - 0.5) * 3, 2 + rnd() * 2, (rnd() - 0.5) * 3, 1.6, 0.6, -1, 1.2, 2.5);
  };

  // ------------------------------------------------------------ Meteor Drop
  let cometSendT = 0;
  const cometTrail = (x: number, y: number, z: number) => {
    for (let i = 0; i < 4; i++) fx.flames.add(x + (rnd() - 0.5) * 0.6, y + 0.4 + rnd() * 0.8, z + (rnd() - 0.5) * 0.6, (rnd() - 0.5) * 2, 4 + rnd() * 4, (rnd() - 0.5) * 2, 0.4 + rnd() * 0.25, 0.25 + rnd() * 0.15, -3, 2.5, 3);
    if (rnd() < 0.6) c.vfx.smoke.add(x, y + 1.5, z, (rnd() - 0.5), 2, (rnd() - 0.5), 1.4, 0.35, -0.5, 1, 2.5);
    fx.embers.add(x, y + 0.5, z, (rnd() - 0.5) * 5, 5 + rnd() * 4, (rnd() - 0.5) * 5, 0.6, 0.04, 6, 1);
  };
  const rings: Ring[] = [];
  /** Is direction (ca, sa) from my position toward the over-the-shoulder camera behind me? */
  const behindMe = (ca: number, sa: number) => { const look = c.body.look(v), hl = Math.hypot(look.x, look.z) || 1; return (ca * look.x + sa * look.z) / hl < -0.2; };
  const meteorFx = (x: number, y: number, z: number, r: number, live: boolean) => {
    c.vfx.juice.hit(El.Fire, x, y, z, r); // juice.ts: flash, debris, decal, linger, shake
    // Your own meteor lands on you: a full fireball would fill the screen, so you see the ring and crater instead.
    if (!live) { fx.explode(x, y + 0.3, z, r * 0.8, y); c.vfx.burst(x, y + 0.5, z, r * 1.3, glow, 0.45); }
    c.vfx.burst(x, y + 0.1, z, r * 2, glow, 0.6, true);
    c.vfx.impact(El.Earth, x, y, z, r * (live ? 0.35 : 0.6), 1);
    fx.scorch.add(x, y, z, r * 1.15, 11, 1.6);
    // a crater of standing flames (on your own screen, none on the camera's side: they would wall off the view)
    for (let i = 0; i < 16; i++) {
      const a = rnd() * Math.PI * 2, d = Math.sqrt(rnd()) * r * 0.9, ca = Math.cos(a), sa = Math.sin(a);
      if (live && d > 1.2 && behindMe(ca, sa)) continue;
      const px = x + ca * d, pz = z + sa * d;
      fx.tongues.add(px, c.groundY(px, pz), pz, 0.5 + rnd() * 0.4, 0.9 + rnd() * 1.4, 4 + rnd() * 1.5, d * 0.03);
    }
    const si = fx.rings.findIndex((s) => !s.busy);
    if (si >= 0) fx.rings[si].busy = true;
    rings.push({ x, y, z, t: 0, dur: 0.75, max: r * 2, live, hit: new Set(), sheet: si, floor: y });
  };
  const tickRings = (dt: number) => {
    for (let i = rings.length - 1; i >= 0; i--) {
      const q = rings[i];
      const prevR = 1 + (q.max - 1) * ease(q.t / q.dur);
      q.t += dt;
      const k = Math.min(1, q.t / q.dur), rr = 1 + (q.max - 1) * ease(k);
      const sh = q.sheet >= 0 ? fx.rings[q.sheet] : null;
      if (sh) {
        sh.mesh.visible = true;
        sh.mesh.position.set(q.x, q.y - 0.1, q.z);
        sh.mesh.scale.set(rr, 0.4 + 1.9 * (1 - k), rr);
        sh.mesh.rotation.y += dt * 0.8;
        sh.fade.value = Math.min(1, (1 - k) * 2.2);
      }
      for (let j = 0; j < 6; j++) {
        const a = rnd() * Math.PI * 2, px = q.x + Math.cos(a) * rr, pz = q.z + Math.sin(a) * rr;
        fx.flames.add(px, q.y + 0.3, pz, Math.cos(a) * 3, 1.5 + rnd() * 2, Math.sin(a) * 3, 0.45 + rnd() * 0.2, 0.25 + rnd() * 0.15, -3, 2, 2.4, q.floor);
      }
      if (rnd() < 0.5) { const a = rnd() * Math.PI * 2; fx.tongues.add(q.x + Math.cos(a) * rr, q.y, q.z + Math.sin(a) * rr, 0.5, 0.9 + rnd() * 0.6, 0.8); }
      if (q.live) for (const o of c.foes.targets()) {
        if (q.hit.has(o.id) || Math.abs(o.y - q.y) > 3) continue;
        const d = Math.hypot(o.x - q.x, o.z - q.z);
        if (d + o.r > prevR - 0.8 && d - o.r < rr + 0.5) { q.hit.add(o.id); c.dealt(o.id, 20, 7, q.x, q.z, o.x, o.y + o.h, o.z, 2); }
      }
      if (k >= 1) { if (sh) { sh.busy = false; sh.mesh.visible = false; } rings.splice(i, 1); }
    }
  };

  // ------------------------------------------------------------ Wildfire
  const wilds: Wild[] = [];
  const startWild = (x: number, y: number, z: number, dx: number, dz: number, len: number, w: number, live: boolean) => {
    c.vfx.juice.hit(El.Fire, x, y, z, 2.6); // juice.ts: flash, debris, decal, linger, shake
    const si = fx.crests.findIndex((s) => !s.busy);
    if (si >= 0) fx.crests[si].busy = true;
    wilds.push({ x, y, z, dx, dz, d: 0, len, w, live, hit: new Set(), mark: 2, sheet: si, h: 0 });
    c.vfx.burst(x, y + 1, z, 4, glow, 0.4, true);
    fx.explode(x + dx * 1.5, y + 0.5, z + dz * 1.5, 2.5, y);
  };
  const tickWilds = (dt: number) => {
    for (let i = wilds.length - 1; i >= 0; i--) {
      const w = wilds[i];
      const prev = w.d;
      w.d = Math.min(w.len, w.d + dt * WILD_SPEED);
      const k = w.d / w.len;
      const px = w.x + w.dx * w.d, pz = w.z + w.dz * w.d;
      const g = c.groundY(px, pz);
      const gy = g > -50 ? g : w.y;
      w.y += (gy - w.y) * Math.min(1, dt * 10);
      const H = 3.4 * Math.min(1, w.d / 4) * (k > 0.85 ? Math.max(0.15, (1 - k) / 0.15) : 1);
      w.h = H;
      const sh = w.sheet >= 0 ? fx.crests[w.sheet] : null;
      if (sh) {
        sh.mesh.visible = true;
        sh.mesh.position.set(px, w.y - 0.15, pz);
        sh.mesh.rotation.set(0, Math.atan2(w.dx, w.dz), 0);
        sh.mesh.scale.set(w.w * 1.1, Math.max(0.05, H), Math.max(0.05, H * 0.85));
        sh.fade.value = Math.min(1, w.d / 1.5) * (k > 0.9 ? (1 - k) / 0.1 : 1);
      }
      const nx = -w.dz, nz = w.dx;
      // the front: tongues licking at the base, flames rolling over the crest, ash snowing down behind
      for (let j = 0; j < 4; j++) {
        const side = (rnd() - 0.5) * w.w;
        const bx = px + nx * side + w.dx * 0.5, bz = pz + nz * side + w.dz * 0.5;
        fx.flames.add(bx, w.y + H * (0.6 + rnd() * 0.4), bz, w.dx * (WILD_SPEED * 0.9) + (rnd() - 0.5) * 2, 1 + rnd() * 2.5, w.dz * (WILD_SPEED * 0.9) + (rnd() - 0.5) * 2, 0.4 + rnd() * 0.3, 0.3 + rnd() * 0.25, -2, 2.6, 2.4, w.y);
      }
      if (rnd() < 0.8) { const side = (rnd() - 0.5) * w.w; fx.tongues.add(px + nx * side - w.dx * 0.5, w.y, pz + nz * side - w.dz * 0.5, 0.6 + rnd() * 0.4, 1.2 + rnd() * 1.4, 1.4 + rnd() * 0.6); }
      for (let j = 0; j < 3; j++) {
        const side = (rnd() - 0.5) * w.w * 1.3, back = 1 + rnd() * 6;
        fx.ash.add(px + nx * side - w.dx * back, w.y + 3 + rnd() * 3, pz + nz * side - w.dz * back, (rnd() - 0.5) * 0.8, -0.5, (rnd() - 0.5) * 0.8, 2.5 + rnd() * 1.5, 0.05 + rnd() * 0.05, 0.6, 1.2);
      }
      if (rnd() < 0.5) fx.embers.add(px + nx * (rnd() - 0.5) * w.w, w.y + H, pz + nz * (rnd() - 0.5) * w.w, w.dx * 8, 3 + rnd() * 4, w.dz * 8, 0.8, 0.045, 3, 1);
      if (rnd() < 0.35) c.vfx.smoke.add(px - w.dx, w.y + H + 0.5, pz - w.dz, -w.dx, 2, -w.dz, 1.8, 0.7, -0.4, 1, 2.2);
      while (w.mark <= w.d) {
        const mx = w.x + w.dx * w.mark, mz = w.z + w.dz * w.mark, my = c.groundY(mx, mz);
        if (my > -50) {
          fx.scorch.add(mx, my, mz, w.w * 0.55, 10, 1.1);
          if (w.live) c.zone('fire', mx, mz, 2.6 * c.stats.size, 6, my);
        }
        w.mark += 3;
      }
      if (w.live) {
        const ax = w.x + w.dx * Math.max(0, prev - 1.5), az = w.z + w.dz * Math.max(0, prev - 1.5);
        for (const o of c.inLine(ax, az, px + w.dx, pz + w.dz, w.w)) {
          if (w.hit.has(o.id) || Math.abs(o.y - w.y) > 4) continue;
          w.hit.add(o.id);
          c.dealt(o.id, c.info.ult.dmg * 0.7, 10, o.x - w.dx * 3, o.z - w.dz * 3, o.x, o.y + o.h, o.z, 4);
          fx.explode(o.x, o.y + o.h * 0.5, o.z, 1, w.y);
        }
      }
      if (w.d >= w.len) { if (sh) { sh.busy = false; sh.mesh.visible = false; } wilds.splice(i, 1); }
    }
  };

  // ------------------------------------------------------------ Combos
  let clock = 0, jetOff = -9, wheelLock = false;
  // Kindling chain: lashes in the current chain (0-2), when the last one cracked, a press came too early, the flare shown
  let kinN = 0, kinT = -9, kinEarly = false, kinCue = false;
  // Flame Wheel: this slide went through my Firebreak; LMB presses during this slide
  let wasSliding = false, slideFire = false, slidePresses = 0, lastPress = -9;
  // Meteor Dive: RMB pressed since letting go of the jet (only the first can dive), the apex cue shown
  let diveSpoilt = false, diveCue = false, cueGlow = 0, wasJetting = false, relVy = 0;
  const handCue = (aim: Aim, big: boolean) => {
    // the palms flare white-hot: a puff of bright flame and a crackle of sparks at the hand (never over the view)
    for (let i = 0; i < (big ? 10 : 6); i++) fx.flames.add(aim.hx, aim.hy, aim.hz, (rnd() - 0.5) * 1.5, 1.5 + rnd() * 2, (rnd() - 0.5) * 1.5, 0.3, 0.1 + rnd() * 0.05, -2, 3, 2);
    c.vfx.sparksAt(aim.hx, aim.hy, aim.hz, El.Fire, 8, 5, 0.05);
    cue(660);
    cueGlow = 0.35;
  };
  /** A tap lash cracked: move the Kindling chain on. Returns true if this lash is the Kindling. */
  const kinStep = (): boolean => {
    const gap = clock - kinT, early = kinEarly;
    kinEarly = false; kinT = clock; kinCue = false;
    if (kinN === 1 && gap <= KIN_FAST) { kinN = 2; return false; }
    if (kinN === 2 && !early && gap >= KIN_FLARE && gap <= KIN_LATE && cds.ok(c, 'fire.kindling')) { kinN = 0; return true; }
    kinN = 1;
    return false;
  };
  let diveT = -1, ddx = 0, ddy = -1, ddz = 0, diveSend = 0;
  const pl = c.body as MoveBody & { sliding?: number };
  /** A burning ring sheet rolling out from (x, z) (the meteor's ring look). `live` = it also burns what it crosses. */
  const ringSheet = (x: number, y: number, z: number, max: number, dur: number, live: boolean) => {
    const si = fx.rings.findIndex((s) => !s.busy);
    if (si >= 0) fx.rings[si].busy = true;
    rings.push({ x, y, z, t: 0, dur, max, live, hit: new Set(), sheet: si, floor: y });
  };

  /** Kindling lands: the white-hot ball bursts and the ground along its flight is already ablaze (the ball draws that as it flies). */
  const kindleFx = (ex: number, ey: number, ez: number) => {
    c.vfx.juice.hit(El.Fire, ex, ey, ez, 1.8); // juice.ts: flash, debris, decal, linger, shake
    c.vfx.burst(ex, ey, ez, 1.8, [5, 2.4, 0.9], 0.3, true);
    for (let i = 0; i < 10; i++) fx.embers.add(ex, ey + 0.2, ez, (rnd() - 0.5) * 6, 3 + rnd() * 5, (rnd() - 0.5) * 6, 0.6 + rnd() * 0.3, 0.035, 6, 1);
  };
  /** Kindling: the third ball of the chain is white-hot: bigger, 70% harder, and it sets the ground ablaze along its path. */
  const kindling = (aim: Aim) => {
    launch(aim, false, true, 0, 1);
    cds.start('fire.kindling');
    handCue(aim, true);
    c.vfx.shake = Math.max(c.vfx.shake, 0.1);
  };

  /** Meteor Dive: fold the jet into a dive at the crosshair. */
  const startDive = (aim: Aim) => {
    const b = c.body;
    let tx = aim.ax, tz = aim.az;
    const hx = tx - b.pos.x, hz = tz - b.pos.z, hd = Math.hypot(hx, hz) || 1;
    let ty = c.groundY(tx, tz);
    if (ty < -50 || hd > DIVE_REACH) { const k = Math.min(hd, ty < -50 ? 12 : DIVE_REACH) / hd; tx = b.pos.x + hx * k; tz = b.pos.z + hz * k; ty = c.groundY(tx, tz); }
    if (ty < -50) ty = b.pos.y - 8;
    let dx = tx - b.pos.x, dy = Math.min(-2.5, ty - b.pos.y), dz = tz - b.pos.z;
    const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    ddx = dx; ddy = dy; ddz = dz; diveT = 0; diveSend = 0;
    cds.start('fire.meteor_dive');
    if (jetting) { jetting = false; c.send('jet', [0, b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y, b.vel.z]); }
    // the jets fold back and fire all at once: a bloom of flame behind you
    ignite(b.pos.x, b.pos.y, b.pos.z, -dx, -dz);
    c.io.cast('ult');
    c.vfx.shake = Math.max(c.vfx.shake, 0.25);
  };
  /** The crater: a ring of fire rolls out, tall flames stand around the rim, smoke rises. */
  const diveFx = (x: number, y: number, z: number, r: number, local: boolean) => {
    // the rim: a crown of tall flames well out from the centre; on your own screen the ones between you and the
    // camera are left out (they would be a wall of fire across the view), so you see the crown ahead of you
    for (let i = 0; i < 22; i++) {
      const a = (i / 22) * TAU + rnd() * 0.2, ca = Math.cos(a), sa = Math.sin(a);
      if (local && behindMe(ca, sa)) continue;
      const d = r * (1.05 + rnd() * 0.2), px = x + ca * d, pz = z + sa * d, g = c.groundY(px, pz);
      if (g > -50) fx.tongues.add(px, g, pz, 0.55 + rnd() * 0.3, 1.6 + rnd() * 1.2, 3.5 + rnd(), 0.05 + rnd() * 0.08);
    }
    for (let i = 0; i < 18; i++) { const a = rnd() * TAU, sp = 7 + rnd() * 5; fx.flames.add(x + Math.cos(a) * 1.5, y + 0.3, z + Math.sin(a) * 1.5, Math.cos(a) * sp, 0.6 + rnd() * 1.2, Math.sin(a) * sp, 0.35 + rnd() * 0.2, 0.22 + rnd() * 0.12, -2, 2.4, 2, y); }
    for (let i = 0; i < 24; i++) { const a = rnd() * TAU; fx.embers.add(x, y + 0.6, z, Math.cos(a) * 9, 6 + rnd() * 8, Math.sin(a) * 9, 0.9 + rnd() * 0.5, 0.04 + rnd() * 0.03, 8, 1); }
    for (let i = 0; i < 3; i++) { const a = rnd() * TAU; c.vfx.smoke.add(x + Math.cos(a) * r * 1.1, y + 1.5, z + Math.sin(a) * r * 1.1, 0, 2.5 + rnd() * 2, 0, 2, 0.7, -0.6, 1, 2.4); }
  };
  const tickDive = (dt: number) => {
    if (diveT < 0) return;
    const b = c.body;
    diveT += dt;
    b.vel.set(ddx * DIVE_SPEED, ddy * DIVE_SPEED, ddz * DIVE_SPEED);
    cometTrail(b.pos.x, b.pos.y, b.pos.z);
    if (rnd() < 0.7) fx.flames.add(b.pos.x, b.pos.y + 1, b.pos.z, -ddx * 10 + (rnd() - 0.5) * 3, -ddy * 10, -ddz * 10 + (rnd() - 0.5) * 3, 0.35, 0.45 + rnd() * 0.2, 0, 2, 1.6);
    if ((diveSend -= dt) <= 0) { diveSend = 0.05; c.send('comet', [b.pos.x, b.pos.y, b.pos.z]); }
    if ((b.grounded && diveT > 0.06) || diveT > 1.3) {
      diveT = -1;
      const r = 6 * c.stats.size, x = b.pos.x, z = b.pos.z, g = c.groundY(x, z), y = g > -50 ? g : b.pos.y;
      b.vel.set(0, 0, 0);
      meteorFx(x, y, z, r * 0.8, true);
      diveFx(x, y, z, r, true);
      c.send('met', [x, y, z, r]);
      c.send('dive', [x, y, z, r]);
      c.area(x, z, r * 0.9, 60, 12, y, 9);
      c.zone('fire', x, z, r * 0.7, 6, y);
      c.vfx.shake = Math.max(c.vfx.shake, 0.65);
      c.combo('fire.meteor_dive');
    }
  };

  /** Flame Wheel: a low spinning kick that throws a disc of fire all around you. */
  const wheelFx = (x: number, y: number, z: number, r: number, local: boolean) => {
    c.vfx.juice.hit(El.Fire, x, y, z, r * 0.7); // juice.ts: flash, debris, decal, linger, shake
    for (let i = 0; i < 36; i++) {
      const a = (i / 36) * TAU, ca = Math.cos(a), sa = Math.sin(a), d = r * (0.35 + rnd() * 0.25);
      if (local && behindMe(ca, sa)) continue;
      fx.flames.add(x + ca * d, y + 0.3 + rnd() * 0.3, z + sa * d, -sa * 9 + ca * 5, rnd() * 0.6, ca * 9 + sa * 5, 0.18 + rnd() * 0.08, 0.1 + rnd() * 0.05, -1, 3, 1.1, y);
    }
    for (let i = 0; i < 16; i++) {
      const a = (i / 16) * TAU, px = x + Math.cos(a) * r * 0.8, pz = z + Math.sin(a) * r * 0.8, g = c.groundY(px, pz);
      if (local && behindMe(Math.cos(a), Math.sin(a))) continue;
      if (g > -50) { fx.tongues.add(px, g, pz, 0.45, 0.7 + rnd() * 0.8, 1.5 + rnd() * 0.5, i * 0.012); fx.scorch.add(px, g, pz, 0.8, 4, 0.8); }
    }
    for (let i = 0; i < 18; i++) { const a = rnd() * TAU; fx.embers.add(x, y + 0.6, z, Math.cos(a) * 10, 2 + rnd() * 4, Math.sin(a) * 10, 0.5 + rnd() * 0.3, 0.035, 8, 1); }
    ringSheet(x, y, z, r, 0.45, false);
  };
  const flameWheel = () => {
    const b = c.body, r = WHEEL_R * c.stats.size, g = c.groundY(b.pos.x, b.pos.z), y = g > -50 ? g : b.pos.y;
    wheelFx(b.pos.x, y, b.pos.z, r, true);
    c.send('whl', [b.pos.x, y, b.pos.z, r]);
    c.area(b.pos.x, b.pos.z, r, 32 * heatMul(), 9, y, 5);
    c.zone('fire', b.pos.x, b.pos.z, r * 0.55, 2.5, y);
    b.vel.x *= 1.12; b.vel.z *= 1.12; // the spin carries you on through the slide
    c.vfx.shake = Math.max(c.vfx.shake, 0.18);
    cds.start('fire.flame_wheel');
    c.combo('fire.flame_wheel');
  };

  // ------------------------------------------------------------ Transformers: Slow Burn seeds, Afterburner mines
  const seeds: Seed[] = Array.from({ length: 6 }, () => ({ x: 0, y: 0, z: 0, t: 0, live: false, mine: false, pulse: 0 }));
  const emines: Seed[] = Array.from({ length: 8 }, () => ({ x: 0, y: 0, z: 0, t: 0, live: false, mine: false, pulse: 0 }));
  function plantSeed(pool: Seed[], x: number, y: number, z: number, t: number, mine: boolean): void {
    const s = pool.find((q) => !q.live) ?? pool[0];
    s.x = x; s.y = y; s.z = z; s.t = t; s.live = true; s.mine = mine; s.pulse = 0;
    fx.scorch.add(x, y, z, 0.6, t + 2, 1.4);
    for (let i = 0; i < 8; i++) fx.embers.add(x, y + 0.1, z, (rnd() - 0.5) * 3, 1 + rnd() * 2, (rnd() - 0.5) * 3, 0.4, 0.03, 6, 1);
  }
  /** The seed erupts: a pillar of flame bursts out of the ground. */
  const bloomFx = (x: number, y: number, z: number) => {
    c.vfx.juice.hit(El.Fire, x, y, z, 2); // juice.ts: flash, debris, decal, linger, shake
    for (let i = 0; i < 6; i++) fx.tongues.add(x + (rnd() - 0.5) * 1.2, y, z + (rnd() - 0.5) * 1.2, 0.55 + rnd() * 0.3, 2.4 + rnd() * 1.4, 1.6 + rnd() * 0.6, i * 0.02);
    for (let i = 0; i < 18; i++) fx.flames.add(x + (rnd() - 0.5) * 0.6, y + 0.3, z + (rnd() - 0.5) * 0.6, (rnd() - 0.5) * 3, 9 + rnd() * 6, (rnd() - 0.5) * 3, 0.5 + rnd() * 0.3, 0.3 + rnd() * 0.2, -3, 2, 2.2, y);
    for (let i = 0; i < 12; i++) fx.embers.add(x, y + 0.5, z, (rnd() - 0.5) * 6, 8 + rnd() * 6, (rnd() - 0.5) * 6, 0.8, 0.035, 7, 1);
    c.vfx.burst(x, y + 0.1, z, 2.4, glow, 0.3, true);
    fx.scorch.add(x, y, z, 1.6, 6, 1.2);
  };
  const tickSeeds = (dt: number) => {
    for (const s of seeds) {
      if (!s.live) continue;
      s.t -= dt; s.pulse -= dt;
      // the seed glows and spits embers, faster as it is about to go
      if (s.pulse <= 0) { s.pulse = 0.05 + s.t * 0.12; fx.embers.add(s.x + (rnd() - 0.5) * 0.3, s.y + 0.1, s.z + (rnd() - 0.5) * 0.3, (rnd() - 0.5) * 1.5, 2 + rnd() * 2, (rnd() - 0.5) * 1.5, 0.4, 0.035, 2, 1); fx.flames.add(s.x, s.y + 0.15, s.z, 0, 1.2, 0, 0.25, 0.12, -1, 2, 2, s.y); }
      if (s.t > 0) continue;
      s.live = false;
      bloomFx(s.x, s.y, s.z);
      if (s.mine) { c.area(s.x, s.z, 2.3 * c.stats.size, 32, 3, s.y, 6); c.zone('fire', s.x, s.z, 1.8 * c.stats.size, 3, s.y); }
    }
    for (const m of emines) {
      if (!m.live) continue;
      m.t -= dt; m.pulse -= dt;
      if (m.pulse <= 0) { m.pulse = 0.12; fx.embers.add(m.x + (rnd() - 0.5) * 0.4, m.y + 0.15, m.z + (rnd() - 0.5) * 0.4, 0, 1.5 + rnd(), 0, 0.5, 0.045, 1, 1); fx.tongues.add(m.x, m.y, m.z, 0.3, 0.35 + rnd() * 0.2, 0.3); }
      let go = m.t <= 0;
      if (m.mine && !go) for (const o of c.foes.targets()) if ((o.x - m.x) ** 2 + (o.z - m.z) ** 2 < (1.7 + o.r) ** 2 && Math.abs(o.y - m.y) < 2.5) { go = true; break; }
      if (!go) continue;
      m.live = false;
      if (m.mine) {
        const r = 3 * c.stats.size;
        boom(m.x, m.y, m.z, r);
        c.send('boom', [m.x, m.y, m.z, r]);
        c.send('emx', [m.x, m.z]);
        c.area(m.x, m.z, r, 42, 8, m.y, 5);
      }
    }
  };
  let mineT = 0, minesThisJet = 0;
  const dropMine = (dt: number) => {
    const b = c.body;
    if ((mineT -= dt) > 0 || minesThisJet >= 3) return;
    const g = c.groundY(b.pos.x, b.pos.z);
    if (g < -50 || b.pos.y - g > 3.5) return;
    mineT = 0.45; minesThisJet++;
    plantSeed(emines, b.pos.x, g, b.pos.z, 8, true);
    c.send('emine', [b.pos.x, g, b.pos.z]);
  };

  const tickAll = (dt: number) => {
    tickBalls(dt);
    tickJets(dt);
    tickRings(dt);
    tickWilds(dt);
    tickSeeds(dt);
    fx.update(dt);
  };

  // ------------------------------------------------------------ local Flame Jet
  let jetting = false, jetT = 0, jetSend = 0;
  const myJet = jets[0];
  const tickJet = (dt: number, inp: Input) => {
    const b = c.body;
    if (!jetting && inp.moveDown && c.charges >= JET_MIN) {
      // ignition kick: off the ground and away along your aim
      jetting = true; jetT = 0;
      c.charges -= JET_KICK_COST;
      c.io.cast('move');
      const look = b.look(v), hl = Math.hypot(look.x, look.z) || 1, fx0 = look.x / hl, fz0 = look.z / hl;
      // dump the stored heat: a harder kick, and a blast where you took off
      const dump = vent > 0 ? 0 : heat;
      const hs = Math.hypot(b.vel.x, b.vel.z), k = Math.max(JET_KICK * (1 + 0.45 * dump), hs);
      b.impulse(fx0 * k, Math.max(b.vel.y, 4.5 + Math.max(0, look.y) * 8 + dump * 3), fz0 * k, true);
      ignite(b.pos.x, b.pos.y, b.pos.z, fx0, fz0);
      if (dump > 0.15) {
        const r = (2.2 + 2.6 * dump) * c.stats.size, g = c.groundY(b.pos.x, b.pos.z), gy = g > -50 && b.pos.y - g < 3 ? g : b.pos.y;
        boom(b.pos.x - fx0 * 0.8, gy, b.pos.z - fz0 * 0.8, r);
        c.send('boom', [b.pos.x - fx0 * 0.8, gy, b.pos.z - fz0 * 0.8, r]);
        c.area(b.pos.x, b.pos.z, r, 12 + 40 * dump, 9, gy, 4);
        if (g > -50) c.zone('fire', b.pos.x, b.pos.z, r * 0.6, 3, g);
        heat = 0; idleT = 9;
      }
      c.send('jet', [1, b.pos.x, b.pos.y, b.pos.z, fx0 * k, 4.5, fz0 * k]);
      c.vfx.shake = Math.max(c.vfx.shake, 0.18);
      c.verb('move');
      mineT = 0.15; minesThisJet = 0;
    }
    if (jetting && (!inp.move || c.charges <= 0)) {
      // let go (or out of fuel): you keep your speed and coast
      jetting = false;
      jetOff = clock;
      flameout(b.pos.x, b.pos.y, b.pos.z);
      c.send('jet', [0, b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y, b.vel.z]);
      if (c.stats.evo3 && jetT > 0.4) {
        // Flashpoint
        const r = 3.5 * c.stats.size, g = c.groundY(b.pos.x, b.pos.z);
        boom(b.pos.x, b.pos.y, b.pos.z, r);
        c.send('boom', [b.pos.x, b.pos.y, b.pos.z, r]);
        c.area(b.pos.x, b.pos.z, r, 35, 9, b.pos.y, 4);
        if (g > -50) c.zone('fire', b.pos.x, b.pos.z, r * 0.7, 3, g);
        c.vfx.shake = Math.max(c.vfx.shake, 0.25);
      }
    }
    if (!jetting) return;
    jetT += dt;
    jetOff = clock;
    // Afterburner: ember mines dropped behind you, paid for with fuel
    const ab = c.hasMod('fire.afterburner');
    if (ab) dropMine(dt);
    c.charges = Math.max(0, c.charges - dt * (ab ? 1.25 : 1));
    // steer toward your aim at cruise speed; hold a low flying height, or climb when you look up
    const look = b.look(v), hl = Math.hypot(look.x, look.z) || 1;
    const cruise = JET_SPEED * c.stats.speed;
    const tx = (look.x / hl) * cruise, tz = (look.z / hl) * cruise;
    const k = Math.min(1, dt * (jetT < 0.25 ? 1.5 : 3.2));
    b.vel.x += (tx - b.vel.x) * k; b.vel.z += (tz - b.vel.z) * k;
    const g = c.groundY(b.pos.x, b.pos.z);
    let ty: number;
    if (look.y > 0.12) ty = look.y * 15;                     // boost upward
    else if (g > -50) ty = Math.max(-6, Math.min(6, (g + JET_ALT - b.pos.y) * 4)) + look.y * 6; // skim the ground
    else ty = -1;
    b.vel.y += 24 * dt; // the thrust carries your weight
    b.vel.y += (ty - b.vel.y) * Math.min(1, dt * 5);
    if (b.vel.y > 0.5 && b.grounded) { b.grounded = false; b.pos.y += 0.05; }
    // what you see from inside: sparks and flame wisps whipping past the edges of your view, and the
    // ground below scorched by the blast as it slides under you
    const ux = look.x / hl, uz = look.z / hl;
    if (rnd() < dt * 45) {
      const sd = (rnd() < 0.5 ? -1 : 1) * (1.4 + rnd() * 2), d = 5 + rnd() * 4, h = -0.6 + rnd() * 2.6;
      fx.embers.add(b.pos.x + ux * d - uz * sd, b.pos.y + h, b.pos.z + uz * d + ux * sd, -ux * 6, 0.5 + rnd(), -uz * 6, 0.4 + rnd() * 0.2, 0.03 + rnd() * 0.02, 0, 0.5);
    }
    if (rnd() < dt * 22) {
      const sd = (rnd() < 0.5 ? -1 : 1) * (1.1 + rnd() * 0.6), d = 3.2 + rnd() * 1.5;
      fx.flames.add(b.pos.x + ux * d - uz * sd, b.pos.y + 0.2 + rnd() * 0.5, b.pos.z + uz * d + ux * sd, b.vel.x * 0.6, -0.5, b.vel.z * 0.6, 0.22, 0.12 + rnd() * 0.06, 0, 2, 1.8);
    }
    if (g > -50 && b.pos.y - g < 3 && rnd() < dt * 30) {
      const d = 6 + rnd() * 3, sd = (rnd() - 0.5) * 1.6, gx = b.pos.x + ux * d - uz * sd, gz = b.pos.z + uz * d + ux * sd, gg = c.groundY(gx, gz);
      if (gg > -50) fx.flames.add(gx, gg + 0.1, gz, (rnd() - 0.5) * 2, 0.8 + rnd(), (rnd() - 0.5) * 2, 0.35, 0.14 + rnd() * 0.08, -1, 2, 2, gg);
    }
    myJet.id = 0; myJet.seen = 0; myJet.x = b.pos.x; myJet.y = b.pos.y; myJet.z = b.pos.z; myJet.vx = b.vel.x; myJet.vy = b.vel.y; myJet.vz = b.vel.z;
    // scorch whatever you fly through at foot height
    if ((jetSend -= dt) <= 0) {
      jetSend = 0.08;
      c.send('jet', [2, b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.y, b.vel.z]);
      for (const o of c.foes.targets()) if ((o.x - b.pos.x) ** 2 + (o.z - b.pos.z) ** 2 < 2.2 && Math.abs(o.y - b.pos.y) < 2.5) c.dealt(o.id, 6, 3, b.pos.x, b.pos.z, o.x, o.y + o.h * 0.5, o.z);
    }
  };

  const cin: Aim = { hx: 0, hy: 0, hz: 0, ax: 0, ay: 0, az: 0, px: 0, py: 0, pz: 0 };

  // ------------------------------------------------------------ BURN: every Fire hit adds a stack (max 5)
  const burns = new Map<number, { n: number; t: number; tick: number; add: number; sent: number }>();
  const sfx = statusFx(c);
  const tickBurns = (dt: number) => {
    if (!burns.size) return;
    for (const [id, bu] of burns) {
      bu.t -= dt;
      const f = c.foes.foes.get(id);
      if (bu.t <= 0 || !f || f.hp <= 0) { burns.delete(id); sfx.setBurn(id, 0); c.send('brn', [id, 0, 0]); continue; }
      if ((bu.tick -= dt) <= 0) { bu.tick = BURN_TICK; c.dot(id, BURN_DMG * bu.n, f.x, f.y + 1.6, f.z); }
    }
  };

  return {
    onHit(id) {
      if (remote) return;
      let bu = burns.get(id);
      if (!bu) { if (burns.size > 60) return; bu = { n: 0, t: 0, tick: BURN_TICK, add: -9, sent: -9 }; burns.set(id, bu); }
      bu.t = BURN_T;
      const grow = clock - bu.add >= BURN_GAP && bu.n < BURN_MAX;
      if (grow) { bu.add = clock; bu.n++; }
      sfx.setBurn(id, bu.n, BURN_T);
      // teammates see the stacks too (on a change, and a refresh now and then while it keeps burning)
      if (grow || clock - bu.sent > 1) { bu.sent = clock; c.send('brn', [id, bu.n, BURN_T]); }
    },
    meterBusy: () => jetting,
    resource() {
      res.v = heat; res.label = vent > 0 ? 'VENTING' : 'HEAT';
      res.state = vent > 0 ? 2 : heat >= 0.7 ? 1 : 0;
      res.hand = vent > 0 ? 0.1 : Math.max(heat, cueGlow > 0 ? 1 : 0);
      return res;
    },
    update(dt, inp: Input) {
      if (remote) return;
      const aim = inp.aim, b = c.body;
      clock += dt;

      cds.tick(dt);
      idleT += dt;

      // ---- Kindling chain bookkeeping: a press before the flare spoils it; the flare is the cue; too late resets
      if (inp.fireDown && kinN === 2 && clock - kinT < KIN_FLARE) kinEarly = true;
      if (kinN === 2 && !kinEarly && !kinCue && clock - kinT >= KIN_FLARE && cds.ok(c, 'fire.kindling')) { kinCue = true; handCue(aim, false); }
      if (kinN > 0 && clock - kinT > KIN_LATE) { kinN = 0; kinCue = false; kinEarly = false; }
      cueGlow = Math.max(0, cueGlow - dt);
      for (const q of myBreak) if (q.t > 0) q.t -= dt;

      // ---- combo: slide through your own Firebreak, then LMB = Flame Wheel. Only the FIRST LMB of the slide counts:
      // a press before you reach the fire spoils it, so clicking all through a slide never makes a wheel.
      // (a click just before the slide counts too, so clicking straight through a slide never makes a wheel)
      const slid = (pl.sliding ?? 0) > 0;
      if (slid && !wasSliding) { slideFire = false; slidePresses = clock - lastPress < 0.3 ? 1 : 0; }
      wasSliding = slid;
      if (inp.fireDown) { lastPress = clock; if (slid) slidePresses++; }
      if (slid && !slideFire) for (const q of myBreak) if (q.t > 0 && (q.x - b.pos.x) ** 2 + (q.z - b.pos.z) ** 2 < 2.6) { slideFire = true; if (slidePresses === 0 && cds.ok(c, 'fire.flame_wheel')) handCue(aim, false); break; }
      if (inp.fireDown && slid && slideFire && slidePresses === 1 && vent <= 0 && diveT < 0 && cds.ok(c, 'fire.flame_wheel') && c.useFire(1)) { flameWheel(); wheelLock = true; kinN = 0; c.verb('basic'); addHeat(HEAT_BALL, aim); }
      if (wheelLock) { if (!inp.fire) wheelLock = false; holdT = 0; chargeReady = false; pend = 0; }

      // ---- LMB: tap = Ember Lash, hold = Flame Stream. Both build HEAT.
      if (vent > 0) {
        // overheated: no LMB until the hands have vented; the heat falls to VENT_TO
        vent -= dt;
        ventSendT -= dt;
        if (ventSendT <= 0) { ventSendT = 0.12; ventFx(aim.hx, aim.hy, aim.hz); c.send('vent', [aim.hx, aim.hy, aim.hz]); }
        heat = VENT_TO + (1 - VENT_TO) * Math.max(0, vent / VENT);
        if (vent <= 0) { heat = VENT_TO; idleT = 0; }
        holdT = 0; chargeReady = false; pend = 0;
      } else if (wheelLock) {
        // the wheel's press: nothing more until you let go
      } else {
        // hold = charge (the palms flare when it is ready), let go = throw. A press a hair too early for the rate limit is kept for a moment.
        if (inp.fire) {
          holdT += dt;
          if (holdT > 0.15) {
            chargeFxT -= dt;
            const k = Math.min(1, holdT / CHARGE_T);
            if (chargeFxT <= 0) {
              chargeFxT = 0.05;
              // flame gathers in the palm and sparks are drawn in
              fx.flames.add(aim.hx + (rnd() - 0.5) * 0.15, aim.hy + 0.05, aim.hz + (rnd() - 0.5) * 0.15, (rnd() - 0.5) * 0.6, 0.6 + k * 2, (rnd() - 0.5) * 0.6, 0.22 + k * 0.15, 0.05 + k * 0.1, -2, 2, 1.4);
              const a = rnd() * TAU; fx.embers.add(aim.hx + Math.cos(a) * 0.9, aim.hy + (rnd() - 0.3) * 0.5, aim.hz + Math.sin(a) * 0.9, -Math.cos(a) * 4, 0.5, -Math.sin(a) * 4, 0.2, 0.025, 0, 1);
            }
            if (holdT >= CHARGE_T && !chargeReady) { chargeReady = true; handCue(aim, true); }
          }
        }
        if (inp.fireUp && holdT > 0) { pend = holdT >= CHARGE_T ? 2 : 1; pendT = 0.18; }
        if (pend) {
          {
            if (pend === 2) {
              if (c.useFire(CHARGE_RATE)) { launch(aim, true, false, 0, 1); c.verb('basic'); kinN = 0; addHeat(CHARGE_HEAT, aim); pend = 0; }
            } else if (c.useFire(1)) {
              // two quick balls, a pause for the flare, a third: the third is Kindling (when it is off its cooldown)
              if (kinStep()) { kindling(aim); addHeat(HEAT_KIN, aim); }
              else if (c.stats.evo1) { launch(aim, false, false, -0.13, 0.7); launch(aim, false, false, 0, 0.7); launch(aim, false, false, 0.13, 0.7); addHeat(HEAT_BALL, aim); }
              else { launch(aim, false, false, 0, 1); addHeat(HEAT_BALL, aim); }
              c.verb('basic');
              pend = 0;
            }
          }
          if (pend && (pendT -= dt) <= 0) pend = 0;
        }
        if (!inp.fire) { holdT = 0; chargeReady = false; }
      }
      // cooling: after a short pause the heat bleeds away
      if (vent <= 0 && idleT > COOL_DELAY) heat = Math.max(0, heat - dt * COOL_RATE);
      c.charge = Math.max(heat, inp.fire && vent <= 0 && holdT > 0.15 ? Math.min(1, holdT / CHARGE_T) : 0);
      handHeat(dt, aim.hx, aim.hy, aim.hz);

      // ---- combo: climb on the Flame Jet, let go, RMB at the top of the arc = Meteor Dive (instead of a Firebreak).
      // Only one RMB in this flight counts: pressing it earlier (while jetting, or on the way up) spoils it.
      if (b.grounded || (jetting && !wasJetting)) { diveSpoilt = false; diveCue = false; }
      if (wasJetting && !jetting) relVy = b.vel.y; // still climbing when you let go? (level flight has no peak to hit)
      wasJetting = jetting;
      const gDive = c.groundY(b.pos.x, b.pos.z);
      const apex = !jetting && !b.grounded && relVy > DIVE_CLIMB && clock - jetOff < DIVE_WINDOW && Math.abs(b.vel.y) < DIVE_APEX && (gDive < -50 || b.pos.y - gDive >= DIVE_H);
      if (apex && !diveSpoilt && !diveCue && diveT < 0 && cds.ok(c, 'fire.meteor_dive')) { diveCue = true; handCue(aim, true); }
      if (inp.techDown && !drawing && diveT < 0 && apex && !diveSpoilt && cds.ok(c, 'fire.meteor_dive')) { startDive(aim); c.verb('tech'); }
      else if (inp.techDown && !b.grounded && (jetting || clock - jetOff < DIVE_WINDOW)) diveSpoilt = true; // RMB in flight before the peak spoils it
      tickBurns(dt);
      tickDive(dt);

      // ---- RMB: Firebreak (hold and sweep)
      if (inp.techDown && !drawing && diveT < 0 && c.useTech()) {
        c.verb('tech');
        const g = c.groundY(aim.ax, aim.az);
        const reach = Math.hypot(aim.ax - aim.px, aim.az - aim.pz);
        let x = aim.ax, z = aim.az;
        if (g < -50 || reach > BREAK_REACH) { const l = reach || 1; x = aim.px + ((aim.ax - aim.px) / l) * Math.min(reach, 6); z = aim.pz + ((aim.az - aim.pz) / l) * Math.min(reach, 6); }
        c.techCd = BREAK_CD * c.stats.cd; // Firebreak cooldown (INFO says 6)
        // dump the stored heat into the line: it burns longer, wider, and flares harder
        breakHeat = vent > 0 || heat < 0.1 ? 0 : heat; breakHit.clear();
        if (breakHeat > 0) { heat = 0; idleT = 9; }
        drawing = true; drawT = 0; drawLen = 0; breakPts.length = 0;
        firstX = lastX = x; firstZ = lastZ = z;
        placeBreak(x, z);
        c.vfx.shake = Math.max(c.vfx.shake, 0.08);
      }
      if (drawing) {
        drawT += dt;
        const reach = Math.hypot(aim.ax - aim.px, aim.az - aim.pz);
        if (reach < BREAK_REACH && c.groundY(aim.ax, aim.az) > -50) {
          let ddx = aim.ax - lastX, ddz = aim.az - lastZ, dl = Math.hypot(ddx, ddz);
          while (dl >= BREAK_GAP && drawLen < BREAK_LEN * c.stats.size) {
            ddx /= dl; ddz /= dl;
            lastX += ddx * BREAK_GAP; lastZ += ddz * BREAK_GAP; drawLen += BREAK_GAP;
            placeBreak(lastX, lastZ);
            ddx = aim.ax - lastX; ddz = aim.az - lastZ; dl = Math.hypot(ddx, ddz);
          }
        }
        if (!inp.tech || drawLen >= BREAK_LEN * c.stats.size || drawT > 3) endBreak();
      }
      tickFireRings(dt);
      tickBackdrafts(dt);

      // ---- Shift: Flame Jet (hold)
      if (diveT < 0) tickJet(dt, inp);

      // ---- comet trail while slamming down (C in the air)
      if (!b.grounded && b.vel.y < -30) {
        cometTrail(b.pos.x, b.pos.y, b.pos.z);
        cometSendT -= dt;
        if (cometSendT <= 0) { cometSendT = 0.05; c.send('comet', [b.pos.x, b.pos.y, b.pos.z]); }
      }

      tickAll(dt);
    },

    ultimate(aim) {
      const lx = aim.ax - aim.px, lz = aim.az - aim.pz, l = Math.hypot(lx, lz) || 1;
      const dx = lx / l, dz = lz / l, len = WILD_LEN * c.stats.size, w = WILD_W * c.stats.size;
      const sx = aim.px + dx * 3, sz = aim.pz + dz * 3;
      c.verb('ult');
      if (c.hasMod('fire.starburst')) {
        // Starburst: six shorter waves roll out from you in every direction
        for (let k = 0; k < 6; k++) {
          const a = Math.atan2(dz, dx) + (k / 6) * TAU, ux = Math.cos(a), uz = Math.sin(a);
          const x0 = aim.px + ux * 1.5, z0 = aim.pz + uz * 1.5;
          startWild(x0, aim.py, z0, ux, uz, len * 0.5, w * 0.75, true);
          c.send('wf', [x0, aim.py, z0, ux, uz, len * 0.5, w * 0.75]);
        }
      } else {
        startWild(sx, aim.py, sz, dx, dz, len, w, true);
        c.send('wf', [sx, aim.py, sz, dx, dz, len, w]);
      }
      c.vfx.shake = Math.max(c.vfx.shake, 0.5);
    },

    slam(x, y, z, fall) {
      const r = 5 * c.stats.size * slamSize(fall);
      meteorFx(x, y, z, r, true);
      c.send('met', [x, y, z, r]);
      c.area(x, z, r * 0.85, 70 * slamDmg(fall), 9, y, 6);
      c.zone('fire', x, z, r * 0.8, 5, y);
      c.vfx.shake = Math.max(c.vfx.shake, 0.55);
      if (c.hasMod('fire.cinder_rain')) {
        // Cinder Rain: molten cinders thrown out of the crater in a ring, each landing as a small blast
        const a0 = rnd() * TAU;
        for (let k = 0; k < 6; k++) {
          const a = a0 + (k / 6) * TAU, ca = Math.cos(a), sa = Math.sin(a);
          cin.hx = x + ca * 1.2; cin.hy = y + 1.2; cin.hz = z + sa * 1.2;
          cin.ax = x + ca * 6; cin.ay = y + 4; cin.az = z + sa * 6;
          c.shoot(cin, { el: El.Fire, speed: 12, grav: 16, dmg: 22, splash: 2.2, scale: 1.6, radius: 0.35, knock: 4, up: 2, pierce: false, life: 2 });
        }
      }
    },

    remote(t, d) {
      if (t === 'fbl') remoteBall(d);
      else if (t === 'fbx') remoteBurst(d);
      else if (t === 'clu') ballBurst(d[0], d[1], d[2], d[3], false);
      else if (t === 'vent') ventFx(d[0], d[1], d[2]);
      else if (t === 'fb') breakPoint(d[0], d[1], d[2], d[3] ?? BREAK_LIFE, d[4] ?? 0);
      else if (t === 'ovh') overheatFx(d[0], d[1], d[2]);
      else if (t === 'ring') ringFlare(d[0], d[1], d[2], d[3]);
      else if (t === 'jet') {
        const id = 1; // one teammate jet at a time per remote kit copy is enough to draw
        const j = jetFor(id);
        j.id = id; j.x = d[1]; j.y = d[2]; j.z = d[3]; j.vx = d[4]; j.vy = d[5]; j.vz = d[6]; j.seen = d[0] === 0 ? 0.5 : 0;
        if (d[0] === 1) ignite(d[1], d[2], d[3], d[4] / (Math.hypot(d[4], d[6]) || 1), d[6] / (Math.hypot(d[4], d[6]) || 1));
        else if (d[0] === 0) flameout(d[1], d[2], d[3]);
      }
      else if (t === 'boom') boom(d[0], d[1], d[2], d[3]);
      else if (t === 'comet') cometTrail(d[0], d[1], d[2]);
      else if (t === 'met') meteorFx(d[0], d[1], d[2], d[3], false);
      else if (t === 'wf') startWild(d[0], d[1], d[2], d[3], d[4], d[5], d[6], false);
      else if (t === 'brn') statusFx(c).setBurn(d[0], d[1], d[2]);
      else if (t === 'kin') kindleFx(d[0], d[1], d[2]);
      else if (t === 'dive') diveFx(d[0], d[1], d[2], d[3], false);
      else if (t === 'whl') wheelFx(d[0], d[1], d[2], d[3], false);
      else if (t === 'seed') plantSeed(seeds, d[0], d[1], d[2], 0.75, false);
      else if (t === 'emine') plantSeed(emines, d[0], d[1], d[2], 8, false);
      else if (t === 'bd') backdraftFx(d);
      else if (t === 'emx') { for (const m of emines) if (m.live && (m.x - d[0]) ** 2 + (m.z - d[1]) ** 2 < 1) { m.live = false; break; } }
    },
    tickRemote(dt) { tickAll(dt); },
  };
}

function ease(k: number): number { const q = Math.min(1, Math.max(0, k)); return 1 - (1 - q) ** 3; }

export const _fireEl = El.Fire;
