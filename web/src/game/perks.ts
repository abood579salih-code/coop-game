import { El } from './elements';
import { BOOSTS, EVOLUTIONS, KEYSTONES } from './upgrades';
import { TRANSFORMERS } from './kits/mods';
import { KS } from './flow';
import { powerDef } from './kits/powerdefs';

/**
 * The perks you have this run, as the HUD shows them: one small icon each, near the health bar.
 * Always-on perks glow steadily (with a stack count). Conditional perks are dim until their condition
 * holds (Momentum at speed, Vigor when it heals you), then light up.
 */

export interface PerkView {
  id: string;
  name: string;
  desc: string;
  stacks: number;
  /** Lit only while a condition holds. */
  cond: boolean;
  kind: 'boost' | 'evolution' | 'drop' | 'transformer' | 'keystone' | 'power';
  glyph: string;
}

/** 24x24 line glyphs (stroke = currentColor). Kept tiny and bold so they read at 26 px. */
const G: Record<string, string> = {
  power: '<path d="M12 2l2.6 6.2L21 9l-5 4.4L17.6 20 12 16.6 6.4 20 8 13.4 3 9l6.4-.8z"/>',
  tempo: '<path d="M4 5l7 7-7 7M12 5l7 7-7 7"/>',
  focus: '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/><path d="M12 1v4M12 19v4M1 12h4M19 12h4"/>',
  vigor: '<path d="M12 21s-8-5.2-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.8-8 11-8 11z"/><path d="M8 12h2.5l1.2-2.5 1.6 5 1.2-2.5H16"/>',
  reach: '<circle cx="12" cy="12" r="2.5"/><path d="M6.3 6.3a8 8 0 0 0 0 11.4M17.7 6.3a8 8 0 0 1 0 11.4M3.5 3.5a12 12 0 0 0 0 17M20.5 3.5a12 12 0 0 1 0 17"/>',
  swift: '<path d="M3 17c5 0 9-3 11-8l2-4 1 5 4 1-4 2c-2 4-6 6-10 6"/><path d="M3 12h5M5 8h4"/>',
  momentum: '<path d="M2 8h6M1 12h8M2 16h6"/><path d="M11 6l8 6-8 6z"/>',
  battery: '<rect x="3" y="7" width="16" height="10" rx="2"/><path d="M21 10v4M11 8.5L8.5 12.5h4L10 15.5"/>',
  ember: '<path d="M12 2l5 7-5 13-5-13z"/><path d="M7 9h10M12 2v20"/>',
  shard: '<path d="M12 2l1.8 6.2L20 10l-6.2 1.8L12 18l-1.8-6.2L4 10l6.2-1.8z"/><path d="M19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z"/>',
  evo: '<path d="M12 2l9 10-9 10-9-10z"/>',
  transformer: '<path d="M12 2l8.5 5v10L12 22l-8.5-5V7z"/><path d="M7.5 10h8l-2.2-2.2M16.5 14h-8l2.2 2.2"/>',
  keystone: '<path d="M6.5 21L8.5 3h7l2 18z"/><path d="M10 8.5h4M9.5 13.5h5"/>',
};

const ROMAN = ['I', 'II', 'III'];

/** Ids of perks that are conditional (dim until active). */
export const CONDITIONAL = new Set<string>(['momentum', 'vigor', KS.restless, KS.daredevil]);
const COND_NOTE: Record<string, string> = {
  momentum: ' (lights up when you are fast enough)',
  vigor: ' (lights up when it heals you)',
  [KS.restless]: ' (lights up while your skill bonus is doubled; dims while you stand still)',
  [KS.daredevil]: ' (lights up at Torrent or higher)',
};

/** Glyph markup for a perk (evolutions get a numbered diamond). */
function glyphFor(id: string, evoIndex = -1): string {
  if (evoIndex >= 0) return `<svg viewBox="0 0 24 24">${G.evo}<text x="12" y="15.5" text-anchor="middle">${ROMAN[evoIndex]}</text></svg>`;
  return `<svg viewBox="0 0 24 24">${G[id] ?? G.power}</svg>`;
}

/** Build the list from what you've taken (boost ids, repeats = stacks), your evolutions and drop stacks. */
export function perkList(el: El, taken: string[], evo: [boolean, boolean, boolean], embers: number, shards = 0, mods: ReadonlySet<string> = new Set(), power = ''): PerkView[] {
  const out: PerkView[] = [];
  const pw = power ? powerDef(power) : null;
  // the new power first, with its own icon (the glyph is a whole <svg>)
  if (pw) out.push({ id: pw.id, name: `${pw.name} (F)`, desc: pw.desc, stacks: 1, cond: false, kind: 'power', glyph: pw.glyph });
  const evos = EVOLUTIONS[el];
  for (const k of KEYSTONES) if (mods.has(k.id)) out.push({ id: k.id, name: k.name, desc: `${k.desc}. Cost: ${k.cost}${COND_NOTE[k.id] ?? ''}`, stacks: 1, cond: CONDITIONAL.has(k.id), kind: 'keystone', glyph: glyphFor('keystone') });
  evo.forEach((has, i) => { if (has) out.push({ id: `evo${i + 1}`, name: evos[i].name, desc: evos[i].desc, stacks: 1, cond: false, kind: 'evolution', glyph: glyphFor('', i) }); });
  for (const t of TRANSFORMERS[el]) if (mods.has(t.id)) out.push({ id: t.id, name: t.name, desc: t.desc, stacks: 1, cond: false, kind: 'transformer', glyph: glyphFor('transformer') });
  for (const b of BOOSTS) {
    const n = taken.filter((t) => t === b.id).length;
    if (n) out.push({ id: b.id, name: b.name, desc: b.desc + (COND_NOTE[b.id] ?? ''), stacks: n, cond: CONDITIONAL.has(b.id), kind: 'boost', glyph: glyphFor(b.id) });
  }
  if (embers > 0) out.push({ id: 'ember', name: 'Ember Shards', desc: `+${embers * 3}% damage for the rest of the run (+3% each)`, stacks: embers, cond: false, kind: 'drop', glyph: glyphFor('ember') });
  if (shards > 0) out.push({ id: 'shard', name: 'Shardstone', desc: 'A new ability to choose (a transformer or a new power), offered as soon as the fight is over', stacks: shards, cond: false, kind: 'drop', glyph: glyphFor('shard') });
  return out;
}
