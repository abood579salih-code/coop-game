/** A small carved-stone yes/no box. Resolves true on the main button (or Enter), false on Back, Esc or outside. */
const esc = (s: string) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

export function confirmBox(parent: HTMLElement, title: string, text: string, ok: string): Promise<boolean> {
  return new Promise((done) => {
    const m = document.createElement('div');
    m.className = 'ts-modal confirm-modal';
    m.innerHTML = `<div class="stone confirm"><header class="st-head"><h2>${esc(title)}</h2></header><p>${esc(text)}</p>
      <div class="set-foot"><button type="button" class="cf-no">Back</button><button type="button" class="st-back cf-yes">${esc(ok)}</button></div></div>`;
    const end = (v: boolean) => { m.remove(); removeEventListener('keydown', key, true); done(v); };
    const key = (e: KeyboardEvent) => {
      if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); end(false); }
      else if (e.key === 'Enter') { e.preventDefault(); e.stopPropagation(); end(true); }
      else e.stopPropagation();
    };
    m.addEventListener('click', (e) => {
      e.stopPropagation();
      const t = e.target as HTMLElement;
      if (t.closest('.cf-yes')) end(true);
      else if (t === m || t.closest('.cf-no')) end(false);
    });
    addEventListener('keydown', key, true);
    parent.append(m);
  });
}
