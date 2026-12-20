import { ELEMENTS, INFO, type El } from '../game/elements';
import { ABILITY, EMBLEM } from './icons';

/**
 * In-game hero switch (pause menu > Change hero). Five carved tiles; your hero is marked, friends' heroes show
 * their name. Picking one swaps you on the spot: same run, same place, no lobby, no loading.
 */
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const hex = (n: number) => '#' + n.toString(16).padStart(6, '0');

export function openHeroPick(parent: HTMLElement, o: { current: El; friends: { name: string; el: number }[]; block: string; pick: (el: El) => void; close: () => void }): void {
  const m = document.createElement('div');
  m.className = 'ts-modal hero-pick';
  const tiles = ELEMENTS.map((el) => {
    const i = INFO[el];
    const who = o.friends.filter((f) => f.el === el).map((f) => f.name);
    const cur = el === o.current;
    return `<button type="button" class="hp-tile${cur ? ' cur' : ''}" data-el="${el}" style="--c:${hex(i.color)}" ${o.block || cur ? 'disabled' : ''}>
      <i class="hp-emb">${EMBLEM[el]}</i><b>${esc(i.name)}</b><span class="hp-blurb">${esc(i.blurb.split('. ')[0].replace(/\.$/, ''))}</span>
      <span class="hp-kit">${(['tech', 'move', 'ult'] as const).map((k) => `<i>${ABILITY[el][k]}</i>`).join('')}</span>
      ${cur ? '<em class="hp-tag">Playing</em>' : who.length ? `<em class="hp-tag friend">${esc(who.join(', '))}</em>` : ''}</button>`;
  }).join('');
  m.innerHTML = `<div class="stone hero-pick-box"><header class="st-head"><h2>Change hero</h2><i class="st-gems"><b></b><b></b><b></b><b></b><b></b></i></header>
    <p class="hp-note${o.block ? ' warn' : ''}">${o.block ? esc(o.block) : 'Same run, same place. Shared upgrades stay; hero upgrades carry over or come back as Shardstones.'}</p>
    <div class="hp-tiles">${tiles}</div>
    <div class="set-foot"><span></span><button class="st-back">Back</button></div></div>`;
  const close = () => { m.remove(); removeEventListener('keydown', key, true); o.close(); };
  const key = (e: KeyboardEvent) => {
    if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); close(); return; }
    const n = Number(e.key);
    if (n >= 1 && n <= 5 && !o.block && ELEMENTS[n - 1] !== o.current) { e.stopPropagation(); m.remove(); removeEventListener('keydown', key, true); o.pick(ELEMENTS[n - 1]); }
  };
  m.addEventListener('click', (e) => {
    const t = e.target as HTMLElement;
    if (t === m || t.closest('.st-back')) { close(); return; }
    const b = t.closest('.hp-tile') as HTMLButtonElement | null;
    if (b && !b.disabled) { m.remove(); removeEventListener('keydown', key, true); o.pick(Number(b.dataset.el) as El); }
  });
  addEventListener('keydown', key, true);
  parent.append(m);
}
