/**
 * Flow: a style meter that rewards using your whole kit and punishes spamming one move.
 *
 * Every distinct action ("verb": basic, tech, move, ult, slide, jump, slam or a kit-specific verb) has its own
 * freshness (1 = fresh, 0.1 = stale). Using a verb banks Flow worth its base value x its freshness, then makes it
 * staler; verbs you leave alone recover. Banked Flow pays out when your next hit lands (so dashing around an
 * empty arena earns nothing), and a landed combo pays out a big chunk at once. Flow drains over time, faster at
 * high tiers and much faster out of combat, and a hit taken knocks some off (never more than one tier).
 *
 * Tiers give damage (flowMul), faster ultimate charge and a slightly higher run speed and speed cap.
 * Tuned so that mixed play sits at Surge/Torrent, rotation plus combos reaches Apex, and pure spam stays Calm.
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

/** Per tier: damage bonus, ultimate charge bonus, run speed / speed cap bonus. */
const DMG = [0, 0.08, 0.16, 0.25];
const ULT = [0, 0.15, 0.3, 0.5];
const SPD = [0, 0.04, 0.08, 0.12];
/** Drain per second at each tier (Ultrakill-style: the higher you are, the harder it is to stay). */
const DRAIN = [4, 6, 10, 24];
/** Extra drain when you have not hit anything for a while (out of combat). */
const IDLE_DRAIN = 14;
const IDLE_AFTER = 4;
/** No drain right after a gain. */
const GRACE = 0.3;

/** Base Flow for each verb when fresh. Unknown (kit-specific) verbs use OTHER. */
const BASE: Record<string, number> = { basic: 4, tech: 9, move: 7, ult: 14, slide: 6, jump: 3, slam: 9 };
const OTHER = 7;
/** Freshness lost per use, minimum freshness, recovery per second (after a short pause). */
const STALE_STEP = 0.3;
const MIN_FRESH = 0.1;
const RECOVER = 0.25;
const RECOVER_AFTER = 0.6;
/** The same verb again within this time counts as the same action (holds, auto-fire, duplicate reports). */
const SAME_ACTION = 0.45;
/** Banked Flow is lost if no hit lands within this time. */
const BANK_LIFE = 2.2;
/** A landed combo. */
const COMBO_GAIN = 22;
const REACTION_GAIN = 6;
const HURT_LOSS = 12;

/** Verbs shown on the HUD (freshness pips), in key order. */
export const HUD_VERBS = ['basic', 'tech', 'move', 'slide', 'jump', 'slam', 'ult'] as const;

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
  /** Flow can't drain below this (Overflow keystone). */
  floor = 0;
  /** Freshness loss multiplier (Purist keystone). */
  staleMul = 1;
  /** Combo gain multiplier (Purist keystone). */
  comboMul = 1;
  /** Extra drain per second (Restless keystone while standing still). */
  extraDrain = 0;
  /** Flow lost per hit taken. */
  hurtLoss = HURT_LOSS;
  /** Seconds since you last dealt damage. */
  sinceHit = 99;

  private tags: string[] = [];
  private fresh: number[] = [];
  private last: number[] = [];
  private clock = 0;
  private bank = 0;
  private bankT = 99;
  private sinceGain = 99;

  constructor() { for (const t of HUD_VERBS) this.slot(t); }

  private slot(tag: string): number {
    let i = this.tags.indexOf(tag);
    if (i < 0) { i = this.tags.length; this.tags.push(tag); this.fresh.push(1); this.last.push(-99); }
    return i;
  }

  /** Freshness of a verb (1 fresh .. 0.1 stale). */
  freshness(tag: string): number { const i = this.tags.indexOf(tag); return i < 0 ? 1 : this.fresh[i]; }

  /** Is a verb in the middle of being used (held / repeated)? */
  busy(tag: string): boolean { const i = this.tags.indexOf(tag); return i >= 0 && this.clock - this.last[i] < SAME_ACTION; }

  /** You used a move. Returns the Flow it banked. */
  verb(tag: string): number {
    const i = this.slot(tag);
    const gap = this.clock - this.last[i];
    this.last[i] = this.clock;
    if (gap < (tag === 'ult' ? 0.2 : SAME_ACTION)) return 0;
    const f = this.fresh[i];
    const g = (BASE[tag] ?? OTHER) * f;
    this.fresh[i] = Math.max(MIN_FRESH, f - STALE_STEP * this.staleMul);
    this.bank += g; this.bankT = 0;
    return g;
  }

  /** One of my hits landed: banked Flow pays out. */
  hit(): void {
    this.sinceHit = 0;
    if (this.bank > 0) { this.add(this.bank); this.bank = 0; }
  }

  /** A learned combo landed. */
  combo(): void { this.sinceHit = 0; this.add(COMBO_GAIN * this.comboMul); }

  /** A reaction I caused. */
  reaction(): void { this.add(REACTION_GAIN); }

  /** I took damage: lose some Flow, at most one tier's worth. */
  hurt(): void {
    const keep = FLOW_TIERS[Math.max(0, this.tier - 1)].at;
    this.v = Math.max(this.floor, Math.min(this.v, Math.max(keep, this.v - this.hurtLoss)));
    this.retier();
  }

  add(x: number): void {
    if (x <= 0) return;
    this.v = Math.min(100, this.v + x);
    // only a real gain pauses the drain (stale trickles don't)
    if (x >= 3) this.sinceGain = 0;
    this.retier();
  }

  update(dt: number): void {
    this.clock += dt;
    this.sinceHit += dt;
    this.sinceGain += dt;
    if ((this.bankT += dt) > BANK_LIFE) this.bank = 0;
    for (let i = 0; i < this.fresh.length; i++) {
      if (this.fresh[i] < 1 && this.clock - this.last[i] > RECOVER_AFTER) this.fresh[i] = Math.min(1, this.fresh[i] + RECOVER * dt);
    }
    let drain = this.extraDrain;
    if (this.sinceGain > GRACE) drain += DRAIN[this.tier];
    if (this.sinceHit > IDLE_AFTER) drain += IDLE_DRAIN;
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
    this.v = 0; this.tier = 0; this.bank = 0; this.sinceHit = 99;
    for (let i = 0; i < this.fresh.length; i++) { this.fresh[i] = 1; this.last[i] = -99; }
  }
}
