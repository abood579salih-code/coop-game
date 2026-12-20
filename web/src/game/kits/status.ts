import type { Combat } from '../combat';
import { El, St } from '../elements';
import { crackle } from './sfx';

/**
 * On-hit identities, drawn on every player's screen from the statuses the host already syncs (SeenFoe.status):
 *  BURN  (Fire)       flames lick up the body; more and taller with each burn stack (stacks come from the Fire
 *                     player who set them: fire.ts tracks and ticks them, and sends 'brn' so teammates see them).
 *  SOAK  (Water)      water drips off the body and splashes at its feet (soaked foes are slowed by the host).
 *  SHOCK (Lightning)  a few sparks crawl over it; a JOLT (lightning.ts) bursts in a crackle of arcs.
 * One instance per Combat (the local player's), ticked from Combat.update. Particles only, all pooled by Vfx.
 */
export class StatusFx {
  /** Fire burn stacks seen per enemy id: n (1..5) and seconds left. */
  readonly burn = new Map<number, { n: number; t: number }>();
  private acc = new Map<number, number>();
  constructor(private c: Combat) {}

  setBurn(id: number, n: number, t = 3): void {
    if (n <= 0) { this.burn.delete(id); return; }
    const b = this.burn.get(id);
    if (b) { b.n = n; b.t = t; } else this.burn.set(id, { n, t });
  }

  /** A jolt lands at (x, y, z): a crackle of short arcs and a flash. */
  jolt(x: number, y: number, z: number, sound: boolean): void {
    const v = this.c.vfx;
    v.sparksAt(x, y, z, El.Lightning, 22, 9, 0.08);
    v.burst(x, y, z, 1.4, [2.6, 2.2, 5.0], 0.18, true);
    for (let i = 0; i < 3; i++) {
      const a = Math.random() * Math.PI * 2, b = a + 2 + Math.random() * 1.5;
      v.bolt(x + Math.cos(a) * 0.6, y + (Math.random() - 0.3) * 0.9, z + Math.sin(a) * 0.6, x + Math.cos(b) * 0.7, y + (Math.random() - 0.5) * 1.2, z + Math.sin(b) * 0.7, 0.04);
    }
    if (sound) crackle(0.1);
  }

  tick(dt: number): void {
    const c = this.c, v = c.vfx, rnd = Math.random;
    for (const [id, b] of this.burn) if ((b.t -= dt) <= 0) this.burn.delete(id);
    const me = c.body.pos;
    let budget = 90; // particles per frame for every status together (a big fight stays cheap)
    for (const o of c.foes.targets()) {
      if (budget <= 0) break;
      const f = c.foes.foes.get(o.id);
      if (!f) continue;
      const st = f.status, stacks = this.burn.get(o.id)?.n ?? 0;
      if (!(st & (St.Burn | St.Soak | St.Shock)) && !stacks) continue;
      // nothing right on top of me (third person: it would sit across the view)
      if ((o.x - me.x) ** 2 + (o.z - me.z) ** 2 < 1.6) continue;
      let a = (this.acc.get(o.id) ?? 0) + dt;
      this.acc.set(o.id, a);
      if (a < 1 / 30) continue;
      this.acc.set(o.id, 0);
      const h = o.h, r = o.r;
      if (st & St.Burn || stacks) {
        // flames: 1 + stacks tongues per tick, taller and faster with more stacks
        const n = 1 + Math.min(5, stacks);
        for (let i = 0; i < n; i++) {
          const ang = rnd() * Math.PI * 2, d = r * (0.4 + rnd() * 0.5), y = o.y + h * (0.1 + rnd() * 0.75);
          v.flames.add(o.x + Math.cos(ang) * d, y, o.z + Math.sin(ang) * d, (rnd() - 0.5) * 0.8, 1.6 + stacks * 0.5 + rnd(), (rnd() - 0.5) * 0.8, 0.35 + stacks * 0.04, 0.16 + stacks * 0.035 + rnd() * 0.06, -2, 2, 1.6);
        }
        if (stacks >= 3 && rnd() < 0.4) v.smoke.add(o.x, o.y + h + 0.3, o.z, 0, 1.6, 0, 0.9, 0.25, -0.4, 1, 2);
        budget -= n;
      }
      if (st & St.Soak) {
        // drips running off it, and a little splash where they land
        for (let i = 0; i < 3; i++) {
          const ang = rnd() * Math.PI * 2, d = r * (0.5 + rnd() * 0.5);
          v.drops.add(o.x + Math.cos(ang) * d, o.y + h * (0.2 + rnd() * 0.75), o.z + Math.sin(ang) * d, Math.cos(ang) * 0.4, -0.5 - rnd(), Math.sin(ang) * 0.4, 0.6, 0.05 + rnd() * 0.03, 14);
        }
        if (rnd() < 0.25) v.foam.add(o.x + (rnd() - 0.5) * r, o.y + 0.08, o.z + (rnd() - 0.5) * r, 0, 0.3, 0, 0.4, 0.16, 0, 2, 1.6);
        budget -= 3;
      }
      if (st & St.Shock && rnd() < 0.25) { v.sparksAt(o.x + (rnd() - 0.5) * r, o.y + h * rnd(), o.z + (rnd() - 0.5) * r, El.Lightning, 2, 3, 0.05); budget -= 2; }
    }
    if (this.acc.size > 200) this.acc.clear();
  }
}

const all = new WeakMap<Combat, StatusFx>();
/** The status drawer for this Combat (made on first use). Kits call it to set burn stacks or show a jolt. */
export function statusFx(c: Combat): StatusFx {
  let s = all.get(c);
  if (!s) { s = new StatusFx(c); all.set(c, s); }
  return s;
}
export function tickStatusFx(c: Combat, dt: number): void { statusFx(c).tick(dt); }
