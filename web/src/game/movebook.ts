import { ELEMENTS, El, INFO } from './elements';
import { COMBOS } from './kits/combos';

/**
 * Combos you have landed at least once are "learned": remembered on this computer and highlighted in the
 * move book (Esc menu). Unlearned ones are still listed, dimmed, so you can discover them.
 */
const KEY = 'shardborn.combo.';

export function isLearned(id: string): boolean {
  try { return localStorage.getItem(KEY + id) === '1'; } catch { return false; }
}

/** Remember a combo. Returns true the first time it is learned. */
export function learn(id: string): boolean {
  if (isLearned(id)) return false;
  try { localStorage.setItem(KEY + id, '1'); } catch { /* storage off: it shows NEW again next time */ }
  return true;
}

export function comboName(el: El, id: string): string {
  return COMBOS[el].find((c) => c.id === id)?.name ?? id.replace(/[-_]/g, ' ');
}

/** Find a combo by id in any element (teammates' combos). */
export function anyCombo(id: string): { el: El; name: string } | null {
  for (const el of ELEMENTS) {
    const c = COMBOS[el].find((x) => x.id === id);
    if (c) return { el, name: c.name };
  }
  return null;
}

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

/** The pause menu's "Moves" section ('' when your element has no combos yet). */
export function moveBookHtml(el: El): string {
  const list = COMBOS[el];
  if (!list.length) return '';
  const n = list.filter((c) => isLearned(c.id)).length;
  const rows = list.map((c) => {
    const ok = isLearned(c.id);
    return `<div class="move-row${ok ? ' learned' : ''}"><div class="move-top"><b>${esc(c.name)}</b>${ok ? '<span class="move-ok">LEARNED</span>' : '<span class="move-q">NOT YET LANDED</span>'}</div>`
      + `<div class="move-input">${esc(c.input)}</div><div class="move-desc">${esc(c.desc)}</div></div>`;
  }).join('');
  return `<h3>Moves &middot; ${INFO[el].name} <span class="muted">${n}/${list.length} learned</span></h3>${rows}`;
}
