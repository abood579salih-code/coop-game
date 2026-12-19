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
    blurb: 'Fast fireballs. Burns.',
    basic: { name: 'Fire darts', rate: 8, dmg: 9, speed: 48, radius: 0.26, splash: 0, pierce: false, hitscan: false },
    tech: { name: 'Flare Burst', cd: 6, dmg: 40, radius: 8, desc: 'Blast a cone of flame ahead of you.' },
    ult: { name: 'Meteor', dmg: 200, radius: 9 },
    move: { name: 'Rocket Dash', charges: 2, cd: 2.4, desc: 'Blast forward, leaving a fire trail' },
  },
  [El.Water]: {
    name: 'Water', color: 0x3fb6ff, glow: [0.5, 2.0, 4.0],
    blurb: 'Steer water and ride it. Soaks. Heals friends.',
    basic: { name: 'Water lash', rate: 4, dmg: 15, speed: 36, radius: 0.28, splash: 0, pierce: true, hitscan: false },
    tech: { name: 'Tide Push', cd: 7, dmg: 26, radius: 7, desc: 'A breaking wave shoves enemies back and leaves the ground wet.' },
    ult: { name: 'Great Wave', dmg: 140, radius: 11 },
    move: { name: 'Wave Ride', charges: 3, cd: 1.7, desc: 'Hold to ride a surge of water. Hold Space to rise on it' },
  },
  [El.Earth]: {
    name: 'Earth', color: 0xc99a5b, glow: [2.4, 1.6, 0.8],
    blurb: 'Break the ground and kick it at them. Staggers.',
    basic: { name: 'Fissure', rate: 1.6, dmg: 20, speed: 32, radius: 0.42, splash: 2.2, pierce: false, hitscan: false },
    tech: { name: 'Uproot & Kick', cd: 6, dmg: 60, radius: 3.2, desc: 'Raise a boulder, then kick it (RMB or LMB) through enemies.' },
    ult: { name: 'Cataclysm', dmg: 160, radius: 12 },
    move: { name: 'Stone Step', charges: 2, cd: 6, desc: 'A pillar vaults you forward (or up if you look up) and stays as cover' },
  },
  [El.Lightning]: {
    name: 'Lightning', color: 0xb89bff, glow: [2.6, 2.2, 5.0],
    blurb: 'Instant bolts that jump. Shocks.',
    basic: { name: 'Arc bolt', rate: 5, dmg: 11, speed: 0, radius: 0, splash: 0, pierce: false, hitscan: true },
    tech: { name: 'Thunder Step', cd: 5, dmg: 35, radius: 2.6, desc: 'Blink forward, shocking everything you pass.' },
    ult: { name: 'Storm', dmg: 70, radius: 20 },
    move: { name: 'Blink', charges: 3, cd: 2.2, desc: 'Teleport where you look, shocking the ground' },
  },
  [El.Air]: {
    name: 'Air', color: 0x9ff0d8, glow: [1.6, 3.6, 3.0],
    blurb: 'Piercing wind blades. Spreads other elements.',
    basic: { name: 'Wind blade', rate: 5, dmg: 12, speed: 55, radius: 0.3, splash: 0, pierce: true, hitscan: false },
    tech: { name: 'Tornado', cd: 7, dmg: 8, radius: 3.5, desc: 'A tornado that drags enemies in and lifts them.' },
    ult: { name: 'Hurricane', dmg: 120, radius: 13 },
    move: { name: 'Gust', charges: 3, cd: 1.9, desc: 'Burst of wind where you look. Hold Space in the air to glide' },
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
