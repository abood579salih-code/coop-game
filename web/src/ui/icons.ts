import { El } from '../game/elements';

/**
 * Hand-drawn 24x24 SVG glyphs for the elements and every ability slot. They take the colour of their
 * container (currentColor). `f` parts are filled, the rest are stroked (styles in ui.css: svg.ic).
 */
const svg = (body: string) => `<svg class="ic" viewBox="0 0 24 24" aria-hidden="true">${body}</svg>`;

/** Element emblems (filled silhouettes). */
export const EMBLEM: Record<El, string> = {
  [El.Fire]: svg('<path class="f" d="M12.2 1.8c.6 3.6 5.8 5.9 5.8 12a6 6 0 0 1-12 0c0-2.9 1.6-4.8 2.9-5.9-.1 1.9.7 3.3 2 3.6-.6-3.1.1-6.6 1.3-9.7z"/><path class="cut" d="M12 20.2a2.6 2.6 0 0 1-2.6-2.6c0-1.7 1.4-2.6 2.1-4 .9 1.4 3.1 2.2 3.1 4a2.6 2.6 0 0 1-2.6 2.6z"/>'),
  [El.Water]: svg('<path class="f" d="M12 2.2c3.6 4.9 6.6 8.3 6.6 12.2a6.6 6.6 0 0 1-13.2 0C5.4 10.5 8.4 7.1 12 2.2z"/><path class="cut" d="M8.6 15.2c.3 1.6 1.5 2.7 3 2.9"/>'),
  [El.Earth]: svg('<path class="f" d="M2.5 20.5l4.8-9.2 2.8 3.4L13.8 5l7.7 15.5z"/><path class="cut" d="M13.8 5l-1.2 6.2 2.4 2.1-1.3 3.4"/>'),
  [El.Lightning]: svg('<path class="f" d="M14.2 1.8L4.6 13.6h6.2l-1.6 8.6 9.9-12.6h-6.4z"/>'),
  [El.Air]: svg('<path d="M3 8.5h10.5a3 3 0 1 0-3-3"/><path d="M3 12.5h15a3 3 0 1 1-3 3"/><path d="M3 16.5h6.5"/>'),
};

type Slot = 'basic' | 'tech' | 'move' | 'ult';

/** One glyph per ability, per element. */
export const ABILITY: Record<El, Record<Slot, string>> = {
  [El.Fire]: {
    basic: svg('<circle class="f" cx="15" cy="9" r="4"/><path d="M11.5 12.5L4 20M9 9.5L5 13.5M14.5 14.5l-4 4"/>'),
    tech: svg('<path class="f" d="M4 13c0-3 2.4-4.4 3.4-6 .5 2 2 2.8 2 5a2.7 2.7 0 0 1-5.4 1z"/><path class="f" d="M9.6 10.6c0-3.6 3-5.4 4.2-7.6.7 2.5 2.6 3.6 2.6 6.4a3.4 3.4 0 0 1-6.8 1.2z"/><path class="f" d="M15 15.4c0-2.6 2-3.8 2.8-5.3.5 1.7 1.8 2.5 1.8 4.4a2.3 2.3 0 0 1-4.6.9z"/><path d="M3.5 20.5h17"/>'),
    move: svg('<path d="M12 3v10M8 7l4-4 4 4"/><path class="f" d="M12 14.5c1.6 1.5 3 2.6 3 4.4a3 3 0 0 1-6 0c0-1.8 1.4-2.9 3-4.4z"/>'),
    ult: svg('<path class="f" d="M12 1.8l2.2 5 5-2.2-2.2 5 5.2 2.4-5.2 2.4 2.2 5-5-2.2-2.2 5-2.2-5-5 2.2 2.2-5L1.8 12l5.2-2.4-2.2-5 5 2.2z"/><circle class="cut" cx="12" cy="12" r="3.2"/>'),
  },
  [El.Water]: {
    basic: svg('<path d="M3 18c3.5 0 4-6 8-6s3.5 5 6.5 5c1.6 0 2.8-1.4 3.5-3"/><circle class="f" cx="20.6" cy="11.6" r="1.6"/>'),
    tech: svg('<path d="M4 20c0-6 4-9 8-9a4 4 0 0 1 0 8 2 2 0 0 1 0-4"/><path d="M12 11c0-4 3-7 8-7"/><circle class="f" cx="20" cy="4" r="1.6"/>'),
    move: svg('<path class="f" d="M2.5 19.5c2.5-6 6-11 12-11 3 0 5 1.6 5.8 4.2-1.4-1-3.4-1.3-4.6-.2-1.8 1.6-.6 4.5 1.8 5.1-3.4 1.3-8.6 1.9-15 1.9z"/><path d="M2.5 22h19"/>'),
    ult: svg('<path d="M12 12a2 2 0 1 1 2-2"/><path d="M14 10a4.5 4.5 0 1 1-4.5-4.5"/><path d="M9.5 5.5A7.5 7.5 0 1 1 3 13"/><path d="M3 13A9.5 9.5 0 0 1 12 2.5"/>'),
  },
  [El.Earth]: {
    basic: svg('<path d="M3 21l4-5 1 3 4-6 1 3 4-5 1 2 3-3"/><path class="f" d="M10 6l2-3 2.5 2-1 3z"/>'),
    tech: svg('<path class="f" d="M13 4.5l5.5 2 2 5.5-3 5-5.6.6L7.8 13l1-5.8z"/><path d="M2.5 9h4M2 13h4.5M3 17h5"/><path class="cut" d="M13 9l2 2.5-1.8 2.2"/>'),
    move: svg('<path class="f" d="M8 11h8v10H8z"/><path class="f" d="M7 9.5l5-1.5 5 1.5-1 1.5H8z"/><path d="M12 6V1.8M9.2 4.4L12 1.6l2.8 2.8"/><path d="M3 21h18"/>'),
    ult: svg('<path class="f" d="M3 21l2.5-8 2.5 8zM9 21l3-13 3 13zM16 21l2.5-9 2.5 9z"/><path d="M4 7l2 2M12 2.5v2.5M20 6l-2 2"/>'),
  },
  [El.Lightning]: {
    basic: svg('<path d="M2.5 13l4-5 3 6 4-8 3 7 3-4 2 2"/>'),
    tech: svg('<path d="M12 9v12.5M9 21.5h6"/><circle class="f" cx="12" cy="6.5" r="3"/><path d="M5 3.5l2.5 2M19 3.5l-2.5 2M4 10h3M17 10h3"/>'),
    move: svg('<path d="M3 12h2M7 12h2M11 12h2"/><path d="M15 7l5 5-5 5"/><circle class="f" cx="4" cy="12" r="0"/>'),
    ult: svg('<path class="f" d="M6.5 11a4.5 4.5 0 0 1 .6-9 5.5 5.5 0 0 1 10.3 1.6A3.7 3.7 0 0 1 17.5 11z"/><path class="f" d="M9.5 12.5l-2.8 5h2.6l-1.3 4.8 4.8-6.3h-2.7l1.6-3.5zM16 12.5l-1.8 3.4h1.8l-.8 3.1 3.2-4.3h-1.8l1-2.2z"/>'),
  },
  [El.Air]: {
    basic: svg('<path class="f" d="M3 19C5 9 13 4 21 4c-5 2-9.5 7-11 13.5z"/><path d="M5 21.5c3-1 5-1.6 8-1.6"/>'),
    tech: svg('<path d="M3 4h18M5 8h14M7.5 12h9M9.5 16h5.5M11 20h3"/>'),
    move: svg('<path d="M7 21c-3-3-3-7 0-9s6-1 6 2-4 3-4 0"/><path d="M13 12V2.5M9.8 5.6L13 2.4l3.2 3.2"/><path d="M17 15c2 0 3.5 1 3.5 3"/>'),
    ult: svg('<path d="M2 12c3-5 6.5-7.5 10-7.5S19 7 22 12c-3 5-6.5 7.5-10 7.5S5 17 2 12z"/><path d="M12 15.2a3.2 3.2 0 1 1 3.2-3.2"/><circle class="f" cx="12" cy="12" r="1.2"/>'),
  },
};

/** Small UI glyphs. */
export const UI_ICON = {
  gear: svg('<circle cx="12" cy="12" r="3.2"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1"/>'),
  keys: svg('<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6 10h.01M9.3 10h.01M12.6 10h.01M15.9 10h.01M7.5 14h9"/>'),
  link: svg('<path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3A4 4 0 0 0 11 18.7l1-1"/>'),
  plus: svg('<path d="M12 5v14M5 12h14"/>'),
  play: svg('<path class="f" d="M7 4.5v15l12.5-7.5z"/>'),
  back: svg('<path d="M15 5l-7 7 7 7"/>'),
  crown: svg('<path class="f" d="M3 18l1.5-10 5 5L12 6l2.5 7 5-5L21 18z"/>'),
};
