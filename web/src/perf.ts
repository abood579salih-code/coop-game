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
  /** Pipelines built inside a frame (each one can stall it) and in the background. */
  pipelines?: () => { sync: number; async: number };
  /** Startup phase times (ms since page load). */
  startup?: Record<string, number>;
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
  /** Main-thread time of recent frames (ms): game update and render submission. */
  private cpuUpd = 0;
  private cpuRen = 0;
  private cpuSum = 0;
  private cpuFrames = 0;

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

  /** Main-thread cost of the frame just done (ms): simulation/update and render submission. */
  cpu(updateMs: number, renderMs: number): void {
    this.cpuUpd += (updateMs - this.cpuUpd) * 0.05;
    this.cpuRen += (renderMs - this.cpuRen) * 0.05;
    this.cpuSum += updateMs + renderMs; this.cpuFrames++;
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
      `cpu ${(this.cpuUpd + this.cpuRen).toFixed(1)} ms (update ${this.cpuUpd.toFixed(1)}, render ${this.cpuRen.toFixed(1)})`,
      `draws ${this.ctx.drawCalls()}  tris ${(this.ctx.triangles() / 1000).toFixed(0)}k`,
      ...(this.ctx.pipelines ? [`shaders built in-frame ${this.ctx.pipelines().sync}, in background ${this.ctx.pipelines().async}`] : []),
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
      cpuMsPerFrame: this.cpuFrames ? +(this.cpuSum / this.cpuFrames).toFixed(2) : 0,
      pipelines: this.ctx.pipelines?.(),
      startup: this.ctx.startup,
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

/**
 * Dynamic resolution. Every 2 s it looks at the frame times: if frames take clearly longer than the target
 * (100 FPS, or the display's refresh rate when that is lower) and the main thread is not the bottleneck
 * (so the GPU is), it lowers the render scale; after a calm stretch it tries a step back up, and a step that
 * failed is not retried for 20 s (then 40, 80...). Frame times locked to the display refresh count as calm, so a 60 Hz screen
 * does not drive the resolution down.
 */
export class DynRes {
  private ft = new Float32Array(256);
  private cpu = new Float32Array(256);
  private n = 0;
  private t = 0;
  private calm = 0;
  private upAt = -1e9;
  private upFrom = 1;
  private failedUntil = 0;
  private holdMs = 20000;
  /** Display refresh interval (ms), learned from frames that drew little or nothing. */
  refreshMs = 1000 / 60;
  private refreshSeen: number[] = [];

  /** A frame interval measured while the GPU had (almost) nothing to draw: that is the display's pace. */
  idleFrame(ms: number): void {
    if (ms <= 2 || ms > 60) return;
    this.refreshSeen.push(ms);
    if (this.refreshSeen.length >= 20) {
      const s = this.refreshSeen.sort((a, b) => a - b);
      this.refreshMs = s[Math.floor(s.length * 0.5)];
      this.refreshSeen.length = 0;
    }
  }

  /** Feed every frame; returns a new scale when it should change, else null. */
  frame(ms: number, cpuMs: number, dt: number, scale: number, min: number, max: number): number | null {
    if (ms <= 0 || ms > 250 || document.hidden) return null;
    if (this.n < this.ft.length) { this.ft[this.n] = ms; this.cpu[this.n] = cpuMs; this.n++; }
    this.t += dt;
    if (this.t < 2 || this.n < 30) return null;
    const f = Array.from(this.ft.subarray(0, this.n)).sort((a, b) => a - b);
    const c = Array.from(this.cpu.subarray(0, this.n)).sort((a, b) => a - b);
    const p50 = f[Math.floor(f.length * 0.5)], p90 = f[Math.floor(f.length * 0.9)], cpu50 = c[Math.floor(c.length * 0.5)];
    this.n = 0; this.t = 0;
    const target = Math.max(this.refreshMs, 10);
    const over = p50 > target * 1.15 || p90 > target * 1.6;
    // main-thread work near the budget means the CPU is the limit: a lower resolution would not help
    const gpuBound = cpu50 < target * 0.8;
    const now = performance.now();
    if (over && gpuBound && scale > min + 0.01) {
      this.calm = 0;
      // a step up that did not hold goes straight back and is not retried for a while, longer each time
      if (now - this.upAt < 5000) { this.holdMs = Math.min(this.holdMs * 2, 160000); this.failedUntil = now + this.holdMs; return this.upFrom; }
      this.failedUntil = now + this.holdMs;
      return Math.max(min, scale - (p50 > target * 1.6 ? 0.15 : 0.1));
    }
    if (over) { this.calm = 0; return null; }
    if (++this.calm >= 3 && scale < max - 0.01 && now >= this.failedUntil) {
      this.calm = 0;
      this.upAt = now; this.upFrom = scale;
      return Math.min(max, scale + 0.1);
    }
    return null;
  }
}

/** Give the main thread back so paints and input run between chunks of startup work (long tasks stay short). */
export function yieldMain(): Promise<void> {
  const sched = (globalThis as unknown as { scheduler?: { yield?: () => Promise<void> } }).scheduler;
  return sched?.yield ? sched.yield() : new Promise((r) => setTimeout(r, 0));
}
