import { BUILD } from './version';

/**
 * Records frame times for the whole session and builds a report the player can copy
 * and send back. F3 shows the live overlay.
 */
export interface PerfContext {
  backend: string;
  gpu: string;
  peers: () => number;
  pingMs: () => number | null;
  drawCalls: () => number;
  triangles: () => number;
  renderScale: () => number;
}

const BUCKETS = [8.33, 10, 12.5, 16.7, 25, 33.3, 50, 1e9]; // 120, 100, 80, 60, 40, 30, 20 FPS and worse
const BUCKET_NAMES = ['120+', '100-120', '80-100', '60-80', '40-60', '30-40', '20-30', '<20'];

export class Perf {
  private frames = new Float32Array(240); // last ~2 s of frame times in ms
  private head = 0;
  private count = 0;
  private hist = new Array(BUCKETS.length).fill(0);
  private totalMs = 0;
  private totalFrames = 0;
  private worstMs = 0;
  private startedAt = new Date();
  private hitches: { atSec: number; ms: number }[] = [];
  private el: HTMLDivElement;
  private text: HTMLDivElement;
  private visible = false;
  private lastPaint = 0;
  fps = 0;

  constructor(private ctx: PerfContext, parent: HTMLElement) {
    this.el = document.createElement('div');
    this.el.className = 'perf panel';
    this.el.style.display = 'none';
    this.text = document.createElement('div');
    const row = document.createElement('div');
    row.className = 'row';
    const copy = button('Copy report', () => this.copy());
    const save = button('Download', () => this.download(), true);
    row.append(copy, save);
    this.el.append(this.text, row);
    parent.append(this.el);
    addEventListener('keydown', (e) => {
      if (e.code === 'F3') { e.preventDefault(); this.toggle(); }
    });
    addEventListener('pagehide', () => this.saveLocal());
    setInterval(() => this.saveLocal(), 30_000);
  }

  toggle(show = !this.visible): void {
    this.visible = show;
    this.el.style.display = show ? 'block' : 'none';
  }

  /** Call once per rendered frame with the real time since the previous frame. */
  frame(ms: number, now: number): void {
    if (ms <= 0 || ms > 1000) return; // tab was hidden
    this.frames[this.head] = ms;
    this.head = (this.head + 1) % this.frames.length;
    this.count = Math.min(this.count + 1, this.frames.length);
    this.totalMs += ms;
    this.totalFrames++;
    if (ms > this.worstMs) this.worstMs = ms;
    let b = 0;
    while (ms > BUCKETS[b]) b++;
    this.hist[b] += ms; // time-weighted: how long the game spent at each speed
    if (ms > 50 && this.hitches.length < 200) this.hitches.push({ atSec: Math.round((Date.now() - this.startedAt.getTime()) / 100) / 10, ms: Math.round(ms) });
    if (now - this.lastPaint > 500) {
      this.lastPaint = now;
      this.fps = this.recentFps();
      if (this.visible) this.text.textContent = this.summaryText();
    }
  }

  private recent(): number[] {
    return Array.from(this.frames.subarray(0, this.count)).sort((a, b) => a - b);
  }

  private recentFps(): number {
    let sum = 0;
    for (let i = 0; i < this.count; i++) sum += this.frames[i];
    return sum > 0 ? Math.round((1000 * this.count) / sum) : 0;
  }

  private summaryText(): string {
    const r = this.recent();
    const p = (q: number) => (r.length ? r[Math.min(r.length - 1, Math.floor(r.length * q))] : 0).toFixed(1);
    const ping = this.ctx.pingMs();
    return [
      `FPS ${this.fps}   (frame ${p(0.5)} ms, 1% slowest ${p(0.99)} ms)`,
      `${this.ctx.backend}  scale ${this.ctx.renderScale().toFixed(2)}  ${innerWidth}x${innerHeight}`,
      `draws ${this.ctx.drawCalls()}  tris ${(this.ctx.triangles() / 1000).toFixed(0)}k`,
      `players ${this.ctx.peers() + 1}  ping ${ping == null ? '-' : Math.round(ping) + ' ms'}`,
      `build ${BUILD}`,
      `F3 hides this`,
    ].join('\n');
  }

  report(): Record<string, unknown> {
    const avgMs = this.totalFrames ? this.totalMs / this.totalFrames : 0;
    const share: Record<string, string> = {};
    BUCKET_NAMES.forEach((n, i) => { if (this.hist[i] > 0) share[n + ' fps'] = ((100 * this.hist[i]) / this.totalMs).toFixed(1) + '%'; });
    return {
      build: BUILD,
      started: this.startedAt.toISOString(),
      minutes: +(this.totalMs / 60000).toFixed(1),
      avgFps: avgMs ? Math.round(1000 / avgMs) : 0,
      recentFps: this.fps,
      worstFrameMs: Math.round(this.worstMs),
      timeAtSpeed: share,
      hitchesOver50ms: this.hitches.length,
      firstHitches: this.hitches.slice(0, 20),
      backend: this.ctx.backend,
      gpu: this.ctx.gpu,
      screen: `${innerWidth}x${innerHeight} @${devicePixelRatio}x`,
      renderScale: this.ctx.renderScale(),
      drawCalls: this.ctx.drawCalls(),
      triangles: this.ctx.triangles(),
      players: this.ctx.peers() + 1,
      pingMs: this.ctx.pingMs(),
      browser: navigator.userAgent,
    };
  }

  private saveLocal(): void {
    try {
      const all = JSON.parse(localStorage.getItem('perfLog') ?? '[]') as Record<string, unknown>[];
      const me = this.report();
      const i = all.findIndex((x) => x.started === me.started);
      if (i >= 0) all[i] = me; else all.push(me);
      localStorage.setItem('perfLog', JSON.stringify(all.slice(-10)));
    } catch { /* storage full or blocked */ }
  }

  async copy(): Promise<void> {
    const text = '```\nPERF REPORT\n' + JSON.stringify(this.report(), null, 1) + '\n```';
    try {
      await navigator.clipboard.writeText(text);
      toast('Performance report copied. Paste it to Claude.');
    } catch {
      this.download();
    }
  }

  download(): void {
    const blob = new Blob([JSON.stringify(this.report(), null, 2)], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `perf-${BUILD}.json`;
    a.click();
    URL.revokeObjectURL(a.href);
  }
}

export function button(label: string, onClick: () => void, ghost = false): HTMLButtonElement {
  const b = document.createElement('button');
  b.textContent = label;
  if (ghost) b.className = 'ghost';
  b.addEventListener('click', (e) => { e.stopPropagation(); onClick(); });
  return b;
}

export function toast(msg: string, ms = 2600): void {
  const t = document.createElement('div');
  t.className = 'toast panel';
  t.textContent = msg;
  document.getElementById('ui')!.append(t);
  setTimeout(() => t.remove(), ms);
}
