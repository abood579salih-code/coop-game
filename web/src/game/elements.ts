/** Elements, their kits, statuses and the reactions between them. Pure data and rules. */

export enum El { Fire = 0, Water = 1, Earth = 2, Lightning = 3, Air = 4 }
export const ELEMENTS: El[] = [El.Fire, El.Water, El.Earth, El.Lightning, El.Air];

/** Status bits on an enemy. */
export enum St { Burn = 1, Soak = 2, Stagger = 4, Shock = 8 }
export const STATUS_OF: Record<El, number> = { [El.Fire]: St.Burn, [El.Water]: St.Soak, [El.Earth]: St.Stagger, [El.Lightning]: St.Shock, [El.Air]: 0 };

export interface ElementInfo {
  name: string;
  color: number;       // main colour (avatar, UI)
  glow: [number, number, number]; // HDR colour for effects (values > 1 bloom)
  blurb: string;
  basic: { name: string; rate: number; dmg: number; speed: number; radius: number; splash: number; pierce: boolean; hitscan: boolean };
  tech: { name: string; cd: number; dmg: number; radius: number; desc: string };
  ult: { name: string; dmg: number; radius: number };
  move: { name: string; charges: number; cd: number; desc: string };
}

export const INFO: Record<El, ElementInfo> = {
  [El.Fire]: {
    name: 'Fire', color: 0xff6a2a, glow: [4.0, 1.3, 0.35],
    blurb: 'Aim fireballs, land them, keep your heat down. Burns.',
    basic: { name: 'Fireball', rate: 3, dmg: 26, speed: 55, radius: 0.22, splash: 1.1, pierce: false, hitscan: false },
    tech: { name: 'Firebreak', cd: 8, dmg: 40, radius: 8, desc: 'Hold and sweep to draw a line of fire on the ground. Stored heat makes it burn hotter and longer. Fireballs through it catch fire.' },
    ult: { name: 'Wildfire', dmg: 200, radius: 9 },
    move: { name: 'Flame Jet', charges: 2, cd: 3, desc: 'Hold to fly low on flame jets: steer with your aim, look up to climb. 2 s of fuel; leaves a burning trail. Takeoff dumps your heat into a blast' },
  },
  [El.Water]: {
    name: 'Water', color: 0x3fb6ff, glow: [0.5, 2.0, 4.0],
    blurb: 'Fight near water: pools and puddles refill your tide. Soaks.',
    basic: { name: 'Water Whip', rate: 3.4, dmg: 15, speed: 60, radius: 0.18, splash: 0, pierce: false, hitscan: false },
    tech: { name: 'Current', cd: 5, dmg: 34, radius: 3, desc: 'Hold to steer a water orb with your aim (head hits crit); let go to crash it down.' },
    ult: { name: 'Riptide', dmg: 140, radius: 11 },
    move: { name: 'Surf', charges: 3, cd: 1.7, desc: 'Hold to surf; Space hops off, keep holding to catch the wave again faster' },
  },
  [El.Earth]: {
    name: 'Earth', color: 0xc99a5b, glow: [2.4, 1.6, 0.8],
    blurb: 'Stockpile stones, then kick them: slow, heavy, rooted. Staggers.',
    basic: { name: 'Stone Shard', rate: 2.2, dmg: 9, speed: 55, radius: 0.22, splash: 0, pierce: false, hitscan: false },
    tech: { name: 'Raise Stone', cd: 1.6, dmg: 40, radius: 3.2, desc: 'Stomp a rock out of the ground; it hovers beside you (up to 3). LMB kicks one where you aim (head = crit); click while a fresh rock flashes for a PERFECT kick: faster, harder, always staggers. No rocks: LMB throws a light shard.' },
    ult: { name: 'Cataclysm', dmg: 160, radius: 12 },
    move: { name: 'Pillar Launch', charges: 2, cd: 4.5, desc: 'A stone pillar punches up under you and throws you high. Stand still to land on top (a perch); it stays as cover and throws nearby enemies up' },
  },
  [El.Lightning]: {
    name: 'Lightning', color: 0xb89bff, glow: [2.6, 2.2, 5.0],
    blurb: 'Precise bolts: headshots chain, misses drain your static. Full static turns your blink into a storm. Shocks.',
    basic: { name: 'Bolt', rate: 4, dmg: 14, speed: 0, radius: 0, splash: 0, pierce: false, hitscan: true },
    tech: { name: 'Rod', cd: 8, dmg: 35, radius: 2.6, desc: 'Plant a rod: arcs re-fire from it, two rods make a tripwire.' },
    ult: { name: 'Skyfall', dmg: 70, radius: 10 },
    move: { name: 'Blink', charges: 2, cd: 4, desc: 'Teleport where you look, shocking the ground' },
  },
  [El.Air]: {
    name: 'Air', color: 0x9ff0d8, glow: [1.6, 3.6, 3.0],
    blurb: 'Fight from the air: blades thrown while airborne hit harder and crit wider. Spreads other elements.',
    basic: { name: 'Cutter', rate: 5, dmg: 12, speed: 60, radius: 0.2, splash: 0, pierce: false, hitscan: false },
    tech: { name: 'Cyclone', cd: 7.5, dmg: 8, radius: 2.2, desc: 'A tornado that drags enemies in and lifts them.' },
    ult: { name: 'Eye of the Storm', dmg: 120, radius: 13 },
    move: { name: 'Gust Leap', charges: 3, cd: 3, desc: 'A spiral updraft lifts you, then you ride a wind stream where you look (hold Shift to ride longer). Hold Space in the air to hover' },
  },
};

export const STATUS_TIME = 4; // seconds a status lasts
export const BURN_DPS = 5;

export enum Rx { None = 0, Conduct, Steam, Magma, Overload, Mud, Swirl }
export const REACTION_NAME: Record<Rx, string> = {
  [Rx.None]: '', [Rx.Conduct]: 'CONDUCT', [Rx.Steam]: 'STEAM BURST', [Rx.Magma]: 'MAGMA', [Rx.Overload]: 'OVERLOAD', [Rx.Mud]: 'MUD', [Rx.Swirl]: 'SWIRL',
};
export const REACTION_COLOR: Record<Rx, string> = {
  [Rx.None]: '#fff', [Rx.Conduct]: '#c9b6ff', [Rx.Steam]: '#e8f4ff', [Rx.Magma]: '#ff8a3a', [Rx.Overload]: '#ff5ae0', [Rx.Mud]: '#b08a5a', [Rx.Swirl]: '#9ff0d8',
};

/** Which reaction happens when element `el` hits something carrying `status`. */
export function reactionFor(el: El, status: number): Rx {
  if (el === El.Lightning && status & St.Soak) return Rx.Conduct;
  if (el === El.Fire && status & St.Soak) return Rx.Steam;
  if (el === El.Fire && status & St.Stagger) return Rx.Magma;
  if (el === El.Lightning && status & St.Burn) return Rx.Overload;
  if (el === El.Water && status & St.Stagger) return Rx.Mud;
  if (el === El.Air && status & (St.Burn | St.Soak | St.Shock)) return Rx.Swirl;
  return Rx.None;
}

// ---- Attunement (elemental enemies) -----------------------------------------

/**
 * The element that beats each element. One circle players can learn:
 * Water beats Fire, Fire beats Air, Air beats Earth, Earth beats Lightning, Lightning beats Water.
 */
export const BEATEN_BY: Record<El, El> = {
  [El.Fire]: El.Water, [El.Air]: El.Fire, [El.Earth]: El.Air, [El.Lightning]: El.Earth, [El.Water]: El.Lightning,
};
/** Damage taken by an attuned enemy from its own element, and from the element that beats it. */
export const AFFINITY = { resist: 0.6, weak: 1.5 };

/** How an attack of element `el` fares against an enemy attuned to `attune` (-1 = not attuned). */
export function affinity(attune: number, el: El): { mul: number; weak: boolean; resist: boolean } {
  if (attune < 0) return { mul: 1, weak: false, resist: false };
  if (el === attune) return { mul: AFFINITY.resist, weak: false, resist: true };
  if (BEATEN_BY[attune as El] === el) return { mul: AFFINITY.weak, weak: true, resist: false };
  return { mul: 1, weak: false, resist: false };
}

/** What kind of move a hit came from. Mirror enemies punish spamming one; bosses resist slam spam. */
export enum Src { Basic = 0, Tech = 1, Move = 2, Ult = 3, Slam = 4, Combo = 5 }
/** A heavy hit breaks shields and knocks fliers down. A launch of at least `up` flips armoured foes. */
export const HEAVY = { dmg: 40, knock: 8, up: 3 };
