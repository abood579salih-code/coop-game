import * as THREE from 'three/webgpu';
import type { Aim, Combat, Input, MoveBody, Target } from '../../combat';
import { type Kit, type KitRes, slamDmg, slamK, slamSize } from '../kit';
import { ComboCds } from '../combos';
import { ledgeBlinkTarget } from '../climb';
import { crackle, cue } from '../sfx';
import { El } from '../../elements';
import { statusFx } from '../status';
import { held } from '../../../input/bindings';
import { type Cloud, LightningFx, makeCloud, makeField, RodArt, type RodMesh } from '../lightning-fx';

/**
 * LIGHTNING, "The Live Wire": precision, chains, tempo. Plant rods, blink between them, chain everything wet.
 *  LMB tap   Arc: instant forked bolt (14 m) that chains to 2 more enemies. On the ground near water it leaves a
 *            small shock zone (water becomes charged). Arcs passing within 3 m of a Rod re-fire from it.
 *  LMB hold  Tether: latch onto one enemy; the current ramps up over 2 s. Breaks past 16 m, or if it leaves your aim.
 *  RMB       Rod: throw a metal rod that sticks in the ground (or at an enemy's feet). 2 charges (8 s), lasts 12 s.
 *            Two rods within 12 m string a damaging tripwire between them.
 *  Shift     Blink: 7 m bolt-step (2 charges). Blink toward a Rod (30 deg, 14 m) to land on it and refund half a charge.
 *  C         Thunderdrop: slam, 5 m shock ring that electrifies puddles.
 *  STATIC    Every hit builds static (0-100); it bleeds away 3 s after your last hit. From 50 your arcs fork to one
 *            more foe and Blink leaves shocked ground; at 100 you are supercharged: the next Blink lands in a
 *            chain-lightning burst (6 foes, 9 m) and spends it all.
 *  Q         Skyfall: a storm cloud over a 10 m circle; 8 bolts fall over 4 s, each chaining to 2 more.
 * Evolutions: evo1 Triangle (third rod; three rods form a field); evo2 Afterimage (blink leaves a rod behind);
 *             evo3 Jumping Tether (on kill it jumps to the nearest enemy).
 * Combos (combos.ts): Arc Ricochet (Shift once the tether is full: blink through the foe, the current ricochets on),
 * Rod Surge (blink onto your Rod, wait for its flash, LMB: a bolt from the sky, the rod lashes every foe around it),
 * Thunderfall (exactly two Blinks in one airtime, then C: you come down inside a lightning strike).
 * JOLT (on-hit): every 4th hit on the same foe staggers it (interrupts a wind-up), 5 s per foe.
 * Transformers (mods.ts): lightning.static_charge (rods charge up and release a nova every few seconds),
 * lightning.phase_step (Blink goes 40% further and leaves a live wire along its path),
 * lightning.overclock (Arc chains to 4), lightning.capacitor (Skyfall bolts leave nodes that strike again when
 * stepped near), lightning.thunderclap (Thunderdrop calls three bolts), lightning.magnet_rods (rods pull enemies in).
 * More tags: cap / capx (capacitor node on / gone).
 */

const ARC_RANGE = 14;
/** Arc: how much wider than the bolt line a foe's hit volume counts (m). */
const ARC_PAD = 0.15;
/** Arc damage over the element's base (it must now be aimed: no slack around the foe). */
const ARC_DMG = 1.1;
/** Tether: slack around the hit volume while tracking, grace off target before it snaps, crit weight on the weak
 *  point, damage per 0.2 s tick (base + ramp). It used to hold while the foe was within 2.4 m + its radius of the
 *  aim line and ramp to 16 a tick (80/s) with no aim at all. */
const TETHER_PAD = 0.35, TETHER_LOST = 0.3, TETHER_CRIT = 0.6, TETHER_DMG0 = 3, TETHER_DMG1 = 8;
const TETHER_RANGE = 16;
const HOLD = 0.22;
const ROD_CD = 8;
const ROD_LIFE = 12;
const ROD_PAIR = 12;
const ROD_POOL = 12;
const BLINK = 7;
const BLINK_CHARGES = 2;
const SKY_R = 10;
const SKY_BOLTS = 8;
const SKY_TIME = 4;
const CLOUD_H = 14;
const HEAD = 1.8;
const WIRE = 1.15;
const ROD_DISC = 1.35;
const COS30 = Math.cos(Math.PI / 6);
/**
 * Combos. Arc Ricochet: Blink while the tether is fully charged (2 s on one foe). Rod Surge: blink onto your Rod,
 * wait for it to flash (SURGE_OPEN), then LMB before SURGE_CLOSE; a press before the flash spoils it.
 * Thunderfall: exactly two Blinks in one airtime, then C within FALL_WINDOW of the second (even if you just landed).
 */
const SURGE_OPEN = 0.35, SURGE_CLOSE = 1.2, FALL_WINDOW = 0.5;
/** JOLT (Lightning's on-hit identity): every JOLT_N-th hit on the same foe (hits less than JOLT_GAP apart) jolts it:
 *  the host's stagger (interrupts a wind-up), JOLT_DMG extra, then that foe can't be jolted for JOLT_ICD. */
const JOLT_N = 4, JOLT_GAP = 2.5, JOLT_ICD = 5, JOLT_DMG = 10;
/** Static: bleed delay and rate, the charged threshold, the supercharged burst (range, foes, damage). */
const STATIC_HOLD = 3, STATIC_BLEED = 0.12, STATIC_MID = 0.5, SUPER_R = 9, SUPER_N = 6, SUPER_DMG = 45;
/** Reused bolt options for effects that fire every few frames (no allocation per bolt). */
const CRACKLE = { w: 0.03, branch: 0, jag: 0.3, levels: 3, life: 0.05, after: 0.06 };
const WIRE_OPTS = { w: 0.06, branch: 1, jag: 0.14, life: 0.08, after: 0.1, levels: 5, inten: 1 };
interface Wire { on: boolean; ax: number; ay: number; az: number; bx: number; by: number; bz: number; t: number; drawT: number; tick: number; mine: boolean }

interface Rod { chg: number; id: number; owner: number; x: number; y: number; z: number; vx: number; vy: number; vz: number; flying: boolean; t: number; live: boolean; art: RodMesh; humT: number }
interface RemoteTether { ax: number; ay: number; az: number; bx: number; by: number; bz: number; ramp: number; ttl: number }

export function lightningKit(c: Combat, remote: boolean): Kit {
  const scene = c.scene;
  const fx = new LightningFx(scene, (x, z) => c.groundY(x, z));
  const spark = (x: number, y: number, z: number, n: number, sp = 6, s = 0.07) => fx.sparks(x, y, z, n, sp, s);
  const bolts = fx.bolts;
  const art = new RodArt();
  const rodMeshes: RodMesh[] = [];
  for (let i = 0; i < ROD_POOL; i++) rodMeshes.push(art.make(scene));
  const rods: Rod[] = [];
  const clouds: Cloud[] = [makeCloud(scene), makeCloud(scene)];
  const fields = [makeField(scene), makeField(scene)];
  const me = 1 + Math.floor(Math.random() * 9998);
  const v = new THREE.Vector3();
  const q = new THREE.Quaternion();
  const up = new THREE.Vector3(0, 1, 0);
  const tiltAxis = new THREE.Vector3();
  const hit = new Set<number>();
  const msg: number[] = [];

  // ------------------------------------------------------------ shared visuals

  /** Ground-level hit: shock ring, Lichtenberg scorch, a few arcs licking out. */
  const groundHit = (x: number, gy: number, z: number, r: number) => {
    c.vfx.juice.hit(El.Lightning, x, gy, z, Math.max(0.7, r)); // juice.ts: flash, debris, decal, linger, shake
    fx.ring(x, gy, z, r * 1.3, 0.35);
    fx.scorch(x, gy, z, r * 0.9);
    for (let i = 0; i < 3; i++) {
      const a = Math.random() * Math.PI * 2, d = r * (0.8 + Math.random() * 0.6);
      const ex = x + Math.cos(a) * d, ez = z + Math.sin(a) * d, ey = c.groundY(ex, ez);
      bolts.fork(x, gy + 0.08, z, ex, (ey > -50 ? ey : gy) + 0.05, ez, { w: 0.03, branch: 0, jag: 0.3, levels: 3, life: 0.08, after: 0.12 });
    }
  };

  /** Arc visuals from flat pairs [ax ay az bx by bz]*: first pair = the main bolt from the hand, the rest chains. */
  const arcFx = (d: number[], from = 0, hand = true) => {
    for (let i = from; i + 5 < d.length; i += 6) {
      const main = hand && i === from;
      const ax = d[i], ay = d[i + 1], az = d[i + 2], bx = d[i + 3], by = d[i + 4], bz = d[i + 5];
      if (main) {
        // the arc: a hot main strand plus a thinner companion that strikes a beat later
        bolts.fork(ax, ay, az, bx, by, bz, { w: 0.16, branch: 2, jag: 0.12, life: 0.14, after: 0.2, restrike: 0.045 });
        bolts.fork(ax, ay, az, bx, by, bz, { w: 0.05, branch: 1, jag: 0.2, life: 0.09, after: 0.12, restrike: 0.04, inten: 0.8 });
        fx.flash(ax, ay, az, 0.22, 0.1, 0.7);
      } else {
        bolts.fork(ax, ay, az, bx, by, bz, { w: 0.08, branch: 1, jag: 0.16, life: 0.12, after: 0.16, restrike: 0.05 });
        spark(ax, ay, az, 3, 4, 0.05);
      }
      fx.flash(bx, by, bz, main ? 0.95 : 0.7, 0.16);
      spark(bx, by, bz, main ? 10 : 6, 7, 0.06);
      const gy = c.groundY(bx, bz);
      if (gy > -50 && by - gy < 0.7) groundHit(bx, gy, bz, main ? 0.8 : 0.55);
    }
  };

  const blinkFx = (sx: number, sy: number, sz: number, ex: number, ey: number, ez: number) => {
    c.vfx.juice.hit(El.Lightning, ex, ey, ez, 0.9, { decal: false }); // juice.ts: flash, debris, decal, linger, shake
    // a lightning streak start -> end: one thick bolt, two thin strands, a long afterimage
    bolts.fork(sx, sy + 1, sz, ex, ey + 1, ez, { w: 0.24, branch: 2, jag: 0.08, life: 0.14, after: 0.5, restrike: 0.045, inten: 1.3 });
    bolts.fork(sx, sy + 0.5, sz, ex, ey + 1.4, ez, { w: 0.05, branch: 1, jag: 0.2, life: 0.08, after: 0.25, inten: 0.8 });
    bolts.fork(sx, sy + 1.5, sz, ex, ey + 0.5, ez, { w: 0.04, branch: 0, jag: 0.24, life: 0.06, after: 0.2, inten: 0.7 });
    let i = 0;
    for (const [x, y, z] of [[sx, sy, sz], [ex, ey, ez]]) {
      fx.flash(x, y + 1, z, 1.5, 0.2);
      fx.ring(x, y, z, 2.3, 0.4);
      spark(x, y + 1, z, 12, 7);
      fx.crawl(x, z, i === 0 ? 4 : 6, 2.4);
      for (let k = 0; k < 3; k++) {
        const a = Math.random() * Math.PI * 2;
        bolts.fork(x, y + 1, z, x + Math.cos(a) * 1.5, c.groundY(x + Math.cos(a) * 1.5, z + Math.sin(a) * 1.5) + 0.05, z + Math.sin(a) * 1.5, { w: 0.035, branch: 0, jag: 0.25, levels: 3, life: 0.08, after: 0.12 });
      }
      i++;
    }
    fx.scorch(sx, sy, sz, 1.4);
  };

  const dropFx = (x: number, y: number, z: number, r: number) => {
    c.vfx.juice.hit(El.Lightning, x, y, z, r); // juice.ts: flash, debris, decal, linger, shake
    // three bolts come down out of nowhere onto the slam point, the ground shatters into a ring of arcs
    for (let i = 0; i < 3; i++) {
      const a = Math.random() * Math.PI * 2;
      bolts.fork(x + Math.cos(a) * 2.5, y + 8, z + Math.sin(a) * 2.5, x, y + 0.1, z, { w: 0.14, branch: 2, jag: 0.1, life: 0.12, after: 0.3, restrike: 0.045 });
    }
    fx.flash(x, y + 0.6, z, 2.2, 0.22);
    fx.ring(x, y, z, r * 1.05, 0.5);
    fx.ring(x, y, z, r * 0.6, 0.3, 0.7);
    fx.scorch(x, y, z, r * 0.55, 7);
    for (let i = 0; i < 9; i++) {
      const a = (i / 9) * Math.PI * 2 + Math.random() * 0.3, d = r * (0.75 + Math.random() * 0.3);
      const ex = x + Math.cos(a) * d, ez = z + Math.sin(a) * d, gy = c.groundY(ex, ez);
      bolts.fork(x, y + 0.15, z, ex, (gy > -50 ? gy : y) + 0.08, ez, { w: 0.045, branch: 1, jag: 0.2, life: 0.12, after: 0.2, levels: 4 });
    }
    fx.crawl(x, z, 10, r * 0.9);
    for (let i = 0; i < 5; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * r * 0.5, y + 0.1, z + Math.sin(a) * r * 0.5, Math.cos(a) * r * 0.8, 0.3, Math.sin(a) * r * 0.8, 0.5, 0.3, -0.2, 3, 1.4); }
    spark(x, y + 0.5, z, 22, 10);
  };

  // ------------------------------------------------------------ storm cloud (Skyfall)

  const startCloud = (x: number, y: number, z: number, r: number) => {
    const cl = clouds.find((k) => k.t >= k.dur) ?? clouds[0];
    cl.t = 0; cl.dur = SKY_TIME + 1; cl.x = x; cl.y = y; cl.z = z; cl.r = r;
    cl.g.visible = true; cl.ring.visible = true;
    cl.ring.position.set(x, y + 0.08, z); cl.ring.scale.setScalar(r);
    return cl;
  };
  const cloudAt = (x: number, z: number) => clouds.find((k) => k.t < k.dur && (k.x - x) ** 2 + (k.z - z) ** 2 < (k.r + 3) ** 2);
  const tickClouds = (dt: number) => {
    for (const cl of clouds) {
      if (cl.t >= cl.dur) continue;
      cl.t += dt;
      const k = Math.min(1, cl.t / 0.7), out = cl.t > cl.dur - 0.8 ? Math.max(0, (cl.dur - cl.t) / 0.8) : 1;
      const e = (1 - (1 - k) ** 3) * out;
      // the cloud boils in from a tight knot and spreads; it drifts apart as it fades
      (cl.center.value as THREE.Vector3).set(cl.x, cl.y + CLOUD_H + (1 - e) * 2.5, cl.z);
      cl.scale.value = cl.r * (0.45 + 0.6 * e + (1 - out) * 0.25);
      cl.alpha.value = Math.min(1, k * 1.4) * out;
      cl.ring.scale.setScalar(cl.r * (0.85 + 0.15 * e));
      cl.flash.value = Math.max(0, (cl.flash.value as number) - dt * 3.5);
      // sheet lightning inside the cloud
      if (Math.random() < dt * 6 * e) {
        const a = Math.random() * Math.PI * 2, d = cl.r * (0.2 + Math.random() * 0.6), cy = cl.y + CLOUD_H - 0.6;
        const px = cl.x + Math.cos(a) * d, pz = cl.z + Math.sin(a) * d;
        bolts.fork(px, cy, pz, cl.x + Math.cos(a + 0.8) * d * 1.1, cy - 0.6, cl.z + Math.sin(a + 0.8) * d * 1.1, { w: 0.07, branch: 2, jag: 0.2, life: 0.08, after: 0.12 });
        if ((cl.flash.value as number) < 0.5) { cl.flash.value = 0.55; (cl.flashPos.value as THREE.Vector3).set(px, cy, pz); }
      }
      if (cl.t >= cl.dur) { cl.g.visible = false; cl.ring.visible = false; }
    }
  };

  /** One Skyfall bolt at (x, gy, z) plus its chains (flat pairs). */
  const strikeFx = (x: number, gy: number, z: number, chains: number[], from: number) => {
    c.vfx.juice.hit(El.Lightning, x, gy, z, 2.6); // juice.ts: flash, debris, decal, linger, shake
    const cl = cloudAt(x, z);
    const top = (cl ? cl.y : gy) + CLOUD_H - 1;
    const tx = x + (Math.random() - 0.5) * 4, tz = z + (Math.random() - 0.5) * 4;
    bolts.fork(tx, top, tz, x, gy, z, { w: 0.4, branch: 3, jag: 0.1, life: 0.18, after: 0.45, restrike: 0.05, levels: 6, inten: 1.25 });
    bolts.fork(tx + 0.5, top, tz - 0.4, x + 0.15, gy, z, { w: 0.08, branch: 2, jag: 0.15, life: 0.1, after: 0.25, levels: 5, inten: 0.8 });
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2 + Math.random() * 0.6, d = 2 + Math.random() * 2.4;
      const ex = x + Math.cos(a) * d, ez = z + Math.sin(a) * d, ey = c.groundY(ex, ez);
      bolts.fork(x, gy + 0.1, z, ex, (ey > -50 ? ey : gy) + 0.06, ez, { w: 0.05, branch: 1, jag: 0.22, life: 0.12, after: 0.22, levels: 3 });
    }
    fx.flash(x, gy + 0.9, z, 2.8, 0.24);
    fx.ring(x, gy, z, 4.6, 0.55);
    fx.scorch(x, gy, z, 2.2, 7);
    fx.crawl(x, z, 6, 3.5);
    spark(x, gy + 0.4, z, 20, 10, 0.08);
    for (let i = 0; i < 3; i++) c.vfx.smoke.add(x + (Math.random() - 0.5) * 0.6, gy + 0.2, z + (Math.random() - 0.5) * 0.6, (Math.random() - 0.5) * 0.6, 0.9 + Math.random(), (Math.random() - 0.5) * 0.6, 0.8, 0.25 + Math.random() * 0.15, -0.4, 1.6, 2.2);
    arcFx(chains, from, false);
    if (cl) { cl.flash.value = 1.3; (cl.flashPos.value as THREE.Vector3).set(tx, top, tz); }
    c.vfx.shake = Math.max(c.vfx.shake, remote ? 0.08 : 0.22);
  };

  // ------------------------------------------------------------ rods

  const headOf = (r: Rod) => r.y + HEAD;
  const spawnRod = (id: number, owner: number, x: number, y: number, z: number, vx: number, vy: number, vz: number, flying: boolean) => {
    let artM = rodMeshes.find((m) => !rods.some((r) => r.art === m));
    if (!artM) { const old = rods.shift()!; hideRod(old); artM = old.art; }
    const r: Rod = { chg: 0, id, owner, x, y, z, vx, vy, vz, flying, t: 0, live: true, art: artM, humT: 0 };
    rods.push(r);
    artM.g.visible = true;
    if (!flying) landRod(r, x, y, z, 0, 0);
    return r;
  };
  const hideRod = (r: Rod) => { r.live = false; r.art.g.visible = false; r.art.disc.visible = false; };
  const removeRod = (r: Rod, show: boolean) => {
    if (show && !r.flying) { spark(r.x, headOf(r), r.z, 8, 4); fx.flash(r.x, headOf(r), r.z, 0.7, 0.14); }
    hideRod(r);
  };
  const landRod = (r: Rod, x: number, y: number, z: number, vx: number, vz: number) => {
    c.vfx.juice.hit(El.Lightning, x, y, z, 1.3); // juice.ts: flash, debris, decal, linger, shake
    r.flying = false; r.x = x; r.y = y; r.z = z;
    const l = Math.hypot(vx, vz);
    // lean back along the throw a little, like a stuck spear
    if (l > 0.1) { tiltAxis.set(vz / l, 0, -vx / l); q.setFromAxisAngle(tiltAxis, -0.22); } else q.identity();
    r.art.g.quaternion.copy(q);
    r.art.g.position.set(x, y, z);
    r.art.disc.visible = true;
    r.art.disc.position.set(x, y + 0.04, z);
    r.art.disc.scale.setScalar(ROD_DISC);
    // it hits the ground like a lightning strike: flash at the head, shock ring, arcs grounding out
    fx.flash(x, y + HEAD, z, 1.0, 0.18);
    fx.ring(x, y, z, 1.9, 0.4);
    fx.scorch(x, y, z, 0.8, 8);
    fx.crawl(x, z, 4, 1.6);
    for (let i = 0; i < 4; i++) { const a = Math.random() * Math.PI * 2; bolts.fork(x, y + HEAD, z, x + Math.cos(a) * 1.4, y + 0.05, z + Math.sin(a) * 1.4, { w: 0.04, branch: 0, jag: 0.25, levels: 3, life: 0.08, after: 0.14 }); }
    for (let i = 0; i < 5; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x, y + 0.1, z, Math.cos(a) * 2, 0.6, Math.sin(a) * 2, 0.6, 0.3, -0.2, 3, 1.5); }
    spark(x, y + 0.3, z, 10, 5);
  };

  const tickRods = (dt: number, targets: Target[] | null) => {
    for (const r of rods) {
      if (!r.live) continue;
      r.t += dt;
      if (r.flying) {
        r.vy -= 22 * dt;
        r.x += r.vx * dt; r.y += r.vy * dt; r.z += r.vz * dt;
        const sp = Math.hypot(r.vx, r.vy, r.vz) || 1;
        q.setFromUnitVectors(up, v.set(-r.vx / sp, -r.vy / sp, -r.vz / sp));
        r.art.g.quaternion.copy(q);
        // the rod's tip leads (local -y), so place the group so the tip is at the flight point
        r.art.g.position.set(r.x, r.y, r.z);
        if (r.t > 0.12) {
          // crackling trail behind the flying rod
          if (Math.random() < 0.6) spark(r.x, r.y, r.z, 1, 1.5, 0.05);
          bolts.line(r.x, r.y, r.z, r.x - r.vx * 0.045, r.y - r.vy * 0.045, r.z - r.vz * 0.045, 0.05, 0.18, 3, r.id & 0xffff, 0, 0.8);
        }
        const gy = c.groundY(r.x, r.z);
        if (gy < -50 || r.t > 2.5) { hideRod(r); continue; }
        let stuck = false;
        if (targets) for (const o of targets) {
          if ((o.x - r.x) ** 2 + (o.z - r.z) ** 2 < (o.r + 0.45) ** 2 && r.y > o.y - 0.3 && r.y < o.y + o.h + 0.3) {
            // stick at its feet
            const ox = r.x - o.x, oz = r.z - o.z, ol = Math.hypot(ox, oz) || 1;
            const x = o.x + (ox / ol) * (o.r + 0.2), z = o.z + (oz / ol) * (o.r + 0.2);
            c.dealt(o.id, 12, 2, r.x - r.vx, r.z - r.vz, o.x, o.y + o.h, o.z);
            landRod(r, x, c.groundY(x, z), z, r.vx, r.vz);
            stuck = true;
            break;
          }
        }
        if (!stuck && r.y <= gy) landRod(r, r.x, gy, r.z, r.vx, r.vz);
        if (!r.flying && targets) c.send('rodl', [r.id, r.x, r.y, r.z]);
        continue;
      }
      if (r.t > ROD_LIFE + (targets ? 0 : 0.5)) { removeRod(r, true); continue; }
      // the halo spins and bobs; the hum: little arcs jump between the prongs, the coil and the halo
      const hal = r.art.halo;
      hal.rotation.y += dt * 2.4;
      hal.position.y = 1.32 + Math.sin(r.t * 2.7) * 0.06;
      hal.rotation.x = Math.sin(r.t * 1.9) * 0.12;
      r.humT -= dt;
      if (r.humT <= 0) {
        r.humT = 0.07 + Math.random() * 0.2;
        const a = Math.random() * Math.PI * 2, h = headOf(r);
        if (Math.random() < 0.6) {
          // prong tip -> halo
          const b = a + (Math.random() - 0.5) * 1.5;
          bolts.fork(r.x + Math.cos(a) * 0.2, h + 0.15, r.z + Math.sin(a) * 0.2, r.x + Math.cos(b) * 0.3, r.y + hal.position.y, r.z + Math.sin(b) * 0.3, { w: 0.026, branch: 0, jag: 0.3, levels: 2, life: 0.06, after: 0.06 });
        } else {
          // a stray arc licking off into the air
          bolts.fork(r.x, h + 0.05, r.z, r.x + Math.cos(a) * 0.7, h - 0.3 + Math.random() * 0.9, r.z + Math.sin(a) * 0.7, { w: 0.022, branch: 0, jag: 0.32, levels: 3, life: 0.05, after: 0.07 });
        }
        if (Math.random() < 0.3) spark(r.x, h, r.z, 1, 2, 0.04);
      }
      // Static Charge: my rods fill up (they crackle harder and harder), then let it all go in a nova
      if (targets && r.owner === me && c.hasMod('lightning.static_charge')) {
        r.chg += dt / 3;
        const h = headOf(r);
        if (Math.random() < dt * (4 + r.chg * 30)) bolts.fork(r.x, h, r.z, r.x + (Math.random() - 0.5) * 2 * r.chg, h + (Math.random() - 0.3) * 1.5, r.z + (Math.random() - 0.5) * 2 * r.chg, CRACKLE);
        if (r.chg >= 1) { r.chg = 0; nova(r, targets); }
      }
      const fade = r.t > ROD_LIFE - 1 ? 0.5 + 0.5 * Math.sin(r.t * 30) : 1;
      r.art.disc.scale.setScalar(ROD_DISC * (0.85 + 0.15 * fade));
    }
    for (let i = rods.length - 1; i >= 0; i--) if (!rods[i].live) rods.splice(i, 1);
  };

  /** Tripwires and triangle fields (drawn on every screen; damage only for my own rods). */
  let wireT = 0, fieldT = 0;
  const owners: number[] = [];
  const group: Rod[] = [];
  const tri: Rod[] = [];
  const inTri = (px: number, pz: number, a: Rod, b: Rod, d: Rod) => {
    const s1 = (b.x - a.x) * (pz - a.z) - (b.z - a.z) * (px - a.x);
    const s2 = (d.x - b.x) * (pz - b.z) - (d.z - b.z) * (px - b.x);
    const s3 = (a.x - d.x) * (pz - d.z) - (a.z - d.z) * (px - d.x);
    return (s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0);
  };
  const tickWires = (dt: number, targets: Target[] | null) => {
    owners.length = 0;
    for (const r of rods) if (r.live && !r.flying && !owners.includes(r.owner)) owners.push(r.owner);
    const live = targets !== null;
    if (live) { wireT -= dt; fieldT -= dt; }
    const wireTick = live && wireT <= 0, fieldTick = live && fieldT <= 0;
    if (wireTick) wireT = 0.25;
    if (fieldTick) fieldT = 0.5;
    let fi = 0;
    for (const ow of owners) {
      group.length = 0;
      for (const r of rods) if (r.live && !r.flying && r.owner === ow) group.push(r);
      const mine = live && ow === me;
      for (let i = 0; i < group.length; i++) for (let j = i + 1; j < group.length; j++) {
        const a = group[i], b = group[j];
        if ((a.x - b.x) ** 2 + (a.z - b.z) ** 2 > ROD_PAIR * ROD_PAIR) continue;
        // buzzing tripwire: a taut main strand, a looser one that sways, and a jumper from the halo
        const key = (a.id ^ b.id) & 0xffff;
        bolts.line(a.x, a.y + WIRE, a.z, b.x, b.y + WIRE, b.z, 0.05, 0.035, 5, key, 0.005);
        bolts.line(a.x, a.y + WIRE, a.z, b.x, b.y + WIRE, b.z, 0.022, 0.08, 4, key + 1, 0.014, 0.7);
        if (Math.random() < 0.35) bolts.line(a.x, headOf(a) - 0.4, a.z, b.x, b.y + WIRE, b.z, 0.016, 0.09, 4, key + 2, 0, 0.6);
        if (Math.random() < dt * 4) { const k = Math.random(); spark(a.x + (b.x - a.x) * k, a.y + WIRE + (b.y - a.y) * k, a.z + (b.z - a.z) * k, 2, 3, 0.04); }
        if (mine && wireTick && targets) {
          for (const o of c.inLine(a.x, a.z, b.x, b.z, 1.0)) {
            if (Math.abs(o.y - (a.y + b.y) * 0.5) > 2.5) continue;
            c.dealt(o.id, 9, 1, o.x, o.z, o.x, o.y + o.h, o.z);
            spark(o.x, o.y + 1, o.z, 5, 5);
          }
        }
      }
      // triangle field: three rods all within pairing range
      if (group.length >= 3 && fi < fields.length) {
        tri.length = 0; tri.push(group[group.length - 3], group[group.length - 2], group[group.length - 1]);
        const [a, b, d] = tri;
        const ok = (a.x - b.x) ** 2 + (a.z - b.z) ** 2 <= ROD_PAIR ** 2 && (b.x - d.x) ** 2 + (b.z - d.z) ** 2 <= ROD_PAIR ** 2 && (a.x - d.x) ** 2 + (a.z - d.z) ** 2 <= ROD_PAIR ** 2;
        if (ok) {
          const f = fields[fi++];
          f.pos.setXYZ(0, a.x, a.y + 0.07, a.z); f.pos.setXYZ(1, b.x, b.y + 0.07, b.z); f.pos.setXYZ(2, d.x, d.y + 0.07, d.z);
          f.pos.needsUpdate = true;
          f.mesh.visible = true;
          if (Math.random() < dt * 6) {
            const u = Math.random(), w = Math.random() * (1 - u);
            const px = a.x + (b.x - a.x) * u + (d.x - a.x) * w, pz = a.z + (b.z - a.z) * u + (d.z - a.z) * w;
            const pk = [a, b, d][Math.floor(Math.random() * 3)];
            bolts.fork(pk.x, pk.y + 0.1, pk.z, px, c.groundY(px, pz) + 0.06, pz, { w: 0.035, branch: 1, jag: 0.2, levels: 3, life: 0.07, after: 0.1 });
          }
          if (mine && fieldTick && targets) for (const o of targets) if (inTri(o.x, o.z, a, b, d) && Math.abs(o.y - a.y) < 3) { c.dealt(o.id, 10, 0, o.x, o.z, o.x, o.y + o.h, o.z); spark(o.x, o.y + 0.3, o.z, 4, 4); }
        }
      }
    }
    for (let i = fi; i < fields.length; i++) fields[i].mesh.visible = false;
  };

  // ------------------------------------------------------------ remote tethers
  const remoteTethers = new Map<number, RemoteTether>();
  const tetherFx = (ax: number, ay: number, az: number, bx: number, by: number, bz: number, ramp: number, key: number) => {
    // a living arc: the main strand writhes like a snake and thickens as the current ramps;
    // extra strands join at higher ramp; bright sparks crawl down it towards the target
    const len = Math.hypot(bx - ax, by - ay, bz - az);
    const lv = len > 8 ? 5 : 4;
    bolts.line(ax, ay, az, bx, by, bz, 0.05 + 0.06 * ramp, 0.07, lv, key, 0.018, 1 + ramp * 0.3);
    bolts.line(ax, ay, az, bx, by, bz, 0.022 + 0.012 * ramp, 0.13, lv, key + 1, 0.035, 0.7, ramp > 0.6 ? 1 : 0);
    if (ramp > 0.45) bolts.line(ax, ay, az, bx, by, bz, 0.018, 0.17, lv - 1, key + 2, 0.05, 0.55);
    const T = bolts.time;
    for (let k = 0; k < 3; k++) {
      const s = (T * (1.6 + ramp) + k / 3) % 1, s2 = Math.min(1, s + 0.05);
      const wob = Math.sin(T * 13 + k * 2.1) * 0.02 * len * Math.sin(Math.PI * s);
      bolts.line(ax + (bx - ax) * s + wob, ay + (by - ay) * s, az + (bz - az) * s - wob, ax + (bx - ax) * s2 + wob, ay + (by - ay) * s2, az + (bz - az) * s2 - wob, 0.06, 0.2, 1, key + 3 + k, 0, 1.0);
    }
    if (Math.random() < 0.5) spark(bx, by, bz, 1 + Math.floor(ramp * 3), 5, 0.06);
    if (Math.random() < 0.15 + ramp * 0.2) fx.flash(bx, by, bz, 0.5 + ramp * 0.5, 0.1, 0.6 + ramp * 0.4);
  };

  // ------------------------------------------------------------ local state
  let holdT = 0;
  // ---- STATIC
  let stat = 0, statAt = -9, superT = 0;
  const res: KitRes = { v: 0, label: 'STATIC', state: 0, hand: 0 };
  const cds = new ComboCds();
  const addStatic = (k: number) => {
    const was = stat;
    stat = Math.min(1, stat + k); statAt = clock;
    if (was < 1 && stat >= 1) { crackle(0.12); const p = c.body.pos; fx.flash(p.x, p.y + 1.2, p.z, 1.4, 0.2, 1.2); spark(p.x, p.y + 1.2, p.z, 18, 8); }
  };
  /** Supercharged: sparks crawl over the hands and body (drawn for teammates too). */
  const superFx = (x: number, y: number, z: number, hx: number, hy: number, hz: number) => {
    spark(hx, hy, hz, 4, 4, 0.05);
    for (let i = 0; i < 2; i++) {
      const a = Math.random() * Math.PI * 2, b = a + 1.5 + Math.random() * 2;
      bolts.fork(x + Math.cos(a) * 0.45, y + 0.3 + Math.random() * 1.4, z + Math.sin(a) * 0.45, x + Math.cos(b) * 0.5, y + 0.3 + Math.random() * 1.4, z + Math.sin(b) * 0.5, CRACKLE);
    }
    bolts.fork(hx, hy, hz, hx + (Math.random() - 0.5) * 0.8, hy - 0.3 - Math.random() * 0.5, hz + (Math.random() - 0.5) * 0.8, CRACKLE);
  };
  /** The supercharged blink lands: chain lightning to the nearest foes around you. */
  const superBurst = (x: number, y: number, z: number, targets: Target[]) => {
    hit.clear(); msg.length = 0;
    msg.push(x, y, z);
    for (let n = 0; n < SUPER_N; n++) {
      const o = nearest(targets, x, y + 1, z, SUPER_R * c.stats.size);
      if (!o) break;
      hit.add(o.id);
      c.dealt(o.id, SUPER_DMG, 3, x, z, o.x, o.y + o.h, o.z, 2);
      pushPair(x, y + HEAD, z, o.x, o.y + o.h * 0.6, o.z);
    }
    novaFx(msg);
    c.send('nova', msg);
    crackle(0.16);
    c.zone('shock', x, z, 3, 1.5, y);
    c.vfx.shake = Math.max(c.vfx.shake, 0.3);
    stat = 0;
  };
  let rodCh = BLINK_CHARGES, rodT = 0;
  let teth: { id: number; ramp: number; tick: number; lost: number; x: number; y: number; z: number; sendT: number } | null = null;
  let sky: { x: number; y: number; z: number; next: number; left: number } | null = null;

  const dist2Seg = (px: number, py: number, pz: number, ax: number, ay: number, az: number, bx: number, by: number, bz: number) => {
    const vx = bx - ax, vy = by - ay, vz = bz - az, l2 = vx * vx + vy * vy + vz * vz || 1;
    const k = Math.max(0, Math.min(1, ((px - ax) * vx + (py - ay) * vy + (pz - az) * vz) / l2));
    return (px - ax - vx * k) ** 2 + (py - ay - vy * k) ** 2 + (pz - az - vz * k) ** 2;
  };
  const nearest = (targets: Target[], x: number, y: number, z: number, maxD: number): Target | null => {
    let best: Target | null = null, bd = maxD * maxD;
    for (const o of targets) {
      if (hit.has(o.id)) continue;
      const d = (o.x - x) ** 2 + (o.y + o.h * 0.5 - y) ** 2 + (o.z - z) ** 2;
      if (d < bd) { bd = d; best = o; }
    }
    return best;
  };
  const pushPair = (ax: number, ay: number, az: number, bx: number, by: number, bz: number) => { msg.push(ax, ay, az, bx, by, bz); };

  /** Chain from `o` to up to `n` more enemies within `r`. */
  const chain = (targets: Target[], o: Target, n: number, r: number, dmg: number) => {
    let cur = o;
    for (let k = 0; k < n; k++) {
      const nx = nearest(targets, cur.x, cur.y + cur.h * 0.5, cur.z, r);
      if (!nx) break;
      hit.add(nx.id);
      c.dealt(nx.id, dmg, 0, cur.x, cur.z, nx.x, nx.y + nx.h * 0.6, nx.z);
      pushPair(cur.x, cur.y + cur.h * 0.6, cur.z, nx.x, nx.y + nx.h * 0.6, nx.z);
      cur = nx;
    }
  };

  const nearWater = (x: number, z: number) => {
    if (c.wet(x, z) || c.zoneAt(x, z, ['water', 'charged'])) return true;
    for (let i = 0; i < 4; i++) { const a = (i / 4) * Math.PI * 2; if (c.zoneAt(x + Math.cos(a) * 1.6, z + Math.sin(a) * 1.6, ['water', 'charged'])) return true; }
    return false;
  };

  const arc = (aim: Aim) => {
    const targets = c.foes.targets();
    hit.clear(); msg.length = 0;
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    // precise: the bolt lands on the foe the crosshair is really over (hit volumes; its weak point crits)
    const ah = c.aimRay(aim, ARC_RANGE, ARC_PAD, 1);
    const t = ah ? ah.o : null, crit = ah ? ah.crit : null;
    let ex: number, ey: number, ez: number;
    const dmg = c.info.basic.dmg * ARC_DMG;
    if (ah) { ex = ah.x; ey = ah.y; ez = ah.z; }
    else if (l <= ARC_RANGE) { ex = aim.ax; ey = aim.ay; ez = aim.az; }
    else { ex = aim.hx + dx * ARC_RANGE; ey = aim.hy + dy * ARC_RANGE; ez = aim.hz + dz * ARC_RANGE; }
    pushPair(aim.hx, aim.hy, aim.hz, ex, ey, ez);
    if (t) {
      hit.add(t.id);
      c.dealt(t.id, dmg, 0.5, aim.px, aim.pz, ex, ey, ez, 0, crit);
      const extra = stat >= STATIC_MID ? 1 : 0;
      if (c.hasMod('lightning.overclock')) chain(targets, t, 4 + extra, 9, dmg * 0.55);
      else chain(targets, t, 2 + extra, 7, dmg * 0.7);
    } else if (l <= ARC_RANGE) {
      const gy = c.groundY(ex, ez);
      if (gy > -50 && ey - gy < 0.7 && nearWater(ex, ez)) c.zone('shock', ex, ez, 1.6, 1.2, gy);
    }
    // rods in the path re-fire at the nearest enemy
    for (const r of rods) {
      if (!r.live || r.flying || r.owner !== me) continue;
      const h = headOf(r);
      if (dist2Seg(r.x, h, r.z, aim.hx, aim.hy, aim.hz, ex, ey, ez) > 9) continue;
      const o = nearest(targets, r.x, h, r.z, 12);
      if (!o) continue;
      hit.add(o.id);
      c.dealt(o.id, dmg, 0.5, r.x, r.z, o.x, o.y + o.h * 0.6, o.z);
      pushPair(r.x, h, r.z, o.x, o.y + o.h * 0.6, o.z);
      fx.flash(r.x, h, r.z, 0.9, 0.14);
    }
    arcFx(msg);
    c.send('arc', msg);
    if (hit.size) addStatic(0.035 + 0.02 * (hit.size - 1));
  };

  const endTether = () => {
    if (!teth) return;
    teth = null;
    c.charge = 0;
    c.send('tx', [me]);
  };

  const tickTether = (dt: number, aim: Aim, targets: Target[]) => {
    const tt = teth;
    if (!tt) return;
    let o = targets.find((q2) => q2.id === tt.id) ?? null;
    if (!o) {
      // it died (or vanished). Jumping Tether hops to the nearest enemy.
      hit.clear();
      const nx = c.stats.evo3 ? nearest(targets, tt.x, tt.y, tt.z, 10) : null;
      if (!nx) { fx.flash(tt.x, tt.y, tt.z, 1.1, 0.18); spark(tt.x, tt.y, tt.z, 14, 7); endTether(); return; }
      msg.length = 0; pushPair(tt.x, tt.y, tt.z, nx.x, nx.y + nx.h * 0.6, nx.z);
      arcFx(msg); c.send('arc', msg);
      tt.id = nx.id; tt.lost = 0;
      o = nx;
    }
    const ex = o.x, ey = o.y + o.h * 0.6, ez = o.z;
    tt.x = ex; tt.y = ey; tt.z = ez;
    // range and line checks
    const d = Math.hypot(ex - aim.hx, ey - aim.hy, ez - aim.hz);
    if (d > TETHER_RANGE) { endTether(); return; }
    // tracking: the crosshair has to stay on the foe (its hit volume, a little slack). Off it, the current stops
    // feeding; off it for TETHER_LOST, it snaps. On its weak point the beam burns hotter (a crit tick).
    const on = c.aimRay(aim, TETHER_RANGE, TETHER_PAD, TETHER_CRIT);
    const onIt = on !== null && on.o.id === o.id;
    if (!onIt) { tt.lost += dt; if (tt.lost > TETHER_LOST) { endTether(); return; } } else tt.lost = 0;
    if (onIt) tt.ramp = Math.min(1, tt.ramp + dt / 2);
    c.charge = tt.ramp;
    tt.tick -= dt;
    if (tt.tick <= 0 && onIt) {
      tt.tick = 0.2;
      c.dealt(o.id, TETHER_DMG0 + TETHER_DMG1 * tt.ramp, 0, aim.px, aim.pz, on.x, on.y, on.z, 0, on.crit);
      addStatic(0.012 + 0.018 * tt.ramp);
    }
    tetherFx(aim.hx, aim.hy, aim.hz, ex, ey, ez, tt.ramp, me * 8);
    tt.sendT -= dt;
    if (tt.sendT <= 0) { tt.sendT = 0.066; c.send('teth', [me, aim.hx, aim.hy, aim.hz, ex, ey, ez, tt.ramp]); }
  };

  const throwRod = (aim: Aim) => {
    const maxRods = c.stats.evo1 ? 3 : 2;
    let mineCount = 0;
    for (const r of rods) if (r.live && r.owner === me) mineCount++;
    while (mineCount >= maxRods) {
      const old = rods.find((r) => r.live && r.owner === me);
      if (!old) break;
      removeRod(old, true); c.send('rodx', [old.id]); mineCount--;
    }
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    const sp = 26, lift = Math.min(0.35, (Math.min(l, 40) / sp) * 22 * 0.5 / sp);
    const id = (Math.random() * 1e9) | 0;
    spawnRod(id, me, aim.hx, aim.hy, aim.hz, dx * sp, (dy + lift) * sp, dz * sp, true);
    fx.flash(aim.hx, aim.hy, aim.hz, 0.3, 0.1, 0.6);
    c.send('rod', [id, me, aim.hx, aim.hy, aim.hz, dx * sp, (dy + lift) * sp, dz * sp, 1]);
  };

  const placeRod = (x: number, y: number, z: number) => {
    const maxRods = c.stats.evo1 ? 3 : 2;
    let mineCount = 0;
    for (const r of rods) if (r.live && r.owner === me) mineCount++;
    if (mineCount >= maxRods) { const old = rods.find((r) => r.live && r.owner === me); if (old) { removeRod(old, true); c.send('rodx', [old.id]); } }
    const id = (Math.random() * 1e9) | 0;
    spawnRod(id, me, x, y, z, 0, 0, 0, false);
    c.send('rod', [id, me, x, y, z, 0, 0, 0, 0]);
  };

  const blink = () => {
    const b = c.body, p = b.pos, look = b.look(v);
    let lx = look.x, lz = look.z;
    const ll = Math.hypot(lx, lz) || 1; lx /= ll; lz /= ll;
    const sx = p.x, sy = p.y, sz = p.z;
    let best: Rod | null = null, bc = COS30;
    for (const r of rods) {
      if (!r.live || r.flying || r.owner !== me) continue;
      const dx = r.x - sx, dz = r.z - sz, d = Math.hypot(dx, dz);
      if (d > BLINK * 2 || d < 1.2) continue;
      const cs = (dx * lx + dz * lz) / d;
      if (cs > bc) { bc = cs; best = r; }
    }
    if (!c.useCharge()) return;
    c.verb('move');
    // Ledge Blink (kits/climb.ts): aiming over a ledge in range snaps you up onto it (any face)
    const ledge = best ? null : ledgeBlinkTarget(c);
    // in the air the blink runs along the ground under you (so it stays on the island) and keeps your height
    const air = !ledge && !b.grounded, gy0 = c.groundY(sx, sz), lift = air && gy0 > -50 ? sy - gy0 : 0;
    if (lift) p.y = gy0;
    const phase = c.hasMod('lightning.phase_step') ? 1.4 : 1;
    let end: { x: number; y: number; z: number };
    if (best) {
      const dx = best.x - sx, dz = best.z - sz, d = Math.hypot(dx, dz);
      const k = (d - 0.8) / d;
      end = c.io.blink(dx * k, dz * k);
      c.charges = Math.min(BLINK_CHARGES, c.charges + 0.5);
      fx.flash(best.x, headOf(best), best.z, 1.2, 0.18);
      surgeAt = clock; surgeRod = best; surgeCue = false;
    } else if (ledge) {
      p.set(ledge.x, ledge.y + 0.02, ledge.z); b.vel.set(b.vel.x * 0.3, 0, b.vel.z * 0.3);
      end = ledge;
    } else end = c.io.blink(lx * BLINK * c.stats.size * phase, lz * BLINK * c.stats.size * phase);
    if (lift) { p.y += lift; end.y += lift; }
    if (air) { airBlinks++; fallAt = -9; if (airBlinks === 2) { fallAt = clock; if (cds.ok(c, 'lightning.thunderfall')) handCue(end.x, end.y + 1.2, end.z); } }
    if (phase > 1) { const g1 = c.groundY(sx, sz), g2 = c.groundY(end.x, end.z); startWire(sx, (g1 > -50 ? g1 : sy) + 0.35, sz, end.x, (g2 > -50 ? g2 : end.y) + 0.35, end.z, true); c.send('pw', [sx, (g1 > -50 ? g1 : sy) + 0.35, sz, end.x, (g2 > -50 ? g2 : end.y) + 0.35, end.z]); }
    if (c.stats.evo2) { const gy = c.groundY(sx, sz); if (gy > -50) placeRod(sx, gy, sz); }
    const charged = stat >= STATIC_MID;
    let through = 0;
    for (const o of c.inLine(sx, sz, end.x, end.z, 2.4)) if (Math.abs(o.y - sy) < 3) { c.dealt(o.id, charged ? 28 : 18, 2, sx, sz, o.x, o.y + o.h, o.z); through++; }
    blinkFx(sx, sy, sz, end.x, end.y, end.z);
    c.send('blink', [sx, sy, sz, end.x, end.y, end.z]);
    if (stat >= 1) {
      const gy = c.groundY(end.x, end.z);
      superBurst(end.x, gy > -50 ? gy : end.y, end.z, c.foes.targets());
    } else {
      if (charged) { const g1 = c.groundY(sx, sz), g2 = c.groundY(end.x, end.z); if (g1 > -50) c.zone('shock', sx, sz, 1.6, 1.5, g1); if (g2 > -50) c.zone('shock', end.x, end.z, 1.8, 1.5, g2); }
      if (through) addStatic(0.03 * through);
    }
    c.vfx.shake = Math.max(c.vfx.shake, 0.08);
  };

  const skyStrike = (targets: Target[]) => {
    const s = sky!;
    const inside = targets.filter((o) => (o.x - s.x) ** 2 + (o.z - s.z) ** 2 < SKY_R * SKY_R && Math.abs(o.y - s.y) < 6);
    let x: number, z: number;
    const o = inside.length ? inside[Math.floor(Math.random() * inside.length)] : null;
    if (o) { x = o.x; z = o.z; } else { const a = Math.random() * Math.PI * 2, d = Math.sqrt(Math.random()) * SKY_R * 0.9; x = s.x + Math.cos(a) * d; z = s.z + Math.sin(a) * d; }
    let gy = c.groundY(x, z);
    if (gy < -50) gy = s.y;
    hit.clear(); msg.length = 0;
    msg.push(x, gy, z);
    const dmg = c.info.ult.dmg;
    for (const t of targets) if ((t.x - x) ** 2 + (t.z - z) ** 2 < (2.6 + t.r) ** 2 && Math.abs(t.y - gy) < 4) { hit.add(t.id); c.dealt(t.id, dmg, 3, x, z, t.x, t.y + t.h, t.z, 2); }
    if (o) chain(targets, o, 2, 9, dmg * 0.5);
    c.zone('shock', x, z, 2.2, 1.6, gy);
    strikeFx(x, gy, z, msg, 3);
    c.send('skyb', msg);
    if (c.hasMod('lightning.capacitor')) { addNode(x, gy, z, true); c.send('cap', [x, gy, z]); }
  };

  // ------------------------------------------------------------ transformers
  /** Capacitor: charged nodes left by Skyfall; an enemy stepping near one calls down another strike. */
  const nodes = Array.from({ length: 10 }, () => ({ on: false, mine: false, x: 0, y: 0, z: 0, t: 0 }));
  function addNode(x: number, y: number, z: number, mine: boolean): void {
    const n = nodes.find((q) => !q.on) ?? nodes[0];
    n.on = true; n.mine = mine; n.x = x; n.y = y; n.z = z; n.t = 6;
  }
  const tickNodes = (dt: number, targets: Target[] | null) => {
    for (const n of nodes) {
      if (!n.on) continue;
      n.t -= dt;
      if (n.t <= 0) { n.on = false; continue; }
      if (Math.random() < dt * 9) spark(n.x, n.y + 0.25, n.z, 2, 3, 0.05);
      if (Math.random() < dt * 3) fx.flash(n.x, n.y + 0.3, n.z, 0.5, 0.08, 0.5);
      if (!n.mine || !targets) continue;
      for (const o of targets) {
        if ((o.x - n.x) ** 2 + (o.z - n.z) ** 2 > (2.4 + o.r) ** 2 || Math.abs(o.y - n.y) > 3) continue;
        n.on = false;
        c.strike(n.x, n.z, 3, 40);
        c.send('capx', [n.x, n.z]);
        break;
      }
    }
  };
  /** Magnet Rods: every second each of my rods pulls the enemies around it in with arcs. */
  let magT = 0;
  const tickMagnets = (dt: number, targets: Target[]) => {
    if (!c.hasMod('lightning.magnet_rods') || (magT -= dt) > 0) return;
    magT = 1;
    hit.clear(); msg.length = 0;
    for (const r of rods) {
      if (!r.live || r.flying || r.owner !== me) continue;
      const h = headOf(r);
      for (const o of targets) {
        const dx = o.x - r.x, dz = o.z - r.z, d = Math.hypot(dx, dz);
        if (d > 7.5 || d < 1.4 || Math.abs(o.y - r.y) > 4) continue;
        c.dealt(o.id, 6, 7, o.x + (dx / d) * 2, o.z + (dz / d) * 2, o.x, o.y + o.h * 0.6, o.z);
        pushPair(r.x, h, r.z, o.x, o.y + o.h * 0.6, o.z);
      }
    }
    if (msg.length) { arcFx(msg, 0, false); c.send('arc', msg); }
  };

  // ------------------------------------------------------------ combos
  let clock = 0, surgeAt = -9, fallAt = -9, airBlinks = 0, tfPending = false, cPrev = false, surgeCue = false, ricCue = false, cueGlow = 0;
  let surgeRod: Rod | null = null;
  const handCue = (x: number, y: number, z: number) => { spark(x, y, z, 14, 6, 0.06); fx.flash(x, y, z, 0.8, 0.14, 1.1); cue(1320); cueGlow = 0.35; };
  // JOLT bookkeeping per foe
  const jolts = new Map<number, { n: number; last: number; ready: number }>();
  let jolting = false;
  const BIG: { w: number; branch: number; jag: number; life: number; after: number; restrike: number; levels: number; inten: number } = { w: 0.42, branch: 3, jag: 0.09, life: 0.22, after: 0.55, restrike: 0.05, levels: 6, inten: 1.5 };
  const THIN = { w: 0.07, branch: 2, jag: 0.16, life: 0.12, after: 0.3, levels: 5, inten: 0.9 };

  /** Heavy, long-lived bolts for combo chains (pairs from index `from`), with a flash and a ring on each foe. */
  const HEAVY = { w: 0.2, branch: 2, jag: 0.12, life: 0.3, after: 0.45, restrike: 0.05, levels: 5, inten: 1.3 };
  const heavyArcs = (d: number[], from: number) => {
    for (let i = from; i + 5 < d.length; i += 6) {
      bolts.fork(d[i], d[i + 1], d[i + 2], d[i + 3], d[i + 4], d[i + 5], HEAVY);
      bolts.fork(d[i], d[i + 1], d[i + 2], d[i + 3], d[i + 4], d[i + 5], THIN);
      fx.flash(d[i + 3], d[i + 4], d[i + 5], 1.3, 0.22);
      const gy = c.groundY(d[i + 3], d[i + 5]);
      fx.ring(d[i + 3], gy > -50 ? gy : d[i + 4] - 1, d[i + 5], 1.8, 0.35);
      spark(d[i + 3], d[i + 4], d[i + 5], 12, 8);
    }
  };
  /** Arc Ricochet: the stored current jumping foe to foe. */
  const ricFx = (d: number[]) => heavyArcs(d, 0);
  const ricochet = (targets: Target[]) => {
    const tt = teth!;
    const o = targets.find((q2) => q2.id === tt.id);
    if (!o) { blink(); return; }
    if (!c.useCharge()) return;
    c.verb('move');
    const b = c.body, p = b.pos, sx = p.x, sy = p.y, sz = p.z;
    let dx = o.x - sx, dz = o.z - sz;
    const d = Math.hypot(dx, dz) || 1; dx /= d; dz /= d;
    const air = !b.grounded, gy0 = c.groundY(sx, sz), lift = air && gy0 > -50 ? sy - gy0 : 0;
    if (lift) p.y = gy0;
    const end = c.io.blink(dx * (d + 4.5), dz * (d + 4.5));
    if (lift) { p.y += lift; end.y += lift; }
    const ramp = tt.ramp;
    hit.clear(); msg.length = 0;
    hit.add(o.id);
    pushPair(sx, sy + 1.2, sz, o.x, o.y + o.h * 0.6, o.z);
    c.dealt(o.id, 28 + 36 * ramp, 4, sx, sz, o.x, o.y + o.h, o.z, 3);
    // the current stored in the tether jumps on, foe to foe
    chain(targets, o, 4, 10, 18 + 14 * ramp);
    cds.start('lightning.ricochet');
    blinkFx(sx, sy, sz, end.x, end.y, end.z);
    c.send('blink', [sx, sy, sz, end.x, end.y, end.z]);
    ricFx(msg);
    c.send('ric', msg);
    endTether();
    holdT = -9; // the held LMB does not re-latch until you press it again
    c.vfx.shake = Math.max(c.vfx.shake, 0.3);
    c.combo('lightning.ricochet');
  };

  /** Rod Surge: a bolt from the sky into the rod, and the rod lashes out at everything around it. */
  const surgeFx = (d: number[]) => {
    c.vfx.juice.hit(El.Lightning, d[0], d[1], d[2], 3.2); // juice.ts: flash, debris, decal, linger, shake
    const x = d[0], y = d[1], z = d[2], h = y + HEAD;
    bolts.fork(x + 1.5, y + 18, z - 1, x, h, z, BIG);
    bolts.fork(x - 1, y + 18, z + 1.2, x, h, z, THIN);
    fx.flash(x, h, z, 2.6, 0.26, 1.4);
    fx.ring(x, y, z, 5, 0.35, 0.7);
    fx.ring(x, y, z, 4, 0.3, 0.8);
    fx.scorch(x, y, z, 2.4, 7);
    fx.crawl(x, z, 12, 6);
    spark(x, h, z, 26, 11, 0.08);
    heavyArcs(d, 3);
  };
  const rodSurge = (r: Rod, targets: Target[]) => {
    const h = headOf(r);
    hit.clear(); msg.length = 0;
    msg.push(r.x, r.y, r.z);
    let n = 0;
    for (const o of targets) {
      if (n >= 8 || (o.x - r.x) ** 2 + (o.z - r.z) ** 2 > 64 || Math.abs(o.y - r.y) > 5) continue;
      n++;
      c.dealt(o.id, 40, 3, r.x, r.z, o.x, o.y + o.h, o.z, 2);
      pushPair(r.x, h, r.z, o.x, o.y + o.h * 0.6, o.z);
    }
    c.zone('shock', r.x, r.z, 3.2, 2, r.y);
    surgeFx(msg);
    c.send('surge', msg);
    removeRod(r, true); c.send('rodx', [r.id]);
    surgeAt = -9; surgeRod = null;
    cds.start('lightning.rod_surge');
    c.vfx.shake = Math.max(c.vfx.shake, 0.35);
    c.combo('lightning.rod_surge');
  };

  /** Thunderfall: you land inside a lightning strike: a column from the sky, the ground split by arcs. */
  const fallFx = (x: number, y: number, z: number, r: number) => {
    c.vfx.juice.hit(El.Lightning, x, y, z, r); // juice.ts: flash, debris, decal, linger, shake
    bolts.fork(x + 1, y + 22, z - 0.5, x, y, z, BIG);
    bolts.fork(x - 1.5, y + 22, z + 1, x + 0.3, y, z, THIN);
    bolts.fork(x + 0.5, y + 22, z + 1.5, x - 0.3, y, z, THIN);
    fx.flash(x, y + 1.5, z, 3.4, 0.3, 1.5);
    fx.ring(x, y, z, r * 0.9, 0.45, 0.7);
    fx.ring(x, y, z, r * 0.7, 0.35, 0.8);
    fx.scorch(x, y, z, r * 0.6, 8);
    fx.crawl(x, z, 14, r);
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * Math.PI * 2 + Math.random() * 0.3, d = r * (0.8 + Math.random() * 0.4);
      const ex = x + Math.cos(a) * d, ez = z + Math.sin(a) * d, gy = c.groundY(ex, ez);
      bolts.fork(x, y + 0.15, z, ex, (gy > -50 ? gy : y) + 0.08, ez, { w: 0.06, branch: 1, jag: 0.2, life: 0.14, after: 0.25, levels: 4 });
    }
    for (let i = 0; i < 6; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * r * 0.4, y + 0.1, z + Math.sin(a) * r * 0.4, Math.cos(a) * r, 0.4, Math.sin(a) * r, 0.6, 0.4, -0.2, 3, 1.5); }
    spark(x, y + 0.5, z, 30, 12);
  };

  /** Thunderfall lands: a column from the sky and a 7 m ring of arcs. */
  function thunderfall(x: number, y: number, z: number, fall: number): void {
    tfPending = false; fallAt = -9;
    if (!cds.ok(c, 'lightning.thunderfall')) return;
    cds.start('lightning.thunderfall');
    const r = 7 * c.stats.size;
    fallFx(x, y, z, r);
    c.send('tfall', [x, y, z, r]);
    c.area(x, z, r, 60 + 15 * slamK(fall), 8, y, 5);
    addStatic(0.15);
    c.zone('shock', x, z, r * 0.75, 3, y);
    c.vfx.shake = Math.max(c.vfx.shake, 0.6);
    c.combo('lightning.thunderfall');
  }

  /** Phase Step: a live wire left along the blink, crackling and biting what crosses it. */
  const wires: Wire[] = [0, 1, 2].map(() => ({ on: false, ax: 0, ay: 0, az: 0, bx: 0, by: 0, bz: 0, t: 0, drawT: 0, tick: 0, mine: false }));
  function startWire(ax: number, ay: number, az: number, bx: number, by: number, bz: number, mine: boolean): void {
    const w = wires.find((q) => !q.on) ?? wires[0];
    w.on = true; w.ax = ax; w.ay = ay; w.az = az; w.bx = bx; w.by = by; w.bz = bz; w.t = 1.6; w.drawT = 0; w.tick = 0.1; w.mine = mine;
  }
  const tickWiresPS = (dt: number, targets: Target[] | null) => {
    for (const w of wires) {
      if (!w.on) continue;
      w.t -= dt;
      if (w.t <= 0) { w.on = false; continue; }
      if ((w.drawT -= dt) <= 0) {
        w.drawT = 0.09;
        WIRE_OPTS.inten = Math.min(1, w.t);
        bolts.fork(w.ax, w.ay, w.az, w.bx, w.by, w.bz, WIRE_OPTS);
        spark(w.ax + (w.bx - w.ax) * Math.random(), w.ay, w.az + (w.bz - w.az) * Math.random(), 2, 3, 0.05);
      }
      if (w.mine && targets && (w.tick -= dt) <= 0) {
        w.tick = 0.3;
        for (const o of c.inLine(w.ax, w.az, w.bx, w.bz, 1.6)) if (Math.abs(o.y - w.ay) < 2.5) c.dealt(o.id, 12, 0, o.x, o.z, o.x, o.y + o.h, o.z);
      }
    }
  };

  /** Static Charge: the full rod lets go: arcs to everything near it and a shock ring. */
  const novaFx = (d: number[]) => {
    c.vfx.juice.hit(El.Lightning, d[0], d[1], d[2], 4); // juice.ts: flash, debris, decal, linger, shake
    const x = d[0], y = d[1], z = d[2];
    fx.flash(x, y + HEAD, z, 1.8, 0.2);
    fx.ring(x, y, z, 7, 0.45);
    fx.crawl(x, z, 8, 5);
    spark(x, y + HEAD, z, 16, 9);
    heavyArcs(d, 3);
  };
  function nova(r: Rod, targets: Target[]): void {
    const h = headOf(r);
    hit.clear(); msg.length = 0;
    msg.push(r.x, r.y, r.z);
    let n = 0;
    for (const o of targets) {
      if (n >= 6 || (o.x - r.x) ** 2 + (o.z - r.z) ** 2 > 49 || Math.abs(o.y - r.y) > 5) continue;
      n++;
      c.dealt(o.id, 30, 2, r.x, r.z, o.x, o.y + o.h, o.z);
      pushPair(r.x, h, r.z, o.x, o.y + o.h * 0.6, o.z);
    }
    novaFx(msg);
    c.send('nova', msg);
  }

  // ------------------------------------------------------------ the kit

  return {
    onHit(id, x, y, z) {
      if (remote || jolting) return;
      let j = jolts.get(id);
      if (!j) { if (jolts.size > 200) jolts.clear(); j = { n: 0, last: -9, ready: 0 }; jolts.set(id, j); }
      j.n = clock - j.last < JOLT_GAP ? j.n + 1 : 1;
      j.last = clock;
      if (j.n < JOLT_N || clock < j.ready) return;
      j.n = 0; j.ready = clock + JOLT_ICD;
      // JOLT: the current locks its muscles: a stagger from the host (it drops a wind-up), a crackle everyone sees
      const f = c.foes.foes.get(id);
      c.statusHit(id, El.Earth, f ? f.x : x, f ? f.z : z);
      jolting = true;
      c.dealt(id, JOLT_DMG, 0, x, z, x, y, z);
      jolting = false;
      statusFx(c).jolt(x, y, z, true);
      c.send('jlt', [x, y, z]);
    },
    resource() {
      res.v = stat; res.label = stat >= 1 ? 'SUPERCHARGED' : 'STATIC';
      res.state = stat >= 1 ? 1 : 0;
      res.hand = cueGlow > 0 ? 1 : stat >= STATIC_MID ? stat * 0.6 : 0;
      return res;
    },
    update(dt, inp: Input) {
      const targets = remote ? null : c.foes.targets();
      tickRods(dt, targets);
      tickWires(dt, targets);
      tickClouds(dt);
      tickWiresPS(dt, targets);
      tickNodes(dt, targets);
      if (remote || !targets) { fx.update(dt); bolts.update(dt); return; }
      tickMagnets(dt, targets);
      const aim = inp.aim;
      clock += dt;
      cds.tick(dt);
      // static bleeds away once you stop hitting things
      if (clock - statAt > STATIC_HOLD) stat = Math.max(0, stat - dt * STATIC_BLEED);
      if (stat >= 1 && (superT -= dt) <= 0) {
        superT = 0.07;
        const p = c.body.pos;
        superFx(p.x, p.y, p.z, aim.hx, aim.hy, aim.hz);
        c.send('sup', [p.x, p.y, p.z, aim.hx, aim.hy, aim.hz]);
      }
      // a ready Thunderfall lets C go off from low air blinks (player.ts slamCombo)
      (c.body as MoveBody & { slamCombo?: boolean }).slamCombo = clock - fallAt < FALL_WINDOW && cds.ok(c, 'lightning.thunderfall');

      cueGlow = Math.max(0, cueGlow - dt);
      // the tether is full: Blink now is an Arc Ricochet
      if (teth && teth.ramp >= 1 && !ricCue && cds.ok(c, 'lightning.ricochet')) { ricCue = true; handCue(aim.hx, aim.hy, aim.hz); }
      if (!teth) ricCue = false;
      // Thunderfall: count blinks in this airtime; C in the window after exactly two drives you down into the strike
      // (read here, not only from the slam, so it works from a low jump too)
      const cNow = held('slide'), cDown = cNow && !cPrev;
      cPrev = cNow;
      if (cDown && !tfPending && clock - fallAt < FALL_WINDOW && cds.ok(c, 'lightning.thunderfall')) {
        fallAt = -9;
        if (c.body.grounded) { const p = c.body.pos, g = c.groundY(p.x, p.z); thunderfall(p.x, g > -50 ? g : p.y, p.z, 0); }
        else { tfPending = true; c.body.vel.y = Math.min(c.body.vel.y, -30); c.body.vel.x *= 0.35; c.body.vel.z *= 0.35; }
      }
      if (c.body.grounded) {
        airBlinks = 0;
        if (tfPending) { const p = c.body.pos, g = c.groundY(p.x, p.z); thunderfall(p.x, g > -50 ? g : p.y, p.z, 0); }
      }
      // combo: blink onto your Rod, wait for its flash, then LMB = Rod Surge (instead of an Arc). Pressing before the flash spoils it.
      const surgeAge = clock - surgeAt;
      if (surgeRod && (!surgeRod.live || surgeAge > SURGE_CLOSE)) surgeRod = null;
      if (surgeRod && inp.fireDown && surgeAge < SURGE_OPEN) surgeRod = null;
      if (surgeRod && !surgeCue && surgeAge >= SURGE_OPEN && cds.ok(c, 'lightning.rod_surge')) { surgeCue = true; handCue(surgeRod.x, headOf(surgeRod), surgeRod.z); handCue(aim.hx, aim.hy, aim.hz); }
      if (inp.fireDown && !teth && surgeRod && surgeAge >= SURGE_OPEN && cds.ok(c, 'lightning.rod_surge') && c.useFire()) { rodSurge(surgeRod, targets); c.verb('basic'); holdT = -9; }
      // LMB: tap = Arc on press, hold = Tether
      else if (inp.fireDown && !teth && c.useFire()) { arc(aim); c.verb('basic'); }
      if (inp.fire) {
        holdT += dt;
        if (!teth && holdT > HOLD) {
          const o = c.rayHit(aim, TETHER_RANGE);
          if (o) {
            teth = { id: o.id, ramp: 0, tick: 0, lost: 0, x: o.x, y: o.y + o.h * 0.6, z: o.z, sendT: 0 };
            c.io.cast('basic');
            c.verb('lightning.tether');
            spark(o.x, o.y + o.h * 0.6, o.z, 10, 6);
          }
        }
        tickTether(dt, aim, targets);
      } else {
        holdT = 0;
        endTether();
      }

      // RMB: Rod (own charges)
      const maxCh = c.stats.evo1 ? 3 : 2, rt = ROD_CD * c.stats.cd;
      if (rodCh < maxCh) { rodT += dt; if (rodT >= rt) { rodT = 0; rodCh++; } } else rodT = 0;
      if (inp.techDown && rodCh >= 1) { rodCh--; c.io.cast('tech'); throwRod(aim); c.verb('tech'); }
      c.techCd = rodCh >= 1 ? 0 : rt - rodT;

      // Shift: Blink (2 charges)
      if (c.charges > BLINK_CHARGES) c.charges = BLINK_CHARGES;
      // combo: Shift while tethered = Arc Ricochet (blink through the foe)
      if (inp.moveDown && c.charges >= 1) { if (teth && teth.ramp >= 1 && cds.ok(c, 'lightning.ricochet')) ricochet(targets); else { if (teth) endTether(); blink(); } }

      // Q: Skyfall bolts
      if (sky) {
        sky.next -= dt;
        if (sky.next <= 0) {
          sky.next = SKY_TIME / SKY_BOLTS;
          skyStrike(targets);
          if (--sky.left <= 0) sky = null;
        }
      }
      fx.update(dt); bolts.update(dt);
    },

    ultimate(aim) {
      let x = aim.ax, z = aim.az;
      const dx = x - aim.px, dz = z - aim.pz, d = Math.hypot(dx, dz);
      if (d > 40) { x = aim.px + (dx / d) * 40; z = aim.pz + (dz / d) * 40; }
      let y = c.groundY(x, z);
      if (y < -50) { x = aim.px; z = aim.pz; y = aim.py; }
      sky = { x, y, z, next: 0.45, left: SKY_BOLTS };
      c.verb('ult');
      startCloud(x, y, z, SKY_R);
      fx.flash(aim.hx, aim.hy, aim.hz, 0.4, 0.14, 0.7);
      c.send('sky', [x, y, z, SKY_R]);
    },

    slam(x, y, z, fall) {
      // combo: two Blinks in the air, then C = Thunderfall (instead of a Thunderdrop)
      if (tfPending) { thunderfall(x, y, z, fall); return; }
      const r = 5 * c.stats.size * slamSize(fall);
      c.zone('shock', x, z, r, 2.5, y);
      c.area(x, z, r, 60 * slamDmg(fall), 5, y, 2);
      dropFx(x, y, z, r);
      c.send('drop', [x, y, z, r]);
      if (c.hasMod('lightning.thunderclap')) {
        // Thunderclap: three bolts from the sky around the landing
        const a0 = Math.random() * Math.PI * 2;
        for (let k = 0; k < 3; k++) { const a = a0 + (k / 3) * Math.PI * 2; c.strike(x + Math.cos(a) * 3.6, z + Math.sin(a) * 3.6, 2.6, 26); }
      }
    },

    remote(t, d) {
      if (t === 'arc') arcFx(d);
      else if (t === 'teth') {
        let rt = remoteTethers.get(d[0]);
        if (!rt) { rt = { ax: 0, ay: 0, az: 0, bx: 0, by: 0, bz: 0, ramp: 0, ttl: 0 }; remoteTethers.set(d[0], rt); }
        rt.ax = d[1]; rt.ay = d[2]; rt.az = d[3]; rt.bx = d[4]; rt.by = d[5]; rt.bz = d[6]; rt.ramp = d[7]; rt.ttl = 0.2;
      } else if (t === 'tx') remoteTethers.delete(d[0]);
      else if (t === 'rod') spawnRod(d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8] === 1);
      else if (t === 'rodl') { const r = rods.find((k) => k.id === d[0]); if (r) { if (r.flying) landRod(r, d[1], d[2], d[3], r.vx, r.vz); else { r.x = d[1]; r.y = d[2]; r.z = d[3]; r.art.g.position.set(d[1], d[2], d[3]); r.art.disc.position.set(d[1], d[2] + 0.04, d[3]); } } }
      else if (t === 'rodx') { const r = rods.find((k) => k.id === d[0]); if (r) removeRod(r, true); }
      else if (t === 'blink') blinkFx(d[0], d[1], d[2], d[3], d[4], d[5]);
      else if (t === 'drop') dropFx(d[0], d[1], d[2], d[3]);
      else if (t === 'sky') startCloud(d[0], d[1], d[2], d[3]);
      else if (t === 'skyb') strikeFx(d[0], d[1], d[2], d, 3);
      else if (t === 'ric') ricFx(d);
      else if (t === 'surge') surgeFx(d);
      else if (t === 'tfall') fallFx(d[0], d[1], d[2], d[3]);
      else if (t === 'nova') novaFx(d);
      else if (t === 'jlt') statusFx(c).jolt(d[0], d[1], d[2], false);
      else if (t === 'sup') superFx(d[0], d[1], d[2], d[3], d[4], d[5]);
      else if (t === 'pw') startWire(d[0], d[1], d[2], d[3], d[4], d[5], false);
      else if (t === 'cap') addNode(d[0], d[1], d[2], false);
      else if (t === 'capx') { for (const n of nodes) if (n.on && !n.mine && (n.x - d[0]) ** 2 + (n.z - d[1]) ** 2 < 1) n.on = false; }
    },

    tickRemote(dt) {
      tickNodes(dt, null);
      tickWiresPS(dt, null);
      tickRods(dt, null);
      tickWires(dt, null);
      tickClouds(dt);
      for (const [k, rt] of remoteTethers) {
        rt.ttl -= dt;
        if (rt.ttl <= 0) { remoteTethers.delete(k); continue; }
        tetherFx(rt.ax, rt.ay, rt.az, rt.bx, rt.by, rt.bz, rt.ramp, k * 8);
      }
      fx.update(dt); bolts.update(dt);
    },
  };
}
