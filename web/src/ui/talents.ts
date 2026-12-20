import { El, ELEMENTS, INFO } from '../game/elements';
import { COMBOS } from '../game/kits/combos';
import { talents, type TalentNode } from '../game/talents';
import { profile } from '../game/profile';
import { EMBLEM } from './icons';

/**
 * Talent tree screen. A carved-stone tablet with one tab per tree (Core + the five heroes). Each tree is a
 * small grid of diamond sockets joined by gold inlay: lit when you own a node, glowing when you can afford it,
 * dark while its parents are missing. Click a node to read it in the side panel; buy it there (no misclicks).
 */
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const hex = (n: number) => '#' + n.toString(16).padStart(6, '0');
const ic = (p: string) => `<svg class="ic" viewBox="0 0 24 24" aria-hidden="true">${p}</svg>`;

/** The icon hints talents.ts uses. */
const ICON: Record<string, string> = {
  combo: ic('<path d="M4 18l5-5M9 13l3 3 8-8"/><path d="M14 8h6v6"/><path class="f" d="M3 19.5l2-2 1.5 1.5-2 2z"/>'),
  card: ic('<rect x="6" y="3" width="12" height="18" rx="2"/><path d="M12 8l2 4-2 4-2-4z"/>'),
  keystone: ic('<path d="M6.5 21L8.5 3h7l2 18z"/><path d="M10 8.5h4M9.5 13.5h5"/>'),
  heart: ic('<path d="M12 20s-7.5-4.8-7.5-10.2A4.2 4.2 0 0 1 12 7.2a4.2 4.2 0 0 1 7.5 2.6C19.5 15.2 12 20 12 20z"/>'),
  reroll: ic('<path d="M19 8a8 8 0 1 0 1 6"/><path d="M19 3v5h-5"/>'),
  gem: ic('<path d="M6 4h12l3 5-9 11L3 9z"/><path d="M3 9h18M9 4l3 16 3-16"/>'),
  drop: ic('<path d="M12 3l6 8-6 10-6-10z"/><path d="M12 3v18"/>'),
  shield: ic('<path d="M12 3l7 3v6c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6z"/>'),
  bolt: ic('<path class="f" d="M13.5 2L5 13.5h6L9.5 22 19 10h-6.5z"/>'),
  star: ic('<path d="M12 2.5l2.8 6 6.5.7-4.9 4.4 1.4 6.4L12 16.8 6.2 20l1.4-6.4L2.7 9.2l6.5-.7z"/>'),
  power: ic('<circle cx="12" cy="12" r="8.5"/><path class="f" d="M12 6l1.6 4.4L18 12l-4.4 1.6L12 18l-1.6-4.4L6 12l4.4-1.6z"/>'),
  clock: ic('<circle cx="12" cy="12" r="8.5"/><path d="M12 7v5l3.5 2"/>'),
};
const SHARD = ic('<path class="f" d="M12 2l4 8-4 12-4-12z"/>');
const KIND: Record<TalentNode['kind'], string> = { combo: 'Combo', unlock: 'New cards', sidegrade: 'Playstyle', power: 'Start choice', stat: 'Stat' };

type Tab = El | 'core';

export class TalentScreen {
  readonly root = document.createElement('div');
  private tab: Tab;
  private sel: string | null = null;
  private off: () => void;

  constructor(parent: HTMLElement, el: El, private onClose: () => void) {
    this.tab = el;
    this.root.className = 'ts-modal tal-modal';
    this.root.addEventListener('click', (e) => this.click(e));
    this.root.addEventListener('mousedown', (e) => e.stopPropagation());
    addEventListener('keydown', this.key, true);
    this.off = profile.onChange(() => this.draw());
    parent.append(this.root);
    this.pickDefault();
    this.draw();
  }

  close(): void {
    removeEventListener('keydown', this.key, true);
    this.off();
    this.root.remove();
    this.onClose();
  }

  private key = (e: KeyboardEvent) => {
    if (/^F\d+$/.test(e.code)) return;
    e.stopPropagation(); // the lobby's hero keys (1-5, arrows, Enter) stay behind the panel
    if (e.key === 'Escape') { e.preventDefault(); this.close(); }
  };

  /** Select the first node you can buy (else the first one), so the side panel is never empty. */
  private pickDefault(): void {
    const list = talents.list(this.tab);
    this.sel = (list.find((n) => profile.canBuy(n.id) === 'ok') ?? list.find((n) => !profile.has(n.id)) ?? list[0])?.id ?? null;
  }

  private click(e: MouseEvent): void {
    const t = e.target as HTMLElement;
    if (t === this.root || t.closest('.st-back')) { this.close(); return; }
    const tab = t.closest('[data-tab]') as HTMLElement | null;
    if (tab) { const v = tab.dataset.tab!; this.tab = v === 'core' ? 'core' : (Number(v) as El); this.pickDefault(); this.draw(); return; }
    const node = t.closest('[data-node]') as HTMLElement | null;
    if (node) { this.sel = node.dataset.node!; this.draw(); return; }
    if (t.closest('.tal-buy') && this.sel && profile.buy(this.sel)) {
      // profile.onChange redraws; mark the node so it plays its unlock flash
      requestAnimationFrame(() => this.root.querySelector(`[data-node="${CSS.escape(this.sel!)}"]`)?.classList.add('just'));
    }
  }

  private draw(): void {
    const tab = this.tab;
    const col = tab === 'core' ? '#f3c56a' : hex(INFO[tab].color);
    const list = talents.list(tab);
    const rows = Math.max(...list.map((n) => n.row)) + 1;
    const X = (c: number) => 16.667 + c * 33.333; // % across
    const Y = (r: number) => r * 118 + 56;        // px down
    const h = rows * 118;

    const lines = list.flatMap((n) => n.requires.map((rid) => {
      const p = talents.get(rid);
      if (!p || p.el !== n.el) return '';
      const lit = profile.has(rid) ? (profile.has(n.id) ? ' own' : ' open') : '';
      return `<line class="tl${lit}" x1="${X(p.col)}%" y1="${Y(p.row)}" x2="${X(n.col)}%" y2="${Y(n.row)}"/>`;
    })).join('');

    const nodes = list.map((n) => {
      const st = profile.canBuy(n.id);
      return `<button type="button" class="tn ${st}${n.id === this.sel ? ' sel' : ''}" data-node="${esc(n.id)}" style="left:${X(n.col)}%;top:${Y(n.row)}px" title="${esc(n.name)}">
        <i class="tn-gem">${ICON[n.icon] ?? ICON.star}</i>${st === 'owned' ? '' : `<span class="tn-cost">${n.cost}</span>`}<b class="tn-name">${esc(n.name)}</b></button>`;
    }).join('');

    const tabs = (['core', ...ELEMENTS] as Tab[]).map((t) => {
      const l = talents.list(t), own = l.filter((n) => profile.has(n.id)).length;
      const c = t === 'core' ? '#f3c56a' : hex(INFO[t].color);
      return `<button type="button" class="tt${t === tab ? ' on' : ''}" data-tab="${t}" style="--c:${c}">
        <i>${t === 'core' ? ICON.star : EMBLEM[t]}</i><span>${t === 'core' ? 'Core' : INFO[t].name}</span><small>${own}/${l.length}</small></button>`;
    }).join('');

    const n = this.sel ? talents.get(this.sel) : null;
    let side = '';
    if (n) {
      const st = profile.canBuy(n.id);
      const need = n.requires.filter((r) => !profile.has(r)).map((r) => talents.get(r)?.name ?? r);
      const btn = st === 'owned' ? '<div class="tal-owned">Unlocked</div>'
        : st === 'locked' ? `<div class="tal-need">Unlock ${need.map(esc).join(' and ')} first</div>`
        : `<button type="button" class="tal-buy" ${st === 'ok' ? '' : 'disabled'}><span>${st === 'ok' ? 'Unlock' : 'Not enough'}</span><b>${SHARD}${n.cost}</b></button>`;
      const desc = n.kind === 'combo' ? esc(n.desc.replace(/^Unlock the .+? combo: /, '')) : esc(n.desc);
      side = `<div class="tal-side ${st}"><i class="tal-big">${ICON[n.icon] ?? ICON.star}</i>
        <span class="tal-kind">${KIND[n.kind]}</span><h3>${esc(n.name)}</h3>
        ${n.kind === 'combo' ? `<p class="tal-input">${desc}</p><p>${esc(COMBOS[n.el!].find((c) => c.id === n.combo)?.desc ?? '')}</p>` : `<p>${desc}</p>`}
        <div class="tal-act">${btn}</div></div>`;
    }
    const starter = tab === 'core' ? 'Shared by every hero' : `Starts with ${esc(COMBOS[tab].find((c) => c.id === talents.starterCombo(tab))?.name ?? '')}`;

    this.root.innerHTML = `<div class="stone talents" style="--tc:${col}">
      <header class="st-head"><h2>Talents</h2><span class="tal-shards">${SHARD}<b>${profile.shards}</b><small>Shards</small></span></header>
      <nav class="tal-tabs">${tabs}</nav>
      <div class="tal-main">
        <div class="tal-tree"><p class="tal-sub">${starter}</p><div class="tal-grid" style="height:${h}px"><svg class="tal-lines" width="100%" height="${h}">${lines}</svg>${nodes}</div></div>
        ${side}
      </div>
      <div class="set-foot"><span class="tal-note">Permanent. New unlocks apply from your next run.</span><button class="st-back">Close</button></div>
    </div>`;
  }
}
