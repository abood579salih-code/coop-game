/**
 * Sound recipes, made in the browser (no files, nothing to license or download).
 * Each recipe builds a small Web Audio graph in an OfflineAudioContext; the result is rendered once, in the
 * background, into a short mono AudioBuffer (a few variants each). At play time a sound is only a buffer
 * source + gain + panner: cheap, so 4-player chaos costs the frame almost nothing.
 *
 * Layers used everywhere: filtered noise (fire roar, water rush, wind, rumble), crackle clicks (fire),
 * rising sine chirps (water bubbles), jumping sawtooth (electric zaps), short band-passed clicks (rock grit),
 * FM bells (UI, rarity, crystal enemies).
 */

export const RATE = 32000;

type Rnd = () => number;
export function rng(seed: number): Rnd {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

type NoiseKind = 'white' | 'pink' | 'brown';
const E = 0.0001;

/** Helpers bound to one render. */
export class S {
  private nb = new Map<NoiseKind, AudioBuffer>();
  constructor(readonly c: BaseAudioContext, readonly out: AudioNode, readonly r: Rnd) {}

  rr(a: number, b: number): number { return a + (b - a) * this.r(); }

  noiseBuf(kind: NoiseKind): AudioBuffer {
    let b = this.nb.get(kind);
    if (b) return b;
    const n = Math.floor(this.c.sampleRate * 3);
    b = this.c.createBuffer(1, n, this.c.sampleRate);
    const d = b.getChannelData(0);
    let b0 = 0, b1 = 0, b2 = 0, last = 0;
    for (let i = 0; i < n; i++) {
      const w = this.r() * 2 - 1;
      if (kind === 'white') d[i] = w;
      else if (kind === 'pink') { b0 = 0.99765 * b0 + w * 0.099046; b1 = 0.963 * b1 + w * 0.2965164; b2 = 0.57 * b2 + w * 1.0526913; d[i] = (b0 + b1 + b2 + w * 0.1848) * 0.2; }
      else { last = (last + 0.02 * w) / 1.02; d[i] = last * 3.5; }
    }
    this.nb.set(kind, b);
    return b;
  }
  noise(kind: NoiseKind, t: number, dur: number): AudioBufferSourceNode {
    const s = this.c.createBufferSource();
    s.buffer = this.noiseBuf(kind); s.loop = true;
    s.start(t, this.r() * 2); s.stop(t + dur + 0.05);
    return s;
  }
  osc(type: OscillatorType, f: number, t: number, dur: number): OscillatorNode {
    const o = this.c.createOscillator();
    o.type = type; o.frequency.setValueAtTime(f, t);
    o.start(t); o.stop(t + dur + 0.05);
    return o;
  }
  filt(type: BiquadFilterType, f: number, q = 0.7): BiquadFilterNode {
    const b = this.c.createBiquadFilter();
    b.type = type; b.frequency.value = f; b.Q.value = q;
    return b;
  }
  gain(v = 1): GainNode { const g = this.c.createGain(); g.gain.value = v; return g; }
  /** Soft clip (grit for fire, thunder, rock). */
  drive(k: number): WaveShaperNode {
    const w = this.c.createWaveShaper();
    const n = 1024, cv = new Float32Array(n);
    for (let i = 0; i < n; i++) { const x = (i / (n - 1)) * 2 - 1; cv[i] = Math.tanh(x * k) / Math.tanh(k); }
    w.curve = cv;
    return w;
  }
  /** Exponential attack/decay envelope on a gain. */
  env(g: GainNode, t: number, a: number, peak: number, d: number): GainNode {
    g.gain.setValueAtTime(E, t);
    g.gain.exponentialRampToValueAtTime(Math.max(E, peak), t + Math.max(0.001, a));
    g.gain.exponentialRampToValueAtTime(E, t + a + d);
    return g;
  }
  sweep(p: AudioParam, t: number, f0: number, f1: number, d: number): void {
    p.setValueAtTime(f0, t);
    p.exponentialRampToValueAtTime(Math.max(1, f1), t + d);
  }
  chain(...n: AudioNode[]): AudioNode {
    for (let i = 0; i + 1 < n.length; i++) n[i].connect(n[i + 1]);
    return n[n.length - 1];
  }

  // ---------------------------------------------------------------- layers

  /** Noise through a filter that sweeps f0 -> f1, shaped by an attack/decay. */
  burst(t: number, o: { n?: NoiseKind; type?: BiquadFilterType; f0: number; f1?: number; q?: number; a?: number; d: number; v: number; drive?: number; to?: AudioNode }): void {
    const a = o.a ?? 0.01;
    const src = this.noise(o.n ?? 'pink', t, a + o.d);
    const f = this.filt(o.type ?? 'bandpass', o.f0, o.q ?? 1);
    this.sweep(f.frequency, t, o.f0, o.f1 ?? o.f0, a + o.d);
    const g = this.env(this.gain(), t, a, o.v, o.d);
    if (o.drive) this.chain(src, f, this.drive(o.drive), g, o.to ?? this.out);
    else this.chain(src, f, g, o.to ?? this.out);
  }
  /** A pitched tone sweeping f0 -> f1. */
  tone(t: number, o: { type?: OscillatorType; f0: number; f1?: number; a?: number; d: number; v: number; lp?: number; to?: AudioNode }): void {
    const a = o.a ?? 0.005;
    const s = this.osc(o.type ?? 'sine', o.f0, t, a + o.d);
    if (o.f1 && o.f1 !== o.f0) this.sweep(s.frequency, t, o.f0, o.f1, a + o.d);
    const g = this.env(this.gain(), t, a, o.v, o.d);
    if (o.lp) this.chain(s, this.filt('lowpass', o.lp), g, o.to ?? this.out);
    else this.chain(s, g, o.to ?? this.out);
  }
  /** Fire crackle: n tiny high clicks scattered over dur. */
  crackle(t: number, dur: number, n: number, v: number, f = 3500): void {
    for (let i = 0; i < n; i++) {
      const at = t + Math.pow(this.r(), 1.3) * dur;
      this.burst(at, { n: 'white', type: 'highpass', f0: f * this.rr(0.6, 1.6), q: 0.7, a: 0.0008, d: this.rr(0.004, 0.018), v: v * this.rr(0.3, 1) });
    }
  }
  /** Water bubbles: short sine chirps that rise. */
  bubbles(t: number, dur: number, n: number, v: number, lo = 350, hi = 1300): void {
    for (let i = 0; i < n; i++) {
      const at = t + this.r() * dur, f = this.rr(lo, hi);
      this.tone(at, { f0: f, f1: f * this.rr(1.6, 2.6), a: 0.002, d: this.rr(0.025, 0.07), v: v * this.rr(0.3, 1) });
    }
  }
  /** Rock grit: band-passed clicks, densest at the start. */
  grit(t: number, dur: number, n: number, v: number, lo = 900, hi = 3200): void {
    for (let i = 0; i < n; i++) {
      const at = t + Math.pow(this.r(), 2) * dur;
      this.burst(at, { n: 'white', type: 'bandpass', f0: this.rr(lo, hi), q: 2.5, a: 0.001, d: this.rr(0.01, 0.05), v: v * this.rr(0.3, 1) });
    }
  }
  /** Deep rumble: brown noise under a low lowpass plus a sub sine. */
  rumble(t: number, dur: number, v: number, f = 140, a = 0.05): void {
    this.burst(t, { n: 'brown', type: 'lowpass', f0: f, f1: f * 0.6, q: 0.8, a, d: dur, v, drive: 1.5 });
    this.tone(t, { f0: 52, f1: 34, a, d: dur * 0.8, v: v * 0.6 });
  }
  /** Low punch (impacts, footsteps, landings). */
  thud(t: number, v: number, f = 120, d = 0.18): void {
    this.tone(t, { f0: f, f1: f * 0.42, a: 0.002, d, v });
  }
  /** Electricity: a sawtooth whose pitch jumps every few ms, band-passed and driven. */
  zap(t: number, dur: number, v: number, lo = 180, hi = 2400, f = 2600): void {
    const s = this.osc('sawtooth', lo, t, dur);
    for (let x = 0; x < dur; x += 0.006 + this.r() * 0.01) s.frequency.setValueAtTime(this.rr(lo, hi), t + x);
    const g = this.env(this.gain(), t, 0.002, v, dur);
    // amplitude flicker
    for (let x = 0.01; x < dur; x += 0.012 + this.r() * 0.02) g.gain.setValueAtTime(Math.max(E, v * this.rr(0.15, 1) * Math.pow(1 - x / dur, 1.5)), t + x);
    this.chain(s, this.filt('bandpass', f, 0.9), this.drive(3), g, this.out);
  }
  /** Sharp crack (start of thunder, rock snapping, glass). */
  crack(t: number, v: number, f = 2500, d = 0.06): void {
    this.burst(t, { n: 'white', type: 'highpass', f0: f, q: 0.6, a: 0.0006, d, v, drive: 2.5 });
  }
  /** FM bell: inharmonic, glassy. */
  bell(t: number, f: number, d: number, v: number, ratio = 3.5, index = 2.2): void {
    const car = this.osc('sine', f, t, d), mod = this.osc('sine', f * ratio, t, d);
    const mg = this.gain(0);
    mg.gain.setValueAtTime(f * index, t); mg.gain.exponentialRampToValueAtTime(f * 0.05, t + d);
    mod.connect(mg).connect(car.frequency);
    this.chain(car, this.env(this.gain(), t, 0.003, v, d), this.out);
  }
  /** Wobbling band-pass (rushing, gurgling water). */
  gurgle(t: number, dur: number, v: number, lo: number, hi: number, step = 0.03, n: NoiseKind = 'pink', a = 0.02): void {
    const src = this.noise(n, t, dur + a);
    const f = this.filt('bandpass', (lo + hi) / 2, 2.5);
    for (let x = 0; x < dur; x += step) f.frequency.setTargetAtTime(this.rr(lo, hi), t + x, step * 0.4);
    this.chain(src, f, this.env(this.gain(), t, a, v, dur), this.out);
  }
}

export interface Recipe { dur: number; vars?: number; loop?: boolean; make: (s: S, t: number) => void }
const midi = (m: number): number => 440 * Math.pow(2, (m - 69) / 12);

/** Every sound by name. Loops are rendered a little long and cross-faded so they repeat seamlessly. */
export const RECIPES: Record<string, Recipe> = {
  // ---------------------------------------------------------------- FIRE
  'fire.basic': { dur: 0.55, make: (s, t) => {
    s.burst(t, { f0: 500, f1: 2600, q: 0.9, a: 0.015, d: 0.32, v: 0.55, drive: 1.5 });
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 380, f1: 160, a: 0.01, d: 0.22, v: 0.8 });
    s.crackle(t + 0.03, 0.4, 9, 0.3);
  } },
  'fire.tech': { dur: 0.95, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 220, f1: 900, a: 0.04, d: 0.7, v: 1, drive: 2 });
    s.burst(t, { f0: 400, f1: 1800, q: 0.8, a: 0.05, d: 0.6, v: 0.45 });
    s.crackle(t + 0.05, 0.8, 18, 0.32);
  } },
  'fire.whip': { dur: 0.5, make: (s, t) => {
    s.burst(t, { f0: 700, f1: 3000, q: 1.2, a: 0.06, d: 0.18, v: 0.45 });
    s.crack(t + 0.08, 0.5, 2000, 0.05);
    s.crackle(t + 0.08, 0.35, 8, 0.25);
  } },
  'fire.move': { dur: 0.75, make: (s, t) => {
    s.burst(t, { n: 'pink', type: 'lowpass', f0: 1800, f1: 600, a: 0.02, d: 0.55, v: 0.8, drive: 2.5 });
    s.rumble(t, 0.5, 0.5, 160, 0.02);
    s.crackle(t, 0.5, 10, 0.25);
  } },
  'fire.ult': { dur: 2.3, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 150, f1: 700, a: 0.25, d: 1.9, v: 1, drive: 2.5 });
    s.burst(t, { f0: 300, f1: 1400, q: 0.7, a: 0.3, d: 1.7, v: 0.45 });
    s.tone(t, { f0: 60, f1: 32, a: 0.05, d: 1.6, v: 0.6 });
    s.crackle(t + 0.1, 2, 45, 0.35);
  } },
  'fire.impact': { dur: 0.8, make: (s, t) => {
    s.thud(t, 0.9, 95, 0.4);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 900, f1: 200, a: 0.004, d: 0.5, v: 0.9, drive: 2 });
    s.burst(t, { f0: 1200, f1: 500, q: 0.7, a: 0.004, d: 0.35, v: 0.35 });
    s.crackle(t + 0.02, 0.6, 14, 0.3);
  } },
  'fire.big': { dur: 1.6, make: (s, t) => {
    s.crack(t, 0.5, 1500, 0.08);
    s.thud(t, 1, 70, 0.8);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 1200, f1: 150, a: 0.004, d: 1.3, v: 1, drive: 3 });
    s.crackle(t + 0.05, 1.4, 34, 0.35);
  } },
  'fire.wall': { dur: 1.5, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 300, f1: 1200, a: 0.15, d: 1.2, v: 1, drive: 2 });
    s.crackle(t + 0.1, 1.3, 30, 0.3);
  } },
  ignite: { dur: 0.5, make: (s, t) => {
    s.burst(t, { f0: 700, f1: 2200, q: 0.8, a: 0.03, d: 0.3, v: 0.4 });
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 300, a: 0.02, d: 0.2, v: 0.5 });
    s.crackle(t + 0.04, 0.4, 7, 0.25);
  } },
  'steam.hiss': { dur: 1.1, make: (s, t) => {
    s.burst(t, { n: 'white', f0: 5200, f1: 2800, q: 0.9, a: 0.03, d: 1, v: 0.45 });
    s.burst(t, { n: 'white', type: 'highpass', f0: 7000, a: 0.02, d: 0.5, v: 0.12 });
  } },
  'loop.flame': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    s.gurgle(t, 2.6, 0.55, 700, 1600, 0.05, 'pink', 0.001);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 380, q: 0.7, a: 0.001, d: 2.6, v: 0.9, drive: 1.5 });
    s.crackle(t, 2.6, 55, 0.28);
  } },
  'loop.jet': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 650, q: 0.9, a: 0.001, d: 2.6, v: 1, drive: 3 });
    s.burst(t, { n: 'white', type: 'highpass', f0: 2500, a: 0.001, d: 2.6, v: 0.08 });
    s.crackle(t, 2.6, 30, 0.2);
  } },
  'loop.steam': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    s.gurgle(t, 2.6, 0.3, 3500, 6000, 0.08, 'white', 0.001);
  } },

  // ---------------------------------------------------------------- WATER
  'water.basic': { dur: 0.55, make: (s, t) => {
    s.gurgle(t, 0.4, 0.55, 500, 1700, 0.025);
    s.burst(t, { n: 'white', type: 'highpass', f0: 3000, a: 0.01, d: 0.22, v: 0.12 });
    s.bubbles(t + 0.05, 0.35, 7, 0.16);
  } },
  'water.whip': { dur: 0.55, make: (s, t) => {
    s.gurgle(t, 0.3, 0.5, 700, 2200, 0.02);
    s.burst(t + 0.12, { n: 'white', type: 'bandpass', f0: 2500, f1: 900, q: 0.8, a: 0.004, d: 0.2, v: 0.45 });
    s.bubbles(t + 0.12, 0.3, 6, 0.15);
  } },
  'water.tech': { dur: 1.1, make: (s, t) => {
    s.burst(t, { n: 'pink', type: 'lowpass', f0: 3200, f1: 700, a: 0.12, d: 0.85, v: 0.75 });
    s.burst(t + 0.08, { n: 'white', f0: 2200, f1: 900, q: 0.6, a: 0.04, d: 0.6, v: 0.35 });
    s.thud(t + 0.08, 0.45, 90, 0.25);
    s.bubbles(t + 0.15, 0.8, 14, 0.14);
  } },
  'water.move': { dur: 0.8, make: (s, t) => {
    s.gurgle(t, 0.6, 0.6, 400, 1400, 0.03);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 500, a: 0.05, d: 0.5, v: 0.5 });
    s.bubbles(t + 0.1, 0.5, 9, 0.15);
  } },
  'water.ult': { dur: 2.4, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 200, f1: 900, a: 0.5, d: 1.8, v: 1, drive: 1.5 });
    s.gurgle(t, 2.1, 0.5, 400, 1600, 0.05, 'pink', 0.4);
    s.burst(t + 0.4, { n: 'white', type: 'highpass', f0: 2500, a: 0.3, d: 1.3, v: 0.12 });
    s.bubbles(t + 0.3, 1.9, 30, 0.13);
  } },
  'water.impact': { dur: 0.6, make: (s, t) => {
    s.tone(t, { f0: 280, f1: 750, a: 0.002, d: 0.06, v: 0.35 });
    s.burst(t, { n: 'white', type: 'highpass', f0: 1600, f1: 3500, a: 0.002, d: 0.28, v: 0.4 });
    s.burst(t, { n: 'pink', f0: 700, q: 0.8, a: 0.003, d: 0.3, v: 0.5 });
    s.bubbles(t + 0.03, 0.4, 9, 0.16);
  } },
  'water.big': { dur: 1.2, make: (s, t) => {
    s.thud(t, 0.7, 80, 0.4);
    s.burst(t, { n: 'white', type: 'highpass', f0: 1200, f1: 3000, a: 0.003, d: 0.8, v: 0.45 });
    s.burst(t, { n: 'pink', type: 'lowpass', f0: 2000, f1: 500, a: 0.01, d: 0.9, v: 0.65 });
    s.bubbles(t + 0.05, 1, 20, 0.14);
  } },
  geyser: { dur: 1.5, make: (s, t) => {
    s.burst(t, { n: 'pink', f0: 300, f1: 2200, q: 0.8, a: 0.25, d: 1.1, v: 0.75 });
    s.burst(t + 0.2, { n: 'white', type: 'highpass', f0: 3000, a: 0.2, d: 1, v: 0.2 });
    s.rumble(t, 0.7, 0.4, 120, 0.1);
    s.bubbles(t + 0.2, 1.1, 16, 0.12);
  } },
  'loop.water': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    s.gurgle(t, 2.6, 0.55, 500, 1700, 0.035, 'pink', 0.001);
    s.burst(t, { n: 'white', type: 'highpass', f0: 3500, a: 0.001, d: 2.6, v: 0.06 });
    s.bubbles(t, 2.6, 40, 0.12);
  } },
  'loop.surf': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 550, q: 0.7, a: 0.001, d: 2.6, v: 0.8 });
    s.gurgle(t, 2.6, 0.4, 600, 1500, 0.06, 'pink', 0.001);
    s.burst(t, { n: 'white', type: 'highpass', f0: 4000, a: 0.001, d: 2.6, v: 0.1 });
    s.bubbles(t, 2.6, 25, 0.08);
  } },

  // ---------------------------------------------------------------- EARTH
  'earth.basic': { dur: 0.5, make: (s, t) => {
    s.thud(t, 0.9, 130, 0.2);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 500, f1: 200, a: 0.003, d: 0.22, v: 0.7, drive: 2 });
    s.grit(t, 0.3, 9, 0.25);
  } },
  'earth.tech': { dur: 1.0, make: (s, t) => {
    s.rumble(t, 0.8, 0.8, 160, 0.05);
    s.crack(t + 0.03, 0.4, 1800, 0.05);
    s.grit(t + 0.03, 0.7, 22, 0.25);
  } },
  'earth.move': { dur: 0.6, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'bandpass', f0: 280, q: 0.8, a: 0.02, d: 0.45, v: 0.9, drive: 2 });
    s.grit(t, 0.45, 14, 0.2, 700, 2400);
  } },
  'earth.ult': { dur: 2.6, make: (s, t) => {
    s.rumble(t, 2.3, 1, 130, 0.08);
    s.crack(t, 0.5, 1400, 0.1);
    s.crack(t + 0.35, 0.35, 1800, 0.08);
    s.thud(t, 1, 70, 0.9);
    s.grit(t, 2, 60, 0.25);
  } },
  'earth.impact': { dur: 0.8, make: (s, t) => {
    s.thud(t, 1, 110, 0.3);
    s.crack(t, 0.35, 1600, 0.05);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 700, f1: 160, a: 0.002, d: 0.45, v: 0.8, drive: 2 });
    s.grit(t + 0.02, 0.6, 22, 0.25);
  } },
  'earth.big': { dur: 1.8, make: (s, t) => {
    s.crack(t, 0.55, 1300, 0.1);
    s.thud(t, 1, 65, 0.9);
    s.rumble(t, 1.5, 0.9, 120, 0.005);
    s.grit(t + 0.03, 1.3, 45, 0.25);
  } },
  'earth.kick': { dur: 0.6, make: (s, t) => {
    s.thud(t, 1, 150, 0.15);
    s.burst(t + 0.02, { n: 'pink', f0: 400, f1: 1500, q: 1, a: 0.03, d: 0.35, v: 0.35 });
    s.grit(t, 0.2, 8, 0.22);
  } },
  'rock.rise': { dur: 0.9, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 180, f1: 500, a: 0.15, d: 0.6, v: 0.85, drive: 2 });
    s.grit(t + 0.1, 0.7, 20, 0.2, 600, 2000);
    s.thud(t + 0.55, 0.5, 120, 0.15);
  } },
  'rock.shatter': { dur: 0.9, make: (s, t) => {
    s.crack(t, 0.55, 1500, 0.07);
    s.thud(t, 0.7, 100, 0.25);
    s.grit(t, 0.75, 40, 0.3, 800, 4000);
  } },
  'rock.crumble': { dur: 0.8, make: (s, t) => {
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 600, f1: 200, a: 0.01, d: 0.5, v: 0.5 });
    s.grit(t, 0.7, 26, 0.2, 600, 2400);
  } },
  quake: { dur: 2.0, make: (s, t) => {
    s.rumble(t, 1.8, 1, 110, 0.12);
    s.grit(t + 0.1, 1.6, 40, 0.2, 500, 2000);
  } },

  // ---------------------------------------------------------------- LIGHTNING
  'lightning.basic': { dur: 0.35, make: (s, t) => {
    s.zap(t, 0.22, 0.5, 200, 2400, 2800);
    s.crack(t, 0.4, 3000, 0.035);
  } },
  'lightning.tech': { dur: 0.75, make: (s, t) => {
    s.zap(t, 0.6, 0.5, 120, 1800, 2000);
    s.crackle(t, 0.6, 22, 0.35, 4500);
  } },
  'lightning.move': { dur: 0.55, make: (s, t) => {
    s.zap(t, 0.18, 0.45, 300, 3000, 3000);
    s.burst(t, { n: 'pink', f0: 3500, f1: 500, q: 1.4, a: 0.01, d: 0.35, v: 0.4 });
    s.tone(t, { type: 'triangle', f0: 1800, f1: 200, a: 0.002, d: 0.3, v: 0.12 });
  } },
  'lightning.ult': { dur: 2.6, make: (s, t) => {
    s.crack(t, 1, 900, 0.12);
    s.zap(t, 0.4, 0.5, 100, 3000, 1800);
    const g = s.env(s.gain(), t + 0.05, 0.05, 1, 2.3);
    for (let x = 0.1; x < 2.2; x += 0.05 + s.r() * 0.12) g.gain.setTargetAtTime(Math.max(0.0001, s.rr(0.2, 1) * Math.pow(1 - x / 2.4, 1.3)), t + x, 0.03);
    s.chain(s.noise('brown', t, 2.5), s.filt('lowpass', 220), s.drive(2), g, s.out);
  } },
  'lightning.impact': { dur: 0.4, make: (s, t) => {
    s.crack(t, 0.45, 3500, 0.03);
    s.zap(t, 0.18, 0.45, 300, 2600, 3200);
    s.thud(t, 0.35, 140, 0.08);
  } },
  'lightning.nova': { dur: 1.0, make: (s, t) => {
    s.crack(t, 0.7, 1500, 0.06);
    s.zap(t, 0.7, 0.55, 80, 2400, 1800);
    s.thud(t, 0.7, 90, 0.4);
    s.crackle(t, 0.8, 26, 0.3, 5000);
  } },
  thunder: { dur: 2.2, make: (s, t) => {
    s.crack(t, 0.9, 1100, 0.08);
    s.thud(t, 0.8, 70, 0.6);
    const g = s.env(s.gain(), t + 0.03, 0.04, 0.95, 2);
    for (let x = 0.1; x < 1.9; x += 0.04 + s.r() * 0.1) g.gain.setTargetAtTime(Math.max(0.0001, s.rr(0.2, 1) * Math.pow(1 - x / 2.1, 1.4)), t + x, 0.025);
    s.chain(s.noise('brown', t, 2.1), s.filt('lowpass', 260), s.drive(2), g, s.out);
  } },
  'metal.ping': { dur: 0.6, make: (s, t) => {
    s.bell(t, s.rr(1400, 1700), 0.5, 0.3, 2.76, 1.2);
    s.thud(t, 0.4, 180, 0.08);
    s.crackle(t, 0.2, 5, 0.2, 5000);
  } },
  'charge.up': { dur: 0.8, make: (s, t) => {
    s.tone(t, { type: 'sawtooth', f0: 150, f1: 1200, a: 0.6, d: 0.15, v: 0.15, lp: 2500 });
    s.crackle(t, 0.7, 18, 0.22, 5000);
  } },
  'loop.tether': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    const g = s.gain(0.22);
    for (const [f, d] of [[110, 0], [110.6, 0.3], [220.4, 0.6]]) { const o = s.osc('sawtooth', f, t, 2.6); o.detune.value = d; o.connect(g); }
    for (let x = 0; x < 2.6; x += 0.02 + s.r() * 0.04) g.gain.setValueAtTime(s.rr(0.08, 0.3), t + x);
    s.chain(g, s.filt('bandpass', 1400, 1.5), s.drive(2), s.out);
    s.crackle(t, 2.6, 60, 0.25, 5000);
  } },

  // ---------------------------------------------------------------- AIR
  'air.basic': { dur: 0.45, make: (s, t) => {
    s.burst(t, { f0: 700, f1: 3200, q: 3, a: 0.04, d: 0.25, v: 0.6 });
    s.burst(t, { n: 'white', type: 'bandpass', f0: 5000, f1: 7000, q: 6, a: 0.03, d: 0.2, v: 0.12 });
  } },
  'air.tech': { dur: 0.85, make: (s, t) => {
    s.burst(t, { f0: 350, f1: 1300, q: 1.5, a: 0.12, d: 0.6, v: 0.7 });
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 300, a: 0.05, d: 0.4, v: 0.4 });
  } },
  'air.move': { dur: 0.65, make: (s, t) => {
    s.burst(t, { f0: 250, f1: 2600, q: 2, a: 0.08, d: 0.45, v: 0.65 });
    s.thud(t, 0.35, 90, 0.15);
  } },
  'air.jump': { dur: 0.35, make: (s, t) => {
    s.burst(t, { f0: 500, f1: 1800, q: 1.4, a: 0.02, d: 0.22, v: 0.45 });
    s.thud(t, 0.25, 110, 0.08);
  } },
  'air.ult': { dur: 2.6, make: (s, t) => {
    const src = s.noise('pink', t, 2.6), f = s.filt('bandpass', 400, 7);
    for (let x = 0; x < 2.4; x += 0.25) f.frequency.setTargetAtTime(s.rr(300, 1400), t + x, 0.15);
    s.chain(src, f, s.env(s.gain(), t, 0.4, 0.9, 2), s.out);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 200, a: 0.3, d: 2, v: 0.6 });
    s.burst(t, { n: 'white', type: 'highpass', f0: 3000, a: 0.5, d: 1.6, v: 0.08 });
  } },
  'air.impact': { dur: 0.45, make: (s, t) => {
    s.thud(t, 0.7, 90, 0.18);
    s.burst(t, { f0: 1500, f1: 400, q: 0.8, a: 0.003, d: 0.25, v: 0.5 });
  } },
  'air.slam': { dur: 0.9, make: (s, t) => {
    s.burst(t, { f0: 2500, f1: 300, q: 1.2, a: 0.08, d: 0.15, v: 0.5 });
    s.thud(t + 0.12, 1, 75, 0.4);
    s.burst(t + 0.12, { n: 'pink', type: 'lowpass', f0: 1500, f1: 200, a: 0.004, d: 0.6, v: 0.7 });
  } },
  chime: { dur: 1.4, make: (s, t) => {
    for (const [f, at] of [[1320, 0], [1976, 0.07], [2637, 0.15]]) s.bell(t + at, f * s.rr(0.98, 1.02), 1.1, 0.12, 2.01, 0.6);
  } },
  'loop.wind': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    const src = s.noise('pink', t, 2.6), f = s.filt('bandpass', 800, 2.2);
    for (let x = 0; x < 2.6; x += 0.15) f.frequency.setTargetAtTime(s.rr(500, 1500), t + x, 0.1);
    s.chain(src, f, s.gain(0.8), s.out);
    s.burst(t, { n: 'white', type: 'highpass', f0: 4000, a: 0.001, d: 2.6, v: 0.05 });
  } },
  'loop.hover': { dur: 2, loop: true, vars: 1, make: (s, t) => {
    const src = s.noise('pink', t, 2.6), f = s.filt('lowpass', 900, 1.5);
    for (let x = 0; x < 2.6; x += 0.3) f.frequency.setTargetAtTime(s.rr(600, 1200), t + x, 0.2);
    s.chain(src, f, s.gain(0.55), s.out);
  } },

  // ---------------------------------------------------------------- COMBAT FEEDBACK (mostly 2D, mine only)
  hit: { dur: 0.12, vars: 3, make: (s, t) => {
    s.tone(t, { type: 'square', f0: s.rr(2000, 2300), a: 0.001, d: 0.03, v: 0.12, lp: 6000 });
    s.burst(t, { n: 'white', type: 'highpass', f0: 4500, a: 0.001, d: 0.025, v: 0.25 });
    s.thud(t, 0.3, 200, 0.05);
  } },
  'hit.crit': { dur: 0.4, make: (s, t) => {
    s.bell(t, 1760, 0.3, 0.2, 2, 0.8);
    s.bell(t + 0.02, 2637, 0.25, 0.14, 2, 0.6);
    s.crack(t, 0.35, 4500, 0.03);
    s.thud(t, 0.5, 180, 0.07);
  } },
  kill: { dur: 0.45, make: (s, t) => {
    s.thud(t, 0.4, 160, 0.08);
    s.bell(t, 1318, 0.25, 0.14, 2, 0.5);
    s.bell(t + 0.07, 1976, 0.3, 0.12, 2, 0.5);
  } },
  hurt: { dur: 0.4, make: (s, t) => {
    s.thud(t, 0.9, 110, 0.25);
    s.burst(t, { n: 'pink', type: 'lowpass', f0: 700, f1: 250, a: 0.004, d: 0.25, v: 0.7 });
    s.crack(t, 0.15, 2500, 0.03);
  } },
  'foe.death': { dur: 0.9, make: (s, t) => {
    s.crack(t, 0.4, 3500, 0.05);
    for (let i = 0; i < 9; i++) s.bell(t + s.r() * 0.2, s.rr(1800, 5200), s.rr(0.15, 0.5), 0.07, s.rr(1.4, 3.1), 0.5);
    s.grit(t, 0.4, 14, 0.15, 2500, 6000);
    s.thud(t, 0.4, 140, 0.12);
  } },
  'boss.death': { dur: 3, make: (s, t) => {
    s.crack(t, 0.9, 1200, 0.15);
    s.thud(t, 1, 55, 1.5);
    s.rumble(t, 2.5, 0.8, 120, 0.01);
    for (let i = 0; i < 30; i++) s.bell(t + s.r() * 1.2, s.rr(900, 5200), s.rr(0.3, 1.2), 0.08, s.rr(1.4, 3.1), 0.6);
  } },
  'shield.break': { dur: 0.9, make: (s, t) => {
    s.crack(t, 0.6, 3000, 0.06);
    for (let i = 0; i < 12; i++) s.bell(t + s.r() * 0.25, s.rr(2500, 6500), s.rr(0.1, 0.4), 0.07, 2.4, 0.4);
    s.grit(t, 0.5, 20, 0.18, 3000, 7000);
  } },
  'shield.up': { dur: 0.6, make: (s, t) => {
    s.tone(t, { type: 'triangle', f0: 600, f1: 1400, a: 0.2, d: 0.3, v: 0.12 });
    s.burst(t, { n: 'white', f0: 3000, f1: 6000, q: 2, a: 0.2, d: 0.3, v: 0.1 });
  } },
  'foe.windup': { dur: 0.8, make: (s, t) => {
    s.tone(t, { type: 'sawtooth', f0: 80, f1: 190, a: 0.5, d: 0.2, v: 0.25, lp: 700 });
    s.burst(t, { n: 'pink', f0: 300, f1: 1400, q: 2, a: 0.5, d: 0.2, v: 0.3 });
  } },
  'foe.windup.small': { dur: 0.45, make: (s, t) => {
    s.tone(t, { type: 'sawtooth', f0: 160, f1: 420, a: 0.28, d: 0.1, v: 0.15, lp: 1500 });
    s.burst(t, { n: 'pink', f0: 600, f1: 2400, q: 2, a: 0.3, d: 0.1, v: 0.18 });
  } },
  'foe.lunge': { dur: 0.4, make: (s, t) => {
    s.burst(t, { f0: 600, f1: 2000, q: 1.5, a: 0.02, d: 0.25, v: 0.45 });
    s.grit(t, 0.15, 5, 0.15, 1500, 4000);
  } },
  'orb.fire': { dur: 0.45, make: (s, t) => {
    s.tone(t, { f0: 320, f1: 140, a: 0.005, d: 0.18, v: 0.45 });
    s.gurgle(t, 0.2, 0.35, 400, 1200, 0.02);
    s.bell(t, 900, 0.25, 0.06, 1.5, 1);
  } },
  'foe.slam': { dur: 1.2, make: (s, t) => {
    s.thud(t, 1, 70, 0.7);
    s.crack(t, 0.45, 1200, 0.08);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 900, f1: 120, a: 0.003, d: 0.9, v: 0.9, drive: 2.5 });
    s.grit(t, 0.8, 25, 0.2);
  } },
  'hz.line': { dur: 0.9, make: (s, t) => {
    s.burst(t, { n: 'pink', f0: 200, f1: 1600, q: 3, a: 0.65, d: 0.15, v: 0.35 });
    s.tone(t, { type: 'triangle', f0: 220, f1: 440, a: 0.6, d: 0.15, v: 0.08 });
  } },
  'hz.strike': { dur: 0.6, make: (s, t) => {
    s.bell(t, 1567, 0.5, 0.09, 1.41, 1.5);
    s.bell(t + 0.12, 1567, 0.4, 0.07, 1.41, 1.5);
  } },
  'hz.mortar': { dur: 1.0, make: (s, t) => {
    s.tone(t, { type: 'sine', f0: 2200, f1: 700, a: 0.05, d: 0.85, v: 0.12 });
    s.burst(t, { n: 'white', f0: 4000, f1: 1500, q: 8, a: 0.1, d: 0.8, v: 0.1 });
  } },
  'hz.boom': { dur: 0.9, make: (s, t) => {
    s.thud(t, 0.9, 90, 0.4);
    s.crack(t, 0.4, 2000, 0.05);
    for (let i = 0; i < 5; i++) s.bell(t + s.r() * 0.1, s.rr(2000, 5000), 0.3, 0.06, 2.4, 0.5);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 700, f1: 150, a: 0.003, d: 0.5, v: 0.6 });
  } },
  'boss.roar': { dur: 2.2, make: (s, t) => {
    const g = s.env(s.gain(), t, 0.3, 0.45, 1.8);
    for (const f of [55, 57.5, 82, 110.7]) { const o = s.osc('sawtooth', f, t, 2.2); o.frequency.setValueAtTime(f, t); o.frequency.linearRampToValueAtTime(f * 0.8, t + 2.1); o.connect(g); }
    const lp = s.filt('lowpass', 300, 4); s.sweep(lp.frequency, t, 300, 1200, 0.6); lp.frequency.setTargetAtTime(400, t + 0.7, 0.4);
    s.chain(g, lp, s.drive(3), s.out);
    s.burst(t, { n: 'pink', f0: 300, f1: 900, q: 1.5, a: 0.3, d: 1.6, v: 0.35, drive: 2 });
  } },
  reaction: { dur: 0.9, make: (s, t) => {
    const base = 72;
    for (const [i, st] of [[0, 0], [1, 4], [2, 7], [3, 12]]) s.bell(t + i * 0.045, midi(base + st), 0.6, 0.11, 2, 0.7);
    s.burst(t, { n: 'white', f0: 6000, f1: 9000, q: 1.5, a: 0.02, d: 0.5, v: 0.12 });
    s.thud(t, 0.5, 120, 0.15);
  } },
  combo: { dur: 1.2, make: (s, t) => {
    s.thud(t, 0.8, 90, 0.3);
    s.burst(t, { f0: 400, f1: 3000, q: 1, a: 0.05, d: 0.3, v: 0.3 });
    for (const [i, st] of [[0, 0], [1, 7], [2, 12], [3, 16], [4, 19]]) s.bell(t + 0.04 + i * 0.05, midi(67 + st), 0.8, 0.12, 2, 0.8);
    s.burst(t + 0.1, { n: 'white', f0: 7000, q: 1.5, a: 0.05, d: 0.7, v: 0.1 });
  } },

  // ---------------------------------------------------------------- MOVEMENT
  'step.grass': { dur: 0.16, vars: 4, make: (s, t) => {
    s.burst(t, { n: 'pink', type: 'bandpass', f0: s.rr(900, 1500), q: 0.9, a: 0.004, d: 0.09, v: 0.45 });
    s.thud(t, 0.35, s.rr(80, 100), 0.06);
  } },
  'step.snow': { dur: 0.2, vars: 4, make: (s, t) => {
    for (let i = 0; i < 6; i++) s.burst(t + s.r() * 0.08, { n: 'white', type: 'bandpass', f0: s.rr(2000, 4500), q: 1.5, a: 0.002, d: s.rr(0.02, 0.05), v: 0.3 });
    s.burst(t, { n: 'pink', type: 'lowpass', f0: 1200, a: 0.01, d: 0.1, v: 0.35 });
    s.thud(t, 0.25, 90, 0.05);
  } },
  'step.stone': { dur: 0.14, vars: 4, make: (s, t) => {
    s.burst(t, { n: 'white', type: 'bandpass', f0: s.rr(1800, 2800), q: 1.2, a: 0.001, d: 0.03, v: 0.35 });
    s.thud(t, 0.45, s.rr(110, 140), 0.05);
  } },
  land: { dur: 0.35, make: (s, t) => {
    s.thud(t, 0.9, 100, 0.18);
    s.burst(t, { n: 'pink', type: 'lowpass', f0: 1400, f1: 300, a: 0.003, d: 0.2, v: 0.5 });
  } },
  jump: { dur: 0.25, make: (s, t) => {
    s.burst(t, { n: 'pink', f0: 500, f1: 1200, q: 1, a: 0.02, d: 0.14, v: 0.25 });
  } },

  // ---------------------------------------------------------------- UI (carved stone)
  'ui.click': { dur: 0.12, vars: 2, make: (s, t) => {
    s.tone(t, { type: 'triangle', f0: s.rr(820, 900), f1: 520, a: 0.001, d: 0.05, v: 0.3 });
    s.burst(t, { n: 'white', type: 'bandpass', f0: 2500, q: 1.5, a: 0.001, d: 0.02, v: 0.3 });
    s.thud(t, 0.3, 160, 0.04);
  } },
  'ui.hover': { dur: 0.06, make: (s, t) => {
    s.burst(t, { n: 'white', type: 'bandpass', f0: 3200, q: 3, a: 0.001, d: 0.025, v: 0.18 });
  } },
  'card.reveal': { dur: 0.7, make: (s, t) => {
    s.burst(t, { n: 'pink', f0: 400, f1: 2500, q: 1.2, a: 0.08, d: 0.25, v: 0.3 });
    for (let i = 0; i < 3; i++) s.burst(t + 0.05 + i * 0.05, { n: 'white', type: 'bandpass', f0: 2000, q: 1.5, a: 0.001, d: 0.03, v: 0.18 });
  } },
  'rarity.common': { dur: 0.6, make: (s, t) => { s.bell(t, midi(76), 0.5, 0.1, 2, 0.6); } },
  'rarity.rare': { dur: 0.9, make: (s, t) => {
    s.bell(t, midi(76), 0.6, 0.1, 2, 0.6); s.bell(t + 0.08, midi(83), 0.7, 0.1, 2, 0.6);
  } },
  'rarity.epic': { dur: 1.3, make: (s, t) => {
    for (const [i, m] of [[0, 72], [1, 76], [2, 79], [3, 84]]) s.bell(t + i * 0.07, midi(m), 1, 0.1, 2, 0.7);
    s.burst(t + 0.1, { n: 'white', f0: 6000, q: 1.2, a: 0.1, d: 0.8, v: 0.08 });
  } },
  'rarity.legendary': { dur: 2.2, make: (s, t) => {
    const g = s.env(s.gain(), t, 0.25, 0.12, 1.8);
    for (const m of [60, 64, 67, 72]) { const o = s.osc('sawtooth', midi(m), t, 2.1); o.detune.value = s.rr(-8, 8); o.connect(g); }
    s.chain(g, s.filt('lowpass', 1600), s.out);
    for (const [i, m] of [[0, 72], [1, 76], [2, 79], [3, 84], [4, 88], [5, 91]]) s.bell(t + i * 0.06, midi(m), 1.3, 0.09, 2, 0.8);
    s.thud(t, 0.6, 70, 0.6);
    s.burst(t + 0.15, { n: 'white', f0: 7000, q: 1, a: 0.2, d: 1.4, v: 0.08 });
  } },
  'pick.health': { dur: 0.5, make: (s, t) => {
    s.tone(t, { f0: midi(72), a: 0.01, d: 0.2, v: 0.15 }); s.tone(t + 0.08, { f0: midi(79), a: 0.01, d: 0.3, v: 0.15 });
  } },
  'pick.ult': { dur: 0.6, make: (s, t) => {
    s.tone(t, { type: 'triangle', f0: 500, f1: 1600, a: 0.02, d: 0.35, v: 0.15 });
    s.burst(t, { n: 'white', f0: 5000, q: 2, a: 0.05, d: 0.4, v: 0.1 });
  } },
  'pick.ember': { dur: 0.5, make: (s, t) => { s.bell(t, midi(79), 0.35, 0.1, 2, 0.6); s.crackle(t, 0.35, 8, 0.2); } },
  'pick.shard': { dur: 1.2, make: (s, t) => {
    for (const [i, m] of [[0, 76], [1, 81], [2, 88]]) s.bell(t + i * 0.06, midi(m), 0.9, 0.11, 2.4, 0.9);
    s.burst(t, { n: 'white', f0: 6000, q: 1.5, a: 0.05, d: 0.6, v: 0.08 });
  } },
  'wave.start': { dur: 1.6, make: (s, t) => {
    s.thud(t, 1, 60, 0.9);
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 300, a: 0.003, d: 0.6, v: 0.6 });
    const g = s.env(s.gain(), t + 0.05, 0.25, 0.25, 1.1);
    for (const f of [110, 110.8, 165]) s.osc('sawtooth', f, t, 1.5).connect(g);
    s.chain(g, s.filt('lowpass', 900, 1.5), s.out);
  } },
  'area.clear': { dur: 1.8, make: (s, t) => {
    for (const [i, m] of [[0, 72], [1, 76], [2, 79], [3, 84]]) s.bell(t + i * 0.1, midi(m), 1.3, 0.11, 2, 0.6);
    const g = s.env(s.gain(), t + 0.3, 0.2, 0.08, 1.2);
    for (const m of [60, 67, 72, 76]) s.osc('triangle', midi(m), t, 1.8).connect(g);
    g.connect(s.out);
  } },
  'wall.freeze': { dur: 0.9, make: (s, t) => {
    s.crackle(t, 0.7, 30, 0.25, 5000);
    for (let i = 0; i < 6; i++) s.bell(t + s.r() * 0.4, s.rr(3000, 6000), 0.3, 0.05, 2.4, 0.4);
    s.burst(t, { n: 'white', f0: 4000, f1: 8000, q: 1, a: 0.1, d: 0.5, v: 0.12 });
  } },

  // ---------------------------------------------------------------- DRUMS (music)
  'drum.kick': { dur: 0.5, vars: 1, make: (s, t) => {
    s.tone(t, { f0: 150, f1: 45, a: 0.001, d: 0.38, v: 1 });
    s.burst(t, { n: 'white', type: 'lowpass', f0: 3000, a: 0.001, d: 0.012, v: 0.3 });
  } },
  'drum.snare': { dur: 0.35, vars: 2, make: (s, t) => {
    s.burst(t, { n: 'white', type: 'bandpass', f0: 2800, q: 0.6, a: 0.001, d: 0.2, v: 0.6 });
    s.tone(t, { type: 'triangle', f0: 230, f1: 170, a: 0.001, d: 0.08, v: 0.5 });
  } },
  'drum.hat': { dur: 0.08, vars: 2, make: (s, t) => {
    s.burst(t, { n: 'white', type: 'highpass', f0: 8000, a: 0.001, d: 0.04, v: 0.35 });
  } },
  'drum.shaker': { dur: 0.12, vars: 2, make: (s, t) => {
    s.burst(t, { n: 'white', type: 'bandpass', f0: 6000, q: 1, a: 0.02, d: 0.06, v: 0.25 });
  } },
  'drum.tom': { dur: 0.6, vars: 1, make: (s, t) => {
    s.tone(t, { f0: 180, f1: 110, a: 0.001, d: 0.45, v: 0.9 });
    s.burst(t, { n: 'pink', type: 'lowpass', f0: 1200, a: 0.001, d: 0.06, v: 0.3 });
  } },
  'drum.taiko': { dur: 1.1, vars: 2, make: (s, t) => {
    s.tone(t, { f0: 95, f1: 55, a: 0.002, d: 0.9, v: 1 });
    s.burst(t, { n: 'brown', type: 'lowpass', f0: 600, a: 0.002, d: 0.25, v: 0.8 });
    s.burst(t, { n: 'pink', type: 'bandpass', f0: 1800, q: 1, a: 0.001, d: 0.03, v: 0.3 });
  } },
  'drum.hand': { dur: 0.3, vars: 2, make: (s, t) => {
    s.tone(t, { f0: s.rr(300, 360), f1: 220, a: 0.001, d: 0.15, v: 0.6 });
    s.burst(t, { n: 'pink', type: 'bandpass', f0: 1500, q: 1, a: 0.001, d: 0.04, v: 0.3 });
  } },
  'drum.cymbal': { dur: 2.2, vars: 1, make: (s, t) => {
    s.burst(t, { n: 'white', type: 'highpass', f0: 5000, a: 0.005, d: 2, v: 0.25 });
    s.burst(t, { n: 'white', type: 'bandpass', f0: 3500, q: 0.8, a: 0.005, d: 1.2, v: 0.15 });
  } },
};

/** Render one recipe variant to a mono buffer (loops cross-faded seamlessly). */
export async function render(name: string, variant: number): Promise<AudioBuffer | null> {
  const rc = RECIPES[name];
  if (!rc) return null;
  const tail = rc.loop ? 0.5 : 0;
  const len = Math.ceil((rc.dur + tail) * RATE);
  const c = new OfflineAudioContext(1, len, RATE);
  let seed = variant * 977 + 13;
  for (let i = 0; i < name.length; i++) seed = (seed * 31 + name.charCodeAt(i)) | 0;
  rc.make(new S(c, c.destination, rng(seed)), 0);
  const buf = await c.startRendering();
  if (rc.loop) {
    // fold the tail onto the head with an equal-power cross-fade
    const d = buf.getChannelData(0), n = Math.floor(rc.dur * RATE), x = len - n;
    const out = new AudioBuffer({ length: n, numberOfChannels: 1, sampleRate: RATE });
    const o = out.getChannelData(0);
    o.set(d.subarray(0, n));
    for (let i = 0; i < x && i < n; i++) { const k = i / x; o[i] = d[n + i] * Math.cos(k * Math.PI / 2) + d[i] * Math.sin(k * Math.PI / 2); }
    normalize(o, 0.7);
    return out;
  }
  normalize(buf.getChannelData(0), 0.89);
  return buf;
}

/** Keep every sound at a similar peak; the mixer sets loudness per sound. */
function normalize(d: Float32Array, peak: number): void {
  let m = 0;
  for (let i = 0; i < d.length; i++) { const a = Math.abs(d[i]); if (a > m) m = a; }
  if (m < 1e-5) return;
  const k = peak / m;
  for (let i = 0; i < d.length; i++) d[i] *= k;
}
