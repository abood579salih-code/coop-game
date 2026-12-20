import * as THREE from 'three/webgpu';
import { audio } from '../audio';
import { El, INFO } from './elements';
import type { EnemyView } from './enemyView';
import type { Vfx } from './vfx';
import type { ZoneMsg } from './zones';
import type { Kit } from './kits/kit';
import { makeKit } from './kits';
import { Flow, HURT_LOSS, KS } from './flow';
import { COMBOS } from './kits/combos';
import { Powers } from './kits/powers';
import { tickStatusFx } from './kits/status';
import { critMul, type HitTest, rayShape, shapeOf, sweep } from './hitboxes';

/**
 * The local player's combat core. Each player simulates their own attacks and movement powers,
 * draws them, tells others what to draw (fx), and reports hits to the host, who owns enemy health.
 *
 * Element behaviour lives in kits/<element>.ts. This file holds what every kit shares:
 * cooldowns, the movement meter, the ultimate meter, damage reporting, ground zones and projectiles.
 *
 * Shared grammar: LMB tap = quick strike, LMB hold = controlled technique, RMB = something that stays
 * in the world, Shift = movement power, C in the air = slam, Q = ultimate.
 */

export interface Stats {
  dmg: number; rate: number; cd: number; size: number; maxHp: number; speed: number; ultGain: number;
  /** Extra damage at full speed (0.4 = +40% while moving fast). */ momentum: number;
  /** Share of damage dealt that heals you. */ leech: number;
  /** Extra movement charges. */ extraCharges: number;
  evo1: boolean; evo2: boolean; evo3: boolean; duo: boolean;
  /** Transformer upgrades taken (ids from kits/mods.ts). Kits check them with `c.hasMod(id)`. */ mods: Set<string>;
  /** The new power on F (id from kits/powerdefs.ts), '' = none. One slot: a new one replaces it. */ power: string;
}
export const baseStats = (): Stats => ({ dmg: 1, rate: 1, cd: 1, size: 1, maxHp: 100, speed: 1, ultGain: 1, momentum: 0, leech: 0, extraCharges: 0, evo1: false, evo2: false, evo3: false, duo: false, mods: new Set(), power: '' });

/** Network effect message so other players see my attacks. `k: 'k'` is free-form per kit (see Kit.remote). */
export type Fx =
  | { k: 'p'; e: El; o: number[]; v: number[]; s: number; g: number }
  | { k: 'b'; pts: number[] }
  | { k: 'x'; e: El; p: number[]; r: number; ring?: boolean }
  | { k: 's'; p: number[]; r: number }
  | { k: 'o'; id: number; p: number[]; r: number; end?: boolean }
  | { k: 'w'; p: number[]; d: number[]; len: number; w: number }
  | { k: 'k'; e: El; t: string; d: number[] }
  /** A new power on F (drawn by every player's Powers, see kits/powers.ts). */
  | { k: 'f'; t: string; d: number[] }
  /** A learned combo landed (teammates show its name over my head). */
  | { k: 'c'; id: string };

/** `src`: what kind of move dealt it: 0 basic, 1 tech, 2 move, 3 ult, 4 slam, 5 combo (the enemies read `row.src ?? 0`). */
export interface HitRow { id: number; el: El; dmg: number; knock: number; sx: number; sz: number; up: number; src?: number; /** a crit-point hit (sent as CRIT_BIT for the stats) */ crit?: boolean }

/** HitRow.src values. */
export const SRC = { basic: 0, tech: 1, move: 2, ult: 3, slam: 4, combo: 5 } as const;
/** Hits within this long after a combo() count as combo hits. */
const COMBO_SRC_WINDOW = 0.5;
/** Default per-combo cooldown (s); a ComboDef can set its own `cd`. */
export const COMBO_CD = 6;
/** What EnemyView.advantage() returns (added by the enemies thread; feature-detected here). */
type Advantage = { weak: boolean; resist: boolean; exposed: boolean };

export interface MoveBody {
  pos: THREE.Vector3; vel: THREE.Vector3; grounded: boolean; canGlide: boolean; riding: boolean;
  ride: (boost?: number) => boolean; surfSpd: number; carve: number; chain: number; hopped: boolean;
  look: (out: THREE.Vector3) => THREE.Vector3;
  impulse: (x: number, y: number, z: number, set?: boolean) => void;
  dash: (dir: THREE.Vector3, speed: number, time: number) => void;
}

export interface CombatIO {
  hit: (h: HitRow) => void;
  fx: (f: Fx) => void;
  heal: (x: number, z: number, r: number, amount: number) => void;
  blink: (dx: number, dz: number) => { x: number; y: number; z: number };
  /** `alt` = the alternate pose for that cast (Earth: a tech cast with alt is the kick, not the stomp). */
  cast: (kind: 'basic' | 'tech' | 'ult' | 'move', alt?: boolean) => void;
  zone: (z: ZoneMsg) => void;
  body: MoveBody;
}

/** hx/hy/hz = hand (muzzle), ax/ay/az = point under the crosshair, px/py/pz = player feet. */
export interface Aim { hx: number; hy: number; hz: number; ax: number; ay: number; az: number; px: number; py: number; pz: number }

/** Buttons this frame. `*Down` = pressed this frame (edge), plain = held. */
export interface Input { fire: boolean; fireDown: boolean; fireUp: boolean; tech: boolean; techDown: boolean; ult: boolean; move: boolean; moveDown: boolean; moveUp: boolean; jump: boolean; aim: Aim }

export type Target = ReturnType<EnemyView['targets']>[number];

/** A critical hit: damage multiplier (already weighted by the attack) and the word shown with the number. */
export interface Crit { mul: number; label: string }
/** What a precise aim ray found: the foe, how far along the ray, the point hit and the crit (null = body). */
export interface AimHit { o: Target; t: number; x: number; y: number; z: number; crit: Crit | null }
/** Hitmarker kinds for the HUD (strongest one per frame wins). */
export type Mark = 'hit' | 'crit' | 'kill';
const MARK_RANK: Record<Mark, number> = { hit: 1, crit: 2, kill: 3 };

/** Most health life steal (Vigor) can give back per second. */
export const LEECH_CAP = 4;

/** Momentum: no bonus at a plain run, full bonus at slide / dash / surf speed (m/s). */
export const MOMENTUM_MIN = 9.5;
export const MOMENTUM_FULL = 17;

export class Combat {
  stats = baseStats();
  ult = 0;
  /** Technique cooldown left (s). Kits set it with `useTech()`. */
  techCd = 0;
  /** Movement meter: whole charges for tap moves, seconds of fuel for held moves. */
  charges: number;
  /** 0..1 charge shown on the hands (Earth boulder, Water orb...). Kits write it. */
  charge = 0;
  /** Small pips on the technique button (Earth: rocks hovering). -1 = none. Kits write them. */
  pips = -1;
  pipsMax = 0;
  fireCd = 0;
  readonly kit: Kit;
  /** The new power on F (and the drawing of every teammate's power). */
  readonly powers: Powers;
  private prev = { fire: false, tech: false, move: false, power: false };
  /** Glass Core: enemies already hit once (the first hit on each deals triple). */
  private struck = new Set<number>();
  private shots = 0;
  private leechAcc = 0;
  private leechT = 0;
  /** Bumps every time Vigor's life steal heals you (the HUD lights its icon). */
  leechPulses = 0;
  /** Skill meter: combos, weak spots, element advantage, kills and multi-hits fill it; getting hit drains it (see flow.ts). */
  readonly flow = new Flow();
  /** Skill lost per hit before keystones (a talent lowers it). */
  baseHurtLoss = HURT_LOSS;
  /** Is this combo unlocked for me (talents)? Set by the game from the profile. */
  comboUnlocked: (id: string) => boolean = () => true;
  /** Combo cooldown multiplier (talents). */
  comboCdMul = 1;
  private clock = 0;
  /** HitRow.src of the last thing I cast. */
  private src: number = SRC.basic;
  private castSeq = 0;
  private comboAt = -99;
  private comboFrame = false;
  /** id -> time the combo may fire again. */
  private comboReady = new Map<string, number>();
  /** Hits are queued and sent at the end of the frame, so hits dealt just before the kit calls combo() still count as combo hits. Pooled rows. */
  private queue: HitRow[] = [];
  private queueN = 0;
  /** Multi-hit: distinct enemies hit by one cast within a short window. */
  private grpSeq = -1;
  private grpT = 0;
  private grpN = 0;
  private grpIds = new Int32Array(3);
  /** Enemy id -> when I last hit it (kill credit). */
  private lastHitAt = new Map<number, number>();
  /** A learned combo landed (game shows its name and tells the other players). */
  onCombo: (id: string) => void = () => {};
  /** HUD hitmarker (set by the game): one call per frame at most, the strongest kind. */
  onHitmarker: (kind: Mark) => void = () => {};
  private mark: Mark | null = null;
  private sfxT = 0;
  /** Counters (tests and the end screen): my hits that landed, and how many were critical. */
  hitCount = 0;
  critCount = 0;
  /** Hits that could have been crits (precise single-target ones), for the crit rate. */
  critChances = 0;
  private couldCrit = false;
  /** Bonus stacks from Ember drops (each +3% damage, already folded into stats.dmg). */
  embers = 0;
  /** 0..1: how much of Momentum's bonus applies at your current speed. */
  momentumFrac(): number {
    const b = this.body, hs = Math.hypot(b.vel.x, b.vel.z);
    return Math.min(1, Math.max(0, hs - MOMENTUM_MIN) / (MOMENTUM_FULL - MOMENTUM_MIN));
  }
  /** Movement charges including upgrades. */
  get maxCharges(): number { return this.info.move.charges + this.stats.extraCharges; }
  /** Is there water (pool or puddle) under this spot? */
  wet: (x: number, z: number) => boolean = () => false;
  /** Is there a zone of one of these kinds here? (set by game; reads the shared zone list) */
  zoneAt: (x: number, z: number, kinds: ZoneMsg['k'][]) => ZoneMsg | null = () => null;
  groundY: (x: number, z: number) => number = () => 0;
  /** Is there standing cover (a wall) at this point? Shots stop there. Set by the game (game/level.ts wallAt). */
  coverAt: (x: number, y: number, z: number) => boolean = () => false;

  constructor(public el: El, readonly vfx: Vfx, readonly foes: EnemyView, readonly io: CombatIO, readonly scene: THREE.Scene) {
    this.charges = INFO[el].move.charges;
    io.body.canGlide = false;
    // Every ability use reaches io.cast: feed Flow from it unless the kit reports that verb itself.
    const cast = io.cast;
    io.cast = (k, alt) => {
      cast(k, alt);
      this.src = SRC[k]; this.castSeq++;
      // Hair Trigger: every use of your movement power takes 2 s off the technique cooldown
      if (k === 'move' && this.hasMod(KS.trigger)) this.techCd = Math.max(0, this.techCd - 2);
    };
    this.kit = makeKit(el, this);
    this.powers = new Powers(this, scene);
  }

  // ---- Phase 2 contract (kits call these; the core owner fills in Flow, HUD and rewards) ----
  /** A transformer upgrade is active. */
  hasMod(id: string): boolean { return this.stats.mods.has(id); }
  /** Report a distinct action. The skill meter doesn't use verbs any more; kept so kits need no change. */
  verb(tag: string): void { this.flow.verb(tag); }
  /** A combo landed (id from kits/combos.ts). Starts its cooldown, shows its name, feeds the skill meter and
   *  ultimate. Ignored while the combo is locked or cooling down (a kit that forgot comboOk gets no reward). */
  combo(id: string): void {
    if (!this.comboOk(id)) return;
    const cd = (COMBOS[this.el].find((c) => c.id === id)?.cd ?? COMBO_CD) * this.comboCdMul * (this.hasMod(KS.purist) ? 1.5 : 1);
    this.comboReady.set(id, this.clock + cd);
    this.comboAt = this.clock; this.comboFrame = true;
    this.flow.combo();
    this.gain(this.hasMod(KS.purist) ? 0.12 : 0.06);
    this.onCombo(id);
  }
  /** May this combo fire now? False if it isn't unlocked (talent tree) or is on its own cooldown. Kits MUST
   *  check it before triggering a combo, and call combo(id) when it lands (that starts its cooldown). */
  comboOk(id: string): boolean { return this.comboUnlocked(id) && this.clock >= (this.comboReady.get(id) ?? -1); }
  /** Seconds until a combo is ready again (0 = ready). */
  comboCooldown(id: string): number { return Math.max(0, (this.comboReady.get(id) ?? 0) - this.clock); }
  /** Forget combo cooldowns (new run). */
  resetCombos(): void { this.comboReady.clear(); this.comboAt = -99; }
  /** The next hits come from a slam (C in the air); the game calls this before slam(). */
  slamming(): void { this.src = SRC.slam; this.castSeq++; }
  /** An enemy died. Returns true if I hit it in the last 2 s (my kill: feeds the skill meter). */
  foeDied(id: number): boolean {
    const t = this.lastHitAt.get(id);
    if (t === undefined) return false;
    this.lastHitAt.delete(id);
    if (this.clock - t > 2) return false;
    this.flow.gain('kill');
    this.marked('kill');
    this.flushMark();
    return true;
  }
  /** Damage multiplier from Flow (1 = none). Applied inside dealt(). */
  flowMul(): number {
    const f = this.flow;
    return f.dmgMul() * (f.tier >= 2 && this.hasMod(KS.daredevil) ? 1.5 : 1);
  }
  /** Keystone rules that read your movement and Flow, refreshed every frame. */
  private keystones(): void {
    const f = this.flow, s = this.stats.mods;
    f.floor = s.has(KS.overflow) ? 25 : 0;
    const restless = s.has(KS.restless);
    f.bonusScale = restless ? 2 : 1;
    const b = this.body;
    f.extraDrain = restless && b.grounded && Math.hypot(b.vel.x, b.vel.z) < 2 ? 30 : 0;
    f.comboMul = s.has(KS.purist) ? 2 : 1;
    f.hurtLoss = s.has(KS.daredevil) ? 30 : this.baseHurtLoss;
  }
  /** Standing still under Restless (the HUD shows its icon as draining). */
  get restlessDrain(): boolean { return this.flow.extraDrain > 0; }

  get info() { return INFO[this.el]; }
  get body(): MoveBody { return this.io.body; }
  techCooldown(): number { return this.info.tech.cd * this.stats.cd; }

  update(dt: number, fire: boolean, tech: boolean, ult: boolean, move: boolean, jump: boolean, aim: Aim, power = false): void {
    this.flush();
    this.couldCrit = false;
    this.clock += dt;
    this.fireCd -= dt;
    this.keystones();
    this.flow.update(dt);
    this.techCd = Math.max(0, this.techCd - dt);
    const m = this.info.move;
    this.leechT -= dt;
    // life steal: paid out every 0.5 s, at most LEECH_CAP per second (the rest is lost)
    if (this.leechAcc >= 1 && this.leechT <= 0) { this.leechT = 0.5; this.io.heal(this.body.pos.x, this.body.pos.z, 0.6, Math.min(LEECH_CAP * 0.5, Math.round(this.leechAcc))); this.leechAcc = 0; this.leechPulses++; }
    const regen = (dt * this.stats.speed) / m.cd * (this.kit.regenMul?.() ?? 1);
    if (!this.kit.meterBusy?.()) this.charges = Math.min(this.maxCharges, this.charges + regen);
    const inp: Input = {
      fire, fireDown: fire && !this.prev.fire, fireUp: !fire && this.prev.fire,
      tech, techDown: tech && !this.prev.tech, ult,
      move, moveDown: move && !this.prev.move, moveUp: !move && this.prev.move, jump, aim,
    };
    const powerDown = power && !this.prev.power;
    this.prev.fire = fire; this.prev.tech = tech; this.prev.move = move; this.prev.power = power;
    this.kit.update(dt, inp);
    this.powers.update(dt, powerDown, aim);
    if (ult && this.ult >= 1) { this.ult = 0; this.io.cast('ult'); this.vfx.shake = Math.max(this.vfx.shake, 0.5); this.kit.ultimate(inp.aim); }
    this.collide(dt);
    for (const k of remoteKits.values()) k.tickRemote?.(dt);
    tickStatusFx(this, dt);
    this.flush();
  }

  /** Send this frame's hits (src resolved now: a combo() called this frame tags them all as combo hits). */
  private flush(): void {
    const combo = this.comboFrame || this.clock - this.comboAt < COMBO_SRC_WINDOW;
    this.comboFrame = false;
    for (let i = 0; i < this.queueN; i++) {
      const r = this.queue[i];
      if (combo && r.el >= 0) r.src = SRC.combo;
      this.io.hit(r);
    }
    this.queueN = 0;
    if (this.mark) {
      const m = this.mark;
      this.mark = null;
      this.onHitmarker(m);
    }
  }
  /** A kill arrives between frames (from the host): show its mark now. */
  private flushMark(): void { const m = this.mark; if (!m) return; this.mark = null; this.onHitmarker(m); }
  private marked(k: Mark): void { if (!this.mark || MARK_RANK[k] > MARK_RANK[this.mark]) this.mark = k; }

  /** Skill meter rewards for one of my hits landing on enemy `id`. */
  private skillHit(id: number): boolean {
    const f = this.flow;
    f.hit();
    if (this.lastHitAt.size > 300) for (const [k, t] of this.lastHitAt) if (this.clock - t > 3) this.lastHitAt.delete(k);
    this.lastHitAt.set(id, this.clock);
    const adv = (this.foes as unknown as { advantage?: (id: number, el: El) => Advantage | null }).advantage?.(id, this.el);
    if (adv) {
      if (adv.exposed) f.gain('weakspot');
      if (adv.weak) f.gain('advantage');
    }
    const crit = !!adv?.exposed;
    // multi-hit: one cast catching 3 different enemies within 0.4 s
    if (this.grpSeq !== this.castSeq || this.clock - this.grpT > 0.4) { this.grpSeq = this.castSeq; this.grpT = this.clock; this.grpN = 0; }
    if (this.grpN < 3) {
      for (let i = 0; i < this.grpN; i++) if (this.grpIds[i] === id) return crit;
      this.grpIds[this.grpN++] = id;
      if (this.grpN === 3) f.gain('multi');
    }
    return crit;
  }

  /** C in the air: slam into the ground with your element. `fall` reads as the height you came down
   *  (see slamK in kits/kit.ts): a short drop hits softly, a pillar launch or a ledge hits hard. */
  slam(x: number, y: number, z: number, fall: number): void {
    this.vfx.shake = Math.max(this.vfx.shake, 0.18 + 0.3 * Math.min(1, Math.max(0, (fall - 11.4) / 14.6))); // slamK, kits/kit.ts
    this.kit.slam(x, y, z, fall);
  }

  /** Remote players' attacks: draw only. */
  showRemote(f: Fx): void {
    if (f.k === 'p') this.vfx.addProj({ el: f.e, x: f.o[0], y: f.o[1], z: f.o[2], vx: f.v[0], vy: f.v[1], vz: f.v[2], life: 1.6, dmg: 0, r: INFO[f.e].basic.radius || 0.2, splash: 0, pierce: true, mine: false, scale: f.s, grav: f.g, knock: 0, up: 0 });
    else if (f.k === 'b') for (let i = 0; i + 5 < f.pts.length; i += 3) this.vfx.bolt(f.pts[i], f.pts[i + 1], f.pts[i + 2], f.pts[i + 3], f.pts[i + 4], f.pts[i + 5]);
    else if (f.k === 'x') { if (f.e === El.Lightning || f.e === El.Fire) this.vfx.burst(f.p[0], f.p[1], f.p[2], f.r, INFO[f.e].glow, 0.4, f.ring); this.vfx.impact(f.e, f.p[0], f.p[1], f.p[2], f.r); }
    else if (f.k === 'o') { if (f.end) this.vfx.orbEnd(f.id); else this.vfx.orb(f.id, f.p[0], f.p[1], f.p[2], f.r); }
    else if (f.k === 'w') this.vfx.wave(f.p[0], f.p[1], f.p[2], f.d[0], f.d[1], f.len, f.w);
    else if (f.k === 's') this.vfx.spire(f.p[0], f.p[1], f.p[2], f.r);
    else if (f.k === 'k') remoteKit(f.e, this).remote?.(f.t, f.d);
    else if (f.k === 'f' && typeof f.t === 'string' && Array.isArray(f.d)) this.powers.remote(f.t, f.d);
    // 'c' (combo names) is shown by the game, next to the sender's name
  }

  // ---------------------------------------------------------------- helpers for kits

  gain(amount: number): void { this.ult = Math.min(1, this.ult + amount * this.stats.ultGain * this.flow.ultMul()); }
  /** Reactions I caused charge my ultimate fast: teamwork is the fastest way to ults. */
  onMyReaction(): void { this.gain(0.09); this.flow.reaction(); }

  /** Start the technique cooldown if it is ready. Returns false if still cooling down. */
  useTech(): boolean {
    if (this.techCd > 0) return false;
    this.techCd = this.techCooldown();
    this.io.cast('tech');
    return true;
  }
  /** Spend one movement charge if available. */
  useCharge(n = 1): boolean {
    if (this.charges < n) return false;
    this.charges -= n;
    this.io.cast('move');
    return true;
  }
  /** Basic attack rate limiter: returns true and starts the cooldown if ready. */
  useFire(rateMul = 1): boolean {
    if (this.fireCd > 0) return false;
    this.fireCd = 1 / (this.info.basic.rate * this.stats.rate * rateMul);
    this.io.cast('basic');
    return true;
  }

  /** Report damage on one enemy (host applies it, plus my element's status). `up` launches it. */
  dealt(id: number, dmg: number, knock: number, sx: number, sz: number, x: number, y: number, z: number, up = 0, crit: Crit | null = null): void {
    let glass = 1;
    if (this.hasMod(KS.glass) && !this.struck.has(id)) {
      // Glass Core: the first hit on each enemy lands triple
      if (this.struck.size > 600) this.struck.clear();
      this.struck.add(id); glass = 3;
      this.vfx.sparksAt(x, y, z, this.el, 10, 7);
    }
    const cm = crit && crit.mul > 1 ? crit.mul : 1;
    const d = Math.round(dmg * glass * cm * this.stats.dmg * (1 + this.stats.momentum * this.momentumFrac()) * this.flowMul());
    const weak = this.skillHit(id);
    audio.hit(cm > 1 || weak); // one sound per hit (audio mixer); crits ring brighter
    this.hitCount++;
    if (this.couldCrit || cm > 1) { this.critChances++; this.couldCrit = false; }
    if (cm > 1) { this.critCount++; this.marked('crit'); } else this.marked('hit');
    if (this.stats.leech > 0) this.leechAcc += d * this.stats.leech;
    const row = this.queue[this.queueN] ?? (this.queue[this.queueN] = { id: 0, el: this.el, dmg: 0, knock: 0, sx: 0, sz: 0, up: 0, src: 0 });
    this.queueN++;
    row.id = id; row.el = this.el; row.dmg = d; row.knock = knock; row.sx = sx; row.sz = sz; row.up = up; row.src = this.src; row.crit = cm > 1;
    if (cm > 1) {
      this.vfx.critNumber(x, y, z, d, crit!.label);
      // a small kick for heavy crits only (a stream of light crits must never shake the view)
      if (d >= 40) this.vfx.shake = Math.max(this.vfx.shake, 0.07);
    } else this.vfx.number(x, y, z, String(d), '#' + INFO[this.el].color.toString(16).padStart(6, '0'));
    this.gain(d * 0.0008);
    this.kit.onHit?.(id, x, y, z);
  }

  /** Damage over time (Fire's burn stacks): plain damage with no element (no status, no reaction), no skill-meter
   *  hit and no on-hit passives. Sent as a 'move' hit so it doesn't feed the Prism's basic/tech mirror. */
  dot(id: number, dmg: number, x: number, y: number, z: number): void {
    const d = Math.round(dmg * this.stats.dmg);
    if (d <= 0) return;
    const row = this.queue[this.queueN] ?? (this.queue[this.queueN] = { id: 0, el: this.el, dmg: 0, knock: 0, sx: 0, sz: 0, up: 0, src: 0 });
    this.queueN++;
    row.id = id; row.el = -1 as El; row.dmg = d; row.knock = 0; row.sx = x; row.sz = z; row.up = 0; row.src = SRC.move; row.crit = false;
    this.vfx.number(x, y, z, String(d), '#ffa860');
  }

  /** Apply element `el`'s status to enemy `id` with no damage (Lightning's Jolt sends Earth's stagger: the host's
   *  existing interrupt). No skill-meter hit, no number. */
  statusHit(id: number, el: El, x: number, z: number): void {
    const row = this.queue[this.queueN] ?? (this.queue[this.queueN] = { id: 0, el: this.el, dmg: 0, knock: 0, sx: 0, sz: 0, up: 0, src: 0 });
    this.queueN++;
    row.id = id; row.el = el; row.dmg = 0; row.knock = 0; row.sx = x; row.sz = z; row.up = 0; row.src = this.src;
  }

  /** Damage every enemy inside a circle (knocked away from its centre). */
  area(x: number, z: number, r: number, dmg: number, knock: number, y?: number, up = 0): void {
    for (const o of this.foes.targets()) {
      if (y !== undefined && Math.abs(o.y - y) > 4) continue;
      if ((o.x - x) ** 2 + (o.z - z) ** 2 < (r + o.r) ** 2) this.dealt(o.id, dmg, knock, x, z, o.x, o.y + o.h, o.z, up);
    }
  }

  /** Enemies within `w/2` of the segment a->b (ground plane). */
  inLine(ax: number, az: number, bx: number, bz: number, w: number): Target[] {
    const out: Target[] = [];
    const vx = bx - ax, vz = bz - az, l2 = vx * vx + vz * vz || 1;
    for (const o of this.foes.targets()) {
      const k = Math.max(0, Math.min(1, ((o.x - ax) * vx + (o.z - az) * vz) / l2));
      if (Math.hypot(o.x - (ax + vx * k), o.z - (az + vz * k)) < w / 2 + o.r) out.push(o);
    }
    return out;
  }

  /** Leave something on the ground (puddle, fire, shock, pillar, rubble...). Shared with all players. */
  zone(k: ZoneMsg['k'], x: number, z: number, r: number, life: number, y?: number, vx = 0, vz = 0): void {
    const gy = y ?? this.groundY(x, z);
    if (gy < -50) return;
    this.io.zone({ k, x: r2(x), y: r2(gy), z: r2(z), r: r2(r), life, vx: r2(vx), vz: r2(vz) });
  }

  /** Element impact visuals here and on every other screen. */
  fxBurst(x: number, y: number, z: number, r: number, ring = false, el = this.el): void {
    if (el === El.Lightning || el === El.Fire) this.vfx.burst(x, y, z, r, INFO[el].glow, 0.4, ring);
    this.vfx.impact(el, x, y, z, r);
    this.io.fx({ k: 'x', e: el, p: [r2(x), r2(y), r2(z)], r, ring });
  }

  /** Send a power effect to other players (their Powers.remote(t, d) draws it). */
  sendPower(t: string, d: number[]): void { this.io.fx({ k: 'f', t, d: d.map(r2) }); }

  /** Send a kit-specific effect to other players (they get Kit.remote(t, d)). */
  send(t: string, d: number[]): void { this.io.fx({ k: 'k', e: this.el, t, d: d.map(r2) }); }

  /** Fire a projectile along the aim. Collision, splash and ground marks are handled here. */
  shoot(aim: Aim, o: { spread?: number; scale?: number; speed?: number; dmg?: number; splash?: number; up?: number; grav?: number; knock?: number; pierce?: boolean; radius?: number; life?: number; el?: El; spear?: boolean; crit?: number } = {}): void {
    const b = this.info.basic;
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1;
    dx /= l; dy /= l; dz /= l;
    const spread = o.spread ?? 0;
    if (spread) { const c = Math.cos(spread), s = Math.sin(spread); [dx, dz] = [dx * c - dz * s, dx * s + dz * c]; }
    const sp = o.speed ?? b.speed;
    const grav = o.grav ?? 0;
    const lift = grav ? Math.min(0.25, (l / sp) * grav * 0.5 / sp) : 0;
    const scale = o.scale ?? 1;
    const el = o.el ?? this.el;
    this.vfx.addProj({ el, x: aim.hx, y: aim.hy, z: aim.hz, vx: dx * sp, vy: (dy + lift) * sp, vz: dz * sp, life: o.life ?? 1.6, dmg: o.dmg ?? b.dmg, r: (o.radius ?? b.radius) * this.stats.size, splash: (o.splash ?? b.splash) * this.stats.size, pierce: o.pierce ?? b.pierce, mine: true, scale, grav, knock: o.knock ?? 0, up: o.up ?? 0, spear: o.spear, crit: o.crit ?? 0 });
    this.io.fx({ k: 'p', e: el, o: [r2(aim.hx), r2(aim.hy), r2(aim.hz)], v: [r2(dx * sp), r2((dy + lift) * sp), r2(dz * sp)], s: scale, g: grav });
  }

  /** The last aimRay()/rayHit() result (valid until the next call). */
  lastRay: AimHit | null = null;
  private rayOut: AimHit = { o: null as unknown as Target, t: 0, x: 0, y: 0, z: 0, crit: null };
  private critOut: Crit = { mul: 1, label: '' };

  /**
   * The first enemy along the aim ray (hand -> point under the crosshair) within range, tested against the real
   * hit volumes in hitboxes.ts. No magnetism: a miss is a miss. `pad` widens the body test (the attack's own
   * thickness); `critK` weights the weak-point multiplier for this attack (1 = precise single-target hit).
   */
  aimRay(aim: Aim, range: number, pad = 0.1, critK = 1): AimHit | null {
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    let best: Target | null = null, bt = range, bc = false, bm = 1, bl = '';
    for (const o of this.foes.targets()) {
      const s = shapeOf(this.foes, o);
      const h = rayShape(s, aim.hx, aim.hy, aim.hz, dx, dy, dz, bt, pad, pad, pad * 0.5);
      if (h && h.t < bt) { bt = h.t; best = o; bc = h.crit; bm = s.mul; bl = s.label; }
    }
    if (!best) { this.lastRay = null; return null; }
    const r = this.rayOut;
    r.o = best; r.t = bt; r.x = aim.hx + dx * bt; r.y = aim.hy + dy * bt; r.z = aim.hz + dz * bt;
    r.crit = bc && critK > 0 && this.critAllowed(best.id) ? this.critOf(bm, bl, critK) : null;
    this.couldCrit = critK > 0;
    this.lastRay = r;
    return r;
  }
  /** First enemy along the aim ray within range (precise; see aimRay). Its crit is in `lastRay`. */
  rayHit(aim: Aim, range: number, pad = 0.1): Target | null { return this.aimRay(aim, range, pad)?.o ?? null; }

  /** A crit for an attack with weight k on a weak point with multiplier `mul`. One shared object: pass it straight to dealt(). */
  critOf(mul: number, label: string, k = 1): Crit | null {
    if (k <= 0) return null;
    const c = this.critOut;
    c.mul = critMul(mul, k); c.label = label;
    return c;
  }

  /**
   * Sweep a segment (a projectile's step, a blade's path) against enemy `o`'s hit volume. `padH` / `padV` = the
   * attack's half width / half height, `padC` = extra reach on the weak point. Returns the hit (t = 0..1 along
   * the segment) with `crit` set, or null. Use critFrom() to turn it into the Crit for dealt().
   */
  sweepHit(o: Target, ax: number, ay: number, az: number, bx: number, by: number, bz: number, padH: number, padV = padH, padC = 0): HitTest | null {
    // cheap reject first (many projectiles x many foes every frame): too far from the segment to touch anything
    const mx = (ax + bx) * 0.5 - o.x, mz = (az + bz) * 0.5 - o.z, lim = Math.hypot(bx - ax, bz - az) * 0.5 + o.r * 1.6 + 2 + padH;
    if (mx * mx + mz * mz > lim * lim) return null;
    return sweep(this.foes, o, ax, ay, az, bx, by, bz, padH, padV, padC);
  }
  /** No crits through a raised shield: a shield bearer facing me keeps its head behind it (and a crit's extra
   *  damage must not turn a basic into the heavy hit that shatters the shield). */
  private critAllowed(id: number): boolean {
    const adv = (this.foes as unknown as { advantage?: (id: number, el: El, x: number, z: number) => { shielded: boolean } }).advantage;
    return !adv || !adv.call(this.foes, id, this.el, this.body.pos.x, this.body.pos.z).shielded;
  }
  /** The Crit for a sweepHit result on `o`, weighted by k (null when it hit the body only). */
  critFrom(o: Target, h: HitTest | null, k = 1): Crit | null {
    if (h && k > 0) this.couldCrit = true;
    if (!h || !h.crit || k <= 0 || !this.critAllowed(o.id)) return null;
    const s = shapeOf(this.foes, o);
    return this.critOf(s.mul, s.label, k);
  }

  /** A lightning strike from the sky at (x, z). */
  strike(x: number, z: number, r: number, dmg: number): void {
    const y = this.groundY(x, z);
    this.vfx.bolt(x, y + 14, z, x, y, z, 0.16);
    this.io.fx({ k: 'b', pts: [x, y + 14, z, x, y, z] });
    this.fxBurst(x, y + 0.2, z, r, true, El.Lightning);
    this.area(x, z, r, dmg, 0);
    this.zone('shock', x, z, r * 0.7, 1);
  }

  /** Check my projectiles against enemies and the ground. */
  private collide(dt: number): void {
    const targets = this.foes.targets();
    for (const p of this.vfx.projs) {
      if (!p.mine || p.life <= 0) continue;
      const gy = this.groundY(p.x, p.z);
      let hitSomething = false;
      // the step this projectile just flew (swept, so fast shots can't pass through a thin foe)
      const ax = p.x - p.vx * dt, ay = p.y - p.vy * dt, az = p.z - p.vz * dt, pad = p.r * p.scale * 0.6;
      for (const o of targets) {
        if (p.hit.has(o.id)) continue;
        const h = this.sweepHit(o, ax, ay, az, p.x, p.y, p.z, pad, pad, pad * 0.5);
        if (h) {
          p.hit.add(o.id);
          this.dealt(o.id, p.dmg, p.knock, p.x - p.vx, p.z - p.vz, h.x, h.y + 0.3, h.z, p.up, this.critFrom(o, h, p.crit ?? 0));
          this.vfx.impact(p.el, h.x, h.y, h.z, 0.5, 0.4);
          if (!p.pierce) { hitSomething = true; break; }
        }
      }
      const hitGround = (p.y < gy && gy > -50) || this.coverAt(p.x, p.y, p.z);
      const hitWall = gy < -50;
      if (hitSomething || hitGround || hitWall) {
        if (p.splash > 0) {
          this.fxBurst(p.x, p.y, p.z, p.splash);
          for (const o of targets) {
            if (p.hit.has(o.id)) continue;
            if ((o.x - p.x) ** 2 + (o.z - p.z) ** 2 < (p.splash + o.r) ** 2) this.dealt(o.id, p.dmg * 0.6, 2, p.x, p.z, o.x, o.y + o.h, o.z);
          }
        } else if (hitGround || hitWall) this.vfx.impact(p.el, p.x, Math.max(p.y, gy + 0.1), p.z, 0.6, 0.4);
        if (p.spear) this.zone('shock', p.x, p.z, 2.6, 4);
        else if (hitGround && p.el === El.Water) this.zone('water', p.x, p.z, p.scale > 2 ? 2.4 : 1.4, 7);
        else if (hitGround && p.el === El.Fire && ++this.shots % 3 === 0) this.zone('fire', p.x, p.z, 1, 2.5);
        this.kit.projectileLanded?.(p, hitGround || hitWall);
        p.life = 0;
      }
    }
  }
}

/** Kits used only to draw other players' kit effects (one per element, created on demand). */
const remoteKits = new Map<El, Kit>();
function remoteKit(el: El, c: Combat): Kit {
  let k = remoteKits.get(el);
  if (!k) { k = makeKit(el, c, true); remoteKits.set(el, k); }
  return k;
}

export function r2(v: number): number { return Math.round(v * 100) / 100; }
