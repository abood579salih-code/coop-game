import { BURN_DPS, El, HEAVY, Rx, Src, St, STATUS_OF, STATUS_TIME, affinity, reactionFor } from './elements';
import { DIFF, Foe, ISLANDS, LEVEL, PLATFORMS, SIDE, WALLS, inPool, platformAt, platformTop, pushOutOfPillars, wallAt, wallBetween, wallGap, wallUp } from './level';
import { BURN_REACH, SHOCK_REACH } from './cover';
import type { Zone } from './zones';

/**
 * Enemy simulation. Only the host runs EnemySim; it sends compact snapshots that every
 * player (host included) feeds into the view in enemyView.ts.
 */

export interface FoeDef { hp: number; speed: number; r: number; dmg: number; range: number; cd: number; height: number }
export const FOES: Record<Foe, FoeDef> = {
  // damage raised ~25% (was 9 / 11 / 24 / 22) so fights threaten even with good play
  // lunges down a lane it shows you first: more damage than the old instant swipe, but you can sidestep it
  [Foe.Grunt]: { hp: 55, speed: 4.6, r: 0.6, dmg: 15, range: 4.2, cd: 1.6, height: 1.4 },
  [Foe.Spitter]: { hp: 42, speed: 3.4, r: 0.55, dmg: 14, range: 15, cd: 2.4, height: 1.8 },
  [Foe.Brute]: { hp: 300, speed: 2.4, r: 1.3, dmg: 30, range: 4.2, cd: 3.2, height: 2.8 },
  [Foe.Boss]: { hp: 2700, speed: 1.6, r: 3.2, dmg: 28, range: 9, cd: 2.3, height: 7 },
  // Shield bearer: blocks from the front until a heavy hit shatters the shield (or someone hits it from behind).
  [Foe.Bulwark]: { hp: 170, speed: 2.9, r: 0.95, dmg: 20, range: 2.8, cd: 1.9, height: 2.2 },
  // Armoured roller: shrugs off hits until it is launched and lands on its back.
  [Foe.Shellback]: { hp: 150, speed: 3.2, r: 1.0, dmg: 22, range: 12, cd: 3.4, height: 1.2 },
  // Flier: circles above ground attacks and dives; a heavy hit or wet wings bring it down.
  [Foe.Skywing]: { hp: 70, speed: 7.5, r: 0.75, dmg: 16, range: 12, cd: 3.2, height: 1.0 },
  // Mirror caster: raises a mirror against a move you keep spamming and throws it back.
  // Boss pylon: a crystal conductor the boss plants in phase 2; while any stands, the boss is shielded.
  [Foe.Pylon]: { hp: 150, speed: 0, r: 0.9, dmg: 14, range: 30, cd: 3.2, height: 4.2 },
  [Foe.Prism]: { hp: 95, speed: 2.8, r: 0.65, dmg: 12, range: 17, cd: 2.8, height: 2.4 },
};

/** How long a broken shield, a flipped shell and a downed flier stay open, and what they take while open. */
export const EXPOSE = {
  shieldDown: 6.5, shieldMul: 1.25,
  flipT: 3.5, flipMul: 2, armour: 0.3,
  downT: 4.5, downMul: 1.5, flyAlt: 5.5,
  mirrorHeat: 4, mirrorArm: 0.5, mirrorT: 4, mirrorRest: 2.5, mirrorOther: 1.3,
};
/** Flag bits in the snapshot (row field 10). Bits 5-7 hold the move a mirror is turned against. */
export const FL = { Shield: 1, Exposed: 2, Flying: 4, MirrorArm: 8, Mirror: 16, Champion: 1 << 15 };
/**
 * Elites (user, 2026-12-20: "too easy, make it more fun"): a few foes per wave carry one twist that changes
 * how you fight them, not just more health. Sent in flag bits 16-17 (Elite.*).
 *   Swift    faster on its feet and quicker to attack: keep moving
 *   Warded   body shots barely scratch it (x`ward`); crits, techniques and elemental moves get through: aim
 *   Volatile bursts where it dies after a short warning ring: don't finish it point-blank
 */
export const Elite = { None: 0, Swift: 1, Warded: 2, Volatile: 3 } as const;
export const ELITE = { hp: 1.35, speed: 1.4, cd: 0.7, ward: 0.35, blastR: 3.4, blastT: 0.9, blastDmg: 2.2 };
export const ELITE_SHIFT = 16;
/** The side-map champion is drawn (and hit) this much bigger than its kind. */
export const CHAMP_SCALE = 2.1;
/** Side-map champion: health multiplier over its kind, and how much faster it learns your habits. */
export const CHAMP = { hp: 15, heat: 0.55, adds: 2 };
/** Rising Tide: the flood starts below the floor and climbs this fast (m/s) up to `top` above the floor; damage while under it. */
export const TIDE = { rate: 0.11, top: 10.4, dps: 12, foeDps: 14 };
/** Boss-only flag bits: plates left on the heart in bits 8-10, then these. */
export const BFL = { Plates: 8, Charged: 1 << 11, Enraged: 1 << 12, Stunned: 1 << 13, Roar: 1 << 14 };
/** Boss tuning: plates on the heart, how long it stays open, damage taken in each state. */
/**
 * Boss vs party size (k = players - 1, 0..3): more players also means more of everything aimed at them, not
 * only more health (partyScale().boss). Plates: one more per extra player and slower to crack; shorter stun and
 * open windows; less from reactions; faster attacks; fans and spokes at every player; chasing strikes laid over
 * its other attacks; adds in the pylon phase. Tuned with a 1/2/4-bot simulation so a 4-player kill takes about
 * as long as a solo one and each player takes at least as much damage.
 */
export const BOSS_PARTY = { plates: 1, plateCd: 0.6, open: 0.2, stun: 0.25, react: 0.2, pace: 0.2, stagger: 0.5, adds: 1 };
export const BOSS = { plates: 5, plateCd: 0.35, openT: 6, platedMul: 0.5, openMul: 1.35, chargedMul: 0.3, stunT: 5, stunMul: 1.45, pylons: 3, ringMin: 0.62, ringTime: 22 };

/**
 * A boss hazard: something that erupts where it was telegraphed after `t` seconds.
 *  line   = a strip from (x, z) along (dx, dz) for `len` m, `w` wide (ground spikes, pylon arcs)
 *  strike = a circle of radius `w` at (x, z) (lightning / icicles from the sky)
 * Sent to every player as 9 floats: kind, x, y, z, dx, dz, len, w, t.
 */
export interface Hazard { k: number; x: number; y: number; z: number; dx: number; dz: number; len: number; w: number; t: number; dmg: number }
export const HZ = { Line: 1, Strike: 2, Arc: 3, Lunge: 4, Mortar: 5, Tide: 6 };

/**
 * How cleverly ordinary foes fight, per difficulty (index = DIFFICULTIES order). The point is that holding
 * the trigger on whatever is in front of you stops working:
 *   tokens   how many grunts may attack one player at once; the rest circle and wait (keeps fights readable)
 *   wind     grunt lunge wind-up (s): a lane lights up on the ground, then it lunges down it -> sidestep
 *   dodge    seconds between sidesteps when a foe keeps eating your basic shots; `dodgers` who may do it
 *   burst    basic hits in a short window that make a foe sidestep
 *   flank    grunts spread around and behind you instead of queuing in front
 *   still    seconds of standing in one spot before spitters lob mortars at you; `mortars` per volley
 */
export const SMARTS = [
  { tokens: 2, wind: 0.62, dodge: 4.5, burst: 3, dodgers: [Foe.Spitter, Foe.Prism], flank: false, still: 2.2, mortars: 1 },
  { tokens: 3, wind: 0.5, dodge: 3, burst: 2, dodgers: [Foe.Spitter, Foe.Prism, Foe.Grunt], flank: true, still: 1.4, mortars: 1 },
  { tokens: 3, wind: 0.42, dodge: 2, burst: 2, dodgers: [Foe.Spitter, Foe.Prism, Foe.Grunt, Foe.Bulwark], flank: true, still: 0.9, mortars: 3 },
];
const smarts = () => SMARTS[DIFF.id === 'nightmare' ? 2 : DIFF.id === 'hard' ? 1 : 0];
export const HZ_ROW = 9;

export interface Enemy {
  id: number; type: Foe; island: number;
  x: number; z: number; y: number; vx: number; vz: number; yaw: number;
  hp: number; max: number;
  status: number; burnT: number; soakT: number; staggerT: number; shockT: number;
  /** Jolt: a short element-free stun (no moves, windups cancelled). */
  joltT: number;
  cd: number; state: number; stateT: number; spawnT: number; phase: number; summoned: number; second: boolean; dummy: boolean; lift: number; vy: number; slowT?: number;
  /** Knockback taken recently (poise damage), and when it was last updated (sim clock). */
  poise?: number; poiseT?: number;
  /** Element this foe carries (-1 none): resists it, weak to the one that beats it. */
  attune: number;
  /** Bulwark: seconds until the shield grows back (0 = shield up). Shellback: seconds left on its back. */
  guard: number; flipT: number;
  /** Skywing: height above the ground, and seconds left knocked down. */
  alt: number; downT: number;
  /** Prism: heat per move kind, the move it is mirroring (-1 none), and the mirror's timer. */
  heat: number[]; mirror: number; mirrorT: number;
  /** Charge / dive direction and who it already hit. */
  dx: number; dz: number; struck: Set<string>;
  /** Boss: recent slams taken (decays), so slam spam loses its punch. */
  slamHeat: number;
  /** Boss: phase (0 opening, 1 pylons, 2 enraged), plates on the heart, timers, closing ring radius, last attacks. */
  /** Last player to hit it. */
  by?: string;
  bp?: number; pk?: number; plates?: number; plateCd?: number; openT?: number; stunT?: number; ring?: number; ringT?: number; atk?: string[]; strikesLeft?: number; strikeT?: number;
  /** Pylon: id of its boss. */
  owner?: number;
  /** Grunts: allowed to attack now (see SMARTS.tokens), and who it is after. */
  token?: boolean; tgt?: string;
  /** Basic hits taken in the current burst, when the burst started (sim clock), and sidestep cooldown. */
  hb?: number; hbT?: number; dodgeCd?: number;
  /** Height of the ground it stands on (area floor or a platform top), and time left in a leap. */
  floor?: number; leapT?: number;
  /** The side map's champion (bigger, much tougher, learns faster, extra attacks). */
  champ?: boolean;
  /** Elite twist (Elite.*), and whether it holds a perch on an upper tier. */
  elite?: number; perch?: boolean;
}

/**
 * Knockback resistance (poise). Every push adds its strength to the enemy's poise damage, which bleeds off
 * over ~2 s. The more poise damage, the less the next push moves it: one strong push or two normal ones land
 * fully, then the enemy plants its feet (at least 15% of a push still gets through). Bosses ignore knockback.
 */
export const POISE = { per: 4.5, floor: 0.15, decay: 0.9 };
/** How much of a push lands with this much poise damage already taken. */
export function poiseScale(acc: number): number { return Math.max(POISE.floor, Math.pow(0.5, acc / POISE.per)); }
/** Poise damage left after `dt` seconds. */
export function poiseDecay(acc: number, dt: number): number { return acc * Math.exp(-dt / POISE.decay); }

export interface Orb { id: number; x: number; y: number; z: number; vx: number; vz: number; vy?: number; life: number; dmg: number; big: number }

export interface TargetPlayer { id: string; x: number; y: number; z: number; down: boolean }

export interface ReactionEvent { rx: Rx; x: number; y: number; z: number; by: string; chain?: number[] }

/** Something hurt a player: host sends this to that player. `knock` pushes them away from x,z. */
export interface HurtEvent { to: string; dmg: number; x: number; z: number; knock: number }

/** Snapshot row layout (floats). */
export const ROW = 12; // id, type, x, z, y, hpFrac, status, state|phase<<4, yaw, attune+1, flags (FL | mirror<<5 | boss bits), aux (boss: closing ring radius)
export const ORB_ROW = 5; // x, y, z, big, id

const STATE_MOVE = 0, STATE_WINDUP = 1, STATE_SLAM = 2, STATE_VOLLEY = 3, STATE_LINES = 4, STATE_STRIKES = 5, STATE_ROAR = 6, STATE_STUN = 7;
export const BOSS_STATES = { MOVE: STATE_MOVE, WINDUP: STATE_WINDUP, SLAM: STATE_SLAM, VOLLEY: STATE_VOLLEY, LINES: STATE_LINES, STRIKES: STATE_STRIKES, ROAR: STATE_ROAR, STUN: STATE_STUN };

export class EnemySim {
  enemies: Enemy[] = [];
  orbs: Orb[] = [];
  private nextId = 1;
  private nextOrb = 1;
  private clock = 0;
  reactions: ReactionEvent[] = [];
  hurts: HurtEvent[] = [];
  /** Who landed the last hit on each foe that died this frame (host stats: kills). */
  kills: string[] = [];
  shockwaves: { x: number; y: number; z: number; r: number; speed: number; maxR: number; dmg: number; hit: Set<string> }[] = [];
  onSummon: (island: number, count: number) => void = () => {};

  spawn(type: Foe, island: number, scale: number, x?: number, z?: number): Enemy {
    const isl = ISLANDS[island];
    // harder tiers swap some grunts for this level's specialists
    if (type === Foe.Grunt && LEVEL.specials.length && x === undefined && Math.random() < DIFF.swap) type = LEVEL.specials[Math.floor(Math.random() * LEVEL.specials.length)];
    const a = Math.random() * Math.PI * 2;
    const d = type === Foe.Boss ? 0 : isl.r * (0.45 + Math.random() * 0.4);
    const def = FOES[type];
    const max = Math.round(def.hp * scale);
    const e: Enemy = {
      id: this.nextId++, type, island,
      x: x ?? (type === Foe.Boss ? isl.x : isl.x + Math.cos(a) * d),
      z: z ?? (type === Foe.Boss ? isl.z - 12 : isl.z + Math.sin(a) * d),
      y: isl.y, vx: 0, vz: 0, yaw: 0, hp: max, max,
      status: 0, burnT: 0, soakT: 0, staggerT: 0, shockT: 0, joltT: 0,
      cd: 1 + Math.random(), state: 0, stateT: 0, spawnT: 0.9, phase: 0, summoned: 0, second: false, dummy: false, lift: 0, vy: 0,
      attune: type !== Foe.Boss && LEVEL.attunes.length && Math.random() < LEVEL.attuneChance + DIFF.attune ? LEVEL.attunes[Math.floor(Math.random() * LEVEL.attunes.length)] : -1,
      guard: 0, flipT: 0, alt: type === Foe.Skywing ? EXPOSE.flyAlt : 0, downT: 0,
      heat: [0, 0, 0, 0, 0, 0], mirror: -1, mirrorT: 0, dx: 0, dz: 1, struck: new Set(), slamHeat: 0,
    };
    e.hp = e.max = Math.round(def.hp * scale * LEVEL.hp * DIFF.hp);
    if (type === Foe.Prism && isl.side && SIDE.kind === 'duel' && !this.enemies.some((q) => q.champ)) {
      e.champ = true; e.hp = e.max = Math.round(e.max * CHAMP.hp); e.attune = LEVEL.bossAttune; e.x = isl.x; e.z = isl.z - isl.r * 0.4; e.atk = [];
    }
    // ranged foes take the high ground where an area has an upper tier: climb up, or bring them down
    if ((type === Foe.Spitter || type === Foe.Prism) && x === undefined && !e.champ) {
      const tops = PLATFORMS.filter((p) => p.tier && p.island === island && p.w! >= 6);
      if (tops.length && Math.random() < 0.6) {
        const t = tops[Math.floor(Math.random() * tops.length)], along = (Math.random() - 0.5) * (t.w! - 2), c = Math.cos(t.yaw ?? 0), sn = Math.sin(t.yaw ?? 0);
        e.x = t.x + along * c; e.z = t.z - along * sn; e.floor = platformTop(t); e.y = e.floor; e.perch = true;
      }
    }
    if (type === Foe.Boss) { e.attune = LEVEL.bossAttune; e.bp = 0; e.plates = BOSS.plates; e.plateCd = 0; e.openT = 0; e.stunT = 0; e.ring = isl.r; e.ringT = 0; e.atk = []; e.strikesLeft = 0; e.strikeT = 0; }
    this.enemies.push(e);
    return e;
  }

  /** Give `n` of these fresh foes an elite twist (never bosses, pylons, dummies or the champion). */
  promote(list: Enemy[], n: number): void {
    const pool = list.filter((e) => e.type !== Foe.Boss && e.type !== Foe.Pylon && !e.dummy && !e.champ && !e.elite);
    for (let k = 0; k < n && pool.length; k++) {
      const e = pool.splice(Math.floor(Math.random() * pool.length), 1)[0];
      // Shellbacks and Bulwarks already ask for a special answer: they only get Swift
      const kinds = e.type === Foe.Shellback || e.type === Foe.Bulwark ? [Elite.Swift] : [Elite.Swift, Elite.Warded, Elite.Volatile];
      e.elite = kinds[Math.floor(Math.random() * kinds.length)];
      e.hp = e.max = Math.round(e.max * ELITE.hp);
    }
  }

  clear(): void { this.enemies = []; this.orbs = []; this.shockwaves = []; this.hazards = []; this.stopFlood(); }

  /**
   * Damage from a player. Returns the damage actually dealt (after shock bonus).
   * `src` is the kind of move (Src); without it, heavy hits count as techniques and the rest as basics.
   */
  hit(id: number, el: El, dmg: number, by: string, sx: number, sz: number, knock: number, src = -1, crit = false): number {
    const e = this.enemies.find((q) => q.id === id);
    if (!e || e.hp <= 0) return 0;
    e.by = by;
    const heavy = dmg >= HEAVY.dmg || knock >= HEAVY.knock;
    if (src < 0) src = heavy ? Src.Tech : Src.Basic;
    if (src === Src.Basic) this.maybeDodge(e, sx, sz);
    let mul = affinity(e.attune, el).mul;
    if (e.elite === Elite.Warded && src === Src.Basic && !crit) mul *= ELITE.ward;

    switch (e.type) {
      case Foe.Bulwark:
        if (!e.guard) {
          if (this.fromFront(e, by, sx, sz)) {
            if (!heavy) return this.damage(e, dmg * 0.08); // glances off the shield
            // shattered: staggered, open for a while
            e.guard = EXPOSE.shieldDown; e.state = STATE_MOVE; e.stateT = 0;
            e.status |= St.Stagger; e.staggerT = 1.6;
          } else mul *= 1.15; // hit in the back
        } else mul *= EXPOSE.shieldMul;
        break;
      case Foe.Shellback: mul *= e.flipT > 0 ? EXPOSE.flipMul : EXPOSE.armour; break;
      case Foe.Skywing:
        if (e.downT > 0) mul *= EXPOSE.downMul;
        else if (heavy || el === El.Water) this.ground(e);
        break;
      case Foe.Prism:
        if (e.mirrorT > 0 && e.mirrorT <= EXPOSE.mirrorT && src === e.mirror) { this.reflect(e, by, dmg); return 0; }
        if (e.mirrorT > 0) mul *= EXPOSE.mirrorOther;
        if (e.champ && e.state === STATE_STUN) mul *= 1.4; // punish its recovery after a lunge
        e.heat[src] += src === Src.Basic ? 0.5 : 1;
        break;
      case Foe.Boss: {
        if (src === Src.Slam) { mul *= Math.pow(0.5, e.slamHeat); e.slamHeat += 1; }
        if (e.state === STATE_ROAR) return 0;
        if (this.pylonsOf(e) > 0) { mul *= BOSS.chargedMul; break; }
        if (e.stunT! > 0) { mul *= BOSS.stunMul; break; }
        if (e.plates! > 0) {
          mul *= BOSS.platedMul;
          // heavy hits crack a plate off the heart (one per hit, a short gap so one blast can't strip them all)
          if (heavy && e.plateCd! <= 0) { const k = this.partyK(); e.plates!--; e.plateCd = BOSS.plateCd * (1 + BOSS_PARTY.plateCd * k); if (!e.plates) e.openT = BOSS.openT / (1 + BOSS_PARTY.open * k); }
        } else mul *= BOSS.openMul;
        break;
      }
      case Foe.Pylon: if (heavy) mul *= 1.4; break;
    }
    if (e.attune === el) el = -1 as El; // no status from its own element
    const rx = el < 0 ? Rx.None : reactionFor(el, e.status);
    let dealt = this.damage(e, dmg * mul);
    const armoured = e.type === Foe.Shellback && e.flipT <= 0;
    if (knock > 0 && e.type !== Foe.Boss && e.type !== Foe.Pylon) this.knock(e, sx, sz, knock * (e.type === Foe.Brute || armoured ? 0.3 : e.type === Foe.Bulwark && !e.guard ? 0.15 : 1));
    if (rx !== Rx.None) dealt += this.react(e, rx, by);
    if (rx !== Rx.Steam && el >= 0) this.apply(e, el);
    return dealt;
  }

  /** Is the attacker in front of a shield bearer? Uses the hit's source point, or the attacker if the source is on top of it. */
  private fromFront(e: Enemy, by: string, sx: number, sz: number): boolean {
    let ax = sx, az = sz;
    if ((sx - e.x) ** 2 + (sz - e.z) ** 2 < 2.5) {
      const p = this.lastPlayers.find((q) => q.id === by);
      if (p) { ax = p.x; az = p.z; }
    }
    const dx = ax - e.x, dz = az - e.z, d = Math.hypot(dx, dz) || 1;
    return (dx / d) * Math.sin(e.yaw) + (dz / d) * Math.cos(e.yaw) > 0.15;
  }

  /** Knock a flier out of the air. */
  private ground(e: Enemy): void {
    if (e.type !== Foe.Skywing || e.downT > 0) return;
    e.downT = EXPOSE.downT; e.state = STATE_MOVE; e.cd = Math.max(e.cd, 1);
    e.status |= St.Stagger; e.staggerT = 1.2;
  }

  /** The mirror throws the move back at whoever used it. */
  private reflect(e: Enemy, by: string, dmg: number): void {
    const p = this.lastPlayers.find((q) => q.id === by);
    if (!p || this.orbs.length > 120) return;
    this.shoot(e, p.x, p.z, 22, Math.min(18, 5 + dmg * 0.25) * LEVEL.dmg, 0, 0);
  }

  private damage(e: Enemy, dmg: number): number {
    const d = dmg * (e.status & St.Shock ? 1.2 : 1) * (e.lift > 0.4 ? 1.25 : 1);
    e.hp -= d;
    return d;
  }

  private apply(e: Enemy, el: El): void {
    const s = STATUS_OF[el];
    if (!s) return;
    e.status |= s;
    if (s === St.Burn) e.burnT = STATUS_TIME;
    if (s === St.Soak) e.soakT = STATUS_TIME;
    if (s === St.Stagger) { e.staggerT = e.type === Foe.Boss ? 1 / (1 + BOSS_PARTY.stagger * this.partyK()) : 1.6; if (e.state === STATE_WINDUP && e.type !== Foe.Boss) e.state = STATE_MOVE; }
    if (s === St.Shock) e.shockT = STATUS_TIME;
    if (s === St.Soak && e.type === Foe.Skywing) this.ground(e); // wet wings
  }

  /**
   * Jolt: a short stun with no element (no status, no reaction, attunement ignored). Cancels a windup and
   * blocks attacks while it lasts. Bosses and pylons shrug it off; the Mirror Champion takes half.
   */
  jolt(id: number, t = 0.5): void {
    const e = this.enemies.find((q) => q.id === id);
    if (!e || e.hp <= 0 || e.type === Foe.Boss || e.type === Foe.Pylon || e.dummy) return;
    const d = e.champ ? t * 0.5 : t;
    e.joltT = Math.max(e.joltT, d);
    if (e.state === STATE_WINDUP) { e.state = STATE_MOVE; e.stateT = 0; e.leapT = 0; e.cd = Math.max(e.cd, d + 0.3); }
  }

  /** Throw an enemy into the air (water whip finisher, tornadoes, geysers). Airborne foes can't act and take +25%. */
  launch(id: number, v: number): void {
    const e = this.enemies.find((q) => q.id === id);
    if (!e || e.type === Foe.Boss || e.type === Foe.Pylon || e.dummy) return;
    if (e.type === Foe.Skywing) { if (v >= HEAVY.up) this.ground(e); return; }
    if (e.type === Foe.Shellback && v >= HEAVY.up && e.flipT <= 0) { e.flipT = EXPOSE.flipT; e.state = STATE_MOVE; e.cd = Math.max(e.cd, 1.2); }
    e.vy = Math.max(e.vy, e.type === Foe.Brute || e.type === Foe.Bulwark ? v * 0.5 : v);
    if (e.lift <= 0) e.lift = 0.01;
  }

  /** Ground effects, applied by the host a few times a second. */
  /**
   * Mirror Duel champion: a Prism grown huge. It learns the move you lean on fast (and throws it back), and
   * mixes three telegraphed attacks, never the same twice running:
   *   fan      five shards in a spread             -> strafe through the gaps
   *   lunge    a long lane lights up, then it dashes down it, then stands dazed (hit it then: +40%)
   *   strikes  a circle under every player         -> keep moving
   * At 2/3 and 1/3 health it splits off two ordinary prisms.
   */
  private champThink(e: Enemy, tgt: TargetPlayer | null, dist: number, dt: number, dmg: number): void {
    const isl = ISLANDS[e.island], frac = e.hp / e.max;
    if ((e.phase === 0 && frac < 0.66) || (e.phase === 1 && frac < 0.33)) {
      e.phase++;
      for (let k = 0; k < CHAMP.adds; k++) { const a = Math.random() * Math.PI * 2; this.spawn(Foe.Prism, e.island, 1, e.x + Math.sin(a) * 4, e.z + Math.cos(a) * 4); }
    }
    if (e.state === STATE_MOVE) {
      if (!tgt || e.cd > 0 || e.status & St.Stagger) return;
      const last = e.atk!, kinds = ['fan', 'lunge', 'strikes'].filter((a) => a !== last[last.length - 1]);
      const a = kinds[Math.floor(Math.random() * kinds.length)];
      last.push(a); if (last.length > 4) last.shift();
      e.state = STATE_WINDUP;
      const fl = e.floor ?? isl.y;
      if (a === 'fan') e.stateT = 0.55;
      else if (a === 'lunge') {
        const d = dist || 1; e.dx = (tgt.x - e.x) / d; e.dz = (tgt.z - e.z) / d; e.yaw = Math.atan2(e.dx, e.dz);
        e.stateT = 0.8;
        this.hazard({ k: HZ.Lunge, x: e.x, y: fl, z: e.z, dx: e.dx, dz: e.dz, len: 12, w: 1.5, t: 0.85, dmg: dmg * 1.6 });
      } else {
        e.stateT = 0.3;
        for (const p of this.lastPlayers) if (!p.down && (p.x - isl.x) ** 2 + (p.z - isl.z) ** 2 < (isl.r + 2) ** 2) this.hazard({ k: HZ.Strike, x: p.x, y: p.y, z: p.z, dx: 0, dz: 1, len: 0, w: 2.6, t: 1.2, dmg: dmg * 1.3 });
      }
    } else if (e.state === STATE_WINDUP) {
      if (e.atk![e.atk!.length - 1] === 'lunge') e.yaw = Math.atan2(e.dx, e.dz);
      if ((e.stateT -= dt) > 0) return;
      const a = e.atk![e.atk!.length - 1];
      if (a === 'lunge') { e.vx = e.dx * 60; e.vz = e.dz * 60; e.state = STATE_SLAM; e.stateT = 0.3; return; }
      if (a === 'fan' && tgt) { const [ax, az] = this.aim(e, tgt, 14); for (let k = -2; k <= 2; k++) this.shoot(e, ax, az, 14, dmg, k * 0.15); }
      e.state = STATE_MOVE; e.cd = (DIFF.smart ? 1.3 : 1.7) * DIFF.cd;
    } else if (e.state === STATE_SLAM && (e.stateT -= dt) <= 0) { e.state = STATE_STUN; e.stateT = 0.9; }
    else if (e.state === STATE_STUN && (e.stateT -= dt) <= 0) { e.state = STATE_MOVE; e.cd = 1.1 * DIFF.cd; }
  }

  /** Rising Tide flood (host): its height, and timers for damage ticks and syncing the level to everyone. */
  flood: { island: number; y: number } | null = null;
  private floodAcc = 0;
  startFlood(island: number): void { this.flood = { island, y: ISLANDS[island].y - 0.6 }; this.floodAcc = 0; this.tideEvent(); }
  stopFlood(): void {
    if (!this.flood) return;
    this.flood.y = ISLANDS[this.flood.island].y - 3; // drained
    this.tideEvent(); this.flood = null;
  }
  private tideEvent(): void {
    const f = this.flood!, isl = ISLANDS[f.island];
    this.hazardEvents.push({ k: HZ.Tide, x: isl.x, y: f.y, z: isl.z, dx: 0, dz: 1, len: 0, w: isl.r, t: 0.01, dmg: 0 });
  }
  private tickFlood(dt: number): void {
    const f = this.flood;
    if (!f) return;
    const isl = ISLANDS[f.island];
    f.y = Math.min(isl.y + TIDE.top, f.y + TIDE.rate * dt);
    if ((this.floodAcc += dt) < 0.5) return;
    this.floodAcc = 0;
    this.tideEvent();
    for (const p of this.lastPlayers) {
      if (p.down || p.y > f.y - 0.2 || (p.x - isl.x) ** 2 + (p.z - isl.z) ** 2 > (isl.r + 2) ** 2) continue;
      this.hurts.push({ to: p.id, dmg: TIDE.dps * 0.5 * DIFF.dmg, x: p.x, z: p.z, knock: 0 });
    }
    for (const e of this.enemies) if (e.island === f.island && e.alt < 1 && e.y < f.y - 0.2 && e.hp > 0) { this.apply(e, El.Water); this.damage(e, TIDE.foeDps * 0.5); }
  }

  /**
   * Grunt footwork. With a token: close in to lunge range. Without: hold a ring around the player and wait
   * (on Hard+ spread out to the sides and behind). A player who stands still gets the ring pulled in tight.
   */
  private gruntMove(e: Enemy, tgt: TargetPlayer, dist: number): [number, number] {
    const dx = tgt.x - e.x, dz = tgt.z - e.z, d = dist || 1;
    if (e.token) return dist > 3.4 ? [dx / d, dz / d] : [(-dz / d) * 0.35 * (e.id % 2 ? 1 : -1), (dx / d) * 0.35 * (e.id % 2 ? 1 : -1)];
    const S = smarts(), camp = (this.still.get(tgt.id)?.t ?? 0) > S.still;
    const ring = camp ? 4 : 6.5 + (e.id % 3) * 0.8;
    let ang = Math.atan2(e.x - tgt.x, e.z - tgt.z);
    if (S.flank) {
      // drift round to the far side of whoever is attacking from the front
      let front = 0, n = 0;
      for (const q of this.enemies) if (q.token && q.tgt === tgt.id && q.type === Foe.Grunt) { front += Math.atan2(q.x - tgt.x, q.z - tgt.z); n++; }
      if (n) {
        const want = front / n + Math.PI + ((e.id % 5) - 2) * 0.55;
        let da = want - ang; da = Math.atan2(Math.sin(da), Math.cos(da));
        ang += Math.max(-0.6, Math.min(0.6, da));
      }
    } else ang += 0.25 * (e.id % 2 ? 1 : -1);
    const px = tgt.x + Math.sin(ang) * ring - e.x, pz = tgt.z + Math.cos(ang) * ring - e.z, pl = Math.hypot(px, pz);
    if (pl < 0.6) return [0, 0];
    const sp = Math.min(1, pl / 2);
    return [(px / pl) * sp, (pz / pl) * sp];
  }

  /**
   * A foe that keeps eating the same stream of basic shots steps out of it (sideways to the shooter),
   * so spraying one target wastes shots; aim, lead, or switch to a move that can't be sidestepped.
   */
  private maybeDodge(e: Enemy, sx: number, sz: number): void {
    const S = smarts();
    if (e.dummy || !S.dodgers.includes(e.type) || e.lift > 0.3 || e.status & St.Stagger || e.state !== STATE_MOVE || (e.slowT ?? 0) > 0) return;
    if (this.clock - (e.hbT ?? -9) > 0.9) { e.hb = 0; e.hbT = this.clock; }
    e.hb = (e.hb ?? 0) + 1;
    if (e.hb < S.burst || (e.dodgeCd ?? 0) > this.clock) return;
    e.hb = 0; e.dodgeCd = this.clock + S.dodge * (0.85 + Math.random() * 0.3);
    const ax = e.x - sx, az = e.z - sz, l = Math.hypot(ax, az) || 1;
    let side = Math.random() < 0.5 ? 1 : -1;
    // step toward open ground: away from the edge of the area
    const isl = ISLANDS[e.island], px = (-az / l) * side, pz = (ax / l) * side;
    if ((e.x + px * 3 - isl.x) ** 2 + (e.z + pz * 3 - isl.z) ** 2 > (isl.r - 2) ** 2) side = -side;
    e.vx += (-az / l) * side * 15; e.vz += (ax / l) * side * 15;
  }

  /** How long each player has stayed inside a small spot (campers get mortared). */
  private still = new Map<string, { x: number; z: number; t: number }>();
  private trackStill(players: TargetPlayer[], dt: number): void {
    for (const p of players) {
      const s = this.still.get(p.id);
      if (!s || p.down || (p.x - s.x) ** 2 + (p.z - s.z) ** 2 > 1.6 * 1.6) this.still.set(p.id, { x: p.x, z: p.z, t: 0 });
      else s.t += dt;
    }
  }

  /** Hand out attack tokens: per player, the nearest few grunts may attack; the others circle. */
  private assignTokens(): void {
    const S = smarts(), by = new Map<string, Enemy[]>();
    for (const e of this.enemies) if (e.type === Foe.Grunt && !e.dummy && e.hp > 0 && e.tgt) { let l = by.get(e.tgt); if (!l) by.set(e.tgt, l = []); l.push(e); }
    for (const [id, list] of by) {
      const p = this.lastPlayers.find((q) => q.id === id);
      if (!p) continue;
      const busy = (e: Enemy) => e.state !== STATE_MOVE ? 0 : 1; // mid-attack keeps its token
      list.sort((a, b) => busy(a) - busy(b) || ((a.x - p.x) ** 2 + (a.z - p.z) ** 2) - ((b.x - p.x) ** 2 + (b.z - p.z) ** 2));
      list.forEach((e, i) => { e.token = i < S.tokens; });
    }
  }

  /** Burning wood burns foes next to it; charged metal shocks every foe around it. Called with zoneTick. */
  coverTick(dt: number): void {
    for (const w of WALLS) {
      const burning = w.mat === 'wood' && wallUp(w) && w.burn, charged = w.mat === 'metal' && w.charge;
      if (!burning && !charged) continue;
      const reach = burning ? BURN_REACH : SHOCK_REACH, y = ISLANDS[w.island].y;
      for (const e of this.enemies) {
        if (e.hp <= 0 || e.dummy || Math.abs(e.y - y) > 4) continue;
        if (wallGap(w, e.x, e.z).d > reach + FOES[e.type].r) continue;
        if (burning) { this.apply(e, El.Fire); this.damage(e, 12 * dt); }
        else { this.apply(e, El.Lightning); this.damage(e, (e.status & St.Soak ? 30 : 18) * dt); }
      }
    }
  }

  zoneTick(zones: Zone[], dt: number): void {
    this.coverTick(dt);
    for (const z of zones) {
      if (z.k === 'pillar' || z.k === 'rubble') continue;
      for (const e of this.enemies) {
        if (e.hp <= 0 || e.dummy && z.k === 'wind') continue;
        const dx = z.x - e.x, dz = z.z - e.z, d2 = dx * dx + dz * dz, rr = z.r + FOES[e.type].r * 0.5;
        if (d2 > rr * rr || Math.abs(e.y - z.y) > 3 + (z.k === 'wind' ? 6 : 0)) continue;
        if (z.k === 'wind' && e.type === Foe.Skywing) { this.ground(e); continue; } // a tornado slaps fliers down
        switch (z.k) {
          case 'fire': this.apply(e, El.Fire); this.damage(e, 10 * dt); break;
          case 'water': this.apply(e, El.Water); break;
          case 'shock': this.apply(e, El.Lightning); this.damage(e, 8 * dt); break;
          case 'charged': this.apply(e, El.Water); this.apply(e, El.Lightning); this.damage(e, 22 * dt); break;
          case 'steam': this.damage(e, 16 * dt); break;
          case 'mud': { this.apply(e, El.Water); const f = Math.exp(-7 * dt); e.vx *= f; e.vz *= f; e.slowT = Math.max(e.slowT ?? 0, 0.4); break; }
          case 'wind': {
            if (e.type !== Foe.Boss) {
              const d = Math.sqrt(d2) || 1;
              e.vx += (dx / d) * 14 * dt; e.vz += (dz / d) * 14 * dt;
              if (e.type !== Foe.Brute && e.lift < 2.5) { e.vy = Math.max(e.vy, 5); if (e.lift <= 0) e.lift = 0.01; }
            }
            this.damage(e, 8 * dt);
            if (z.carry === 'fire') { this.apply(e, El.Fire); this.damage(e, 14 * dt); }
            if (z.carry === 'water') this.apply(e, El.Water);
            if (z.carry === 'shock') { this.apply(e, El.Lightning); this.damage(e, 14 * dt); }
            break;
          }
        }
      }
    }
  }

  private knock(e: Enemy, sx: number, sz: number, k: number): void {
    const dx = e.x - sx, dz = e.z - sz, d = Math.hypot(dx, dz) || 1;
    // poise: repeated pushes within a couple of seconds land weaker and weaker (no pushing anyone forever)
    const acc = k > 0 ? poiseDecay(e.poise ?? 0, this.clock - (e.poiseT ?? this.clock)) : 0;
    const s = k > 0 ? poiseScale(acc) : 1;
    if (k > 0) { e.poise = acc + k; e.poiseT = this.clock; }
    // braced: leaning into the push slows it down instead (pinned by a gale, a stream, a wave)
    if (s < 0.3) e.slowT = Math.max(e.slowT ?? 0, 0.25);
    e.vx += (dx / d) * k * s; e.vz += (dz / d) * k * s;
  }

  private near(x: number, z: number, r: number): Enemy[] {
    return this.enemies.filter((q) => q.hp > 0 && (q.x - x) ** 2 + (q.z - z) ** 2 < (r + FOES[q.type].r) ** 2);
  }

  /** Reaction effects. Secondary damage never triggers further reactions. */
  private react(e: Enemy, rx: Rx, by: string): number {
    const ev: ReactionEvent = { rx, x: e.x, y: e.y + 1, z: e.z, by };
    let extra = 0;
    const boss = e.type === Foe.Boss ? 2 / (1 + BOSS_PARTY.react * this.partyK()) : 1; // the boss's crystal core takes double from reactions (less in a big party)
    switch (rx) {
      case Rx.Conduct: {
        extra += this.damage(e, 22 * boss);
        e.status &= ~St.Soak; e.soakT = 0;
        ev.chain = [];
        for (const q of this.near(e.x, e.z, 11)) {
          if (q === e || !(q.status & St.Soak)) continue;
          this.damage(q, 28); this.apply(q, El.Lightning);
          q.status &= ~St.Soak; q.soakT = 0;
          ev.chain.push(q.x, q.y + 1, q.z);
        }
        break;
      }
      case Rx.Steam:
        e.status &= ~(St.Soak | St.Burn); e.soakT = e.burnT = 0;
        for (const q of this.near(e.x, e.z, 4.5)) extra += q === e ? this.damage(q, 45 * boss) : (this.damage(q, 45), 0);
        break;
      case Rx.Magma:
        e.status &= ~St.Stagger; e.staggerT = 0;
        for (const q of this.near(e.x, e.z, 4)) { extra += q === e ? this.damage(q, 32 * boss) : (this.damage(q, 32), 0); this.apply(q, El.Fire); }
        break;
      case Rx.Overload:
        e.status &= ~St.Burn; e.burnT = 0;
        for (const q of this.near(e.x, e.z, 5.5)) {
          extra += q === e ? this.damage(q, 55 * boss) : (this.damage(q, 55), 0);
          if (q.type !== Foe.Boss) this.knock(q, e.x, e.z, 9);
        }
        break;
      case Rx.Swirl: {
        // Air spreads whatever the target carries to everything around it
        const carried = e.status & (St.Burn | St.Soak | St.Shock);
        extra += this.damage(e, 25 * boss);
        for (const q of this.near(e.x, e.z, 7)) {
          if (q === e) continue;
          this.damage(q, 18);
          if (carried & St.Burn) this.apply(q, El.Fire);
          if (carried & St.Soak) this.apply(q, El.Water);
          if (carried & St.Shock) this.apply(q, El.Lightning);
          if (q.type !== Foe.Boss) this.knock(q, e.x, e.z, -4);
        }
        break;
      }
      case Rx.Mud:
        for (const q of this.near(e.x, e.z, 5.5)) { extra += q === e ? this.damage(q, 20 * boss) : (this.damage(q, 20), 0); q.status |= St.Stagger | St.Soak; q.staggerT = 3.5; q.soakT = STATUS_TIME; }
        break;
    }
    this.reactions.push(ev);
    return extra;
  }

  update(dt: number, players: TargetPlayer[], difficulty: number): void {
    this.lastPlayers = players;
    this.dtNow = dt;
    this.trackPlayers(players, dt);
    this.tickHazards(dt);
    this.clock += dt;
    const alive = players.filter((p) => !p.down);
    this.trackStill(players, dt);
    this.tickFlood(dt);
    this.assignTokens();
    for (const e of this.enemies) {
      if (e.hp <= 0) continue;
      const def = FOES[e.type];
      const isl = ISLANDS[e.island];
      // statuses
      if (e.burnT > 0) { e.burnT -= dt; e.hp -= BURN_DPS * dt; if (e.burnT <= 0) e.status &= ~St.Burn; }
      if (e.soakT > 0) { e.soakT -= dt; if (e.soakT <= 0) e.status &= ~St.Soak; }
      if (e.staggerT > 0) { e.staggerT -= dt; if (e.staggerT <= 0) e.status &= ~St.Stagger; }
      if (e.shockT > 0) { e.shockT -= dt; if (e.shockT <= 0) e.status &= ~St.Shock; }
      if (inPool(e.x, e.z) && e.alt < 1) { e.status |= St.Soak; e.soakT = STATUS_TIME; }
      this.tickSpecial(e, dt);
      if (e.spawnT > 0) { e.spawnT -= dt; continue; }
      if (e.lift > 0) {
        e.vy -= 22 * dt; e.lift += e.vy * dt;
        if (e.lift <= 0) { e.lift = 0; e.vy = 0; }
      }
      if (e.dummy) { e.hp = Math.min(e.max, e.hp + e.max * 0.25 * dt); if (e.hp < 1) e.hp = 1; continue; }

      // nearest living player on the same island
      let tgt: TargetPlayer | null = null, best = 1e9;
      for (const p of alive) {
        const d = (p.x - e.x) ** 2 + (p.z - e.z) ** 2;
        const up = p.y - isl.y, onTier = up > -1 && up < 7 && (p.x - isl.x) ** 2 + (p.z - isl.z) ** 2 < (isl.r + 2) ** 2;
        if (d < best && (Math.abs(up) < 4 + (e.type === Foe.Skywing ? 6 : 0) || onTier)) { best = d; tgt = p; }
      }
      const dist = Math.sqrt(best);
      e.tgt = tgt?.id;
      const slow = (e.status & St.Stagger ? 0.35 : 1) * (e.status & St.Soak ? 0.75 : 1);
      let mx = 0, mz = 0;
      if (tgt) {
        const dx = tgt.x - e.x, dz = tgt.z - e.z, d = dist || 1;
        if (e.type === Foe.Bulwark) {
          // turns slowly behind its shield, so a teammate can get around it
          let dy = Math.atan2(dx, dz) - e.yaw; dy = Math.atan2(Math.sin(dy), Math.cos(dy));
          const turn = (e.guard ? 4 : 1.5) * dt;
          e.yaw += Math.max(-turn, Math.min(turn, dy));
          e.yaw = Math.atan2(Math.sin(e.yaw), Math.cos(e.yaw));
          if (e.state === STATE_MOVE && dist > def.range * 0.8) { mx = Math.sin(e.yaw); mz = Math.cos(e.yaw); }
        } else e.yaw = Math.atan2(dx, dz);
        if (e.type === Foe.Bulwark) { /* moved above */ }
        else if (e.type === Foe.Shellback) {
          if (e.flipT > 0) { /* stuck on its back */ }
          else if (e.state === STATE_SLAM) { mx = e.dx * 4.5; mz = e.dz * 4.5; e.yaw = Math.atan2(e.dx, e.dz); } // rolling
          else if (e.state === STATE_MOVE && dist > 6) { mx = dx / d; mz = dz / d; }
        } else if (e.type === Foe.Skywing) {
          if (e.downT > 0) { /* on the ground */ }
          else if (e.state === STATE_SLAM) { mx = e.dx * 2.6; mz = e.dz * 2.6; e.yaw = Math.atan2(e.dx, e.dz); } // diving
          else if (e.state === STATE_MOVE) {
            // circle the target out of reach
            const want = dist > 10 ? 1 : dist < 7 ? -0.7 : 0, side = e.id % 2 ? 1 : -1;
            mx = (dx / d) * want - (dz / d) * 0.8 * side; mz = (dz / d) * want + (dx / d) * 0.8 * side;
          }
        } else if (e.type === Foe.Spitter || e.type === Foe.Prism) {
          const far = e.champ ? 10 : e.type === Foe.Prism ? 15 : 13, near = e.champ ? 5 : e.type === Foe.Prism ? 9 : 8;
          const want = dist > far ? 1 : dist < near ? -1 : 0.25; // keep their distance, strafe a little
          if (e.state !== STATE_WINDUP) { mx = (dx / d) * want - (dz / d) * 0.5; mz = (dz / d) * want + (dx / d) * 0.5; }
        } else if (e.type === Foe.Grunt) {
          if (e.state === STATE_MOVE) [mx, mz] = this.gruntMove(e, tgt, dist);
        } else if (e.state === STATE_MOVE && dist > def.range * 0.7) { mx = dx / d; mz = dz / d; }
      }
      e.cd -= dt * (e.elite === Elite.Swift ? 1 / ELITE.cd : 1);
      if (e.joltT > 0) e.joltT = Math.max(0, e.joltT - dt);
      if (e.lift > 0.4 || e.flipT > 0 || (e.downT > 0 && e.type === Foe.Skywing) || e.joltT > 0) { mx = 0; mz = 0; if (e.state === STATE_WINDUP) e.state = STATE_MOVE; }
      else this.think(e, def, tgt, dist, dt, difficulty);

      if (e.perch) { if ((e.floor ?? isl.y) < isl.y + 1) e.perch = false; else { mx = 0; mz = 0; } }
      if (tgt && (mx || mz) && e.alt < 2.5) [mx, mz] = steerAround(e.x, e.z, tgt.x, tgt.z, mx, mz, def.r);
      if (e.slowT) e.slowT = Math.max(0, e.slowT - dt);
      const sp = def.speed * slow * (e.elite === Elite.Swift ? ELITE.speed : 1) * (e.slowT ? 0.35 : 1) * (e.type === Foe.Boss && e.phase ? 1.35 : 1) * (e.type === Foe.Bulwark && e.guard ? 1.2 : 1);
      // moved in steps of at most 0.4 m (knockbacks and rolls are fast), so nothing skips through a rock or a wall
      const stepX = (mx * sp + e.vx) * dt, stepZ = (mz * sp + e.vz) * dt;
      const nStep = Math.min(8, Math.max(1, Math.ceil(Math.hypot(stepX, stepZ) / 0.4)));
      const feet = (e.floor ?? isl.y) + e.lift;
      const sx0 = e.x, sz0 = e.z;
      for (let k = 0; k < nStep; k++) {
        e.x += stepX / nStep; e.z += stepZ / nStep;
        if (e.alt < 2.5 && nStep > 1) pushOutOfPillars(e, def.r, feet);
      }
      const damp = Math.exp(-6 * dt);
      if ((e.leapT ?? 0) > 0) e.leapT! -= dt; else { e.vx *= damp; e.vz *= damp; }
      // stay on the island and out of pillars
      const ox = e.x - isl.x, oz = e.z - isl.z, od = Math.hypot(ox, oz), lim = isl.r - def.r - 0.3;
      if (od > lim) { e.x = isl.x + (ox / od) * lim; e.z = isl.z + (oz / od) * lim; }
      const px = nStep > 1 ? sx0 + stepX : e.x, pz = nStep > 1 ? sz0 + stepZ : e.z;
      if (e.alt < 2.5) pushOutOfPillars(e, def.r, feet);
      if (e.state === STATE_SLAM && e.type === Foe.Shellback && (px !== e.x || pz !== e.z || od > lim)) { e.state = STATE_MOVE; e.stateT = 0; } // rolled into something
      // raised ground: step onto platforms, fall off their edges, land on them from a leap
      const fl = e.alt < 2.5 ? platformAt(e.x, e.z, feet + 0.01) ?? isl.y : isl.y, prevFl = e.floor ?? isl.y;
      if (fl !== prevFl) {
        e.lift += prevFl - fl;
        if (e.lift <= 0) { e.lift = 0; e.vy = 0; } else if (!e.vy) e.vy = -0.01;
      }
      e.floor = fl;
      e.y = fl + e.lift + e.alt;
    }
    // separation so they don't stack
    const n = this.enemies.length;
    for (let i = 0; i < n; i++) {
      const a = this.enemies[i];
      for (let j = i + 1; j < n; j++) {
        const b = this.enemies[j];
        if (Math.abs(a.alt - b.alt) > 2) continue;
        const dx = b.x - a.x, dz = b.z - a.z, min = FOES[a.type].r + FOES[b.type].r;
        const d2 = dx * dx + dz * dz;
        if (d2 < min * min && d2 > 1e-6) {
          const d = Math.sqrt(d2), push = (min - d) * 0.5;
          const wa = a.type === Foe.Boss || a.state === STATE_SLAM && a.type === Foe.Shellback ? 0 : 1, wb = b.type === Foe.Boss || b.state === STATE_SLAM && b.type === Foe.Shellback ? 0 : 1;
          a.x -= (dx / d) * push * wa; a.z -= (dz / d) * push * wa;
          b.x += (dx / d) * push * wb; b.z += (dz / d) * push * wb;
        }
      }
    }
    for (const e of this.enemies) if (e.hp <= 0 && !e.dummy && e.by) this.kills.push(e.by);
    for (const e of this.enemies) if (e.hp <= 0 && e.elite === Elite.Volatile) {
      const f = e.floor ?? ISLANDS[e.island].y;
      this.hazard({ k: HZ.Strike, x: e.x, y: f, z: e.z, dx: 0, dz: 1, len: 0, w: ELITE.blastR, t: ELITE.blastT, dmg: FOES[e.type].dmg * ELITE.blastDmg * LEVEL.dmg * DIFF.dmg });
    }
    this.enemies = this.enemies.filter((e) => e.hp > 0);

    // orbs
    for (const o of this.orbs) {
      o.life -= dt; o.x += o.vx * dt; o.z += o.vz * dt; if (o.vy) o.y += o.vy * dt;
      if (wallAt(o.x, o.y, o.z, 0.2)) { o.life = 0; continue; } // cover stops shots
      for (const p of alive) {
        const r = o.big ? 1.1 : 0.7;
        if ((p.x - o.x) ** 2 + (p.z - o.z) ** 2 < r * r && Math.abs(p.y + 1 - o.y) < 1.4) {
          this.hurts.push({ to: p.id, dmg: o.dmg, x: o.x - o.vx, z: o.z - o.vz, knock: 4 }); o.life = 0; break;
        }
      }
    }
    this.orbs = this.orbs.filter((o) => o.life > 0);

    // boss shockwaves: an expanding ring you jump or dash over
    for (const w of this.shockwaves) {
      w.r += w.speed * dt;
      for (const p of alive) {
        if (w.hit.has(p.id)) continue;
        const d = Math.hypot(p.x - w.x, p.z - w.z);
        if (Math.abs(d - w.r) < 0.8 && p.y - w.y < 0.6) { w.hit.add(p.id); this.hurts.push({ to: p.id, dmg: w.dmg, x: w.x, z: w.z, knock: 10 }); }
      }
    }
    this.shockwaves = this.shockwaves.filter((w) => w.r < w.maxR);
  }

  /** Where to aim at `p`: on harder tiers, ahead of where they are running. */
  private aim(e: Enemy, p: TargetPlayer, speed: number): [number, number] {
    const v = this.vel.get(p.id);
    if (!v || !DIFF.lead) return [p.x, p.z];
    const t = (Math.hypot(p.x - e.x, p.z - e.z) / speed) * DIFF.lead;
    return [p.x + v[0] * t, p.z + v[1] * t];
  }
  /** Player velocities (host), for leading shots. */
  private vel = new Map<string, [number, number, number, number]>();
  private trackPlayers(players: TargetPlayer[], dt: number): void {
    for (const p of players) {
      const v = this.vel.get(p.id);
      if (!v) { this.vel.set(p.id, [0, 0, p.x, p.z]); continue; }
      const k = Math.min(1, dt * 6);
      v[0] += ((p.x - v[2]) / Math.max(dt, 1e-3) - v[0]) * k; v[1] += ((p.z - v[3]) / Math.max(dt, 1e-3) - v[1]) * k;
      v[2] = p.x; v[3] = p.z;
    }
  }

  private shoot(e: Enemy, tx: number, tz: number, speed: number, dmg: number, spread = 0, big = 0, ty?: number): void {
    const a = Math.atan2(tx - e.x, tz - e.z) + spread;
    const y0 = e.y + FOES[e.type].height * 0.7, t = ty === undefined ? 0 : Math.max(0.3, Math.hypot(tx - e.x, tz - e.z) / speed);
    // from a perch (or at someone on one) the shot drops or climbs to chest height at the target
    const vy = t ? Math.max(-12, Math.min(12, (ty! + 1 - y0) / t)) : 0;
    this.orbs.push({ id: this.nextOrb++, x: e.x + Math.sin(a) * FOES[e.type].r, y: y0, z: e.z + Math.cos(a) * FOES[e.type].r, vx: Math.sin(a) * speed, vz: Math.cos(a) * speed, vy, life: 4, dmg, big });
  }

  private think(e: Enemy, def: FoeDef, tgt: TargetPlayer | null, dist: number, dt: number, difficulty: number): void {
    const dmg = def.dmg * difficulty * LEVEL.dmg * DIFF.dmg;
    if (e.type === Foe.Grunt) {
      // lunge: show a lane on the ground, wait, then dash down it. Step out of the lane and it whiffs,
      // leaving it open for a moment (recovery).
      const S = smarts();
      const floor = e.floor ?? ISLANDS[e.island].y;
      if (e.state === STATE_MOVE && e.token && tgt && tgt.y > floor + 0.8 && tgt.y < floor + 5.5 && dist < 7 && e.cd <= 0 && !(e.status & St.Stagger)) {
        // you climbed up out of reach: crouch, then leap up after you
        e.state = STATE_WINDUP; e.stateT = S.wind; e.leapT = -1;
        const d = dist || 1; e.dx = (tgt.x - e.x) / d; e.dz = (tgt.z - e.z) / d;
      } else if (e.state === STATE_WINDUP && e.leapT === -1) {
        if ((e.stateT -= dt) <= 0) {
          const dh = (tgt ? tgt.y : floor) - floor, vy = Math.sqrt(2 * 22 * (Math.max(0, dh) + 0.9)), t = (vy + Math.sqrt(Math.max(0, vy * vy - 2 * 22 * dh))) / 22;
          const run = Math.min(7, dist + 0.6) / t;
          e.vy = vy; e.lift = 0.02; e.vx = e.dx * run; e.vz = e.dz * run; e.leapT = t;
          e.state = STATE_MOVE; e.cd = def.cd * DIFF.cd * 0.6;
        }
      } else if (e.state === STATE_MOVE && e.token && tgt && dist < def.range && e.cd <= 0 && !(e.status & St.Stagger)) {
        const d = dist || 1; e.dx = (tgt.x - e.x) / d; e.dz = (tgt.z - e.z) / d;
        e.yaw = Math.atan2(e.dx, e.dz);
        e.state = STATE_WINDUP; e.stateT = S.wind; e.leapT = 0;
        this.hazard({ k: HZ.Lunge, x: e.x, y: floor, z: e.z, dx: e.dx, dz: e.dz, len: def.range + 1.2, w: 0.95, t: S.wind + 0.08, dmg });
      } else if (e.state === STATE_WINDUP) {
        e.yaw = Math.atan2(e.dx, e.dz);
        if ((e.stateT -= dt) <= 0) { e.state = STATE_SLAM; e.stateT = 0.22; e.vx = e.dx * (def.range + 0.6) / 0.22 / 1.25; e.vz = e.dz * (def.range + 0.6) / 0.22 / 1.25; }
      } else if (e.state === STATE_SLAM && (e.stateT -= dt) <= 0) { e.state = STATE_STUN; e.stateT = 0.55; e.cd = def.cd * DIFF.cd; }
      else if (e.state === STATE_STUN && (e.stateT -= dt) <= 0) e.state = STATE_MOVE;
    } else if (e.type === Foe.Spitter) {
      if (tgt && dist < def.range + 4 && e.cd <= 0 && !(e.status & St.Stagger)) {
        if (e.state !== STATE_WINDUP) { e.state = STATE_WINDUP; e.stateT = 0.5; }
        else if ((e.stateT -= dt) <= 0) {
          const S = smarts();
          if ((this.still.get(tgt.id)?.t ?? 0) > S.still) {
            // you've planted your feet: lob mortars at your spot (and, on Nightmare, where you'd step)
            const y = tgt.y, a = Math.atan2(tgt.x - e.x, tgt.z - e.z);
            for (let k = 0; k < S.mortars; k++) {
              const off = k === 0 ? 0 : 2.6 * (k === 1 ? 1 : -1);
              this.hazard({ k: HZ.Mortar, x: tgt.x + Math.cos(a) * off, y, z: tgt.z - Math.sin(a) * off, dx: 0, dz: 1, len: 0, w: 2.2, t: 1.15, dmg: dmg * 1.2 });
            }
          } else { const [ax, az] = this.aim(e, tgt, 15); this.shoot(e, ax, az, 15, dmg, 0, 0, tgt.y); }
          e.state = STATE_MOVE; e.cd = def.cd * DIFF.cd;
        }
      }
    } else if (e.type === Foe.Brute) {
      // telegraphed ground slam: a red ring grows during wind-up, then damages everyone inside
      if (e.state === STATE_MOVE && tgt && dist < def.range && e.cd <= 0) { e.state = STATE_WINDUP; e.stateT = 1.0; }
      else if (e.state === STATE_WINDUP && (e.stateT -= dt) <= 0) {
        e.state = STATE_SLAM; e.stateT = 0.4; e.cd = def.cd * DIFF.cd;
        this.slamAt(e.x, e.z, def.range, dmg, 9);
      } else if (e.state === STATE_SLAM && (e.stateT -= dt) <= 0) e.state = STATE_MOVE;
    } else if (e.type === Foe.Boss) {
      e.stateT -= dt;
      this.bossThink(e, tgt, dmg);
    } else if (e.type === Foe.Pylon) this.pylonThink(e, tgt, dist, dmg); else if (e.type === Foe.Bulwark) {
      // shield bash: a short wind-up, then a shove that hurts whoever is in front
      if (e.state === STATE_MOVE && tgt && dist < def.range && e.cd <= 0 && !(e.status & St.Stagger)) { e.state = STATE_WINDUP; e.stateT = 0.55; }
      else if (e.state === STATE_WINDUP && (e.stateT -= dt) <= 0) {
        e.state = STATE_SLAM; e.stateT = 0.3; e.cd = def.cd * DIFF.cd;
        for (const p of this.lastPlayers) {
          if (p.down) continue;
          const dx = p.x - e.x, dz = p.z - e.z, d = Math.hypot(dx, dz) || 1;
          if (d < def.range + 0.6 && (dx / d) * Math.sin(e.yaw) + (dz / d) * Math.cos(e.yaw) > 0.3) this.hurts.push({ to: p.id, dmg, x: e.x, z: e.z, knock: 11 });
        }
      } else if (e.state === STATE_SLAM && (e.stateT -= dt) <= 0) e.state = STATE_MOVE;
    } else if (e.type === Foe.Shellback) {
      // curls up and rolls at you in a straight line: sidestep it
      if (e.state === STATE_MOVE && tgt && dist < def.range && e.cd <= 0) {
        e.state = STATE_WINDUP; e.stateT = 0.85;
        const d = dist || 1; e.dx = (tgt.x - e.x) / d; e.dz = (tgt.z - e.z) / d;
      } else if (e.state === STATE_WINDUP && (e.stateT -= dt) <= 0) { e.state = STATE_SLAM; e.stateT = 1.15; e.struck.clear(); }
      else if (e.state === STATE_SLAM) {
        for (const p of this.lastPlayers) {
          if (p.down || e.struck.has(p.id)) continue;
          if ((p.x - e.x) ** 2 + (p.z - e.z) ** 2 < (def.r + 0.8) ** 2 && Math.abs(p.y - e.y) < 1.6) { e.struck.add(p.id); this.hurts.push({ to: p.id, dmg, x: e.x - e.dx, z: e.z - e.dz, knock: 12 }); }
        }
        if ((e.stateT -= dt) <= 0) {
          // Nightmare: turns and rolls a second time at once
          if (DIFF.smart && !e.second && tgt) { e.second = true; const d = dist || 1; e.dx = (tgt.x - e.x) / d; e.dz = (tgt.z - e.z) / d; e.state = STATE_WINDUP; e.stateT = 0.45; }
          else { e.second = false; e.state = STATE_MOVE; e.cd = def.cd * DIFF.cd; }
        }
      }
    } else if (e.type === Foe.Skywing) {
      // dive bomb: hovers and screeches, then swoops through where you stood
      if (e.downT > 0) return;
      if (e.state === STATE_MOVE && tgt && dist < def.range && e.cd <= 0) { e.state = STATE_WINDUP; e.stateT = 0.7; }
      else if (e.state === STATE_WINDUP && (e.stateT -= dt) <= 0) {
        if (!tgt) { e.state = STATE_MOVE; return; }
        const d = dist || 1; e.dx = (tgt.x - e.x) / d; e.dz = (tgt.z - e.z) / d;
        e.state = STATE_SLAM; e.stateT = Math.min(1.3, (dist + 4) / (def.speed * 2.6)); e.struck.clear();
        // Nightmare: the nearest other flier dives right after it
        if (DIFF.smart) for (const q of this.enemies) if (q !== e && q.type === Foe.Skywing && q.state === STATE_MOVE && q.downT <= 0 && q.cd > 0.3) { q.cd = 0.3; break; }
      } else if (e.state === STATE_SLAM) {
        for (const p of this.lastPlayers) {
          if (p.down || e.struck.has(p.id)) continue;
          if ((p.x - e.x) ** 2 + (p.z - e.z) ** 2 < 2.2 && p.y + 1 > e.y - 1.6) { e.struck.add(p.id); this.hurts.push({ to: p.id, dmg, x: e.x - e.dx, z: e.z - e.dz, knock: 7 }); }
        }
        if ((e.stateT -= dt) <= 0) { e.state = STATE_MOVE; e.cd = def.cd * DIFF.cd * (0.8 + Math.random() * 0.4); }
      }
    } else if (e.type === Foe.Prism && e.champ) this.champThink(e, tgt, dist, dt, dmg);
    else if (e.type === Foe.Prism) {
      // a fan of three slow shards; strafe between them
      if (tgt && dist < def.range + 4 && e.cd <= 0 && !(e.status & St.Stagger) && e.mirror < 0) {
        if (e.state !== STATE_WINDUP) { e.state = STATE_WINDUP; e.stateT = 0.6; }
        else if ((e.stateT -= dt) <= 0) { const [ax, az] = this.aim(e, tgt, 13); for (let k = -1; k <= 1; k++) this.shoot(e, ax, az, 13, dmg, k * 0.16, 0, tgt.y); e.state = STATE_MOVE; e.cd = def.cd * DIFF.cd; }
      }
    }
  }

  /** Timers of the special foes: shields regrow, shells right themselves, fliers take off, mirrors turn. */
  private tickSpecial(e: Enemy, dt: number): void {
    if (e.type === Foe.Bulwark && e.guard > 0) e.guard = Math.max(0, e.guard - dt * (DIFF.smart ? 1.5 : 1));
    else if (e.type === Foe.Shellback && e.flipT > 0) e.flipT = Math.max(0, e.flipT - dt);
    else if (e.type === Foe.Skywing) {
      if (e.downT > 0) e.downT = Math.max(0, e.downT - dt);
      const want = e.downT > 0 ? 0 : e.state === STATE_SLAM ? 0.9 : e.state === STATE_WINDUP ? EXPOSE.flyAlt + 1 : EXPOSE.flyAlt;
      const rate = e.downT > 0 ? 14 : e.state === STATE_SLAM ? 12 : 4;
      e.alt += Math.max(-rate * dt, Math.min(rate * dt * 0.6, want - e.alt));
    } else if (e.type === Foe.Prism) {
      const k = Math.exp(-dt / 2);
      let hot = -1;
      for (let i = 0; i < e.heat.length; i++) { e.heat[i] *= k; if (e.heat[i] >= EXPOSE.mirrorHeat * (DIFF.smart ? 0.7 : 1) * (e.champ ? CHAMP.heat : 1) && (hot < 0 || e.heat[i] > e.heat[hot])) hot = i; }
      if (e.mirrorT > 0) {
        e.mirrorT -= dt;
        if (e.mirrorT <= 0) { e.mirror = -1; e.mirrorT = -EXPOSE.mirrorRest; e.heat.fill(0); }
      } else if (e.mirrorT < 0) e.mirrorT = Math.min(0, e.mirrorT + dt);
      else if (hot >= 0) { e.mirror = hot; e.mirrorT = EXPOSE.mirrorT + EXPOSE.mirrorArm; }
    } else if (e.type === Foe.Boss && e.slamHeat > 0) e.slamHeat = Math.max(0, e.slamHeat - dt * 0.25);
  }

  /** Flags for the snapshot. */
  private flags(e: Enemy): number {
    let f = 0;
    if (e.type === Foe.Bulwark && !e.guard) f |= FL.Shield;
    if ((e.type === Foe.Bulwark && e.guard) || (e.type === Foe.Shellback && e.flipT > 0) || (e.type === Foe.Skywing && e.downT > 0) || (e.type === Foe.Prism && e.mirrorT > 0)) f |= FL.Exposed;
    if (e.alt > 1.5) f |= FL.Flying;
    if (e.type === Foe.Prism && e.mirrorT > EXPOSE.mirrorT) f |= FL.MirrorArm;
    if (e.type === Foe.Prism && e.mirrorT > 0 && e.mirrorT <= EXPOSE.mirrorT) f |= FL.Mirror;
    if (e.mirror >= 0) f |= e.mirror << 5;
    if (e.champ) f |= FL.Champion;
    if (e.elite) f |= e.elite << ELITE_SHIFT;
    if (e.type === Foe.Boss) {
      f |= (e.plates ?? 0) << 8;
      if (this.pylonsOf(e) > 0) f |= BFL.Charged;
      if (e.bp === 2) f |= BFL.Enraged;
      if (e.stunT! > 0) f |= BFL.Stunned;
      if (e.state === STATE_ROAR) f |= BFL.Roar;
      if ((e.stunT! > 0 || !e.plates) && !this.pylonsOf(e)) f |= FL.Exposed;
    }
    return f;
  }

  /** New shockwaves since the last snapshot, so every player can draw them. */
  waveEvents: { x: number; y: number; z: number; speed: number; maxR: number }[] = [];
  private addWave(x: number, y: number, z: number, speed: number, dmg: number): void {
    this.shockwaves.push({ x, y, z, r: 3, speed, maxR: 30, dmg, hit: new Set() });
    this.waveEvents.push({ x, y, z, speed, maxR: 30 });
  }

  private lastPlayers: TargetPlayer[] = [];

  private slamAt(x: number, z: number, r: number, dmg: number, knock: number): void {
    for (const p of this.lastPlayers) {
      if (!p.down && (p.x - x) ** 2 + (p.z - z) ** 2 < r * r) this.hurts.push({ to: p.id, dmg, x, z, knock });
    }
  }

  private pylonsOf(e: Enemy): number {
    let n = 0;
    for (const q of this.enemies) if (q.type === Foe.Pylon && q.owner === e.id && q.hp > 0) n++;
    return n;
  }

  /** New boss hazards since the last snapshot (every player draws them), and the live ones (host checks hits). */
  hazardEvents: Hazard[] = [];
  private hazards: Hazard[] = [];
  private hazard(h: Hazard): void { this.hazards.push(h); this.hazardEvents.push(h); }

  private tickHazards(dt: number): void {
    for (const h of this.hazards) {
      h.t -= dt;
      if (h.t > 0) continue;
      for (const p of this.lastPlayers) {
        if (p.down || p.y - h.y > 1.3) continue;
        let hit = false;
        if (h.k === HZ.Strike || h.k === HZ.Mortar) hit = (p.x - h.x) ** 2 + (p.z - h.z) ** 2 < h.w * h.w;
        else {
          const rx = p.x - h.x, rz = p.z - h.z, along = rx * h.dx + rz * h.dz, side = Math.abs(rx * h.dz - rz * h.dx);
          hit = along > -0.5 && along < h.len && side < h.w;
        }
        if (hit) this.hurts.push({ to: p.id, dmg: h.dmg, x: h.x, z: h.z, knock: h.k === HZ.Strike || h.k === HZ.Mortar ? 6 : h.k === HZ.Lunge ? 6 : 8 });
      }
    }
    this.hazards = this.hazards.filter((h) => h.t > 0);
  }

  /**
   * Bosses. One shared pattern engine, a moveset per level. Every attack is telegraphed and has a clear answer:
   *   ring    rolling shockwave rings   -> jump or dash through
   *   volley  a fan of shards           -> strafe, or hide behind a pillar
   *   lines   glowing lines on the ground erupt into spikes -> step off them
   *   strikes circles chase each player, then lightning (or icicles) fall -> keep moving
   * Its heart wears crystal plates: heavy hits crack them, then the heart is open for big damage.
   * 66%: roars and plants pylons that shield it; break them all to stun it (a combo window).
   * 33%: enraged; faster, double rings, chasing strikes, and the arena edge closes in.
   * Repeating one move (slams above all) does less and less (see hit()).
   */
  private bossThink(e: Enemy, tgt: TargetPlayer | null, dmg: number): void {
    const dt = this.dtNow;
    const isl = ISLANDS[e.island];
    const frost = LEVEL.index === 1;
    e.plateCd = Math.max(0, e.plateCd! - dt);
    const k = this.partyK(), pace = 1 / (1 + BOSS_PARTY.pace * k);
    if (e.pk === undefined) { e.pk = k; e.plates = this.bossPlates(); }
    if (e.openT! > 0) { e.openT! -= dt; if (e.openT! <= 0) e.plates = this.bossPlates(); } // plates grow back
    if (e.stunT! > 0) { e.stunT! -= dt; if (e.stunT! <= 0) { e.state = STATE_MOVE; e.cd = 0.8; } return; }
    // phase changes: a roar (no damage taken), then the new rules
    if (e.bp === 0 && e.hp < e.max * 0.66) {
      e.bp = 1; e.state = STATE_ROAR; e.stateT = 1.6;
      for (let k = 0; k < BOSS.pylons; k++) {
        const a = (k / BOSS.pylons) * Math.PI * 2 + 0.5;
        const pz = this.spawn(Foe.Pylon, e.island, 1 + 0.4 * (this.lastPlayers.length - 1), isl.x + Math.cos(a) * isl.r * 0.6, isl.z + Math.sin(a) * isl.r * 0.6);
        pz.owner = e.id; pz.attune = -1; pz.cd = 2 + k;
      }
      if (frost) for (let k = 0; k < 2; k++) this.spawn(Foe.Skywing, e.island, 1);
      if (k > 0) this.onSummon(e.island, Math.round(BOSS_PARTY.adds * k * 1.5)); // a party also gets grunts to deal with
      return;
    }
    if (e.bp === 1 && e.hp < e.max * 0.33) {
      e.bp = 2; e.phase = 1; e.state = STATE_ROAR; e.stateT = 1.6; e.ringT = 0;
      this.onSummon(e.island, 3);
      return;
    }
    if (e.state === STATE_ROAR) { if (e.stateT <= 0) { e.state = STATE_MOVE; e.cd = 0.6; } return; }
    // last pylon broken: stunned, heart wide open
    if (e.bp! >= 1 && e.summoned === 0 && this.pylonsOf(e) === 0) { e.summoned = 1; e.stunT = BOSS.stunT / (1 + BOSS_PARTY.stun * k); e.state = STATE_STUN; return; }
    // enraged: the arena edge closes in, hurting anyone outside
    if (e.bp === 2) {
      e.ringT = Math.min(1, e.ringT! + dt / BOSS.ringTime);
      e.ring = isl.r * (1 - (1 - BOSS.ringMin) * e.ringT!);
      this.ringAcc += dt;
      if (this.ringAcc > 0.5) {
        this.ringAcc = 0;
        for (const p of this.lastPlayers) if (!p.down && Math.hypot(p.x - isl.x, p.z - isl.z) > e.ring!) this.hurts.push({ to: p.id, dmg: 6 * LEVEL.dmg * DIFF.dmg, x: p.x + (p.x - isl.x), z: p.z + (p.z - isl.z), knock: -6 });
      }
    }
    // chasing strikes: one circle under each player every 0.45 s
    if (e.strikesLeft! > 0 && (e.strikeT! -= dt) <= 0) {
      e.strikesLeft!--; e.strikeT = 0.45;
      for (const p of this.lastPlayers) if (!p.down) this.hazard({ k: HZ.Strike, x: p.x, y: isl.y, z: p.z, dx: 0, dz: 1, len: 0, w: 2.4, t: 0.95, dmg: dmg * 0.8 });
    }
    const fast = e.bp === 2 ? 0.7 : 1;
    if (e.state === STATE_MOVE) {
      if (e.cd > 0 || !tgt) return;
      // in a party it turns on a random player each time, and lays chasing strikes over its other attacks
      const alive = this.lastPlayers.filter((p) => !p.down && Math.abs(p.y - isl.y) < 6);
      if (k > 0 && alive.length) tgt = alive[Math.floor(Math.random() * alive.length)];
      // pick an attack: never the same one three times running; strikes only from the pylon phase on
      const pool = e.bp === 0 ? ['ring', 'volley', 'lines'] : ['ring', 'volley', 'lines', 'strikes'];
      const last = e.atk!;
      let pick = pool[Math.floor(Math.random() * pool.length)];
      if (last.length >= 2 && last[last.length - 1] === pick && last[last.length - 2] === pick) pick = pool[(pool.indexOf(pick) + 1) % pool.length];
      last.push(pick); if (last.length > 3) last.shift();
      if (k >= 2 && pick !== 'strikes' && e.bp! >= 1) { e.strikesLeft = Math.max(e.strikesLeft!, 1); e.strikeT = 0.6; }
      if (pick === 'ring') { e.state = STATE_WINDUP; e.stateT = 1.1 * fast; }
      else if (pick === 'volley') { e.state = STATE_VOLLEY; e.stateT = 0.9 * fast; }
      else if (pick === 'lines') {
        // spokes from the boss: aimed at each player, plus fillers between them
        e.state = STATE_LINES; e.stateT = 1.5;
        const n = e.bp === 2 ? 9 : e.bp === 1 ? 7 : 5;
        const base = Math.atan2(tgt.x - e.x, tgt.z - e.z);
        for (let k = 0; k < n; k++) {
          const a = base + (k / n) * Math.PI * 2;
          this.hazard({ k: HZ.Line, x: e.x + Math.sin(a) * 3, y: isl.y, z: e.z + Math.cos(a) * 3, dx: Math.sin(a), dz: Math.cos(a), len: isl.r * 1.5, w: 1.1, t: 1.15 * fast, dmg: dmg * 1.1 });
        }
        // a spoke straight at every other player too
        for (const p of alive) if (p !== tgt) {
          const a = Math.atan2(p.x - e.x, p.z - e.z);
          this.hazard({ k: HZ.Line, x: e.x + Math.sin(a) * 3, y: isl.y, z: e.z + Math.cos(a) * 3, dx: Math.sin(a), dz: Math.cos(a), len: isl.r * 1.5, w: 1.1, t: 1.15 * fast, dmg: dmg * 1.1 });
        }
      } else { e.state = STATE_STRIKES; e.stateT = 1.2; e.strikesLeft = e.bp === 2 ? 5 : 3; e.strikeT = 0; }
      return;
    }
    if (e.state === STATE_WINDUP && e.stateT <= 0) {
      e.state = STATE_SLAM; e.stateT = e.bp === 2 ? 1.2 : 0.7;
      this.addWave(e.x, e.y, e.z, frost ? 11 : 13, dmg);
      this.slamAt(e.x, e.z, 4.5, dmg * 1.5, 14);
    } else if (e.state === STATE_SLAM && e.stateT <= 0) {
      if (e.bp === 2 && !e.second) { e.second = true; this.addWave(e.x, e.y, e.z, frost ? 14 : 16, dmg); e.stateT = 0.6; return; }
      e.second = false; e.state = STATE_MOVE; e.cd = (e.bp ? 1.7 : 2.5) * DIFF.cd * pace;
    } else if (e.state === STATE_VOLLEY && e.stateT <= 0 && tgt) {
      // a fan at its target; in a party a smaller fan at everyone else as well
      const n = e.bp === 2 ? 11 : e.bp === 1 ? 9 : 7;
      for (let j = 0; j < n; j++) this.shoot(e, tgt.x, tgt.z, frost ? 15 : 17, dmg * 0.8, (j - (n - 1) / 2) * 0.13, 1);
      if (k > 0) for (const p of this.lastPlayers) if (!p.down && p.id !== tgt.id && Math.abs(p.y - isl.y) < 6) for (let j = 0; j < 3; j++) this.shoot(e, p.x, p.z, frost ? 15 : 17, dmg * 0.8, (j - 1) * 0.13, 1);
      e.state = STATE_MOVE; e.cd = (e.bp ? 1.7 : 2.5) * DIFF.cd * pace;
    } else if ((e.state === STATE_LINES || e.state === STATE_STRIKES) && e.stateT <= 0) { e.state = STATE_MOVE; e.cd = (e.bp ? 1.4 : 2.2) * DIFF.cd * pace; }
  }
  private ringAcc = 0;
  private dtNow = 0;
  /** Extra players in the fight (0..3). */
  private partyK(): number { return Math.max(0, Math.min(3, this.lastPlayers.length - 1)); }
  private bossPlates(): number { return Math.min(7, BOSS.plates + BOSS_PARTY.plates * this.partyK()); }

  /** Pylons: arc lightning at a player now and then (telegraphed line from the pylon). */
  private pylonThink(e: Enemy, tgt: TargetPlayer | null, dist: number, dmg: number): void {
    if (!tgt || e.cd > 0 || dist > 26) return;
    e.cd = FOES[Foe.Pylon].cd * DIFF.cd;
    const d = dist || 1;
    this.hazard({ k: HZ.Arc, x: e.x, y: ISLANDS[e.island].y, z: e.z, dx: (tgt.x - e.x) / d, dz: (tgt.z - e.z) / d, len: dist + 2, w: 0.9, t: 0.85, dmg });
  }

  snapshot(): { foes: Float32Array; orbs: Float32Array } {
    const foes = new Float32Array(this.enemies.length * ROW);
    this.enemies.forEach((e, i) => {
      foes.set([e.id, e.type, e.x, e.z, e.y, Math.max(0, e.hp / e.max), e.status, e.state | (e.phase << 4) | (e.spawnT > 0 ? 32 : 0), e.yaw, e.attune + 1, this.flags(e), e.type === Foe.Boss && e.bp === 2 ? e.ring! : 0], i * ROW);
    });
    const orbs = new Float32Array(this.orbs.length * ORB_ROW);
    this.orbs.forEach((o, i) => orbs.set([o.x, o.y, o.z, o.big, o.id], i * ORB_ROW));
    return { foes, orbs };
  }
}

/**
 * Walk around cover: if a wall stands between a foe and its target and the foe is heading that way,
 * head for the nearer end of the wall instead (a little past it), keeping the same speed.
 */
function steerAround(x: number, z: number, tx: number, tz: number, mx: number, mz: number, r: number): [number, number] {
  const w = wallBetween(x, z, tx, tz, r + 0.2);
  if (!w) return [mx, mz];
  const sp = Math.hypot(mx, mz), tl = Math.hypot(tx - x, tz - z) || 1;
  if ((mx * (tx - x) + mz * (tz - z)) / (sp * tl) < 0.2) return [mx, mz]; // not trying to get closer
  const l = Math.hypot(w.bx - w.ax, w.bz - w.az) || 1, ux = (w.bx - w.ax) / l, uz = (w.bz - w.az) / l, pad = r + w.t / 2 + 1.2;
  const ends = [[w.ax - ux * pad, w.az - uz * pad], [w.bx + ux * pad, w.bz + uz * pad]];
  // pick the end that makes the shorter trip; stick to it while close to the wall's middle
  const cost = (p: number[]) => Math.hypot(p[0] - x, p[1] - z) + Math.hypot(tx - p[0], tz - p[1]);
  const end = cost(ends[0]) <= cost(ends[1]) ? ends[0] : ends[1];
  const ex = end[0] - x, ez = end[1] - z, el = Math.hypot(ex, ez) || 1;
  return [(ex / el) * sp, (ez / el) * sp];
}
