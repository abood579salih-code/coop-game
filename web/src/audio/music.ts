/**
 * Adaptive music, composed live in the browser (no files).
 *
 * Each place has its own style: key, mode, tempo, chord loop, instruments and drum patterns. A song plays
 * layers (pad, lead melody, arpeggio, bass, brass stabs, drums); the fight's intensity (0 calm .. 2 heavy)
 * fades layers in and swaps drum patterns on the next bar, so music builds with the fight instead of cutting.
 * The lead theme of each place is fixed (same seed), its variations are new every run.
 *
 * Moods: Lobby (dreamy lydian, bells), Sunreach Valley (bright major, plucks and hand drums), Rimefall Pass
 * (cold dorian, glassy bells, taiko), Boss (fast phrygian, taiko, brass, driving bass), Victory (warm major).
 */
import { engine } from './engine';
import { rng } from './synth';

export type StyleId = 'lobby' | 'valley' | 'frost' | 'boss' | 'victory';
type Pad = 'warm' | 'glass' | 'dark';
type Lead = 'pluck' | 'bell' | 'flute' | 'saw';
type Pat = Partial<Record<'drum.kick' | 'drum.snare' | 'drum.hat' | 'drum.shaker' | 'drum.tom' | 'drum.taiko' | 'drum.hand', string>>;

interface Style {
  bpm: number; tonic: number; mode: number[]; prog: number[]; pad: Pad; lead: Lead; arp: Lead | null;
  /** bass rhythm per intensity: x root, o octave up, f fifth, . rest (16 steps) */
  bass: (string | null)[];
  drums: Pat[];
  /** melody notes per bar per intensity (0 none) */
  dens: number[];
  /** layer gains per intensity: pad, lead, arp, bass, stab, drums */
  mix: number[][];
  seed: number;
}

const IONIAN = [0, 2, 4, 5, 7, 9, 11], LYDIAN = [0, 2, 4, 6, 7, 9, 11], DORIAN = [0, 2, 3, 5, 7, 9, 10], PHRYGIAN = [0, 1, 3, 5, 7, 8, 10];

const STYLES: Record<StyleId, Style> = {
  lobby: {
    bpm: 76, tonic: 62, mode: LYDIAN, prog: [0, 1, 5, 0], pad: 'warm', lead: 'bell', arp: 'bell',
    bass: ['x...............'], drums: [{}], dens: [2], seed: 11,
    mix: [[1, 0.55, 0.35, 0.5, 0, 0]],
  },
  valley: {
    bpm: 102, tonic: 62, mode: IONIAN, prog: [0, 3, 5, 4], pad: 'warm', lead: 'pluck', arp: 'pluck',
    bass: [null, 'x..x..x.x...o...', 'x.xx..x.x.o.x.f.'],
    drums: [
      { 'drum.shaker': '..x...x...x...x.', 'drum.hand': '........x.....x.' },
      { 'drum.kick': 'x.......x.......', 'drum.hand': '...x..x....x.xx.', 'drum.shaker': 'x.xxx.xxx.xxx.xx' },
      { 'drum.kick': 'x...x...x...x...', 'drum.snare': '....x.......x...', 'drum.hat': 'x.x.x.x.x.x.x.xx', 'drum.hand': '...x..x.....x.x.' },
    ],
    dens: [2, 4, 6], seed: 21,
    mix: [[1, 0.7, 0, 0, 0, 0.4], [0.7, 0.75, 0.45, 0.9, 0, 0.8], [0.6, 0.95, 0.6, 1, 0.6, 1]],
  },
  frost: {
    bpm: 92, tonic: 64, mode: DORIAN, prog: [0, 6, 5, 3], pad: 'glass', lead: 'bell', arp: 'bell',
    bass: [null, 'x.......x..x....', 'x..x..x.x..x..o.'],
    drums: [
      { 'drum.shaker': '........x.......' },
      { 'drum.taiko': 'x.......x..x....', 'drum.shaker': '..x...x...x...x.' },
      { 'drum.taiko': 'x.....x...x.....', 'drum.kick': 'x.......x.......', 'drum.snare': '....x.......x...', 'drum.hat': 'x.xxx.xxx.xxx.xx', 'drum.tom': '..............xx' },
    ],
    dens: [2, 3, 5], seed: 31,
    mix: [[0.85, 0.45, 0.2, 0, 0, 0.35], [0.75, 0.7, 0.45, 0.9, 0, 0.8], [0.6, 0.9, 0.7, 1, 0.55, 1]],
  },
  boss: {
    bpm: 138, tonic: 61, mode: PHRYGIAN, prog: [0, 1, 0, 6], pad: 'dark', lead: 'saw', arp: 'saw',
    bass: [null, 'x.x.x.x.x.x.x.x.', 'xxx.xxx.xx.xxxo.'],
    drums: [
      {},
      { 'drum.taiko': 'x.....x...x.....', 'drum.kick': 'x...x...x...x...', 'drum.hat': 'x.x.x.x.x.x.x.x.', 'drum.snare': '....x.......x...' },
      { 'drum.taiko': 'x..x..x...x..x..', 'drum.kick': 'x.x.x...x.x.x...', 'drum.snare': '....x.......x..x', 'drum.hat': 'xxxxxxxxxxxxxxxx', 'drum.tom': '............xxxx' },
    ],
    dens: [0, 3, 5], seed: 41,
    mix: [[0.9, 0, 0, 0.5, 0, 0], [0.6, 0.7, 0.5, 1, 0.8, 1], [0.55, 0.9, 0.65, 1, 1, 1]],
  },
  victory: {
    bpm: 84, tonic: 62, mode: IONIAN, prog: [0, 4, 3, 0], pad: 'warm', lead: 'bell', arp: 'pluck',
    bass: ['x.......x.......'], drums: [{ 'drum.shaker': '..x...x...x...x.' }], dens: [3], seed: 51,
    mix: [[0.9, 0.7, 0.4, 0.6, 0, 0.3]],
  },
};

const hz = (m: number): number => 440 * Math.pow(2, (m - 69) / 12);

/** Rhythm templates for one bar of melody: [start step, length in steps]. */
const RHYTHM: [number, number][][][] = [
  [],
  [[[0, 12]], [[4, 12]]],
  [[[0, 6], [8, 8]], [[0, 4], [8, 8]], [[4, 4], [8, 8]]],
  [[[0, 4], [6, 2], [8, 8]], [[0, 3], [3, 5], [8, 8]], [[0, 4], [4, 4], [8, 8]]],
  [[[0, 3], [3, 3], [6, 2], [8, 8]], [[0, 2], [2, 2], [4, 4], [8, 8]], [[0, 4], [4, 2], [6, 2], [8, 8]]],
  [[[0, 3], [3, 3], [6, 2], [8, 4], [12, 4]], [[0, 2], [2, 2], [4, 4], [8, 2], [10, 6]]],
  [[[0, 2], [2, 2], [4, 2], [6, 2], [8, 4], [12, 4]], [[0, 3], [3, 3], [6, 2], [8, 2], [10, 2], [12, 4]]],
];

export class Song {
  readonly out: GainNode;
  private layers: GainNode[];
  private step = 0;
  private next: number;
  private phrase: number[][] = []; // per bar: [step, len, degree]...
  private phraseNo = 0;
  private level = 0;
  private dead = false;
  private st: Style;
  private rnd: () => number;

  constructor(private c: AudioContext, private id: StyleId, to: AudioNode, intensity: number, private transpose = 0) {
    this.st = STYLES[id];
    this.rnd = rng(Math.floor(Math.random() * 1e9));
    this.out = c.createGain();
    this.out.gain.setValueAtTime(0.0001, c.currentTime);
    this.out.gain.setTargetAtTime(1, c.currentTime, 0.6);
    this.out.connect(to);
    const send = c.createGain(); send.gain.value = 0.35;
    this.out.connect(send).connect(engine.verb);
    this.layers = this.st.mix[0].map(() => { const g = c.createGain(); g.connect(this.out); return g; });
    this.level = Math.min(intensity, this.st.mix.length - 1);
    this.applyMix(0.01);
    this.next = c.currentTime + 0.1;
    this.makePhrase();
  }

  get style(): StyleId { return this.id; }

  setLevel(n: number): void {
    n = Math.max(0, Math.min(this.st.mix.length - 1, n));
    if (n === this.level) return;
    this.level = n;
    this.applyMix(1.2);
  }

  private applyMix(tc: number): void {
    const m = this.st.mix[this.level], t = this.c.currentTime;
    this.layers.forEach((g, i) => g.gain.setTargetAtTime(m[i], t, tc));
  }

  fade(sec: number): void {
    if (this.dead) return;
    this.dead = true;
    const t = this.c.currentTime;
    this.out.gain.cancelScheduledValues(t);
    this.out.gain.setTargetAtTime(0.0001, t, sec / 4);
    setTimeout(() => this.out.disconnect(), sec * 1000 + 500);
  }
  get alive(): boolean { return !this.dead; }

  /** Melody for the next 4 bars: the place's fixed theme (bars 1-2), with run-random answers (bars 3-4). */
  private makePhrase(): void {
    const theme = rng(this.st.seed * 7919 + (this.phraseNo % 2) * 17);
    const dens = this.st.dens[this.level] ?? 0;
    const opts = RHYTHM[Math.min(RHYTHM.length - 1, dens)];
    this.phrase = [];
    let deg = 4 + Math.floor(theme() * 3);
    for (let bar = 0; bar < 4; bar++) {
      const r = bar < 2 || bar === 2 ? theme : this.rnd;
      if (!opts.length) { this.phrase.push([]); continue; }
      const rhythm = bar === 2 ? opts[0] : opts[Math.floor(r() * opts.length)];
      const chord = this.st.prog[bar % this.st.prog.length];
      const notes: number[] = [];
      rhythm.forEach(([s, len], i) => {
        if (i === 0) {
          // strong beat: nearest chord tone
          const tones = [chord, chord + 2, chord + 4, chord + 7, chord + 9].filter((d) => d >= 1 && d <= 11);
          deg = tones.reduce((a, b) => (Math.abs(b - deg) < Math.abs(a - deg) ? b : a), tones[0] ?? deg);
        } else {
          const stepBy = [-2, -1, -1, 1, 1, 2][Math.floor(r() * 6)];
          deg = Math.max(1, Math.min(11, deg + stepBy));
        }
        if (bar === 3 && i === rhythm.length - 1) deg = chord + 7 <= 11 ? chord + 7 : chord;
        notes.push(s, len, deg);
      });
      this.phrase.push(notes);
    }
    this.phraseNo++;
  }

  /** midi of scale degree d (0 = tonic) at `oct` octaves from the tonic. */
  private note(d: number, oct = 0): number {
    const m = this.st.mode, n = m.length;
    const o = Math.floor(d / n), i = ((d % n) + n) % n;
    return this.st.tonic + this.transpose + m[i] + 12 * (o + oct);
  }

  /** Schedule everything that starts before `until`. */
  schedule(until: number): void {
    const spb = 60 / this.st.bpm / 4; // seconds per 16th
    while (this.next < until) {
      const t = this.next, s = this.step % 16, bar = Math.floor(this.step / 16);
      const chord = this.st.prog[bar % this.st.prog.length];
      if (s === 0) {
        if (bar % 4 === 0 && bar > 0) this.makePhrase();
        const [pad, , , , stab] = this.st.mix[this.level];
        if (pad > 0) this.pad([chord, chord + 2, chord + 4].map((d) => this.note(d, d > 6 ? -1 : 0)), t, spb * 16);
        if (stab > 0) this.stab([chord, chord + 2, chord + 4].map((d) => this.note(d)), t);
      }
      if (this.st.mix[this.level][1] > 0) {
        const ph = this.phrase[bar % 4] ?? [];
        for (let i = 0; i < ph.length; i += 3) if (ph[i] === s) this.lead(this.note(ph[i + 2], 1), t, ph[i + 1] * spb);
      }
      if (this.st.arp && this.st.mix[this.level][2] > 0) {
        const fast = this.level >= 2 || this.id === 'boss';
        if (fast || s % 2 === 0) {
          const seq = [0, 2, 4, 7, 4, 2];
          const k = (fast ? s : s / 2) % seq.length;
          this.arp(this.note(chord + seq[k], this.id === 'lobby' ? 1 : 0), t, spb * (fast ? 1 : 2));
        }
      }
      const bp = this.st.bass[this.level] ?? this.st.bass[0];
      if (bp && this.st.mix[this.level][3] > 0) {
        const ch = bp[s];
        if (ch !== '.') this.bass(this.note(chord + (ch === 'f' ? 4 : 0), ch === 'o' ? -1 : -2), t, spb * (ch === 'x' && bp[s + 1] === '.' ? 2.5 : 1));
      }
      const pat = this.st.drums[Math.min(this.level, this.st.drums.length - 1)];
      const dg = this.layers[5];
      if (this.st.mix[this.level][5] > 0) {
        for (const [name, p] of Object.entries(pat)) {
          if (p[s] !== 'x') continue;
          const accent = s % 4 === 0 ? 1 : 0.7;
          engine.playAt(name, t, (name === 'drum.hat' || name === 'drum.shaker' ? 0.16 : name === 'drum.taiko' ? 0.42 : name === 'drum.kick' ? 0.42 : 0.32) * accent, dg, name === 'drum.tom' ? 1 + (s % 4) * 0.08 : 1);
        }
        if (s === 0 && bar % 8 === 0 && this.level >= 2) engine.playAt('drum.cymbal', t, 0.18, dg);
      }
      this.step++;
      this.next += spb;
    }
  }

  // ---------------------------------------------------------------- instruments

  private env(g: GainNode, t: number, a: number, peak: number, hold: number, rel: number): void {
    g.gain.setValueAtTime(0.0001, t);
    g.gain.linearRampToValueAtTime(peak, t + a);
    g.gain.setValueAtTime(peak, t + Math.max(a, hold));
    g.gain.setTargetAtTime(0.0001, t + Math.max(a, hold), rel / 3);
  }

  private pad(notes: number[], t: number, dur: number): void {
    const c = this.c, kind = this.st.pad;
    const f = c.createBiquadFilter();
    f.type = 'lowpass'; f.Q.value = 0.5;
    f.frequency.setValueAtTime(kind === 'glass' ? 2600 : kind === 'dark' ? 700 : 1100, t);
    const g = c.createGain();
    this.env(g, t, dur * 0.25, 0.07, dur * 0.8, dur * 0.5);
    f.connect(g).connect(this.layers[0]);
    for (const n of notes) for (const det of [-7, 7]) {
      const o = c.createOscillator();
      o.type = kind === 'glass' ? 'triangle' : 'sawtooth';
      o.frequency.value = hz(n); o.detune.value = det;
      o.connect(f); o.start(t); o.stop(t + dur * 1.6);
    }
  }

  private stab(notes: number[], t: number): void {
    const c = this.c;
    const f = c.createBiquadFilter(); f.type = 'lowpass'; f.Q.value = 2;
    f.frequency.setValueAtTime(400, t); f.frequency.exponentialRampToValueAtTime(2600, t + 0.06); f.frequency.exponentialRampToValueAtTime(700, t + 0.5);
    const g = c.createGain();
    this.env(g, t, 0.03, 0.09, 0.2, 0.4);
    f.connect(g).connect(this.layers[4]);
    for (const n of notes) for (const det of [-9, 9]) {
      const o = c.createOscillator(); o.type = 'sawtooth'; o.frequency.value = hz(n); o.detune.value = det;
      o.connect(f); o.start(t); o.stop(t + 1);
    }
  }

  private lead(n: number, t: number, dur: number): void {
    this.voice(this.st.lead, n, t, dur, this.layers[1], 0.11);
  }
  private arp(n: number, t: number, dur: number): void {
    this.voice(this.st.arp ?? 'pluck', n, t, dur, this.layers[2], 0.05);
  }

  private voice(kind: Lead, n: number, t: number, dur: number, to: AudioNode, vol: number): void {
    const c = this.c, f0 = hz(n);
    if (kind === 'bell') {
      const car = c.createOscillator(), mod = c.createOscillator(), mg = c.createGain(), g = c.createGain();
      car.frequency.value = f0; mod.frequency.value = f0 * 3.5;
      mg.gain.setValueAtTime(f0 * 1.6, t); mg.gain.exponentialRampToValueAtTime(f0 * 0.05, t + 1.2);
      mod.connect(mg).connect(car.frequency);
      g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.004); g.gain.exponentialRampToValueAtTime(0.0001, t + Math.max(0.6, dur * 2));
      car.connect(g).connect(to);
      const end = t + Math.max(0.6, dur * 2) + 0.05;
      car.start(t); mod.start(t); car.stop(end); mod.stop(end);
      return;
    }
    const f = c.createBiquadFilter(), g = c.createGain();
    f.type = 'lowpass';
    const o1 = c.createOscillator(), o2 = c.createOscillator();
    o1.frequency.value = f0; o2.frequency.value = f0;
    let end: number;
    if (kind === 'pluck') {
      o1.type = 'triangle'; o2.type = 'square'; o2.detune.value = 5;
      f.frequency.setValueAtTime(4200, t); f.frequency.exponentialRampToValueAtTime(500, t + 0.3);
      g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.004); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.25 + dur);
      end = t + 0.3 + dur;
    } else if (kind === 'flute') {
      o1.type = 'sine'; o2.type = 'triangle';
      f.frequency.value = 3000;
      this.env(g, t, 0.05, vol, dur * 0.85, 0.2);
      end = t + dur + 0.5;
    } else {
      o1.type = 'sawtooth'; o2.type = 'square'; o2.detune.value = -7;
      f.Q.value = 3;
      f.frequency.setValueAtTime(600, t); f.frequency.exponentialRampToValueAtTime(3200, t + 0.04); f.frequency.exponentialRampToValueAtTime(1100, t + 0.3);
      this.env(g, t, 0.01, vol * 0.7, dur * 0.8, 0.12);
      end = t + dur + 0.3;
    }
    const m = c.createGain(); m.gain.value = kind === 'pluck' ? 0.5 : 0.6;
    o1.connect(f); o2.connect(m).connect(f);
    f.connect(g).connect(to);
    o1.start(t); o2.start(t); o1.stop(end); o2.stop(end);
  }

  private bass(n: number, t: number, dur: number): void {
    const c = this.c, f = c.createBiquadFilter(), g = c.createGain();
    f.type = 'lowpass'; f.Q.value = 4;
    f.frequency.setValueAtTime(this.id === 'boss' ? 900 : 600, t); f.frequency.exponentialRampToValueAtTime(220, t + 0.18);
    this.env(g, t, 0.005, 0.16, dur * 0.8, 0.08);
    const o = c.createOscillator(), sub = c.createOscillator();
    o.type = 'sawtooth'; sub.type = 'sine';
    o.frequency.value = hz(n); sub.frequency.value = hz(n);
    o.connect(f); sub.connect(g);
    f.connect(g).connect(this.layers[3]);
    const end = t + dur + 0.3;
    o.start(t); sub.start(t); o.stop(end); sub.stop(end);
  }
}

/** Front of the music: picks the song, sets its intensity, plays one-off stingers. */
export class Music {
  private song: Song | null = null;
  private timer = 0;
  private want: { id: StyleId; level: number; tr: number } = { id: 'lobby', level: 0, tr: 0 };
  private hold = 0;

  /** Ask for a style (crossfades on change) and an intensity (layers fade). */
  set(id: StyleId, level: number, transpose = 0): void {
    this.want = { id, level, tr: transpose };
    this.apply();
  }

  private apply(): void {
    const c = engine.ctx;
    if (!c) return;
    if (!this.timer) this.timer = window.setInterval(() => this.tick(), 40);
    if (performance.now() < this.hold) return; // a stinger is playing
    const w = this.want;
    if (!this.song || this.song.style !== w.id) {
      this.song?.fade(2.4);
      this.song = new Song(c, w.id, engine.music, w.level, w.tr);
    } else this.song.setLevel(w.level);
  }

  private tick(): void {
    const c = engine.ctx;
    if (!c || c.state !== 'running') return;
    if (this.hold && performance.now() >= this.hold) { this.hold = 0; this.apply(); }
    this.song?.schedule(c.currentTime + 0.25);
  }

  /** Victory fanfare / defeat fall / boss entrance: drop the current song, play the cue, then resume. */
  stinger(kind: 'victory' | 'defeat' | 'boss'): void {
    const c = engine.ctx;
    if (!c) return;
    const t = c.currentTime + 0.05;
    const out = c.createGain(); out.gain.value = 1; out.connect(engine.music);
    const send = c.createGain(); send.gain.value = 0.4; out.connect(send).connect(engine.verb);
    const brass = (notes: number[], at: number, dur: number, v = 0.08) => {
      const f = c.createBiquadFilter(); f.type = 'lowpass'; f.Q.value = 1.5;
      f.frequency.setValueAtTime(500, at); f.frequency.exponentialRampToValueAtTime(2800, at + 0.12); f.frequency.setTargetAtTime(1400, at + 0.2, 0.3);
      const g = c.createGain(); g.gain.setValueAtTime(0.0001, at); g.gain.linearRampToValueAtTime(v, at + 0.06); g.gain.setValueAtTime(v, at + dur * 0.7); g.gain.setTargetAtTime(0.0001, at + dur * 0.7, dur * 0.2);
      f.connect(g).connect(out);
      for (const n of notes) for (const d of [-8, 8]) { const o = c.createOscillator(); o.type = 'sawtooth'; o.frequency.value = hz(n); o.detune.value = d; o.connect(f); o.start(at); o.stop(at + dur * 1.6); }
    };
    if (kind === 'victory') {
      this.song?.fade(0.6); this.song = null;
      const b = 0.19;
      brass([62, 69], t, b * 0.9); brass([62, 69], t + b, b * 0.9); brass([62, 69], t + b * 2, b * 0.9);
      brass([62, 66, 69, 74], t + b * 3, b * 3); brass([64, 67, 71, 76], t + b * 6, b * 2); brass([66, 69, 74, 78], t + b * 8, b * 6, 0.1);
      for (const [i, at] of [[0, 0], [2, b * 3], [0, b * 8]] as const) engine.playAt(i ? 'drum.taiko' : 'drum.taiko', t + at, 0.9, out);
      engine.playAt('drum.cymbal', t + b * 8, 0.5, out);
      this.hold = performance.now() + 4200;
    } else if (kind === 'defeat') {
      this.song?.fade(0.5); this.song = null;
      brass([62, 65, 69], t, 0.9, 0.06); brass([61, 64, 68], t + 0.9, 0.9, 0.06); brass([57, 60, 65], t + 1.8, 2.2, 0.06);
      engine.playAt('drum.taiko', t, 0.8, out); engine.playAt('drum.taiko', t + 1.8, 0.9, out);
      this.hold = performance.now() + 4000;
    } else {
      engine.playAt('drum.taiko', t, 1, out); engine.playAt('drum.cymbal', t, 0.5, out);
      brass([49, 56, 61], t, 1.6, 0.09);
    }
    setTimeout(() => out.disconnect(), 9000);
  }
}

export const music = new Music();
