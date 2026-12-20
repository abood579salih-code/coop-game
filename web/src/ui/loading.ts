/**
 * Loading screen. Its markup and style live in index.html, so it shows the moment the page opens, before the
 * game script has downloaded. Startup reports real progress here: step(frac, label) as each stage finishes,
 * done() when the first frames are drawn. show() brings it back (Play, while effects warm up).
 */
const el = () => document.getElementById('loading');
let target = 0, shown = 0, raf = 0, hideT = 0;

function tick(): void {
  const root = el();
  if (!root) return;
  // the bar glides on the compositor (CSS transition on transform), so it keeps moving smoothly even while
  // the page is busy compiling shaders; JS only sets where it should end up
  shown = target;
  root.style.setProperty('--p', shown.toFixed(4));
  (root.querySelector('.ld-pct') as HTMLElement).textContent = `${Math.round(shown * 100)}%`;
  raf = 0;
}

/** Waits until the browser has painted (so a label change is visible before a long blocking step). */
export const painted = () => new Promise<void>((r) => {
  let ok = false;
  const go = () => { if (!ok) { ok = true; r(); } };
  requestAnimationFrame(() => setTimeout(go, 0));
  setTimeout(go, 120); // background tabs don't paint: never wait on that
});

export const loading = {
  get active(): boolean { const r = el(); return !!r && !r.classList.contains('out'); },
  /** Progress 0..1 and what is happening now. Await it before a step that blocks the page. */
  step(frac: number, label: string): Promise<void> {
    const root = el();
    if (!root) return Promise.resolve();
    target = Math.max(target, Math.min(1, frac));
    (root.querySelector('.ld-label') as HTMLElement).textContent = label;
    if (!raf) raf = requestAnimationFrame(tick);
    return painted();
  },
  /** Progress only (cheap: safe to call every frame). */
  set(frac: number): void {
    if (frac <= target || !el()) return;
    target = Math.min(1, frac);
    if (!raf) raf = requestAnimationFrame(tick);
  },
  show(label: string): Promise<void> {
    const root = el();
    if (!root) return Promise.resolve();
    clearTimeout(hideT);
    target = 0; shown = 0;
    root.style.setProperty('--p', '0');
    root.classList.remove('out', 'gone');
    root.classList.add('quick');
    // never leave the player stuck behind it if a step stalls
    hideT = window.setTimeout(() => this.done(), 12000);
    return this.step(0.1, label);
  },
  done(): void {
    const root = el();
    if (!root || root.classList.contains('out')) return;
    clearTimeout(hideT);
    target = 1; shown = Math.max(shown, 0.97); if (!raf) raf = requestAnimationFrame(tick);
    (root.querySelector('.ld-label') as HTMLElement).textContent = 'Ready';
    hideT = window.setTimeout(() => { root.classList.add('out'); hideT = window.setTimeout(() => root.classList.add('gone'), 600); }, 250);
  },
  fail(): void { el()?.remove(); },
};
