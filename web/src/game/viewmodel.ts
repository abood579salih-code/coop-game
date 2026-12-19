import * as THREE from 'three/webgpu';
import { abs, clamp, color, dot, float, mix, mx_noise_float, normalView, positionLocal, positionView, pow, smoothstep, time, uniform, vec3 } from 'three/tsl';
import { El, INFO } from './elements';
import { stoneMaterial, waterMaterial } from './materials';

/**
 * First-person hands, built like a real rig: forearm -> wrist -> palm -> 3-bone fingers and a 3-bone thumb,
 * every joint a THREE.Group. Animation is layered the way hero shooters do it:
 *
 *   1. a base pose per element (how this hero holds their hands), blended with state poses
 *      (surfing, steering a stream, winding up a charge);
 *   2. per-hand gesture clips (anticipation -> action -> follow-through -> settle) written as a few keys
 *      on top of that base;
 *   3. damped springs chase the resulting target, so every move eases in, overshoots a touch and settles
 *      (no linear lerps anywhere);
 *   4. additive procedural layers on top: breathing, finger fidget, walk bob figure-eight with arm swing,
 *      mouse-look lag, jump/landing dip and impact kicks, and "drag" (fingers trail a snapping wrist).
 */

// ---------------------------------------------------------------- pose channels

// transform channels (0..7) are offsets from the base pose inside a gesture; finger channels are absolute
const PX = 0, PY = 1, PZ = 2, RX = 3, RY = 4, RZ = 5, WX = 6, WY = 7;
const CI = 8, CM = 9, CR = 10, CP = 11, SP = 12, TC = 13, TA = 14, TO = 15, CL = 16;
const N = 17;
const NAMES = ['px', 'py', 'pz', 'rx', 'ry', 'rz', 'wx', 'wy', 'ci', 'cm', 'cr', 'cp', 'sp', 'tc', 'ta', 'to', 'cl'] as const;
type Ch = typeof NAMES[number];
type P = Partial<Record<Ch, number>>;

// hand shapes
const RELAX: P = { ci: 0.22, cm: 0.3, cr: 0.36, cp: 0.42, sp: 0.25, tc: 0.25, ta: 0.35, to: 0.25, cl: 0 };
const OPEN: P = { ci: 0.04, cm: 0.06, cr: 0.08, cp: 0.1, sp: 0.55, tc: 0.05, ta: 0.85, to: 0.05, cl: 0 };
const SPLAY: P = { ci: -0.08, cm: -0.06, cr: -0.06, cp: -0.04, sp: 1, tc: 0, ta: 1, to: 0, cl: 0 };
const FLAT: P = { ci: 0.0, cm: 0.0, cr: 0.02, cp: 0.04, sp: 0.05, tc: 0.1, ta: 0.25, to: 0.15, cl: 0 };
const CUP: P = { ci: 0.35, cm: 0.4, cr: 0.45, cp: 0.5, sp: 0.4, tc: 0.25, ta: 0.6, to: 0.35, cl: 0 };
const FIST: P = { ci: 1, cm: 1, cr: 1, cp: 1, sp: 0, tc: 0.75, ta: 0.15, to: 1, cl: 0 };
const POINT: P = { ci: -0.04, cm: 1, cr: 1, cp: 1, sp: 0.15, tc: 0.35, ta: 0.55, to: 0.5, cl: 0 };
const CLAW: P = { ci: 0.12, cm: 0.15, cr: 0.18, cp: 0.22, sp: 0.8, tc: 0.25, ta: 1, to: 0, cl: 1 };

// base transform (right hand; the left hand lives in a mirrored space and uses the same numbers)
const BASE: P = { px: 0.19, py: -0.19, pz: -0.33, rx: 0.5, ry: 0.22, rz: -0.6, wx: -0.25, wy: 0 };

interface Style { r: P; l: P; }
const STYLE: Record<El, Style> = {
  // cradles a flame in the right palm
  [El.Fire]: { r: { ...BASE, ...CUP, rz: -1.75, rx: 0.32, wx: 0.25, py: -0.2 }, l: { ...BASE, ...RELAX } },
  // soft, low, fingers rolling like water
  [El.Water]: { r: { ...BASE, ...RELAX, rz: -0.9, py: -0.225 }, l: { ...BASE, ...RELAX, rz: -0.9, py: -0.225 } },
  // heavy loose fists, a little wider
  [El.Earth]: { r: { ...BASE, ...FIST, cp: 0.9, ci: 0.85, px: 0.205, rz: -0.4, rx: 0.4 }, l: { ...BASE, ...FIST, cp: 0.9, ci: 0.85, px: 0.205, rz: -0.4, rx: 0.4 } },
  // tense claws, current crawling between the fingers
  [El.Lightning]: { r: { ...BASE, ...CLAW, cl: 0.75, rz: -0.95, rx: 0.32 }, l: { ...BASE, ...CLAW, cl: 0.75, rz: -0.95, rx: 0.32 } },
  // light, open, floating
  [El.Air]: { r: { ...BASE, ...OPEN, sp: 0.35, rz: -1.05, py: -0.2 }, l: { ...BASE, ...OPEN, sp: 0.35, rz: -1.05, py: -0.2 } },
};

function vec(p: P | null, fill = NaN): Float32Array {
  const a = new Float32Array(N).fill(fill);
  if (p) for (let i = 0; i < N; i++) { const v = p[NAMES[i]]; if (v !== undefined) a[i] = v; }
  return a;
}

// ---------------------------------------------------------------- gestures

const E_IO = 0, E_IN = 1, E_OUT = 2;
type Key = [number, P | null, P | null, number?];
interface Hit { t: number; dip: number; kick: number; flare: number; both: boolean }
interface Gesture { dur: number; main: { t: number; v: Float32Array; e: number }[] | null; off: { t: number; v: Float32Array; e: number }[] | null; hits: Hit[] }

function G(dur: number, keys: Key[], hits: Partial<Hit>[] = []): Gesture {
  const main = keys.some((k) => k[1]) ? keys.map((k) => ({ t: k[0], v: vec(k[1]), e: k[3] ?? E_IO })) : null;
  const off = keys.some((k) => k[2]) ? keys.map((k) => ({ t: k[0], v: vec(k[2]), e: k[3] ?? E_IO })) : null;
  return { dur, main, off, hits: hits.map((h) => ({ t: h.t ?? 0, dip: h.dip ?? 0, kick: h.kick ?? 0, flare: h.flare ?? 1, both: h.both ?? false })) };
}

const SMACK_DOWN: P = { ...SPLAY, px: -0.03, py: -0.42, pz: -0.13, rx: -1.45, rz: 0.4, wx: 0.8 };

export const GESTURES: Record<string, Gesture> = {
  // Fire: whip/flick throw. Cock the wrist back, whip it through, let the arm follow across the body.
  flick: G(0.46, [
    [0.075, { ...CUP, px: 0.025, py: 0.05, pz: 0.07, rx: 0.4, ry: -0.18, rz: -0.25, wx: 0.75 }, { pz: 0.015 }, E_OUT],
    [0.15, { ...OPEN, px: -0.075, py: 0.005, pz: -0.14, rx: -0.05, ry: 0.35, rz: 0.25, wx: -0.65 }, { pz: -0.01 }, E_IN],
    [0.28, { ...RELAX, px: -0.115, py: -0.07, pz: -0.08, rx: -0.35, ry: 0.45, rz: 0.35, wx: -0.8 }, { py: -0.008, pz: 0.02 }, E_OUT],
  ], [{ t: 0.15, kick: 0.25, flare: 1 }]),
  // Water: a fluid lash; the wrist rolls through like a wave instead of snapping.
  lash: G(0.52, [
    [0.08, { ...RELAX, px: 0.05, py: 0.03, pz: 0.05, ry: -0.25, rz: -0.55, wx: 0.45 }, null, E_OUT],
    [0.17, { ...OPEN, px: -0.08, py: 0.01, pz: -0.13, ry: 0.4, rz: 0.1, wx: -0.5, wy: -0.2 }, null, E_IN],
    [0.32, { ...RELAX, px: -0.13, py: -0.05, pz: -0.06, ry: 0.6, rz: 0.45, wx: 0.35, wy: 0.3 }, null, E_OUT],
  ], [{ t: 0.17, kick: 0.2, flare: 0.8 }]),
  // open palm push (Firebreak)
  push: G(0.8, [
    [0.1, { ...RELAX, pz: 0.07, py: 0.01, rx: 0.25, wx: 0.35 }, { pz: 0.03, py: -0.01 }, E_OUT],
    [0.2, { ...SPLAY, px: -0.06, py: 0.02, pz: -0.17, rx: 0.15, rz: 0.15, wx: 1.15 }, { pz: 0.04, py: -0.02, rx: 0.1 }, E_IN],
    [0.48, { ...OPEN, px: -0.05, py: 0.0, pz: -0.15, rx: 0.1, rz: 0.15, wx: 1.05 }, { pz: 0.03 }],
  ], [{ t: 0.2, kick: 0.6, flare: 1.4 }]),
  // Earth tap: slap an open palm into the ground in front of you.
  smack: G(0.62, [
    [0.06, { ...SPLAY, py: 0.05, pz: 0.03, rx: 0.1, wx: 0.45 }, { py: 0.01, pz: 0.02 }, E_OUT],
    [0.11, { ...SPLAY, px: -0.015, py: -0.12, pz: -0.06, rx: -0.75, rz: 0.2, wx: 0.75 }, { py: -0.01, pz: 0.025, rx: 0.08 }, E_IN],
    [0.15, SMACK_DOWN, { py: -0.03, pz: 0.03, rx: 0.15 }],
    [0.27, { ...SMACK_DOWN, py: -0.43 }, { py: -0.035, pz: 0.03, rx: 0.15 }],
    [0.42, { ...RELAX, py: -0.1, rx: -0.1, wx: 0.2 }, { py: -0.01 }, E_OUT],
  ], [{ t: 0.15, dip: 0.55, kick: 0.15, flare: 1 }]),
  // Earth charged: raise the fist and hammer it into the ground (punch-cast).
  pound: G(0.8, [
    [0.08, { ...FIST, py: 0.11, pz: 0.07, rx: 0.95, wx: 0.25 }, { py: -0.02, pz: 0.04, rx: 0.2 }, E_OUT],
    [0.19, { ...FIST, px: -0.04, py: -0.45, pz: -0.12, rx: -1.25, wx: -0.15, rz: 0.25 }, { py: -0.05, pz: 0.04, rx: 0.25 }, E_IN],
    [0.36, { ...FIST, px: -0.04, py: -0.43, pz: -0.12, rx: -1.2, wx: -0.15, rz: 0.25 }, { py: -0.045, pz: 0.04, rx: 0.25 }],
    [0.55, { ...RELAX, py: -0.08, rx: -0.2 }, { py: -0.01 }, E_OUT],
  ], [{ t: 0.19, dip: 0.9, kick: 0.25, flare: 1.4 }]),
  // C slam: both palms hit the ground as you land.
  slam: G(0.7, [
    [0.05, { ...SPLAY, py: 0.06, pz: 0.03, rx: 0.3, wx: 0.5 }, { ...SPLAY, py: 0.06, pz: 0.03, rx: 0.3, wx: 0.5 }, E_OUT],
    [0.13, SMACK_DOWN, SMACK_DOWN, E_IN],
    [0.3, { ...SMACK_DOWN, py: -0.42 }, { ...SMACK_DOWN, py: -0.42 }],
    [0.48, { ...RELAX, py: -0.1, rx: -0.1 }, { ...RELAX, py: -0.1, rx: -0.1 }, E_OUT],
  ], [{ t: 0.13, dip: 1.1, kick: 0.3, flare: 1.2, both: true }]),
  // Earth technique: scoop under the ground, palms up, and heave the boulder up.
  lift: G(1.0, [
    [0.12, { ...CUP, px: 0.03, py: -0.13, pz: -0.02, rx: -0.15, rz: -2.25 }, { ...CUP, px: 0.03, py: -0.13, pz: -0.02, rx: -0.15, rz: -2.25 }, E_OUT],
    [0.4, { ...CLAW, cl: 0.4, px: -0.02, py: 0.09, pz: -0.08, rx: 0.35, rz: -2.4 }, { ...CLAW, cl: 0.4, px: -0.02, py: 0.09, pz: -0.08, rx: 0.35, rz: -2.4 }, E_IN],
    [0.62, { ...OPEN, px: -0.02, py: 0.1, pz: -0.07, rx: 0.4, rz: -2.4 }, { ...OPEN, px: -0.02, py: 0.1, pz: -0.07, rx: 0.4, rz: -2.4 }],
  ], [{ t: 0.4, dip: -0.35, kick: 0.1, flare: 1, both: true }]),
  // Earth Stone Step / Air leaps: both hands sweep up, palms lifting you.
  heave: G(0.72, [
    [0.09, { ...CUP, py: -0.11, pz: 0.0, rx: -0.25, rz: -2.35 }, { ...CUP, py: -0.11, pz: 0.0, rx: -0.25, rz: -2.35 }, E_OUT],
    [0.23, { ...OPEN, px: -0.02, py: 0.15, pz: -0.06, rx: 0.85, rz: -2.55 }, { ...OPEN, px: -0.02, py: 0.15, pz: -0.06, rx: 0.85, rz: -2.55 }, E_IN],
    [0.38, { ...SPLAY, px: -0.01, py: 0.19, pz: -0.05, rx: 1.0, rz: -2.6 }, { ...SPLAY, px: -0.01, py: 0.19, pz: -0.05, rx: 1.0, rz: -2.6 }],
  ], [{ t: 0.23, dip: -0.5, kick: 0.1, flare: 1, both: true }]),
  // Fire dash: both arms thrown back like jets.
  dash: G(0.62, [
    [0.06, { ...FIST, pz: 0.04, py: 0.02, wx: -0.2 }, { ...FIST, pz: 0.04, py: 0.02, wx: -0.2 }, E_OUT],
    [0.15, { ...SPLAY, px: 0.08, py: -0.3, pz: 0.12, rx: -1.35, wx: -0.5 }, { ...SPLAY, px: 0.08, py: -0.3, pz: 0.12, rx: -1.35, wx: -0.5 }, E_IN],
    [0.36, { ...OPEN, px: 0.08, py: -0.28, pz: 0.1, rx: -1.3, wx: -0.5 }, { ...OPEN, px: 0.08, py: -0.28, pz: 0.1, rx: -1.3, wx: -0.5 }],
  ], [{ t: 0.15, dip: 0.3, kick: -0.4, flare: 1.3, both: true }]),
  // Lightning blink: a snap of both hands forward, fingers flaring.
  blink: G(0.42, [
    [0.05, { ...CLAW, pz: 0.04 }, { ...CLAW, pz: 0.04 }, E_OUT],
    [0.12, { ...SPLAY, px: -0.05, pz: -0.12, wx: 0.8 }, { ...SPLAY, px: -0.05, pz: -0.12, wx: 0.8 }, E_IN],
  ], [{ t: 0.12, kick: 0.3, flare: 1.3, both: true }]),
  // Lightning Arc: point and fire from the fingertip, with a sharp recoil.
  snap: G(0.34, [
    [0.045, { ...POINT, pz: 0.03, rx: 0.12, wx: 0.3 }, null, E_OUT],
    [0.09, { ...POINT, px: -0.045, py: 0.01, pz: -0.09, rx: 0.05, ry: 0.1, wx: -0.05 }, null, E_IN],
    [0.18, { ...POINT, px: -0.03, py: 0.02, pz: -0.05, rx: 0.22, ry: 0.08, wx: 0.25 }, null, E_OUT],
  ], [{ t: 0.09, kick: 0.2, flare: 1 }]),
  // Lightning Rod: overhand throw.
  throw: G(0.72, [
    [0.14, { ...FIST, px: -0.01, py: 0.1, pz: 0.06, rx: 0.8, rz: -0.2, wx: 0.45 }, { py: 0.02, pz: -0.06, rx: 0.2 }, E_OUT],
    [0.25, { ...OPEN, px: -0.08, py: 0.0, pz: -0.16, rx: -0.35, ry: 0.3, wx: -0.6 }, { py: -0.02, pz: 0.05 }, E_IN],
    [0.4, { ...RELAX, px: -0.12, py: -0.1, pz: -0.08, rx: -0.7, wx: -0.7 }, { py: -0.02, pz: 0.03 }, E_OUT],
  ], [{ t: 0.25, kick: 0.35, flare: 1.2 }]),
  // Air Cutter: an open-hand horizontal swipe across the view.
  swipe: G(0.5, [
    [0.07, { ...FLAT, px: 0.08, py: 0.025, pz: 0.04, ry: -0.4, rz: -1.15, wx: 0.25 }, null, E_OUT],
    [0.16, { ...FLAT, px: -0.17, py: 0.0, pz: -0.1, ry: 0.55, rz: -1.2, wx: -0.25 }, null, E_IN],
    [0.29, { ...RELAX, px: -0.22, py: -0.04, pz: -0.04, ry: 0.85, rz: -1.1, wx: -0.3 }, null, E_OUT],
  ], [{ t: 0.16, kick: 0.2, flare: 1 }]),
  // Air Cyclone: stir a circle, then push it out.
  cyclone: G(0.9, [
    [0.1, { ...OPEN, px: 0.06, py: 0.0, pz: -0.05, rz: 0.3, wx: 0.3 }, { py: 0.02, pz: -0.03 }],
    [0.2, { ...OPEN, px: 0.0, py: 0.06, pz: -0.09, rz: 0.3, wx: 0.3 }, null],
    [0.3, { ...OPEN, px: -0.07, py: 0.0, pz: -0.11, rz: 0.3, wx: 0.3 }, { py: 0.01, pz: -0.02 }],
    [0.4, { ...OPEN, px: 0.0, py: -0.05, pz: -0.09, rz: 0.3, wx: 0.3 }, null],
    [0.52, { ...SPLAY, px: -0.03, py: 0.02, pz: -0.18, rx: 0.15, rz: 0.2, wx: 1.1 }, { pz: 0.03 }, E_IN],
  ], [{ t: 0.52, kick: 0.5, flare: 1.4 }]),
  // Water Current: both hands roll through a wave, the left trailing the right.
  wave: G(0.85, [
    [0.12, { ...RELAX, py: -0.06, pz: 0.04, rx: -0.2, wx: -0.6 }, { ...RELAX, py: 0.04, pz: -0.04, wx: 0.3 }, E_OUT],
    [0.28, { ...OPEN, py: 0.06, pz: -0.1, rx: 0.2, wx: 0.5 }, { ...RELAX, py: -0.06, pz: 0.04, rx: -0.2, wx: -0.6 }],
    [0.44, { ...OPEN, py: 0.02, pz: -0.16, wx: 0.85 }, { ...OPEN, py: 0.06, pz: -0.1, rx: 0.2, wx: 0.5 }],
    [0.58, null, { ...OPEN, py: 0.02, pz: -0.15, wx: 0.85 }],
  ], [{ t: 0.28, kick: 0.25, flare: 1.2 }]),
  // Lightning tether: a tense clawed grip pulled back.
  claw: G(0.6, [
    [0.06, { ...SPLAY, pz: -0.05, wx: 0.5 }, null, E_OUT],
    [0.16, { ...CLAW, pz: -0.03, rx: 0.15, wx: 0.6 }, null, E_IN],
  ], [{ t: 0.06, kick: 0.15, flare: 1.4 }]),
  // Ultimate: pull both hands in, gather, then release forward.
  ult: G(1.4, [
    [0.18, { ...CLAW, px: -0.1, py: 0.03, pz: 0.05, ry: 0.5, rz: -1.45, wx: 0.2 }, { ...CLAW, px: -0.1, py: 0.03, pz: 0.05, ry: 0.5, rz: -1.45, wx: 0.2 }, E_OUT],
    [0.3, { ...CLAW, cl: 1.3, px: -0.115, py: 0.05, pz: 0.07, ry: 0.55, rz: -1.55, wx: 0.25 }, { ...CLAW, cl: 1.3, px: -0.115, py: 0.05, pz: 0.07, ry: 0.55, rz: -1.55, wx: 0.25 }],
    [0.4, { ...SPLAY, px: -0.06, py: 0.07, pz: -0.13, rx: 0.2, ry: 0.2, rz: -0.3, wx: 1.0 }, { ...SPLAY, px: -0.06, py: 0.07, pz: -0.13, rx: 0.2, ry: 0.2, rz: -0.3, wx: 1.0 }, E_IN],
    [0.8, { ...OPEN, px: -0.06, py: 0.065, pz: -0.12, rx: 0.2, ry: 0.2, rz: -0.3, wx: 0.95 }, { ...OPEN, px: -0.06, py: 0.065, pz: -0.12, rx: 0.2, ry: 0.2, rz: -0.3, wx: 0.95 }],
  ], [{ t: 0.4, dip: -0.3, kick: 1.0, flare: 2.5, both: true }]),
  // Earth ultimate: three chained ground pounds.
  ultEarth: G(1.6, [
    [0.16, { ...FIST, py: 0.16, pz: 0.06, rx: 1.0 }, { ...FIST, py: 0.16, pz: 0.06, rx: 1.0 }, E_OUT],
    [0.27, { ...FIST, py: -0.43, pz: -0.12, rx: -1.2, rz: 0.25 }, { ...FIST, py: -0.43, pz: -0.12, rx: -1.2, rz: 0.25 }, E_IN],
    [0.5, { ...FIST, py: 0.12, pz: 0.05, rx: 0.9 }, { ...FIST, py: 0.12, pz: 0.05, rx: 0.9 }, E_OUT],
    [0.61, { ...FIST, py: -0.43, pz: -0.12, rx: -1.2, rz: 0.25 }, { ...FIST, py: -0.43, pz: -0.12, rx: -1.2, rz: 0.25 }, E_IN],
    [0.84, { ...FIST, py: 0.14, pz: 0.05, rx: 0.95 }, { ...FIST, py: 0.14, pz: 0.05, rx: 0.95 }, E_OUT],
    [0.95, SMACK_DOWN, SMACK_DOWN, E_IN],
    [1.15, SMACK_DOWN, SMACK_DOWN],
  ], [{ t: 0.27, dip: 0.8, kick: 0.2, flare: 1.2, both: true }, { t: 0.61, dip: 0.9, kick: 0.2, flare: 1.2, both: true }, { t: 0.95, dip: 1.3, kick: 0.3, flare: 2, both: true }]),
};

/** Which gesture each element plays for each kind of cast. */
const CAST: Record<El, Record<'basic' | 'tech' | 'move' | 'ult', string>> = {
  [El.Fire]: { basic: 'flick', tech: 'push', move: 'dash', ult: 'ult' },
  [El.Water]: { basic: 'lash', tech: 'wave', move: 'none', ult: 'ult' },
  [El.Earth]: { basic: 'smack', tech: 'lift', move: 'heave', ult: 'ultEarth' },
  [El.Lightning]: { basic: 'snap', tech: 'throw', move: 'blink', ult: 'ult' },
  [El.Air]: { basic: 'swipe', tech: 'cyclone', move: 'heave', ult: 'ult' },
};
/** Gestures that alternate hands on repeated use. */
const ALTERNATE = new Set(['flick', 'lash', 'swipe']);

// ---------------------------------------------------------------- geometry

/** Rounded, tapered segment from z=0 to z=-len (radius r0 at the base, r1 at the tip): a stretched sphere, so normals stay clean. */
function segment(r0: number, r1: number, len: number, radial = 10, rings = 8): THREE.BufferGeometry {
  const g = new THREE.SphereGeometry(1, radial, rings);
  const p = g.attributes.position as THREE.BufferAttribute, nrm = g.attributes.normal as THREE.BufferAttribute;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    const r = y >= 0 ? r1 : r0;
    p.setXYZ(i, x * r, (y >= 0 ? len : 0) + y * r, z * r);
    // tilt the side normals a little for the taper
    const ny = nrm.getY(i) + (r0 - r1) / len * Math.sqrt(Math.max(0, 1 - nrm.getY(i) ** 2));
    nrm.setY(i, ny);
  }
  g.normalizeNormals();
  g.rotateX(-Math.PI / 2);
  return g;
}

/** Lathe from (radius, z) pairs, along -Z from the origin. */
function lathe(prof: [number, number][], radial: number, sx = 1): THREE.BufferGeometry {
  const g = new THREE.LatheGeometry(prof.map(([r, z]) => new THREE.Vector2(r, z)), radial);
  g.rotateX(Math.PI / 2); // +Y profile axis -> +Z (forearm runs back toward the elbow)
  g.scale(sx, 1, 1);
  g.computeVertexNormals();
  return g;
}

/** Superellipsoid (rounded box) used for the palm and the glove. Wrist at z=0, knuckles at z=-l. */
function palmGeo(w: number, h: number, l: number, taper: number, arch: number, slant: number): THREE.BufferGeometry {
  const g = new THREE.SphereGeometry(1, 22, 14);
  const p = g.attributes.position as THREE.BufferAttribute;
  const e = 0.58; // squareness
  for (let i = 0; i < p.count; i++) {
    let x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    x = Math.sign(x) * Math.pow(Math.abs(x), e); y = Math.sign(y) * Math.pow(Math.abs(y), 0.7); z = Math.sign(z) * Math.pow(Math.abs(z), e);
    const t = (1 - z) / 2; // 0 wrist .. 1 knuckles (z=-1 maps to knuckles)
    let X = x * w / 2 * (1 - taper + taper * t);
    let Y = y * h / 2;
    if (Y > 0) Y += arch * (1 - x * x); else Y -= arch * 0.25 * (1 - x * x) * Math.sin(Math.PI * t);
    let Z = -t * l;
    Z += X * slant * t; // knuckle line slants back toward the little finger
    p.setXYZ(i, X, Y, Z);
  }
  g.computeVertexNormals();
  return g;
}

function teardrop(): THREE.BufferGeometry {
  const g = new THREE.SphereGeometry(1, 12, 10);
  const p = g.attributes.position as THREE.BufferAttribute;
  for (let i = 0; i < p.count; i++) {
    const y = p.getY(i), k = y > 0 ? Math.pow(1 - y, 0.9) * 0.95 + 0.05 : 1;
    p.setXYZ(i, p.getX(i) * k, y > 0 ? y * 1.6 : y, p.getZ(i) * k);
  }
  g.computeVertexNormals();
  return g;
}

// ---------------------------------------------------------------- materials

const fresnel = (p: number) => pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), p);

function skinMaterial(): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.62, metalness: 0 });
  // warm base, a soft back-lit rim (reads like subsurface) and gently brighter tops: clean stylized skin
  const rim = fresnel(2.4);
  m.colorNode = mix(color(0xd89a78), color(0xf2c4a2), clamp(normalView.y.mul(0.5).add(0.55), 0, 1));
  m.emissiveNode = mix(color(0x000000), color(0xff7a55), rim.mul(0.35)).add(color(0x4a2418).mul(0.25));
  return m;
}

function clothMaterial(tint: ReturnType<typeof vec3>): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.85, metalness: 0 });
  const rim = fresnel(2.0);
  m.colorNode = mix(tint.mul(0.55), tint, clamp(normalView.y.mul(0.5).add(0.6), 0, 1));
  m.emissiveNode = tint.mul(rim.mul(0.35));
  return m;
}

// ---------------------------------------------------------------- the rig

interface Finger { mcp: THREE.Group; pip: THREE.Group; dip: THREE.Group; splay: number; tip: THREE.Object3D }
interface Hand {
  side: THREE.Group;   // mirror space (scale.x = -1 for the left)
  root: THREE.Group;   // wrist position, forearm orientation
  wrist: THREE.Group;
  fingers: Finger[];
  cmc: THREE.Group; tmcp: THREE.Group; tip: THREE.Group; ttip: THREE.Object3D;
  palm: THREE.Object3D;  // spell anchor in front of the palm
  x: Float32Array; v: Float32Array; target: Float32Array; base: Float32Array; start: Float32Array;
  g: Gesture | null; gt: number; main: boolean;
  flare: number; drag: number; stiff: number;
  glow: THREE.Mesh;
}

// spring constants per channel group: arm translation, rotations, fingers
const K = new Float32Array(N), C = new Float32Array(N);
for (let i = 0; i < N; i++) {
  const [k, z] = i < 3 ? [230, 0.62] : i < 8 ? [300, 0.6] : [620, 0.78];
  K[i] = k; C[i] = 2 * z * Math.sqrt(k);
}

export class ViewModel {
  readonly group = new THREE.Group();
  /** Global motion layer: bob, look lag, landing dip, impact kicks. */
  private rig = new THREE.Group();
  private hands: [Hand, Hand];
  private el: El;
  private camera: THREE.PerspectiveCamera;
  private t = 0;
  /** 0 = frozen (debug/screenshots), 1 = real time. */
  timeScale = 1;
  private side = 1;
  private chargeLvl = 0;
  private surf = 0; private surfTarget = 0; private carve = 0; private steer = 0; private wind = 0;
  /** state blend springs: surf, steer, wind-up (value, velocity pairs) */
  private st = new Float32Array(6);
  private moving = 0; private bob = 0;
  private grounded = true; private airT = 0;
  // rig springs: px py pz rx ry rz
  private rx = new Float32Array(6); private rv = new Float32Array(6);
  private prevYaw = NaN; private prevPitch = 0;
  private out = new THREE.Vector3();
  private tmp = new THREE.Vector3();
  private tmp2 = new THREE.Vector3();
  private cur = new Float32Array(N);
  private style!: { r: Float32Array; l: Float32Array };
  private ultGlow: THREE.Mesh;
  private ultT = -1;
  // per-element palm magic
  private flame: THREE.Group;
  private waterOrb: THREE.Group;
  private pebbles: THREE.Group;
  private winds: THREE.Group;
  private arcs: THREE.LineSegments;
  private arcPos: Float32Array;
  private arcT = 0;
  private streamR: THREE.Mesh; private streamL: THREE.Mesh;
  private tint = uniform(new THREE.Color());
  private glowU = uniform(new THREE.Color());
  private sleeveMat: THREE.MeshStandardNodeMaterial;
  /** Debug: overrides the right hand's wrist position/rotation so the hand can be inspected up close. */
  inspect: { p: [number, number, number]; r: [number, number, number] } | null = null;

  constructor(camera: THREE.Camera, el: El) {
    this.camera = camera as THREE.PerspectiveCamera;
    this.el = el;
    const skin = skinMaterial();
    const nail = new THREE.MeshStandardNodeMaterial({ color: 0xf6d6c6, roughness: 0.35 });
    this.sleeveMat = clothMaterial(this.tint as unknown as ReturnType<typeof vec3>);
    const leather = new THREE.MeshStandardNodeMaterial({ roughness: 0.55, metalness: 0.25 });
    leather.colorNode = mix(color(0x2a2026), color(0x54423f), clamp(normalView.y.mul(0.5).add(0.5), 0, 1));
    leather.emissiveNode = color(0x6d6280).mul(fresnel(2.5).mul(0.35));
    const trim = new THREE.MeshStandardNodeMaterial({ color: 0xd8b56a, roughness: 0.3, metalness: 0.85 });
    const glowMat = new THREE.MeshBasicNodeMaterial();
    const glowN = this.glowU as unknown as ReturnType<typeof vec3>;
    glowMat.colorNode = glowN.mul(0.45);
    const softGlow = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    softGlow.colorNode = glowN.mul(0.22);
    softGlow.opacityNode = pow(abs(dot(normalView, positionView.normalize().negate())), 2.2);

    // shared geometry (one hand is built twice, the left is mirrored by its parent)
    const geo = {
      palm: palmGeo(0.086, 0.032, 0.094, 0.14, 0.008, 0.16),
      fore: lathe([[0.0, -0.01], [0.022, -0.006], [0.026, 0.02], [0.031, 0.09], [0.037, 0.2], [0.04, 0.3], [0.04, 0.46]], 16, 1.22),
      bracer: lathe([[0.029, 0.022], [0.032, 0.026], [0.0325, 0.032], [0.0345, 0.036], [0.0372, 0.088], [0.0388, 0.1], [0.0382, 0.106], [0.035, 0.108]], 18, 1.22),
      inlay: lathe([[0.036, 0.06], [0.0378, 0.062], [0.038, 0.066], [0.0362, 0.068]], 18, 1.22),
      trim: lathe([[0.0335, 0.036], [0.0356, 0.038], [0.0356, 0.043], [0.0338, 0.045]], 18, 1.22),
      sleeve: lathe([[0.03, 0.1], [0.042, 0.105], [0.046, 0.13], [0.05, 0.3], [0.05, 0.46]], 16, 1.2),
      cuff: lathe([[0.042, 0.1], [0.0468, 0.104], [0.0472, 0.114], [0.043, 0.118]], 16, 1.2),
      nail: new THREE.SphereGeometry(1, 8, 5),
      glow: new THREE.IcosahedronGeometry(1, 2),
    };
    const fingerSpec: { x: number; y: number; z: number; lens: [number, number, number]; r: number; splay: number }[] = [
      { x: -0.0295, y: 0.003, z: -0.088, lens: [0.043, 0.026, 0.021], r: 0.0104, splay: 0.16 },
      { x: -0.0098, y: 0.004, z: -0.094, lens: [0.047, 0.029, 0.022], r: 0.0108, splay: 0.04 },
      { x: 0.0102, y: 0.003, z: -0.09, lens: [0.044, 0.027, 0.021], r: 0.0103, splay: -0.07 },
      { x: 0.0295, y: 0.0, z: -0.081, lens: [0.034, 0.021, 0.018], r: 0.0092, splay: -0.18 },
    ];
    const segCache = new Map<string, THREE.BufferGeometry>();
    const seg = (r0: number, r1: number, len: number) => {
      const key = `${r0.toFixed(4)}_${r1.toFixed(4)}_${len.toFixed(4)}`;
      let g = segCache.get(key);
      if (!g) { g = segment(r0, r1, len); segCache.set(key, g); }
      return g;
    };

    const makeHand = (left: boolean): Hand => {
      const side = new THREE.Group();
      if (left) side.scale.x = -1;
      const root = new THREE.Group(); root.rotation.order = 'YXZ';
      side.add(root);
      root.add(new THREE.Mesh(geo.fore, skin), new THREE.Mesh(geo.bracer, leather), new THREE.Mesh(geo.inlay, glowMat), new THREE.Mesh(geo.trim, trim));
      root.add(new THREE.Mesh(geo.sleeve, this.sleeveMat), new THREE.Mesh(geo.cuff, leather));
      const wrist = new THREE.Group(); wrist.rotation.order = 'XYZ';
      root.add(wrist);
      const palm = new THREE.Mesh(geo.palm, skin); palm.position.y = 0.002;
      const glove = new THREE.Mesh(geo.palm, leather); glove.position.set(0, 0.001, 0.003); glove.scale.set(1.045, 1.16, 0.4);
      wrist.add(palm, glove);
      const fingers: Finger[] = [];
      for (const f of fingerSpec) {
        const mcp = new THREE.Group(); mcp.position.set(f.x, f.y, f.z + 0.008);
        const r = f.r;
        mcp.add(new THREE.Mesh(seg(r * 1.04, r * 0.96, f.lens[0]), skin));
        const pip = new THREE.Group(); pip.position.z = -f.lens[0]; mcp.add(pip);
        pip.add(new THREE.Mesh(seg(r * 0.95, r * 0.88, f.lens[1]), skin));
        const dip = new THREE.Group(); dip.position.z = -f.lens[1]; pip.add(dip);
        dip.add(new THREE.Mesh(seg(r * 0.87, r * 0.8, f.lens[2] - r * 0.5), skin));
        const n = new THREE.Mesh(geo.nail, nail); n.scale.set(r * 0.62, r * 0.22, r * 0.8); n.position.set(0, r * 0.66, -f.lens[2] * 0.62); n.rotation.x = 0.12;
        dip.add(n);
        const tip = new THREE.Object3D(); tip.position.z = -f.lens[2]; dip.add(tip);
        wrist.add(mcp);
        fingers.push({ mcp, pip, dip, splay: f.splay, tip });
      }
      // thumb: a fleshy metacarpal (the thenar pad) then two phalanges
      const cmc = new THREE.Group(); cmc.rotation.order = 'YXZ'; cmc.position.set(-0.03, -0.007, -0.016);
      cmc.add(new THREE.Mesh(seg(0.0165, 0.0128, 0.04), skin));
      const tmcp = new THREE.Group(); tmcp.position.z = -0.04; cmc.add(tmcp);
      tmcp.add(new THREE.Mesh(seg(0.0122, 0.0112, 0.03), skin));
      const tip = new THREE.Group(); tip.position.z = -0.03; tmcp.add(tip);
      tip.add(new THREE.Mesh(seg(0.011, 0.0094, 0.02), skin));
      const tn = new THREE.Mesh(geo.nail, nail); tn.scale.set(0.0072, 0.0026, 0.009); tn.position.set(0, 0.0078, -0.016); tn.rotation.x = 0.1;
      tip.add(tn);
      const ttip = new THREE.Object3D(); ttip.position.z = -0.027; tip.add(ttip);
      wrist.add(cmc);
      const anchor = new THREE.Object3D(); anchor.position.set(0, -0.045, -0.06); wrist.add(anchor);
      const glow = new THREE.Mesh(geo.glow, softGlow); glow.scale.setScalar(0.001); anchor.add(glow);
      this.rig.add(side);
      return {
        side, root, wrist, fingers, cmc, tmcp, tip, ttip, palm: anchor,
        x: new Float32Array(N), v: new Float32Array(N), target: new Float32Array(N), base: new Float32Array(N), start: new Float32Array(N),
        g: null, gt: 0, main: true, flare: 0, drag: 0, stiff: 0, glow,
      };
    };
    this.hands = [makeHand(false), makeHand(true)];

    // ---- palm magic, one set per element (toggled by setElement)
    const flameMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    {
      const h = positionLocal.y.mul(0.32).add(0.35);
      const n = mx_noise_float(vec3(positionLocal.x.mul(3), positionLocal.y.mul(2).sub(time.mul(7)), positionLocal.z.mul(3))).mul(0.5).add(0.5);
      const fr = fresnel(1.4);
      flameMat.colorNode = mix(mix(color(0xfff1b0), color(0xffa024), smoothstep(0.0, 0.6, fr.add(h.mul(0.5)))), color(0xe8380c), smoothstep(0.5, 1.0, fr.add(h.mul(0.6)))).mul(2.2);
      flameMat.opacityNode = clamp(smoothstep(0.1, 0.45, n.sub(h.mul(0.6)).add(0.55)).mul(float(1).sub(fr.mul(0.55))), 0, 1);
    }
    const td = teardrop();
    this.flame = new THREE.Group();
    for (const [s, y, sp] of [[1, 0, 0], [0.62, 0.004, 1], [0.45, -0.002, 2]] as const) {
      const m = new THREE.Mesh(td, flameMat); m.scale.set(0.017 * s, 0.022 * s, 0.017 * s); m.position.y = y; m.userData.sp = sp; this.flame.add(m);
    }
    const wm = waterMaterial({ opacity: 0.92, flow: 3, scale: 9, foam: 0.6 });
    this.waterOrb = new THREE.Group();
    const wb = new THREE.Mesh(new THREE.IcosahedronGeometry(0.016, 3), wm); this.waterOrb.add(wb);
    for (let i = 0; i < 2; i++) { const r = new THREE.Mesh(new THREE.TorusGeometry(0.028 + i * 0.008, 0.0028, 6, 28), wm); r.rotation.x = 1.2 + i * 0.7; this.waterOrb.add(r); }
    this.pebbles = new THREE.Group();
    const sm = stoneMaterial(0x7d6550, 0xc9a77a, true);
    for (let i = 0; i < 4; i++) { const m = new THREE.Mesh(new THREE.DodecahedronGeometry(0.0065 + (i % 2) * 0.004, 0), sm); this.pebbles.add(m); }
    const windMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending });
    windMat.colorNode = vec3(0.75, 1.15, 1.05);
    windMat.opacityNode = smoothstep(0.2, 0.75, mx_noise_float(vec3(positionLocal.x.mul(60).add(time.mul(9)), positionLocal.y.mul(60), positionLocal.z.mul(60))).mul(0.5).add(0.5)).mul(0.5);
    this.winds = new THREE.Group();
    for (let i = 0; i < 3; i++) { const r = new THREE.Mesh(new THREE.TorusGeometry(0.042 + i * 0.006, 0.0018, 4, 32, Math.PI * 1.3), windMat); r.userData.i = i; this.winds.add(r); }
    // lightning: jagged arcs between fingertips, rebuilt a few times a second
    this.arcPos = new Float32Array(10 * 5 * 2 * 3);
    const ag = new THREE.BufferGeometry(); ag.setAttribute('position', new THREE.BufferAttribute(this.arcPos, 3).setUsage(THREE.DynamicDrawUsage));
    const am = new THREE.LineBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    am.colorNode = vec3(1.6, 1.7, 4.5);
    this.arcs = new THREE.LineSegments(ag, am);
    this.group.add(this.arcs);
    // ultimate: a ball of the element gathered between the palms
    this.ultGlow = new THREE.Mesh(geo.glow, softGlow);
    this.ultGlow.visible = false;
    this.group.add(this.ultGlow);
    // water surf: a stream pours from each palm down into the wave under you
    const sg = new THREE.CylinderGeometry(0.022, 0.1, 1, 12, 6, true);
    sg.translate(0, -0.5, 0);
    const smat = waterMaterial({ opacity: 0.9, flow: 5, scale: 4, foam: 0.7 });
    this.streamR = new THREE.Mesh(sg, smat); this.streamL = new THREE.Mesh(sg, smat);
    this.streamR.visible = this.streamL.visible = false;
    this.group.add(this.streamR, this.streamL);

    this.group.add(this.rig);
    this.group.traverse((o) => { (o as THREE.Mesh).castShadow = false; (o as THREE.Mesh).receiveShadow = false; o.frustumCulled = false; });
    camera.add(this.group);
    this.setElement(el);
    for (const h of this.hands) { h.x.set(h.base); h.target.set(h.base); }
  }

  setVisible(v: boolean): void { this.group.visible = v; }

  /** Pick the idle style, colours and palm magic for an element. */
  setElement(el: El): void {
    this.el = el;
    const info = INFO[el];
    (this.tint.value as THREE.Color).setHex(info.color);
    (this.glowU.value as THREE.Color).setRGB(info.glow[0] * 0.55, info.glow[1] * 0.55, info.glow[2] * 0.55);
    this.style = { r: vec(STYLE[el].r, 0), l: vec(STYLE[el].l, 0) };
    const [hr, hl] = this.hands;
    hr.palm.remove(this.flame, this.waterOrb); hr.wrist.remove(this.pebbles); hr.root.remove(this.winds);
    if (el === El.Fire) hr.palm.add(this.flame);
    if (el === El.Water) hl.palm.add(this.waterOrb);
    if (el === El.Earth) hr.wrist.add(this.pebbles);
    if (el === El.Air) hr.root.add(this.winds);
    this.arcs.visible = el === El.Lightning;
    for (const o of [this.flame, this.waterOrb, this.pebbles, this.winds]) o.traverse((m) => { m.frustumCulled = false; });
  }

  /** Play a named gesture (see GESTURES). `hand` 1 = right, -1 = left; defaults to the right. */
  gesture(name: string, hand = 1): void {
    const g = GESTURES[name];
    if (!g) return;
    const mainH = this.hands[hand > 0 ? 0 : 1], offH = this.hands[hand > 0 ? 1 : 0];
    this.side = hand > 0 ? 1 : -1;
    for (const [h, keys, main] of [[mainH, g.main, true], [offH, g.off, false]] as const) {
      if (!keys) continue;
      h.start.set(h.target); h.g = g; h.gt = 0; h.main = main;
    }
    if (name === 'ult' || name === 'ultEarth') this.ultT = 0;
  }

  /** A cast from the kit: picks the gesture for this element and cast kind. */
  cast(kind: 'basic' | 'tech' | 'move' | 'ult'): void {
    let name = CAST[this.el][kind];
    if (this.el === El.Earth && kind === 'basic' && this.chargeLvl > 0.35) name = 'pound';
    if (this.el === El.Water && kind === 'move' && this.surfTarget > 0) return; // the surf pose takes over
    if (ALTERNATE.has(name)) { this.side = -this.side; this.gesture(name, this.side); } else this.gesture(name, 1);
  }

  // legacy entry points
  fire(alternate: boolean): void { if (alternate) this.cast('basic'); else this.gesture(CAST[this.el].basic, 1); }
  tech(): void { this.cast('tech'); }
  ult(): void { this.cast('ult'); }
  /** Earth: wind up the slam while you hold; Water: steer the stream with an extended hand. */
  setCharge(c: number): void { this.chargeLvl = c; }
  /** Water surf: hands spread low and push down into the wave; they lean into turns. */
  setSurf(on: boolean, carve: number): void { this.surfTarget = on ? 1 : 0; this.carve = carve; }

  update(dtIn: number, speed: number, grounded: boolean): void {
    const dt = Math.min(0.1, dtIn) * this.timeScale;
    this.t += dt;
    const t = this.t;
    const [hr, hl] = this.hands;

    // ---- state blends (springy, so entering a pose overshoots a hair and settles)
    const S = this.st;
    spring1(S, 0, this.surfTarget, 90, 0.8, dt);
    spring1(S, 2, this.el === El.Water && this.chargeLvl > 0.001 && this.surfTarget === 0 ? 1 : 0, 110, 0.75, dt);
    spring1(S, 4, this.el === El.Earth ? Math.min(1, this.chargeLvl * 1.6) : 0, 160, 0.7, dt);
    this.surf = S[0]; this.steer = S[2]; this.wind = S[4];

    // ---- base pose per hand
    for (let hi = 0; hi < 2; hi++) {
      const h = this.hands[hi], b = h.base;
      b.set(hi === 0 ? this.style.r : this.style.l);
      // Earth wind-up: right hand rises, wrist cocked back, palm opening for the slap
      if (this.wind > 0.001) {
        const w = this.wind;
        if (hi === 0) { b[PY] += 0.07 * w; b[PZ] += 0.045 * w; b[RX] += 0.5 * w; b[WX] += 0.55 * w; b[RZ] += 0.25 * w; this.blendShape(b, SPLAY_V, w); }
        else { b[PY] -= 0.02 * w; b[PZ] += 0.03 * w; this.blendShape(b, OPEN_V, w * 0.6); }
      }
      // Water steering: lead hand reaches out and guides, the other hand follows close behind
      if (this.steer > 0.001) {
        const w = this.steer;
        if (hi === 0) { b[PX] -= 0.05 * w; b[PY] += 0.04 * w; b[PZ] -= 0.1 * w; b[RX] += 0.05 * w; b[RZ] += 0.35 * w; b[WX] += 0.25 * w; this.blendShape(b, OPEN_V, w); }
        else { b[PX] -= 0.03 * w; b[PY] += 0.015 * w; b[PZ] -= 0.04 * w; b[RZ] += 0.1 * w; this.blendShape(b, OPEN_V, w * 0.7); }
      }
      // Surf: wide and low, palms pushing the water down, leaning into the carve
      if (this.surf > 0.001) {
        const w = this.surf, cv = this.carve * (hi === 0 ? 1 : -1);
        lerpCh(b, PX, 0.27 + cv * 0.03, w); lerpCh(b, PY, -0.215 - cv * 0.03, w); lerpCh(b, PZ, -0.36, w); lerpCh(b, RX, -0.45, w); lerpCh(b, RY, 0.2, w); lerpCh(b, RZ, -0.2 - cv * 0.25, w); lerpCh(b, WX, 0.6, w); lerpCh(b, WY, 0, w);
        this.blendShape(b, SPLAY_V, w * 0.8);
      }
    }

    // ---- gestures and springs
    for (const h of this.hands) {
      const tg = h.target;
      tg.set(h.base);
      if (h.g) {
        const g = h.g, keys = h.main ? g.main! : g.off!;
        const prev = h.gt;
        h.gt += dt;
        // impact events
        for (const e of g.hits) if (prev < e.t && h.gt >= e.t && (h.main || e.both)) {
          h.flare = Math.max(h.flare, e.flare);
          if (h.main) { this.rv[1] -= e.dip * 1.4; this.rv[3] -= e.dip * 1.1; this.rv[2] -= e.kick * 0.6; this.rv[3] += e.kick * 1.2; this.rv[5] += (Math.random() - 0.5) * e.dip * 1.5; }
        }
        if (h.gt >= g.dur) h.g = null;
        else this.evalGesture(h, keys, h.gt, g.dur, tg);
      }
      // secondary motion: fingers trail a fast wrist (overlapping action)
      h.drag += (h.v[WX] * 0.05 - h.drag) * Math.min(1, dt * 30);
      this.springStep(h, dt);
      h.flare = Math.max(0, h.flare - dt * 3.2);
    }

    // ---- global layers on the rig
    // mouse-look lag: the hands are dragged behind the view and spring back
    const cam = this.camera;
    const yaw = cam.rotation.y, pitch = cam.rotation.x;
    if (!Number.isNaN(this.prevYaw) && dt > 0) {
      let dy = yaw - this.prevYaw; dy -= Math.round(dy / (Math.PI * 2)) * Math.PI * 2;
      const dp = pitch - this.prevPitch;
      const cy = Math.max(-0.2, Math.min(0.2, dy)), cp = Math.max(-0.2, Math.min(0.2, dp));
      this.rx[4] = clampN(this.rx[4] - cy * 0.32, 0.14); this.rx[5] = clampN(this.rx[5] - cy * 0.2, 0.1);
      this.rx[3] = clampN(this.rx[3] - cp * 0.3, 0.12); this.rx[1] = clampN(this.rx[1] - cp * 0.02, 0.02);
    }
    if (dt > 0) { this.prevYaw = yaw; this.prevPitch = pitch; }
    // jump / landing
    if (grounded && !this.grounded && this.airT > 0.12) { const k = Math.min(1, 0.25 + this.airT * 0.6); this.rv[1] -= 0.55 * k; this.rv[3] -= 0.9 * k; }
    if (!grounded && this.grounded) { this.rv[1] -= 0.18; }
    this.airT = grounded ? 0 : this.airT + dt;
    this.grounded = grounded;
    let steps = Math.ceil(dt / (1 / 120));
    const sh = steps ? dt / steps : 0;
    while (steps-- > 0) for (let i = 0; i < 6; i++) {
      const k = i < 3 ? 140 : 120, c = 2 * 0.5 * Math.sqrt(k);
      this.rv[i] += (-k * this.rx[i] - c * this.rv[i]) * sh; this.rx[i] += this.rv[i] * sh;
    }
    // walk bob: a figure-eight with the arms swinging against each other
    const mv = grounded ? Math.min(1, speed / 7) : 0;
    this.moving += (mv - this.moving) * Math.min(1, dt * 8);
    this.bob += dt * Math.min(13, 5 + speed * 0.75);
    const m = this.moving * (1 - this.surf), ph = this.bob;
    const breathe = Math.sin(t * 1.7);
    this.rig.position.set(this.rx[0] + Math.sin(ph) * 0.011 * m, this.rx[1] - Math.abs(Math.cos(ph)) * 0.014 * m + breathe * 0.0035 + (1 - this.moving) * 0.002, this.rx[2] + breathe * 0.002);
    this.rig.rotation.set(this.rx[3] + Math.sin(ph * 2) * 0.012 * m + breathe * 0.008, this.rx[4], this.rx[5] + Math.sin(ph) * 0.02 * m);

    // ---- write the bones
    for (let hi = 0; hi < 2; hi++) this.pose(this.hands[hi], hi, m, ph);
    if (this.inspect) { const r = hr.root; r.position.set(...this.inspect.p); r.rotation.set(...this.inspect.r); }

    // FOV compensation: keep the hands the same size on screen from FOV 60 to 110
    const f = Math.tan((cam.fov * Math.PI) / 360) / Math.tan((76 * Math.PI) / 360);
    const fk = Math.pow(f, 0.85);
    this.group.scale.set(fk, fk, 1);

    this.effects(dt, hr, hl);
  }

  private blendShape(b: Float32Array, shape: Float32Array, w: number): void {
    for (let i = CI; i < N; i++) b[i] += (shape[i] - b[i]) * w;
  }

  /** Evaluate a gesture clip at time u into `out` (transforms as offsets from base, fingers absolute). */
  private evalGesture(h: Hand, keys: { t: number; v: Float32Array; e: number }[], u: number, dur: number, out: Float32Array): void {
    // value of key i on channel c (NaN means "the base pose")
    let i = 0;
    while (i < keys.length && keys[i].t <= u) i++;
    const t0 = i === 0 ? 0 : keys[i - 1].t, t1 = i < keys.length ? keys[i].t : dur;
    let s = Math.min(1, Math.max(0, (u - t0) / Math.max(1e-4, t1 - t0)));
    const e = i < keys.length ? keys[i].e : E_OUT;
    s = e === E_IN ? s * s * s : e === E_OUT ? 1 - (1 - s) * (1 - s) : s * s * (3 - 2 * s);
    const b = h.base;
    for (let c = 0; c < N; c++) {
      const kv0 = i === 0 ? NaN : keys[i - 1].v[c];
      const kv1 = i < keys.length ? keys[i].v[c] : NaN;
      const abs0 = c < 8 ? (Number.isNaN(kv0) ? b[c] : b[c] + kv0) : (Number.isNaN(kv0) ? b[c] : kv0);
      const a = i === 0 ? h.start[c] : abs0;
      const z = c < 8 ? (Number.isNaN(kv1) ? b[c] : b[c] + kv1) : (Number.isNaN(kv1) ? b[c] : kv1);
      out[c] = a + (z - a) * s;
    }
  }

  private springStep(h: Hand, dt: number): void {
    let steps = Math.ceil(dt / (1 / 120));
    const sh = steps ? dt / steps : 0;
    const x = h.x, v = h.v, tg = h.target;
    // gestures get much stiffer springs (crisp action) and relax back to soft ones for the settle
    h.stiff += ((h.g ? 1 : 0) - h.stiff) * Math.min(1, dt * (h.g ? 30 : 4));
    const ka = 1 + h.stiff * 2.2, kf = 1 + h.stiff * 0.8, ca = Math.sqrt(ka), cf = Math.sqrt(kf);
    while (steps-- > 0) for (let i = 0; i < N; i++) {
      const a = i < 8 ? ka : kf, c = i < 8 ? ca : cf;
      v[i] += (K[i] * a * (tg[i] - x[i]) - C[i] * c * v[i]) * sh; x[i] += v[i] * sh;
    }
  }

  /** Drive the bones from the sprung pose plus the per-hand procedural layers. */
  private pose(h: Hand, hi: number, m: number, ph: number): void {
    const x = this.cur; x.set(h.x);
    const t = this.t, sgn = hi === 0 ? 1 : -1, el = this.el;
    // arm swing while walking (hands pump against each other)
    x[PY] += Math.sin(ph + (hi ? Math.PI : 0)) * 0.006 * m;
    x[PZ] += Math.cos(ph + (hi ? Math.PI : 0)) * 0.008 * m;
    // breathing, slightly out of phase per hand
    x[RX] += Math.sin(t * 1.7 + hi * 0.6) * 0.012;
    x[WX] += Math.sin(t * 1.3 + hi * 1.1) * 0.02;
    // surf pump and carve
    if (this.surf > 0.01) { const pump = Math.sin(t * 7 + hi * Math.PI) * 0.018 * this.surf; x[PY] += pump; x[WX] += pump * 2; }
    // Earth wind-up trembles with effort
    if (this.wind > 0.05 && hi === 0) { x[PX] += Math.sin(t * 47) * 0.0018 * this.wind; x[PY] += Math.sin(t * 53 + 1) * 0.0018 * this.wind; }
    // fingers: idle fidget per element and the wrist drag
    const base = FINGER_CH;
    for (let f = 0; f < 4; f++) {
      let d = Math.sin(t * 0.9 + f * 1.3 + hi * 2.1) * 0.035 + h.drag * (0.6 + f * 0.15);
      if (el === El.Water) d += Math.sin(t * 2.4 - f * 0.7 + hi) * 0.09 * (1 - this.surf); // rolling, flowing fingers
      if (el === El.Lightning) d += (Math.sin(t * 31 + f * 2.7) > 0.93 ? 0.12 : 0) + Math.sin(t * 13 + f) * 0.02; // twitches
      if (el === El.Air) d += Math.sin(t * 1.6 + f * 0.5 + hi) * 0.05;
      x[base[f]] += d;
    }
    x[SP] += Math.sin(t * 0.7 + hi) * 0.05;
    if (this.steer > 0.01 && hi === 0) for (let f = 0; f < 4; f++) x[base[f]] += Math.sin(t * 5 - f * 0.9) * 0.12 * this.steer;

    const r = h.root;
    r.position.set(x[PX], x[PY], x[PZ]);
    r.rotation.set(x[RX], x[RY], x[RZ]);
    h.wrist.rotation.set(x[WX], x[WY], 0);
    const spread = x[SP], claw = x[CL];
    for (let f = 0; f < 4; f++) {
      const fg = h.fingers[f], c = x[CI + f];
      fg.mcp.rotation.set(-c * 1.5 + claw * 0.3, fg.splay * (0.35 + spread), 0);
      fg.pip.rotation.x = -Math.max(-0.05, c * 1.75 + claw * 0.85);
      fg.dip.rotation.x = -Math.max(-0.1, c * 1.05 + claw * 0.75);
    }
    const tc = x[TC], ta = x[TA], to = x[TO];
    h.cmc.rotation.set(-0.38 - 0.4 * to + 0.12 * ta, 0.22 + 0.6 * ta - 0.45 * to, 0.95 + 0.35 * to);
    h.tmcp.rotation.set(-tc * 0.55 - to * 0.25, 0, 0);
    h.tip.rotation.set(-tc * 0.8, 0, 0);
    void sgn;
  }

  private effects(dt: number, hr: Hand, hl: Hand): void {
    const t = this.t, el = this.el;
    this.group.updateMatrixWorld(true); // once: anchors below are read in group space
    // casting glow in each palm
    for (const h of this.hands) {
      const g = h.flare;
      h.glow.visible = g > 0.02;
      h.glow.scale.setScalar(0.008 + g * 0.014);
    }
    if (el === El.Fire) {
      const k = 1 + hr.flare * 0.8;
      this.flame.position.set(0, 0.01, 0.0);
      for (const m of this.flame.children) {
        const s = m.userData.sp as number;
        m.position.x = Math.sin(t * 5 + s * 2) * 0.002;
        m.position.z = Math.cos(t * 6 + s) * 0.002;
        m.rotation.z = Math.sin(t * 4 + s) * 0.15;
        const b = s === 0 ? 1 : s === 1 ? 0.62 : 0.45;
        m.scale.set(0.017 * b * k, 0.022 * b * k * (1 + Math.sin(t * 13 + s * 3) * 0.12), 0.017 * b * k);
      }
      // the flame sits in the palm, pointing up in view space
      this.upright(this.flame);
    }
    if (el === El.Water) {
      this.waterOrb.position.set(0, -0.005, 0);
      this.waterOrb.children[0].scale.setScalar(1 + Math.sin(t * 5) * 0.08 + hl.flare * 0.4);
      this.waterOrb.children[1].rotation.z = t * 3; this.waterOrb.children[2].rotation.z = -t * 2.3;
      this.waterOrb.visible = this.surf < 0.5;
    }
    if (el === El.Earth) {
      for (let i = 0; i < this.pebbles.children.length; i++) {
        const p = this.pebbles.children[i], a = t * (1.4 + i * 0.3) + i * 1.7, rr = 0.05 + (i % 2) * 0.012 + this.wind * 0.015;
        p.position.set(Math.cos(a) * rr * 0.9, -0.02 + Math.sin(t * 2 + i) * 0.008 + this.wind * 0.02, -0.055 + Math.sin(a) * rr);
        p.rotation.set(t * (1 + i), t * 0.7, i);
      }
    }
    if (el === El.Air) {
      for (const r of this.winds.children) {
        const i = r.userData.i as number;
        r.position.set(0, 0, 0.06 + i * 0.03);
        r.rotation.set(0, 0, t * (4 + i * 1.5) + i * 2);
        r.scale.setScalar(1 + hr.flare * 0.4);
      }
    }
    if (el === El.Lightning) {
      this.arcT -= dt;
      if (this.arcT <= 0 || hr.flare > 0.5) { this.arcT = 0.05 + Math.random() * 0.06; this.rebuildArcs(hr, hl); }
    }
    // ultimate: the gathered ball between the palms
    if (this.ultT >= 0) {
      this.ultT += dt;
      const u = this.ultT;
      const grow = Math.min(1, u / 0.35), fade = u < 0.4 ? 1 : Math.max(0, 1 - (u - 0.4) / 0.25);
      this.ultGlow.visible = fade > 0.01;
      if (this.ultGlow.visible) {
        this.localOf(hr.palm, this.tmp); this.localOf(hl.palm, this.tmp2);
        this.ultGlow.position.copy(this.tmp).add(this.tmp2).multiplyScalar(0.5);
        this.ultGlow.scale.setScalar((0.01 + grow * 0.045 + Math.sin(u * 40) * 0.003) * (u < 0.4 ? 1 : 1 + (u - 0.4) * 6) * fade);
      }
      if (u > 1) this.ultT = -1;
    } else this.ultGlow.visible = false;
    // surf streams from the palms
    if (this.surf > 0.02) {
      for (let i = 0; i < 2; i++) {
        const st = i ? this.streamL : this.streamR, h = i ? hl : hr, sgn = i ? -1 : 1;
        st.visible = true;
        this.localOf(h.palm, this.tmp);
        st.position.copy(this.tmp);
        st.rotation.set(0.35 + Math.sin(t * 9 + sgn) * 0.05, 0, sgn * 0.12 + this.carve * 0.25);
        const k = this.surf;
        st.scale.set(k * (1 + Math.sin(t * 13 + sgn) * 0.12), 0.9, k);
      }
    } else this.streamR.visible = this.streamL.visible = false;
  }

  /** Counter-rotate an object so it stays upright in view space whatever its parent does. */
  private upright(o: THREE.Object3D): void {
    const p = o.parent!;
    p.getWorldQuaternion(this.q).invert();
    this.group.getWorldQuaternion(this.q2);
    o.quaternion.copy(this.q).multiply(this.q2);
  }
  private q = new THREE.Quaternion();
  private q2 = new THREE.Quaternion();

  /** Position of an anchor in this.group's local space (matrices updated once per frame in effects()). */
  private localOf(o: THREE.Object3D, out: THREE.Vector3): THREE.Vector3 {
    o.getWorldPosition(out);
    return this.group.worldToLocal(out);
  }

  private rebuildArcs(hr: Hand, hl: Hand): void {
    const P = this.arcPos;
    let n = 0;
    const intensity = 0.55 + Math.max(hr.flare, hl.flare) * 0.4;
    for (let a = 0; a < 10; a++) {
      const h = a < 5 ? hr : hl;
      if (Math.random() > intensity) { for (let s = 0; s < 5; s++) { P.fill(0, n, n + 6); n += 6; } continue; }
      const fi = (Math.random() * 5) | 0;
      const from = fi === 4 ? h.ttip : h.fingers[fi].tip;
      const toRand = Math.random();
      const to = toRand < 0.35 ? h.palm : toRand < 0.7 ? h.fingers[(fi + 1) % 4].tip : h.ttip;
      this.localOf(from, this.tmp); this.localOf(to, this.tmp2);
      let px = this.tmp.x, py = this.tmp.y, pz = this.tmp.z;
      const j = 0.008 + Math.random() * 0.006;
      for (let s = 1; s <= 5; s++) {
        const u = s / 5;
        let qx = this.tmp.x + (this.tmp2.x - this.tmp.x) * u, qy = this.tmp.y + (this.tmp2.y - this.tmp.y) * u, qz = this.tmp.z + (this.tmp2.z - this.tmp.z) * u;
        if (s < 5) { qx += (Math.random() - 0.5) * j; qy += (Math.random() - 0.5) * j + 0.004; qz += (Math.random() - 0.5) * j; }
        P[n++] = px; P[n++] = py; P[n++] = pz; P[n++] = qx; P[n++] = qy; P[n++] = qz;
        px = qx; py = qy; pz = qz;
      }
    }
    (this.arcs.geometry.attributes.position as THREE.BufferAttribute).needsUpdate = true;
  }

  /** World position of the hand that is attacking, so shots leave from it. */
  muzzle(): THREE.Vector3 {
    const h = this.hands[this.side > 0 ? 0 : 1];
    h.palm.getWorldPosition(this.out);
    return this.out;
  }
}

const SPLAY_V = vec(SPLAY, 0);
const OPEN_V = vec(OPEN, 0);
const FINGER_CH = [CI, CM, CR, CP];
function clampN(v: number, m: number): number { return v < -m ? -m : v > m ? m : v; }
function lerpCh(b: Float32Array, i: number, v: number, w: number): void { b[i] += (v - b[i]) * w; }
/** Damped spring on a (value, velocity) pair stored at s[i], s[i + 1]; sub-stepped so low frame rates stay stable. */
function spring1(s: Float32Array, i: number, target: number, k: number, z: number, dt: number): void {
  const c = 2 * z * Math.sqrt(k);
  let steps = Math.ceil(dt / (1 / 120));
  const h = steps ? dt / steps : 0;
  while (steps-- > 0) { s[i + 1] += (k * (target - s[i]) - c * s[i + 1]) * h; s[i] += s[i + 1] * h; }
}
