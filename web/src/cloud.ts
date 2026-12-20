import { FIREBASE } from './cloud-config';
import { canon, merge, nameKey, parsePayload, SAVE_VERSION, type Payload } from './savedata';
import { apply, gather, talentCost, trackChanges } from './savelocal';

/**
 * NAME-ONLY CLOUD SAVE (Firestore REST, no SDK). Type a name, get that name's save on any computer.
 *
 *   cloud.init()            once at startup (main.ts): starts watching for changes, uploads in the background
 *   cloud.useName(name)     the player's name was set or changed: download that name's save, merge, upload
 *   cloud.flush()           upload now (if anything changed)
 *   cloud.status            'off' | 'loading' | 'saving' | 'synced' | 'offline' | 'error'
 *   cloud.onStatus(fn)      fn(status) now and on every change; returns an unsubscribe function
 *   cloud.detail            one line for a tooltip ("Saved to the cloud 12:03", "No connection, retrying")
 *   cloud.mountBadge(el?)   minimal placeholder cloud icon (bottom left); the UI thread can restyle .cloud-badge
 *
 * Off (no network at all) when cloud-config.ts is empty or no name is set. Debug: localStorage
 * 'shardborn.cloudBase' = 'http://localhost:9199' sends the same requests to a local mock instead.
 *
 * Safety: the browser save is always kept. Every upload first reads the cloud copy, merges it in (savedata.ts
 * rules: nothing earned or bought is ever lost) and writes with a precondition on the copy it read
 * (currentDocument.updateTime), so a newer cloud save is never overwritten by an older one: if another computer
 * wrote in between, it reads and merges again. Failures retry with backoff; 'online' and tab focus retry too.
 */

export type CloudStatus = 'off' | 'loading' | 'saving' | 'synced' | 'offline' | 'error';

interface Remote { exists: boolean; updateTime: string; rev: number; payload: Payload | null; newer: boolean }
class Conflict extends Error {}
class Fatal extends Error {}

const DEBUG_BASE_KEY = 'shardborn.cloudBase';
const SAVE_DELAY = 3000, RUN_DELAY = 400;

function endpoint(): { base: string; projectId: string; apiKey: string } | null {
  let debugBase = '';
  try { debugBase = localStorage.getItem(DEBUG_BASE_KEY) ?? ''; } catch { /* storage off */ }
  if (debugBase) return { base: debugBase.replace(/\/$/, ''), projectId: FIREBASE.projectId || 'demo', apiKey: FIREBASE.apiKey || 'demo' };
  if (!FIREBASE.apiKey || !FIREBASE.projectId) return null;
  return { base: 'https://firestore.googleapis.com/v1', projectId: FIREBASE.projectId, apiKey: FIREBASE.apiKey };
}

/** Firestore document <-> our fields. integerValue is a string in Firestore JSON (int64). */
function toDoc(p: Payload, rev: number): unknown {
  return { fields: {
    data: { stringValue: JSON.stringify(p) },
    updated: { integerValue: String(Math.floor(p.savedAt)) },
    rev: { integerValue: String(rev) },
    v: { integerValue: String(SAVE_VERSION) },
  } };
}
function fromDoc(doc: unknown): Remote {
  const d = doc as { fields?: Record<string, { stringValue?: string; integerValue?: string }>; updateTime?: string };
  const f = d.fields ?? {};
  const parsed = typeof f.data?.stringValue === 'string' ? parsePayload(f.data.stringValue) : null;
  const v = Number(f.v?.integerValue ?? 0);
  return {
    exists: true, updateTime: String(d.updateTime ?? ''), rev: Number(f.rev?.integerValue ?? 0) || 0,
    payload: parsed && parsed !== 'newer' ? parsed : null,
    newer: parsed === 'newer' || v > SAVE_VERSION,
  };
}

class Cloud {
  status: CloudStatus = 'off';
  detail = '';
  /** The name in use ('' = none), and its document id. */
  name = '';
  key = '';
  lastSynced = 0;

  private subs = new Set<(s: CloudStatus) => void>();
  private remote: Remote | null = null; // the cloud copy last read or written, for `key`
  private pushed = ''; // canon() of what the cloud holds
  private timer = 0;
  private due = 0;
  private running: Promise<void> | null = null;
  private again = false;
  private fails = 0;
  private inited = false;

  get enabled(): boolean { return !!endpoint(); }

  onStatus(fn: (s: CloudStatus) => void): () => void { this.subs.add(fn); try { fn(this.status); } catch (e) { console.error(e); } return () => this.subs.delete(fn); }
  private set(s: CloudStatus, detail: string): void {
    const changed = s !== this.status || detail !== this.detail;
    this.status = s; this.detail = detail;
    if (changed) for (const f of this.subs) { try { f(s); } catch (e) { console.error(e); } }
  }

  init(): void {
    if (this.inited) return;
    this.inited = true;
    trackChanges((kind) => this.schedule(kind === 'run' ? RUN_DELAY : SAVE_DELAY));
    addEventListener('online', () => { if (this.key && this.status === 'offline') this.schedule(0); });
    addEventListener('focus', () => { if (this.key && Date.now() - this.lastSynced > 30_000) this.schedule(0); });
    addEventListener('pagehide', () => this.beacon());
    document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') this.beacon(); });
  }

  /** The player's name was set or changed. Downloads and merges that name's save, then keeps it up to date. */
  useName(name: string): Promise<void> {
    const key = nameKey(name);
    if (!endpoint() || !key) { this.name = name.trim(); this.key = ''; this.remote = null; clearTimeout(this.timer); this.timer = 0; this.set('off', ''); return Promise.resolve(); }
    if (key === this.key) { this.name = name.trim(); return this.running ?? Promise.resolve(); }
    this.name = name.trim(); this.key = key; this.remote = null; this.pushed = ''; this.fails = 0;
    clearTimeout(this.timer); this.timer = 0;
    this.set('loading', `Loading the save of ${this.name}`);
    return this.sync();
  }

  /** Upload now if anything changed (and read + merge the cloud copy first). */
  flush(): Promise<void> { clearTimeout(this.timer); this.timer = 0; return this.key ? this.sync() : Promise.resolve(); }

  /** Upload within `ms`. A later change never postpones an earlier due time (steady play still saves every ~3 s). */
  private schedule(ms: number): void {
    if (!this.key || !endpoint()) return;
    const due = Date.now() + ms;
    if (this.timer && this.due <= due) return;
    clearTimeout(this.timer);
    this.due = due;
    this.timer = window.setTimeout(() => { this.timer = 0; void this.sync(); }, ms);
  }

  /** One sync at a time; a request during one runs once more after it. */
  private sync(): Promise<void> {
    if (this.running) { this.again = true; return this.running; }
    this.running = (async () => {
      try {
        do { this.again = false; await this.syncOnce(); } while (this.again && this.key);
        this.fails = 0;
      } catch (e) {
        this.fails++;
        const wait = Math.min(60_000, 2000 * 2 ** Math.min(this.fails - 1, 5));
        if (e instanceof Fatal) { this.set('error', e.message); this.schedule(Math.max(wait, 30_000)); }
        else { this.set('offline', 'No connection to the cloud save, retrying (your progress is safe in this browser)'); this.schedule(wait); }
      } finally { this.running = null; }
    })();
    return this.running;
  }

  private async syncOnce(): Promise<void> {
    const key = this.key;
    for (let attempt = 0; attempt < 5; attempt++) {
      // 1. read the cloud copy (also on every upload: another computer may have written since)
      const remote = await this.get(key);
      if (key !== this.key) return; // name changed meanwhile: the new name's sync takes over
      if (remote.newer) throw new Fatal('The cloud save was made by a newer version of the game: refresh the page to update');
      // 2. merge it into this browser
      const local = gather(this.name);
      const merged = remote.payload ? merge(local, remote.payload, talentCost) : local;
      if (canon(merged) !== canon(local)) apply(merged);
      this.remote = remote;
      if (remote.payload && canon(merged) === canon(remote.payload)) { this.pushed = canon(merged); this.done(); return; }
      // 3. upload, only if the cloud copy is still the one just read
      this.set('saving', 'Saving to the cloud');
      try {
        const out = { ...gather(this.name), savedAt: Date.now() };
        this.remote = await this.patch(key, out, remote);
        this.pushed = canon(out);
        this.done();
        return;
      } catch (e) { if (!(e instanceof Conflict)) throw e; } // someone wrote in between: read and merge again
    }
    throw new Error('conflict');
  }
  private done(): void {
    this.lastSynced = Date.now();
    const t = new Date(this.lastSynced);
    this.set('synced', `Saved to the cloud as "${this.name}" at ${t.getHours()}:${String(t.getMinutes()).padStart(2, '0')}`);
  }

  private url(key: string, extra = ''): string {
    const e = endpoint()!;
    return `${e.base}/projects/${encodeURIComponent(e.projectId)}/databases/(default)/documents/saves/${encodeURIComponent(key)}?key=${encodeURIComponent(e.apiKey)}${extra}`;
  }
  private static async fail(r: Response): Promise<never> {
    let status = '';
    try { status = ((await r.json()) as { error?: { status?: string } }).error?.status ?? ''; } catch { /* not json */ }
    if (['FAILED_PRECONDITION', 'ALREADY_EXISTS', 'ABORTED', 'NOT_FOUND'].includes(status) || r.status === 409 || r.status === 412) throw new Conflict(status);
    if (r.status === 401 || r.status === 403 || status === 'PERMISSION_DENIED') throw new Fatal('The cloud save refused access: check the Firestore rules');
    if (r.status === 400) throw new Fatal(`The cloud save rejected the request (${status || r.status})`);
    throw new Error(`HTTP ${r.status}`); // 429, 5xx: retry
  }
  private async get(key: string): Promise<Remote> {
    const r = await fetch(this.url(key), { cache: 'no-store' });
    if (r.status === 404) return { exists: false, updateTime: '', rev: 0, payload: null, newer: false };
    if (!r.ok) return Cloud.fail(r);
    return fromDoc(await r.json());
  }
  /** Full write of the four fields, with a precondition on the copy read (or that there is none yet). */
  private precondition(remote: Remote | null): string {
    return remote?.exists && remote.updateTime ? `&currentDocument.updateTime=${encodeURIComponent(remote.updateTime)}` : '&currentDocument.exists=false';
  }
  private async patch(key: string, p: Payload, remote: Remote): Promise<Remote> {
    const mask = ['data', 'updated', 'rev', 'v'].map((f) => `&updateMask.fieldPaths=${f}`).join('');
    const r = await fetch(this.url(key, mask + this.precondition(remote)), {
      method: 'PATCH', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(toDoc(p, remote.rev + 1)),
    });
    if (!r.ok) return Cloud.fail(r);
    return fromDoc(await r.json());
  }

  /** Page closing: upload what changed since the last sync, fire and forget (keepalive). */
  private beacon(): void {
    if (!this.key || !this.remote || !endpoint() || this.remote.newer) return;
    const out = { ...gather(this.name), savedAt: Date.now() };
    if (canon(out) === this.pushed) return;
    const body = JSON.stringify(toDoc(out, this.remote.rev + 1));
    if (body.length > 60_000) return; // keepalive limit is 64 KB; the next visit's sync uploads it
    const mask = ['data', 'updated', 'rev', 'v'].map((f) => `&updateMask.fieldPaths=${f}`).join('');
    try {
      void fetch(this.url(this.key, mask + this.precondition(this.remote)), { method: 'PATCH', headers: { 'Content-Type': 'application/json' }, body, keepalive: true }).catch(() => {});
      this.pushed = canon(out); // if it fails, the next sync (this or another visit) merges and uploads again
    } catch { /* ignore */ }
  }

  /** Placeholder cloud icon (bottom left). Hidden when the cloud save is off. The UI thread can restyle it. */
  mountBadge(parent: HTMLElement = document.body): HTMLElement {
    const b = document.createElement('div');
    b.className = 'cloud-badge';
    b.style.cssText = 'position:fixed;left:10px;bottom:8px;z-index:50;width:22px;height:16px;opacity:.7;pointer-events:auto;transition:color .3s,opacity .3s';
    b.innerHTML = '<svg viewBox="0 0 24 16" width="22" height="16" fill="currentColor" aria-hidden="true"><path d="M19 7.2A6 6 0 0 0 7.6 5.3 4.5 4.5 0 0 0 5 15.9h13.5A4.4 4.4 0 0 0 19 7.2z"/></svg>';
    const colors: Record<CloudStatus, string> = { off: '', loading: '#9ab', saving: '#cde', synced: '#7fd39a', offline: '#e0a64a', error: '#e06a5a' };
    this.onStatus((s) => {
      b.dataset.status = s;
      b.style.display = s === 'off' ? 'none' : '';
      b.style.color = colors[s];
      b.style.opacity = s === 'saving' || s === 'loading' ? '1' : '.7';
      b.title = this.detail;
      b.setAttribute('aria-label', this.detail);
    });
    parent.append(b);
    return b;
  }
}

export const cloud = new Cloud();
