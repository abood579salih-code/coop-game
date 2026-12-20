import { DIFFICULTIES } from '../game/level';
import { INFO, type El } from '../game/elements';
import { profile } from '../game/profile';
import { talents } from '../game/talents';
import { EMBLEM, UI_ICON } from './icons';

/**
 * Victory screen. When a run is won the world keeps rendering behind a dark veil and this plays out in beats:
 *   0.0 s  a light sweep and VICTORY slams in, the boss and clear time under it
 *   0.5 s  one stone card per player rises, numbers count up, the best in each stat gets a crown
 *   1.3 s  rewards: Shards counted up, unlocks (a difficulty opened, talents you can now afford)
 *   1.7 s  buttons: Play again (host) and Lobby
 * Animations are transform/opacity only; the count-up is one short rAF loop.
 */
export interface VictoryStat { name: string; el: number; dmg: number; rx: number; downs: number; kills?: number; crits?: number; combos?: number; reactions?: number }
export interface VictoryView {
  boss: string; time: number; stats: VictoryStat[]; shards: number; note: string; host: boolean; diff: number;
  /** Difficulty tier that this win opened, or -1. */
  unlocked: number;
}

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const hex = (n: number) => '#' + n.toString(16).padStart(6, '0');
const SHARD = '<svg class="ic" viewBox="0 0 24 24"><path class="f" d="M12 2l4 8-4 12-4-12z"/></svg>';
const fmtTime = (t: number) => `${Math.floor(t / 60)}:${String(Math.round(t) % 60).padStart(2, '0')}`;

export class VictoryScreen {
  readonly root = document.createElement('div');
  private raf = 0;

  constructor(private parent: HTMLElement, private on: { again: () => void; lobby: () => void }) {
    this.root.className = 'victory';
    this.root.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest('button');
      if (!b) return;
      e.stopPropagation();
      if (b.classList.contains('vx-again')) this.on.again();
      else if (b.classList.contains('vx-lobby')) this.on.lobby();
    });
  }

  get shown(): boolean { return this.root.isConnected; }

  show(v: VictoryView): void {
    if (document.pointerLockElement) document.exitPointerLock();
    const stats = v.stats.length ? v.stats : [{ name: 'You', el: 0, dmg: 0, rx: 0, downs: 0 }];
    const cols: { k: keyof VictoryStat; label: string; best: 'max' | 'min' }[] = [
      { k: 'dmg', label: 'Damage', best: 'max' },
      ...(stats.some((s) => s.kills != null) ? [{ k: 'kills' as const, label: 'Kills', best: 'max' as const }] : []),
      ...(stats.some((s) => s.combos != null) ? [{ k: 'combos' as const, label: 'Combos', best: 'max' as const }, { k: 'reactions' as const, label: 'Reactions', best: 'max' as const }] : [{ k: 'rx' as const, label: 'Reactions', best: 'max' as const }]),
      ...(stats.some((s) => s.crits != null) ? [{ k: 'crits' as const, label: 'Crits', best: 'max' as const }] : []),
      { k: 'downs', label: 'Downs', best: 'min' },
    ];
    // crowns: the best player in each stat (only with friends, and only if someone actually did something)
    const crown = (k: keyof VictoryStat, best: 'max' | 'min', s: VictoryStat) => {
      if (stats.length < 2) return false;
      const vals = stats.map((x) => Number(x[k] ?? 0));
      const top = best === 'max' ? Math.max(...vals) : Math.min(...vals);
      return Number(s[k] ?? 0) === top && (best === 'min' || top > 0) && vals.filter((x) => x === top).length === 1;
    };
    // the MVP: highest damage
    const mvp = stats.length > 1 ? stats.reduce((a, b) => (b.dmg > a.dmg ? b : a)) : null;

    const cards = stats.map((s, i) => {
      const c = hex(INFO[s.el as El]?.color ?? 0xffffff);
      return `<div class="vx-card${s === mvp ? ' mvp' : ''}" style="--c:${c};--i:${i}">
        ${s === mvp ? `<span class="vx-mvp">${UI_ICON.crown}MVP</span>` : ''}
        <i class="vx-emb">${EMBLEM[s.el as El] ?? ''}</i><b class="vx-name">${esc(s.name)}</b><small>${esc(INFO[s.el as El]?.name ?? '')}</small>
        <div class="vx-rows">${cols.map((c2) => `<div class="vx-row${crown(c2.k, c2.best, s) ? ' top' : ''}"><span>${c2.label}</span><b data-n="${Number(s[c2.k] ?? 0)}">0</b></div>`).join('')}</div>
      </div>`;
    }).join('');

    const can = talents.list().filter((n) => profile.canBuy(n.id) === 'ok').length;
    const unlocks = [
      v.unlocked >= 0 ? `<li class="vx-un diff"><i>${UI_ICON.crown}</i><span><b>${esc(DIFFICULTIES[v.unlocked]?.name ?? '')} unlocked</b><small>Pick it in the lobby for more Shards</small></span></li>` : '',
      can ? `<li class="vx-un tal"><i>${SHARD}</i><span><b>${can} talent${can > 1 ? 's' : ''} ready</b><small>Spend your Shards in Talents</small></span></li>` : '',
    ].join('');

    this.root.innerHTML = `<div class="vx-veil"></div><div class="vx-sweep"></div>
      <div class="vx-in">
        <header class="vx-head"><p class="vx-pre">${esc(v.boss)} shattered</p><h1>Victory</h1>
          <p class="vx-sub"><span>${esc(DIFFICULTIES[v.diff]?.name ?? 'Normal')}</span><span>${fmtTime(v.time)}</span></p></header>
        <div class="vx-cards">${cards}</div>
        <div class="vx-rewards">
          <div class="vx-shards"><i>${SHARD}</i><b data-n="${v.shards}">0</b><span><small>Shards earned</small><em>${v.note}</em></span></div>
          ${unlocks ? `<ul>${unlocks}</ul>` : ''}
        </div>
        <div class="vx-btns">
          <button type="button" class="vx-lobby">Lobby</button>
          ${v.host ? '<button type="button" class="vx-again"><span>Play again</span><kbd>R</kbd></button>' : '<span class="vx-wait">Waiting for the host to play again</span>'}
        </div>
      </div>`;
    this.parent.append(this.root);
    this.countUp();
  }

  hide(): void { cancelAnimationFrame(this.raf); this.root.remove(); }

  /** Numbers roll up from 0 after their card lands (each [data-n] starts with its card's delay). */
  private countUp(): void {
    const els = [...this.root.querySelectorAll<HTMLElement>('[data-n]')].map((e) => {
      const card = e.closest('.vx-card') as HTMLElement | null;
      const i = card ? Number(card.style.getPropertyValue('--i')) : 0;
      return { e, n: Number(e.dataset.n), start: card ? 650 + i * 120 : 1350 };
    });
    const t0 = performance.now(), DUR = 900;
    const tick = () => {
      const t = performance.now() - t0;
      let busy = false;
      for (const x of els) {
        const k = Math.min(1, Math.max(0, (t - x.start) / DUR));
        if (k < 1) busy = true;
        const ease = 1 - (1 - k) ** 3;
        x.e.textContent = Math.round(x.n * ease).toLocaleString();
      }
      this.raf = busy ? requestAnimationFrame(tick) : 0;
    };
    this.raf = requestAnimationFrame(tick);
  }
}
