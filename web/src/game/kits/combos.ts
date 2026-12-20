import { El } from '../elements';

/** A learnable combo: the move book (Esc) lists these, and kits call `c.combo(id)` when one lands. */
/** `cd`: seconds before the same combo can fire again (default 6, see Combat.comboOk). */
export interface ComboDef { id: string; name: string; input: string; desc: string; cd?: number }

/** Filled in by the kit owner. `input` is plain words, e.g. "Shift, then RMB in the air". */
export const COMBOS: Record<El, ComboDef[]> = {
  [El.Fire]: [
    { id: 'fire.kindling', name: 'Kindling', input: 'LMB three times in rhythm (not too fast, not too slow)', desc: 'The third lash cracks white-hot and wide, and the ground along it bursts into a line of fire.', cd: 5 },
    { id: 'fire.meteor_dive', name: 'Meteor Dive', input: 'Flame Jet (Shift), then RMB while airborne (within 1 s of letting go)', desc: 'Fold the jets back and dive onto the crosshair as a comet: a crater of fire and a ring of flame.', cd: 9 },
    { id: 'fire.flame_wheel', name: 'Flame Wheel', input: 'Slide (C), then LMB while sliding', desc: 'A low spinning kick throws a disc of fire all around you and carries you on through the slide.', cd: 6 },
  ],
  [El.Water]: [
    { id: 'water.tidal_surge', name: 'Tidal Surge', input: 'Whip until the wide third lash, then RMB within 0.8 s', desc: 'A wave with nobody on it rolls 18 m along the ground, ploughing and soaking everything it meets.', cd: 8 },
    { id: 'water.crashing_wave', name: 'Crashing Wave', input: 'Surf (Shift), hop off with Space, then LMB in the air (within 1.2 s)', desc: 'Dive down as a breaking wave: a huge splash, and the wave rolls on ahead of you.', cd: 8 },
    { id: 'water.whirlpool', name: 'Whirlpool', input: 'Hold the Current (RMB), then press Shift', desc: 'The stream coils around you, drags nearby enemies in, heals you a little for each, then bursts outward.', cd: 10 },
  ],
  [El.Earth]: [
    { id: 'earth.avalanche', name: 'Avalanche Kick', input: 'Slide (C), then RMB while sliding', desc: 'Rip a big boulder out mid-slide and kick it rolling along the ground: it bowls through every enemy in its path. (It does not use up your hovering rocks.)', cd: 7 },
    { id: 'earth.quake', name: 'Tectonic Quake', input: 'Pillar Launch (Shift), then C in the air', desc: 'Come down into three rings of rock that heave up one after another and launch everything around you.', cd: 9 },
    { id: 'earth.shrapnel', name: 'Shrapnel Burst', input: 'Kick a hovering rock (LMB) into a stone pillar', desc: 'The rock explodes against the pillar into a fan of stone shards thrown on along its flight.', cd: 6 },
  ],
  [El.Lightning]: [
    { id: 'lightning.ricochet', name: 'Arc Ricochet', input: 'Hold LMB to tether an enemy, then Blink (Shift)', desc: 'Blink straight through the tethered enemy; the current stored in the tether ricochets on to 4 more.', cd: 8 },
    { id: 'lightning.rod_surge', name: 'Rod Surge', input: 'Blink onto your Rod, then LMB within 1 s', desc: 'A bolt from the sky hits the rod and it lashes every enemy within 8 m. The rod is used up.', cd: 7 },
    { id: 'lightning.thunderfall', name: 'Thunderfall', input: 'Blink while airborne, then C within 1.4 s', desc: 'Come down inside a lightning strike: a column from the sky and a 7 m ring of arcs.', cd: 8 },
  ],
  [El.Air]: [
    { id: 'air.twister', name: 'Twister Seed', input: 'Cutter (LMB), then RMB while the blade is still flying', desc: 'The blade blooms into a bigger, longer Cyclone right where it is, far from you.', cd: 6 },
    { id: 'air.cyclone_dash', name: 'Cyclone Dash', input: 'Slide (C), then Shift while sliding', desc: 'A low spinning gust dash along the ground that bats enemies aside and up.', cd: 5 },
    { id: 'air.pressure_drop', name: 'Pressure Drop', input: 'Hover (hold Space in the air), then C', desc: 'The air is sucked in around your landing, dragging enemies to you, then blasts them all skyward.', cd: 8 },
  ],
};

const CD = new Map<string, number>();
for (const list of Object.values(COMBOS)) for (const d of list) CD.set(d.id, d.cd ?? 6);
/** A combo's own cooldown in seconds (6 if unknown). */
export const comboCd = (id: string): number => CD.get(id) ?? 6;

/**
 * Per-combo cooldowns, kept by each kit (they work on their own; the talent gate `c.comboOk(id)` is checked too).
 * While a combo cools down its inputs do their normal, non-combo thing.
 */
export class ComboCds {
  private t = 0;
  private until = new Map<string, number>();
  tick(dt: number): void { this.t += dt; }
  /** Ready by its own cooldown and allowed by the meta gate. */
  ok(c: { comboOk(id: string): boolean }, id: string): boolean { return this.t >= (this.until.get(id) ?? 0) && c.comboOk(id); }
  /** Start the cooldown (call when the combo triggers). */
  start(id: string): void { this.until.set(id, this.t + comboCd(id)); }
  /** Seconds left. */
  left(id: string): number { return Math.max(0, (this.until.get(id) ?? 0) - this.t); }
}
