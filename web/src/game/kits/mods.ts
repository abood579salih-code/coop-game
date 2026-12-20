import { El } from '../elements';
import type { Upgrade } from '../upgrades';

const tf = (id: string, slot: string, name: string, desc: string): Upgrade => ({ id, name, desc, slot, kind: 'evolution', apply: (s) => { s.mods.add(id); } });

/**
 * Transformer upgrades: each changes how one ability works (or what it leaves behind). `apply` adds its id to
 * `s.mods`; kits check `c.hasMod(id)`. `kind` is 'evolution' so the pick screen styles it like one; `slot` names the
 * ability on the card. Several per element, plus the three evolutions in upgrades.ts; only seven per hero roll (ROLL in upgrades.ts).
 */
export const TRANSFORMERS: Record<El, Upgrade[]> = {
  [El.Fire]: [
    tf('fire.slow_burn', 'Basic', 'Slow Burn', 'Fireballs plant a seed where they land; a moment later it erupts into a flame pillar.'),
    tf('fire.cluster', 'Basic', 'Cluster Ball', 'A normal ball splits into 3 small bursts when it lands'),
    tf('fire.afterburner', 'Move', 'Afterburner', 'Flame Jet drops ember mines; burns fuel faster'),
    tf('fire.pressure_valve', 'Basic hold', 'Pressure Valve', 'Overheating blows out a big fireball at your crosshair and shortens the vent.'),
    tf('fire.backdraft', 'Technique', 'Backdraft', 'Firebreak pulls nearby enemies onto the flames'),
    tf('fire.starburst', 'Ultimate', 'Starburst', 'Wildfire bursts out in all six directions'),
    tf('fire.cinder_rain', 'Slam', 'Cinder Rain', 'Meteor Drop rains six fire blasts around the crater'),
  ],
  [El.Water]: [
    tf('water.spring_tide', 'Technique', 'Spring Tide', "The Current's crash leaves a healing spring for 5 s"),
    tf('water.undercurrent', 'Slide', 'Undercurrent', 'Sliding cuts a trench of water behind you that soaks, and shoves aside the enemies you slide past'),
    tf('water.undertow', 'Basic', 'Undertow', 'The on-beat heavy lash pulls the target and nearby foes toward you'),
    tf('water.geyser', 'Technique', 'Geyser', "The Current's crash is a geyser that launches enemies"),
    tf('water.maelstrom', 'Ultimate', 'Maelstrom', 'Riptide ends in a whirlpool that drags enemies in'),
    tf('water.surf_volley', 'Move', 'Surf Volley', 'Your wave fires water bolts at enemies while you surf'),
  ],
  [El.Earth]: [
    tf('earth.aftershock', 'Basic', 'Aftershock', 'Every Fissure erupts a second time half a second later, and the second wave launches enemies'),
    tf('earth.rampart', 'Basic', 'Rampart', 'A perfect kick that hits raises 3 stone pillars around the target'),
    tf('earth.shard_storm', 'Basic', 'Shard Storm', 'Shards fire in a 3-shard fan'),
    tf('earth.quarry', 'Technique', 'Quarry', 'Keep 5 small rocks hovering instead of fewer big ones'),
    tf('earth.grinder', 'Technique', 'Grinding Orbit', 'Your hovering rocks circle you and smash close enemies'),
    tf('earth.skystone', 'Kick', 'Skystone', 'Kicked rocks are lobbed and crash down where you aim'),
    tf('earth.sentinel', 'Move', 'Sentinel Pillar', 'Your launch pillar throws stones at enemies while it stands'),
  ],
  [El.Lightning]: [
    tf('lightning.static_charge', 'Technique', 'Static Charge', 'Your Rods build up charge and release a nova of bolts at nearby enemies every 3 s'),
    tf('lightning.live_wire', 'Basic', 'Live Wire', 'A bolt that crits leaves a shock zone for 3 s'),
    tf('lightning.phase_step', 'Move', 'Phase Step', 'Blink goes further and leaves a live wire behind'),
    tf('lightning.overclock', 'Basic', 'Overclock Arc', 'Headshot chains jump 3 times and reach 9 m.'),
    tf('lightning.capacitor', 'Ultimate', 'Capacitor', 'Skyfall bolts leave charged nodes that call more strikes'),
    tf('lightning.thunderclap', 'Slam', 'Thunderclap', 'Thunderdrop calls three bolts down around your landing'),
    tf('lightning.magnet_rods', 'Technique', 'Magnet Rods', 'Rods pull nearby enemies in with arcs'),
  ],
  [El.Air]: [
    tf('air.lensing', 'Basic', 'Lensing Cutter', 'Cutters bend in flight onto the enemy nearest your crosshair'),
    tf('air.slipstream', 'Basic', 'Slipstream Blades', 'Blades thrown in the air leave a wind trail that slows enemies'),
    tf('air.wind_wall', 'Slide', 'Wind Wall', 'Sliding leaves a wall of wind that shoves enemies back'),
    tf('air.fan', 'Basic', 'Fan of Blades', 'Each Cutter is a fan of three smaller blades spreading out'),
    tf('air.twin_cyclone', 'Technique', 'Twin Cyclone', 'Cyclone splits into two twisters that sweep a wide lane'),
    tf('air.tailwind', 'Move', 'Tailwind', 'Gust Leap blasts enemies around your take-off point'),
    tf('air.storm_slam', 'Ultimate', 'Storm Slam', 'Eye of the Storm ends by slamming its enemies down'),
  ],
};
