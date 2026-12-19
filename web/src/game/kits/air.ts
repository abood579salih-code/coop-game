import * as THREE from 'three/webgpu';
import type { Combat } from '../combat';
import { El } from '../elements';
import type { Kit } from './kit';

/** AIR (placeholder port of the old kit; to be replaced by kit v2). */
export function airKit(c: Combat, remote: boolean): Kit {
  const v = new THREE.Vector3();
  if (!remote) c.body.canGlide = true;
  return {
    update(_dt, inp) {
      if (remote) return;
      const aim = inp.aim;
      if (inp.fire && c.useFire()) c.shoot(aim, { scale: 1.2, knock: 3 });
      if (inp.tech && c.useTech()) {
        const fx = aim.ax - aim.px, fz = aim.az - aim.pz, fl = Math.hypot(fx, fz) || 1;
        c.zone('wind', aim.px + fx / fl * 3, aim.pz + fz / fl * 3, c.info.tech.radius * c.stats.size, 5, aim.py, fx / fl * 5, fz / fl * 5);
      }
      if (inp.moveDown && c.useCharge()) {
        const look = c.body.look(v), p = c.body.pos;
        c.body.impulse(look.x * 15, Math.max(4, look.y * 15 + 4), look.z * 15);
        c.area(p.x, p.z, 3.5, 8, 10, p.y);
        c.fxBurst(p.x, p.y + 0.8, p.z, 2.2, true);
      }
    },
    ultimate(aim) { c.zone('wind', aim.ax, aim.az, 6.5, 6, undefined, 0, 0); c.area(aim.ax, aim.az, c.info.ult.radius, c.info.ult.dmg, 0, undefined, 10); },
    slam(x, y, z, fall) { const r = 4 + Math.min(2.5, fall / 18); c.fxBurst(x, y + 0.2, z, r, true); c.area(x, z, r * 1.2, 15 + Math.min(30, fall * 0.6), 16, y, 9); },
  };
}
export const _airEl = El.Air;
