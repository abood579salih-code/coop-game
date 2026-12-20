import { BURN_DPS, El, Rx, St, STATUS_OF, STATUS_TIME, reactionFor } from './elements';
import { Foe, ISLANDS, inPool, pushOutOfPillars } from './level';
import type { Zone } from './zones';

/**
 * Enemy simulation. Only the host runs EnemySim; it sends compact snapshots that every
 * player (host included) feeds into the view in enemyView.ts.
 */

export interface FoeDef { hp: number; speed: number; r: number; dmg: number; range: number; cd: number; height: number }
export const FOES: Record<Foe, FoeDef> = {
  // damage raised ~25% (was 9 / 11 / 24 / 22) so fights threaten even with good play
  [Foe.Grunt]: { hp: 55, speed: 4.6, r: 0.6, dmg: 11, range: 1.9, cd: 1.1, height: 1.4 },
  [Foe.Spitter]: { hp: 42, speed: 3.4, r: 0.55, dmg: 14, range: 15, cd: 2.4, height: 1.8 },
  [Foe.Brute]: { hp: 300, speed: 2.4, r: 1.3, dmg: 30, range: 4.2, cd: 3.2, height: 2.8 },
  [Foe.Boss]: { hp: 2600, speed: 1.6, r: 3.2, dmg: 28, range: 9, cd: 2.6, height: 7 },
};

export interface Enemy {
  id: number; type: Foe; island: number;
  x: number; z: number; y: number; vx: number; vz: number; yaw: number;
  hp: number; max: number;
  status: number; burnT: number; soakT: number; staggerT: number; shockT: number;
  cd: number; state: number; stateT: number; spawnT: number; phase: number; summoned: number; second: boolean; dummy: boolean; lift: number; vy: number; slowT?: number;
  /** Knockback taken recently (poise damage), and when it was last updated (sim clock). */
  poise?: number; poiseT?: number;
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

export interface Orb { id: number; x: number; y: number; z: number; vx: number; vz: number; life: number; dmg: number; big: number }

export interface TargetPlayer { id: string; x: number; y: number; z: number; down: boolean }

export interface ReactionEvent { rx: Rx; x: number; y: number; z: number; by: string; chain?: number[] }

/** Something hurt a player: host sends this to that player. `knock` pushes them away from x,z. */
export interface HurtEvent { to: string; dmg: number; x: number; z: number; knock: number }

/** Snapshot row layout (floats). */
export const ROW = 9; // id, type, x, z, y, hpFrac, status, state|phase<<4, yaw
export const ORB_ROW = 5; // x, y, z, big, id

const STATE_MOVE = 0, STATE_WINDUP = 1, STATE_SLAM = 2, STATE_VOLLEY = 3;
export const BOSS_STATES = { MOVE: STATE_MOVE, WINDUP: STATE_WINDUP, SLAM: STATE_SLAM, VOLLEY: STATE_VOLLEY };

export class EnemySim {
  enemies: Enemy[] = [];
  orbs: Orb[] = [];
  private nextId = 1;
  private nextOrb = 1;
  private clock = 0;
  reactions: ReactionEvent[] = [];
  hurts: HurtEvent[] = [];
  shockwaves: { x: number; y: number; z: number; r: number; speed: number; maxR: number; dmg: number; hit: Set<string> }[] = [];
  onSummon: (island: number, count: number) => void = () => {};

  spawn(type: Foe, island: number, scale: number, x?: number, z?: number): Enemy {
    const isl = ISLANDS[island];
    const a = Math.random() * Math.PI * 2;
    const d = type === Foe.Boss ? 0 : isl.r * (0.45 + Math.random() * 0.4);
    const def = FOES[type];
    const max = Math.round(def.hp * scale);
    const e: Enemy = {
      id: this.nextId++, type, island,
      x: x ?? (type === Foe.Boss ? isl.x : isl.x + Math.cos(a) * d),
      z: z ?? (type === Foe.Boss ? isl.z - 12 : isl.z + Math.sin(a) * d),
      y: isl.y, vx: 0, vz: 0, yaw: 0, hp: max, max,
      status: 0, burnT: 0, soakT: 0, staggerT: 0, shockT: 0,
      cd: 1 + Math.random(), state: 0, stateT: 0, spawnT: 0.9, phase: 0, summoned: 0, second: false, dummy: false, lift: 0, vy: 0,
    };
    this.enemies.push(e);
    return e;
  }

  clear(): void { this.enemies = []; this.orbs = []; this.shockwaves = []; }

  /** Damage from a player. Returns the damage actually dealt (after shock bonus). */
  hit(id: number, el: El, dmg: number, by: string, sx: number, sz: number, knock: number): number {
    const e = this.enemies.find((q) => q.id === id);
    if (!e || e.hp <= 0) return 0;
    const rx = reactionFor(el, e.status);
    let dealt = this.damage(e, dmg);
    if (knock > 0 && e.type !== Foe.Boss) this.knock(e, sx, sz, knock * (e.type === Foe.Brute ? 0.3 : 1));
    if (rx !== Rx.None) dealt += this.react(e, rx, by);
    if (rx !== Rx.Steam) this.apply(e, el);
    return dealt;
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
    if (s === St.Stagger) { e.staggerT = e.type === Foe.Boss ? 1 : 1.6; if (e.state === STATE_WINDUP && e.type !== Foe.Boss) e.state = STATE_MOVE; }
    if (s === St.Shock) e.shockT = STATUS_TIME;
  }

  /** Throw an enemy into the air (water whip finisher, tornadoes, geysers). Airborne foes can't act and take +25%. */
  launch(id: number, v: number): void {
    const e = this.enemies.find((q) => q.id === id);
    if (!e || e.type === Foe.Boss || e.dummy) return;
    e.vy = Math.max(e.vy, e.type === Foe.Brute ? v * 0.5 : v);
    if (e.lift <= 0) e.lift = 0.01;
  }

  /** Ground effects, applied by the host a few times a second. */
  zoneTick(zones: Zone[], dt: number): void {
    for (const z of zones) {
      if (z.k === 'pillar' || z.k === 'rubble') continue;
      for (const e of this.enemies) {
        if (e.hp <= 0 || e.dummy && z.k === 'wind') continue;
        const dx = z.x - e.x, dz = z.z - e.z, d2 = dx * dx + dz * dz, rr = z.r + FOES[e.type].r * 0.5;
        if (d2 > rr * rr || Math.abs(e.y - z.y) > 3 + (z.k === 'wind' ? 6 : 0)) continue;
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
    const boss = e.type === Foe.Boss ? 2 : 1; // the boss's crystal core takes double from reactions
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
    this.clock += dt;
    const alive = players.filter((p) => !p.down);
    for (const e of this.enemies) {
      if (e.hp <= 0) continue;
      const def = FOES[e.type];
      const isl = ISLANDS[e.island];
      // statuses
      if (e.burnT > 0) { e.burnT -= dt; e.hp -= BURN_DPS * dt; if (e.burnT <= 0) e.status &= ~St.Burn; }
      if (e.soakT > 0) { e.soakT -= dt; if (e.soakT <= 0) e.status &= ~St.Soak; }
      if (e.staggerT > 0) { e.staggerT -= dt; if (e.staggerT <= 0) e.status &= ~St.Stagger; }
      if (e.shockT > 0) { e.shockT -= dt; if (e.shockT <= 0) e.status &= ~St.Shock; }
      if (inPool(e.x, e.z)) { e.status |= St.Soak; e.soakT = STATUS_TIME; }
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
        if (d < best && Math.abs(p.y - e.y) < 4) { best = d; tgt = p; }
      }
      const dist = Math.sqrt(best);
      const slow = (e.status & St.Stagger ? 0.35 : 1) * (e.status & St.Soak ? 0.8 : 1);
      let mx = 0, mz = 0;
      if (tgt) {
        const dx = tgt.x - e.x, dz = tgt.z - e.z, d = dist || 1;
        e.yaw = Math.atan2(dx, dz);
        if (e.type === Foe.Spitter) {
          const want = dist > 13 ? 1 : dist < 8 ? -1 : 0.25; // keep their distance, strafe a little
          mx = (dx / d) * want - (dz / d) * 0.5; mz = (dz / d) * want + (dx / d) * 0.5;
        } else if (e.state === STATE_MOVE && dist > def.range * 0.7) { mx = dx / d; mz = dz / d; }
      }
      e.cd -= dt;
      if (e.lift > 0.4) { mx = 0; mz = 0; } else this.think(e, def, tgt, dist, dt, difficulty);

      if (e.slowT) e.slowT = Math.max(0, e.slowT - dt);
      const sp = def.speed * slow * (e.slowT ? 0.35 : 1) * (e.type === Foe.Boss && e.phase ? 1.35 : 1);
      e.x += (mx * sp + e.vx) * dt;
      e.z += (mz * sp + e.vz) * dt;
      const damp = Math.exp(-6 * dt);
      e.vx *= damp; e.vz *= damp;
      // stay on the island and out of pillars
      const ox = e.x - isl.x, oz = e.z - isl.z, od = Math.hypot(ox, oz), lim = isl.r - def.r - 0.3;
      if (od > lim) { e.x = isl.x + (ox / od) * lim; e.z = isl.z + (oz / od) * lim; }
      pushOutOfPillars(e, def.r, isl.y);
      e.y = isl.y + e.lift;
    }
    // separation so they don't stack
    const n = this.enemies.length;
    for (let i = 0; i < n; i++) {
      const a = this.enemies[i];
      for (let j = i + 1; j < n; j++) {
        const b = this.enemies[j];
        const dx = b.x - a.x, dz = b.z - a.z, min = FOES[a.type].r + FOES[b.type].r;
        const d2 = dx * dx + dz * dz;
        if (d2 < min * min && d2 > 1e-6) {
          const d = Math.sqrt(d2), push = (min - d) * 0.5;
          const wa = a.type === Foe.Boss ? 0 : 1, wb = b.type === Foe.Boss ? 0 : 1;
          a.x -= (dx / d) * push * wa; a.z -= (dz / d) * push * wa;
          b.x += (dx / d) * push * wb; b.z += (dz / d) * push * wb;
        }
      }
    }
    this.enemies = this.enemies.filter((e) => e.hp > 0);

    // orbs
    for (const o of this.orbs) {
      o.life -= dt; o.x += o.vx * dt; o.z += o.vz * dt;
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

  private shoot(e: Enemy, tx: number, tz: number, speed: number, dmg: number, spread = 0, big = 0): void {
    const a = Math.atan2(tx - e.x, tz - e.z) + spread;
    this.orbs.push({ id: this.nextOrb++, x: e.x + Math.sin(a) * FOES[e.type].r, y: e.y + FOES[e.type].height * 0.7, z: e.z + Math.cos(a) * FOES[e.type].r, vx: Math.sin(a) * speed, vz: Math.cos(a) * speed, life: 4, dmg, big });
  }

  private think(e: Enemy, def: FoeDef, tgt: TargetPlayer | null, dist: number, dt: number, difficulty: number): void {
    const dmg = def.dmg * difficulty;
    if (e.type === Foe.Grunt) {
      if (tgt && dist < def.range && e.cd <= 0 && !(e.status & St.Stagger)) {
        e.cd = def.cd;
        this.hurts.push({ to: tgt.id, dmg, x: e.x, z: e.z, knock: 5 });
        e.state = STATE_SLAM; e.stateT = 0.25;
      }
      if (e.state === STATE_SLAM && (e.stateT -= dt) <= 0) e.state = STATE_MOVE;
    } else if (e.type === Foe.Spitter) {
      if (tgt && dist < def.range + 4 && e.cd <= 0 && !(e.status & St.Stagger)) {
        if (e.state !== STATE_WINDUP) { e.state = STATE_WINDUP; e.stateT = 0.5; }
        else if ((e.stateT -= dt) <= 0) { this.shoot(e, tgt.x, tgt.z, 15, dmg); e.state = STATE_MOVE; e.cd = def.cd; }
      }
    } else if (e.type === Foe.Brute) {
      // telegraphed ground slam: a red ring grows during wind-up, then damages everyone inside
      if (e.state === STATE_MOVE && tgt && dist < def.range && e.cd <= 0) { e.state = STATE_WINDUP; e.stateT = 1.0; }
      else if (e.state === STATE_WINDUP && (e.stateT -= dt) <= 0) {
        e.state = STATE_SLAM; e.stateT = 0.4; e.cd = def.cd;
        this.slamAt(e.x, e.z, def.range, dmg, 9);
      } else if (e.state === STATE_SLAM && (e.stateT -= dt) <= 0) e.state = STATE_MOVE;
    } else if (e.type === Foe.Boss) {
      this.bossThink(e, tgt, dmg);
      e.stateT -= dt;
    }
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

  /**
   * Stormheart (boss). Three moves, readable and fair:
   *  - Shockwave slam: jumps in place, rings roll outward (jump or dash through them).
   *  - Shard volley: a fan of crystal shards (strafe or hide behind a pillar).
   *  - Calls grunts at 66% and 33% health.
   * Below 50% it gets faster and slams twice.
   */
  private bossThink(e: Enemy, tgt: TargetPlayer | null, dmg: number): void {
    if (e.hp < e.max * 0.5 && !e.phase) { e.phase = 1; e.cd = Math.min(e.cd, 0.5); }
    const thresholds = [0.66, 0.33];
    if (e.summoned < thresholds.length && e.hp < e.max * thresholds[e.summoned]) { e.summoned++; this.onSummon(e.island, 4); }
    if (e.state === STATE_MOVE) {
      if (e.cd > 0 || !tgt) return;
      e.state = Math.random() < 0.5 ? STATE_WINDUP : STATE_VOLLEY;
      e.stateT = e.state === STATE_WINDUP ? 1.1 : 0.9;
    } else if (e.state === STATE_WINDUP && e.stateT <= 0) {
      e.state = STATE_SLAM; e.stateT = e.phase ? 1.4 : 0.6;
      this.addWave(e.x, e.y, e.z, 13, dmg);
      this.slamAt(e.x, e.z, 4.5, dmg * 1.5, 14);
    } else if (e.state === STATE_SLAM && e.stateT <= 0) {
      if (e.phase && !e.second) { // phase 2: a second, faster ring
        e.second = true;
        this.addWave(e.x, e.y, e.z, 16, dmg);
        e.stateT = 0.6; return;
      }
      e.second = false;
      e.state = STATE_MOVE; e.cd = e.phase ? 1.6 : 2.6;
    } else if (e.state === STATE_VOLLEY && e.stateT <= 0 && tgt) {
      const n = e.phase ? 11 : 7;
      for (let k = 0; k < n; k++) this.shoot(e, tgt.x, tgt.z, 17, dmg * 0.8, (k - (n - 1) / 2) * 0.13, 1);
      e.state = STATE_MOVE; e.cd = e.phase ? 1.6 : 2.6;
    }
  }

  snapshot(): { foes: Float32Array; orbs: Float32Array } {
    const foes = new Float32Array(this.enemies.length * ROW);
    this.enemies.forEach((e, i) => {
      foes.set([e.id, e.type, e.x, e.z, e.y, Math.max(0, e.hp / e.max), e.status, e.state | (e.phase << 4) | (e.spawnT > 0 ? 32 : 0), e.yaw], i * ROW);
    });
    const orbs = new Float32Array(this.orbs.length * ORB_ROW);
    this.orbs.forEach((o, i) => orbs.set([o.x, o.y, o.z, o.big, o.id], i * ORB_ROW));
    return { foes, orbs };
  }
}
