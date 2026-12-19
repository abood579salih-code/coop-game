import type { Aim, Combat, Input } from '../combat';
import { El } from '../elements';
import type { Kit } from './kit';

/**
 * WATER, "The Tide": flow and momentum. Keep moving, keep the rhythm, and the water keeps up.
 *  LMB       Water Whip: instant lash on click. Click in rhythm (not too fast, not too slow) for FLOW hits
 *            that hit harder; every third hit in a row lashes wide and throws enemies up. Hold = steady lashing.
 *  RMB hold  Current: a stream of water bends toward your crosshair while you hold; let go to crash it down.
 *  Shift     Surf (hold): a wave rises under you. Speed carries over, carving costs a little, downhill and
 *            puddles add. Space hops off the crest (higher when faster); keep Shift held and the wave catches
 *            you again on the way down, a bit faster each time (surf chain). Surfing into enemies at speed hits them.
 *  C         Breaker: land as a wave; puddle and knockback.
 *  Q         Riptide: ride a huge fast wave for a few seconds, ploughing enemies ahead of you, then crash.
 * Evolutions: evo1 stream crash throws 3 bolts; evo2 surf leaves puddles; evo3 hopping off splashes a burst.
 */
export function waterKit(c: Combat, remote: boolean): Kit {
  let combo = 0, lastWhip = -9, clock = 0;
  let stream: { id: number; x: number; y: number; z: number; vx: number; vy: number; vz: number; t: number; hitT: Map<number, number>; sendT: number } | null = null;
  let ultT = 0, ultTick = 0;
  const rideHit = new Map<number, number>();
  // the stream's body: blobs of water trailing behind its head
  const TRAIL = 11;
  const trail: number[][] = [];
  let trailT = 0;

  const handPoints = (aim: Aim, out: number[][]) => {
    // both palms, in world space, from where you stand and look
    const fx = aim.ax - aim.px, fz = aim.az - aim.pz, l = Math.hypot(fx, fz) || 1;
    const dx = fx / l, dz = fz / l, rx = -dz, rz = dx;
    out[0] = [aim.px + dx * 0.55 + rx * 0.4, aim.py + 1.15, aim.pz + dz * 0.55 + rz * 0.4, dx, dz];
    out[1] = [aim.px + dx * 0.55 - rx * 0.4, aim.py + 1.15, aim.pz + dz * 0.55 - rz * 0.4, dx, dz];
    return out;
  };
  const hands: number[][] = [[], []];

  const crash = () => {
    const s = stream;
    if (!s) return;
    stream = null;
    c.techCd = c.techCooldown();
    const power = 0.7 + Math.min(1, s.t / 1.5) * 0.6;
    const r = c.info.tech.radius * power * c.stats.size;
    c.vfx.orbEnd(s.id);
    for (let i = 1; i <= TRAIL; i++) c.vfx.orbEnd(s.id + i);
    trail.length = 0;
    c.io.fx({ k: 'o', id: s.id, p: [0, 0, 0], r: 0, end: true });
    c.fxBurst(s.x, s.y, s.z, r);
    c.area(s.x, s.z, r, c.info.tech.dmg * power, 8, s.y, 4 * power);
    c.zone('water', s.x, s.z, 1 + power * 0.5, 3.5);
    c.vfx.shake = Math.max(c.vfx.shake, 0.1 * power);
    if (c.stats.evo1) {
      for (let i = 0; i < 3; i++) {
        const a = (i / 3) * Math.PI * 2 + Math.random();
        c.vfx.addProj({ el: El.Water, x: s.x, y: s.y + 0.3, z: s.z, vx: Math.cos(a) * 16, vy: 3, vz: Math.sin(a) * 16, life: 0.8, dmg: 14, r: 0.3, splash: 1.6, pierce: false, mine: true, scale: 1, grav: 8, knock: 3, up: 0 });
      }
    }
  };

  const whip = (aim: Aim, held: boolean) => {
    const gap = clock - lastWhip;
    lastWhip = clock;
    // rhythm: a click 0.24-0.6 s after the last one keeps the flow going; too slow and the combo resets
    const flow = !held && gap > 0.24 && gap < 0.6;
    combo = gap < 1.0 ? combo + 1 : 1;
    const wide = combo % 3 === 0;
    const dmg = c.info.basic.dmg * (flow ? 1.4 : 1);
    if (wide) {
      for (const sp of [-0.22, 0, 0.22]) c.shoot(aim, { spread: sp, scale: 1.7, speed: c.info.basic.speed * 0.85, dmg: dmg * 1.2, up: 8, knock: 5 });
      c.vfx.shake = Math.max(c.vfx.shake, 0.1);
    } else c.shoot(aim, { scale: flow ? 1.35 : 1, dmg, knock: 3 });
    if (flow) c.fxBurst(aim.hx, aim.hy, aim.hz, 0.35);
  };

  const tickStream = (dt: number, aim: Aim, held: boolean) => {
    const s = stream;
    if (!s) return;
    s.t += dt;
    // a soft spring toward the crosshair: it bends and swings instead of snapping
    const kx = aim.ax - s.x, ky = aim.ay + 0.3 - s.y, kz = aim.az - s.z;
    s.vx += (kx * 55 - s.vx * 11) * dt; s.vy += (ky * 55 - s.vy * 11) * dt; s.vz += (kz * 55 - s.vz * 11) * dt;
    const sp = Math.hypot(s.vx, s.vy, s.vz), max = 26;
    if (sp > max) { s.vx *= max / sp; s.vy *= max / sp; s.vz *= max / sp; }
    s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt;
    const r = 0.42 + Math.min(0.3, s.t * 0.15);
    const gy = c.groundY(s.x, s.z);
    if (s.y < gy + r) s.y = gy + r;
    for (const e of c.foes.targets()) {
      if ((e.x - s.x) ** 2 + (e.z - s.z) ** 2 < (e.r + r + 0.2) ** 2 && s.y > e.y - 0.4 && s.y < e.y + e.h + 0.6) {
        const last = s.hitT.get(e.id) ?? -1;
        if (s.t - last > 0.35) { s.hitT.set(e.id, s.t); c.dealt(e.id, 8, 4, s.x - s.vx * 0.1, s.z - s.vz * 0.1, e.x, e.y + e.h, e.z); }
      }
    }
    c.vfx.orb(s.id, s.x, s.y, s.z, r);
    trailT -= dt;
    if (trailT <= 0) { trailT = 0.03; trail.unshift([s.x, s.y, s.z]); if (trail.length > TRAIL + 1) trail.pop(); }
    for (let i = 1; i <= TRAIL; i++) {
      const p = trail[Math.min(trail.length - 1, i - 1)];
      if (p) c.vfx.orb(s.id + i, p[0], p[1], p[2], r * (1.05 - i / (TRAIL + 3)));
    }
    // a ribbon of water from your hand to the head of the stream
    handPoints(aim, hands);
    const h = hands[0];
    for (let i = 0; i < 3; i++) {
      const k = Math.random();
      c.vfx.drops.add(h[0] + (s.x - h[0]) * k, h[1] + (s.y - h[1]) * k, h[2] + (s.z - h[2]) * k, s.vx * 0.2 + (Math.random() - 0.5), s.vy * 0.2, s.vz * 0.2 + (Math.random() - 0.5), 0.35, 0.09 + Math.random() * 0.06, 4);
    }
    c.charge = Math.min(1, s.t / 1.5);
    s.sendT -= dt;
    if (s.sendT <= 0) { s.sendT = 0.06; c.io.fx({ k: 'o', id: s.id, p: [s.x, s.y, s.z].map((v) => Math.round(v * 100) / 100), r: Math.round(r * 100) / 100 }); }
    if (!held || s.t > 3.5) crash();
  };

  // water pouring from your palms down into the wave while you surf
  const surfFx = (aim: Aim, big: boolean) => {
    const b = c.body;
    handPoints(aim, hands);
    for (const h of hands) {
      if (Math.random() < 0.8) c.vfx.drops.add(h[0], h[1] - 0.15, h[2], b.vel.x * 0.6 + (Math.random() - 0.5) * 1.5, -3 - Math.random() * 3, b.vel.z * 0.6 + (Math.random() - 0.5) * 1.5, 0.35, 0.08 + Math.random() * 0.07, 10);
    }
    // Riptide: a curling crest of white water ahead of you
    if (big) {
      const vl = Math.hypot(b.vel.x, b.vel.z) || 1, fx = b.vel.x / vl, fz = b.vel.z / vl;
      for (let i = 0; i < 5; i++) {
        const side = (Math.random() - 0.5) * 5;
        c.vfx.foam.add(b.pos.x + fx * 3 - fz * side, b.pos.y - 1.6 + Math.random() * 0.6, b.pos.z + fz * 3 + fx * side, fx * 4 + (Math.random() - 0.5) * 2, 4 + Math.random() * 4, fz * 4 + (Math.random() - 0.5) * 2, 0.7, 0.5 + Math.random() * 0.3, 10);
        c.vfx.drops.add(b.pos.x + fx * 2.5 - fz * side, b.pos.y - 1.2, b.pos.z + fz * 2.5 + fx * side, fx * 6, 6 + Math.random() * 3, fz * 6, 0.6, 0.14, 14);
      }
    }
    // spray thrown off the sides of the wave, more when carving
    const side = b.carve, n = big ? 4 : 1 + Math.round(Math.abs(side) * 2);
    for (let i = 0; i < n; i++) {
      const sx = -b.vel.z, sz = b.vel.x, sl = Math.hypot(sx, sz) || 1, sgn = side !== 0 ? -Math.sign(side) : (Math.random() < 0.5 ? -1 : 1);
      c.vfx.foam.add(b.pos.x, b.pos.y - 0.6, b.pos.z, (sx / sl) * sgn * (3 + Math.random() * 3) - b.vel.x * 0.2, 2 + Math.random() * 3, (sz / sl) * sgn * (3 + Math.random() * 3) - b.vel.z * 0.2, 0.6, big ? 0.45 : 0.28, 9);
    }
  };

  // surfing into enemies at speed slams them aside
  const rideHits = (r: number, minSpd: number, dmg: number, up: number) => {
    const b = c.body;
    if (b.surfSpd < minSpd) return;
    for (const e of c.foes.targets()) {
      if ((e.x - b.pos.x) ** 2 + (e.z - b.pos.z) ** 2 > (e.r + r) ** 2 || Math.abs(e.y - (b.pos.y - 1.2)) > 2.5) continue;
      const last = rideHit.get(e.id) ?? -9;
      if (clock - last < 0.5) continue;
      rideHit.set(e.id, clock);
      c.dealt(e.id, dmg, 10, b.pos.x - b.vel.x * 0.2, b.pos.z - b.vel.z * 0.2, e.x, e.y + e.h, e.z, up);
    }
  };

  return {
    regenMul: () => (c.wet(c.body.pos.x, c.body.pos.z) ? 2 : 1),
    meterBusy: () => c.body.riding,

    update(dt, inp: Input) {
      if (remote) return;
      clock += dt;
      const aim = inp.aim, b = c.body;
      // LMB: Water Whip
      if (inp.fireDown && c.useFire(1.6)) whip(aim, false);
      else if (inp.fire && !inp.fireDown && c.useFire()) whip(aim, true);
      // RMB: Current (hold to steer)
      if (inp.techDown && !stream && c.techCd <= 0) {
        stream = { id: (Math.random() * 1e9) | 0, x: aim.hx, y: aim.hy, z: aim.hz, vx: 0, vy: 0, vz: 0, t: 0, hitT: new Map(), sendT: 0 };
        const dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz, l = Math.hypot(dx, dy, dz) || 1;
        stream.vx = (dx / l) * 18; stream.vy = (dy / l) * 18; stream.vz = (dz / l) * 18;
        c.io.cast('tech');
      }
      tickStream(dt, aim, inp.tech);
      if (!stream) c.charge = 0;

      // Shift: Surf. Riptide (ultimate) rides for you.
      const wantRide = ultT > 0 || (inp.move && c.charges > (b.riding ? 0 : 0.35));
      if (wantRide && b.ride(ultT > 0 ? 1 : 0)) {
        if (!b.riding) { c.io.cast('move'); c.fxBurst(b.pos.x, b.pos.y - 0.3, b.pos.z, 1.4); }
        const wet = c.wet(b.pos.x, b.pos.z);
        if (ultT <= 0) c.charges = wet ? Math.min(c.info.move.charges, c.charges + dt * 0.5) : Math.max(0, c.charges - dt * 0.85);
        if (wet) b.surfSpd = Math.min(25, b.surfSpd + dt * 9);
        c.vfx.column('me', b.pos.x, b.pos.y, b.pos.z);
        surfFx(aim, ultT > 0);
        rideHits(ultT > 0 ? 3.2 : 1.4, ultT > 0 ? 0 : 14, ultT > 0 ? c.info.ult.dmg * 0.12 : 6 + b.surfSpd * 0.6, ultT > 0 ? 6 : 3);
        if (c.stats.evo2 && Math.random() < dt * 5) c.zone('water', b.pos.x, b.pos.z, 1.1, 4);
      }
      if (b.hopped) {
        // hop off the crest: a splash under your feet
        c.fxBurst(b.pos.x, b.pos.y - 0.8, b.pos.z, 1.2);
        for (let i = 0; i < 10; i++) c.vfx.drops.add(b.pos.x, b.pos.y - 0.8, b.pos.z, (Math.random() - 0.5) * 6, 2 + Math.random() * 4, (Math.random() - 0.5) * 6, 0.6, 0.12, 12);
        if (c.stats.evo3) c.area(b.pos.x, b.pos.z, 3.2, 18, 9, b.pos.y - 1.5, 2);
      }
      if (b.riding && b.chain >= 2 && b.surfSpd > 15 && Math.random() < dt * 0.5) c.vfx.number(b.pos.x, b.pos.y + 1.2, b.pos.z, `FLOW x${b.chain}`, '#9fe3ff');

      // Riptide timer
      if (ultT > 0) {
        ultT -= dt; ultTick -= dt;
        if (ultTick <= 0) { ultTick = 0.5; c.io.heal(b.pos.x, b.pos.z, 6, 5); }
        if (ultT <= 0) {
          const r = 6 * c.stats.size;
          c.fxBurst(b.pos.x, b.pos.y - 1, b.pos.z, r, true);
          c.area(b.pos.x, b.pos.z, r, c.info.ult.dmg * 0.6, 12, b.pos.y - 2, 6);
          c.zone('water', b.pos.x, b.pos.z, 3.5, 4, b.pos.y - 2);
          c.vfx.shake = Math.max(c.vfx.shake, 0.35);
        }
      }
    },

    ultimate() {
      ultT = 4; ultTick = 0;
      const b = c.body;
      c.fxBurst(b.pos.x, b.pos.y, b.pos.z, 3, true);
      c.vfx.shake = Math.max(c.vfx.shake, 0.2);
    },

    slam(x, y, z, fall) {
      const r = (4 + Math.min(2.5, fall / 18)) * c.stats.size;
      c.fxBurst(x, y + 0.2, z, r, true);
      c.zone('water', x, z, r * 0.6, 4, y);
      c.area(x, z, r, 22 + Math.min(40, fall * 0.9), 10, y, 6);
    },
  };
}
