/**
 * Rebindable controls. Each action has one key or mouse button (KeyboardEvent.code, or 'Mouse0'..'Mouse4').
 * This module tracks what is held, so gameplay asks held('jump') instead of a raw key. Saved per computer.
 * Fixed keys, not rebindable: Esc (menu), F3 (performance), 1/2/3 (upgrade picks), and browser keys F5/F11/F12.
 */
export type Action = 'forward' | 'back' | 'left' | 'right' | 'jump' | 'move' | 'slide' | 'basic' | 'tech' | 'ult' | 'power' | 'revive' | 'view' | 'info';

export const DEFAULT_BINDINGS: Record<Action, string> = {
  forward: 'KeyW', back: 'KeyS', left: 'KeyA', right: 'KeyD', jump: 'Space', move: 'ShiftLeft', slide: 'KeyC',
  basic: 'Mouse0', tech: 'Mouse2', ult: 'KeyQ', power: 'KeyF', revive: 'KeyE', view: 'KeyV', info: 'F1',
};
const FIXED = new Set(['Escape', 'F3', 'F5', 'F11', 'F12', 'Digit1', 'Digit2', 'Digit3']);

const saved = (() => { try { return JSON.parse(localStorage.getItem('bindings') ?? '{}') as Partial<Record<Action, string>>; } catch { return {}; } })();
export const bindings: Record<Action, string> = { ...DEFAULT_BINDINGS, ...saved };

/** Left and right Shift / Ctrl / Alt count as the same key. */
const norm = (code: string) => code.replace(/Right$/, 'Left').replace(/^(Shift|Control|Alt|Meta)Left$/, '$1Left');

const down = new Set<string>();
const typing = (e: Event) => e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement;
addEventListener('keydown', (e) => { if (!typing(e)) down.add(norm(e.code)); });
addEventListener('keyup', (e) => { down.delete(norm(e.code)); });
// clicks only count when they land on the game (not on menus or buttons)
addEventListener('mousedown', (e) => { if (document.pointerLockElement || e.target instanceof HTMLCanvasElement) down.add('Mouse' + e.button); });
addEventListener('mouseup', (e) => { down.delete('Mouse' + e.button); });
addEventListener('blur', () => down.clear());
// the right mouse button is a game button, not a menu
addEventListener('contextmenu', (e) => { if (document.pointerLockElement) e.preventDefault(); });

/** Is this action's key or button held right now? */
export function held(a: Action): boolean { return down.has(norm(bindings[a])); }
/** Is this key event this action's key? (For one-shot presses handled in keydown listeners.) */
export function matches(a: Action, code: string): boolean { return norm(code) === norm(bindings[a]); }
export function bound(a: Action): string { return bindings[a]; }

const listeners: (() => void)[] = [];
export function onBindings(fn: () => void): void { listeners.push(fn); }
const save = () => { localStorage.setItem('bindings', JSON.stringify(bindings)); for (const fn of listeners) fn(); };

/**
 * Bind an action to a code. If another action already uses that code, the two swap keys (so nothing is ever
 * left unbound). Returns the action that was swapped, if any; null if the key is reserved.
 */
export function rebind(a: Action, code: string): { swapped?: Action } | null {
  if (FIXED.has(code)) return null;
  const c = norm(code);
  const other = (Object.keys(bindings) as Action[]).find((k) => k !== a && norm(bindings[k]) === c);
  if (other) bindings[other] = bindings[a];
  bindings[a] = c;
  save();
  return { swapped: other };
}

export function resetBindings(): void { Object.assign(bindings, DEFAULT_BINDINGS); save(); }
/** Replace every binding (cloud save / backup). Unknown actions and reserved keys are ignored. */
export function setBindings(b: Partial<Record<string, string>>): void {
  for (const a of Object.keys(DEFAULT_BINDINGS) as Action[]) { const c = b[a]; if (typeof c === 'string' && c && !FIXED.has(c)) bindings[a] = c; }
  save();
}

const NAMES: Record<string, string> = {
  Space: 'Space', ShiftLeft: 'Shift', ControlLeft: 'Ctrl', AltLeft: 'Alt', MetaLeft: 'Win', Tab: 'Tab', CapsLock: 'Caps', Enter: 'Enter', Backspace: 'Bksp',
  Mouse0: 'LMB', Mouse1: 'MMB', Mouse2: 'RMB', Mouse3: 'M4', Mouse4: 'M5', ArrowUp: '\u2191', ArrowDown: '\u2193', ArrowLeft: '\u2190', ArrowRight: '\u2192',
  Backquote: '`', Minus: '-', Equal: '=', BracketLeft: '[', BracketRight: ']', Semicolon: ';', Quote: "'", Comma: ',', Period: '.', Slash: '/', Backslash: '\\',
};
/** Short label for a code: 'KeyW' -> 'W', 'Digit4' -> '4', 'Mouse2' -> 'RMB'. */
export function keyLabel(code: string): string {
  if (NAMES[code]) return NAMES[code];
  if (/^Key[A-Z]$/.test(code)) return code.slice(3);
  if (/^Digit\d$/.test(code)) return code.slice(5);
  if (/^Numpad/.test(code)) return 'Num' + code.slice(6);
  return code;
}
export const label = (a: Action) => keyLabel(bindings[a]);
