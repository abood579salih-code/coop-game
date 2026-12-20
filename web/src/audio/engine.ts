/**
 * The mixer: one AudioContext, buses (master > music / effects / interface), a 3D listener that follows the
 * camera, voice limits, ducking and the volume settings.
 *
 * Effects are buffers rendered in the background (synth.ts). Playing one costs a buffer source, a gain and
 * (for world sounds) a panner. Limits keep 4-player fights clean: at most MAX_VOICES at once, a few of the same
 * sound at once, a minimum gap between repeats, quiet far-away sounds skipped, quieter ones stolen first.
 */
import { RECIPES, render } from './synth';
import { settings, onSettings } from '../settings';

export interface V3 { x: number; y: number; z: number }

const MAX_VOICES = 40;
const MAX_DIST = 70;
/** Per-sound loudness (buffers are peak-normalized). Unlisted: 0.5. */
const VOL: Record<string, number> = {
  hit: 0.32, 'hit.crit': 0.55, kill: 0.5, hurt: 0.7, 'ui.click': 0.35, 'ui.hover': 0.12, 'card.reveal': 0.4,
  'step.grass': 0.22, 'step.snow': 0.22, 'step.stone': 0.2, land: 0.35, jump: 0.25,
  'loop.flame': 0.5, 'loop.jet': 0.45, 'loop.water': 0.45, 'loop.surf': 0.45, 'loop.wind': 0.4, 'loop.hover': 0.3, 'loop.tether': 0.35, 'loop.steam': 0.3,
  'fire.ult': 0.9, 'water.ult': 0.9, 'earth.ult': 0.95, 'lightning.ult': 0.95, 'air.ult': 0.85, thunder: 0.85, 'boss.roar': 0.9, 'boss.death': 1,
  'foe.death': 0.4, 'foe.slam': 0.8, 'earth.big': 0.85, 'fire.big': 0.85, quake: 0.8, combo: 0.7, reaction: 0.55,
  'hz.strike': 0.4, 'hz.line': 0.45, 'hz.mortar': 0.35, 'foe.windup': 0.55, 'foe.windup.small': 0.35, 'orb.fire': 0.4,
  'rarity.common': 0.4, 'rarity.rare': 0.5, 'rarity.epic': 0.6, 'rarity.legendary': 0.75, 'wave.start': 0.7, 'area.clear': 0.6,
};
/** Most of one sound at once / shortest gap between two (s). */
const CAP: Record<string, [number, number]> = {
  hit: [3, 0.035], 'foe.death': [4, 0.03], 'ui.hover': [1, 0.05], 'step.grass': [2, 0.08], 'step.snow': [2, 0.08], 'step.stone': [2, 0.08],
  'fire.impact': [4, 0.04], 'water.impact': [4, 0.04], 'earth.impact': [4, 0.04], 'lightning.impact': [4, 0.04], 'air.impact': [4, 0.04],
  'lightning.basic': [4, 0.03], 'fire.basic': [4, 0.03], 'water.basic': [4, 0.03], 'air.basic': [4, 0.03], 'earth.basic': [4, 0.03],
  'hz.strike': [3, 0.06], 'hz.line': [3, 0.06], 'foe.windup.small': [3, 0.06], 'orb.fire': [4, 0.05],
};
/** Big moments pull the music down for a beat so they read. */
const DUCK: Record<string, number> = {
  'fire.ult': 0.45, 'water.ult': 0.45, 'earth.ult': 0.45, 'lightning.ult': 0.45, 'air.ult': 0.45, 'boss.roar': 0.4, 'boss.death': 0.3,
  thunder: 0.6, 'earth.big': 0.65, 'fire.big': 0.65, 'foe.slam': 0.7, combo: 0.7, 'rarity.legendary': 0.5,
};
/** Rendered in this order in the background (the rest on first use). */
const FIRST = ['ui.click', 'ui.hover', 'hit', 'kill', 'hurt', 'step.grass', 'step.snow', 'step.stone', 'land', 'jump',
  'drum.kick', 'drum.snare', 'drum.hat', 'drum.shaker', 'drum.tom', 'drum.taiko', 'drum.hand', 'drum.cymbal'];

interface Voice { src: AudioBufferSourceNode; g: GainNode; p: PannerNode | null; name: string; prio: number; end: number }
interface Loop { v: Voice; until: number; vol: number }

export class Engine {
  ctx: AudioContext | null = null;
  master!: GainNode;
  music!: GainNode;
  /** Music duck stage (big hits) after the volume stage. */
  musicDuck!: GainNode;
  sfx!: GainNode;
  ui!: GainNode;
  /** Shared reverb send (music + a touch on world sounds). */
  verb!: GainNode;
  private bufs = new Map<string, AudioBuffer[]>();
  private pending = new Set<string>();
  private voices: Voice[] = [];
  private loops = new Map<string, Loop>();
  private last = new Map<string, number>();
  private queue: string[] = [];
  private busy = false;
  readonly ear = { x: 0, y: 0, z: 0 };
  /** How often each sound played (F3 / tests). */
  readonly played = new Map<string, number>();
  private readyFns: (() => void)[] = [];

  /** Make the context on the first click/key (browsers only allow sound after one). */
  unlock(): void {
    if (this.ctx) { if (this.ctx.state === 'suspended' && !document.hidden) void this.ctx.resume(); return; }
    let c: AudioContext;
    try { c = new AudioContext({ latencyHint: 'interactive' }); } catch { return; }
    this.ctx = c;
    const limiter = c.createDynamicsCompressor();
    limiter.threshold.value = -6; limiter.knee.value = 6; limiter.ratio.value = 12; limiter.attack.value = 0.003; limiter.release.value = 0.2;
    this.master = c.createGain();
    this.master.connect(limiter).connect(c.destination);
    // effects glue: a gentle compressor so many hits don't stack into mush
    const glue = c.createDynamicsCompressor();
    glue.threshold.value = -18; glue.knee.value = 12; glue.ratio.value = 3; glue.attack.value = 0.01; glue.release.value = 0.25;
    this.sfx = c.createGain(); this.sfx.connect(glue).connect(this.master);
    this.ui = c.createGain(); this.ui.connect(this.master);
    this.music = c.createGain(); this.musicDuck = c.createGain();
    const mglue = c.createDynamicsCompressor();
    mglue.threshold.value = -20; mglue.knee.value = 10; mglue.ratio.value = 4; mglue.attack.value = 0.02; mglue.release.value = 0.3;
    this.music.connect(mglue).connect(this.musicDuck).connect(this.master);
    this.verb = c.createGain();
    const conv = c.createConvolver();
    conv.buffer = impulse(c, 2.6);
    this.verb.connect(conv).connect(this.master);
    onSettings(() => this.volumes());
    document.addEventListener('visibilitychange', () => {
      if (!this.ctx) return;
      if (document.hidden) void this.ctx.suspend(); else void this.ctx.resume();
    });
    this.queue.push(...FIRST, ...Object.keys(RECIPES).filter((k) => !FIRST.includes(k)));
    this.pump();
    for (const f of this.readyFns) f();
    this.readyFns = [];
  }

  onReady(f: () => void): void { if (this.ctx) f(); else this.readyFns.push(f); }

  private volumes(): void {
    if (!this.ctx) return;
    const t = this.ctx.currentTime, k = (v: number | undefined, d: number) => Math.pow(Math.max(0, Math.min(1, v ?? d)), 1.6);
    this.master.gain.setTargetAtTime(k(settings.masterVol, 0.8), t, 0.03);
    this.music.gain.setTargetAtTime(k(settings.musicVol, 0.6) * 0.5, t, 0.03);
    this.sfx.gain.setTargetAtTime(k(settings.sfxVol, 0.8), t, 0.03);
    this.ui.gain.setTargetAtTime(k(settings.sfxVol, 0.8), t, 0.03);
  }

  /** Render the next queued sound, one per idle slot, so loading never hitches a frame. */
  private pump(): void {
    if (this.busy) return;
    const name = this.queue.shift();
    if (!name) return;
    if (this.bufs.has(name) || this.pending.has(name)) { this.pump(); return; }
    this.busy = true;
    void this.load(name).finally(() => {
      this.busy = false;
      const idle = (window as unknown as { requestIdleCallback?: (f: () => void, o?: { timeout: number }) => void }).requestIdleCallback;
      if (idle) idle(() => this.pump(), { timeout: 200 }); else setTimeout(() => this.pump(), 16);
    });
  }

  private async load(name: string): Promise<void> {
    const rc = RECIPES[name];
    if (!rc || this.pending.has(name)) return;
    this.pending.add(name);
    const out: AudioBuffer[] = [];
    for (let v = 0; v < (rc.vars ?? (rc.dur > 1.1 ? 1 : 2)); v++) { const b = await render(name, v); if (b) out.push(b); }
    this.bufs.set(name, out);
    this.pending.delete(name);
  }

  has(name: string): boolean { return this.bufs.has(name); }

  /** The listener follows the camera. */
  listen(px: number, py: number, pz: number, fx: number, fy: number, fz: number): void {
    const c = this.ctx;
    this.ear.x = px; this.ear.y = py; this.ear.z = pz;
    if (!c) return;
    const l = c.listener, t = c.currentTime;
    if (l.positionX) {
      l.positionX.setValueAtTime(px, t); l.positionY.setValueAtTime(py, t); l.positionZ.setValueAtTime(pz, t);
      l.forwardX.setValueAtTime(fx, t); l.forwardY.setValueAtTime(fy, t); l.forwardZ.setValueAtTime(fz, t);
      l.upX.setValueAtTime(0, t); l.upY.setValueAtTime(1, t); l.upZ.setValueAtTime(0, t);
    } else { l.setPosition(px, py, pz); l.setOrientation(fx, fy, fz, 0, 1, 0); }
  }

  /**
   * Play `name` at `pos` (null: flat, e.g. my own hit marker or a menu click). `vol` multiplies its mix level,
   * `rate` its pitch (default: a small random spread so repeats don't sound copied).
   */
  play(name: string, pos: V3 | null = null, o: { vol?: number; rate?: number; delay?: number; bus?: 'sfx' | 'ui' | 'music'; prio?: number } = {}): void {
    const c = this.ctx;
    if (!c || c.state !== 'running') return;
    const list = this.bufs.get(name);
    if (!list) { if (RECIPES[name] && !this.pending.has(name)) { this.queue.unshift(name); this.pump(); } return; }
    if (!list.length) return;
    const vol = (VOL[name] ?? 0.5) * (o.vol ?? 1);
    let dist = 0;
    if (pos) {
      dist = Math.hypot(pos.x - this.ear.x, pos.y - this.ear.y, pos.z - this.ear.z);
      if (dist > MAX_DIST) return;
    }
    const now = c.currentTime;
    const [cap, gap] = CAP[name] ?? [6, 0.02];
    if (now - (this.last.get(name) ?? -1) < gap) return;
    let same = 0;
    this.reap(now);
    for (const v of this.voices) if (v.name === name) same++;
    if (same >= cap) return;
    // how loud it will be heard decides who gets stolen when the pool is full
    const heard = vol / (1 + Math.max(0, dist - 5) * 0.15);
    const prio = o.prio ?? heard;
    if (this.voices.length >= MAX_VOICES) {
      let k = -1, lo = prio;
      for (let i = 0; i < this.voices.length; i++) if (this.voices[i].prio < lo) { lo = this.voices[i].prio; k = i; }
      if (k < 0) return;
      this.stop(this.voices[k], now); this.voices.splice(k, 1);
    }
    this.last.set(name, now);
    this.played.set(name, (this.played.get(name) ?? 0) + 1);
    const at = now + (o.delay ?? 0);
    const src = c.createBufferSource();
    src.buffer = list[(Math.random() * list.length) | 0];
    src.playbackRate.value = o.rate ?? 0.94 + Math.random() * 0.12;
    const g = c.createGain();
    g.gain.value = vol;
    let p: PannerNode | null = null;
    const bus = o.bus === 'ui' ? this.ui : o.bus === 'music' ? this.music : this.sfx;
    if (pos) {
      p = c.createPanner();
      p.panningModel = 'equalpower'; p.distanceModel = 'inverse'; p.refDistance = 5; p.rolloffFactor = 1.1; p.maxDistance = MAX_DIST;
      if (p.positionX) { p.positionX.value = pos.x; p.positionY.value = pos.y; p.positionZ.value = pos.z; } else p.setPosition(pos.x, pos.y, pos.z);
      src.connect(g).connect(p).connect(bus);
    } else src.connect(g).connect(bus);
    if (vol > 0.6 && pos) { const s = c.createGain(); s.gain.value = 0.12; g.connect(s).connect(this.verb); }
    src.start(at);
    const v: Voice = { src, g, p, name, prio, end: at + src.buffer.duration / src.playbackRate.value };
    src.onended = () => { const i = this.voices.indexOf(v); if (i >= 0) this.voices.splice(i, 1); };
    this.voices.push(v);
    const d = DUCK[name];
    if (d && (!pos || dist < 30)) this.duck(d, 0.9);
  }

  /** Music drums: exact time, no limits, into `to`. */
  playAt(name: string, t: number, vol: number, to: AudioNode, rate = 1): void {
    const c = this.ctx, list = this.bufs.get(name);
    if (!c || !list?.length) return;
    const src = c.createBufferSource();
    src.buffer = list[(Math.random() * list.length) | 0];
    src.playbackRate.value = rate;
    const g = c.createGain(); g.gain.value = vol;
    src.connect(g).connect(to);
    src.start(Math.max(t, c.currentTime));
  }

  /**
   * A sound that runs while something keeps calling hold() (a flame stream, a wave ride, a tether). It fades
   * out by itself `ttl` seconds after the last call, so a remote player's stream stops when its messages do.
   */
  hold(key: string, name: string, pos: V3 | null, vol = 1, ttl = 0.3): void {
    const c = this.ctx;
    if (!c || c.state !== 'running') return;
    const now = c.currentTime;
    const l = this.loops.get(key);
    if (l) {
      l.until = now + ttl;
      if (l.v.p && pos) { const p = l.v.p; if (p.positionX) { p.positionX.setTargetAtTime(pos.x, now, 0.05); p.positionY.setTargetAtTime(pos.y, now, 0.05); p.positionZ.setTargetAtTime(pos.z, now, 0.05); } else p.setPosition(pos.x, pos.y, pos.z); }
      if (Math.abs(l.vol - vol) > 0.02) { l.vol = vol; l.v.g.gain.setTargetAtTime((VOL[name] ?? 0.5) * vol, now, 0.08); }
      return;
    }
    const list = this.bufs.get(name);
    if (!list) { if (RECIPES[name] && !this.pending.has(name)) { this.queue.unshift(name); this.pump(); } return; }
    if (pos && Math.hypot(pos.x - this.ear.x, pos.y - this.ear.y, pos.z - this.ear.z) > MAX_DIST) return;
    const src = c.createBufferSource();
    src.buffer = list[0]; src.loop = true;
    src.playbackRate.value = 0.95 + Math.random() * 0.1;
    const g = c.createGain();
    g.gain.setValueAtTime(0.0001, now); g.gain.setTargetAtTime((VOL[name] ?? 0.5) * vol, now, 0.04);
    let p: PannerNode | null = null;
    if (pos) {
      p = c.createPanner();
      p.panningModel = 'equalpower'; p.distanceModel = 'inverse'; p.refDistance = 5; p.rolloffFactor = 1.1; p.maxDistance = MAX_DIST;
      if (p.positionX) { p.positionX.value = pos.x; p.positionY.value = pos.y; p.positionZ.value = pos.z; } else p.setPosition(pos.x, pos.y, pos.z);
      src.connect(g).connect(p).connect(this.sfx);
    } else src.connect(g).connect(this.sfx);
    src.start(now, Math.random() * src.buffer.duration);
    this.loops.set(key, { v: { src, g, p, name, prio: 1, end: Infinity }, until: now + ttl, vol });
  }

  /** Stop a held sound now (explicit stop events: Fire jet off, tether end, current end). */
  release(key: string): void {
    const l = this.loops.get(key);
    if (!l || !this.ctx) return;
    this.stop(l.v, this.ctx.currentTime);
    this.loops.delete(key);
  }

  private stop(v: Voice, now: number): void {
    v.g.gain.cancelScheduledValues(now);
    v.g.gain.setTargetAtTime(0.0001, now, 0.06);
    try { v.src.stop(now + 0.3); } catch { /* already stopped */ }
  }

  private reap(now: number): void {
    for (let i = this.voices.length - 1; i >= 0; i--) if (this.voices[i].end < now - 0.05) this.voices.splice(i, 1);
  }

  /** Per frame: expire held sounds. */
  tick(): void {
    const c = this.ctx;
    if (!c) return;
    const now = c.currentTime;
    for (const [k, l] of this.loops) if (now > l.until) { this.stop(l.v, now); this.loops.delete(k); }
  }

  /** Pull the music down to `to` (0..1) and let it come back over `time` seconds. */
  duck(to: number, time: number): void {
    const c = this.ctx;
    if (!c) return;
    const g = this.musicDuck.gain, t = c.currentTime;
    g.cancelScheduledValues(t);
    g.setTargetAtTime(Math.min(g.value, to), t, 0.03);
    g.setTargetAtTime(1, t + 0.15, time / 3);
  }

  voiceCount(): number { return this.voices.length + this.loops.size; }
}

/** A soft stereo hall tail (decaying noise), made once. */
function impulse(c: BaseAudioContext, sec: number): AudioBuffer {
  const n = Math.floor(c.sampleRate * sec), b = c.createBuffer(2, n, c.sampleRate);
  for (let ch = 0; ch < 2; ch++) {
    const d = b.getChannelData(ch);
    let lp = 0;
    for (let i = 0; i < n; i++) {
      const k = i / n;
      lp += (Math.random() * 2 - 1 - lp) * (0.6 - 0.45 * k); // darker as it fades
      d[i] = lp * Math.pow(1 - k, 2.2) * (i < c.sampleRate * 0.01 ? i / (c.sampleRate * 0.01) : 1);
    }
  }
  return b;
}

export const engine = new Engine();
