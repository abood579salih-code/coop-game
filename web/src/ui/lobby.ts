import type * as THREE from 'three/webgpu';
import { El, ELEMENTS, INFO } from '../game/elements';
import type { Net } from '../net';
import { toast } from '../perf';
import { CONTROLS } from '../settings';
import { ABILITY, EMBLEM, UI_ICON } from './icons';
import { Showcase } from './showcase';

/**
 * Title screen and lobby, laid out like a hero-select screen: your hero (and your friends') standing on
 * the right, the game's name and your element's kit on the left, the element picker along the bottom,
 * the party top right and Play bottom right. Words are kept short: details live in hover cards.
 */

export interface Me { name: string; el: number; color: number }

const hex = (c: number) => '#' + c.toString(16).padStart(6, '0');
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const MAX = 4;

const KEY: Record<'basic' | 'tech' | 'move' | 'ult', string> = { basic: 'LMB', tech: 'RMB', move: 'SHIFT', ult: 'Q' };

function kit(el: El) {
  const i = INFO[el];
  return [
    { slot: 'basic' as const, name: i.basic.name, desc: 'Basic attack.' },
    { slot: 'tech' as const, name: i.tech.name, desc: i.tech.desc },
    { slot: 'move' as const, name: i.move.name, desc: i.move.desc + '.' },
    { slot: 'ult' as const, name: i.ult.name, desc: 'Ultimate. Charges as you fight.' },
  ];
}

/** Copies the invite link and says so. */
export async function copyInvite(): Promise<void> {
  try { await navigator.clipboard.writeText(location.href); toast('Invite link copied. Send it to up to 3 friends'); } catch { prompt('Copy this link:', location.href); }
}

export class TitleScreen {
  readonly root = document.createElement('div');
  private showcase: Showcase;
  private labels: HTMLDivElement[] = [];
  private partyBox: HTMLDivElement;
  private nameInput: HTMLInputElement;
  /** Resolves once every element's hero is built and queued for its first draw. */
  readonly ready: Promise<void>;
  onPlay: (() => void) | null = null;
  onSettings: (() => void) | null = null;

  constructor(private ui: HTMLElement, private net: Net, private me: Me, scene: THREE.Scene, camera: THREE.PerspectiveCamera, build: string) {
    this.showcase = new Showcase(scene, camera);
    this.ready = this.showcase.prepare();
    const r = this.root;
    r.className = 'title-screen';
    r.innerHTML = `
      <div class="ts-shade"></div>
      <header class="ts-logo"><h1>SHARD<span>BORN</span></h1><p>Elemental co-op &middot; 1 to 4 players</p></header>
      <section class="ts-hero">
        <div class="ts-elname"></div>
        <div class="ts-blurb"></div>
        <div class="ts-kit"></div>
      </section>
      <nav class="ts-picker"></nav>
      <aside class="ts-party"></aside>
      <div class="ts-actions">
        <div class="ts-icons"></div>
        <button class="ts-play"><span>Play</span><kbd>Enter</kbd></button>
      </div>
      <footer class="ts-foot">Made by H1Bomba &middot; animations by Quaternius (CC0) &middot; ${esc(build)}</footer>
      <div class="ts-labels"></div>`;
    const q = <T extends HTMLElement>(s: string) => r.querySelector(s) as T;
    this.partyBox = q('.ts-party');
    // name: edited on your own party card
    this.nameInput = document.createElement('input');
    this.nameInput.maxLength = 16; this.nameInput.placeholder = 'Your name'; this.nameInput.value = me.name; this.nameInput.spellcheck = false;
    this.nameInput.addEventListener('keydown', (e) => { e.stopPropagation(); if (e.key === 'Enter') this.onPlay?.(); });
    this.nameInput.addEventListener('input', () => { this.me.name = this.nameInput.value.trim(); this.drawLabels(); });

    // icon buttons: settings, controls, invite
    const icons = q<HTMLDivElement>('.ts-icons');
    const iconBtn = (svg: string, tip: string, fn: () => void) => {
      const b = document.createElement('button');
      b.className = 'icon-btn'; b.innerHTML = svg; b.dataset.tip = tip; b.setAttribute('aria-label', tip);
      b.addEventListener('click', (e) => { e.stopPropagation(); fn(); });
      icons.append(b);
    };
    iconBtn(UI_ICON.link, 'Invite friends', () => void copyInvite());
    iconBtn(UI_ICON.keys, 'Controls', () => this.showControls());
    iconBtn(UI_ICON.gear, 'Settings', () => this.onSettings?.());
    q<HTMLButtonElement>('.ts-play').addEventListener('click', (e) => { e.stopPropagation(); this.onPlay?.(); });

    // element picker
    const picker = q<HTMLElement>('.ts-picker');
    ELEMENTS.forEach((el, n) => {
      const b = document.createElement('button');
      b.className = 'pick-el';
      b.style.setProperty('--c', hex(INFO[el].color));
      b.innerHTML = `<i class="pe-gem">${EMBLEM[el]}</i><span>${INFO[el].name}</span><kbd>${n + 1}</kbd>`;
      b.addEventListener('click', (e) => { e.stopPropagation(); this.pick(el); });
      picker.append(b);
    });
    addEventListener('keydown', this.onKey);
    this.drawHero();
    this.drawParty();
    ui.append(r);
  }

  private onKey = (e: KeyboardEvent): void => {
    if (!this.root.isConnected || this.root.querySelector('.ts-modal') || document.activeElement === this.nameInput) return;
    const n = Number(e.key);
    if (n >= 1 && n <= ELEMENTS.length) this.pick(ELEMENTS[n - 1]);
    else if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
      const i = ELEMENTS.indexOf(this.me.el as El), d = e.key === 'ArrowRight' ? 1 : -1;
      this.pick(ELEMENTS[(i + d + ELEMENTS.length) % ELEMENTS.length]);
    } else if (e.key === 'Enter') this.onPlay?.();
  };

  get name(): string { return this.nameInput.value.trim().slice(0, 16); }

  private pick(el: El): void {
    if (this.me.el === el) return;
    this.me.el = el; this.me.color = INFO[el].color;
    this.net.updateMe({ el, color: this.me.color });
    this.drawHero();
    this.drawParty();
  }

  /** Left column and picker for the chosen element. */
  private drawHero(): void {
    const el = this.me.el as El, i = INFO[el];
    this.root.style.setProperty('--el', hex(i.color));
    const name = this.root.querySelector('.ts-elname') as HTMLElement;
    name.innerHTML = `<i>${EMBLEM[el]}</i><span>${i.name}</span>`;
    name.classList.remove('in'); void name.offsetWidth; name.classList.add('in');
    (this.root.querySelector('.ts-blurb') as HTMLElement).textContent = i.blurb.split('. ')[0].replace(/\.$/, '') + '.';
    const kitBox = this.root.querySelector('.ts-kit') as HTMLElement;
    kitBox.innerHTML = kit(el).map((a) => `<div class="kit-ab ${a.slot}" tabindex="0"><div class="kit-ic">${ABILITY[el][a.slot]}</div><kbd>${KEY[a.slot]}</kbd>
      <div class="kit-tip"><b>${esc(a.name)}</b><span>${esc(a.desc)}</span></div></div>`).join('');
    this.root.querySelectorAll<HTMLElement>('.pick-el').forEach((b, n) => b.classList.toggle('on', ELEMENTS[n] === el));
  }

  /** Party cards (top right) and the heroes standing on stage. */
  drawParty(): void {
    const net = this.net;
    const peers = [...net.peers.values()].slice(0, MAX - 1);
    const els: (El | null)[] = [this.me.el as El, ...peers.map((p) => (p.hello?.el ?? null) as El | null)];
    this.showcase.setParty(els);
    const card = (el: number | null, body: string, cls = '') => `<div class="pc ${cls}" ${el != null ? `style="--c:${hex(INFO[el as El].color)}"` : ''}>
      <i class="pc-gem">${el != null ? EMBLEM[el as El] : UI_ICON.plus}</i>${body}</div>`;
    const rows: string[] = [];
    rows.push(card(this.me.el, `<div class="pc-body"><div class="pc-name"></div><small>${net.isHost() ? 'Host' : 'You'}</small></div>`, 'me'));
    for (const p of peers) rows.push(card(p.hello?.el ?? null, `<div class="pc-body"><b>${esc(p.hello?.name || 'Joining...')}</b><small>${p.pingMs == null ? 'Connecting' : Math.round(p.pingMs) + ' ms'}</small></div>`));
    for (let k = peers.length + 1; k < MAX; k++) rows.push(card(null, '<div class="pc-body"><b>Invite a friend</b></div>', 'empty'));
    this.partyBox.innerHTML = `<h3>Party <span>${peers.length + 1}/${MAX}</span><em>Room ${esc(net.code)}</em></h3>${rows.join('')}`;
    (this.partyBox.querySelector('.pc-name') as HTMLElement).append(this.nameInput);
    this.partyBox.querySelectorAll<HTMLElement>('.pc.empty').forEach((e) => e.addEventListener('click', (ev) => { ev.stopPropagation(); void copyInvite(); }));
    this.drawLabels();
  }

  /** Name plates over the heroes on stage. */
  private drawLabels(): void {
    const box = this.root.querySelector('.ts-labels') as HTMLElement;
    const peers = [...this.net.peers.values()].slice(0, MAX - 1);
    const names = [this.me.name || 'You', ...peers.map((p) => p.hello?.name || '...')];
    while (this.labels.length < names.length) { const d = document.createElement('div'); d.className = 'ts-label'; box.append(d); this.labels.push(d); }
    while (this.labels.length > names.length) this.labels.pop()!.remove();
    names.forEach((n, i) => { if (this.labels[i].textContent !== n) this.labels[i].textContent = n; });
  }

  private showControls(): void {
    const m = document.createElement('div');
    m.className = 'ts-modal';
    m.innerHTML = `<div class="glass controls"><h2>Controls</h2><div class="keys">${CONTROLS.map(([k, d]) => `<kbd>${k}</kbd><span>${d}</span>`).join('')}</div><button class="ghost">Close</button></div>`;
    const close = () => { m.remove(); removeEventListener('keydown', esc2, true); };
    const esc2 = (e: KeyboardEvent) => { if (e.key === 'Escape' || e.key === 'Enter') { e.stopPropagation(); close(); } };
    m.addEventListener('click', (e) => { if (e.target === m || (e.target as HTMLElement).tagName === 'BUTTON') close(); });
    addEventListener('keydown', esc2, true);
    this.root.append(m);
  }

  /** Hide the menu (settings open over the stage) or show it again. */
  setMenuVisible(v: boolean): void { this.root.classList.toggle('hidden-menu', !v); }

  update(dt: number): void {
    this.showcase.update(dt);
    for (let i = 0; i < this.labels.length; i++) {
      const p = this.showcase.labelAt(i), l = this.labels[i];
      if (!p) { l.style.display = 'none'; continue; }
      l.style.display = '';
      l.style.transform = `translate(${p.x.toFixed(1)}px, ${p.y.toFixed(1)}px) translate(-50%, -100%)`;
    }
  }

  close(): void {
    removeEventListener('keydown', this.onKey);
    this.showcase.dispose();
    this.root.remove();
  }

  /** The stage's party changed (a friend joined, left or changed element). */
  refresh(): void { if (this.root.isConnected) this.drawParty(); }
  get mounted(): HTMLElement { return this.ui; }
}

/** In-game party list (top left): only your friends, only when you have some. */
export function drawPartyHud(box: HTMLElement, net: Net): void {
  const peers = [...net.peers.values()];
  box.style.display = peers.length ? '' : 'none';
  box.innerHTML = peers.map((p) => {
    const el = (p.hello?.el ?? 0) as El;
    return `<div class="ph" style="--c:${hex(INFO[el].color)}"><i>${EMBLEM[el]}</i><b>${esc(p.hello?.name || 'Joining...')}</b><small>${p.pingMs == null ? '' : Math.round(p.pingMs) + ' ms'}</small></div>`;
  }).join('');
}
