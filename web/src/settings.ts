/**
 * Player settings: saved in this browser, applied live.
 * Opened from the start screen (gear) or the pause menu (Esc in game).
 */
export type Quality = 'auto' | 'high' | 'low';
/** Scene detail: grass density, shadow resolution and glow. Separate from Quality (render resolution). */
export type Detail = 'high' | 'medium' | 'low';
export type View = 'third' | 'first';

export interface Settings {
  sens: number; // mouse sensitivity multiplier
  invertY: boolean;
  fov: number; // base field of view
  speedFov: boolean; // widen view when moving fast
  shake: number; // camera shake 0..1
  quality: Quality;
  detail: Detail;
  bloom: boolean;
  shadows: boolean;
  numbers: boolean; // floating damage numbers
  view: View; // third person (over the shoulder) or first person
  camDist: number; // third-person camera distance (m)
}

const DEFAULTS: Settings = { sens: 1, invertY: false, fov: 76, speedFov: true, shake: 1, quality: 'auto', detail: 'high', bloom: true, shadows: true, numbers: true, view: 'third', camDist: 3.6 };

export const settings: Settings = { ...DEFAULTS, ...(JSON.parse(localStorage.getItem('settings') ?? '{}') as Partial<Settings>) };

const listeners: (() => void)[] = [];
export function onSettings(fn: () => void): void { listeners.push(fn); fn(); }
export function changed(): void {
  localStorage.setItem('settings', JSON.stringify(settings));
  for (const fn of listeners) fn();
}

export const CONTROLS: [string, string][] = [
  ['WASD', 'Move'],
  ['Mouse', 'Look'],
  ['Space', 'Jump, again in the air for a double jump (Air: hold to glide)'],
  ['Shift', 'Element move: Fire flame jet (hold), Water surf (hold, Space hops), Earth pillar launch, Lightning blink, Air gust leap'],
  ['C', 'Slide on the ground, slam from the air (jump right after a slam to bounce high)'],
  ['Left click', 'Basic attack (Earth: hold for a deeper fissure, Water: 3-hit combo, Air: hold for a gale; blow foes into walls for impact damage)'],
  ['Right click', 'Technique (Earth: stomp a boulder up and kick it; hold to keep it up)'],
  ['Q', 'Ultimate'],
  ['E (hold)', 'Revive a downed friend'],
  ['1 / 2 / 3', 'Pick an upgrade'],
  ['V', 'Switch third / first person'],
  ['Esc', 'Pause menu and settings'],
  ['F3', 'Performance overlay and report'],
];

/** Builds the settings panel. Returns the element; the caller places it. */
export function settingsPanel(onBack: () => void): HTMLDivElement {
  const box = document.createElement('div');
  box.className = 'card panel settings';
  box.innerHTML = '<h2>Settings</h2>';

  const row = (label: string, input: HTMLElement, hint = ''): void => {
    const r = document.createElement('label');
    r.className = 'set-row';
    r.innerHTML = `<span>${label}${hint ? `<small>${hint}</small>` : ''}</span>`;
    r.append(input);
    box.append(r);
  };
  const slider = (key: 'sens' | 'fov' | 'shake' | 'camDist', min: number, max: number, step: number, fmt: (v: number) => string): HTMLElement => {
    const wrap = document.createElement('div');
    wrap.className = 'set-slider';
    const s = document.createElement('input');
    s.type = 'range'; s.min = String(min); s.max = String(max); s.step = String(step); s.value = String(settings[key]);
    const out = document.createElement('output');
    out.textContent = fmt(settings[key]);
    s.addEventListener('input', () => { settings[key] = Number(s.value); out.textContent = fmt(settings[key]); changed(); });
    wrap.append(s, out);
    return wrap;
  };
  const toggle = (key: 'invertY' | 'speedFov' | 'bloom' | 'shadows' | 'numbers'): HTMLElement => {
    const c = document.createElement('input');
    c.type = 'checkbox'; c.checked = settings[key];
    c.addEventListener('change', () => { settings[key] = c.checked; changed(); });
    return c;
  };
  const choice = (): HTMLElement => {
    const sel = document.createElement('select');
    for (const [v, t] of [['auto', 'Auto (holds 100+ FPS)'], ['high', 'High (sharpest)'], ['low', 'Low (fastest)']]) {
      const o = document.createElement('option'); o.value = v; o.textContent = t; sel.append(o);
    }
    sel.value = settings.quality;
    sel.addEventListener('change', () => { settings.quality = sel.value as Quality; changed(); });
    return sel;
  };

  const detailChoice = (): HTMLElement => {
    const sel = document.createElement('select');
    for (const [v, t] of [['high', 'High'], ['medium', 'Medium'], ['low', 'Low (fastest)']]) {
      const o = document.createElement('option'); o.value = v; o.textContent = t; sel.append(o);
    }
    sel.value = settings.detail;
    sel.addEventListener('change', () => { settings.detail = sel.value as Detail; changed(); });
    return sel;
  };

  const viewChoice = (): HTMLElement => {
    const sel = document.createElement('select');
    for (const [v, t] of [['third', 'Third person'], ['first', 'First person']]) {
      const o = document.createElement('option'); o.value = v; o.textContent = t; sel.append(o);
    }
    sel.value = settings.view;
    sel.addEventListener('change', () => { settings.view = sel.value as View; changed(); });
    return sel;
  };

  const head = (t: string) => { const h = document.createElement('h3'); h.textContent = t; box.append(h); };
  head('Mouse and camera');
  row('View', viewChoice(), 'Over the shoulder or through your eyes');
  row('Camera distance', slider('camDist', 2.2, 6, 0.1, (v) => v.toFixed(1) + ' m'), 'Third person');
  row('Mouse sensitivity', slider('sens', 0.05, 3, 0.05, (v) => v.toFixed(2) + 'x'));
  row('Invert look up/down', toggle('invertY'));
  row('Field of view', slider('fov', 60, 100, 1, (v) => v + '°'));
  row('Wider view at speed', toggle('speedFov'));
  row('Screen shake', slider('shake', 0, 1, 0.05, (v) => Math.round(v * 100) + '%'));
  head('Graphics');
  row('Quality', choice(), 'Resolution');
  row('Detail', detailChoice(), 'Grass, shadows, glow');
  row('Glow (bloom)', toggle('bloom'));
  row('Shadows', toggle('shadows'));
  row('Damage numbers', toggle('numbers'));

  head('Controls');
  const keys = document.createElement('div');
  keys.className = 'keys';
  keys.innerHTML = CONTROLS.map(([k, d]) => `<kbd>${k}</kbd><span>${d}</span>`).join('');
  box.append(keys);

  const foot = document.createElement('div');
  foot.className = 'set-foot';
  const reset = document.createElement('button');
  reset.className = 'ghost'; reset.textContent = 'Reset to defaults';
  reset.addEventListener('click', () => { Object.assign(settings, DEFAULTS); changed(); const fresh = settingsPanel(onBack); box.replaceWith(fresh); });
  const back = document.createElement('button');
  back.textContent = 'Back';
  back.addEventListener('click', onBack);
  foot.append(reset, back);
  box.append(foot);
  return box;
}
