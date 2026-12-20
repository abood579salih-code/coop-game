import { El } from '../elements';

/** A learnable combo: the move book (Esc) lists these, and kits call `c.combo(id)` when one lands. */
export interface ComboDef { id: string; name: string; input: string; desc: string }

/** Filled in by the kit owner. `input` is plain words, e.g. "Shift, then RMB in the air". */
export const COMBOS: Record<El, ComboDef[]> = {
  [El.Fire]: [
    { id: 'fire.kindling', name: 'Kindling', input: 'LMB three times in rhythm (not too fast, not too slow)', desc: 'The third lash cracks white-hot and wide, and the ground along it bursts into a line of fire.' },
    { id: 'fire.meteor_dive', name: 'Meteor Dive', input: 'Flame Jet (Shift), then RMB while airborne (within 1 s of letting go)', desc: 'Fold the jets back and dive onto the crosshair as a comet: a crater of fire and a ring of flame.' },
    { id: 'fire.flame_wheel', name: 'Flame Wheel', input: 'Slide (C), then LMB while sliding', desc: 'A low spinning kick throws a disc of fire all around you and carries you on through the slide.' },
  ],
  [El.Water]: [
    { id: 'water.tidal_surge', name: 'Tidal Surge', input: 'Whip until the wide third lash, then RMB within 0.8 s', desc: 'A wave with nobody on it rolls 18 m along the ground, ploughing and soaking everything it meets.' },
    { id: 'water.crashing_wave', name: 'Crashing Wave', input: 'Surf (Shift), hop off with Space, then LMB in the air (within 1.2 s)', desc: 'Dive down as a breaking wave: a huge splash, and the wave rolls on ahead of you.' },
    { id: 'water.whirlpool', name: 'Whirlpool', input: 'Hold the Current (RMB), then press Shift', desc: 'The stream coils around you, drags nearby enemies in, heals you a little for each, then bursts outward.' },
  ],
  [El.Earth]: [
    { id: 'earth.avalanche', name: 'Avalanche Kick', input: 'Slide (C), then RMB while sliding', desc: 'Rip a big boulder out mid-slide and kick it rolling along the ground: it bowls through every enemy in its path. (It does not use up your hovering rocks.)' },
    { id: 'earth.quake', name: 'Tectonic Quake', input: 'Pillar Launch (Shift), then C in the air', desc: 'Come down into three rings of rock that heave up one after another and launch everything around you.' },
    { id: 'earth.shrapnel', name: 'Shrapnel Burst', input: 'Kick a hovering rock (LMB) into a stone pillar', desc: 'The rock explodes against the pillar into a fan of stone shards thrown on along its flight.' },
  ],
  [El.Lightning]: [
    { id: 'lightning.ricochet', name: 'Arc Ricochet', input: 'Hold LMB to tether an enemy, then Blink (Shift)', desc: 'Blink straight through the tethered enemy; the current stored in the tether ricochets on to 4 more.' },
    { id: 'lightning.rod_surge', name: 'Rod Surge', input: 'Blink onto your Rod, then LMB within 1 s', desc: 'A bolt from the sky hits the rod and it lashes every enemy within 8 m. The rod is used up.' },
    { id: 'lightning.thunderfall', name: 'Thunderfall', input: 'Blink while airborne, then C within 1.4 s', desc: 'Come down inside a lightning strike: a column from the sky and a 7 m ring of arcs.' },
  ],
  [El.Air]: [
    { id: 'air.twister', name: 'Twister Seed', input: 'Cutter (LMB), then RMB while the blade is still flying', desc: 'The blade blooms into a bigger, longer Cyclone right where it is, far from you.' },
    { id: 'air.cyclone_dash', name: 'Cyclone Dash', input: 'Slide (C), then Shift while sliding', desc: 'A low spinning gust dash along the ground that bats enemies aside and up.' },
    { id: 'air.pressure_drop', name: 'Pressure Drop', input: 'Hover (hold Space in the air), then C', desc: 'The air is sucked in around your landing, dragging enemies to you, then blasts them all skyward.' },
  ],
};
