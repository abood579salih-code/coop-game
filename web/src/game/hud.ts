import { INFO, type El } from './elements';
import type { Upgrade, UpgradeClass } from './upgrades';
import type { PerkView } from './perks';
import { FLOW_TIERS, HUD_VERBS } from './flow';
import { ABILITY, EMBLEM } from '../ui/icons';
import { cardHtml, rarityOf } from '../ui/cards';

/** Key labels for the Flow freshness chips (same order as HUD_VERBS). */
const VERB_KEYS: Record<(typeof HUD_VERBS)[number], string> = { basic: 'LMB', tech: 'RMB', move: 'SHIFT', slide: 'C', jump: 'SPACE', slam: 'C\u2193', ult: 'Q' };
const CARD_TAG: Record<UpgradeClass, string> = { boost: 'Stat boost', evolution: 'Changes ability', transformer: 'Changes ability', keystone: 'Keystone: tradeoff', power: 'New power: F key' };
const CARD_SUB: Record<UpgradeClass, string> = { boost: 'Boost', evolution: 'Evolution', transformer: 'Transformer', keystone: 'Keystone', power: 'New power' };
const RARITY: Record<UpgradeClass, string> = { boost: 'common', evolution: 'rare', transformer: 'rare', keystone: 'epic', power: 'epic' };

export interface PickOpts {
  /** Which class each card is (for its colour and tag). */
  classOf: (u: Upgrade) => UpgradeClass;
  /** One free reroll per pick screen: returns a new hand. */
  reroll?: () => Upgrade[];
  /** Icon for a card (new powers show theirs). */
  icon?: (u: Upgrade) => string;
  /** Extra line under a card (e.g. "Replaces Flare Ward"). */
  note?: (u: Upgrade) => string;
}

const hex = (c: number) => '#' + c.toString(16).padStart(6, '0');

/** Everything drawn on top of the game. Plain DOM, updated only when values change. */
export class Hud {
  private root = document.createElement('div');
  private hpFill: HTMLDivElement;
  private hpText: HTMLDivElement;
  private gem: HTMLElement;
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
  private onReroll: (() => void) | null = null;
  // Flow gauge
  private flowBox: HTMLDivElement;
  private flowFill: HTMLDivElement;
  private flowTier: HTMLElement;
  private flowRing: HTMLDivElement;
  private flowPop: HTMLDivElement;
  private chips: { el: HTMLElement; v: number }[] = [];
  private flowV = -1;
  private flowT = -1;
  // combo name flash
  private comboBox: HTMLDivElement;
  private comboT = 0;

  constructor(parent: HTMLElement) {
    this.root.className = 'hud';
    this.root.innerHTML = `
      <div class="flow-ring"></div>
      <div class="crosshair"><i></i><i></i><i></i><i></i></div>
      <div class="flow-pop"></div>
      <div class="combo-flash"></div>
      <div class="hurt"></div>
      <div class="objective"></div>
      <div class="boss"><div class="boss-name">STORMHEART</div><div class="bar"><div class="fill"></div></div></div>
      <div class="banner"></div>
      <div class="center-msg"></div>
      <div class="vitals">
        <div class="perks"></div>
        <div class="hp-row">
          <i class="hp-gem"></i>
          <div class="hp"><div class="hp-text"><b>100</b><small>/100</small></div><div class="bar"><div class="fill"></div><div class="segs"></div></div></div>
        </div>
      </div>
      <div class="slot ult"><svg class="ult-ring" viewBox="0 0 100 100"><circle class="trk" cx="50" cy="50" r="44"/><circle class="arc" cx="50" cy="50" r="44" pathLength="100"/></svg><div class="ab-ic"></div><b class="ult-pct">0%</b><kbd>Q</kbd></div>
      <div class="kitcol">
          <div class="flow t0">
            <div class="flow-head"><b class="flow-tier">CALM</b><span class="flow-label">FLOW</span></div>
            <div class="flow-bar"><div class="flow-fill"></div>${FLOW_TIERS.slice(1).map((t) => `<i class="tick" style="left:${t.at}%"></i>`).join('')}</div>
            <div class="flow-chips">${HUD_VERBS.map((v) => `<i>${VERB_KEYS[v]}</i>`).join('')}</div>
          </div>
          <div class="slots">
            <div class="slot tech"><div class="ab-ic"></div><div class="slot-fill"></div><b class="cd"></b><i class="pips"></i><kbd>RMB</kbd></div>
            <div class="slot dash"><div class="ab-ic"></div><div class="slot-fill"></div><b class="cd"></b><i class="pips"></i><kbd>SHIFT</kbd></div>
            <div class="slot power" style="display:none"><div class="ab-ic"></div><div class="slot-fill"></div><b class="cd"></b><kbd>F</kbd></div>
          </div>
      </div>`;
    parent.append(this.root);
    const q = (s: string) => this.root.querySelector(s) as HTMLDivElement;
    this.hpFill = q('.hp .fill'); this.hpText = q('.hp-text');
    this.gem = q('.hp-gem');
    this.tech = q('.tech'); this.techFill = q('.tech .slot-fill');
    this.ult = q('.ult'); this.ultFill = q('.ult .arc');
    this.dash = q('.dash');
    this.objective = q('.objective');
    this.perks = q('.perks');
    this.boss = q('.boss'); this.bossFill = q('.boss .fill');
    this.banner = q('.banner'); this.hurt = q('.hurt'); this.center = q('.center-msg');
    this.flowBox = q('.flow'); this.flowFill = q('.flow-fill'); this.flowTier = q('.flow-tier');
    this.flowRing = q('.flow-ring'); this.flowPop = q('.flow-pop');
    this.root.querySelectorAll<HTMLElement>('.flow-chips i').forEach((el) => this.chips.push({ el, v: -1 }));
    this.comboBox = q('.combo-flash');
    addEventListener('keydown', (e) => {
      if (this.onPickKey && ['Digit1', 'Digit2', 'Digit3'].includes(e.code)) this.onPickKey(Number(e.code.slice(5)) - 1);
      else if (this.onReroll && e.code === 'KeyR' && !e.repeat) this.onReroll();
    });
  }

  private set(key: string, v: string | number, fn: () => void): void {
    if (this.last[key] === v) return;
    this.last[key] = v; fn();
  }

  private elId: El = 0 as El;

  setElement(el: El): void {
    this.elId = el;
    const i = INFO[el];
    this.root.style.setProperty('--el', hex(i.color));
    this.gem.innerHTML = EMBLEM[el];
    (this.tech.querySelector('.ab-ic') as HTMLElement).innerHTML = ABILITY[el].tech;
    (this.ult.querySelector('.ab-ic') as HTMLElement).innerHTML = ABILITY[el].ult;
    (this.dash.querySelector('.ab-ic') as HTMLElement).innerHTML = ABILITY[el].move;
    this.tech.title = i.tech.name; this.ult.title = i.ult.name; this.dash.title = i.move.name;
  }

  get picking(): boolean { return this.picks !== null; }

  setVisible(v: boolean): void { this.root.style.display = v ? 'block' : 'none'; }

  setHp(hp: number, max: number): void {
    const v = Math.max(0, Math.round(hp));
    this.set('hp', v * 1000 + max, () => {
      this.hpFill.style.width = `${(100 * v) / max}%`;
      this.hpText.innerHTML = `<b>${v}</b><small>/${max}</small>`;
      this.root.classList.toggle('low-hp', v < max * 0.3);
      (this.root.querySelector('.segs') as HTMLElement).style.setProperty('--seg', `${(100 * 25) / max}%`);
    });
  }

  /** Technique cooldown: a dark curtain that drains away, with the seconds left. */
  setTech(left: number, total: number): void {
    const k = Math.round((left / total) * 40) / 40;
    this.set('tech', k, () => { this.techFill.style.height = `${k * 100}%`; this.tech.classList.toggle('ready', k <= 0); });
    const sec = left > 0 ? Math.ceil(left) : 0;
    this.set('techS', sec, () => { (this.tech.querySelector('.cd') as HTMLElement).textContent = sec ? String(sec) : ''; });
  }

  /** The new power on F: its icon, and the cooldown curtain. `glyph` '' hides the button. */
  setPower(glyph: string, name: string, left: number, total: number): void {
    const slot = this.root.querySelector('.slot.power') as HTMLElement;
    this.set('powerIc', glyph, () => {
      slot.style.display = glyph ? '' : 'none';
      (slot.querySelector('.ab-ic') as HTMLElement).innerHTML = glyph;
      slot.title = name;
    });
    if (!glyph) return;
    const k = Math.round((left / Math.max(0.01, total)) * 40) / 40;
    this.set('power', k, () => { (slot.querySelector('.slot-fill') as HTMLElement).style.height = `${k * 100}%`; slot.classList.toggle('ready', k <= 0); });
    const sec = left > 0 ? Math.ceil(left) : 0;
    this.set('powerS', sec, () => { (slot.querySelector('.cd') as HTMLElement).textContent = sec ? String(sec) : ''; });
  }

  /** Small pips over the technique button (Earth: rocks hovering beside you). `max` 0 hides them. */
  setTechPips(n: number, max: number): void {
    this.set('techPips', max > 0 ? n * 100 + max : -1, () => {
      (this.tech.querySelector('.pips') as HTMLElement).innerHTML = max > 0 ? '<u class="on"></u>'.repeat(n) + '<u></u>'.repeat(Math.max(0, max - n)) : '';
    });
  }

  /** Ultimate charge: a ring that fills, a percentage, and a pulse when ready. */
  setUlt(v: number): void {
    const k = Math.round(v * 100) / 100;
    this.set('ult', k, () => {
      this.ultFill.style.strokeDashoffset = String(100 - k * 100);
      (this.ult.querySelector('.ult-pct') as HTMLElement).textContent = k >= 1 ? '' : `${Math.floor(k * 100)}%`;
      this.ult.classList.toggle('ready', k >= 1);
    });
  }

  /** Element move: one pip per charge; while all are spent, the curtain shows the next one coming back. */
  setMove(charges: number, max: number): void {
    const full = Math.floor(charges);
    const next = full >= max ? 0 : Math.round((1 - (charges - full)) * 20) / 20;
    this.set('move', full * 1000 + max * 50 + next * 20, () => {
      this.dash.classList.toggle('ready', full >= 1);
      this.dash.querySelector('.slot-fill')!.setAttribute('style', `height:${full === 0 ? next * 100 : 0}%`);
      (this.dash.querySelector('.pips') as HTMLElement).innerHTML = '<u class="on"></u>'.repeat(full) + '<u></u>'.repeat(Math.max(0, max - full));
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

  showPicks(list: Upgrade[], onPick: (u: Upgrade) => void, title = 'Island won! Choose a power', opts?: PickOpts): void {
    this.picks?.remove();
    this.comboBox.classList.remove('show'); this.comboT = 0;
    const el = document.createElement('div');
    el.className = 'picks';
    el.innerHTML = `<h2>${title}</h2><div class="cards deal"></div><div class="pick-foot"><span class="muted">Press 1, 2 or 3</span></div>`;
    const cards = el.querySelector('.cards')!;
    const cls = opts?.classOf ?? ((u: Upgrade) => (u.kind === 'keystone' ? 'keystone' : u.kind === 'evolution' ? 'evolution' : 'boost'));
    let hand = list;
    const draw = () => {
      cards.textContent = '';
      hand.forEach((u, i) => {
        const k = cls(u);
        const c = document.createElement('button');
        const r = rarityOf(u, k);
        c.className = `card ${u.kind} ${k} ${r}`;
        // reveal order: commons first, the rarest card turns over last
        c.style.setProperty('--d', `${i * 0.1 + (r === 'common' ? 0 : r === 'rare' ? 0.25 : 0.55)}s`);
        const note = opts?.note?.(u) ?? '';
        c.innerHTML = cardHtml(u, k, this.elId, i) + (note ? `<span class="cost" style="color:#ffcf7a">${note}</span>` : '');
        c.addEventListener('click', () => choose(i));
        cards.append(c);
      });
    };
    draw();
    const choose = (i: number) => {
      if (!hand[i]) return;
      el.remove(); this.picks = null; this.onPickKey = null; this.onReroll = null;
      onPick(hand[i]);
    };
    if (opts?.reroll) {
      const reroll = opts.reroll;
      const btn = document.createElement('button');
      btn.className = 'ghost reroll';
      btn.innerHTML = '&#x21bb; Reroll <kbd>R</kbd> <small>1 free</small>';
      const use = () => {
        if (btn.disabled) return;
        hand = reroll(); draw();
        btn.disabled = true; btn.innerHTML = '&#x21bb; Rerolled'; this.onReroll = null;
        cards.classList.remove('deal'); void (cards as HTMLElement).offsetWidth; cards.classList.add('deal');
      };
      btn.addEventListener('click', use);
      el.querySelector('.pick-foot')!.append(btn);
      this.onReroll = use;
    }
    this.onPickKey = choose;
    this.root.append(el);
    this.picks = el;
  }

  /**
   * Flow gauge above the ability buttons: tier name, fill, tier ticks and one freshness chip per move.
   * `fresh` is read per chip (HUD_VERBS order). Writes to the DOM only when a rounded value changes.
   */
  setFlow(v: number, tier: number, fresh: (tag: string) => number): void {
    const q = Math.round(v);
    if (q !== this.flowV) { this.flowV = q; this.flowFill.style.transform = `scaleX(${q / 100})`; }
    if (tier !== this.flowT) {
      const up = tier > this.flowT && this.flowT >= 0;
      this.flowT = tier;
      const t = FLOW_TIERS[tier];
      this.flowBox.className = `flow t${tier}`;
      this.flowBox.style.setProperty('--fc', t.color);
      this.flowRing.style.setProperty('--fc', t.color);
      this.flowRing.className = `flow-ring t${tier}`;
      this.flowTier.textContent = t.name;
      if (up) {
        void this.flowBox.offsetWidth; this.flowBox.classList.add('up');
        this.flowPop.textContent = `${t.name} \u25B2`;
        this.flowPop.style.color = t.color;
        this.flowPop.classList.remove('show'); void this.flowPop.offsetWidth; this.flowPop.classList.add('show');
      }
    }
    for (let i = 0; i < this.chips.length; i++) {
      const c = this.chips[i], f = Math.round(fresh(HUD_VERBS[i]) * 10) / 10;
      if (f === c.v) continue;
      c.v = f;
      c.el.style.opacity = String(0.3 + 0.7 * f);
      c.el.classList.toggle('stale', f < 0.45);
    }
  }

  /** A combo landed: its name punches in mid-screen; NEW the first time you ever land it. */
  combo(name: string, isNew: boolean, color: string): void {
    this.comboBox.innerHTML = `<div class="cf-name" style="--cc:${color}">${name}</div><div class="cf-sub">${isNew ? '<b class="cf-new">NEW</b> Added to your move book' : 'COMBO'}</div>`;
    this.comboBox.classList.remove('show'); void this.comboBox.offsetWidth; this.comboBox.classList.add('show');
    this.comboT = isNew ? 1.8 : 1.1;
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
    if (this.comboT > 0 && (this.comboT -= dt) <= 0) this.comboBox.classList.remove('show');
  }
}
