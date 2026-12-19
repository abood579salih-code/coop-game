import * as THREE from 'three/webgpu';
import type { Aim, Combat, Input, Target } from '../combat';
import { El, INFO } from '../elements';
import type { Kit } from './kit';
import { Bolts, type Cloud, makeCloud, makeField, RodArt, type RodMesh } from './lightning-fx';

/**
 * LIGHTNING, "The Live Wire": precision, chains, tempo. Plant rods, blink between them, chain everything wet.
 *  LMB tap   Arc: instant forked bolt (14 m) that chains to 2 more enemies. On the ground near water it leaves a
 *            small shock zone (water becomes charged). Arcs passing within 3 m of a Rod re-fire from it.
 *  LMB hold  Tether: latch onto one enemy; the current ramps up over 2 s. Breaks past 16 m, or if it leaves your aim.
 *  RMB       Rod: throw a metal rod that sticks in the ground (or at an enemy's feet). 2 charges (8 s), lasts 12 s.
 *            Two rods within 12 m string a damaging tripwire between them.
 *  Shift     Blink: 7 m bolt-step (2 charges). Blink toward a Rod (30 deg, 14 m) to land on it and refund half a charge.
 *  C         Thunderdrop: slam, 5 m shock ring that electrifies puddles.
 *  Q         Skyfall: a storm cloud over a 10 m circle; 8 bolts fall over 4 s, each chaining to 2 more.
 * Evolutions: evo1 Triangle (third rod; three rods form a field); evo2 Afterimage (blink leaves a rod behind);
 *             evo3 Jumping Tether (on kill it jumps to the nearest enemy).
 */

const ARC_RANGE = 14;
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
const COS30 = Math.cos(Math.PI / 6);

interface Rod { id: number; owner: number; x: number; y: number; z: number; vx: number; vy: number; vz: number; flying: boolean; t: number; live: boolean; art: RodMesh; humT: number }
interface RemoteTether { ax: number; ay: number; az: number; bx: number; by: number; bz: number; ramp: number; ttl: number }

export function lightningKit(c: Combat, remote: boolean): Kit {
  const scene = c.scene;
  const bolts = new Bolts(scene);
  const art = new RodArt();
  const rodMeshes: RodMesh[] = [];
  for (let i = 0; i < ROD_POOL; i++) rodMeshes.push(art.make(scene));
  const rods: Rod[] = [];
  const clouds: Cloud[] = [makeCloud(scene), makeCloud(scene)];
  const fields = [makeField(scene), makeField(scene)];
  const glow = INFO[El.Lightning].glow;
  const me = 1 + Math.floor(Math.random() * 9998);
  const v = new THREE.Vector3();
  const q = new THREE.Quaternion();
  const up = new THREE.Vector3(0, 1, 0);
  const tiltAxis = new THREE.Vector3();
  const hit = new Set<number>();
  const msg: number[] = [];

  // ------------------------------------------------------------ shared visuals

  const spark = (x: number, y: number, z: number, n: number, sp = 6, s = 0.07) => c.vfx.sparksAt(x, y, z, El.Lightning, n, sp, s);
  const scorch = (x: number, y: number, z: number, n = 2) => {
    for (let i = 0; i < n; i++) c.vfx.smoke.add(x + (Math.random() - 0.5) * 0.4, y + 0.1, z + (Math.random() - 0.5) * 0.4, (Math.random() - 0.5) * 0.6, 0.8 + Math.random(), (Math.random() - 0.5) * 0.6, 0.7, 0.16 + Math.random() * 0.12, -0.4, 1.6, 2.2);
  };

  /** Arc visuals from flat pairs [ax ay az bx by bz]*: first pair = the main bolt from the hand, the rest chains. */
  const arcFx = (d: number[], from = 0, hand = true) => {
    for (let i = from; i + 5 < d.length; i += 6) {
      const main = hand && i === from;
      bolts.fork(d[i], d[i + 1], d[i + 2], d[i + 3], d[i + 4], d[i + 5], main ? { w: 0.075, branch: 2, jag: 0.14 } : { w: 0.05, branch: 1, jag: 0.18, life: 0.08 });
      if (main) {
        c.vfx.burst(d[i], d[i + 1], d[i + 2], 0.75, glow, 0.12);
        spark(d[i], d[i + 1], d[i + 2], 4, 3, 0.05);
      } else spark(d[i], d[i + 1], d[i + 2], 3, 4, 0.05);
      spark(d[i + 3], d[i + 4], d[i + 5], main ? 9 : 6, 7);
      c.vfx.burst(d[i + 3], d[i + 4], d[i + 5], main ? 0.9 : 0.6, glow, 0.14);
      const gy = c.groundY(d[i + 3], d[i + 5]);
      if (d[i + 4] - gy < 0.7) scorch(d[i + 3], gy, d[i + 5], main ? 3 : 1);
    }
  };

  const blinkFx = (sx: number, sy: number, sz: number, ex: number, ey: number, ez: number) => {
    bolts.fork(sx, sy + 1, sz, ex, ey + 1, ez, { w: 0.15, branch: 2, jag: 0.1, life: 0.08, after: 0.3 });
    bolts.fork(sx, sy + 0.4, sz, ex, ey + 1.5, ez, { w: 0.06, branch: 1, jag: 0.22, life: 0.06, after: 0.2 });
    for (const [x, y, z] of [[sx, sy, sz], [ex, ey, ez]]) {
      c.vfx.burst(x, y + 1, z, 1.7, glow, 0.22);
      c.vfx.burst(x, y + 0.12, z, 2.2, glow, 0.3, true);
      spark(x, y + 1, z, 12, 7);
      for (let i = 0; i < 3; i++) { const a = Math.random() * Math.PI * 2; bolts.fork(x, y + 0.1, z, x + Math.cos(a) * 1.6, c.groundY(x + Math.cos(a) * 1.6, z + Math.sin(a) * 1.6) + 0.05, z + Math.sin(a) * 1.6, { w: 0.035, branch: 0, jag: 0.25, levels: 3 }); }
    }
    scorch(sx, sy, sz, 3);
  };

  const dropFx = (x: number, y: number, z: number, r: number) => {
    c.vfx.burst(x, y + 0.8, z, r * 0.55, glow, 0.25);
    c.vfx.burst(x, y + 0.12, z, r * 1.05, glow, 0.45, true);
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * Math.PI * 2 + Math.random() * 0.3, d = r * (0.75 + Math.random() * 0.3);
      const ex = x + Math.cos(a) * d, ez = z + Math.sin(a) * d, gy = c.groundY(ex, ez);
      bolts.fork(x, y + 0.15, z, ex, (gy > -50 ? gy : y) + 0.08, ez, { w: 0.05, branch: 1, jag: 0.2, life: 0.1, after: 0.2, levels: 4 });
      if (i % 2 === 0) spark(ex, y + 0.2, ez, 4, 5);
    }
    for (let i = 0; i < 3; i++) bolts.fork(x + (Math.random() - 0.5) * 3, y + 7, z + (Math.random() - 0.5) * 3, x, y + 0.2, z, { w: 0.11, branch: 2, jag: 0.12, life: 0.1, after: 0.25 });
    for (let i = 0; i < 8; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x, y + 0.2, z, Math.cos(a) * r * 1.4, 0.6, Math.sin(a) * r * 1.4, 0.7, 0.5, -0.2, 3, 1.6); }
    spark(x, y + 0.5, z, 26, 11);
    scorch(x, y, z, 5);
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
      const k = Math.min(1, cl.t / 0.6), out = cl.t > cl.dur - 0.7 ? Math.max(0, (cl.dur - cl.t) / 0.7) : 1;
      const e = (1 - (1 - k) ** 3) * out;
      cl.g.position.set(cl.x, cl.y + CLOUD_H + (1 - e) * 2, cl.z);
      cl.g.scale.set(cl.r * (0.4 + 0.75 * e), cl.r * (0.3 + 0.7 * e), cl.r * (0.4 + 0.75 * e));
      cl.g.rotation.y += dt * 0.25;
      cl.ring.scale.setScalar(cl.r * (0.85 + 0.15 * e));
      cl.flash.value = Math.max(0, (cl.flash.value as number) - dt * 4);
      // idle sheet lightning inside the cloud
      if (Math.random() < dt * 5 * e) {
        const a = Math.random() * Math.PI * 2, d = cl.r * (0.3 + Math.random() * 0.6), cy = cl.y + CLOUD_H - 0.5;
        bolts.fork(cl.x + Math.cos(a) * d, cy, cl.z + Math.sin(a) * d, cl.x + Math.cos(a + 0.9) * d, cy - 0.4, cl.z + Math.sin(a + 0.9) * d, { w: 0.05, branch: 1, jag: 0.25, life: 0.06, after: 0.1 });
        cl.flash.value = Math.max(cl.flash.value as number, 0.35);
      }
      if (cl.t >= cl.dur) { cl.g.visible = false; cl.ring.visible = false; }
    }
  };

  /** One Skyfall bolt at (x, gy, z) plus its chains (flat pairs). */
  const strikeFx = (x: number, gy: number, z: number, chains: number[], from: number) => {
    const cl = cloudAt(x, z);
    const top = (cl ? cl.y : gy) + CLOUD_H - 0.6;
    const tx = x + (Math.random() - 0.5) * 3, tz = z + (Math.random() - 0.5) * 3;
    bolts.fork(tx, top, tz, x, gy, z, { w: 0.3, branch: 3, jag: 0.1, life: 0.12, after: 0.35 });
    bolts.fork(tx + 0.4, top, tz - 0.3, x + 0.2, gy, z, { w: 0.1, branch: 1, jag: 0.14, life: 0.08, after: 0.2 });
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2 + Math.random() * 0.6, d = 2.2 + Math.random() * 2.2;
      const ex = x + Math.cos(a) * d, ez = z + Math.sin(a) * d, ey = c.groundY(ex, ez);
      bolts.fork(x, gy + 0.1, z, ex, (ey > -50 ? ey : gy) + 0.06, ez, { w: 0.055, branch: 1, jag: 0.22, life: 0.12, after: 0.25, levels: 3 });
    }
    c.vfx.burst(x, gy + 1.3, z, 3.4, glow, 0.22);
    c.vfx.burst(x, gy + 0.12, z, 4.6, glow, 0.4, true);
    spark(x, gy + 0.4, z, 22, 10, 0.08);
    scorch(x, gy, z, 5);
    arcFx(chains, from, false);
    if (cl) cl.flash.value = 1;
    c.vfx.shake = Math.max(c.vfx.shake, remote ? 0.08 : 0.22);
  };

  // ------------------------------------------------------------ rods

  const headOf = (r: Rod) => r.y + HEAD;
  const spawnRod = (id: number, owner: number, x: number, y: number, z: number, vx: number, vy: number, vz: number, flying: boolean) => {
    let artM = rodMeshes.find((m) => !rods.some((r) => r.art === m));
    if (!artM) { const old = rods.shift()!; hideRod(old); artM = old.art; }
    const r: Rod = { id, owner, x, y, z, vx, vy, vz, flying, t: 0, live: true, art: artM, humT: 0 };
    rods.push(r);
    artM.g.visible = true;
    if (!flying) landRod(r, x, y, z, 0, 0);
    return r;
  };
  const hideRod = (r: Rod) => { r.live = false; r.art.g.visible = false; r.art.disc.visible = false; };
  const removeRod = (r: Rod, fx: boolean) => {
    if (fx && !r.flying) { spark(r.x, headOf(r), r.z, 8, 4); c.vfx.burst(r.x, headOf(r), r.z, 0.8, glow, 0.15); }
    hideRod(r);
  };
  const landRod = (r: Rod, x: number, y: number, z: number, vx: number, vz: number) => {
    r.flying = false; r.x = x; r.y = y; r.z = z;
    const l = Math.hypot(vx, vz);
    // lean back along the throw a little, like a stuck spear
    if (l > 0.1) { tiltAxis.set(vz / l, 0, -vx / l); q.setFromAxisAngle(tiltAxis, -0.22); } else q.identity();
    r.art.g.quaternion.copy(q);
    r.art.g.position.set(x, y, z);
    r.art.disc.visible = true;
    r.art.disc.position.set(x, y + 0.04, z);
    r.art.disc.scale.setScalar(0.9);
    c.vfx.burst(x, y + 1.2, z, 1.2, glow, 0.18);
    c.vfx.burst(x, y + 0.1, z, 1.6, glow, 0.25, true);
    for (let i = 0; i < 4; i++) { const a = Math.random() * Math.PI * 2; bolts.fork(x, y + HEAD, z, x + Math.cos(a) * 1.4, y + 0.05, z + Math.sin(a) * 1.4, { w: 0.035, branch: 0, jag: 0.25, levels: 3 }); }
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
        if (Math.random() < 0.7) spark(r.x, r.y, r.z, 1, 1.5, 0.05);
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
      // the hum: little arcs crawl off the coil
      r.humT -= dt;
      if (r.humT <= 0) {
        r.humT = 0.08 + Math.random() * 0.25;
        const a = Math.random() * Math.PI * 2, h = headOf(r);
        bolts.fork(r.x, h - 0.2, r.z, r.x + Math.cos(a) * 0.55, h - 0.5 + Math.random() * 0.8, r.z + Math.sin(a) * 0.55, { w: 0.022, branch: 0, jag: 0.3, levels: 2, life: 0.05, after: 0.05 });
        if (Math.random() < 0.3) spark(r.x, h, r.z, 1, 2, 0.04);
      }
      const fade = r.t > ROD_LIFE - 1 ? 0.5 + 0.5 * Math.sin(r.t * 30) : 1;
      r.art.disc.scale.setScalar(0.9 * fade + 0.05);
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
        bolts.line(a.x, a.y + WIRE, a.z, b.x, b.y + WIRE, b.z, 0.035, 0.035, 4);
        if (Math.random() < 0.5) bolts.line(a.x, headOf(a) - 0.1, a.z, b.x, b.y + WIRE, b.z, 0.016, 0.07, 4);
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
  const tetherFx = (ax: number, ay: number, az: number, bx: number, by: number, bz: number, ramp: number) => {
    bolts.line(ax, ay, az, bx, by, bz, 0.03 + 0.08 * ramp, 0.13 - ramp * 0.05, 4);
    bolts.line(ax, ay, az, bx, by, bz, 0.015 + 0.02 * ramp, 0.2, 4);
    if (ramp > 0.5) bolts.line(ax, ay, az, bx, by, bz, 0.02, 0.26, 3);
    if (Math.random() < 0.5) spark(bx, by, bz, 1 + Math.floor(ramp * 3), 5, 0.06);
    if (Math.random() < 0.3) spark(ax, ay, az, 1, 2, 0.04);
  };

  // ------------------------------------------------------------ local state
  let holdT = 0;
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
    const t = c.rayHit(aim, ARC_RANGE);
    let ex: number, ey: number, ez: number;
    const dmg = c.info.basic.dmg;
    if (t) { ex = t.x; ey = t.y + t.h * 0.6; ez = t.z; }
    else if (l <= ARC_RANGE) { ex = aim.ax; ey = aim.ay; ez = aim.az; }
    else { ex = aim.hx + dx * ARC_RANGE; ey = aim.hy + dy * ARC_RANGE; ez = aim.hz + dz * ARC_RANGE; }
    pushPair(aim.hx, aim.hy, aim.hz, ex, ey, ez);
    if (t) {
      hit.add(t.id);
      c.dealt(t.id, dmg, 0.5, aim.px, aim.pz, ex, ey, ez);
      chain(targets, t, 2, 7, dmg * 0.7);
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
      c.vfx.burst(r.x, h, r.z, 1.1, glow, 0.15);
    }
    arcFx(msg);
    c.send('arc', msg);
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
      if (!nx) { c.vfx.burst(tt.x, tt.y, tt.z, 1.2, glow, 0.2); spark(tt.x, tt.y, tt.z, 14, 7); endTether(); return; }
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
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    const cx = ex - aim.hx, cy = ey - aim.hy, cz = ez - aim.hz, along = cx * dx + cy * dy + cz * dz;
    const off = Math.hypot(cx - dx * along, cy - dy * along, cz - dz * along);
    if (along < 0 || off > 2.4 + o.r) { tt.lost += dt; if (tt.lost > 0.2) { endTether(); return; } } else tt.lost = 0;
    tt.ramp = Math.min(1, tt.ramp + dt / 2);
    c.charge = tt.ramp;
    tt.tick -= dt;
    if (tt.tick <= 0) {
      tt.tick = 0.2;
      c.dealt(o.id, 4 + 12 * tt.ramp, 0, aim.px, aim.pz, ex, ey, ez);
    }
    tetherFx(aim.hx, aim.hy, aim.hz, ex, ey, ez, tt.ramp);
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
    c.vfx.burst(aim.hx, aim.hy, aim.hz, 0.6, glow, 0.1);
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
    let end: { x: number; y: number; z: number };
    if (best) {
      const dx = best.x - sx, dz = best.z - sz, d = Math.hypot(dx, dz);
      const k = (d - 0.8) / d;
      end = c.io.blink(dx * k, dz * k);
      c.charges = Math.min(BLINK_CHARGES, c.charges + 0.5);
      c.vfx.burst(best.x, headOf(best), best.z, 1.6, glow, 0.2);
    } else end = c.io.blink(lx * BLINK * c.stats.size, lz * BLINK * c.stats.size);
    if (c.stats.evo2) { const gy = c.groundY(sx, sz); if (gy > -50) placeRod(sx, gy, sz); }
    for (const o of c.inLine(sx, sz, end.x, end.z, 2.4)) if (Math.abs(o.y - sy) < 3) c.dealt(o.id, 18, 2, sx, sz, o.x, o.y + o.h, o.z);
    blinkFx(sx, sy, sz, end.x, end.y, end.z);
    c.send('blink', [sx, sy, sz, end.x, end.y, end.z]);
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
  };

  // ------------------------------------------------------------ the kit

  return {
    update(dt, inp: Input) {
      const targets = remote ? null : c.foes.targets();
      tickRods(dt, targets);
      tickWires(dt, targets);
      tickClouds(dt);
      if (remote || !targets) { bolts.update(dt); return; }
      const aim = inp.aim;

      // LMB: tap = Arc on press, hold = Tether
      if (inp.fireDown && !teth && c.useFire()) arc(aim);
      if (inp.fire) {
        holdT += dt;
        if (!teth && holdT > HOLD) {
          const o = c.rayHit(aim, TETHER_RANGE);
          if (o) {
            teth = { id: o.id, ramp: 0, tick: 0, lost: 0, x: o.x, y: o.y + o.h * 0.6, z: o.z, sendT: 0 };
            c.io.cast('basic');
            spark(o.x, o.y + o.h * 0.6, o.z, 10, 6);
          } else if (Math.random() < dt * 10) spark(aim.hx, aim.hy, aim.hz, 1, 2, 0.04);
        }
        tickTether(dt, aim, targets);
      } else {
        holdT = 0;
        endTether();
      }

      // RMB: Rod (own charges)
      const maxCh = c.stats.evo1 ? 3 : 2, rt = ROD_CD * c.stats.cd;
      if (rodCh < maxCh) { rodT += dt; if (rodT >= rt) { rodT = 0; rodCh++; } } else rodT = 0;
      if (inp.techDown && rodCh >= 1) { rodCh--; c.io.cast('tech'); throwRod(aim); }
      c.techCd = rodCh >= 1 ? 0 : rt - rodT;

      // Shift: Blink (2 charges)
      if (c.charges > BLINK_CHARGES) c.charges = BLINK_CHARGES;
      if (inp.moveDown && c.charges >= 1) blink();

      // Q: Skyfall bolts
      if (sky) {
        sky.next -= dt;
        if (sky.next <= 0) {
          sky.next = SKY_TIME / SKY_BOLTS;
          skyStrike(targets);
          if (--sky.left <= 0) sky = null;
        }
      }
      bolts.update(dt);
    },

    ultimate(aim) {
      let x = aim.ax, z = aim.az;
      const dx = x - aim.px, dz = z - aim.pz, d = Math.hypot(dx, dz);
      if (d > 40) { x = aim.px + (dx / d) * 40; z = aim.pz + (dz / d) * 40; }
      let y = c.groundY(x, z);
      if (y < -50) { x = aim.px; z = aim.pz; y = aim.py; }
      sky = { x, y, z, next: 0.45, left: SKY_BOLTS };
      startCloud(x, y, z, SKY_R);
      c.vfx.burst(aim.hx, aim.hy, aim.hz, 1.2, glow, 0.2);
      c.send('sky', [x, y, z, SKY_R]);
    },

    slam(x, y, z, fall) {
      const r = 5 * c.stats.size;
      c.zone('shock', x, z, r, 2.5, y);
      c.area(x, z, r, 24 + Math.min(40, fall * 0.9), 5, y, 2);
      dropFx(x, y, z, r);
      c.send('drop', [x, y, z, r]);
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
    },

    tickRemote(dt) {
      tickRods(dt, null);
      tickWires(dt, null);
      tickClouds(dt);
      for (const [k, rt] of remoteTethers) {
        rt.ttl -= dt;
        if (rt.ttl <= 0) { remoteTethers.delete(k); continue; }
        tetherFx(rt.ax, rt.ay, rt.az, rt.bx, rt.by, rt.bz, rt.ramp);
      }
      bolts.update(dt);
    },
  };
}
