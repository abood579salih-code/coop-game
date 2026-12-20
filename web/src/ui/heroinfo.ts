import { BEATEN_BY, ELEMENTS, INFO, type El } from '../game/elements';
import { COMBOS } from '../game/kits/combos';
import { isLearned } from '../game/movebook';
import type { PerkView } from '../game/perks';
import { ABILITY, EMBLEM } from './icons';
import { type Action, bindings, keyLabel, label, matches } from '../input/bindings';

/**
 * Hero info: hold F1 (rebindable) and a stone sheet slides up from the bottom while you keep playing.
 * Three columns, like the hero screen in shooters and the run summary in roguelites:
 *   Kit (your four moves and their keys, plus who you beat), Combos (inputs as keycaps), This run
 *   (what changed how you play, then the plain boosts). It sits below the crosshair so you can still aim.
 */
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const hex = (n: number) => '#' + n.toString(16).padStart(6, '0');

/** Combo inputs are written with default keys ("Slide (C), then RMB"); show the player's own keys as caps. */
const DEFAULT_WORD: Record<string, Action> = { LMB: 'basic', RMB: 'tech', Shift: 'move', Space: 'jump', C: 'slide', Q: 'ult', F: 'power' };
function inputHtml(s: string): string {
  return esc(s).replace(/\s?\((LMB|RMB|Shift|Space|C|Q|F)\)/g, ' $1').replace(/\b(LMB|RMB|Shift|Space|C|Q|F)\b/g, (w) => `<kbd class="cap">${esc(keyLabel(bindings[DEFAULT_WORD[w]]))}</kbd>`);
}

export interface HeroInfoSource { el: El; perks: PerkView[]; res?: { v: number; label: string; state: number } | null }

/** One line on each hero's own resource (the bar above the ability buttons). */
const RES_TEXT: Record<string, string> = {
  HEAT: 'Attacks build heat, and hotter hits harder. At full you overheat and vent. Flame Jet and Firebreak spend it.',
  TIDE: 'The water you carry. Whips spend it, standing in water refills it, and high tide hits harder.',
  LIFT: 'Builds while you are in the air and makes every hit and push stronger. Drains on the ground.',
  STATIC: 'Every hit builds it. At half your arcs fork; when full, your next Blink bursts into chain lightning.',
  STONES: 'Rocks you have raised and can kick.',
};

export class HeroInfo {
  readonly root = document.createElement('div');
  private open = false;

  /** `source` returns null when there is no run to show (title screen, menus). */
  constructor(parent: HTMLElement, private source: () => HeroInfoSource | null) {
    this.root.className = 'hero-info';
    parent.append(this.root);
    addEventListener('keydown', (e) => {
      if (!matches('info', e.code)) return;
      if (e.target instanceof HTMLInputElement) return;
      e.preventDefault(); // F1 would open the browser's help page
      if (!e.repeat) this.show(true);
    });
    addEventListener('keyup', (e) => { if (matches('info', e.code)) { e.preventDefault(); this.show(false); } });
    addEventListener('blur', () => this.show(false));
    // a mouse button bound to it
    addEventListener('mousedown', (e) => { if (bindings.info === 'Mouse' + e.button && document.pointerLockElement) this.show(true); });
    addEventListener('mouseup', (e) => { if (bindings.info === 'Mouse' + e.button) this.show(false); });
    // some browsers still fire their help on F1 through this event
    addEventListener('help', (e) => e.preventDefault());
  }

  show(on: boolean): void {
    if (on === this.open) return;
    const src = on ? this.source() : null;
    if (on && !src) return;
    this.open = on;
    if (src) this.draw(src);
    this.root.classList.toggle('open', on);
    document.body.classList.toggle('info-open', on);
  }

  private draw({ el, perks, res }: HeroInfoSource): void {
    const i = INFO[el];
    this.root.style.setProperty('--el', hex(i.color));
    const ab = (slot: 'basic' | 'tech' | 'move' | 'ult', name: string, desc: string) =>
      `<div class="hi-ab"><i class="hi-ic">${ABILITY[el][slot]}</i><div><b>${esc(name)}</b><span>${esc(desc)}</span></div><kbd class="cap">${esc(label(slot))}</kbd></div>`;
    const beats = ELEMENTS.find((x) => BEATEN_BY[x] === el)!, beatenBy = BEATEN_BY[el];
    const kitCol = `<section><h4>Kit</h4>
      ${ab('basic', i.basic.name, 'Basic attack')}
      ${ab('tech', i.tech.name, i.tech.desc)}
      ${ab('move', i.move.name, i.move.desc)}
      ${ab('ult', i.ult.name, 'Ultimate. Charges as you fight')}
      ${res ? (() => { const name = res.label.split(' ')[0]; return `<div class="hi-res${res.state === 1 ? ' hot' : res.state === 2 ? ' lock' : ''}"><div class="hi-res-top"><b>${esc(name)}</b><i class="hi-res-bar"><i style="transform:scaleX(${Math.max(0, Math.min(1, res.v))})"></i></i></div><span>${esc(RES_TEXT[name] ?? '')}</span></div>`; })() : ''}
      <div class="hi-match"><span class="good"><i style="--c:${hex(INFO[beats].color)}">${EMBLEM[beats]}</i>Strong vs ${INFO[beats].name}</span><span class="bad"><i style="--c:${hex(INFO[beatenBy].color)}">${EMBLEM[beatenBy]}</i>Weak vs ${INFO[beatenBy].name}</span></div>
    </section>`;

    const combos = COMBOS[el];
    const comboCol = `<section><h4>Combos <small>${combos.filter((c) => isLearned(c.id)).length}/${combos.length} landed</small></h4>
      ${combos.length ? combos.map((c) => `<div class="hi-combo${isLearned(c.id) ? ' got' : ''}"><b>${esc(c.name)}</b><p class="in">${inputHtml(c.input)}</p></div>`).join('') : '<p class="hi-empty">None yet</p>'}
    </section>`;

    const changes = perks.filter((p) => p.kind !== 'boost' && p.kind !== 'drop');
    const boosts = perks.filter((p) => p.kind === 'boost' || p.kind === 'drop');
    const row = (p: PerkView) => `<div class="hi-perk ${p.kind}"><i class="perk ${p.kind}">${p.glyph}</i><div><b>${esc(p.name.replace(/ \(F\)$/, ''))}${p.stacks > 1 ? ` <em>x${p.stacks}</em>` : ''}</b><span>${esc(p.desc)}</span></div></div>`;
    const runCol = `<section><h4>This run</h4>
      ${!perks.length ? '<p class="hi-empty">Nothing yet. Clear a fight to pick your first upgrade</p>' : ''}
      ${changes.length ? `<h5>Changes how you play</h5>${changes.map(row).join('')}` : ''}
      ${boosts.length ? `<h5>Boosts</h5><div class="hi-boosts">${boosts.map((p) => `<div class="hi-boost" title="${esc(p.desc)}"><i class="perk ${p.kind}">${p.glyph}</i><b>${esc(p.name)}</b>${p.stacks > 1 ? `<em>x${p.stacks}</em>` : ''}</div>`).join('')}</div>` : ''}
    </section>`;

    this.root.innerHTML = `<div class="hi-sheet"><header><i class="hi-emblem">${EMBLEM[el]}</i><h3>${esc(i.name)}</h3><span class="hi-hint">Release <kbd class="cap">${esc(label('info'))}</kbd> to close</span></header><div class="hi-cols">${kitCol}${comboCol}${runCol}</div></div>`;
  }
}
