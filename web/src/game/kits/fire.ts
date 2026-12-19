import * as THREE from 'three/webgpu';
import type { Aim, Combat, Input } from '../combat';
import { El, INFO } from '../elements';
import { FireFx } from './fire-fx';
import type { Kit } from './kit';

/**
 * FIRE, "The Kiln": area denial, damage over time. Paint the ground with flame and herd enemies through it.
 *  LMB tap   Ember Lash: a 12 m whip of flame cracks along your aim; everything on the line burns.
 *  LMB hold  Flame Stream: a 9 m cone that widens while held. 3 s of heat, then a 1.5 s vent (lockout).
 *            Drops small fires where it licks the ground.
 *  RMB       Firebreak: hold and sweep the crosshair to draw up to 10 m of standing fire on the ground (6 s).
 *  Shift     Flare Dash: 2 charges. A 7 m jet burst that leaves a 2 s flame trail.
 *  C         Meteor Drop: come down like a comet; a 5 m crater of fire and a ring of flame rolls outward.
 *  Q         Wildfire: a 6 m wide breaking wave of flame rolls 30 m forward, igniting everything it crosses.
 * Evolutions: evo1 Triple Lash (three ribbons in a fan); evo2 Ring of Fire (close the firebreak near its start
 * for a ring that keeps burning what stands on it); evo3 Flashpoint (the dash ends in an explosion).
 *
 * Network tags (c.send): lash, fs (stream pulse), vent, fb (firebreak point), ring, dash, boom, comet, met, wf.
 */

const TAP = 0.18;
const LASH_RANGE = 12, LASH_DMG = 22, LASH_RATE = 2.6;
const STREAM_RANGE = 9, STREAM_HEAT = 3, VENT = 1.5, STREAM_TICK = 0.12, STREAM_DMG = 4.5;
const BREAK_CD = 8, BREAK_LEN = 10, BREAK_GAP = 1.25, BREAK_LIFE = 6, BREAK_REACH = 24;
const DASH_SPEED = 35, DASH_TIME = 0.2;
const WILD_LEN = 30, WILD_W = 6, WILD_SPEED = 15;

interface Stream { x: number; y: number; z: number; dx: number; dy: number; dz: number; half: number; ttl: number }
interface Dasher { x: number; y: number; z: number; dx: number; dy: number; dz: number; t: number; live: boolean; zoneT: number }
interface Ring { x: number; y: number; z: number; t: number; dur: number; max: number; live: boolean; hit: Set<number>; sheet: number; floor: number }
interface Wild { x: number; y: number; z: number; dx: number; dz: number; d: number; len: number; w: number; live: boolean; hit: Set<number>; mark: number; sheet: number; h: number }
interface FireRing { pts: number[]; t: number; tick: number; cx: number; cz: number; r: number }

export function fireKit(c: Combat, remote: boolean): Kit {
  const fx = new FireFx(c.scene, (x, z) => c.groundY(x, z));
  const v = new THREE.Vector3();
  const rnd = Math.random;
  const glow = INFO[El.Fire].glow;

  // ------------------------------------------------------------ Ember Lash
  fx.lashes.onCrack = (x, y, z, dx, dy, dz) => {
    // the crack: a snap of sparks and a small flash at the tip
    for (let i = 0; i < 10; i++) fx.embers.add(x, y, z, dx * 6 + (rnd() - 0.5) * 9, (rnd() - 0.2) * 7, dz * 6 + (rnd() - 0.5) * 9, 0.35 + rnd() * 0.35, 0.03 + rnd() * 0.03, 9, 1.5);
    for (let i = 0; i < 4; i++) fx.flames.add(x, y, z, dx * 3 + (rnd() - 0.5) * 2, 1 + rnd() * 2, dz * 3 + (rnd() - 0.5) * 2, 0.35 + rnd() * 0.2, 0.18, -3, 3, 2.5, c.groundY(x, z));
  };
  const drawLash = (hx: number, hy: number, hz: number, ex: number, ey: number, ez: number, swing: number) => {
    fx.lashes.fire(hx, hy, hz, ex, ey, ez, swing);
    for (let i = 0; i < 3; i++) fx.flames.add(hx, hy, hz, (ex - hx) * 0.15, 0.5, (ez - hz) * 0.15, 0.25, 0.12, -2, 4, 2.5);
  };
  const lashEnd = (aim: Aim, yaw: number): [number, number, number] => {
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1;
    dx /= l; dy /= l; dz /= l;
    if (yaw) { const cs = Math.cos(yaw), sn = Math.sin(yaw); [dx, dz] = [dx * cs - dz * sn, dx * sn + dz * cs]; }
    const len = Math.min(LASH_RANGE * c.stats.size, l + 0.4);
    let ex = aim.hx + dx * len, ey = aim.hy + dy * len, ez = aim.hz + dz * len;
    const g = c.groundY(ex, ez);
    if (g > -50 && ey < g + 0.15) ey = g + 0.15;
    return [ex, ey, ez];
  };
  const lash = (aim: Aim) => {
    const yaws = c.stats.evo1 ? [-0.21, 0, 0.21] : [0];
    const hit = new Set<number>();
    for (let k = 0; k < yaws.length; k++) {
      const [ex, ey, ez] = lashEnd(aim, yaws[k]);
      const swing = (k - (yaws.length - 1) / 2 || (rnd() < 0.5 ? -1 : 1)) * 0.55;
      drawLash(aim.hx, aim.hy, aim.hz, ex, ey, ez, swing);
      c.send('lash', [aim.hx, aim.hy, aim.hz, ex, ey, ez, swing]);
      const vx = ex - aim.hx, vz = ez - aim.hz, l2 = vx * vx + vz * vz || 1;
      for (const o of c.inLine(aim.hx, aim.hz, ex, ez, 1.5 * c.stats.size)) {
        if (hit.has(o.id)) continue;
        const k2 = Math.max(0, Math.min(1, ((o.x - aim.hx) * vx + (o.z - aim.hz) * vz) / l2));
        const ly = aim.hy + (ey - aim.hy) * k2;
        if (ly < o.y - 1 || ly > o.y + o.h + 1) continue;
        hit.add(o.id);
        c.dealt(o.id, LASH_DMG * (yaws.length > 1 ? 0.8 : 1), 2.5, aim.hx, aim.hz, o.x, o.y + o.h * 0.6, o.z);
        c.vfx.sparksAt(o.x, o.y + o.h * 0.6, o.z, El.Fire, 8, 7, 0.06);
        for (let i = 0; i < 6; i++) fx.embers.add(o.x, o.y + o.h * 0.6, o.z, (rnd() - 0.5) * 8, 2 + rnd() * 5, (rnd() - 0.5) * 8, 0.4 + rnd() * 0.4, 0.035, 9, 1);
      }
    }
  };

  // ------------------------------------------------------------ Flame Stream
  let holdT = 0, heat = 0, vent = 0, streamT = 0, tickT = 0, sendT = 0, zoneT = 0, streaming = false;
  const streams: Stream[] = Array.from({ length: 6 }, () => ({ x: 0, y: 0, z: 0, dx: 0, dy: 0, dz: 1, half: 0, ttl: 0 }));
  const emitStream = (s: Stream, dt: number) => {
    const floor = c.groundY(s.x + s.dx * 3, s.z + s.dz * 3);
    const n = Math.min(10, Math.floor(dt * 260) + (rnd() < (dt * 260) % 1 ? 1 : 0));
    // a basis around the stream direction
    let px = -s.dz, pz = s.dx; const pl = Math.hypot(px, pz) || 1; px /= pl; pz /= pl;
    const qx = -pz * s.dy, qy = pz * s.dx - px * s.dz, qz = px * s.dy;
    for (let i = 0; i < n; i++) {
      const a = rnd() * Math.PI * 2, rr = Math.sqrt(rnd()) * Math.tan(s.half);
      const ox = (px * Math.cos(a) + qx * Math.sin(a)) * rr, oy = qy * Math.sin(a) * rr, oz = (pz * Math.cos(a) + qz * Math.sin(a)) * rr;
      const sp = 15 + rnd() * 6;
      const vx = (s.dx + ox) * sp, vy = (s.dy + oy) * sp, vz = (s.dz + oz) * sp;
      const j = 0.06;
      fx.flames.add(s.x + s.dx * 0.35 + (rnd() - 0.5) * j, s.y + s.dy * 0.35 + (rnd() - 0.5) * j, s.z + s.dz * 0.35 + (rnd() - 0.5) * j, vx, vy, vz, 0.55 + rnd() * 0.3, 0.07 + rnd() * 0.05, -4.5, 1.9, 6 + rnd() * 3, floor);
    }
    if (rnd() < dt * 18) fx.embers.add(s.x + s.dx * 0.5, s.y + s.dy * 0.5, s.z + s.dz * 0.5, s.dx * 14 + (rnd() - 0.5) * 4, s.dy * 14 + 1 + rnd() * 2, s.dz * 14 + (rnd() - 0.5) * 4, 0.6 + rnd() * 0.4, 0.03, 2, 1.6);
  };
  const ventFx = (x: number, y: number, z: number) => {
    for (let i = 0; i < 4; i++) c.vfx.smoke.add(x + (rnd() - 0.5) * 0.3, y, z + (rnd() - 0.5) * 0.3, (rnd() - 0.5) * 1.2, 1.5 + rnd() * 1.5, (rnd() - 0.5) * 1.2, 1.1, 0.18, -1, 1.5, 2.4);
    for (let i = 0; i < 3; i++) fx.embers.add(x, y, z, (rnd() - 0.5) * 3, 2 + rnd() * 2, (rnd() - 0.5) * 3, 0.5, 0.03, 5, 1);
  };
  let ventSendT = 0;

  // ------------------------------------------------------------ Firebreak
  let drawing = false, drawT = 0, drawLen = 0, lastX = 0, lastZ = 0, firstX = 0, firstZ = 0;
  const breakPts: number[] = [];
  const fireRings: FireRing[] = [];
  const breakPoint = (x: number, y: number, z: number, life: number) => {
    // flames stand up in sequence along the line; charred ground under them
    for (let i = 0; i < 3; i++) fx.tongues.add(x + (rnd() - 0.5) * 0.7, y, z + (rnd() - 0.5) * 0.7, 0.55 + rnd() * 0.35, 1.3 + rnd() * 1.1, life - rnd() * 0.5, i * 0.05);
    fx.scorch.add(x, y, z, 1.25, life + 4, 0.7);
    for (let i = 0; i < 5; i++) fx.flames.add(x, y + 0.2, z, (rnd() - 0.5) * 2, 2 + rnd() * 2, (rnd() - 0.5) * 2, 0.45, 0.2, -3, 2, 2.2, y);
  };
  const placeBreak = (x: number, z: number) => {
    const y = c.groundY(x, z);
    if (y < -50) return;
    breakPts.push(x, z);
    breakPoint(x, y, z, BREAK_LIFE);
    c.zone('fire', x, z, 1.05 * c.stats.size, BREAK_LIFE, y);
    c.send('fb', [x, y, z]);
  };
  const ringFlare = (cx: number, cy: number, cz: number, r: number) => {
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
    breakPts.length = 0;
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

  // ------------------------------------------------------------ Flare Dash
  const dashers: Dasher[] = Array.from({ length: 4 }, () => ({ x: 0, y: 0, z: 0, dx: 0, dy: 0, dz: 0, t: 0, live: false, zoneT: 0 }));
  const startDash = (x: number, y: number, z: number, dx: number, dy: number, dz: number, live: boolean) => {
    const d = dashers.find((q) => q.t <= 0) ?? dashers[0];
    d.x = x; d.y = y; d.z = z; d.dx = dx; d.dy = dy; d.dz = dz; d.t = DASH_TIME; d.live = live; d.zoneT = 0;
    // ember afterimage: a body-shaped cloud of embers left where you stood, and a flash at the heels
    for (let i = 0; i < 34; i++) {
      const a = rnd() * Math.PI * 2, rr = 0.3 * Math.sqrt(rnd()), hh = rnd() * 1.8;
      fx.embers.add(x + Math.cos(a) * rr * (1.2 - hh * 0.3), y + hh, z + Math.sin(a) * rr * (1.2 - hh * 0.3), dx * 1.5 + (rnd() - 0.5) * 0.6, 0.4 + rnd() * 0.8, dz * 1.5 + (rnd() - 0.5) * 0.6, 0.5 + rnd() * 0.35, 0.035 + rnd() * 0.02, -0.5, 2);
    }
    for (let i = 0; i < 8; i++) fx.flames.add(x, y + 0.3, z, -dx * 6 + (rnd() - 0.5) * 3, rnd() * 2, -dz * 6 + (rnd() - 0.5) * 3, 0.4 + rnd() * 0.2, 0.25, -2, 3, 2.5, y);
    c.vfx.burst(x, y + 0.4, z, 1.6, glow, 0.25, true);
  };
  const tickDashers = (dt: number, follow: boolean) => {
    for (const d of dashers) {
      if (d.t <= 0) continue;
      d.t -= dt;
      if (follow && d.live) { const p = c.body.pos; d.x = p.x; d.y = p.y; d.z = p.z; }
      else { d.x += d.dx * DASH_SPEED * dt; d.y += d.dy * DASH_SPEED * dt; d.z += d.dz * DASH_SPEED * dt; }
      const g = c.groundY(d.x, d.z);
      // jet flare from the heels
      for (let i = 0; i < 5; i++) fx.flames.add(d.x + (rnd() - 0.5) * 0.3, d.y + 0.25 + rnd() * 0.3, d.z + (rnd() - 0.5) * 0.3, -d.dx * 14 + (rnd() - 0.5) * 2, -1 + rnd() * 2, -d.dz * 14 + (rnd() - 0.5) * 2, 0.3 + rnd() * 0.15, 0.1 + rnd() * 0.06, -2, 4, 4, g);
      fx.embers.add(d.x, d.y + 0.4, d.z, -d.dx * 8 + (rnd() - 0.5) * 3, rnd() * 2, -d.dz * 8 + (rnd() - 0.5) * 3, 0.4, 0.03, 3, 1.5);
      d.zoneT -= dt;
      if (d.zoneT <= 0 && g > -50 && d.y - g < 1.5) {
        d.zoneT = 0.055;
        fx.tongues.add(d.x, g, d.z, 0.45, 0.8 + rnd() * 0.5, 2, 0.04);
        fx.scorch.add(d.x, g, d.z, 0.9, 4, 0.5);
        if (d.live) c.zone('fire', d.x, d.z, 1.2 * c.stats.size, 2, g);
      }
      if (d.t <= 0 && d.live && c.stats.evo3) {
        // Flashpoint
        const r = 3.5 * c.stats.size;
        boom(d.x, d.y, d.z, r);
        c.send('boom', [d.x, d.y, d.z, r]);
        c.area(d.x, d.z, r, 35, 9, d.y, 4);
        if (g > -50) c.zone('fire', d.x, d.z, r * 0.7, 3, g);
        c.vfx.shake = Math.max(c.vfx.shake, 0.25);
      }
    }
  };
  const boom = (x: number, y: number, z: number, r: number) => {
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
  const meteorFx = (x: number, y: number, z: number, r: number, live: boolean) => {
    // Your own meteor lands on you: a full fireball would fill the screen, so you see the ring and crater instead.
    if (!live) { fx.explode(x, y + 0.3, z, r * 0.8, y); c.vfx.burst(x, y + 0.5, z, r * 1.3, glow, 0.45); }
    c.vfx.burst(x, y + 0.1, z, r * 2, glow, 0.6, true);
    c.vfx.impact(El.Earth, x, y, z, r * 0.6, 1);
    fx.scorch.add(x, y, z, r * 1.15, 11, 1.6);
    // a crater of standing flames
    for (let i = 0; i < 16; i++) { const a = rnd() * Math.PI * 2, d = Math.sqrt(rnd()) * r * 0.9; const px = x + Math.cos(a) * d, pz = z + Math.sin(a) * d; fx.tongues.add(px, c.groundY(px, pz), pz, 0.5 + rnd() * 0.4, 0.9 + rnd() * 1.4, 4 + rnd() * 1.5, d * 0.03); }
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

  const tickAll = (dt: number) => {
    for (const s of streams) if (s.ttl > 0) { s.ttl -= dt; emitStream(s, dt); }
    tickDashers(dt, !remote);
    tickRings(dt);
    tickWilds(dt);
    fx.update(dt);
  };

  return {
    update(dt, inp: Input) {
      if (remote) return;
      const aim = inp.aim, b = c.body;

      // ---- LMB: tap = Ember Lash, hold = Flame Stream (with heat and a vent lockout)
      if (vent > 0) {
        vent -= dt;
        ventSendT -= dt;
        if (ventSendT <= 0) { ventSendT = 0.12; ventFx(aim.hx, aim.hy, aim.hz); c.send('vent', [aim.hx, aim.hy, aim.hz]); }
        heat = Math.max(0, vent / VENT);
        streaming = false; holdT = 0;
      } else if (inp.fire) {
        holdT += dt;
        if (holdT > TAP) {
          if (!streaming) { streaming = true; streamT = 0; tickT = 0; sendT = 0; zoneT = 0.25; c.io.cast('basic'); }
          streamT += dt;
          heat = Math.min(1, heat + dt / STREAM_HEAT);
          let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
          const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
          const half = 0.2 + Math.min(1, streamT / 1.5) * 0.3;
          const s = streams[0];
          s.x = aim.hx; s.y = aim.hy; s.z = aim.hz; s.dx = dx; s.dy = dy; s.dz = dz; s.half = half; s.ttl = 0.05;
          sendT -= dt;
          if (sendT <= 0) { sendT = 0.1; c.send('fs', [aim.hx, aim.hy, aim.hz, dx, dy, dz, half]); }
          // damage ticks in the cone
          tickT -= dt;
          if (tickT <= 0) {
            tickT = STREAM_TICK;
            const range = STREAM_RANGE * c.stats.size;
            for (const o of c.foes.targets()) {
              const ox = o.x - aim.hx, oy = o.y + o.h * 0.5 - aim.hy, oz = o.z - aim.hz;
              const d = Math.hypot(ox, oy, oz);
              if (d > range + o.r || d < 0.01) continue;
              const cos = (ox * dx + oy * dy + oz * dz) / d;
              if (cos < Math.cos(half + Math.atan2(o.r + 0.3, d))) continue;
              c.dealt(o.id, STREAM_DMG, 0.6, aim.hx, aim.hz, o.x, o.y + o.h, o.z);
            }
          }
          // now and then the stream sets the ground alight where it licks it
          zoneT -= dt;
          if (zoneT <= 0) {
            zoneT = 0.4;
            const d = Math.hypot(aim.ax - aim.hx, aim.ay - aim.hy, aim.az - aim.hz);
            const g = c.groundY(aim.ax, aim.az);
            if (d < STREAM_RANGE * c.stats.size + 0.5 && g > -50 && aim.ay - g < 0.6) {
              const zx = aim.ax + (rnd() - 0.5) * 1.2, zz = aim.az + (rnd() - 0.5) * 1.2;
              c.zone('fire', zx, zz, 1.1, 3, g);
              fx.scorch.add(zx, g, zz, 1.1, 5, 0.8);
            }
          }
          if (heat >= 1) {
            vent = VENT; streaming = false; holdT = 0;
            c.vfx.burst(aim.hx, aim.hy, aim.hz, 0.8, [2.4, 2.4, 2.4], 0.3);
          }
        }
      } else {
        if (inp.fireUp && !streaming && holdT > 0 && holdT <= TAP && c.useFire(LASH_RATE / c.info.basic.rate)) lash(aim);
        streaming = false; holdT = 0;
        heat = Math.max(0, heat - dt * 0.5);
      }
      c.charge = heat;

      // ---- RMB: Firebreak (hold and sweep)
      if (inp.techDown && !drawing && c.useTech()) {
        const g = c.groundY(aim.ax, aim.az);
        const reach = Math.hypot(aim.ax - aim.px, aim.az - aim.pz);
        let x = aim.ax, z = aim.az;
        if (g < -50 || reach > BREAK_REACH) { const l = reach || 1; x = aim.px + ((aim.ax - aim.px) / l) * Math.min(reach, 6); z = aim.pz + ((aim.az - aim.pz) / l) * Math.min(reach, 6); }
        c.techCd = BREAK_CD * c.stats.cd; // Firebreak cooldown (INFO says 6)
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

      // ---- Shift: Flare Dash
      if (inp.moveDown && c.useCharge()) {
        const look = b.look(v);
        const dy = Math.max(0, Math.min(0.3, look.y));
        const hl = Math.hypot(look.x, look.z) || 1;
        const dir = v.set((look.x / hl) * (1 - dy), dy, (look.z / hl) * (1 - dy)).normalize();
        b.dash(dir, DASH_SPEED, DASH_TIME);
        startDash(b.pos.x, b.pos.y, b.pos.z, dir.x, dir.y, dir.z, true);
        c.send('dash', [b.pos.x, b.pos.y, b.pos.z, dir.x, dir.y, dir.z]);
        c.vfx.shake = Math.max(c.vfx.shake, 0.08);
      }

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
      startWild(sx, aim.py, sz, dx, dz, len, w, true);
      c.send('wf', [sx, aim.py, sz, dx, dz, len, w]);
      c.vfx.shake = Math.max(c.vfx.shake, 0.5);
    },

    slam(x, y, z, fall) {
      const r = 5 * c.stats.size;
      meteorFx(x, y, z, r, true);
      c.send('met', [x, y, z, r]);
      c.area(x, z, r * 0.85, 30 + Math.min(40, fall * 0.9), 9, y, 6);
      c.zone('fire', x, z, r * 0.8, 5, y);
      c.vfx.shake = Math.max(c.vfx.shake, 0.55);
    },

    remote(t, d) {
      if (t === 'lash') drawLash(d[0], d[1], d[2], d[3], d[4], d[5], d[6]);
      else if (t === 'fs') { const s = streams.find((q) => q.ttl > 0 && (q.x - d[0]) ** 2 + (q.z - d[2]) ** 2 < 4) ?? streams.find((q) => q.ttl <= 0) ?? streams[1]; s.x = d[0]; s.y = d[1]; s.z = d[2]; s.dx = d[3]; s.dy = d[4]; s.dz = d[5]; s.half = d[6]; s.ttl = 0.12; }
      else if (t === 'vent') ventFx(d[0], d[1], d[2]);
      else if (t === 'fb') breakPoint(d[0], d[1], d[2], BREAK_LIFE);
      else if (t === 'ring') ringFlare(d[0], d[1], d[2], d[3]);
      else if (t === 'dash') startDash(d[0], d[1], d[2], d[3], d[4], d[5], false);
      else if (t === 'boom') boom(d[0], d[1], d[2], d[3]);
      else if (t === 'comet') cometTrail(d[0], d[1], d[2]);
      else if (t === 'met') meteorFx(d[0], d[1], d[2], d[3], false);
      else if (t === 'wf') startWild(d[0], d[1], d[2], d[3], d[4], d[5], d[6], false);
    },
    tickRemote(dt) { tickAll(dt); },
  };
}

function ease(k: number): number { const q = Math.min(1, Math.max(0, k)); return 1 - (1 - q) ** 3; }

export const _fireEl = El.Fire;
