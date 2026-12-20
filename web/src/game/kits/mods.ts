import { El } from '../elements';
import type { Upgrade } from '../upgrades';

const tf = (id: string, name: string, desc: string): Upgrade => ({ id, name, desc, kind: 'evolution', apply: (s) => { s.mods.add(id); } });

/** Transformer upgrades: each changes how an ability works. `apply` adds its id to `s.mods`; kits check `c.hasMod(id)`.
 *  `kind` is 'evolution' so the pick screen styles it like one. Filled in by the kit owner. */
export const TRANSFORMERS: Record<El, Upgrade[]> = {
  [El.Fire]: [
    tf('fire.slow_burn', 'Slow Burn', 'Ember Lash plants a seed of fire where it ends; a moment later it erupts into a pillar of flame'),
    tf('fire.afterburner', 'Afterburner', 'Flame Jet drops up to 3 ember mines that explode when an enemy steps near; the jet burns fuel 25% faster'),
  ],
  [El.Water]: [
    tf('water.spring_tide', 'Spring Tide', 'Where the Current crashes, a spring wells up for 5 s and heals everyone standing in it'),
    tf('water.undercurrent', 'Undercurrent', 'Sliding cuts a trench of water behind you that soaks, and shoves aside the enemies you slide past'),
  ],
  [El.Earth]: [
    tf('earth.aftershock', 'Aftershock', 'Every Fissure erupts a second time half a second later, and the second wave launches enemies'),
    tf('earth.rampart', 'Rampart', 'A fully charged Fissure raises a wall of stone pillars along its line (cover for 6 s)'),
  ],
  [El.Lightning]: [
    tf('lightning.static_charge', 'Static Charge', 'Your Rods build up charge and release a nova of bolts at nearby enemies every 3 s'),
    tf('lightning.phase_step', 'Phase Step', 'Blink goes 40% further and leaves a live wire along its path that shocks anything crossing it'),
  ],
  [El.Air]: [
    tf('air.lensing', 'Lensing Cutter', 'Cutters bend in flight onto the enemy nearest your crosshair'),
    tf('air.wind_wall', 'Wind Wall', 'Sliding leaves a wall of rising wind for 3 s that shoves back any enemy who touches it'),
  ],
};
