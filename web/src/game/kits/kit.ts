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
}

export type KitFactory = (c: Combat, remote: boolean) => Kit;
