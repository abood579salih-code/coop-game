import { El } from '../elements';

/** A learnable combo: the move book (Esc) lists these, and kits call `c.combo(id)` when one lands. */
/** `cd`: seconds before the same combo can fire again (default 6, see Combat.comboOk). */
export interface ComboDef { id: string; name: string; input: string; desc: string; cd?: number }

/** Filled in by the kit owner. `input` is plain words, e.g. "Shift, then RMB in the air". */
export const COMBOS: Record<El, ComboDef[]> = {
  // Each element: easy (the starter, talents.ts), medium, hard. None is a plain button count: each needs a pause
  // spam can't make, a place to be, or one of your own objects (and extra presses spoil the timed ones).
  [El.Fire]: [
    { id: 'fire.kindling', name: 'Kindling', input: 'Tap LMB twice quickly, wait for the palms to flare, tap a third time', desc: 'A white-hot fireball sets the ground ablaze.', cd: 5 },
    { id: 'fire.flame_wheel', name: 'Flame Wheel', input: 'Slide (C) through your Firebreak, then LMB', desc: 'A spinning kick throws a disc of fire around you.', cd: 6 },
    { id: 'fire.meteor_dive', name: 'Meteor Dive', input: 'Flame Jet upward (Shift), let go, RMB at the peak', desc: 'Dive onto the crosshair as a comet. Crater of fire.', cd: 9 },
  ],
  [El.Water]: [
    { id: 'water.whirlpool', name: 'Whirlpool', input: 'Hold RMB and swing the stream in a full circle', desc: 'The stream coils round you, drags enemies in, heals, bursts.', cd: 10 },
    { id: 'water.tidal_surge', name: 'Tidal Surge', input: 'Pause, LMB 3 times in rhythm, wait for the swell, RMB', desc: 'A riderless wave rolls 18 m, ploughing and soaking.', cd: 8 },
    { id: 'water.crashing_wave', name: 'Crashing Wave', input: 'Surf (Shift), hop (Space), then LMB once over water', desc: 'Dive down as a breaking wave that rolls on ahead.', cd: 8 },
  ],
  [El.Earth]: [
    { id: 'earth.avalanche', name: 'Avalanche Kick', input: 'Slide (C), then RMB once', desc: 'Kick a big boulder rolling through every enemy in line.', cd: 7 },
    { id: 'earth.shrapnel', name: 'Shrapnel Burst', input: 'Kick a hovering rock (LMB) into your own pillar', desc: 'The rock bursts into a fan of stone shards.', cd: 6 },
    { id: 'earth.quake', name: 'Tectonic Quake', input: 'Pillar Launch (Shift), then C at once, while it rises', desc: 'Stomp the pillar home: three rings of rock launch enemies.', cd: 9 },
  ],
  [El.Lightning]: [
    { id: 'lightning.ricochet', name: 'Arc Ricochet', input: 'Headshot an enemy so the bolt chains, then Shift within 1.6 s.', desc: 'Blink through them; the current jumps to 4 more.', cd: 8 },
    { id: 'lightning.rod_surge', name: 'Rod Surge', input: 'Blink (Shift) onto your Rod, wait for its flash, LMB', desc: 'A sky bolt hits the rod; it lashes everything within 8 m.', cd: 7 },
    { id: 'lightning.thunderfall', name: 'Thunderfall', input: 'Blink (Shift) twice in the air, then C', desc: 'Land inside a lightning strike: a 7 m ring of arcs.', cd: 8 },
  ],
  [El.Air]: [
    { id: 'air.twister', name: 'Twister Seed', input: 'One Cutter (LMB), then RMB while it still flies', desc: 'The blade blooms into a big Cyclone where it is.', cd: 6 },
    { id: 'air.cyclone_dash', name: 'Cyclone Dash', input: 'Slide (C) into your own Cyclone, then Shift', desc: 'A spinning gust dash that bats enemies aside and up.', cd: 5 },
    { id: 'air.pressure_drop', name: 'Pressure Drop', input: 'From high up, slam (C) into your own Cyclone', desc: 'Air rushes in around you, then blasts everyone skyward.', cd: 8 },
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
