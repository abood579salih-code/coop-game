import { El } from '../elements';
import type { Upgrade } from '../upgrades';

const tf = (id: string, slot: string, name: string, desc: string): Upgrade => ({ id, name, desc, slot, kind: 'evolution', apply: (s) => { s.mods.add(id); } });

/**
 * Transformer upgrades: each changes how one ability works (or what it leaves behind). `apply` adds its id to
 * `s.mods`; kits check `c.hasMod(id)`. `kind` is 'evolution' so the pick screen styles it like one; `slot` names the
 * ability on the card. Six per element, plus the three evolutions in upgrades.ts = nine ability changers each.
 */
export const TRANSFORMERS: Record<El, Upgrade[]> = {
  [El.Fire]: [
    tf('fire.slow_burn', 'Basic', 'Slow Burn', 'Ember Lash plants a seed of fire where it ends; a moment later it erupts into a pillar of flame'),
    tf('fire.afterburner', 'Move', 'Afterburner', 'Flame Jet drops up to 3 ember mines that explode when an enemy steps near; the jet burns fuel 25% faster'),
    tf('fire.pressure_valve', 'Basic hold', 'Pressure Valve', 'Flame Stream no longer just vents when it overheats: it blows out as a fireball that bursts where you aim (big blast, burning ground), and the vent is shorter'),
    tf('fire.backdraft', 'Technique', 'Backdraft', 'A second after you finish a Firebreak, the whole line inhales: enemies within 4 m are dragged onto it and the flames flare up'),
    tf('fire.starburst', 'Ultimate', 'Starburst', 'Wildfire no longer rolls one way: six shorter waves of flame burst out from you in every direction'),
    tf('fire.cinder_rain', 'Slam', 'Cinder Rain', 'Meteor Drop (C in the air) throws six molten cinders around the crater; each lands as a small fire blast'),
  ],
  [El.Water]: [
    tf('water.spring_tide', 'Technique', 'Spring Tide', 'Where the Current crashes, a spring wells up for 5 s and slowly heals everyone standing in it'),
    tf('water.undercurrent', 'Slide', 'Undercurrent', 'Sliding cuts a trench of water behind you that soaks, and shoves aside the enemies you slide past'),
    tf('water.undertow', 'Basic', 'Undertow', 'The wide third whip no longer throws enemies up: it hooks every enemy in front of you and drags them in to you'),
    tf('water.geyser', 'Technique', 'Geyser', 'The Current\'s crash erupts as a geyser: a column of water that hurls everything on it high into the air'),
    tf('water.maelstrom', 'Ultimate', 'Maelstrom', 'Riptide ends in a whirlpool that stays for 4 s, dragging enemies into its eye and soaking them'),
    tf('water.surf_volley', 'Move', 'Surf Volley', 'While you surf, the wave throws water bolts at the nearest enemy on its own'),
  ],
  [El.Earth]: [
    tf('earth.aftershock', 'Basic', 'Aftershock', 'Every Fissure erupts a second time half a second later, and the second wave launches enemies'),
    tf('earth.rampart', 'Basic', 'Rampart', 'A fully charged Fissure raises a wall of stone pillars along its line (cover for 6 s)'),
    tf('earth.quarry', 'Technique', 'Quarry', 'Keep up to 5 rocks hovering, raised 40% faster; each rock is smaller and hits 30% softer'),
    tf('earth.grinder', 'Technique', 'Grinding Orbit', 'Your hovering rocks circle you at waist height and smash any enemy who comes close'),
    tf('earth.skystone', 'Kick', 'Skystone', 'Kicked rocks no longer fly straight: they are lobbed high and crash down on the crosshair, throwing up a ring of spikes'),
    tf('earth.sentinel', 'Move', 'Sentinel Pillar', 'Your launch pillar comes alive: while it stands it hurls a stone at the nearest enemy every 1.4 s'),
  ],
  [El.Lightning]: [
    tf('lightning.static_charge', 'Technique', 'Static Charge', 'Your Rods build up charge and release a nova of bolts at nearby enemies every 3 s'),
    tf('lightning.phase_step', 'Move', 'Phase Step', 'Blink goes 40% further and leaves a live wire along its path that shocks anything crossing it'),
    tf('lightning.overclock', 'Basic', 'Overclock Arc', 'Arc jumps to 4 more enemies instead of 2 and reaches further; each jump hits a little softer'),
    tf('lightning.capacitor', 'Ultimate', 'Capacitor', 'Every Skyfall bolt leaves a charged node on the ground for 6 s; an enemy that steps near it calls down another strike'),
    tf('lightning.thunderclap', 'Slam', 'Thunderclap', 'Thunderdrop (C in the air) calls three bolts from the sky around your landing'),
    tf('lightning.magnet_rods', 'Technique', 'Magnet Rods', 'Your Rods pull nearby enemies toward them with arcs every second, bunching them up on your tripwire'),
  ],
  [El.Air]: [
    tf('air.lensing', 'Basic', 'Lensing Cutter', 'Cutters bend in flight onto the enemy nearest your crosshair'),
    tf('air.wind_wall', 'Slide', 'Wind Wall', 'Sliding leaves a wall of rising wind for 3 s that shoves back any enemy who touches it'),
    tf('air.fan', 'Basic', 'Fan of Blades', 'Each Cutter is a fan of three smaller blades spreading out'),
    tf('air.twin_cyclone', 'Technique', 'Twin Cyclone', 'Cyclone splits into two twisters that drift apart, sweeping a wide lane'),
    tf('air.tailwind', 'Move', 'Tailwind', 'Gust Leap blasts the ground you leave: enemies around your take-off point are thrown back'),
    tf('air.storm_slam', 'Ultimate', 'Storm Slam', 'When Eye of the Storm ends it hurls everything it held down into the ground for heavy damage'),
  ],
};
