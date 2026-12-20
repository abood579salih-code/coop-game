import { wireControls } from './ui/controls';
import type { El } from './game/elements';
/**
 * Player settings: saved in this browser, applied live.
 * Opened from the start screen (gear) or the pause menu (Esc in game).
 */
/** Graphics preset. Auto picks one of the others from the frame rate it measures (and remembers it). */
export type Quality = 'auto' | Tier;
export type Tier = 'low' | 'medium' | 'high' | 'ultra';
export const TIERS: Tier[] = ['low', 'medium', 'high', 'ultra'];

/**
 * What each preset changes. Render scale is pixels per CSS pixel (dynamic resolution moves between min and max
 * in Auto); the painted sky is drawn live (drifting clouds) or baked once into a texture (same look, frozen clouds).
 */
export interface Preset { scaleMin: number; scaleMax: () => number; shadowSize: number; grass: number; bloom: boolean; liveSky: boolean }
/** The render scale that keeps the drawn image at or under `px` pixels (big or high-DPI screens). */
const pixelCap = (px: number) => Math.max(0.5, Math.sqrt(px / Math.max(1, innerWidth * innerHeight)));
export const PRESETS: Record<Tier, Preset> = {
  low: { scaleMin: 0.5, scaleMax: () => 0.7, shadowSize: 1024, grass: 0.3, bloom: false, liveSky: false },
  medium: { scaleMin: 0.6, scaleMax: () => 0.85, shadowSize: 1536, grass: 0.6, bloom: true, liveSky: false },
  high: { scaleMin: 0.7, scaleMax: () => Math.min(devicePixelRatio, 1.5, pixelCap(2560 * 1440)), shadowSize: 2048, grass: 1, bloom: true, liveSky: true },
  ultra: { scaleMin: 1, scaleMax: () => Math.min(devicePixelRatio, 2, pixelCap(3840 * 2160)), shadowSize: 4096, grass: 1, bloom: true, liveSky: true },
};
/** The preset in use now: the chosen one, or Auto's current pick. */
export const tier = (): Tier => settings.quality === 'auto' ? settings.autoTier ?? 'high' : settings.quality;
export type View = 'third' | 'first';

export interface Settings {
  sens: number; // mouse sensitivity multiplier
  invertY: boolean;
  fov: number; // base field of view
  speedFov: boolean; // widen view when moving fast
  shake: number; // camera shake 0..1
  quality: Quality;
  /** Auto's last pick, remembered so the next session starts there. */
  autoTier?: Tier;
  showFps: boolean; // small frame-rate counter in the corner
  bloom: boolean;
  shadows: boolean;
  numbers: boolean; // floating damage numbers
  view: View; // third person (over the shoulder) or first person
  camDist: number; // third-person camera distance (m)
  masterVol: number; // 0..1
  musicVol: number;
  sfxVol: number; // effects and menus
  /** Developer mode: testing tools, such as changing hero mid-run from the pause menu. */
  dev: boolean;
}

const DEFAULTS: Settings = { sens: 1, invertY: false, fov: 76, speedFov: true, shake: 1, quality: 'auto', showFps: true, bloom: true, shadows: true, numbers: true, view: 'third', camDist: 3.6, masterVol: 0.8, musicVol: 0.6, sfxVol: 0.8, dev: false };

export const settings: Settings = { ...DEFAULTS, ...(JSON.parse(localStorage.getItem('settings') ?? '{}') as Partial<Settings>) };
// older saves had a separate Detail setting and only Auto/High/Low
delete (settings as { detail?: unknown }).detail;
if (!['auto', ...TIERS].includes(settings.quality)) settings.quality = 'auto';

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

/** Builds the settings panel: a carved-stone tablet with tabs. Returns the element; the caller places it. */
/** The element the player last chose (for the controls sheet's move names). */
const myElement = (): El | undefined => { try { return (JSON.parse(localStorage.getItem('player') ?? 'null') as { el?: El } | null)?.el; } catch { return undefined; } };

export function settingsPanel(onBack: () => void): HTMLDivElement {
  const box = document.createElement('div');
  box.className = 'settings stone';
  box.innerHTML = `<header class="st-head"><h2>Settings</h2><i class="st-gems"><b></b><b></b><b></b><b></b><b></b></i></header>
    <nav class="st-tabs"></nav><div class="st-body"></div>`;
  const tabs = box.querySelector('.st-tabs') as HTMLElement;
  const body = box.querySelector('.st-body') as HTMLElement;
  let page: HTMLElement = body;

  const row = (label: string, input: HTMLElement, hint = ''): void => {
    const r = document.createElement('div');
    r.className = 'set-row';
    r.innerHTML = `<span class="st-lbl">${label}${hint ? `<small>${hint}</small>` : ''}</span>`;
    r.append(input);
    page.append(r);
  };
  const slider = (key: 'sens' | 'fov' | 'shake' | 'camDist' | 'masterVol' | 'musicVol' | 'sfxVol', min: number, max: number, step: number, fmt: (v: number) => string): HTMLElement => {
    const wrap = document.createElement('div');
    wrap.className = 'set-slider';
    const s = document.createElement('input');
    s.type = 'range'; s.min = String(min); s.max = String(max); s.step = String(step); s.value = String(settings[key]);
    const out = document.createElement('output');
    const paint = () => { out.textContent = fmt(settings[key]); s.style.setProperty('--v', `${((settings[key] - min) / (max - min)) * 100}%`); };
    paint();
    s.addEventListener('input', () => { settings[key] = Number(s.value); paint(); changed(); });
    wrap.append(s, out);
    return wrap;
  };
  /** On/off: a gem in a carved socket. */
  const toggle = (key: 'invertY' | 'speedFov' | 'bloom' | 'shadows' | 'numbers' | 'showFps' | 'dev'): HTMLElement => {
    const c = document.createElement('input');
    c.type = 'checkbox'; c.className = 'gem-toggle'; c.checked = settings[key];
    c.setAttribute('aria-label', key);
    c.addEventListener('change', () => { settings[key] = c.checked; changed(); });
    return c;
  };
  /** A few named options side by side (clearer than a dropdown). */
  const pick = <T extends string>(opts: [T, string][], get: () => T, set: (v: T) => void): HTMLElement => {
    const g = document.createElement('div');
    g.className = 'seg';
    const draw = () => g.querySelectorAll('button').forEach((b) => b.classList.toggle('on', b.dataset.v === get()));
    for (const [v, t] of opts) {
      const b = document.createElement('button');
      b.type = 'button'; b.dataset.v = v; b.textContent = t;
      b.addEventListener('click', (e) => { e.stopPropagation(); set(v); changed(); draw(); });
      g.append(b);
    }
    draw();
    return g;
  };

  const pages: { name: string; build: () => void }[] = [
    { name: 'Camera', build: () => {
      row('View', pick<View>([['third', 'Third person'], ['first', 'First person']], () => settings.view, (v) => { settings.view = v; }));
      row('Camera distance', slider('camDist', 2.2, 6, 0.1, (v) => v.toFixed(1) + ' m'), 'Third person');
      row('Mouse sensitivity', slider('sens', 0.05, 3, 0.05, (v) => v.toFixed(2) + 'x'));
      row('Invert look up/down', toggle('invertY'));
      row('Field of view', slider('fov', 60, 100, 1, (v) => v + '\u00B0'));
      row('Wider view at speed', toggle('speedFov'));
      row('Screen shake', slider('shake', 0, 1, 0.05, (v) => Math.round(v * 100) + '%'));
    } },
    { name: 'Graphics', build: () => {
      const name = (t: Tier) => t[0].toUpperCase() + t.slice(1);
      row('Quality', pick<Quality>([['auto', 'Auto'], ['low', 'Low'], ['medium', 'Medium'], ['high', 'High'], ['ultra', 'Ultra']], () => settings.quality, (v) => { settings.quality = v; }),
        settings.quality === 'auto' ? `Auto picks for your PC (now ${name(tier())})` : 'Resolution, shadows, grass, sky, glow');
      row('Show FPS', toggle('showFps'), 'Frame rate in the corner (F3: full report)');
      row('Glow (bloom)', toggle('bloom'));
      row('Shadows', toggle('shadows'));
      row('Damage numbers', toggle('numbers'));
    } },
    { name: 'Audio', build: () => {
      const pct = (v: number) => Math.round(v * 100) + '%';
      row('Master volume', slider('masterVol', 0, 1, 0.01, pct));
      row('Music', slider('musicVol', 0, 1, 0.01, pct), 'Changes with the place and the fight');
      row('Effects', slider('sfxVol', 0, 1, 0.01, pct), 'Abilities, hits, footsteps, menus');
    } },
    { name: 'Controls', build: () => {
      const sheet = document.createElement('div');
      sheet.className = 'ctl-edit';
      page.append(sheet);
      wireControls(sheet, myElement());
    } },
    { name: 'Dev', build: () => {
      row('Developer mode', toggle('dev'), 'Testing tools: change hero mid-run from the pause menu (upgrades carry over)');
    } },
    { name: 'Save', build: () => {
      // loaded on demand (cloud/backup import this module: no import cycle at startup)
      const msg = document.createElement('small');
      const act = (text: string, fn: (m: typeof import('./backup')) => void | Promise<string>): HTMLElement => {
        const b = document.createElement('button');
        b.type = 'button'; b.className = 'ghost'; b.textContent = text;
        b.addEventListener('click', (e) => { e.stopPropagation(); void import('./backup').then(async (m) => { const r = await fn(m); if (r) msg.textContent = r; }); });
        return b;
      };
      const cloudLine = document.createElement('output');
      cloudLine.textContent = 'Saved in this browser';
      row('Cloud save', cloudLine, 'Type your name on the title screen: your progress follows it to any computer');
      void import('./cloud').then(({ cloud }) => {
        let off: (() => void) | null = null;
        off = cloud.onStatus((s) => {
          if (!cloudLine.isConnected) { off?.(); return; } // tab or panel closed
          cloudLine.textContent = s === 'off' ? (cloud.enabled ? 'Type a name to turn it on' : 'Off (saved in this browser)') : cloud.detail || s;
        });
        if (!cloudLine.isConnected) off();
      });
      row('Download backup', act('Download', (m) => m.backup.download()), 'A file with all your progress, to keep somewhere safe');
      row('Load backup', act('Load file', (m) => m.backup.load()), 'Adds a backup to your progress (nothing is lost)');
      page.append(msg);
    } },
  ];
  let current = 0;
  const show = (i: number) => {
    current = i;
    body.textContent = '';
    page = body;
    pages[i].build();
    tabs.querySelectorAll('button').forEach((b, n) => b.classList.toggle('on', n === i));
  };
  pages.forEach((p, i) => {
    const b = document.createElement('button');
    b.type = 'button'; b.textContent = p.name;
    b.addEventListener('click', (e) => { e.stopPropagation(); show(i); });
    tabs.append(b);
  });
  show(0);

  const foot = document.createElement('div');
  foot.className = 'set-foot';
  const reset = document.createElement('button');
  reset.className = 'ghost'; reset.textContent = 'Reset to defaults';
  reset.addEventListener('click', () => { Object.assign(settings, DEFAULTS); changed(); show(current); });
  const back = document.createElement('button');
  back.className = 'st-back'; back.textContent = 'Back';
  back.addEventListener('click', onBack);
  foot.append(reset, back);
  box.append(foot);
  return box;
}
