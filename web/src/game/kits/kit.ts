import type { Aim, Combat, Input } from '../combat';
import type { Proj } from '../vfx';

/**
 * One element's abilities. A kit gets the shared Combat core (`c`) for damage, zones, effects,
 * network fx and the player body. Owner: one kit file per element (kits/<element>.ts).
 *
 * Rules for kits:
 *  - Deal damage only through c.dealt / c.area (they report to the host and show numbers).
 *  - Leave things on the ground only through c.zone (shared with every player).
 *  - Tell other players what to draw with c.send(tag, numbers) -> their copy of this kit gets remote(tag, numbers).
 *    A kit created with `remote = true` must only draw (no damage, no zones, no body changes).
 *  - Spend resources with c.useFire(), c.useTech(), c.useCharge(); write c.charge (0..1) for the hand glow.
 *  - Visuals: use c.vfx (drops, rocks, dust, smoke, flames, foam, gusts particle sets, impact(), bolt(), burst(), sparksAt())
 *    and materials.ts. Own meshes go in c.scene; pool them (no allocation per shot in a fight).
 */
export interface Kit {
  /** Every frame, for the local player. Handles LMB, RMB and Shift. */
  update(dt: number, inp: Input): void;
  /** Q, when the ultimate meter is full (already spent). */
  ultimate(aim: Aim): void;
  /** C from the air landed. `fall` = landing speed (m/s). */
  slam(x: number, y: number, z: number, fall: number): void;
  /** Another player's copy of this element sent c.send(t, d). Draw it. */
  remote?(t: string, d: number[]): void;
  /** Every frame, for remote copies (animate what remote() started). */
  tickRemote?(dt: number): void;
  /** Movement meter regen multiplier this frame (e.g. 2 on water). */
  regenMul?(): number;
  /** True while the movement meter is being spent continuously (no regen). */
  meterBusy?(): boolean;
  /** One of my projectiles stopped (hit something or the ground). */
  projectileLanded?(p: Proj, ground: boolean): void;
  /** One of my hits landed on enemy `id` (every c.dealt; not damage-over-time ticks). On-hit passives live here. */
  onHit?(id: number, x: number, y: number, z: number): void;
  /** The hero's own resource for the HUD and the hands (Fire heat, Water tide, Lightning static, Air lift). */
  resource?(): KitRes | null;
}

/** A kit's signature resource. One object per kit, rewritten in place (no allocation per frame). */
export interface KitRes {
  /** 0..1 fill. */
  v: number;
  /** Short name shown on the HUD (HEAT, TIDE, STATIC, LIFT). */
  label: string;
  /** 0 normal, 1 hot / supercharged (bonus active), 2 locked out (overheated, too dry). */
  state: number;
  /** 0..1 how hard the hands glow (white-hot for Fire). */
  hand: number;
}

/**
 * Slam strength from the drop. The player passes `fall` = the speed a free fall from the height you dropped
 * would reach (sqrt(2 g h)), so it reads as height: 0 at the 2.5 m minimum, 1 from about 13 m (a pillar
 * launch or a real ledge). Kits scale slam damage with `slamDmg(fall)` and size with `slamSize(fall)`.
 */
export const slamK = (fall: number): number => Math.min(1, Math.max(0, (fall - 11.4) / 14.6));
export const slamDmg = (fall: number): number => 0.3 + 0.7 * slamK(fall);
export const slamSize = (fall: number): number => 0.75 + 0.35 * slamK(fall);

export type KitFactory = (c: Combat, remote: boolean) => Kit;
