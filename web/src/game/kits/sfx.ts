/**
 * Tiny procedural kit sounds (no files): a steam hiss for Fire's vent, a crackle for Lightning's supercharge.
 * They share the game's audio context and play on its effects bus, so the volume sliders apply (src/audio).
 */
import { engine } from '../../audio/engine';

let noise: AudioBuffer | null = null;

function audio(): AudioContext | null {
  engine.unlock();
  const ctx = engine.ctx;
  if (ctx && !noise) {
    const n = ctx.sampleRate;
    noise = ctx.createBuffer(1, n, n);
    const d = noise.getChannelData(0);
    for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1;
  }
  return ctx;
}

/** Filtered noise burst. `freq` band centre (Hz), `q` its sharpness, `dur` seconds, `vol` 0..1. */
function burst(freq: number, q: number, dur: number, vol: number, sweep = 1): void {
  const a = audio();
  if (!a || !noise || a.state === 'closed') return;
  if (a.state === 'suspended') void a.resume();
  const t = a.currentTime;
  const src = a.createBufferSource(); src.buffer = noise; src.loop = true;
  const f = a.createBiquadFilter(); f.type = 'bandpass'; f.Q.value = q;
  f.frequency.setValueAtTime(freq, t); f.frequency.exponentialRampToValueAtTime(freq * sweep, t + dur);
  const g = a.createGain();
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.03); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  src.connect(f).connect(g).connect(engine.sfx);
  src.start(t, Math.random() * 0.5); src.stop(t + dur + 0.05);
}

/** Steam venting off hot hands. */
export const hiss = (dur = 1.1, vol = 0.12): void => burst(5200, 0.9, dur, vol, 0.55);
/** A sharp electric crackle. */
export const crackle = (vol = 0.14): void => { burst(2600, 3, 0.18, vol, 1.8); burst(900, 1.5, 0.3, vol * 0.6, 0.6); };

/** A combo window just opened: a short bright ping (pitch per element so each hero has its own). */
export function cue(pitch = 880, vol = 0.09): void {
  const a = audio();
  if (!a || a.state === 'closed') return;
  if (a.state === 'suspended') void a.resume();
  const t = a.currentTime;
  for (const [mul, delay] of [[1, 0], [1.5, 0.06]] as const) {
    const o = a.createOscillator(); o.type = 'triangle';
    o.frequency.setValueAtTime(pitch * mul, t + delay);
    const g = a.createGain();
    g.gain.setValueAtTime(0.0001, t + delay); g.gain.exponentialRampToValueAtTime(vol, t + delay + 0.015); g.gain.exponentialRampToValueAtTime(0.0001, t + delay + 0.22);
    o.connect(g).connect(engine.sfx);
    o.start(t + delay); o.stop(t + delay + 0.25);
  }
}

/** Two quick sine partials with a fast decay (a struck bell / glass). */
function tone(freqs: readonly number[], dur: number, vol: number, type: OscillatorType = 'sine', drop = 1): void {
  const a = audio();
  if (!a || a.state === 'closed') return;
  if (a.state === 'suspended') void a.resume();
  const t = a.currentTime;
  for (const f of freqs) {
    const o = a.createOscillator(); o.type = type;
    o.frequency.setValueAtTime(f, t); if (drop !== 1) o.frequency.exponentialRampToValueAtTime(f * drop, t + dur);
    const g = a.createGain();
    g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.004); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(a.destination);
    o.start(t); o.stop(t + dur + 0.02);
  }
}
/** A plain hit landing: a soft, short tick (quiet: it plays often). */
export const hitTick = (): void => { burst(3400, 4, 0.04, 0.035); };
/** A critical hit: a bright glassy ping over a crisp click, clearly apart from the plain tick. */
export const critPing = (): void => { tone([1760, 2637], 0.16, 0.07); burst(6000, 2, 0.05, 0.06); };
/** A kill: a low thud and a falling ping. */
export const killThud = (): void => { tone([150], 0.18, 0.14, 'triangle', 0.5); tone([1320], 0.22, 0.05, 'sine', 0.6); };
