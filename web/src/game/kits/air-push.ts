import type { Combat, Crit, Target } from '../combat';
import { El, INFO } from '../elements';
import { poiseDecay, poiseScale } from '../enemies';
import { DYN_PILLARS, ISLANDS, PILLARS, islandAt } from '../level';

/**
 * Air's pushes as a skill, not a leaf blower.
 *  - Poise: the host gives every enemy knockback resistance (enemies.ts). This mirrors it locally for my own
 *    pushes, so I can see when a foe has planted its feet (dust skids at its heel, it leans into the wind).
 *  - Impact: a foe I sent flying that slams into a wall, a pillar or another foe takes bonus damage, and the
 *    foe it hit is bowled over too. Pushing someone into something is the payoff; pushing forever is not.
 */

interface Rec { acc: number; t: number; braceT: number; fly: number; dx: number; dz: number; k: number; done: boolean }

const BRUTE_R = 1.0, BOSS_R = 2.5;
const AIR_HEX = '#' + INFO[El.Air].color.toString(16).padStart(6, '0');

export interface PushFx {
  streak: (x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, w: number, len: number, drag?: number) => unknown;
  sand: (x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, size?: number) => unknown;
}

export function pushTracker(c: Combat, f: PushFx) {
  const recs = new Map<number, Rec>();
  let clock = 0;
  const rnd = Math.random;

  /** The foe digs its heels in: dust skids behind its feet, pebbles kicked up, a few streaks breaking around it. */
  const braceFx = (x: number, y: number, z: number, r: number, dx: number, dz: number) => {
    for (const sd of [-1, 1]) {
      const fx = x - dz * sd * r * 0.55 + dx * r * 0.3, fz = z + dx * sd * r * 0.55 + dz * r * 0.3;
      for (let i = 0; i < 2; i++) c.vfx.dust.add(fx, y + 0.12, fz, dx * (1.5 + rnd()) - dz * sd * 0.8, 0.35 + rnd() * 0.3, dz * (1.5 + rnd()) + dx * sd * 0.8, 0.45 + rnd() * 0.2, 0.28 + r * 0.15, -0.2, 2.6, 1.3);
      for (let i = 0; i < 2; i++) f.sand(fx, y + 0.1, fz, dx * (2 + rnd() * 2), 1.5 + rnd() * 2, dz * (2 + rnd() * 2), 0.5);
    }
    // the wind splitting around a braced body
    for (let i = 0; i < 4; i++) {
      const sd = i % 2 ? 1 : -1, h = y + 0.5 + rnd() * 1.2;
      f.streak(x - dx * r - dz * sd * r * 0.6, h, z - dz * r + dx * sd * r * 0.6, dx * 9 - dz * sd * 4, 0.5, dz * 9 + dx * sd * 4, 0.22, 0.05, 0.8, 4);
    }
  };

  /** Bodies colliding: a burst of dust and debris at the contact point, a ring of air. Also drawn for teammates. */
  const impactFx = (x: number, y: number, z: number, big: number) => {
    c.vfx.juice.hit(El.Air, x, y, z, 1.2 + big); // juice.ts: flash, debris, decal, linger, shake
    c.vfx.burst(x, y + 0.1, z, 1.6 + big, [1.6, 2.4, 2.0], 0.25, true);
    for (let i = 0; i < 8; i++) {
      const a = rnd() * Math.PI * 2;
      c.vfx.dust.add(x + Math.cos(a) * 0.4, y + 0.4 + rnd() * 0.6, z + Math.sin(a) * 0.4, Math.cos(a) * 4, 0.8 + rnd(), Math.sin(a) * 4, 0.6, 0.4 + rnd() * 0.3, -0.3, 2.4, 1.6);
    }
    for (let i = 0; i < 6; i++) c.vfx.rocks.add(x, y + 0.8, z, (rnd() - 0.5) * 7, 3 + rnd() * 4, (rnd() - 0.5) * 7, 0.9, 0.06 + rnd() * 0.08, 22);
    for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; f.streak(x, y + 0.9, z, Math.cos(a) * 10, (rnd() - 0.5) * 3, Math.sin(a) * 10, 0.25, 0.07, 0.9, 5); }
  };

  const rec = (id: number): Rec => {
    let r = recs.get(id);
    if (!r) { r = { acc: 0, t: clock, braceT: 0, fly: 0, dx: 0, dz: 0, k: 0, done: true }; recs.set(id, r); }
    return r;
  };

  return {
    /**
     * Hit `o` with a push of strength `knock` along (dx, dz). Returns the push the foe actually feels (after poise),
     * so callers can scale their own effects. Damage and the push itself go through c.dealt as usual.
     */
    push(o: Target, dmg: number, knock: number, dx: number, dz: number, y: number, up = 0, crit: Crit | null = null): number {
      if (o.r > BOSS_R) { c.dealt(o.id, dmg, knock, o.x - dx * 2, o.z - dz * 2, o.x, y, o.z, up, crit); return 0; }
      const r = rec(o.id);
      r.acc = poiseDecay(r.acc, clock - r.t); r.t = clock;
      const s = poiseScale(r.acc);
      r.acc += knock * (o.r > BRUTE_R ? 0.3 : 1);
      const eff = knock * s * (o.r > BRUTE_R ? 0.3 : 1);
      c.dealt(o.id, dmg, knock, o.x - dx * 2, o.z - dz * 2, o.x, y, o.z, up, crit);
      if (s < 0.45) {
        if (clock - r.braceT > 0.22) { r.braceT = clock; braceFx(o.x, o.y, o.z, o.r, dx, dz); c.send('brc', [o.x, o.y, o.z, o.r, dx, dz]); }
      } else if (eff >= 2.5) {
        // it's flying: watch for what it slams into
        r.fly = 0.45 + eff * 0.03; r.dx = dx; r.dz = dz; r.k = eff; r.done = false;
      }
      return eff;
    },

    /** Every frame (local only): did anything I launched hit a wall, a pillar or another foe? */
    tick(dt: number, targets: Target[] | null) {
      clock += dt;
      let any = false;
      for (const r of recs.values()) if (!r.done) { any = true; break; }
      if (!any) {
        // forget foes that have recovered fully (keeps the map small over a long run)
        if (recs.size > 64) for (const [id, r] of recs) if (clock - r.t > 4) recs.delete(id);
        return;
      }
      const list = targets ?? c.foes.targets();
      for (const [id, r] of recs) {
        if (r.done) continue;
        r.fly -= dt;
        if (r.fly <= 0) { r.done = true; continue; }
        let o: Target | null = null;
        for (const q of list) if (q.id === id) { o = q; break; }
        if (!o) { r.done = true; continue; }
        const big = Math.min(1.5, r.k / 6);
        let hitX = 0, hitZ = 0, wall = false, other: Target | null = null;
        // another foe in the way
        for (const q of list) {
          if (q.id === id) continue;
          const ex = q.x - o.x, ez = q.z - o.z, rr = o.r + q.r + 0.35;
          if (ex * ex + ez * ez < rr * rr && ex * r.dx + ez * r.dz > 0) { other = q; hitX = (o.x + q.x) / 2; hitZ = (o.z + q.z) / 2; break; }
        }
        if (!other) {
          // a wall: the ground ends just ahead (canyon wall), the island edge, or a stone pillar
          const ax = o.x + r.dx * (o.r + 0.5), az = o.z + r.dz * (o.r + 0.5);
          if (c.groundY(ax, az) < -50) wall = true;
          const ii = islandAt(o.x, o.z), isl = ii >= 0 ? ISLANDS[ii] : null;
          if (!wall && isl) {
            const ox = o.x - isl.x, oz = o.z - isl.z, od = Math.hypot(ox, oz) || 1;
            if (od > isl.r - o.r - 0.6 && (ox * r.dx + oz * r.dz) / od > 0.35) wall = true;
          }
          if (!wall) for (const p of PILLARS) if ((ax - p.x) ** 2 + (az - p.z) ** 2 < p.r * p.r) { wall = true; break; }
          if (!wall) for (const p of DYN_PILLARS) if (o.y < p.top - 0.3 && (ax - p.x) ** 2 + (az - p.z) ** 2 < p.r * p.r) { wall = true; break; }
          if (wall) { hitX = ax; hitZ = az; }
        }
        if (!other && !wall) continue;
        r.done = true;
        const dmg = Math.round(12 + r.k * 2.4) * (wall ? 1.25 : 1);
        c.dealt(o.id, dmg, 0, hitX, hitZ, o.x, o.y + o.h + 0.4, o.z);
        if (other) {
          // bowled over: the foe it crashed into takes a share and flies on (it has its own poise)
          const r2 = rec(other.id);
          r2.acc = poiseDecay(r2.acc, clock - r2.t); r2.t = clock;
          const k2 = r.k * 0.75 * poiseScale(r2.acc);
          r2.acc += r.k * 0.75;
          c.dealt(other.id, Math.round(dmg * 0.7), r.k * 0.75, o.x, o.z, other.x, other.y + other.h + 0.4, other.z);
          if (k2 >= 2.5) { r2.fly = 0.35; r2.dx = r.dx; r2.dz = r.dz; r2.k = k2; r2.done = false; }
        }
        const y = o.y;
        impactFx(hitX, y, hitZ, big);
        c.vfx.number(hitX, y + o.h + 1.1, hitZ, 'IMPACT', AIR_HEX, true);
        c.vfx.shake = Math.max(c.vfx.shake, 0.12);
        c.send('imp', [hitX, y, hitZ, big]);
      }
    },

    remote(t: string, d: number[]): boolean {
      if (t === 'brc') { braceFx(d[0], d[1], d[2], d[3], d[4], d[5]); return true; }
      if (t === 'imp') { impactFx(d[0], d[1], d[2], d[3]); return true; }
      return false;
    },
  };
}
