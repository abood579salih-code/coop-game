import * as THREE from 'three/webgpu';
import { El, INFO } from './elements';
import type { EnemyView } from './enemyView';
import type { Vfx } from './vfx';
import type { ZoneMsg } from './zones';

/**
 * The local player's moves. Each player simulates their own attacks and movement powers,
 * draws them, tells others what to draw (fx), and reports hits to the host, who owns enemy health.
 *
 * Every element has: LMB basic (Earth charges, Water combos, others mark the ground),
 * RMB technique, Q ultimate, Shift movement power, C-in-the-air slam.
 */

export interface Stats {
  dmg: number; rate: number; cd: number; size: number; maxHp: number; speed: number; ultGain: number;
  evo1: boolean; evo2: boolean;
}
export const baseStats = (): Stats => ({ dmg: 1, rate: 1, cd: 1, size: 1, maxHp: 100, speed: 1, ultGain: 1, evo1: false, evo2: false });

/** Network effect message so other players see my attacks. */
export type Fx =
  | { k: 'p'; e: El; o: number[]; v: number[]; s: number; g: number }
  | { k: 'b'; pts: number[] }
  | { k: 'x'; e: El; p: number[]; r: number; ring?: boolean }
  | { k: 's'; p: number[]; r: number };

export interface HitRow { id: number; el: El; dmg: number; knock: number; sx: number; sz: number; up: number }

export interface MoveBody {
  pos: THREE.Vector3; vel: THREE.Vector3; grounded: boolean; canGlide: boolean;
  look: (out: THREE.Vector3) => THREE.Vector3;
  impulse: (x: number, y: number, z: number, set?: boolean) => void;
  dash: (dir: THREE.Vector3, speed: number, time: number) => void;
}

export interface CombatIO {
  hit: (h: HitRow) => void;
  fx: (f: Fx) => void;
  heal: (x: number, z: number, r: number, amount: number) => void;
  blink: (dx: number, dz: number) => { x: number; y: number; z: number };
  cast: (kind: 'basic' | 'tech' | 'ult' | 'move') => void;
  zone: (z: ZoneMsg) => void;
  body: MoveBody;
}

export interface Aim { hx: number; hy: number; hz: number; ax: number; ay: number; az: number; px: number; py: number; pz: number }

const v1 = new THREE.Vector3();

export class Combat {
  stats = baseStats();
  ult = 0;
  techCd = 0;
  charges: number;
  charge = 0; // earth: how long the boulder has charged (0..1.2 s)
  private fireCd = 0;
  private fireHeld = false;
  private combo = 0;
  private comboT = 0;
  private shots = 0;
  private boltCount = 0;
  private trailT = 0;
  private trailNext = 0;
  private storm: { t: number; left: number; x: number; z: number } | null = null;
  private meteor: { t: number; x: number; y: number; z: number } | null = null;

  constructor(public el: El, private vfx: Vfx, private foes: EnemyView, private io: CombatIO) {
    this.charges = INFO[el].move.charges;
    io.body.canGlide = el === El.Air;
  }

  get info() { return INFO[this.el]; }
  techCooldown(): number { return this.info.tech.cd * this.stats.cd; }
  groundY: (x: number, z: number) => number = () => 0;

  update(dt: number, fire: boolean, tech: boolean, ult: boolean, move: boolean, aim: Aim): void {
    this.fireCd -= dt;
    this.techCd = Math.max(0, this.techCd - dt);
    this.comboT -= dt;
    if (this.comboT <= 0) this.combo = 0;
    const m = this.info.move;
    this.charges = Math.min(m.charges, this.charges + (dt * this.stats.speed) / m.cd);

    if (this.el === El.Earth) {
      // hold to grow the boulder, release to throw
      if (fire && this.fireCd <= 0) this.charge = Math.min(1.2, this.charge + dt);
      else if (!fire && this.fireHeld && this.charge > 0) {
        this.fireCd = 1 / (this.info.basic.rate * this.stats.rate);
        this.io.cast('basic');
        const c = this.charge / 1.2;
        this.shoot(aim, 0, 1.2 + c * 1.6, 1 - c * 0.25, 1 + c * 2.2, 1 + c);
        this.charge = 0;
      }
    } else if (fire && this.fireCd <= 0) {
      this.fireCd = 1 / (this.info.basic.rate * this.stats.rate);
      this.io.cast('basic');
      this.basic(aim);
    }
    this.fireHeld = fire;
    if (tech && this.techCd <= 0) { this.techCd = this.techCooldown(); this.io.cast('tech'); this.technique(aim); }
    if (ult && this.ult >= 1) { this.ult = 0; this.io.cast('ult'); this.ultimate(aim); }
    if (move && this.charges >= 1) { this.charges -= 1; this.io.cast('move'); this.movement(); }
    this.tickTrail(dt);
    this.collide();
    this.tickUlt(dt);
  }

  /** Remote players' attacks: draw only. */
  showRemote(f: Fx): void {
    if (f.k === 'p') this.vfx.addProj({ el: f.e, x: f.o[0], y: f.o[1], z: f.o[2], vx: f.v[0], vy: f.v[1], vz: f.v[2], life: 1.6, dmg: 0, r: INFO[f.e].basic.radius || 0.2, splash: 0, pierce: true, mine: false, scale: f.s, grav: f.g, knock: 0, up: 0 });
    else if (f.k === 'b') for (let i = 0; i + 5 < f.pts.length; i += 3) this.vfx.bolt(f.pts[i], f.pts[i + 1], f.pts[i + 2], f.pts[i + 3], f.pts[i + 4], f.pts[i + 5]);
    else if (f.k === 'x') { this.vfx.burst(f.p[0], f.p[1], f.p[2], f.r, INFO[f.e].glow, 0.5, f.ring); this.vfx.sparksAt(f.p[0], f.p[1], f.p[2], f.e, 14, 7); }
    else if (f.k === 's') this.vfx.spire(f.p[0], f.p[1], f.p[2], f.r);
  }

  private gain(amount: number): void { this.ult = Math.min(1, this.ult + amount * this.stats.ultGain); }
  /** Reactions I caused charge my ultimate fast: teamwork is the fastest way to ults. */
  onMyReaction(): void { this.gain(0.09); }

  private dealt(id: number, dmg: number, knock: number, sx: number, sz: number, x: number, y: number, z: number, up = 0): void {
    const d = Math.round(dmg * this.stats.dmg);
    this.io.hit({ id, el: this.el, dmg: d, knock, sx, sz, up });
    this.vfx.number(x, y, z, String(d), '#' + INFO[this.el].color.toString(16).padStart(6, '0'));
    this.gain(d * 0.0012);
  }

  private zone(k: ZoneMsg['k'], x: number, z: number, r: number, life: number, y?: number, vx = 0, vz = 0): void {
    const gy = y ?? this.groundY(x, z);
    if (gy < -50) return;
    this.io.zone({ k, x: r2(x), y: r2(gy), z: r2(z), r: r2(r), life, vx: r2(vx), vz: r2(vz) });
  }

  private shoot(aim: Aim, spread: number, scale = 1, speedMul = 1, dmgMul = 1, splashMul = 1, up = 0): void {
    const b = this.info.basic;
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1;
    dx /= l; dy /= l; dz /= l;
    if (spread) { const c = Math.cos(spread), s = Math.sin(spread); [dx, dz] = [dx * c - dz * s, dx * s + dz * c]; }
    const sp = b.speed * speedMul;
    const grav = this.el === El.Earth ? 6 : 0;
    const lift = grav ? Math.min(0.25, (l / sp) * grav * 0.5 / sp) : 0;
    const knock = this.el === El.Water ? 4 : this.el === El.Earth ? 3 + scale * 2 : this.el === El.Air ? 3 : 0;
    this.vfx.addProj({ el: this.el, x: aim.hx, y: aim.hy, z: aim.hz, vx: dx * sp, vy: (dy + lift) * sp, vz: dz * sp, life: 1.6, dmg: b.dmg * dmgMul, r: b.radius * this.stats.size, splash: b.splash * this.stats.size * splashMul, pierce: b.pierce, mine: true, scale, grav, knock, up });
    this.io.fx({ k: 'p', e: this.el, o: [r2(aim.hx), r2(aim.hy), r2(aim.hz)], v: [r2(dx * sp), r2((dy + lift) * sp), r2(dz * sp)], s: scale, g: grav });
  }

  private basic(aim: Aim): void {
    switch (this.el) {
      case El.Fire:
        if (this.stats.evo1) { this.shoot(aim, -0.06); this.shoot(aim, 0.06); } else this.shoot(aim, 0);
        break;
      case El.Water: {
        // three-hit whip: the third lash is a wide wave that throws enemies into the air
        this.combo = this.combo % 3 + 1; this.comboT = 1.1;
        const big = this.combo === 3;
        const wide = this.stats.evo1 ? 1.6 : 1;
        this.shoot(aim, 0, (big ? 2.6 : 1) * wide, big ? 0.8 : 1, big ? 2 : 1, 1, big ? 9 : 0);
        if (big) this.vfx.shake = Math.max(this.vfx.shake, 0.12);
        break;
      }
      case El.Lightning:
        this.arc(aim);
        break;
      case El.Air:
        if (this.stats.evo1) { this.shoot(aim, -0.08, 1.2); this.shoot(aim, 0.08, 1.2); } else this.shoot(aim, 0, 1.2);
        break;
    }
  }

  /** Lightning basic: instant bolt to the first enemy along the aim, then jumps to neighbours. Hitting the ground charges it. */
  private arc(aim: Aim): void {
    const t = this.rayHit(aim, 60);
    const pts = [r2(aim.hx), r2(aim.hy), r2(aim.hz)];
    let ex = aim.ax, ey = aim.ay, ez = aim.az;
    if (t) {
      ex = t.x; ey = t.y + t.h * 0.55; ez = t.z;
      this.dealt(t.id, this.info.basic.dmg, 0, aim.px, aim.pz, ex, ey, ez);
      this.vfx.sparksAt(ex, ey, ez, El.Lightning, 6, 5);
      const jumps = this.stats.evo1 ? 3 : 1;
      const hit = new Set([t.id]);
      let from = t;
      for (let j = 0; j < jumps; j++) {
        let best = null as null | typeof t, bd = 7 * 7;
        for (const o of this.foes.targets()) {
          if (hit.has(o.id)) continue;
          const d = (o.x - from.x) ** 2 + (o.z - from.z) ** 2;
          if (d < bd) { bd = d; best = o; }
        }
        if (!best) break;
        hit.add(best.id);
        this.vfx.bolt(from.x, from.y + from.h * 0.55, from.z, best.x, best.y + best.h * 0.55, best.z, 0.05);
        pts.push(r2(ex), r2(ey), r2(ez));
        ex = best.x; ey = best.y + best.h * 0.55; ez = best.z;
        this.dealt(best.id, this.info.basic.dmg * 0.6, 0, from.x, from.z, ex, ey, ez);
        from = best;
      }
    } else if (Math.abs(ey - this.groundY(ex, ez)) < 0.6) {
      this.zone('shock', ex, ez, 1.1, 0.5);
      this.vfx.sparksAt(ex, ey, ez, El.Lightning, 4, 4);
    }
    this.vfx.bolt(aim.hx, aim.hy, aim.hz, t ? t.x : ex, t ? t.y + t.h * 0.55 : ey, t ? t.z : ez);
    pts.push(r2(ex), r2(ey), r2(ez));
    this.io.fx({ k: 'b', pts });
    if (this.stats.evo2 && ++this.boltCount % 5 === 0) this.strike(ex, ez, 3.2, 60);
  }

  private rayHit(aim: Aim, range: number) {
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    let best = null as null | ReturnType<EnemyView['targets']>[number], bt = range;
    for (const o of this.foes.targets()) {
      const cx = o.x - aim.hx, cy = o.y + o.h * 0.5 - aim.hy, cz = o.z - aim.hz;
      const t = cx * dx + cy * dy + cz * dz;
      if (t < 0 || t > bt) continue;
      const px = cx - dx * t, py = cy - dy * t, pz = cz - dz * t;
      const rr = o.r + 0.35, hh = o.h * 0.5 + 0.3;
      if (px * px + pz * pz < rr * rr && Math.abs(py) < hh) { bt = t; best = o; }
    }
    return best;
  }

  /** Damage every enemy inside a circle. */
  private area(x: number, z: number, r: number, dmg: number, knock: number, y?: number, up = 0): void {
    for (const o of this.foes.targets()) {
      if (y !== undefined && Math.abs(o.y - y) > 4) continue;
      if ((o.x - x) ** 2 + (o.z - z) ** 2 < (r + o.r) ** 2) this.dealt(o.id, dmg, knock, x, z, o.x, o.y + o.h, o.z, up);
    }
  }

  private fxBurst(x: number, y: number, z: number, r: number, ring = false, el = this.el): void {
    this.vfx.burst(x, y, z, r, INFO[el].glow, 0.5, ring);
    this.vfx.sparksAt(x, y, z, el, 16, 8);
    this.io.fx({ k: 'x', e: el, p: [r2(x), r2(y), r2(z)], r, ring });
  }

  private strike(x: number, z: number, r: number, dmg: number): void {
    const y = this.groundY(x, z);
    this.vfx.bolt(x, y + 14, z, x, y, z, 0.16);
    this.io.fx({ k: 'b', pts: [x, y + 14, z, x, y, z] });
    this.fxBurst(x, y + 0.2, z, r, true, El.Lightning);
    this.area(x, z, r, dmg, 0);
    this.zone('shock', x, z, r * 0.7, 1);
  }

  // ---------------------------------------------------------------- movement powers (Shift)

  private movement(): void {
    const b = this.io.body;
    const look = b.look(v1);
    const p = b.pos;
    switch (this.el) {
      case El.Fire: {
        // rocket dash along your view (a little lift if you look up), leaving a fire trail
        const dir = new THREE.Vector3(look.x, Math.max(0, Math.min(0.35, look.y)), look.z);
        b.dash(dir, 27, 0.22);
        this.trailT = 0.3; this.trailNext = 0;
        this.fxBurst(p.x, p.y + 0.8, p.z, 1.6, true);
        break;
      }
      case El.Water:
        if (b.grounded) {
          // geyser: erupts under you, throws you high and floods the ground
          b.impulse(0, 17, 0);
          this.zone('water', p.x, p.z, 3, 9, p.y);
          this.area(p.x, p.z, 3.2, 22, 6, p.y, 9);
          this.fxBurst(p.x, p.y + 0.3, p.z, 3.2, true);
          for (let i = 0; i < 3; i++) this.vfx.sparksAt(p.x, p.y + i, p.z, El.Water, 10, 6);
        } else {
          // water jet: catapult where you look
          b.impulse(look.x * 20, look.y * 20 + 3, look.z * 20, true);
          this.fxBurst(p.x, p.y + 0.8, p.z, 1.8, true);
          this.vfx.sparksAt(p.x, p.y + 0.5, p.z, El.Water, 18, 8);
        }
        break;
      case El.Earth:
        if (b.grounded) {
          // a pillar erupts under you and stays as a platform for the team
          this.zone('pillar', p.x, p.z, 1.35, 10, p.y + 4.2);
          b.impulse(0, 15.5, 0);
          this.area(p.x, p.z, 2.6, 30, 8, p.y, 8);
          this.vfx.sparksAt(p.x, p.y, p.z, El.Earth, 24, 9, 0.15);
          this.vfx.shake = Math.max(this.vfx.shake, 0.25);
        } else {
          // in the air: rock-boosted leap where you look
          b.impulse(look.x * 14, Math.max(6, look.y * 14), look.z * 14, true);
          this.vfx.sparksAt(p.x, p.y, p.z, El.Earth, 12, 6, 0.14);
        }
        break;
      case El.Lightning: {
        // blink where you look; looking up also throws you upward; both ends are charged
        const sx = p.x, sy = p.y, sz = p.z;
        const end = this.io.blink(look.x * 10, look.z * 10);
        if (look.y > 0.25) b.impulse(0, 6 + look.y * 8, 0);
        this.vfx.bolt(sx, sy + 1, sz, end.x, end.y + 1, end.z, 0.18);
        this.io.fx({ k: 'b', pts: [sx, sy + 1, sz, end.x, end.y + 1, end.z] });
        for (const o of this.foes.targets()) {
          const vx = end.x - sx, vz = end.z - sz, l2 = vx * vx + vz * vz || 1;
          const k = Math.max(0, Math.min(1, ((o.x - sx) * vx + (o.z - sz) * vz) / l2));
          if (Math.hypot(o.x - (sx + vx * k), o.z - (sz + vz * k)) < 2.4 + o.r) this.dealt(o.id, 25, 0, sx, sz, o.x, o.y + o.h, o.z);
        }
        this.zone('shock', sx, sz, 1.8, 2.5, sy);
        this.zone('shock', end.x, end.z, 1.8, 2.5);
        this.fxBurst(end.x, end.y + 0.5, end.z, 2.5, true);
        break;
      }
      case El.Air:
        // gust: keeps your momentum and adds a burst where you look; shoves enemies away
        b.impulse(look.x * 15, Math.max(4, look.y * 15 + 4), look.z * 15);
        this.area(p.x, p.z, 3.5, 8, 10, p.y);
        this.fxBurst(p.x, p.y + 0.8, p.z, 2.2, true);
        break;
    }
  }

  private tickTrail(dt: number): void {
    if (this.trailT <= 0) return;
    this.trailT -= dt;
    this.trailNext -= dt;
    if (this.trailNext <= 0) {
      this.trailNext = 0.05;
      const p = this.io.body.pos;
      this.zone('fire', p.x, p.z, 1.3, 4.5);
      this.area(p.x, p.z, 1.6, 6, 0, p.y);
    }
  }

  /** C in the air: slam into the ground with your element. Faster falls hit harder. */
  slam(x: number, y: number, z: number, fall: number): void {
    const r = (3.6 + Math.min(2.5, fall / 18)) * this.stats.size;
    const dmg = 22 + Math.min(40, fall * 0.9);
    this.fxBurst(x, y + 0.2, z, r, true);
    this.vfx.shake = Math.max(this.vfx.shake, 0.35);
    switch (this.el) {
      case El.Fire: this.zone('fire', x, z, r * 0.8, 5, y); this.area(x, z, r, dmg, 8, y); break;
      case El.Water: this.zone('water', x, z, r, 9, y); this.area(x, z, r, dmg, 10, y, 6); break;
      case El.Earth:
        this.area(x, z, r * 1.2, dmg * 1.4, 12, y, 7);
        for (let i = 0; i < 6; i++) { const a = (i / 6) * Math.PI * 2; this.vfx.spire(x + Math.cos(a) * r * 0.7, y, z + Math.sin(a) * r * 0.7, 1.4); }
        break;
      case El.Lightning: this.zone('shock', x, z, r * 0.8, 2.5, y); this.area(x, z, r, dmg, 4, y); break;
      case El.Air: this.area(x, z, r * 1.2, dmg * 0.7, 16, y, 9); break;
    }
  }

  // ---------------------------------------------------------------- techniques and ultimates

  private technique(aim: Aim): void {
    const t = this.info.tech;
    const size = this.stats.size;
    const fx = aim.ax - aim.px, fz = aim.az - aim.pz, fl = Math.hypot(fx, fz) || 1;
    const dirx = fx / fl, dirz = fz / fl;
    switch (this.el) {
      case El.Fire: {
        // cone of flame that sets the ground alight; evolved: a full ring
        const r = t.radius * size * (this.stats.evo2 ? 1.2 : 1);
        for (const o of this.foes.targets()) {
          const dx = o.x - aim.px, dz = o.z - aim.pz, d = Math.hypot(dx, dz);
          if (d > r + o.r) continue;
          if (!this.stats.evo2 && (dx * dirx + dz * dirz) / (d || 1) < 0.5) continue;
          this.dealt(o.id, t.dmg, 6, aim.px, aim.pz, o.x, o.y + o.h, o.z);
        }
        const n = this.stats.evo2 ? 14 : 7;
        for (let i = 0; i < n; i++) {
          const a = Math.atan2(dirx, dirz) + (this.stats.evo2 ? (i / n) * Math.PI * 2 : (i - (n - 1) / 2) * 0.16);
          const sp = 26;
          this.vfx.addProj({ el: El.Fire, x: aim.px, y: aim.py + 1.1, z: aim.pz, vx: Math.sin(a) * sp, vy: 0, vz: Math.cos(a) * sp, life: r / sp, dmg: 0, r: 0.5, splash: 0, pierce: true, mine: false, scale: 1.4, grav: 0, knock: 0, up: 0 });
          this.io.fx({ k: 'p', e: El.Fire, o: [r2(aim.px), r2(aim.py + 1.1), r2(aim.pz)], v: [r2(Math.sin(a) * sp), 0, r2(Math.cos(a) * sp)], s: 1.4, g: 0 });
          if (i % 2 === 0) this.zone('fire', aim.px + Math.sin(a) * r * 0.6, aim.pz + Math.cos(a) * r * 0.6, 1.6, 4);
        }
        break;
      }
      case El.Water: {
        const pulses = this.stats.evo2 ? 3 : 1;
        this.zone('water', aim.px, aim.pz, t.radius * size * 0.8, 9, aim.py);
        for (let i = 0; i < pulses; i++) {
          setTimeout(() => {
            this.fxBurst(aim.px, aim.py + 0.3, aim.pz, t.radius * size, true);
            this.area(aim.px, aim.pz, t.radius * size, t.dmg, 12, aim.py, 6);
            this.io.heal(aim.px, aim.pz, t.radius * size, 22);
          }, i * 450);
        }
        break;
      }
      case El.Earth: {
        // spire where you aim that stays as a platform; evolved: a line of four
        const count = this.stats.evo2 ? 4 : 1;
        for (let i = 0; i < count; i++) {
          const x = aim.ax + dirx * i * 3.2, z = aim.az + dirz * i * 3.2;
          setTimeout(() => {
            const y = this.groundY(x, z);
            if (y < -50) return;
            this.zone('pillar', x, z, 1.25 * Math.min(1.4, size), 8, y + 4.2);
            this.vfx.sparksAt(x, y, z, El.Earth, 18, 9, 0.14);
            this.area(x, z, t.radius * size, t.dmg, 10, undefined, 11);
            this.vfx.shake = Math.max(this.vfx.shake, 0.25);
          }, i * 110);
        }
        break;
      }
      case El.Lightning: {
        // lightning spear: a fast throw that shocks where it lands (and charges water)
        let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
        const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
        const sp = 70;
        this.vfx.addProj({ el: El.Lightning, x: aim.hx, y: aim.hy, z: aim.hz, vx: dx * sp, vy: dy * sp, vz: dz * sp, life: 1, dmg: 55, r: 0.35, splash: 3.2 * size, pierce: false, mine: true, scale: 2.2, grav: 0, knock: 4, up: 0, spear: true });
        this.io.fx({ k: 'p', e: El.Lightning, o: [r2(aim.hx), r2(aim.hy), r2(aim.hz)], v: [r2(dx * sp), r2(dy * sp), r2(dz * sp)], s: 2.2, g: 0 });
        break;
      }
      case El.Air: {
        // tornado thrown forward: drags enemies in, lifts them, and picks up elements it crosses
        const big = this.stats.evo2 ? 1.35 : 1;
        this.zone('wind', aim.px + dirx * 3, aim.pz + dirz * 3, t.radius * size * big, 5 * big, aim.py, dirx * 5, dirz * 5);
        break;
      }
    }
  }

  private ultimate(aim: Aim): void {
    const u = this.info.ult;
    this.vfx.shake = 0.6;
    switch (this.el) {
      case El.Fire:
        this.meteor = { t: 0.7, x: aim.ax, y: aim.ay, z: aim.az };
        break;
      case El.Water: {
        const fx = aim.ax - aim.px, fz = aim.az - aim.pz, l = Math.hypot(fx, fz) || 1;
        for (let i = -2; i <= 2; i++) {
          const a = Math.atan2(fx / l, fz / l) + i * 0.12, sp = 20;
          this.vfx.addProj({ el: El.Water, x: aim.px, y: aim.py + 1, z: aim.pz, vx: Math.sin(a) * sp, vy: 0, vz: Math.cos(a) * sp, life: 1.3, dmg: u.dmg / 2, r: 1.4, splash: 0, pierce: true, mine: true, scale: 1, grav: 0, knock: 16, up: 8 });
          this.io.fx({ k: 'p', e: El.Water, o: [r2(aim.px), r2(aim.py + 1), r2(aim.pz)], v: [r2(Math.sin(a) * sp), 0, r2(Math.cos(a) * sp)], s: 1.4 / 0.28, g: 0 });
          this.zone('water', aim.px + Math.sin(a) * 10, aim.pz + Math.cos(a) * 10, 3, 10);
        }
        break;
      }
      case El.Earth:
        this.fxBurst(aim.px, aim.py + 0.2, aim.pz, u.radius, true);
        for (let i = 0; i < 8; i++) {
          const a = (i / 8) * Math.PI * 2, x = aim.px + Math.cos(a) * 7, z = aim.pz + Math.sin(a) * 7;
          const y = this.groundY(x, z);
          if (y > -50) this.zone('pillar', x, z, 1.2, 9, y + 4.2);
        }
        this.area(aim.px, aim.pz, u.radius, u.dmg, 14, aim.py, 10);
        break;
      case El.Lightning:
        this.storm = { t: 0, left: 10, x: aim.px, z: aim.pz };
        break;
      case El.Air:
        this.zone('wind', aim.ax, aim.az, 6.5, 6, undefined, 0, 0);
        this.area(aim.ax, aim.az, u.radius, u.dmg, 0, undefined, 10);
        break;
    }
  }

  private tickUlt(dt: number): void {
    if (this.meteor && (this.meteor.t -= dt) <= 0) {
      const m = this.meteor; this.meteor = null;
      const u = INFO[El.Fire].ult;
      this.fxBurst(m.x, m.y + 0.5, m.z, u.radius);
      this.fxBurst(m.x, m.y + 0.2, m.z, u.radius * 1.3, true);
      this.area(m.x, m.z, u.radius, u.dmg, 12, undefined, 6);
      this.zone('fire', m.x, m.z, u.radius * 0.7, 6);
      this.vfx.shake = 0.8;
    }
    if (this.storm && (this.storm.t -= dt) <= 0) {
      const s = this.storm;
      s.t = 0.2;
      const near = this.foes.targets().filter((o) => (o.x - s.x) ** 2 + (o.z - s.z) ** 2 < 22 * 22);
      const o = near[Math.floor(Math.random() * near.length)];
      if (o) this.strike(o.x, o.z, 3, INFO[El.Lightning].ult.dmg);
      if (--s.left <= 0) this.storm = null;
    }
  }

  /** Check my projectiles against enemies and the ground. */
  private collide(): void {
    const targets = this.foes.targets();
    for (const p of this.vfx.projs) {
      if (!p.mine || p.life <= 0) continue;
      const gy = this.groundY(p.x, p.z);
      let hitSomething = false;
      for (const o of targets) {
        if (p.hit.has(o.id)) continue;
        const rr = o.r + p.r * p.scale;
        if ((o.x - p.x) ** 2 + (o.z - p.z) ** 2 < rr * rr && p.y > o.y - 0.3 && p.y < o.y + o.h + 0.4) {
          p.hit.add(o.id);
          this.dealt(o.id, p.dmg, p.knock, p.x - p.vx, p.z - p.vz, p.x, p.y + 0.5, p.z, p.up);
          this.vfx.sparksAt(p.x, p.y, p.z, p.el, 5, 4);
          if (!p.pierce) { hitSomething = true; break; }
        }
      }
      const hitGround = p.y < gy && gy > -50;
      if (hitSomething || hitGround) {
        const gx = p.x, gz = p.z;
        if (p.splash > 0) {
          this.fxBurst(p.x, p.y, p.z, p.splash);
          for (const o of targets) {
            if (p.hit.has(o.id)) continue;
            if ((o.x - p.x) ** 2 + (o.z - p.z) ** 2 < (p.splash + o.r) ** 2) this.dealt(o.id, p.dmg * 0.6, 2, p.x, p.z, o.x, o.y + o.h, o.z);
          }
          if (this.el === El.Earth && this.stats.evo1) {
            for (let i = 0; i < 5; i++) {
              const a = (i / 5) * Math.PI * 2;
              this.vfx.addProj({ el: El.Earth, x: p.x, y: Math.max(p.y, gy) + 0.4, z: p.z, vx: Math.cos(a) * 14, vy: 2, vz: Math.sin(a) * 14, life: 0.45, dmg: 14, r: 0.18, splash: 0, pierce: false, mine: true, scale: 1, grav: 6, knock: 1, up: 0 });
            }
          }
        } else if (hitGround) this.vfx.sparksAt(p.x, gy + 0.1, p.z, p.el, 4, 3);
        // marks on the ground
        if (p.spear) this.zone('shock', gx, gz, 2.6, 4);
        else if (hitGround && p.el === El.Water) this.zone('water', gx, gz, p.scale > 2 ? 2.4 : 1.4, 7);
        else if (hitGround && p.el === El.Fire && ++this.shots % 3 === 0) this.zone('fire', gx, gz, 1, 2.5);
        p.life = 0;
      }
    }
  }
}

function r2(v: number): number { return Math.round(v * 100) / 100; }
