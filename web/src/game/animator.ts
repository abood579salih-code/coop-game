import * as THREE from 'three/webgpu';
import { El } from './elements';

/**
 * Third-person hero animation: one AnimationMixer per hero, driven by hand so every weight and clip time is
 * decided here each frame (no mixer fades, so nothing pops when states change quickly).
 *
 * Layers, bottom to top:
 *  1. Base (full body): locomotion (idle / walk / jog / sprint blended by speed, all on one shared stride
 *     phase so feet never slide), air (jump start -> loop), surf, slide, hover, downed.
 *  2. Upper body (spine, arms, head): casts and held poses, masked so legs keep running underneath.
 *  3. Full-body one-shots: landing, roll, stomp, hit.
 *  4. Procedural, after the mixer: legs turn toward where you move while the spine twists back to the aim
 *     (strafing with forward clips), aim pitch, head look, lean into turns and acceleration, arms out for
 *     balance on the wave and in the air, and the Earth stomp's knee lift.
 *
 * Every clip has two actions (lower body tracks, upper body tracks) that share one clock. Weights in each
 * group always sum to 1, so the bind pose (a T-pose) can never leak in.
 */

export type CastKind = 'basic' | 'tech' | 'move' | 'ult';

/** What the hero is doing this frame. Local heroes read it from the player; remote ones from network state. */
export interface Drive {
  vx: number; vy: number; vz: number;
  grounded: boolean; down: boolean; riding: boolean; carve: number;
  sliding: boolean; gliding: boolean;
  /** Camera look: yaw (0 = looking down -z) and pitch (positive = looking down). */
  aimYaw: number; aimPitch: number;
  /** A held ability (stream, tether, current, gale, charge). */
  holding: boolean;
  /** 0..1 extra glow in the palms from the hero's resource (Fire: heat, white-hot at 1). Optional. */
  hand?: number;
  /** Pulling up onto a ledge (remote heroes: starts the mantle animation on the rising edge). Optional. */
  mantle?: boolean;
}

/** Air floats: how high the hero hovers above its feet (m), lower while sliding. Visual only: gameplay stays at the feet. */
export const AIR_FLOAT = 0.3, AIR_FLOAT_SLIDE = 0.14;

const LOWER = /^(root|DEF-hips|DEF-thigh|DEF-shin|DEF-foot|DEF-toe)/;
const CLIPS = ['Idle_Loop', 'Walk_Loop', 'Jog_Fwd_Loop', 'Sprint_Loop', 'Jump_Start', 'Jump_Loop', 'Jump_Land', 'Roll', 'Crouch_Idle_Loop',
  'Spell_Simple_Enter', 'Spell_Simple_Idle_Loop', 'Spell_Simple_Shoot', 'Punch_Jab', 'Punch_Cross', 'Hit_Chest', 'Death01', 'Push_Loop',
  'Sword_Attack', 'Swim_Idle_Loop'] as const;
type ClipName = typeof CLIPS[number];
/** Mirrored copies (the source clip's other hand). The library's spell clips are left-handed; '~' marks the mirror. */
const MIRRORED: ClipName[] = ['Spell_Simple_Shoot', 'Spell_Simple_Enter', 'Sword_Attack', 'Spell_Simple_Idle_Loop'];

/** Locomotion clips: ground speed at playback rate 1 (m/s), metres per cycle, and the phase where the left foot is furthest forward. */
const STRIDE = {
  walk: { v: 0.93, d: 1.24, off: 0 },
  jog: { v: 5.1, d: 4.68, off: 0.98 },
  sprint: { v: 5.4, d: 3.6, off: 0.85 },
};

interface Slot { name: string; dur: number; lo: THREE.AnimationAction; up: THREE.AnimationAction; t: number; wLo: number; wUp: number }

/** A one-shot: plays a clip (or a frozen pose) with a weight envelope. */
interface Shot {
  slot: Slot; t: number; rate: number; t0: number; t1: number; w: number; fin: number; fout: number;
  full: boolean; legs: number; kind: string;
  /** Seconds the last pose is held after t1. */
  hold?: number;
  /** Casting hand to point at the aim (1 right, -1 left, 0 none) and how strongly. */
  hand?: number;
  /** Seconds before it starts (its weight is 0 until then). */
  delay?: number;
  /** Optional time map (normalised shot time 0..1 -> clip time in seconds). */
  map?: (u: number) => number;
}

/**
 * Cast animation per element and kind. `clip` is always the right-handed version; `alt` the left-handed one
 * used on every other cast. Plays clip time t0..t1 at `rate`, then holds the last pose for `hold` seconds.
 */
interface CastAnim { clip: string; alt?: string; t0: number; t1: number; rate: number; hold?: number; w?: number; stomp?: boolean; full?: boolean; noAim?: boolean }
// a fast reach: the arm sweeps up and out toward the aim, holds a beat, and eases back
const SHOOT: CastAnim = { clip: 'Spell_Simple_Enter~', alt: 'Spell_Simple_Enter', t0: 0.3, t1: 1, rate: 1.6, hold: 0.15 };
const SHOOT_R: CastAnim = { clip: 'Spell_Simple_Enter~', t0: 0.2, t1: 1, rate: 1.3, hold: 0.3 };
const PUNCH: CastAnim = { clip: 'Punch_Cross', alt: 'Punch_Jab', t0: 0.06, t1: 0.62, rate: 1.7 };
const STOMP: CastAnim = { clip: 'Jump_Land', t0: 0, t1: 0, rate: 1, stomp: true };
const CASTS: Record<El, Record<CastKind, CastAnim | null>> = {
  [El.Fire]: { basic: PUNCH, tech: SHOOT_R, move: null, ult: { clip: 'Punch_Cross', t0: 0.05, t1: 0.8, rate: 1.1, full: true } },
  [El.Water]: { basic: SHOOT, tech: SHOOT_R, move: null, ult: SHOOT_R },
  // Earth: tech = stomp (and a second tech cast while its rock hangs = the kick, see cast()); move = the pillar
  // rise (procedural: arms heave the ground up, see doRise)
  [El.Earth]: { basic: { clip: 'Punch_Cross', t0: 0.08, t1: 0.75, rate: 1.4 }, tech: STOMP, move: null, ult: STOMP },
  [El.Lightning]: { basic: { ...SHOOT, rate: 2.6, hold: 0.1 }, tech: { clip: 'Punch_Cross', t0: 0.1, t1: 0.75, rate: 1.4 }, move: null, ult: SHOOT_R },
  [El.Air]: { basic: { clip: 'Sword_Attack', alt: 'Sword_Attack~', t0: 0.12, t1: 0.62, rate: 2.0, noAim: true }, tech: SHOOT_R, move: null, ult: SHOOT_R },
};
/** Held pose per element (while a held ability is active), right-handed. */
const HOLD: Record<El, { clip: string; t?: number }> = {
  [El.Fire]: { clip: 'Push_Loop' },
  [El.Water]: { clip: 'Spell_Simple_Idle_Loop~' },
  [El.Earth]: { clip: 'Punch_Jab', t: 0.02 },
  [El.Lightning]: { clip: 'Spell_Simple_Idle_Loop~' },
  [El.Air]: { clip: 'Push_Loop' },
};

const UP = new THREE.Vector3(0, 1, 0);
const _pq = new THREE.Quaternion(), _r = new THREE.Quaternion();
const _inv = new THREE.Quaternion();
const _right = new THREE.Vector3(), _fwd = new THREE.Vector3();
const _a = new THREE.Vector3(), _s = new THREE.Vector3(), _h = new THREE.Vector3(), _ax = new THREE.Vector3();
const wrap = (a: number) => Math.atan2(Math.sin(a), Math.cos(a));
const clamp = (v: number, a: number, b: number) => (v < a ? a : v > b ? b : v);
const smooth = (t: number) => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
const damp = (cur: number, target: number, rate: number, dt: number) => cur + (target - cur) * (1 - Math.exp(-rate * dt));
const dampAngle = (cur: number, target: number, rate: number, dt: number) => cur + wrap(target - cur) * (1 - Math.exp(-rate * dt));

/** Rotate a bone by `ang` around a world-space axis through its pivot (after the mixer wrote its pose). */
function rotW(b: THREE.Object3D, axis: THREE.Vector3, ang: number): void {
  if (Math.abs(ang) < 1e-5) return;
  b.parent!.getWorldQuaternion(_pq);
  _r.setFromAxisAngle(axis, ang);
  // local' = parentWorld^-1 * R * parentWorld * local
  _inv.copy(_pq).invert();
  b.quaternion.premultiply(_inv.multiply(_r).multiply(_pq));
}

/** Mirror a clip left <-> right (bone names ending in L / R swap; rotations and offsets reflect across the body's mid plane). */
function mirrorClip(c: THREE.AnimationClip): THREE.AnimationClip {
  const tracks = c.tracks.map((t) => {
    const [bone, prop] = t.name.split('.');
    const other = /[LR]$/.test(bone) && bone.startsWith('DEF-') ? bone.slice(0, -1) + (bone.endsWith('L') ? 'R' : 'L') : bone;
    const v = (t.values as Float32Array).slice();
    if (prop === 'quaternion') for (let i = 0; i < v.length; i += 4) { v[i + 1] = -v[i + 1]; v[i + 2] = -v[i + 2]; }
    else if (prop === 'position') for (let i = 0; i < v.length; i += 3) v[i] = -v[i];
    const T = t.constructor as new (n: string, t: ArrayLike<number>, v: ArrayLike<number>) => THREE.KeyframeTrack;
    return new T(`${other}.${prop}`, t.times, v);
  });
  return new THREE.AnimationClip(c.name + '~', c.duration, tracks);
}

export class HeroAnimator {
  /** Yaw group (heading), bank group (lean into turns), pitch group (whole-body pitch around the hips). */
  readonly yawG = new THREE.Group();
  private bankG = new THREE.Group();
  private pitchG = new THREE.Group();
  private mixer: THREE.AnimationMixer;
  private slots = new Map<string, Slot>();
  private list: Slot[] = [];
  private shots: Shot[] = [];
  private b: Record<string, THREE.Object3D> = {};
  /** Bones the procedural layer edits, with their pose as the mixer last wrote it. */
  private saved: [THREE.Object3D, THREE.Quaternion, THREE.Vector3][] = [];

  // state
  private facing = 0;      // body (legs) yaw in camera convention (0 = facing -z)
  private torso = 0;       // smoothed upper-body twist back toward the aim
  private phase = 0;       // shared locomotion stride phase 0..1
  private idleT = 0;
  private airT = 0;
  private wasGrounded = true;
  private prevVy = 0;
  private jumpKick = 0;    // 1 right after a jump; fades (drives Jump_Start)
  private combatT = 0;     // > 0: face the aim (just cast or holding)
  private holdW = 0;
  private side = 1;        // next casting hand: 1 right, -1 left
  private st = { loco: 1, air: 0, surf: 0, slide: 0, hover: 0, down: 0 };
  private loco = { idle: 1, walk: 0, jog: 0, sprint: 0 };
  private speed = 0;
  private prevFacing = 0;
  private bank = 0;
  private lean = 0;
  private wholePitch = 0;
  private prevHs = 0;
  private downT = 0;
  private armsOut = 0;
  private castW = 0;
  /** How much the right / left arm should point at the aim this frame. */
  private aimHand = [0, 0];
  private stance = 0;
  private stomp = { t: 9, power: 1 };
  /** Earth: time since the last RMB stomp (a second tech cast soon after it is the kick), the kick, the pillar rise. */
  private techT = 9;
  private kickUsed = true;
  private kickT = 9;
  private riseT = 9;
  private dip = 0;
  private dipV = 0;
  private aimYaw = 0; private aimPitch = 0;
  /** Mantle: time since it started, its length, a quick vault or a full pull-up, and the remote edge detector. */
  private mantleT = 9;
  private mantleDur = 0.35;
  private mantleVault = false;
  private wasMantle = false;
  /** Air's float: height, a landing spring on top of it, and the bob clock. */
  private float = AIR_FLOAT;
  private floatOff = 0;
  private floatV = 0;
  private floatT = 0;
  /** 0..1: how much Air's float is showing (0 when downed). heroes.ts scales the wind under the feet by it. */
  get floatAmt(): number { return this.el === El.Air ? this.float / AIR_FLOAT : 0; }
  /** World position of the hand that will cast next (for shots that leave the hand). */
  readonly handR: THREE.Object3D | null;
  readonly handL: THREE.Object3D | null;

  constructor(model: THREE.Object3D, clips: THREE.AnimationClip[], public el: El) {
    this.yawG.add(this.bankG); this.bankG.add(this.pitchG);
    this.pitchG.position.y = 1.0; model.position.y = -1.0;
    this.pitchG.add(model);
    model.rotation.y = Math.PI; // the rig faces +z; heroes face -z at yaw 0
    model.traverse((o) => { if ((o as THREE.Bone).isBone) this.b[o.name] = o; });
    this.handR = this.b['DEF-handR'] ?? null; this.handL = this.b['DEF-handL'] ?? null;
    for (const n of ['DEF-hips', 'DEF-spine001', 'DEF-spine002', 'DEF-spine003', 'DEF-neck', 'DEF-head', 'DEF-thighR', 'DEF-shinR', 'DEF-thighL', 'DEF-shinL', 'DEF-upper_armR', 'DEF-upper_armL']) {
      const bn = this.b[n];
      if (bn) this.saved.push([bn, bn.quaternion.clone(), bn.position.clone()]);
    }
    this.mixer = new THREE.AnimationMixer(model);
    const byName = new Map(clips.map((c) => [c.name, c]));
    const add = (name: string, clip: THREE.AnimationClip) => {
      const lo = new THREE.AnimationClip(name + ':lo', clip.duration, clip.tracks.filter((t) => LOWER.test(t.name)));
      const up = new THREE.AnimationClip(name + ':up', clip.duration, clip.tracks.filter((t) => !LOWER.test(t.name)));
      const mk = (c: THREE.AnimationClip) => { const a = this.mixer.clipAction(c); a.setLoop(THREE.LoopRepeat, Infinity); a.timeScale = 0; a.play(); a.setEffectiveWeight(0); return a; };
      const s: Slot = { name, dur: clip.duration, lo: mk(lo), up: mk(up), t: 0, wLo: 0, wUp: 0 };
      this.slots.set(name, s); this.list.push(s);
    };
    for (const n of CLIPS) { const c = byName.get(n); if (c) add(n, c); }
    for (const n of MIRRORED) { const c = byName.get(n); if (c) add(n + '~', mirrorClip(c)); }
    this.update(0, { vx: 0, vy: 0, vz: 0, grounded: true, down: false, riding: false, carve: 0, sliding: false, gliding: false, aimYaw: 0, aimPitch: 0, holding: false });
  }

  /** Face this yaw right away (spawn, teleport). */
  snapFacing(yaw: number): void { this.facing = yaw; this.prevFacing = yaw; this.torso = 0; }
  get bodyYaw(): number { return this.facing; }

  private slot(n: string): Slot | undefined { return this.slots.get(n); }

  private play(name: string, o: Partial<Omit<Shot, 'slot'>>): Shot | null {
    const slot = this.slot(name);
    if (!slot) return null;
    const s: Shot = { slot, t: 0, rate: 1, t0: 0, t1: slot.dur, w: 1, fin: 0.06, fout: 0.18, full: false, legs: 1, kind: '', ...o };
    if (o.delay) s.t = -o.delay;
    // a new shot of the same layer replaces older ones of the same kind (no stacking of the same move)
    if (s.kind) this.shots = this.shots.filter((q) => q.kind !== s.kind);
    this.shots.push(s);
    return s;
  }

  /** An ability was used (the kit called cast). `charged` = Earth's charged punch. */
  cast(kind: CastKind, charged = false): void {
    let a = CASTS[this.el][kind];
    if (this.el === El.Earth && kind === 'basic' && charged) a = STOMP;
    if (this.el === El.Earth && kind === 'tech') {
      // Earth: a tech cast flagged `charged` is the kick (LMB launching a hovering rock); Avalanche Kick (RMB
      // mid-slide) rips the rock up and kicks it in one motion (no stomp); any other tech cast is the stomp.
      if (charged || this.st.slide > 0.5) { this.techT = 9; this.doKick(); return; }
      this.techT = 0; this.kickUsed = false;
    }
    if (this.el === El.Earth && kind === 'move') { this.doRise(); return; }
    if (!a) return;
    if (kind !== 'move') this.combatT = Math.max(this.combatT, 1.1);
    if (a.stomp) { this.doStomp(kind === 'ult' ? 1.3 : 1); return; }
    let clip = a.clip, hand = 1;
    if (a.alt) { if (this.side < 0) { clip = a.alt; hand = -1; } this.side = -this.side; }
    const len = (a.t1 - a.t0) / a.rate + (a.hold ?? 0);
    const sl = this.slot(clip);
    if (sl) { a = { ...a, t0: a.t0 * sl.dur, t1: a.t1 * sl.dur }; }
    this.play(clip, { t0: a.t0, t1: a.t1, rate: a.rate, hold: a.hold ?? 0, w: a.w ?? 1, fin: Math.min(0.06, len * 0.2), fout: Math.min(0.22, len * 0.45), full: !!a.full, legs: a.full ? 1 : 0, kind: a.full ? 'full' : 'cast', hand: a.noAim ? 0 : hand });
  }

  /** Next cast's hand side (1 right, -1 left) for the muzzle. */
  get castSide(): number {
    const a = CASTS[this.el].basic;
    return a?.alt && this.holdW < 0.5 ? this.side : 1;
  }

  /** Earth stomp: lift the knee, slam the foot down into a wide squat. */
  doStomp(power = 1): void {
    this.stomp = { t: 0, power };
    this.combatT = Math.max(this.combatT, 0.9);
    // base pose: Jump_Land frozen at its arms-out start while the knee lifts, then into its deep crouch on the slam
    const T = 0.62;
    this.play('Jump_Land', { t0: 0, t1: T, rate: 1, w: 1, fin: 0.06, fout: 0.3, full: true, legs: 1, kind: 'full', delay: 0.13,
      map: (u) => { const s = u * T; return s < 0.06 ? 0.1 + s * 3.5 : s < 0.3 ? 0.31 : 0.31 + (s - 0.3) * 0.8; } });
  }

  /**
   * Earth's kick: the right leg chambers back, snaps forward and up through the rock, holds, and settles. Procedural
   * (the clip library has no kick); the stomp crouch fades out under it so the kicking leg is free.
   */
  doKick(): void {
    this.kickUsed = true;
    this.kickT = 0;
    this.combatT = Math.max(this.combatT, 1.0);
    for (const sh of this.shots) {
      if (sh.kind !== 'full') continue;
      const len = (sh.t1 - sh.t0) / sh.rate + (sh.hold ?? 0);
      if (sh.t >= 0) sh.t = Math.max(sh.t, len - sh.fout);
    }
  }

  /** Earth's Pillar Launch: a deep dip, then both arms heave upward as the column lifts you. */
  doRise(): void {
    this.riseT = 0;
    this.dipV -= 1.2;
  }

  /** Ledge grab (player.ts tryMantle): hands on the edge, haul up, knees over. A vault is a quick one-hand hop. */
  mantle(vault: boolean, up: number): void {
    this.mantleT = 0;
    this.mantleVault = vault;
    this.mantleDur = vault ? 0.17 + up * 0.05 : 0.22 + up * 0.055;
    this.dipV -= vault ? 0.2 : 0.5;
  }

  /** Took damage. */
  hit(): void { this.play(Math.random() < 0.5 ? 'Hit_Chest' : 'Hit_Chest', { t0: 0, t1: 0.33, rate: 0.8, w: 1, fin: 0.03, fout: 0.2, kind: 'hit' }); }

  /** Landed from a C slam (everyone): heavy landing; Earth stomps. */
  slam(fall: number): void {
    if (this.el === El.Earth) this.doStomp(1.2);
    else this.land(Math.max(18, fall), true);
  }

  private land(fall: number, heavy = false): void {
    const k = clamp((fall - 4) / 14, 0, 1);
    if (k <= 0.02) { this.dipV -= fall * 0.04; return; }
    const moving = this.speed > 2.5 && !heavy;
    this.dipV -= fall * 0.05;
    if (this.el === El.Air) this.floatV -= Math.min(1.6, fall * 0.06); // the float gives under you, then lifts back
    // full landing crouch when standing; a quick soft version while running (legs keep running)
    this.play('Jump_Land', { t0: 0.02, t1: heavy ? 0.9 : 0.62, rate: heavy ? 1.0 : 1.5, w: (moving ? 0.45 : 0.95) * (0.45 + 0.55 * k), fin: 0.03, fout: 0.22, full: true, legs: moving ? 0.25 : 1, kind: 'full' });
  }

  update(dtIn: number, d: Drive): void {
    const dt = Math.min(0.1, dtIn);
    const hs = Math.hypot(d.vx, d.vz);
    this.speed = damp(this.speed, hs, 14, dt);
    this.aimYaw = d.aimYaw; this.aimPitch = d.aimPitch;
    if (d.holding) this.combatT = Math.max(this.combatT, 0.5);
    this.combatT -= dt;
    this.techT += dt; this.kickT += dt; this.riseT += dt; this.mantleT += dt;
    if (d.mantle && !this.wasMantle && this.mantleT > 0.5) this.mantle(false, 2);
    this.wasMantle = !!d.mantle;
    const aiming = this.combatT > 0 && !d.down;

    // ---- events: takeoff / landing
    if (d.grounded !== this.wasGrounded) {
      if (!d.grounded) { this.airT = 0; this.jumpKick = d.vy > 2 ? 1 : 0; }
      else if (!d.riding) this.land(-this.prevVy);
    } else if (!d.grounded && d.vy > this.prevVy + 4 && d.vy > 4) { this.jumpKick = 1; this.airT = 0; } // air jump
    this.wasGrounded = d.grounded;
    this.prevVy = d.vy;
    if (!d.grounded) this.airT += dt;
    this.jumpKick = Math.max(0, this.jumpKick - dt * 1.6);

    // ---- facing (Spellbreak style): toward the aim while fighting, otherwise toward where you move
    const moveYaw = Math.atan2(-d.vx, -d.vz);
    const moving = hs > 0.8;
    let legYaw = this.facing, reverse = false;
    if (d.riding) {
      legYaw = moving ? moveYaw : this.facing;
    } else if (aiming && !d.down) {
      legYaw = d.aimYaw;
      if (moving && d.grounded) {
        // legs run where you go; past ~110 degrees, run backwards facing the aim instead
        const rel = wrap(moveYaw - d.aimYaw);
        if (Math.abs(rel) <= 1.95) legYaw = d.aimYaw + clamp(rel, -1.6, 1.6);
        else { legYaw = d.aimYaw + wrap(rel - Math.PI); reverse = true; }
      }
    } else if (moving && !d.down) legYaw = moveYaw;
    const turnRate = d.down ? 0 : aiming ? 16 : d.grounded ? 11 : 5;
    this.facing = dampAngle(this.facing, legYaw, turnRate, dt);
    const yawRate = dt > 0 ? wrap(this.facing - this.prevFacing) / dt : 0;
    this.prevFacing = this.facing;
    const twistTarget = aiming ? clamp(wrap(d.aimYaw - this.facing), -1.7, 1.7) : 0;
    this.torso = damp(this.torso, twistTarget, 14, dt);

    // ---- base states
    const air = !d.grounded && !d.riding && !d.down;
    const target = {
      loco: d.grounded && !d.down && !d.sliding ? 1 : 0,
      air: air && !d.gliding ? 1 : 0,
      surf: d.riding && !d.down ? 1 : 0,
      slide: d.sliding && d.grounded && !d.down ? 1 : 0,
      hover: air && d.gliding ? 1 : 0,
      down: d.down ? 1 : 0,
    };
    const rate = d.down ? 6 : air ? 9 : d.riding ? 7 : 12;
    let sum = 0;
    for (const k of Object.keys(target) as (keyof typeof target)[]) { this.st[k] = damp(this.st[k], target[k], rate, dt); sum += this.st[k]; }
    for (const k of Object.keys(this.st) as (keyof typeof target)[]) this.st[k] /= sum || 1;

    // ---- locomotion blend by speed, one shared stride phase (no foot sliding, no phase pops between clips)
    const s = this.speed;
    const tw = { idle: 1 - smooth((s - 0.25) / 0.7), walk: smooth((s - 0.25) / 0.7) * (1 - smooth((s - 2.0) / 1.4)), jog: smooth((s - 2.0) / 1.4) * (1 - smooth((s - 5.0) / 1.3)), sprint: smooth((s - 5.0) / 1.3) };
    const lsum = tw.idle + tw.walk + tw.jog + tw.sprint || 1;
    this.loco = { idle: tw.idle / lsum, walk: tw.walk / lsum, jog: tw.jog / lsum, sprint: tw.sprint / lsum };
    const cyc = this.loco.walk * STRIDE.walk.d + this.loco.jog * STRIDE.jog.d + this.loco.sprint * STRIDE.sprint.d;
    const mw = 1 - this.loco.idle;
    if (mw > 0.001) this.phase = (this.phase + ((reverse ? -1 : 1) * s * dt) / (cyc / mw) + 1) % 1;
    this.idleT += dt;

    // clip clocks
    const set = (n: string, t: number) => { const sl = this.slot(n); if (sl) sl.t = t; };
    const setN = (n: string, u: number) => { const sl = this.slot(n); if (sl) sl.t = (((u % 1) + 1) % 1) * sl.dur; };
    setN('Walk_Loop', this.phase + STRIDE.walk.off);
    setN('Jog_Fwd_Loop', this.phase + STRIDE.jog.off);
    setN('Sprint_Loop', this.phase + STRIDE.sprint.off);
    set('Idle_Loop', this.idleT % (this.slot('Idle_Loop')?.dur ?? 1));
    set('Jump_Start', Math.min(0.26 + (1 - this.jumpKick) * 0.62, 1.2));
    set('Jump_Loop', (this.airT * 0.9) % (this.slot('Jump_Loop')?.dur ?? 1));
    set('Crouch_Idle_Loop', (this.idleT * 0.6) % (this.slot('Crouch_Idle_Loop')?.dur ?? 1));
    set('Swim_Idle_Loop', (this.idleT * 0.9) % (this.slot('Swim_Idle_Loop')?.dur ?? 1));
    if (d.down) this.downT += dt; else this.downT = 0;
    const death = this.slot('Death01');
    if (death) death.t = Math.min(death.dur - 0.02, this.downT * 1.1);
    const hd = HOLD[this.el];
    const hold = this.slot(hd.clip);

    // ---- base weights per slot
    for (const sl of this.list) { sl.wLo = 0; sl.wUp = 0; }
    const W: Record<string, number> = {};
    const addW = (n: string, w: number) => { if (w > 1e-4) W[n] = (W[n] ?? 0) + w; };
    const S = this.st, L = this.loco;
    // Air floats: on the move the legs half-trail (part of the air pose) instead of pounding out a full stride
    const trail = this.el === El.Air && !d.down ? 0.5 * smooth((s - 1.5) / 4) : 0;
    addW('Idle_Loop', S.loco * L.idle);
    addW('Walk_Loop', S.loco * L.walk * (1 - trail));
    addW('Jog_Fwd_Loop', S.loco * L.jog * (1 - trail));
    addW('Sprint_Loop', S.loco * L.sprint * (1 - trail));
    addW('Jump_Loop', S.loco * (1 - L.idle) * trail);
    const js = this.jumpKick > 0 ? smooth(this.jumpKick * 1.6) : 0;
    addW('Jump_Start', S.air * js);
    addW('Jump_Loop', S.air * (1 - js));
    addW('Crouch_Idle_Loop', S.surf * 0.6 + S.slide);
    addW('Idle_Loop', S.surf * 0.4);
    addW('Jump_Loop', S.hover);
    addW('Death01', S.down);

    // ---- upper-body overlay: held pose + casts; full-body one-shots on top
    this.holdW = damp(this.holdW, d.holding && !d.down ? 1 : 0, d.holding ? 14 : 8, dt);
    if (hold) hold.t = hd.t !== undefined ? hd.t : (hold.t + dt) % hold.dur;
    let remUp = 1, remFull = 1, remLegs = 1;
    this.aimHand[0] = 0; this.aimHand[1] = 0;
    const upW: Record<string, number> = {}, fullW: Record<string, number> = {}, legW: Record<string, number> = {};
    for (let i = this.shots.length - 1; i >= 0; i--) {
      const sh = this.shots[i];
      sh.t += dt;
      const len = (sh.t1 - sh.t0) / sh.rate + (sh.hold ?? 0);
      if (sh.t >= len) { this.shots.splice(i, 1); continue; }
      if (sh.t < 0) continue;
      const env = Math.min(smooth(sh.t / Math.max(1e-3, sh.fin)), smooth((len - sh.t) / Math.max(1e-3, sh.fout))) * sh.w * (d.down ? 0 : 1);
      const u = sh.t / len;
      sh.slot.t = sh.map ? sh.map(u) : Math.min(sh.slot.dur - 1e-3, sh.t1, sh.t0 + sh.t * sh.rate);
      const n = sh.slot.name;
      if (sh.full) {
        const w = env * remFull; remFull -= w; fullW[n] = (fullW[n] ?? 0) + w;
        const wl = env * sh.legs * remLegs; remLegs -= wl; legW[n] = (legW[n] ?? 0) + wl;
      } else { const w = env * remUp; remUp -= w; upW[n] = (upW[n] ?? 0) + w; if (sh.hand) { this.aimHand[sh.hand > 0 ? 0 : 1] += w; } }
    }
    if (hold && this.holdW > 1e-3) { const w = this.holdW * remUp; remUp -= w; upW[hold.name] = (upW[hold.name] ?? 0) + w; if (hold.name.endsWith('~')) this.aimHand[0] += w; }
    this.castW = 1 - remUp * remFull;
    // final weights: lower = base * remLegs + legs one-shots; upper = (base * remUp + casts) * remFull + full one-shots
    for (const n in W) { const sl = this.slot(n)!; sl.wLo += W[n] * remLegs; sl.wUp += W[n] * remUp * remFull; }
    for (const n in upW) { const sl = this.slot(n)!; sl.wUp += upW[n] * remFull; }
    for (const n in fullW) { const sl = this.slot(n)!; sl.wUp += fullW[n]; }
    for (const n in legW) { const sl = this.slot(n)!; sl.wLo += legW[n]; }
    for (const sl of this.list) {
      sl.lo.time = sl.t; sl.up.time = sl.t;
      sl.lo.setEffectiveWeight(sl.wLo); sl.up.setEffectiveWeight(sl.wUp);
      sl.lo.enabled = sl.wLo > 1e-4; sl.up.enabled = sl.wUp > 1e-4;
    }
    // The mixer only writes a bone when its blended value changed, so undo last frame's procedural edits first
    // (otherwise they would pile up on bones whose clip pose holds still).
    for (const [b, q, p] of this.saved) { b.quaternion.copy(q); b.position.copy(p); }
    this.mixer.update(0);
    for (const [b, q, p] of this.saved) { q.copy(b.quaternion); p.copy(b.position); }

    // ---- whole-body placement: heading, bank into turns, pitch (lean forward when flying fast)
    this.yawG.rotation.y = this.facing;
    const bankT = d.riding ? d.carve * 0.45 : d.grounded ? clamp(yawRate * this.speed * 0.012, -0.22, 0.22) : clamp(yawRate * 0.05, -0.2, 0.2);
    this.bank = damp(this.bank, d.down ? 0 : bankT, 8, dt);
    this.bankG.rotation.z = this.bank;
    const acc = dt > 0 ? (hs - this.prevHs) / dt : 0;
    this.prevHs = hs;
    const airLean = this.el === El.Air && !reverse ? 0.1 * Math.min(1, this.speed / 8) : 0;
    this.lean = damp(this.lean, d.grounded && !d.down ? clamp(acc * 0.012, -0.12, 0.16) + (reverse ? -0.05 : 0.04) * Math.min(1, this.speed / 7) + airLean : 0, 6, dt);
    const fly = air && hs > 10 ? clamp((hs - 10) / 9, 0, 1) * (d.vy > -6 ? 1 : 0.5) : 0;
    this.wholePitch = damp(this.wholePitch, fly * 1.05 + (d.gliding ? 0.25 * Math.min(1, hs / 8) : 0) + (S.slide > 0.5 ? -0.32 : 0), 6, dt);
    this.pitchG.rotation.x = -this.wholePitch;

    // landing / stomp dip on the hips (spring)
    this.dipV += (-this.dip * 160 - this.dipV * 16) * dt;
    this.dip += this.dipV * dt;
    this.dip = clamp(this.dip, -0.25, 0.08);

    // Air: the whole body floats a little above its feet, bobbing gently; settles to the ground when downed
    if (this.el === El.Air) {
      this.floatT += dt;
      this.float = damp(this.float, d.down ? 0 : S.slide > 0.5 ? AIR_FLOAT_SLIDE : AIR_FLOAT, d.down ? 3 : 6, dt);
      this.floatV += (-this.floatOff * 90 - this.floatV * 11) * dt;
      this.floatOff = clamp(this.floatOff + this.floatV * dt, -0.22, 0.12);
      const bob = Math.sin(this.floatT * 2.3) * 0.03 + Math.sin(this.floatT * 3.7 + 1) * 0.012;
      this.bankG.position.y = Math.max(0, this.float + this.floatOff + bob * (this.float / AIR_FLOAT));
    }

    this.yawG.updateMatrixWorld(true);
    this.procedural(dt, d, aiming, fly);
  }

  private procedural(dt: number, d: Drive, aiming: boolean, fly: number): void {
    const B = this.b;
    const yaw = this.facing + Math.PI; // rig yaw (faces +z)
    const right = _right.set(-Math.cos(yaw), 0, Math.sin(yaw));
    const fwd = _fwd.set(Math.sin(yaw), 0, Math.cos(yaw));
    const alive = d.down ? 0 : 1;
    if (B['DEF-hips']) B['DEF-hips'].position.z += this.dip;

    // Earth stomp: the knee snaps up high with both fists raised, then the foot and fists slam down together
    // into a wide crouch (the crouch itself is Jump_Land, see doStomp); the hips drop on impact.
    this.stomp.t += dt;
    const st = this.stomp.t, P = this.stomp.power;
    // Earth kick: chamber (0..0.09), snap (0.09..0.15), hold (..0.26), settle (..0.5)
    const kt = this.kickT;
    const kickW = kt < 0.5 ? (kt < 0.05 ? smooth(kt / 0.05) : kt > 0.3 ? 1 - smooth((kt - 0.3) / 0.2) : 1) : 0;
    if (st < 0.7 && alive) {
      const kf = 1 - kickW;
      const lift = (st < 0.1 ? 1 - (1 - st / 0.1) ** 2 : st < 0.14 ? 1 : st < 0.19 ? 1 - smooth((st - 0.14) / 0.05) : 0) * kf;
      const slam = (st < 0.14 ? 0 : st < 0.19 ? smooth((st - 0.14) / 0.05) : 1 - smooth((st - 0.4) / 0.3)) * kf;
      const legs = clamp(1 - this.speed / 5, 0, 1);
      if (B['DEF-thighR']) rotW(B['DEF-thighR'], right, 2.0 * lift * legs * Math.min(1.15, P));
      if (B['DEF-shinR']) rotW(B['DEF-shinR'], right, -2.1 * lift * legs);
      if (B['DEF-spine001']) rotW(B['DEF-spine001'], right, 0.22 * lift - 0.3 * slam);
      for (const sd of ['DEF-upper_armR', 'DEF-upper_armL']) if (B[sd]) rotW(B[sd], right, 1.7 * lift - 0.5 * slam);
      if (st >= 0.14 && st - dt < 0.14) this.dipV -= 1.6 * P;
    }

    if (kickW > 0.001 && alive) {
      const snap = kt < 0.09 ? 0 : kt < 0.15 ? smooth((kt - 0.09) / 0.06) : 1;
      const chamber = kt < 0.09 ? smooth(kt / 0.09) : 1 - snap;
      // thigh: back and up into the chamber, then swung far forward; shin: folded, then whipped straight
      const thigh = (0.55 * chamber + 1.75 * snap) * kickW;
      const shin = (-1.9 * chamber - 0.12 * snap) * kickW;
      if (B['DEF-thighR']) rotW(B['DEF-thighR'], right, thigh);
      if (B['DEF-shinR']) rotW(B['DEF-shinR'], right, shin);
      // the standing leg bends a little, the body leans back against the kick, arms swing out for balance
      if (B['DEF-thighL']) rotW(B['DEF-thighL'], right, 0.25 * kickW);
      if (B['DEF-shinL']) rotW(B['DEF-shinL'], right, -0.35 * kickW);
      if (B['DEF-spine001']) rotW(B['DEF-spine001'], right, (0.1 * chamber + 0.38 * snap) * kickW);
      if (B['DEF-hips']) rotW(B['DEF-hips'], UP, -0.35 * snap * kickW);
      if (B['DEF-upper_armR']) { rotW(B['DEF-upper_armR'], fwd, 0.9 * kickW); rotW(B['DEF-upper_armR'], right, -0.6 * snap * kickW); }
      if (B['DEF-upper_armL']) { rotW(B['DEF-upper_armL'], fwd, -0.7 * kickW); rotW(B['DEF-upper_armL'], right, 0.7 * snap * kickW); }
      if (kt >= 0.09 && kt - dt < 0.09) this.dipV -= 0.6;
    }
    // Earth pillar rise: both arms heave up from low to overhead as the column lifts you, knees tucked
    const rt = this.riseT;
    if (rt < 0.65 && alive) {
      const heave = rt < 0.06 ? 0 : rt < 0.2 ? smooth((rt - 0.06) / 0.14) : 1;
      const w = rt < 0.04 ? smooth(rt / 0.04) : rt > 0.4 ? 1 - smooth((rt - 0.4) / 0.25) : 1;
      for (const sd of ['DEF-upper_armR', 'DEF-upper_armL']) if (B[sd]) rotW(B[sd], right, (-0.5 + 2.9 * heave) * w);
      for (const sd of ['DEF-thighR', 'DEF-thighL']) if (B[sd]) rotW(B[sd], right, 0.6 * (1 - heave * 0.5) * w);
      for (const sd of ['DEF-shinR', 'DEF-shinL']) if (B[sd]) rotW(B[sd], right, -0.9 * (1 - heave * 0.5) * w);
      if (B['DEF-spine001']) rotW(B['DEF-spine001'], right, (-0.3 + 0.45 * heave) * w);
    }

    // Mantle: hands reach up onto the edge, the body hauls up past them (arms press down to the hips), knees tuck
    // over the lip; a vault is a quick one-hand-plant hop with both knees tucked
    const mt = this.mantleT, md = this.mantleDur;
    if (mt < md + 0.18 && alive) {
      const u = clamp(mt / md, 0, 1);
      const w = Math.min(smooth(mt / 0.05), mt > md ? 1 - smooth((mt - md) / 0.18) : 1);
      const tuck = Math.sin(Math.PI * clamp(u * 1.1, 0, 1));
      if (this.mantleVault) {
        const plant = 1.25 - 1.0 * smooth((u - 0.2) / 0.7);
        if (B['DEF-upper_armR']) rotW(B['DEF-upper_armR'], right, plant * w);
        if (B['DEF-upper_armL']) rotW(B['DEF-upper_armL'], fwd, -0.6 * w);
        for (const sd of ['DEF-thighR', 'DEF-thighL']) if (B[sd]) rotW(B[sd], right, 1.25 * tuck * w);
        for (const sd of ['DEF-shinR', 'DEF-shinL']) if (B[sd]) rotW(B[sd], right, -1.6 * tuck * w);
        if (B['DEF-spine001']) rotW(B['DEF-spine001'], right, -0.3 * tuck * w);
      } else {
        // 2.7 rad = both arms straight up, hands on the lip; down to 0.35 = palms pressing beside the hips
        const arms = 2.7 - 2.35 * smooth((u - 0.18) / 0.72);
        for (const sd of ['DEF-upper_armR', 'DEF-upper_armL']) if (B[sd]) rotW(B[sd], right, arms * w);
        // the right knee comes up onto the ledge first, the left trails
        if (B['DEF-thighR']) rotW(B['DEF-thighR'], right, 1.55 * tuck * w);
        if (B['DEF-shinR']) rotW(B['DEF-shinR'], right, -1.9 * tuck * w);
        if (B['DEF-thighL']) rotW(B['DEF-thighL'], right, 0.6 * tuck * w);
        if (B['DEF-shinL']) rotW(B['DEF-shinL'], right, -0.9 * tuck * w);
        if (B['DEF-spine001']) rotW(B['DEF-spine001'], right, -0.5 * tuck * w);
      }
    }

    // spine twist back toward the aim (legs may face the movement), and pitch toward the aim when fighting
    const tw = this.torso * alive;
    const pitch = clamp(this.aimPitch, -1.0, 1.0) * alive;
    const aimW = aiming ? 1 : 0.25;
    const spine = ['DEF-spine001', 'DEF-spine002', 'DEF-spine003'];
    const share = [0.3, 0.35, 0.35];
    for (let i = 0; i < 3; i++) {
      const bn = B[spine[i]];
      if (!bn) continue;
      rotW(bn, UP, tw * share[i] * 0.88);
      rotW(bn, right, -pitch * aimW * 0.22);
      if (i === 0) rotW(bn, right, -this.lean);
    }
    // head looks where you look (what's left after the spine)
    const headYaw = clamp(wrap(this.aimYaw - this.facing) - tw * 0.88, -1.1, 1.1) * alive * (d.riding ? 0.6 : 1);
    if (B['DEF-neck']) { rotW(B['DEF-neck'], UP, headYaw * 0.4 + tw * 0.12); rotW(B['DEF-neck'], right, -pitch * 0.2); }
    if (B['DEF-head']) { rotW(B['DEF-head'], UP, headYaw * 0.6); rotW(B['DEF-head'], right, -pitch * (0.35 - aimW * 0.1)); }

    // slide: lead leg out in front, the other folded under, leaning back
    const sl = this.st.slide * alive;
    if (sl > 0.01) {
      if (B['DEF-thighL']) rotW(B['DEF-thighL'], right, -0.35 * sl);
      if (B['DEF-shinL']) rotW(B['DEF-shinL'], right, 1.35 * sl);
      if (B['DEF-spine001']) rotW(B['DEF-spine001'], right, 0.25 * sl);
    }

    // point the casting arm at the aim: the library's spell poses reach out at an angle, so first turn the chest
    // part of the way, then swing the arm the rest, scaled by how extended the arm already is (wind-ups stay)
    if (alive) for (let k = 0; k < 2; k++) {
      const w = Math.min(1, this.aimHand[k]);
      if (w < 0.02) continue;
      const ua = B[k === 0 ? 'DEF-upper_armR' : 'DEF-upper_armL'], hd = B[k === 0 ? 'DEF-handR' : 'DEF-handL'];
      if (!ua || !hd) continue;
      const cp = Math.cos(this.aimPitch);
      const aim = _a.set(-Math.sin(this.aimYaw) * cp, -Math.sin(this.aimPitch), -Math.cos(this.aimYaw) * cp);
      const sp = ua.getWorldPosition(_s), hp = hd.getWorldPosition(_h);
      const v = hp.sub(sp); const ext = v.length();
      const ew = w * smooth((ext / 0.55 - 0.55) / 0.3);
      if (ew < 0.02) continue;
      const yawErr = wrap(this.aimYaw - Math.atan2(-v.x, -v.z));
      if (B['DEF-spine003']) rotW(B['DEF-spine003'], UP, clamp(yawErr, -0.9, 0.9) * 0.45 * ew);
      // then the arm itself, along the shortest arc
      ua.getWorldPosition(sp); hd.getWorldPosition(hp); v.copy(hp).sub(sp).normalize();
      const ang = Math.acos(clamp(v.dot(aim), -1, 1));
      if (ang > 0.01) { _ax.crossVectors(v, aim).normalize(); rotW(ua, _ax, Math.min(ang, 1.4) * ew * 0.9); }
    }

    // surfing: sideways stance + arms out for balance; hover/fly: arms out and back
    this.stance = damp(this.stance, d.riding ? 1 : 0, 6, dt);
    this.armsOut = damp(this.armsOut, (d.riding ? 0.75 : 0) + this.st.hover * 0.1 + fly * 0.4 - this.st.air * (1 - fly) * 0.55, 6, dt);
    if (this.stance > 0.01 && B['DEF-hips']) {
      // turn the hips sideways to the board and the chest back toward travel
      rotW(B['DEF-hips'], UP, 0.85 * this.stance);
      if (B['DEF-spine002']) rotW(B['DEF-spine002'], UP, -0.5 * this.stance);
      if (B['DEF-spine003']) rotW(B['DEF-spine003'], UP, -0.3 * this.stance);
    }
    const ao = this.armsOut * alive * (1 - this.holdW * 0.8) * (1 - this.castW) * (mt < md + 0.18 ? 0.15 : 1);
    if (Math.abs(ao) > 0.01) {
      for (const sd of [1, -1]) {
        const ua = B[sd > 0 ? 'DEF-upper_armR' : 'DEF-upper_armL'];
        if (!ua) continue;
        // raise the arm sideways (around the body's forward axis), a little back when flying fast
        rotW(ua, fwd, -sd * 0.9 * ao);
        rotW(ua, right, -0.35 * fly);
      }
    }
  }

  /** Where the next shot leaves from: in front of the casting shoulder, toward the aim. */
  muzzle(out: THREE.Vector3, aimDir: THREE.Vector3): THREE.Vector3 {
    const sh = this.b[this.castSide > 0 ? 'DEF-upper_armR' : 'DEF-upper_armL'] ?? this.b['DEF-spine003'];
    if (!sh) return out.set(0, 1.4, 0).add(this.yawG.position);
    sh.getWorldPosition(out);
    out.addScaledVector(aimDir, 0.55); out.y -= 0.05;
    return out;
  }

  /** World position of a hand (1 right, -1 left). */
  hand(side: number, out: THREE.Vector3): THREE.Vector3 {
    const h = side > 0 ? this.handR : this.handL;
    return h ? h.getWorldPosition(out) : out.set(0, 1.2, 0);
  }
}
