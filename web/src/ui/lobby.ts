import type * as THREE from 'three/webgpu';
import { El, ELEMENTS, INFO } from '../game/elements';
import { DIFFICULTIES, ISLANDS, type Difficulty } from '../game/level';
import { profile } from '../game/profile';
import { talents } from '../game/talents';
import { confirmBox } from './confirm';
import type { Net } from '../net';
import { toast } from '../perf';
import { wireControls } from './controls';
import { label, onBindings } from '../input/bindings';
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
const SHARD = '<svg class="ic" viewBox="0 0 24 24"><path class="f" d="M12 2l4 8-4 12-4-12z"/></svg>';
const LOCK = '<svg viewBox="0 0 24 24"><rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>';

const KEY = (slot: 'basic' | 'tech' | 'move' | 'ult') => label(slot).toUpperCase();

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
  /** Continue the saved solo run (main.ts); the button shows only while one is saved and you're alone. */
  onContinue: (() => void) | null = null;
  onTalents: (() => void) | null = null;

  constructor(private ui: HTMLElement, private net: Net, private me: Me, scene: THREE.Scene, camera: THREE.PerspectiveCamera, _build?: string) {
    this.showcase = new Showcase(scene, camera);
    this.ready = this.showcase.prepare();
    const r = this.root;
    r.className = 'title-screen';
    r.innerHTML = `
      <div class="ts-shade"></div>
      <header class="ts-logo"><h1>BOM<span>BA</span></h1><p>Elemental co-op &middot; 1 to 4 players</p></header>
      <section class="ts-hero">
        <div class="ts-elname"></div>
        <div class="ts-blurb"></div>
        <div class="ts-kit"></div>
      </section>
      <nav class="ts-picker"></nav>
      <aside class="ts-party"></aside>
      <div class="ts-actions">
        <div class="ts-icons"></div>
        <button class="ts-cont" type="button" hidden></button>
        <div class="ts-diff"></div>
        <button class="ts-play"><span>Play</span><kbd>Enter</kbd></button>
      </div>
      <footer class="ts-foot">Made by H1Bomba</footer>
      <div class="ts-labels"></div>`;
    const q = <T extends HTMLElement>(s: string) => r.querySelector(s) as T;
    this.partyBox = q('.ts-party');
    // name: edited on your own party card
    this.nameInput = document.createElement('input');
    this.nameInput.maxLength = 16; this.nameInput.placeholder = 'Your name'; this.nameInput.value = me.name; this.nameInput.spellcheck = false;
    this.nameInput.addEventListener('keydown', (e) => { e.stopPropagation(); if (e.key === 'Enter') this.primary(); });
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
    // talents: the Shards you can spend, right beside the menu icons
    const tal = document.createElement('button');
    tal.className = 'icon-btn ts-tal'; tal.dataset.tip = 'Talents'; tal.setAttribute('aria-label', 'Talents');
    tal.addEventListener('click', (e) => { e.stopPropagation(); this.onTalents?.(); });
    icons.prepend(tal);
    profile.onChange(() => { if (this.root.isConnected) this.drawMeta(); });
    q<HTMLButtonElement>('.ts-play').addEventListener('click', (e) => { e.stopPropagation(); this.primary(); });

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
    onBindings(() => { if (this.root.isConnected) this.drawHero(); });
    this.drawParty();
    ui.append(r);
  }

  private onKey = (e: KeyboardEvent): void => {
    if (!this.root.isConnected || this.root.querySelector('.ts-modal') || document.activeElement?.tagName === 'INPUT') return;
    const n = Number(e.key);
    if (n >= 1 && n <= ELEMENTS.length) this.pick(ELEMENTS[n - 1]);
    else if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
      const i = ELEMENTS.indexOf(this.me.el as El), d = e.key === 'ArrowRight' ? 1 : -1;
      this.pick(ELEMENTS[(i + d + ELEMENTS.length) % ELEMENTS.length]);
    } else if (e.key === 'Enter') this.primary();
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
    kitBox.innerHTML = kit(el).map((a) => `<div class="kit-ab ${a.slot}" tabindex="0"><div class="kit-ic">${ABILITY[el][a.slot]}</div><kbd>${KEY(a.slot)}</kbd>
      <div class="kit-tip"><b>${esc(a.name)}</b><span>${esc(a.desc)}</span></div></div>`).join('');
    this.root.querySelectorAll<HTMLElement>('.pick-el').forEach((b, n) => b.classList.toggle('on', ELEMENTS[n] === el));
  }

  /** Talents button (Shards to spend) and the Continue button for a saved solo run. */
  private drawMeta(): void {
    const tal = this.root.querySelector('.ts-tal') as HTMLElement | null;
    if (tal) {
      const can = talents.list().some((n) => profile.canBuy(n.id) === 'ok');
      tal.innerHTML = `<i>${SHARD}</i><b>${profile.shards}</b>`;
      tal.classList.toggle('can', can);
    }
    // One rule: with a saved solo run, the big button continues it and "New run" (asks first) replaces it.
    // With friends in the room, Play joins them (saved runs are solo only).
    const c = this.root.querySelector('.ts-cont') as HTMLButtonElement;
    const play = this.root.querySelector('.ts-play span') as HTMLElement;
    const r = this.savedRun();
    c.hidden = !r;
    play.textContent = r ? 'Continue' : 'Play';
    this.root.querySelector('.ts-play')!.classList.toggle('cont', !!r);
    let sub = this.root.querySelector('.ts-play small') as HTMLElement | null;
    if (r) {
      if (!sub) { sub = document.createElement('small'); play.after(sub); }
      sub.textContent = `${INFO[r.el].name} \u00B7 ${ISLANDS[r.checkpoint]?.name ?? 'Island ' + (r.checkpoint + 1)}`;
      sub.style.setProperty('--c', hex(INFO[r.el].color));
    } else sub?.remove();
    if (!c.dataset.k) {
      c.dataset.k = '1';
      c.innerHTML = '<span><b>New run</b><small>Replaces your saved run</small></span>';
      c.onclick = (e) => {
        e.stopPropagation();
        void confirmBox(this.root, 'Start a new run?', 'Your saved run will be replaced. Shards and talents you earned stay.', 'New run').then((ok) => {
          if (!ok) return;
          profile.clearRun();
          this.onPlay?.();
        });
      };
    }
  }

  /** The saved solo run the big button continues (null with friends in the room). */
  private savedRun() { return this.net.peers.size ? null : profile.savedRun(); }
  /** Enter / the big button: continue the saved run if there is one, else play. */
  private primary(): void { if (this.savedRun()) this.onContinue?.(); else this.onPlay?.(); }

  /**
   * Difficulty: three carved tiles above Play. Only the host's choice counts, so friends see it but can't
   * change it. A tier opens once the one before it is cleared (saved as 'diff-cleared', the highest cleared).
   */
  private drawDiff(): void {
    const box = this.root.querySelector('.ts-diff') as HTMLElement;
    const host = this.net.isHost();
    const cleared = Number(localStorage.getItem('diff-cleared') ?? -1);
    const open = (d: Difficulty) => d.unlock < 0 || cleared >= d.unlock;
    let cur = Math.min(DIFFICULTIES.length - 1, Math.max(0, Number(localStorage.getItem('difficulty') ?? 0) || 0));
    if (!open(DIFFICULTIES[cur])) { cur = 0; localStorage.setItem('difficulty', '0'); }
    const key = `${host}|${cleared}|${cur}`;
    if (box.dataset.k === key) return;
    box.dataset.k = key;
    box.classList.toggle('guest', !host);
    box.innerHTML = DIFFICULTIES.map((d, i) => {
      const ok = open(d);
      const tip = ok ? `${esc(d.blurb)}${d.reward !== 1 ? `<em>Shards x${d.reward}</em>` : ''}` : `<em>Clear ${esc(DIFFICULTIES[d.unlock].name)} to unlock</em>`;
      return `<button type="button" class="df${i === cur ? ' on' : ''}${ok ? '' : ' locked'}" data-i="${i}" ${ok && host ? '' : 'disabled'}>
        <span class="df-pips">${'<i></i>'.repeat(i + 1)}</span><b>${esc(d.name)}</b>${ok ? '' : `<i class="df-lock">${LOCK}</i>`}<span class="df-tip"><b>${esc(d.name)}</b>${tip}</span></button>`;
    }).join('') + (host ? '' : '<small class="df-note">Host picks</small>');
    box.querySelectorAll<HTMLButtonElement>('.df').forEach((b) => b.addEventListener('click', () => {
      localStorage.setItem('difficulty', b.dataset.i!);
      this.drawDiff();
    }));
  }

  /** Party cards (top right) and the heroes standing on stage. */
  drawParty(): void {
    this.drawDiff();
    this.drawMeta();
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
    this.partyBox.innerHTML = `<h3>Party <span>${peers.length + 1}/${MAX}</span><em>Room <b>${esc(net.code.toUpperCase())}</b></em></h3>${rows.join('')}
      <form class="join"><input maxlength="16" placeholder="Friend's room code" spellcheck="false" autocomplete="off" /><button type="submit">Join</button></form>`;
    const form = this.partyBox.querySelector('.join') as HTMLFormElement;
    const code = form.querySelector('input') as HTMLInputElement;
    code.addEventListener('keydown', (e) => e.stopPropagation());
    form.addEventListener('submit', (e) => {
      e.preventDefault(); e.stopPropagation();
      const c = code.value.trim().toLowerCase();
      if (!/^[a-z0-9]{4,16}$/.test(c)) { toast('Room codes are 4 to 16 letters or numbers'); code.focus(); return; }
      if (c === net.code) { toast('You are already in that room'); return; }
      const url = new URL(location.href); url.searchParams.set('room', c); location.href = url.toString();
    });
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
    m.innerHTML = `<div class="stone controls"><header class="st-head"><h2>Controls</h2><i class="st-gems"><b></b><b></b><b></b><b></b><b></b></i></header><div class="ctl-edit"></div><div class="set-foot"><span></span><button class="st-back">Close</button></div></div>`;
    const close = () => { m.remove(); removeEventListener('keydown', esc2, true); };
    const esc2 = (e: KeyboardEvent) => { if (m.querySelector('.bind.listen')) return; if (e.key === 'Escape' || e.key === 'Enter') { e.stopPropagation(); close(); } };
    m.addEventListener('click', (e) => { if (e.target === m || (e.target as HTMLElement).closest('.st-back')) close(); });
    addEventListener('keydown', esc2, true);
    this.root.append(m);
    wireControls(m.querySelector('.ctl-edit') as HTMLElement, this.me.el as El);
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
