import type { Aim, Combat, Input } from '../combat';
import { El } from '../elements';
import type { Kit } from './kit';

/**
 * WATER, "The Tide": control, positioning, setup. Steer water with your hands and ride it.
 *  LMB tap   Water Whip: sweeping lash (3-hit combo, the third throws enemies up). Soaks.
 *  LMB hold  Guided Orb: a water orb follows your crosshair while held; release to burst it into a puddle.
 *  RMB       Tide Push: a breaking wave rolls forward, shoving enemies back and leaving a wet strip.
 *  Shift     Wave Ride (hold): water surges under your feet; hold Space to build the column higher; lob off the top.
 *  C         Breaker: land as a wave; big puddle and knockback.
 *  Q         King Tide: flood around you; enemies soaked and slowed, allies heal, your meter refills.
 * Evolutions: evo1 orb splits into 3 bolts on burst; evo2 Wave Ride leaves a puddle trail; evo3 Tide Push returns, dragging enemies back.
 */
export function waterKit(c: Combat, remote: boolean): Kit {
  let combo = 0, comboT = 0, holdT = 0;
  let orb: { id: number; x: number; y: number; z: number; t: number; hitT: Map<number, number>; sendT: number } | null = null;
  let tide: { x: number; y: number; z: number; dx: number; dz: number; d: number; len: number; w: number; hit: Set<number>; mark: number; back: boolean } | null = null;
  let flood: { x: number; y: number; z: number; t: number; tick: number } | null = null;

  const burstOrb = () => {
    const o = orb;
    if (!o) return;
    orb = null;
    c.fireCd = 0.45;
    const power = 1 + Math.min(1, o.t / 2);
    const r = 2.6 * power * c.stats.size;
    c.vfx.orbEnd(o.id);
    c.io.fx({ k: 'o', id: o.id, p: [0, 0, 0], r: 0, end: true });
    c.fxBurst(o.x, o.y, o.z, r);
    c.area(o.x, o.z, r, 12 + 16 * power, 7, o.y, 3 * power);
    c.zone('water', o.x, o.z, 1.2 + power, 8);
    c.vfx.shake = Math.max(c.vfx.shake, 0.1 * power);
    if (c.stats.evo1) {
      for (let i = 0; i < 3; i++) {
        const a = (i / 3) * Math.PI * 2 + Math.random();
        c.vfx.addProj({ el: El.Water, x: o.x, y: o.y + 0.3, z: o.z, vx: Math.cos(a) * 16, vy: 3, vz: Math.sin(a) * 16, life: 0.8, dmg: 14, r: 0.3, splash: 1.6, pierce: false, mine: true, scale: 1, grav: 8, knock: 3, up: 0 });
      }
    }
  };

  const whip = (aim: Aim) => {
    combo = combo % 3 + 1; comboT = 1.1;
    const big = combo === 3;
    c.shoot(aim, { scale: big ? 2.6 : 1, speed: c.info.basic.speed * (big ? 0.8 : 1), dmg: c.info.basic.dmg * (big ? 2 : 1), up: big ? 9 : 0, knock: 4 });
    if (big) c.vfx.shake = Math.max(c.vfx.shake, 0.12);
  };

  const tickOrb = (dt: number, aim: Aim) => {
    const o = orb;
    if (!o) return;
    o.t += dt;
    const r = 0.45 + Math.min(0.35, o.t * 0.12);
    let dx = aim.ax - o.x, dy = aim.ay - o.y, dz = aim.az - o.z;
    const l = Math.hypot(dx, dy, dz);
    const sp = Math.min(16, l * 6);
    if (l > 0.01) { dx /= l; dy /= l; dz /= l; o.x += dx * sp * dt; o.y += dy * sp * dt; o.z += dz * sp * dt; }
    const gy = c.groundY(o.x, o.z);
    if (o.y < gy + r) o.y = gy + r;
    for (const e of c.foes.targets()) {
      if ((e.x - o.x) ** 2 + (e.z - o.z) ** 2 < (e.r + r) ** 2 && o.y > e.y - 0.3 && o.y < e.y + e.h + 0.5) {
        const last = o.hitT.get(e.id) ?? -1;
        if (o.t - last > 0.4) { o.hitT.set(e.id, o.t); c.dealt(e.id, 7, 1.5, o.x - dx, o.z - dz, e.x, e.y + e.h, e.z); }
      }
    }
    c.vfx.orb(o.id, o.x, o.y, o.z, r);
    c.charge = Math.min(1, o.t / 2);
    o.sendT -= dt;
    if (o.sendT <= 0) { o.sendT = 0.08; c.io.fx({ k: 'o', id: o.id, p: [o.x, o.y, o.z].map((v) => Math.round(v * 100) / 100), r: Math.round(r * 100) / 100 }); }
    if (o.t > 4) burstOrb();
  };

  const tickTide = (dt: number) => {
    const t = tide;
    if (!t) return;
    const prev = t.d;
    t.d = Math.min(t.len, t.d + dt * 20);
    const nx = -t.dz, nz = t.dx;
    for (const e of c.foes.targets()) {
      if (t.hit.has(e.id)) continue;
      const rx = e.x - t.x, rz = e.z - t.z;
      const along = rx * t.dx + rz * t.dz, side = rx * nx + rz * nz;
      if (along > prev - 1.5 && along < t.d + 1 && Math.abs(side) < t.w / 2 + e.r && Math.abs(e.y - t.y) < 4) {
        t.hit.add(e.id);
        // a returning wave (evo3) pulls them back toward you instead
        const from = t.back ? 1 : -1;
        c.dealt(e.id, c.info.tech.dmg, 14, e.x + from * t.dx * 3, e.z + from * t.dz * 3, e.x, e.y + e.h, e.z, 3);
      }
    }
    while (t.mark <= t.d) { c.zone('water', t.x + t.dx * t.mark, t.z + t.dz * t.mark, 2.2, 7); t.mark += 3.5; }
    if (t.d >= t.len) {
      if (c.stats.evo3 && !t.back) {
        const ex = t.x + t.dx * t.len, ez = t.z + t.dz * t.len;
        tide = { ...t, x: ex, z: ez, dx: -t.dx, dz: -t.dz, d: 0, hit: new Set(), mark: 99, back: true };
        c.vfx.wave(ex, t.y, ez, -t.dx, -t.dz, t.len, t.w);
        c.io.fx({ k: 'w', p: [ex, t.y, ez], d: [-t.dx, -t.dz], len: t.len, w: t.w });
      } else tide = null;
    }
  };

  const tickFlood = (dt: number) => {
    const f = flood;
    if (!f) return;
    f.t -= dt; f.tick -= dt;
    if (f.tick <= 0) {
      f.tick = 0.5;
      c.area(f.x, f.z, 12, 8, 1.5, f.y);
      c.io.heal(f.x, f.z, 12, 6);
      const b = c.body;
      if ((b.pos.x - f.x) ** 2 + (b.pos.z - f.z) ** 2 < 144) c.charges = Math.min(c.info.move.charges, c.charges + 0.6);
      for (let i = 0; i < 3; i++) { const a = Math.random() * Math.PI * 2, d = Math.random() * 11; c.vfx.impact(El.Water, f.x + Math.cos(a) * d, f.y + 0.1, f.z + Math.sin(a) * d, 0.8, 0.5); }
    }
    if (f.t <= 0) flood = null;
  };

  return {
    regenMul: () => (c.wet(c.body.pos.x, c.body.pos.z) ? 2 : 1),
    meterBusy: () => c.body.riding,

    update(dt, inp: Input) {
      if (remote) return;
      const aim = inp.aim, b = c.body;
      comboT -= dt;
      if (comboT <= 0) combo = 0;
      // LMB: tap = whip, hold = guided orb
      if (inp.fire) {
        holdT += dt;
        if (!orb && holdT > 0.2 && c.fireCd <= 0) {
          orb = { id: (Math.random() * 1e9) | 0, x: aim.hx, y: aim.hy, z: aim.hz, t: 0, hitT: new Map(), sendT: 0 };
          c.io.cast('basic');
        }
      } else {
        if (inp.fireUp && !orb && holdT <= 0.2 && c.useFire()) whip(aim);
        if (orb) burstOrb();
        holdT = 0;
        c.charge = 0;
      }
      tickOrb(dt, aim);
      // RMB: Tide Push
      if (inp.tech && c.useTech()) {
        const lx = aim.ax - aim.px, lz = aim.az - aim.pz, l = Math.hypot(lx, lz) || 1;
        const size = c.stats.size, dx = lx / l, dz = lz / l, len = 15 * size, w = 6.5 * size;
        tide = { x: aim.px, y: aim.py, z: aim.pz, dx, dz, d: 0, len, w, hit: new Set(), mark: 1.5, back: false };
        c.vfx.wave(aim.px, aim.py, aim.pz, dx, dz, len, w);
        c.io.fx({ k: 'w', p: [aim.px, aim.py, aim.pz].map((v) => Math.round(v * 100) / 100), d: [dx, dz], len, w });
        c.io.heal(aim.px, aim.pz, 5, 12);
        c.vfx.shake = Math.max(c.vfx.shake, 0.12);
      }
      tickTide(dt);
      // Shift (hold): Wave Ride
      const ride = inp.move && c.charges > (b.riding ? 0 : 0.35);
      if (ride) {
        if (!b.riding) { c.io.cast('move'); c.fxBurst(b.pos.x, b.pos.y + 0.2, b.pos.z, 1.6); }
        b.ride();
        c.charges = Math.max(0, c.charges - dt);
        c.vfx.column('me', b.pos.x, b.pos.y, b.pos.z);
        if (c.stats.evo2 && Math.random() < dt * 6) c.zone('water', b.pos.x, b.pos.z, 1.2, 5);
      }
      tickFlood(dt);
    },

    ultimate(aim) {
      flood = { x: aim.px, y: aim.py, z: aim.pz, t: 8, tick: 0 };
      c.zone('water', aim.px, aim.pz, 12, 8, aim.py);
      c.fxBurst(aim.px, aim.py + 0.3, aim.pz, 12, true);
      c.vfx.wave(aim.px, aim.py, aim.pz, 0, 1, 12, 8); c.vfx.wave(aim.px, aim.py, aim.pz, 0, -1, 12, 8);
      c.vfx.wave(aim.px, aim.py, aim.pz, 1, 0, 12, 8); c.vfx.wave(aim.px, aim.py, aim.pz, -1, 0, 12, 8);
      c.area(aim.px, aim.pz, 12, c.info.ult.dmg * 0.5, 10, aim.py, 4);
    },

    slam(x, y, z, fall) {
      const r = (4 + Math.min(2.5, fall / 18)) * c.stats.size;
      c.fxBurst(x, y + 0.2, z, r, true);
      c.zone('water', x, z, r, 9, y);
      c.area(x, z, r, 22 + Math.min(40, fall * 0.9), 10, y, 6);
    },
  };
}
