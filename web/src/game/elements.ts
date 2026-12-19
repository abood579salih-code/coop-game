/** Elements, their kits, statuses and the reactions between them. Pure data and rules. */

export enum El { Fire = 0, Water = 1, Earth = 2, Lightning = 3 }
export const ELEMENTS: El[] = [El.Fire, El.Water, El.Earth, El.Lightning];

/** Status bits on an enemy. */
export enum St { Burn = 1, Soak = 2, Stagger = 4, Shock = 8 }
export const STATUS_OF: Record<El, St> = { [El.Fire]: St.Burn, [El.Water]: St.Soak, [El.Earth]: St.Stagger, [El.Lightning]: St.Shock };

export interface ElementInfo {
  name: string;
  color: number;       // main colour (avatar, UI)
  glow: [number, number, number]; // HDR colour for effects (values > 1 bloom)
  blurb: string;
  basic: { name: string; rate: number; dmg: number; speed: number; radius: number; splash: number; pierce: boolean; hitscan: boolean };
  tech: { name: string; cd: number; dmg: number; radius: number; desc: string };
  ult: { name: string; dmg: number; radius: number };
}

export const INFO: Record<El, ElementInfo> = {
  [El.Fire]: {
    name: 'Fire', color: 0xff6a2a, glow: [4.0, 1.3, 0.35],
    blurb: 'Fast fireballs. Burns.',
    basic: { name: 'Fire darts', rate: 8, dmg: 9, speed: 48, radius: 0.26, splash: 0, pierce: false, hitscan: false },
    tech: { name: 'Flare Burst', cd: 6, dmg: 40, radius: 8, desc: 'Blast a cone of flame ahead of you.' },
    ult: { name: 'Meteor', dmg: 200, radius: 9 },
  },
  [El.Water]: {
    name: 'Water', color: 0x3fb6ff, glow: [0.5, 2.0, 4.0],
    blurb: 'Piercing water lashes. Soaks. Heals friends.',
    basic: { name: 'Water lash', rate: 4, dmg: 15, speed: 36, radius: 0.28, splash: 0, pierce: true, hitscan: false },
    tech: { name: 'Tide Ring', cd: 8, dmg: 30, radius: 7, desc: 'A ring of water knocks enemies back and heals nearby friends.' },
    ult: { name: 'Great Wave', dmg: 140, radius: 11 },
  },
  [El.Earth]: {
    name: 'Earth', color: 0xc99a5b, glow: [2.4, 1.6, 0.8],
    blurb: 'Heavy boulders. Staggers.',
    basic: { name: 'Boulder', rate: 2.2, dmg: 34, speed: 32, radius: 0.42, splash: 2.2, pierce: false, hitscan: false },
    tech: { name: 'Stone Spire', cd: 7, dmg: 55, radius: 3.2, desc: 'A spire of rock erupts where you aim.' },
    ult: { name: 'Quake', dmg: 160, radius: 12 },
  },
  [El.Lightning]: {
    name: 'Lightning', color: 0xb89bff, glow: [2.6, 2.2, 5.0],
    blurb: 'Instant bolts that jump. Shocks.',
    basic: { name: 'Arc bolt', rate: 5, dmg: 11, speed: 0, radius: 0, splash: 0, pierce: false, hitscan: true },
    tech: { name: 'Thunder Step', cd: 5, dmg: 35, radius: 2.6, desc: 'Blink forward, shocking everything you pass.' },
    ult: { name: 'Storm', dmg: 70, radius: 20 },
  },
};

export const STATUS_TIME = 4; // seconds a status lasts
export const BURN_DPS = 5;

export enum Rx { None = 0, Conduct, Steam, Magma, Overload, Mud }
export const REACTION_NAME: Record<Rx, string> = {
  [Rx.None]: '', [Rx.Conduct]: 'CONDUCT', [Rx.Steam]: 'STEAM BURST', [Rx.Magma]: 'MAGMA', [Rx.Overload]: 'OVERLOAD', [Rx.Mud]: 'MUD',
};
export const REACTION_COLOR: Record<Rx, string> = {
  [Rx.None]: '#fff', [Rx.Conduct]: '#c9b6ff', [Rx.Steam]: '#e8f4ff', [Rx.Magma]: '#ff8a3a', [Rx.Overload]: '#ff5ae0', [Rx.Mud]: '#b08a5a',
};

/** Which reaction happens when element `el` hits something carrying `status`. */
export function reactionFor(el: El, status: number): Rx {
  if (el === El.Lightning && status & St.Soak) return Rx.Conduct;
  if (el === El.Fire && status & St.Soak) return Rx.Steam;
  if (el === El.Fire && status & St.Stagger) return Rx.Magma;
  if (el === El.Lightning && status & St.Burn) return Rx.Overload;
  if (el === El.Water && status & St.Stagger) return Rx.Mud;
  return Rx.None;
}
