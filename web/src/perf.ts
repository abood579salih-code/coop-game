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
  /** Per-action network message rates. */
  traffic?: () => Record<string, string>;
  /** The display's refresh rate as measured. */
  refreshHz?: () => number;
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
  /** Every frame time of the session, kept to the last ~20000 (a few minutes), for percentiles in the report. */
  private all = new Float32Array(20000);
  private allN = 0;
  private heapStart = 0;
  private heapMax = 0;
  private el: HTMLDivElement;
  private text: HTMLDivElement;
  private visible = false;
  private lastPaint = 0;
  fps = 0;
  /** Small always-on frame-rate counter (Settings > Show FPS). */
  private corner: HTMLDivElement;
  /** Extra lines for the overlay and report (graphics preset and so on). */
  extra: () => Record<string, string | number> = () => ({});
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
    this.corner = document.createElement('div');
    this.corner.className = 'fps-corner';
    this.corner.style.cssText = 'position:fixed;top:6px;right:8px;z-index:50;font:600 13px/1 "Barlow Condensed",sans-serif;letter-spacing:.04em;color:#fff;text-shadow:0 1px 2px #000a;pointer-events:none;display:none';
    parent.append(this.corner);
    addEventListener('keydown', (e) => {
      if (e.code === 'F3') { e.preventDefault(); this.toggle(); }
    });
    addEventListener('pagehide', () => this.saveLocal());
    setInterval(() => this.saveLocal(), 30_000);
  }

  showCorner(on: boolean): void { this.corner.style.display = on ? 'block' : 'none'; }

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
    this.all[this.allN++ % this.all.length] = ms;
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
      if (this.corner.style.display !== 'none') this.corner.textContent = `${this.fps} FPS`;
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
      `${Object.entries(this.extra()).map(([k, v]) => `${k} ${v}`).join('  ')}`,
      `${this.ctx.backend}  scale ${this.ctx.renderScale().toFixed(2)}  ${innerWidth}x${innerHeight}`,
      `cpu ${(this.cpuUpd + this.cpuRen).toFixed(1)} ms (update ${this.cpuUpd.toFixed(1)}, render ${this.cpuRen.toFixed(1)})`,
      `draws ${this.ctx.drawCalls()}  tris ${(this.ctx.triangles() / 1000).toFixed(0)}k`,
      ...(this.ctx.pipelines ? [`shaders built in-frame ${this.ctx.pipelines().sync}, in background ${this.ctx.pipelines().async}`] : []),
      `heap ${this.heap() ?? '-'}`,
      ...Object.entries(this.ctx.traffic?.() ?? {}).slice(0, 6).map(([k, v]) => `net ${k}: ${v}`),
      `players ${this.ctx.peers() + 1}  ping ${ping == null ? '-' : Math.round(ping) + ' ms'}`,
      `build ${BUILD}`,
      `F3 hides this`,
    ].join('\n');
  }

  /** Frame-time percentiles (ms) over the session. */
  private percentiles(): Record<string, number> {
    const a = Array.from(this.all.subarray(0, Math.min(this.allN, this.all.length))).sort((x, y) => x - y);
    const q = (f: number) => a.length ? +a[Math.min(a.length - 1, Math.floor(a.length * f))].toFixed(1) : 0;
    return { p50: q(0.5), p90: q(0.9), p95: q(0.95), p99: q(0.99), p999: q(0.999) };
  }

  /** JS heap now and its growth since the start (MB, Chrome only): a steady climb means a leak. */
  private heap(): string | undefined {
    const m = (performance as unknown as { memory?: { usedJSHeapSize: number } }).memory;
    if (!m) return undefined;
    const mb = m.usedJSHeapSize / 1048576;
    if (!this.heapStart) this.heapStart = mb;
    this.heapMax = Math.max(this.heapMax, mb);
    return `${mb.toFixed(0)} MB (start ${this.heapStart.toFixed(0)}, peak ${this.heapMax.toFixed(0)})`;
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
      frameMs: this.percentiles(),
      heap: this.heap(),
      network: this.ctx.traffic?.(),
      timeAtSpeed: share,
      hitchesOver50ms: this.hitches.length,
      firstHitches: this.hitches.slice(0, 20),
      backend: this.ctx.backend,
      ...this.extra(),
      gpu: this.ctx.gpu,
      screen: `${innerWidth}x${innerHeight} @${devicePixelRatio}x (${screen.width}x${screen.height})`,
      drawn: `${Math.round(innerWidth * this.ctx.renderScale())}x${Math.round(innerHeight * this.ctx.renderScale())}`,
      refreshHz: this.ctx.refreshHz ? Math.round(this.ctx.refreshHz()) : undefined,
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
  /**
   * Graphics-preset verdict (Auto): -1 = still too slow at the lowest resolution of this preset (or the main thread
   * is the limit) for about 6 s, so drop a preset; +1 = a long calm stretch at full resolution with plenty of
   * headroom, so try one up. The caller reads it and sets it back to 0. Windows with big hitches (shader builds,
   * garbage collection, loading) don't count either way.
   */
  tierStep: -1 | 0 | 1 = 0;
  private bad = 0;
  private good = 0;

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
    if (f[Math.max(0, f.length - 3)] < 100) {
      // below ~55 FPS at the floor of this preset's resolution (or limited by the main thread): a lighter preset
      if (p50 > 18 && (scale <= min + 0.01 || !gpuBound)) this.bad++; else this.bad = 0;
      if (!over && scale >= max - 0.01 && p90 < target * 0.7) this.good++; else this.good = 0;
      if (this.bad >= 3) { this.bad = 0; this.good = 0; this.tierStep = -1; }
      else if (this.good >= 15) { this.good = 0; this.tierStep = 1; }
    }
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

/**
 * A first guess at the graphics preset from the GPU's name, before anything is measured: software renderers get
 * Low, integrated and mobile GPUs Medium, everything else High. Auto then corrects it from the real frame rate.
 */
export async function gpuGuess(webgpu: boolean, ownGl?: WebGL2RenderingContext): Promise<{ name: string; tier: 'low' | 'medium' | 'high' }> {
  let name = '';
  try {
    const gpu = (navigator as unknown as { gpu?: { requestAdapter: (o?: unknown) => Promise<{ info?: Record<string, string> } | null> } }).gpu;
    if (webgpu && gpu) {
      const a = await gpu.requestAdapter({ powerPreference: 'high-performance' });
      if (a?.info) name = [a.info.vendor, a.info.architecture, a.info.description].filter(Boolean).join(' ');
    }
  } catch { /* not available */ }
  if (!name) {
    try {
      // the game's own context when it has one: a spare canvas may be given a different GPU
      const gl = ownGl ?? document.createElement('canvas').getContext('webgl2', { powerPreference: 'high-performance' });
      const ext = gl?.getExtension('WEBGL_debug_renderer_info');
      if (gl) name = String(ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER));
      if (gl && !ownGl) gl.getExtension('WEBGL_lose_context')?.loseContext();
    } catch { /* not available */ }
  }
  const n = name.toLowerCase();
  const tier = /swiftshader|llvmpipe|softpipe|software|basic render/.test(n) ? 'low'
    : /nvidia|geforce|rtx|gtx|quadro|radeon (rx|pro)|rx \d{3,4}|arc a\d|apple m\d (pro|max|ultra)/.test(n) ? 'high'
    : /intel|uhd|iris|hd graphics|radeon\(tm\)|radeon graphics|vega \d|apple|mali|adreno|powervr|gen-\d|xe/.test(n) ? 'medium'
    : 'high';
  return { name: name || 'unknown', tier };
}

/**
 * A warning when the browser is not drawing with a proper graphics card: hardware acceleration off (a software
 * renderer), or a laptop running the browser on its built-in graphics while it has an NVIDIA/AMD card.
 * These are the usual reasons a strong PC gets a low frame rate in a browser game.
 */
export function gpuWarning(name: string, webgpu: boolean): string | null {
  const n = name.toLowerCase();
  if (/swiftshader|llvmpipe|softpipe|software|basic render/.test(n)) {
    return `<b>Your browser is not using your graphics card</b> (hardware acceleration is off), so the game will be slow.
      <ol><li>Chrome / Edge: Settings, System, turn on <i>Use graphics acceleration when available</i>.</li>
      <li>Firefox: Settings, General, Performance, turn on hardware acceleration.</li><li>Restart the browser.</li></ol>`;
  }
  if (/intel|uhd|iris|hd graphics|radeon\(tm\) graphics|amd radeon graphics|vega \d+ graphics/.test(n) && !/arc a\d|nvidia|geforce|rtx/.test(n)) {
    return `<b>The game is running on your built-in graphics</b> (${esc(name.slice(0, 60))}).
      If this PC also has an NVIDIA or AMD graphics card, make the browser use it:
      <ol><li>Windows Settings, System, Display, Graphics.</li><li>Pick your browser (add it if missing), Options, <i>High performance</i>, Save.</li>
      <li>On a laptop, plug in the charger.</li><li>Restart the browser.</li></ol>`;
  }
  if (!webgpu) {
    return `<b>Your browser has no WebGPU</b>, so the game uses an older, slower drawing mode. For the best frame rate use a recent Chrome or Edge.`;
  }
  return null;
}

/** Shows a warning card (dismissable) on top of the menus. */
export function showWarning(html: string, parent: HTMLElement): void {
  const w = document.createElement('div');
  w.className = 'gpu-warn panel';
  w.style.cssText = 'position:fixed;left:50%;top:14px;transform:translateX(-50%);z-index:60;max-width:560px;padding:12px 16px;font-size:14px;line-height:1.4';
  w.innerHTML = html;
  w.querySelectorAll('ol').forEach((o) => { (o as HTMLElement).style.cssText = 'margin:6px 0 8px 18px;padding:0'; });
  const ok = button('Got it', () => w.remove());
  w.append(ok);
  parent.append(w);
}

function esc(s: string): string {
  return s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}
