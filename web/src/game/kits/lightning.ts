import * as THREE from 'three/webgpu';
import type { Aim, Combat } from '../combat';
import { El } from '../elements';
import type { Kit } from './kit';

/** LIGHTNING (placeholder port of the old kit; to be replaced by kit v2). */
export function lightningKit(c: Combat, remote: boolean): Kit {
  let storm: { t: number; left: number; x: number; z: number } | null = null;
  const v = new THREE.Vector3();
  const arc = (aim: Aim) => {
    const t = c.rayHit(aim, 60);
    let ex = aim.ax, ey = aim.ay, ez = aim.az;
    if (t) { ex = t.x; ey = t.y + t.h * 0.55; ez = t.z; c.dealt(t.id, c.info.basic.dmg, 0, aim.px, aim.pz, ex, ey, ez); }
    c.vfx.bolt(aim.hx, aim.hy, aim.hz, ex, ey, ez);
    c.io.fx({ k: 'b', pts: [aim.hx, aim.hy, aim.hz, ex, ey, ez] });
  };
  return {
    update(dt, inp) {
      if (remote) return;
      if (inp.fire && c.useFire()) arc(inp.aim);
      if (inp.tech && c.useTech()) c.shoot(inp.aim, { speed: 70, dmg: 55, radius: 0.35, splash: 3.2, scale: 2.2, knock: 4, spear: true, pierce: false });
      if (inp.moveDown && c.useCharge()) {
        const p = c.body.pos, look = c.body.look(v), sx = p.x, sy = p.y, sz = p.z;
        const end = c.io.blink(look.x * 10, look.z * 10);
        c.vfx.bolt(sx, sy + 1, sz, end.x, end.y + 1, end.z, 0.18);
        c.io.fx({ k: 'b', pts: [sx, sy + 1, sz, end.x, end.y + 1, end.z] });
        for (const o of c.inLine(sx, sz, end.x, end.z, 4.8)) c.dealt(o.id, 25, 0, sx, sz, o.x, o.y + o.h, o.z);
        c.zone('shock', end.x, end.z, 1.8, 2.5);
      }
      if (storm && (storm.t -= dt) <= 0) {
        const s = storm; s.t = 0.2;
        const near = c.foes.targets().filter((o) => (o.x - s.x) ** 2 + (o.z - s.z) ** 2 < 22 * 22);
        const o = near[Math.floor(Math.random() * near.length)];
        if (o) c.strike(o.x, o.z, 3, c.info.ult.dmg);
        if (--s.left <= 0) storm = null;
      }
    },
    ultimate(aim) { storm = { t: 0, left: 10, x: aim.px, z: aim.pz }; },
    slam(x, y, z, fall) { const r = 4 + Math.min(2.5, fall / 18); c.fxBurst(x, y + 0.2, z, r, true); c.zone('shock', x, z, r * 0.8, 2.5, y); c.area(x, z, r, 22 + Math.min(40, fall * 0.9), 4, y); },
  };
}
export const _lightningEl = El.Lightning;
