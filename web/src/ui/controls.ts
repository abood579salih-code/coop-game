import { El, INFO } from '../game/elements';
import { type Action, bindings, keyLabel, rebind, resetBindings, DEFAULT_BINDINGS } from '../input/bindings';

/**
 * The controls sheet: keys drawn as stone keycaps, grouped by what they do, with the hero's own move names
 * where they differ per element. Keys show the player's own bindings. With `edit`, each bindable key is a button:
 * click it, press a key or mouse button, and it is saved (wireControls does the listening).
 */
const cap = (k: string, wide = false) => `<kbd class="cap${wide ? ' wide' : ''}">${k}</kbd>`;
const mouseSvg = (side: 'l' | 'r' | 'm') => `<i class="mouse ${side}"><svg viewBox="0 0 20 28" aria-hidden="true"><rect x="1.5" y="1.5" width="17" height="25" rx="8.5"/><path d="M10 1.5v9M1.5 10.5h17"/><path class="hl" d="${side === 'l' ? 'M10 1.5A8.5 8.5 0 0 0 1.5 10v.5H10z' : side === 'r' ? 'M10 1.5A8.5 8.5 0 0 1 18.5 10v.5H10z' : ''}"/></svg></i>`;

/** How one action's key looks: a mouse for LMB/RMB/MMB, else a keycap. */
function keyFace(a: Action, small = false): string {
  const c = bindings[a];
  if (c === 'Mouse0') return mouseSvg('l');
  if (c === 'Mouse2') return mouseSvg('r');
  if (c === 'Mouse1') return mouseSvg('m');
  const t = keyLabel(c);
  return cap(t, !small && t.length > 2);
}

export function controlsHtml(el?: El, edit = false): string {
  const i = el != null ? INFO[el] : null;
  const k = (a: Action, small = false) => edit
    ? `<button type="button" class="bind${bindings[a] !== DEFAULT_BINDINGS[a] ? ' changed' : ''}" data-act="${a}" title="Change key">${keyFace(a, small)}</button>`
    : keyFace(a, small);
  const item = (keys: string, what: string, note = '') => `<div class="ctl"><div class="ctl-keys">${keys}</div><div class="ctl-what"><b>${what}</b>${note && note !== what ? `<small>${note}</small>` : ''}</div></div>`;
  const group = (title: string, items: string[]) => `<section class="ctl-group"><h4>${title}</h4>${items.join('')}</section>`;
  return `${edit ? '<div class="ctl-foot"><span class="ctl-msg">Click a key to change it</span><button type="button" class="ctl-reset">Reset keys</button></div>' : ''}<div class="controls-sheet${edit ? ' editing' : ''}">
    ${group('Move', [
      item(`<span class="wasd">${k('forward', true)}<span>${k('left', true)}${k('back', true)}${k('right', true)}</span></span>`, 'Move'),
      item(mouseSvg('m'), 'Look'),
      item(k('jump'), 'Jump', 'Again in the air to double jump'),
      item(k('move'), i ? i.move.name : 'Element move', i ? '' : 'Each element moves its own way'),
      item(k('slide'), 'Slide', 'In the air: slam down'),
    ])}
    ${group('Fight', [
      item(k('basic'), i ? i.basic.name : 'Basic attack', 'Basic attack'),
      item(k('tech'), i ? i.tech.name : 'Technique', 'Technique'),
      item(k('ult'), i ? i.ult.name : 'Ultimate', 'Ultimate, when charged'),
      item(k('power'), 'Power', 'Once you have unlocked one'),
    ])}
    ${group('Team and menus', [
      item(k('revive'), 'Revive', 'Hold near a downed friend'),
      item(k('info'), 'Hero info', 'Hold to see your kit and upgrades'),
      item(k('view'), 'Camera', 'Third or first person'),
      item(`${cap('1')}${cap('2')}${cap('3')}`, 'Pick an upgrade'),
      item(cap('Esc', true), 'Menu'),
      item(cap('F3', true), 'Performance'),
    ])}
  </div>`;
}

const NAME: Record<Action, string> = {
  forward: 'Forward', back: 'Back', left: 'Left', right: 'Right', jump: 'Jump', move: 'Element move', slide: 'Slide',
  basic: 'Basic attack', tech: 'Technique', ult: 'Ultimate', power: 'Power', revive: 'Revive', view: 'Camera', info: 'Hero info',
};

/**
 * Make an editable controls sheet live inside `box`. Click a key: it glows and waits; the next key or mouse
 * button becomes the binding (Esc cancels). A key that another action used swaps over, and the line says so.
 */
export function wireControls(box: HTMLElement, el?: El): void {
  let waiting: Action | null = null;
  let msg = '';
  const draw = () => {
    box.innerHTML = controlsHtml(el, true);
    if (waiting) box.querySelector(`.bind[data-act="${waiting}"]`)?.classList.add('listen');
    const m = box.querySelector('.ctl-msg') as HTMLElement;
    m.textContent = waiting ? `Press a key or mouse button for ${NAME[waiting]}  \u00B7  Esc to cancel` : msg || 'Click a key to change it';
    m.classList.toggle('on', !!waiting || !!msg);
  };
  const stop = () => {
    waiting = null;
    removeEventListener('keydown', onKey, true);
    removeEventListener('mousedown', onMouse, true);
  };
  const set = (code: string) => {
    const a = waiting!;
    const r = rebind(a, code);
    stop();
    msg = !r ? `${keyLabel(code)} is reserved` : r.swapped ? `${NAME[a]} is now ${keyLabel(bindings[a])}. Swapped with ${NAME[r.swapped]} (${keyLabel(bindings[r.swapped])})` : `${NAME[a]} is now ${keyLabel(bindings[a])}`;
    draw();
  };
  function onKey(e: KeyboardEvent) {
    e.preventDefault(); e.stopPropagation();
    if (e.code === 'Escape') { stop(); msg = ''; draw(); return; }
    set(e.code);
  }
  function onMouse(e: MouseEvent) {
    // clicking another key button picks that one instead
    const b = (e.target as HTMLElement).closest?.('.bind') as HTMLElement | null;
    if (b && b.dataset.act !== waiting) return;
    e.preventDefault(); e.stopPropagation();
    set('Mouse' + e.button);
  }
  box.addEventListener('click', (e) => {
    const t = e.target as HTMLElement;
    if (t.closest('.ctl-reset')) { stop(); resetBindings(); msg = 'Keys reset to default'; draw(); return; }
    const b = t.closest('.bind') as HTMLElement | null;
    if (!b || waiting === b.dataset.act) return;
    e.stopPropagation();
    stop();
    waiting = b.dataset.act as Action;
    msg = '';
    draw();
    // listen from the next tick so this click doesn't bind itself
    setTimeout(() => {
      if (!waiting) return;
      addEventListener('keydown', onKey, true);
      addEventListener('mousedown', onMouse, true);
    });
  });
  box.addEventListener('contextmenu', (e) => e.preventDefault());
  // closing the panel mid-listen must not leave listeners behind
  new MutationObserver((_, o) => { if (!box.isConnected) { stop(); o.disconnect(); } }).observe(document.body, { childList: true, subtree: true });
  draw();
}
