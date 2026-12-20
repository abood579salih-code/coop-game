/**
 * Skill meter (the class keeps its old name, Flow, so the c.flowMul() / c.flow contract is unchanged).
 *
 * The meter rewards playing WELL, not playing varied: it fills when you land combos, hit exposed weak spots,
 * use element advantage, cause reactions, kill, and catch several enemies with one move. It falls when you get
 * hit (never more than one tier per hit) and drains once you stop dealing damage for a while. At the top tiers it
 * also leaks slowly in combat, so Apex has to be kept, not just reached.
 *
 * Tiers give damage (flowMul), faster ultimate charge and a slightly higher run speed and speed cap.
 *
 * Gains are reported through `onGain(amount, reason)` and losses through `onLoss(amount)` (the HUD shows them).
 * Frequent per-hit reasons (advantage, weak spot, multi) are rate limited so a fast stream can't max the meter.
 *
 * Pure logic, no DOM or three.js, no allocation per frame.
 */

/** Keystone upgrade ids (they live in stats.mods next to transformer ids; upgrades.ts defines them). */
export const KS = { glass: 'ks-glass', overflow: 'ks-overflow', restless: 'ks-restless', trigger: 'ks-trigger', daredevil: 'ks-daredevil', purist: 'ks-purist' } as const;

export interface FlowTier { name: string; at: number; color: string }
export const FLOW_TIERS: readonly FlowTier[] = [
  { name: 'CALM', at: 0, color: '#9aa3b5' },
  { name: 'SURGE', at: 25, color: '#7fe3ff' },
  { name: 'TORRENT', at: 55, color: '#ffd24a' },
  { name: 'APEX', at: 85, color: '#ff5ad2' },
];

/** Why the meter moved (the HUD labels gains with it). */
export type SkillReason = 'combo' | 'weakspot' | 'advantage' | 'kill' | 'multi' | 'reaction';
export const SKILL_LABEL: Record<SkillReason, string> = { combo: 'COMBO', weakspot: 'WEAK SPOT', advantage: 'ADVANTAGE', kill: 'KILL', multi: 'MULTI-HIT', reaction: 'REACTION' };

/** Base gain per reason. */
export const SKILL_GAIN: Record<SkillReason, number> = { combo: 20, weakspot: 6, advantage: 3, kill: 4, multi: 5, reaction: 4 };
/** Minimum seconds between two gains of the same reason (streams tick many times a second). */
const MIN_GAP: Record<SkillReason, number> = { combo: 0, weakspot: 0.25, advantage: 0.4, kill: 0, multi: 0.3, reaction: 0.2 };
const REASONS = Object.keys(SKILL_GAIN) as SkillReason[];

/** Per tier: damage bonus, ultimate charge bonus, run speed / speed cap bonus. */
const DMG = [0, 0.08, 0.16, 0.25];
/** Damage bonus per tier, for the HUD. */
export const TIER_DMG: readonly number[] = DMG;
const ULT = [0, 0.15, 0.3, 0.5];
const SPD = [0, 0.03, 0.06, 0.1];
/** In-combat leak per tier (per second): nothing low down, Apex has to be earned continuously. */
const LEAK = [0, 0, 0.5, 1.5];
/** Drain once you haven't dealt damage for IDLE_AFTER seconds. */
const IDLE_DRAIN = 3;
const IDLE_AFTER = 5;
/** Base loss per hit taken. */
export const HURT_LOSS = 15;

export class Flow {
  /** 0..100 */
  v = 0;
  tier = 0;
  /** Bumps on every tier up (the HUD flashes). */
  tierUps = 0;
  /** Bumps on every tier down. */
  tierDowns = 0;
  /** Bonus multiplier on every tier reward (Restless keystone doubles it). */
  bonusScale = 1;
  /** The meter can't drain below this (Overflow keystone). */
  floor = 0;
  /** Combo gain multiplier (Purist keystone). */
  comboMul = 1;
  /** Extra drain per second (Restless keystone while standing still). */
  extraDrain = 0;
  /** Meter lost per hit taken (Daredevil raises it, a talent lowers it). */
  hurtLoss = HURT_LOSS;
  /** Seconds since you last dealt damage. */
  sinceHit = 99;
  /** HUD hooks. */
  onGain: (amount: number, reason: SkillReason) => void = () => {};
  onLoss: (amount: number) => void = () => {};

  private clock = 0;
  private lastGain = new Float64Array(REASONS.length).fill(-99);

  /** Kept for the kit contract (kits still report verbs); the skill meter ignores them. */
  verb(_tag: string): number { return 0; }

  /** One of my hits landed (resets the idle drain). */
  hit(): void { this.sinceHit = 0; }

  /** A combo landed. */
  combo(): void { this.sinceHit = 0; this.gain('combo', SKILL_GAIN.combo * this.comboMul); }

  /** A reaction I caused. */
  reaction(): void { this.gain('reaction'); }

  /** Add a reason's gain (rate limited per reason). Returns the amount added. */
  gain(reason: SkillReason, amount = SKILL_GAIN[reason]): number {
    const i = REASONS.indexOf(reason);
    if (this.clock - this.lastGain[i] < MIN_GAP[reason]) return 0;
    this.lastGain[i] = this.clock;
    const before = this.v;
    this.add(amount);
    const got = this.v - before;
    if (got > 0) this.onGain(got, reason);
    return got;
  }

  /** I took damage: lose some, at most one tier's worth. */
  hurt(): void {
    const keep = FLOW_TIERS[Math.max(0, this.tier - 1)].at;
    const before = this.v;
    this.v = Math.max(this.floor, Math.min(this.v, Math.max(keep, this.v - this.hurtLoss)));
    this.retier();
    if (before - this.v > 0.5) this.onLoss(before - this.v);
  }

  add(x: number): void {
    if (x <= 0) return;
    this.v = Math.min(100, this.v + x);
    this.retier();
  }

  update(dt: number): void {
    this.clock += dt;
    this.sinceHit += dt;
    let drain = this.extraDrain;
    if (this.sinceHit > IDLE_AFTER) drain += IDLE_DRAIN;
    else drain += LEAK[this.tier];
    if (drain > 0 && this.v > this.floor) { this.v = Math.max(this.floor, this.v - drain * dt); this.retier(); }
    else if (this.v < this.floor) { this.v = this.floor; this.retier(); }
  }

  private retier(): void {
    let t = 0;
    for (let i = FLOW_TIERS.length - 1; i > 0; i--) if (this.v >= FLOW_TIERS[i].at) { t = i; break; }
    if (t > this.tier) this.tierUps++;
    else if (t < this.tier) this.tierDowns++;
    this.tier = t;
  }

  /** Damage multiplier. */
  dmgMul(): number { return 1 + DMG[this.tier] * this.bonusScale; }
  /** Ultimate charge multiplier. */
  ultMul(): number { return 1 + ULT[this.tier] * this.bonusScale; }
  /** Run speed / speed cap multiplier. */
  speedMul(): number { return 1 + SPD[this.tier] * this.bonusScale; }

  reset(): void {
    this.v = 0; this.tier = 0; this.sinceHit = 99;
    this.lastGain.fill(-99);
  }
}
