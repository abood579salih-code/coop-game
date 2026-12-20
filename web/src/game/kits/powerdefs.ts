import { El } from '../elements';

/**
 * New powers: an extra active ability on the F key (one slot; taking a second replaces the first).
 * Data only (names, text, cooldowns, icons); the powers themselves live in powers.ts.
 */
export interface PowerDef { id: string; el: El; name: string; desc: string; cd: number; glyph: string }

/** 24x24 line icons (stroke = currentColor), drawn on the F button, the pick card and the perk row. */
const I = {
  ward: '<path d="M8 21h8M9.5 21l1-7h3l1 7"/><path d="M12 3c2.5 3 3.5 5 3.5 7a3.5 3.5 0 0 1-7 0c0-2 1-4 3.5-7z"/>',
  flare: '<circle cx="12" cy="12" r="5"/><path d="M12 1v3M12 20v3M1 12h3M20 12h3M4.2 4.2l2.1 2.1M17.7 17.7l2.1 2.1M4.2 19.8l2.1-2.1M17.7 6.3l2.1-2.1"/>',
  bubble: '<circle cx="12" cy="12" r="9"/><path d="M7.5 9.5a5 5 0 0 1 4-3.5"/><circle cx="12" cy="14" r="2.2"/>',
  prison: '<circle cx="12" cy="11" r="7"/><path d="M5 18c2 2 4 3 7 3s5-1 7-3"/><path d="M10 9l4 4M14 9l-4 4"/>',
  armor: '<path d="M12 2l8 3v6c0 5-3.5 9-8 11-4.5-2-8-6-8-11V5z"/><path d="M8 10l4 2 4-2M12 12v6"/>',
  wall: '<path d="M3 21V11l3-2 3 2v10M9 21V8l3-2 3 2v13M15 21V11l3-2 3 2v10"/>',
  pylon: '<path d="M12 22V6M8 22h8M9 10h6M10 14h4"/><path d="M12 6l-3-4M12 6l3-4"/><path d="M4 8l3 2M20 8l-3 2"/>',
  ball: '<circle cx="12" cy="12" r="5"/><path d="M12 7l-2 5h4l-2 5"/><path d="M3 6l3 2M21 6l-3 2M3 18l3-2M21 18l-3-2"/>',
  updraft: '<path d="M6 21V9M12 21V5M18 21V9"/><path d="M3 12l3-3 3 3M9 8l3-3 3 3M15 12l3-3 3 3"/>',
  slip: '<path d="M2 9h11a3 3 0 1 0-3-3"/><path d="M2 14h16a3 3 0 1 1-3 3"/><path d="M2 19h6"/>',
};
const svg = (p: string) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">${p}</svg>`;

export const POWERS: Record<El, PowerDef[]> = {
  [El.Fire]: [
    { id: 'p.flare_ward', el: El.Fire, name: 'Flare Ward', cd: 16, glyph: svg(I.ward),
      desc: 'F: plant a stone brazier at the crosshair. For 8 s its flame spits fire bolts at the nearest enemy.' },
    { id: 'p.solar_flare', el: El.Fire, name: 'Solar Flare', cd: 12, glyph: svg(I.flare),
      desc: 'F: hurl a slow, blazing sun. It bursts in a 5 m blast and leaves the ground burning.' },
  ],
  [El.Water]: [
    { id: 'p.bubble_shell', el: El.Water, name: 'Bubble Shell', cd: 18, glyph: svg(I.bubble),
      desc: 'F: a shell of water wraps you and every ally within 7 m, soaking up 30 damage for 5 s.' },
    { id: 'p.tide_prison', el: El.Water, name: 'Tide Prison', cd: 14, glyph: svg(I.prison),
      desc: 'F: throw a bubble that traps the first enemy it hits in a floating ball of water for 3 s (lifted, soaked, helpless).' },
  ],
  [El.Earth]: [
    { id: 'p.stone_armor', el: El.Earth, name: 'Stone Armor', cd: 20, glyph: svg(I.armor),
      desc: 'F: rock plates close over you for 6 s. They soak up 45 damage, every hit you take blasts shards back at enemies near you, and they burst outward at the end.' },
    { id: 'p.bulwark', el: El.Earth, name: 'Bulwark', cd: 14, glyph: svg(I.wall),
      desc: 'F: a curved wall of stone columns erupts at the crosshair (cover for 8 s). Enemies where it rises are thrown up.' },
  ],
  [El.Lightning]: [
    { id: 'p.storm_pylon', el: El.Lightning, name: 'Storm Pylon', cd: 16, glyph: svg(I.pylon),
      desc: 'F: plant a pylon for 8 s. Live arcs run from it to you and every ally within 14 m; enemies crossing an arc are shocked.' },
    { id: 'p.ball_lightning', el: El.Lightning, name: 'Ball Lightning', cd: 12, glyph: svg(I.ball),
      desc: 'F: release a crackling orb that drifts along your aim for 4 s, zapping up to two enemies around it several times a second.' },
  ],
  [El.Air]: [
    { id: 'p.updraft', el: El.Air, name: 'Updraft Zone', cd: 16, glyph: svg(I.updraft),
      desc: 'F: a column of rising wind at the crosshair for 6 s. Allies inside float up and drift; enemies inside are lifted off their feet.' },
    { id: 'p.slipstream', el: El.Air, name: 'Slipstream', cd: 16, glyph: svg(I.slip),
      desc: 'F: a rush of wind carries you and every ally within 9 m: +30% move speed for 6 s.' },
  ],
};

export function powerDef(id: string): PowerDef | null {
  for (const list of Object.values(POWERS)) for (const p of list) if (p.id === id) return p;
  return null;
}
