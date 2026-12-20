import { INFO, type El } from './elements';
import type { Upgrade } from './upgrades';
import type { PerkView } from './perks';

const hex = (c: number) => '#' + c.toString(16).padStart(6, '0');

/** Everything drawn on top of the game. Plain DOM, updated only when values change. */
export class Hud {
  private root = document.createElement('div');
  private hpFill: HTMLDivElement;
  private hpText: HTMLDivElement;
  private tech: HTMLDivElement;
  private techFill: HTMLDivElement;
  private ult: HTMLDivElement;
  private ultFill: HTMLDivElement;
  private dash: HTMLDivElement;
  private objective: HTMLDivElement;
  private boss: HTMLDivElement;
  private bossFill: HTMLDivElement;
  private banner: HTMLDivElement;
  private hurt: HTMLDivElement;
  private center: HTMLDivElement;
  private picks: HTMLDivElement | null = null;
  private perks: HTMLDivElement;
  private perkKey = '';
  private perkEls = new Map<string, { el: HTMLDivElement; fill: HTMLElement | null; on: boolean; fillV: number }>();
  private last: Record<string, string | number> = {};
  private bannerT = 0;
  onPickKey: ((i: number) => void) | null = null;

  constructor(parent: HTMLElement) {
    this.root.className = 'hud';
    this.root.innerHTML = `
      <div class="crosshair"></div>
      <div class="hurt"></div>
      <div class="objective"></div>
      <div class="boss"><div class="boss-name">STORMHEART</div><div class="bar"><div class="fill"></div></div></div>
      <div class="banner"></div>
      <div class="center-msg"></div>
      <div class="bottom">
        <div class="hp"><div class="perks"></div><div class="bar"><div class="fill"></div></div><div class="hp-text"></div></div>
        <div class="slots">
          <div class="slot tech"><div class="slot-fill"></div><b>RMB</b><span></span></div>
          <div class="slot ult"><div class="slot-fill"></div><b>Q</b><span>ULT</span></div>
          <div class="slot dash"><b>Shift</b><span></span><i class="pips"></i></div>
        </div>
      </div>`;
    parent.append(this.root);
    const q = (s: string) => this.root.querySelector(s) as HTMLDivElement;
    this.hpFill = q('.hp .fill'); this.hpText = q('.hp-text');
    this.tech = q('.tech'); this.techFill = q('.tech .slot-fill');
    this.ult = q('.ult'); this.ultFill = q('.ult .slot-fill');
    this.dash = q('.dash');
    this.objective = q('.objective');
    this.perks = q('.perks');
    this.boss = q('.boss'); this.bossFill = q('.boss .fill');
    this.banner = q('.banner'); this.hurt = q('.hurt'); this.center = q('.center-msg');
    addEventListener('keydown', (e) => {
      if (this.onPickKey && ['Digit1', 'Digit2', 'Digit3'].includes(e.code)) this.onPickKey(Number(e.code.slice(5)) - 1);
    });
  }

  private set(key: string, v: string | number, fn: () => void): void {
    if (this.last[key] === v) return;
    this.last[key] = v; fn();
  }

  setElement(el: El): void {
    const i = INFO[el];
    this.root.style.setProperty('--el', hex(i.color));
    (this.tech.querySelector('span') as HTMLElement).textContent = i.tech.name;
    (this.ult.querySelector('span') as HTMLElement).textContent = i.ult.name;
    (this.dash.querySelector('span') as HTMLElement).textContent = i.move.name;
  }

  get picking(): boolean { return this.picks !== null; }

  setVisible(v: boolean): void { this.root.style.display = v ? 'block' : 'none'; }

  setHp(hp: number, max: number): void {
    const v = Math.max(0, Math.round(hp));
    this.set('hp', v * 1000 + max, () => {
      this.hpFill.style.width = `${(100 * v) / max}%`;
      this.hpText.textContent = `${v} / ${max}`;
      this.hpFill.classList.toggle('low', v < max * 0.3);
    });
  }

  setTech(left: number, total: number): void {
    const k = Math.round((left / total) * 40) / 40;
    this.set('tech', k, () => { this.techFill.style.height = `${k * 100}%`; this.tech.classList.toggle('ready', k <= 0); });
  }

  setUlt(v: number): void {
    const k = Math.round(v * 50) / 50;
    this.set('ult', k, () => { this.ultFill.style.height = `${k * 100}%`; this.ult.classList.toggle('ready', k >= 1); });
  }

  setMove(charges: number, max: number): void {
    const full = Math.floor(charges);
    this.set('move', full * 10 + max, () => {
      this.dash.classList.toggle('ready', full >= 1);
      (this.dash.querySelector('.pips') as HTMLElement).textContent = '\u25CF'.repeat(full) + '\u25CB'.repeat(max - full);
    });
  }

  setObjective(text: string): void { this.set('obj', text, () => { this.objective.innerHTML = text; }); }

  setBoss(frac: number | null): void {
    const k = frac == null ? -1 : Math.round(frac * 200) / 200;
    this.set('boss', k, () => {
      this.boss.style.display = frac == null ? 'none' : 'block';
      if (frac != null) this.bossFill.style.width = `${frac * 100}%`;
    });
  }

  /** Big centred word for reactions and moments. */
  flash(text: string, color: string, small = ''): void {
    this.banner.innerHTML = `<div style="color:${color}">${text}</div>${small ? `<small>${small}</small>` : ''}`;
    this.banner.classList.remove('show'); void this.banner.offsetWidth; this.banner.classList.add('show');
    this.bannerT = 1.2;
  }

  hit(): void { this.hurt.classList.remove('show'); void this.hurt.offsetWidth; this.hurt.classList.add('show'); }

  setCenter(html: string): void { this.set('center', html, () => { this.center.innerHTML = html; this.center.style.display = html ? 'block' : 'none'; }); }

  showPicks(list: Upgrade[], onPick: (u: Upgrade) => void, title = 'Island won! Choose a power'): void {
    this.picks?.remove();
    const el = document.createElement('div');
    el.className = 'picks';
    el.innerHTML = `<h2>${title}</h2><div class="cards"></div><p class="muted">Press 1, 2 or 3</p>`;
    const cards = el.querySelector('.cards')!;
    list.forEach((u, i) => {
      const c = document.createElement('button');
      c.className = `card ${u.kind}`;
      c.innerHTML = `<span class="key">${i + 1}</span><span class="kind">${u.kind === 'evolution' ? 'EVOLUTION' : 'BOOST'}</span><strong>${u.name}</strong><span>${u.desc}</span>`;
      c.addEventListener('click', () => choose(i));
      cards.append(c);
    });
    const choose = (i: number) => {
      if (!list[i]) return;
      el.remove(); this.picks = null; this.onPickKey = null;
      onPick(list[i]);
    };
    this.onPickKey = choose;
    this.root.append(el);
    this.picks = el;
  }

  /** Rebuild the perk icon row (only when the list actually changed). */
  setPerks(list: PerkView[]): void {
    const key = list.map((p) => `${p.id}:${p.stacks}`).join(',');
    if (key === this.perkKey) return;
    const prev = this.perkEls;
    this.perkKey = key;
    this.perkEls = new Map();
    this.perks.textContent = '';
    for (const p of list) {
      const d = document.createElement('div');
      const had = prev.get(p.id);
      d.className = `perk perk-${p.id} ${p.kind}${p.cond ? ' cond' : ''}${had?.on ? ' on' : ''}`;
      d.innerHTML = `${p.glyph}${p.stacks > 1 ? `<i class="n">${p.stacks}</i>` : ''}${p.id === 'momentum' ? '<i class="fill"></i>' : ''}`;
      // a newly gained perk pops in once
      if (!had) { d.classList.add('new'); d.addEventListener('animationend', () => d.classList.remove('new'), { once: true }); }
      this.perks.append(d);
      this.perkEls.set(p.id, { el: d, fill: d.querySelector('.fill'), on: had?.on ?? false, fillV: -1 });
    }
  }

  /** Light a conditional perk on or off; `fill` (0..1) shows how much of its bonus applies. Touches the DOM only on change. */
  perkState(id: string, on: boolean, fill = -1): void {
    const p = this.perkEls.get(id);
    if (!p) return;
    if (p.on !== on) { p.on = on; p.el.classList.toggle('on', on); }
    if (p.fill && fill >= 0) {
      const v = Math.round(fill * 10) / 10;
      if (v !== p.fillV) { p.fillV = v; p.fill.style.height = `${v * 100}%`; }
    }
  }

  update(dt: number): void {
    if (this.bannerT > 0 && (this.bannerT -= dt) <= 0) this.banner.classList.remove('show');
  }
}
