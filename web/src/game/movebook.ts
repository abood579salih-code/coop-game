import { ELEMENTS, El, INFO } from './elements';
import { COMBOS } from './kits/combos';
import { profile } from './profile';
import { talents } from './talents';

/**
 * Combos you have landed at least once are "learned": remembered in the profile (profile.ts) and highlighted in
 * the move book (Esc menu). Unlearned ones are still listed, dimmed, so you can discover them. Combos not yet
 * unlocked in the talent tree are listed as locked, with their Shard cost.
 */
export function isLearned(id: string): boolean { return profile.isLearned(id); }

/** Remember a combo. Returns true the first time it is learned. */
export function learn(id: string): boolean { return profile.learn(id); }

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
    if (!profile.comboUnlocked(el, c.id)) {
      const node = talents.comboNode(c.id);
      return `<div class="move-row locked"><div class="move-top"><b>${esc(c.name)}</b><span class="move-q">LOCKED</span></div>`
        + `<div class="move-input">Unlock in talents${node ? ` &middot; ${node.cost} Shards` : ''}</div><div class="move-desc">${esc(c.desc)}</div></div>`;
    }
    const ok = isLearned(c.id);
    return `<div class="move-row${ok ? ' learned' : ''}"><div class="move-top"><b>${esc(c.name)}</b>${ok ? '<span class="move-ok">LEARNED</span>' : '<span class="move-q">NOT YET LANDED</span>'}</div>`
      + `<div class="move-input">${esc(c.input)}</div><div class="move-desc">${esc(c.desc)}</div></div>`;
  }).join('');
  return `<h3>Moves &middot; ${INFO[el].name} <span class="muted">${n}/${list.length} learned</span></h3>${rows}`;
}
