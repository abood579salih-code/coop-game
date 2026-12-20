import { ISLANDS, WALLS, type Wall, wallGap, wallUp } from './level';

/**
 * How elements change cover. Every player runs this on the same synced ground zones, so all agree on
 * which walls stand (the same way fire melts ice pools in level.ts tickPools):
 *
 *   wood   fire sets it alight; it burns for a few seconds (hurting foes beside it, spreading to wood
 *          next to it) and then is gone. Water puts it out.
 *   stone  Earth's rubble (slams, fissures, kicked rocks) breaks it for good.
 *   metal  never breaks. Lightning charges it: for a few seconds it shocks every foe near it.
 *   ice    fire melts it (it comes back by itself later); water freezes it back at once,
 *          so a Water player can rebuild cover.
 */
export type CoverEvent = { k: 'ignite' | 'burnout' | 'out' | 'break' | 'charge' | 'melt' | 'freeze'; w: Wall };

export const BURN_TIME = 3.5;
export const CHARGE_TIME = 4;
export const ICE_BACK = 22;
/** Foes this close to a burning wall burn; this close to a charged one get shocked. */
export const BURN_REACH = 1.8;
export const SHOCK_REACH = 7;

interface ZoneLike { k: string; x: number; y: number; z: number; r: number; carry?: string | null }

const touches = (w: Wall, z: ZoneLike) => Math.abs(z.y - ISLANDS[w.island].y) < 3.5 && wallGap(w, z.x, z.z).d < z.r + w.t / 2;
const near = (a: Wall, b: Wall) => {
  const m = 2.2;
  return wallGap(a, b.ax, b.az).d < m || wallGap(a, b.bx, b.bz).d < m || wallGap(b, a.ax, a.az).d < m || wallGap(b, a.bx, a.bz).d < m;
};

export function tickWalls(dt: number, zones: ZoneLike[]): CoverEvent[] {
  const ev: CoverEvent[] = [];
  for (const w of WALLS) {
    if (w.charge) w.charge = Math.max(0, w.charge - dt);
    if (!wallUp(w)) {
      if (w.down !== Infinity) {
        w.down = Math.max(0, w.down! - dt);
        if (w.mat === 'ice' && zones.some((z) => (z.k === 'water' || z.k === 'mud') && touches(w, z))) w.down = 0;
        if (w.down === 0) ev.push({ k: 'freeze', w });
      }
      continue;
    }
    const fire = zones.some((z) => (z.k === 'fire' || z.carry === 'fire') && touches(w, z));
    switch (w.mat) {
      case 'wood':
        if (w.burn) {
          if (zones.some((z) => z.k === 'water' && touches(w, z))) { w.burn = 0; ev.push({ k: 'out', w }); break; }
          const was = w.burn;
          w.burn = Math.max(0, w.burn - dt);
          if (was > BURN_TIME * 0.5 && w.burn <= BURN_TIME * 0.5) {
            for (const o of WALLS) if (o !== w && o.mat === 'wood' && wallUp(o) && !o.burn && near(w, o)) { o.burn = BURN_TIME; ev.push({ k: 'ignite', w: o }); }
          }
          if (w.burn === 0) { w.down = Infinity; ev.push({ k: 'burnout', w }); }
        } else if (fire) { w.burn = BURN_TIME; ev.push({ k: 'ignite', w }); }
        break;
      case 'stone':
        if (zones.some((z) => z.k === 'rubble' && touches(w, z))) { w.down = Infinity; ev.push({ k: 'break', w }); }
        break;
      case 'metal':
        if (zones.some((z) => (z.k === 'shock' || z.k === 'charged' || z.carry === 'shock') && touches(w, z))) {
          if (!w.charge) ev.push({ k: 'charge', w });
          w.charge = CHARGE_TIME;
        }
        break;
      case 'ice':
        if (fire) { w.down = ICE_BACK; ev.push({ k: 'melt', w }); }
        break;
    }
  }
  return ev;
}

/** Put every wall back up and clear its timers (new run or new level). */
export function resetWallState(): void {
  for (const w of WALLS) { w.down = 0; w.burn = 0; w.charge = 0; }
}
