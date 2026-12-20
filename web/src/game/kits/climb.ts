import * as THREE from 'three/webgpu';
import type { Combat, MoveBody } from '../combat';
import { ISLANDS, PLATFORMS, ledgeAt, platformTop } from '../level';

/**
 * Element climbing (movement thread). Everyone has the universal ledge grab (player.ts tryMantle: ledges up to
 * MANTLE above the feet, climbable faces only). Each element gets one way up the sheer `climb: false` stacks,
 * built on a move it already has, so climbing feels like that element:
 *  - Earth: Stone Steps. Jump in the air against any rock face and a stone step punches out of the ground under
 *    your feet (you jump off it); Earth's hands also grip sheer faces. Steps are real pillars: teammates use them.
 *  - Air: Wall Updraft. Hover (hold Space) against a face and the wind rides up it instead of sinking.
 *  - Lightning: Ledge Blink. Aim at a ledge (yours to reach) and Shift blinks you onto it.
 *  - Water: Climbing Wave (player.ts ride): surf into a face up to 5.2 m and the wave carries you over the top.
 *  - Fire: Flame Jet already climbs (look up while jetting); nothing new.
 * Kit files call these from their own movement code (one line each), so offense code is left alone.
 */

/** The climbing fields of the local body (player.ts LocalPlayer). */
type ClimbBody = MoveBody & { climbAny?: boolean; faceTop?: number | null; wallStep?: ((top: number) => boolean) | null; tryMantle?: (dx: number, dz: number, fromGround: boolean, any?: boolean, maxUp?: number) => boolean };

const _v = new THREE.Vector3();

/** Earth: how many steps in a row, and seconds to refill one. */
export const STONE_STEPS = 3, STEP_REFILL = 1.1;

/** Earth (local only). Installs the step hook on the body; returns the per-frame refill (call from update). */
export function stoneSteps(c: Combat): (dt: number) => void {
  const b = c.body as ClimbBody;
  let steps = STONE_STEPS, refill = 0;
  b.climbAny = true;
  b.wallStep = () => {
    if (steps < 1) return false;
    steps--; refill = 0;
    const p = b.pos, v = b.look(_v);
    const l = Math.hypot(v.x, v.z) || 1, lx = v.x / l, lz = v.z / l;
    // the step grows out of the ground right under you, nudged into the face (it reads as rock from the wall)
    const x = p.x + lx * 0.15, z = p.z + lz * 0.15, top = p.y - 0.05;
    c.zone('pillar', x, z, 0.55, 5, top);
    for (let i = 0; i < 7; i++) {
      const a = Math.random() * Math.PI * 2;
      c.vfx.rocks.add(x + Math.cos(a) * 0.5, top - 0.1, z + Math.sin(a) * 0.5, Math.cos(a) * 2.5, 1 + Math.random() * 3, Math.sin(a) * 2.5, 0.6, 0.05 + Math.random() * 0.05, 22);
    }
    c.vfx.dust.add(x, top - 0.2, z, 0, 0.5, 0, 0.5, 0.35, -0.2, 2, 1.2);
    c.vfx.shake = Math.max(c.vfx.shake, 0.08);
    return true;
  };
  return (dt) => {
    if (steps >= STONE_STEPS) return;
    refill += dt;
    if (refill >= STEP_REFILL) { refill = 0; steps++; }
  };
}

/** Air: while hovering against a face, the hover's vertical speed target (rise up the wall), else null. */
export const WALL_RISE = 4.2;
export function airWallRise(c: Combat): number | null {
  const b = c.body as ClimbBody;
  const top = b.faceTop;
  return top !== null && top !== undefined && top > b.pos.y - 0.3 ? WALL_RISE : null;
}

/** Lightning: the farthest a Ledge Blink reaches (m, flat) and climbs (m up). */
export const LEDGE_BLINK_RANGE = 9, LEDGE_BLINK_UP = 6.5;

/**
 * Lightning: a ledge under the crosshair that a blink can land on (any face, up to LEDGE_BLINK_UP above the feet),
 * or null. The aim must pass over the ledge's lip: aiming at its face, at its top, or a little above both work;
 * aiming at the ground in front of it, or level / downward, does not (that is a normal blink).
 */
export function ledgeBlinkTarget(c: Combat): { x: number; y: number; z: number } | null {
  const b = c.body;
  const look = b.look(_v);
  const l = Math.hypot(look.x, look.z);
  if (l < 0.2) return null;
  const ux = look.x / l, uz = look.z / l;
  const L = ledgeAt(b.pos.x, b.pos.z, b.pos.y, ux, uz, LEDGE_BLINK_RANGE, true, LEDGE_BLINK_UP);
  if (!L) return null;
  // the lip: the near edge of that platform along the line
  const d = Math.hypot(L.x - b.pos.x, L.z - b.pos.z) - 0.45;
  const eye = b.pos.y + 1.6;
  const need = Math.atan2(L.top - eye, Math.max(0.5, d)), have = Math.atan2(look.y, l);
  // and you look up at least a little (level or downward aim stays a normal combat blink)
  if (have < Math.max(need - 0.12, 0.08)) return null;
  // and the top must be the platform we are looking past, not one hidden behind a taller one in between
  for (const p of PLATFORMS) {
    const t = platformTop(p);
    if (t <= L.top + 0.1 || t - ISLANDS[p.island].y < 0.5) continue;
    const px = p.x - b.pos.x, pz = p.z - b.pos.z, along = px * ux + pz * uz;
    if (along > 0 && along < d && Math.abs(px * uz - pz * ux) < (p.r ?? Math.max(p.w ?? 0, p.d ?? 0) / 2) && t > b.pos.y + 0.4) return null;
  }
  return { x: L.x, y: L.top, z: L.z };
}
