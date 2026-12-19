import * as THREE from 'three/webgpu';
import type { Combat } from '../combat';
import { El } from '../elements';
import type { Kit } from './kit';

/** FIRE (placeholder port of the old kit; to be replaced by kit v2). */
export function fireKit(c: Combat, remote: boolean): Kit {
  let trailT = 0, trailNext = 0;
  let meteor: { t: number; x: number; y: number; z: number } | null = null;
  const v = new THREE.Vector3();
  return {
    update(dt, inp) {
      if (remote) return;
      const aim = inp.aim;
      if (inp.fire && c.useFire()) c.shoot(aim);
      if (inp.tech && c.useTech()) {
        const fx = aim.ax - aim.px, fz = aim.az - aim.pz, fl = Math.hypot(fx, fz) || 1, dirx = fx / fl, dirz = fz / fl, r = 8 * c.stats.size;
        for (const o of c.foes.targets()) {
          const dx = o.x - aim.px, dz = o.z - aim.pz, d = Math.hypot(dx, dz);
          if (d < r + o.r && (dx * dirx + dz * dirz) / (d || 1) > 0.5) c.dealt(o.id, c.info.tech.dmg, 6, aim.px, aim.pz, o.x, o.y + o.h, o.z);
        }
        for (let i = 0; i < 4; i++) c.zone('fire', aim.px + dirx * (2 + i * 1.6), aim.pz + dirz * (2 + i * 1.6), 1.6, 4);
        c.fxBurst(aim.px + dirx * 3, aim.py + 1, aim.pz + dirz * 3, 3);
      }
      if (inp.moveDown && c.useCharge()) {
        const look = c.body.look(v);
        c.body.dash(new THREE.Vector3(look.x, Math.max(0, Math.min(0.35, look.y)), look.z), 27, 0.22);
        trailT = 0.3; trailNext = 0;
      }
      if (trailT > 0) {
        trailT -= dt; trailNext -= dt;
        if (trailNext <= 0) { trailNext = 0.05; const p = c.body.pos; c.zone('fire', p.x, p.z, 1.3, 4.5); c.area(p.x, p.z, 1.6, 6, 0, p.y); }
      }
      if (meteor && (meteor.t -= dt) <= 0) {
        const m = meteor; meteor = null;
        c.fxBurst(m.x, m.y + 0.5, m.z, 9); c.area(m.x, m.z, 9, c.info.ult.dmg, 12, undefined, 6); c.zone('fire', m.x, m.z, 6, 6); c.vfx.shake = 0.8;
      }
    },
    ultimate(aim) { meteor = { t: 0.7, x: aim.ax, y: aim.ay, z: aim.az }; },
    slam(x, y, z, fall) { const r = 4 + Math.min(2.5, fall / 18); c.fxBurst(x, y + 0.2, z, r, true); c.zone('fire', x, z, r * 0.8, 5, y); c.area(x, z, r, 22 + Math.min(40, fall * 0.9), 8, y); },
  };
}
export const _fireEl = El.Fire;
