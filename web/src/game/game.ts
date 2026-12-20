import * as THREE from 'three/webgpu';
import { audio } from '../audio';
import type { Net, RemotePeer } from '../net';
import { LocalPlayer, SLAM_CD, heroOf, makeAvatar, smoothRemote } from '../player';
import { held, matches } from '../input/bindings';
import { changed, settings } from '../settings';
import type { CastKind, Drive } from './animator';
import type { VictoryView } from '../ui/victory';
import { nearScale, occluder } from './materials';
import type { World } from '../world';
import { Combat, baseStats, type Fx } from './combat';
import { El, INFO, REACTION_COLOR, REACTION_NAME, Rx } from './elements';
import { EnemySim, HZ, type ReactionEvent, type TargetPlayer } from './enemies';
import { EnemyView } from './enemyView';
import { Hud } from './hud';
import { BRIDGES, DIFF, DIFFICULTIES, DUMMIES, ENCOUNTERS, Foe, ISLANDS, LEVEL, groundAt, inPool, solidAt, islandAt, partyScale, setDifficulty, spawnPoint, tickPools, wallAt, wallGap, WALLS as WALLS_REF, SIDE } from './level';
import { resetWallState, tickWalls, type CoverEvent } from './cover';
import { LEVELS } from '../levels';
import type { FoeEvent, SeenFoe } from './enemyView';
import { classOf, offers, transformerOffers, upgradeById, POWER_CARDS, type Upgrade } from './upgrades';
import { profile, type SavedRun } from './profile';
import { T, elId, talents } from './talents';
import { KS } from './flow';
import { anyCombo, comboName, learn } from './movebook';
import { Drop, DROP_CSS, DROP_NAME, Drops, rollDrops } from './drops';
import { perkList, type PerkView } from './perks';
import { powerDef } from './kits/powerdefs';
import { Vfx } from './vfx';
import { ViewModel } from './viewmodel';
import { Zones, type ZoneMsg } from './zones';
import { Chest, CHEST_REACH, CHEST_SHARDS } from './chest';

/**
 * Level flow and multiplayer glue.
 * The host decides the level state (which island is fighting, waves, wins) and runs enemies.
 * Everyone else follows the host's RunState and owns only their own hero.
 */

export interface RunState {
  id: number;          // changes when the level restarts
  checkpoint: number;  // highest island won (0 = only the landing)
  active: number;      // island currently fighting, -1 if none
  wave: number; waves: number; left: number;
  phase: 'explore' | 'fight' | 'wipe' | 'victory';
  respawn: number;     // bumps when everyone should return to the checkpoint
  /** End-of-run numbers per player (host-counted). rx = elemental reactions + learned combos, shown as Combos;
   *  reactions and combos are also given apart. crits is left out while nobody has landed one. */
  stats?: { name: string; el: number; dmg: number; rx: number; downs: number; kills: number; crits?: number; reactions: number; combos: number }[];
  time?: number;
  /** Level of the run (0 = Sunreach Valley, 1 = Rimefall Pass) and difficulty tier (index in DIFFICULTIES). */
  level?: number; diff?: number;
  /** Side maps cleared this run: bit per level. */
  side?: number;
  /** The side map's own fight, which runs beside the main path (only the players who walked in take part):
   *  sw = its wave (-1 / missing = not running), sws = its wave count, sl = foes left, sideFail bumps when it is lost. */
  sw?: number; sws?: number; sl?: number; sideFail?: number;
}

/** Difficulty the host picked in the lobby (index in DIFFICULTIES). */
const chosenDiff = (): number => Number(localStorage.getItem('difficulty') ?? 0) || 0;

const LAST = ISLANDS.filter((i) => !i.side).length - 1; // the boss area (side maps come after it)
/** Healing (tuned so a good player still loses health in fights): share of max health back after an island,
 *  health on revive, and what a health crystal gives. */
const ISLAND_HEAL = 0.3, REVIVE_HP = 0.35, HEALTH_DROP = 18;
const SELF = 'self';
/** Set on a hit's src (HitRow.crit) when it struck a crit point: host stats only. */
const CRIT_BIT = 8;
/** Shards (talent currency): per island won, for the Stormheart, for the win, and 1 per KILL_SHARDS kills. Each player
 *  earns their own; in co-op kills count / partyScale().count, since more players face more enemies. */
const ISLAND_SHARDS = 5, BOSS_SHARDS = 20, WIN_SHARDS = 10, KILL_SHARDS = 10;

export class Game {
  hud: Hud;
  vfx: Vfx;
  view: EnemyView;
  sim = new EnemySim();
  combat: Combat;
  player: LocalPlayer;
  vm: ViewModel;
  zones: Zones;
  drops: Drops;
  private zoneAcc = 0;
  /** Shardstones waiting to show their ability pick (after the fight). */
  private shards = 0;
  /** Teammates' positions for powers (reused objects, no allocation per frame). */
  private allyPos: { x: number; y: number; z: number }[] = [];
  private allyView: { x: number; y: number; z: number }[] = [];
  private pickStack = 0;
  private perks: PerkView[] = [];
  private seenLeech = 0;
  private leechGlow = 0;
  /** Host: the wave being fought had this many foes (for reinforcements). */
  private waveSize = 0;
  run: RunState = { id: 1, checkpoint: 0, active: -1, wave: 0, waves: 0, left: 0, phase: 'explore', respawn: 0, level: 0, diff: chosenDiff() };
  private wasHost = false;
  private myId = '';
  private remotes = new Map<string, { obj: THREE.Group; label: HTMLDivElement; el: number; last: THREE.Vector3; vel: THREE.Vector3; cast: number; hp: number; air: boolean; slam: boolean; combo: string; comboT: number; html: string }>();
  /** Mouse buttons held time (s), for held-ability poses. */
  private holdL = 0;
  private holdR = 0;
  private lastCharge = 0;
  private drive: Drive = { vx: 0, vy: 0, vz: 0, grounded: true, down: false, riding: false, carve: 0, sliding: false, gliding: false, aimYaw: 0, aimPitch: 0, holding: false, hand: 0 };
  private pendingHits: number[] = [];
  private snapAcc = 0;
  private runAcc = 0;
  private waveDelay = 0;
  private picksGiven = 0;
  /** Pick screens shown this run (every third one offers a keystone). */
  private pickNo = 0;
  // ---- meta progress (profile.ts / talents.ts): Shards, talents, the saved solo run
  /** Shards earned this run (already banked in the profile as they are earned). */
  private runShards = 0;
  /** Kills this run not yet turned into Shards (1 Shard per 10; co-op kills are divided by the party's enemy-count scale). */
  private killAcc = 0;
  /** Second Chance talent used this run. */
  private secondUsed = false;
  /** Island picks actually chosen (a save made while one is open re-offers it on resume). */
  private islandPicks = 0;
  /** The pick screen that is open: a Shardstone one is given back on resume. */
  private openPick: 'island' | 'stone' | 'start' | null = null;
  /** My own treasure chest (the reward for a won island): local, never pauses anything. */
  private chest: Chest;
  private eWas = false;
  /** Talents bought, read at run start (unlocks for the pick pool). */
  private allow: (id: string) => boolean = () => true;
  private rerolls = 1;
  /** Shards breakdown for the run-end screen. */
  private shardNote = '';
  /** Difficulty tier this win opened (-1 none), for the victory screen. */
  private unlockedTier = -1;
  /** This run wrote (or resumed) the saved solo run: clear it when the run ends. */
  private ownsSave = false;
  /** Host: seconds after a restart before an island fight may start. */
  private restartGrace = 0;
  /** Seconds until the "RUN CONTINUED" banner (0 = none). */
  private resumeFlash = 0;
  /** The level state the last phase event saw. */
  private seenSide = { sw: -1, fail: -1 };
  private seenPhase: Pick<RunState, 'phase' | 'wave' | 'active' | 'checkpoint'> = { phase: 'explore', wave: 0, active: -1, checkpoint: 0 };
  /** Start-of-run talent picks still to show. */
  private pendingStart = false;
  /** Talent flags read at run start. */
  private tal = { scavenger: false, prospector: false, second: false };
  private taken: string[] = [];
  private seenRespawn = 0;
  private seenRunId = 1;
  private reviveT = 0;
  private stats = new Map<string, { dmg: number; rx: number; downs: number; kills: number; crits: number; combos: number }>();
  /** Host: who was down last frame, so each fall counts once for everyone (not only the host). */
  private wasDown = new Map<string, boolean>();
  private startTime = performance.now();
  private tips = new Set<string>();
  private aimRay = new THREE.Raycaster();
  private v = new THREE.Vector3();
  private mouse = { left: false, right: false };
  /** basic/tech follow whatever keys or buttons the player bound them to */
  private syncMouse(): void { this.mouse.left = held('basic'); this.mouse.right = held('tech'); }
  private send: {
    snap: (d: ArrayBuffer) => void;
    run: (d: RunState) => void;
    hits: (d: number[]) => void;
    rx: (d: ReactionEvent[]) => void;
    waves: (d: number[]) => void;
    hurt: (d: number[], to: string) => void;
    fx: (d: Fx) => void;
    heal: (d: number[]) => void;
    revive: (to: string) => void;
    zone: (d: ZoneMsg) => void;
    drop: (d: number[]) => void;
    hz: (d: number[]) => void;
  };

  constructor(private scene: THREE.Scene, private camera: THREE.PerspectiveCamera, private canvas: HTMLCanvasElement, private net: Net, private world: World, ui: HTMLElement, el: El) {
    this.hud = new Hud(ui);
    this.vfx = new Vfx(scene, camera, ui);
    this.view = new EnemyView(scene);
    const open = (gate: number) => this.run.checkpoint >= gate;
    this.zones = new Zones(scene);
    this.drops = new Drops(scene);
    this.chest = new Chest(scene);
    this.drops.ground = (x, z) => groundAt(x, z, open) ?? -100;
    this.drops.onPick = (t, x, y, z) => this.pickDrop(t, x, y, z);
    this.player = new LocalPlayer(makeAvatar(el), camera, canvas, (x, z, y) => groundAt(x, z, open, y));
    scene.add(this.player.avatar);
    this.player.onFall = () => { this.hurtMe(15, this.player.pos.x, this.player.pos.z, 0); this.hud.flash('FELL!', '#ffd27a'); };
    const sp = spawnPoint(0);
    this.player.teleport(sp.x, sp.y, sp.z);

    this.openGate = open;
    this.combat = this.makeCombat(el);
    this.player.onSlam = (x, y, z, fall) => { this.combat.slamming(); this.vm.gesture('slam'); heroOf(this.player.avatar)?.anim.slam(fall); this.combat.slam(x, y, z, fall); };
    // V switches third / first person
    addEventListener('keydown', (e) => { if (matches('view', e.code) && !e.repeat && !(e.target instanceof HTMLInputElement)) { settings.view = settings.view === 'first' ? 'third' : 'first'; changed(); } });
    this.vfx.zoneSource = () => this.zones.list;
    this.zones.onSteam = (x, y, z, r) => { this.vfx.burst(x, y + 0.6, z, r * 1.2, [1.1, 1.1, 1.2], 0.35); this.vfx.steamBurst(x, y, z, r); this.vfx.number(x, y + 1.5, z, 'STEAM', '#e8f4ff', true); };
    this.zones.onCharge = (x, y, z, r) => { this.vfx.burst(x, y + 0.2, z, r * 1.2, [2.5, 2, 5], 0.5, true); this.vfx.number(x, y + 1.2, z, 'CHARGED', '#c9b6ff', true); };
    scene.add(camera);
    this.vm = new ViewModel(camera, el);
    this.vfx.ground = (x, z) => groundAt(x, z, open) ?? -100;
    this.hud.setElement(el);

    this.view.onDeath = (f) => {
      audio.foeDeath(f.type, f.x, f.y, f.z);
      if (this.net.isHost() && this.run.phase === 'fight') this.hostDrops(f.type, f.x, f.y, f.z);
      if (this.run.phase === 'fight') this.onKill(f.id, f.type, f.x, f.y, f.z);
      // the crystal creature shatters into shards instead of a glowing ball
      const boss = f.type === Foe.Boss;
      this.vfx.sparksAt(f.x, f.y + 1, f.z, El.Lightning, boss ? 60 : 12, boss ? 12 : 6, 0.1);
      for (let i = 0; i < (boss ? 40 : 10); i++) this.vfx.rocks.add(f.x, f.y + 1, f.z, (Math.random() - 0.5) * 8, 2 + Math.random() * 5, (Math.random() - 0.5) * 8, 1.1, 0.07 + Math.random() * 0.09, 18);
      this.vfx.burst(f.x, f.y + 0.1, f.z, boss ? 8 : 1.6, [1.6, 0.25, 1.1], 0.35, true);
    };
    this.view.onEvent = (k, f) => this.foeEvent(k, f);
    this.view.onHazard = (k, x, y, z, x2, z2) => {
      audio.hazardHit(k, x, y, z);
      const frost = LEVEL.index === 1;
      if (k === HZ.Tide) { this.world.setTide(y); return; }
      const near = Math.hypot(this.player.pos.x - x, this.player.pos.z - z) < 16;
      if (k === HZ.Lunge) return; // the grunt's own dash is the payoff
      if (k === HZ.Mortar) { this.vfx.burst(x, y + 0.3, z, 2.4, [2.2, 1.0, 2.6], 0.4, true); this.vfx.sparksAt(x, y + 0.4, z, El.Earth, 8, 6, 0.1); if (near) this.vfx.shake = Math.max(this.vfx.shake, 0.12); return; }
      if (k === HZ.Strike) {
        if (frost) for (let i = 0; i < 8; i++) this.vfx.rocks.add(x + (Math.random() - 0.5), y + 6 + Math.random() * 3, z + (Math.random() - 0.5), (Math.random() - 0.5) * 2, -14, (Math.random() - 0.5) * 2, 0.8, 0.08 + Math.random() * 0.1, 20);
        else this.vfx.bolt(x, y + 16, z, x, y, z, 0.14);
        this.vfx.burst(x, y + 0.2, z, 2.6, frost ? [1.2, 2.4, 3.4] : [2.6, 1.6, 4.2], 0.35, true);
      } else if (k === HZ.Arc) this.vfx.bolt(x, y + 4, z, x2, y + 0.6, z2, 0.1);
      else this.vfx.sparksAt((x + x2) / 2, y + 0.5, (z + z2) / 2, frost ? El.Water : El.Earth, 10, 6, 0.12);
      if (near) this.vfx.shake = Math.max(this.vfx.shake, k === HZ.Line ? 0.25 : 0.18);
    };
    this.view.onSlam = (f) => {
      audio.foeSlam(f.type, f.x, f.y, f.z);
      if (f.type === Foe.Brute) {
        this.vfx.burst(f.x, f.y + 0.1, f.z, 4.2, [3, 0.6, 0.5], 0.4, true);
        this.vfx.sparksAt(f.x, f.y, f.z, El.Earth, 20, 8, 0.15);
        if (this.player.pos.distanceTo(this.v.set(f.x, f.y, f.z)) < 14) this.vfx.shake = Math.max(this.vfx.shake, 0.35);
      }
    };

    canvas.addEventListener('contextmenu', (e) => e.preventDefault());

    // ---- networking ----
    const r = net.room;
    const snap = r.makeAction<ArrayBuffer>('snap');
    const run = r.makeAction<RunState>('run');
    const hits = r.makeAction<number[]>('hits');
    const rx = r.makeAction<ReactionEvent[]>('rx');
    const waves = r.makeAction<number[]>('waves');
    const hurt = r.makeAction<number[]>('hurt');
    const fx = r.makeAction<Fx>('fx');
    const heal = r.makeAction<number[]>('heal');
    const revive = r.makeAction<number>('revive');
    const zone = r.makeAction<ZoneMsg>('zone');
    const drop = r.makeAction<number[]>('drop');
    const hz = r.makeAction<number[]>('hz');
    this.send = {
      snap: (d) => { if (net.peers.size) void snap.send(d); },
      run: (d) => { if (net.peers.size) void run.send(d); },
      hits: (d) => void hits.send(d, { target: this.hostId() }),
      rx: (d) => { if (net.peers.size) void rx.send(d); },
      waves: (d) => { if (net.peers.size) void waves.send(d); },
      hurt: (d, to) => void hurt.send(d, { target: to }),
      fx: (d) => { if (net.peers.size) void fx.send(d); },
      heal: (d) => { if (net.peers.size) void heal.send(d); },
      revive: (to) => void revive.send(1, { target: to }),
      zone: (d) => { if (net.peers.size) void zone.send(d); },
      drop: (d) => { if (net.peers.size) void drop.send(d); },
      hz: (d) => { if (net.peers.size) void hz.send(d); },
    };
    drop.onMessage((d) => { if (!net.isHost()) for (let i = 0; i + 3 < d.length; i += 4) this.drops.spawn(d[i] as Drop, d[i + 1], d[i + 2], d[i + 3]); });
    zone.onMessage((d) => this.zones.add(d));
    hz.onMessage((d) => { if (!net.isHost()) this.view.addHazards(d); });
    snap.onMessage((d) => {
      if (net.isHost()) return;
      // Trystero may hand back a byte view rather than the raw buffer: copy the bytes before reading floats.
      const u8 = ArrayBuffer.isView(d) ? new Uint8Array(d.buffer, d.byteOffset, d.byteLength) : new Uint8Array(d as ArrayBuffer);
      const f = new Float32Array(u8.slice().buffer);
      const nf = f[0], no = f[1];
      this.view.apply(f.subarray(2, 2 + nf), f.subarray(2 + nf, 2 + nf + no));
    });
    run.onMessage((d) => { if (!net.isHost()) this.applyRun(d); });
    hits.onMessage((d, { peerId }) => {
      if (!net.isHost()) return;
      // 8 numbers per hit: id, el, dmg, knock, sx, sz, up, src (HitRow.src: 0 basic .. 5 combo)
      for (let i = 0; i + 7 < d.length; i += 8) { this.hostHit(d[i], d[i + 1] as El, d[i + 2], peerId, d[i + 4], d[i + 5], d[i + 3], d[i + 7]); if (d[i + 6]) this.sim.launch(d[i], d[i + 6]); }
    });
    rx.onMessage((d) => { if (!net.isHost()) d.forEach((e) => { try { this.showReaction(e); } catch (err) { console.error(err); } }); });
    waves.onMessage((d) => { for (let i = 0; i + 4 < d.length; i += 5) this.view.addWave(d[i], d[i + 1], d[i + 2], d[i + 3], d[i + 4]); });
    hurt.onMessage((d) => this.hurtMe(d[0], d[1], d[2], d[3]));
    fx.onMessage((d, { peerId }) => {
      audio.fx(d, peerId, this.remotes.get(peerId)?.obj.position ?? null);
      if (d.k === 'c') { this.remoteCombo(peerId, d.id); return; }
      this.combat.showRemote(d);
    });
    heal.onMessage((d) => this.healAt(d[0], d[1], d[2], d[3]));
    revive.onMessage(() => this.reviveMe());
    void r.getSelf().then((s) => { this.myId = s.peerId; });
    this.freshRun();
  }

  // ---------------------------------------------------------------- meta progress (talents, Shards, saved run)

  /** Talent effects on a fresh base: stats, pick pool, skill meter, combo cooldowns. */
  private openGate: (gate: number) => boolean = () => false;
  /** One Combat per element this player has used (switching back reuses it: no new pools or meshes). */
  private combats = new Map<El, Combat>();
  /** Combats of heroes you switched away from: ticked with no input for a few seconds so their rocks, rods and
   *  projectiles finish naturally instead of freezing in the air. */
  private retired: { c: Combat; t: number }[] = [];

  /** Build (or reuse) this element's Combat, wired to the game. */
  private makeCombat(el: El): Combat {
    const had = this.combats.get(el);
    if (had) return had;
    const open = this.openGate;
    const c = new Combat(el, this.vfx, this.view, {
      hit: (h) => {
        const src = (h.src ?? 0) | ((h as { crit?: boolean }).crit ? CRIT_BIT : 0);
        if (this.net.isHost()) this.hostHit(h.id, h.el, h.dmg, SELF, h.sx, h.sz, h.knock, src);
        if (this.net.isHost()) { if (h.up) this.sim.launch(h.id, h.up); }
        else this.pendingHits.push(h.id, h.el, h.dmg, h.knock, Math.round(h.sx * 10) / 10, Math.round(h.sz * 10) / 10, h.up, src);
      },
      fx: (f) => { this.send.fx(f); audio.fx(f, 'me', this.player.pos); },
      heal: (x, z, r, a) => { this.healAt(x, z, r, a); this.send.heal([x, z, r, a]); },
      blink: (dx, dz) => this.blink(dx, dz),
      cast: (k, alt) => { if (c === this.combat) this.onCast(k, alt); },
      zone: (z) => { this.zones.add(z); this.send.zone(z); },
      body: this.player,
    }, this.scene);
    c.powers.allies = () => this.allyView;
    c.onCombo = (id) => { if (c === this.combat) this.onCombo(id); };
    c.onHitmarker = (k) => this.hud.hitmarker(k);
    c.comboUnlocked = (id) => profile.comboUnlocked(el, id);
    c.flow.onGain = (n, why) => { if (c === this.combat) this.hud.flowGain(n, why); };
    c.flow.onLoss = (n) => { if (c === this.combat) this.hud.flowLoss(n); };
    c.groundY = (x, z) => groundAt(x, z, open) ?? -100;
    c.coverAt = (x, y, z) => wallAt(x, y, z) !== null;
    c.zoneAt = (x, z, kinds) => this.zones.at(x, z, kinds);
    c.wet = (x, z) => inPool(x, z) || this.zones.list.some((q) => q.k === 'water' && (q.x - x) ** 2 + (q.z - z) ** 2 < q.r * q.r);
    this.combats.set(el, c);
    return c;
  }

  /** Why switching hero is not possible right now ('' = it is). */
  switchBlock(): string {
    if (this.run.phase === 'fight') return 'Finish the fight first';
    if (this.player.down) return 'Not while you are down';
    if (this.run.phase === 'victory') return '';
    return '';
  }

  /**
   * Change hero inside the run, no lobby or loading. Keeps health, ult, Embers, Shards and run progress.
   * Upgrades are replayed on the new hero: shared ones stay, evolutions map by tier (evo1 -> evo1), and
   * hero-only cards (transformers, F powers) come back as Shardstones to choose again.
   * Returns '' on success, else why not.
   */
  switchHero(el: El): string {
    const why = this.switchBlock();
    if (why) return why;
    const prev = this.combat;
    if (prev.el === el) return '';
    const c = this.makeCombat(el);
    this.retired = this.retired.filter((r) => r.c !== c);
    this.retired.push({ c: prev, t: 12 });
    c.ult = prev.ult; c.embers = prev.embers;
    this.combat = c;
    const st = c.stats = baseStats();
    this.applyTalents();
    const kept: string[] = [];
    let refund = 0;
    for (const id of this.taken) { const u = upgradeById(el, id); if (u) { u.apply(st); kept.push(id); } else refund++; }
    this.taken = kept;
    for (let i = 0; i < c.embers; i++) st.dmg *= 1.03;
    c.powers.reset();
    this.shards += refund;
    this.player.speedMul = st.speed;
    this.player.hp = Math.min(st.maxHp, Math.max(1, this.player.hp));
    // the body: new hero model where the old one stood
    const old = this.player.avatar;
    const av = makeAvatar(el);
    av.position.copy(old.position); av.quaternion.copy(old.quaternion);
    this.scene.remove(old); this.scene.add(av);
    this.player.avatar = av;
    this.vm.setElement(el);
    this.hud.setElement(el);
    this.net.updateMe({ el, color: INFO[el].color });
    this.refreshPerks();
    const p = this.player.pos;
    this.vfx.burst(p.x, p.y + 0.2, p.z, 2.6, INFO[el].glow, 0.45, true);
    this.vfx.sparksAt(p.x, p.y + 1, p.z, el, 24, 6, 0.12);
    this.hud.flash(INFO[el].name.toUpperCase(), '#' + INFO[el].color.toString(16).padStart(6, '0'), refund ? `${refund} hero upgrade${refund > 1 ? 's' : ''} returned as Shardstone${refund > 1 ? 's' : ''}` : 'Hero changed');
    this.saveRun();
    return '';
  }

  private applyTalents(): void {
    const el = this.combat.el, st = this.combat.stats, has = (id: string) => profile.has(id);
    if (has(T.vital2)) st.maxHp = Math.round(st.maxHp * 1.1);
    else if (has(T.vital1)) st.maxHp = Math.round(st.maxHp * 1.05);
    if (has(elId(el, 'attune'))) st.dmg *= 1.05;
    this.combat.baseHurtLoss = has(T.steady) ? 10 : 15;
    this.combat.comboCdMul = has(T.comboCd) ? 0.85 : 1;
    this.rerolls = has(T.reroll) ? 2 : 1;
    const locked = new Set(talents.lockedCards(el));
    for (const n of talents.list()) if (n.cards && has(n.id)) for (const c of n.cards) locked.delete(c);
    this.allow = (id) => !locked.has(id);
    this.tal.scavenger = has(T.scavenger); this.tal.prospector = has(T.prospector); this.tal.second = has(T.second);
  }

  /** A new run (game start or restart): talents applied, counters reset, start picks queued. */
  private freshRun(): void {
    this.applyTalents();
    this.combat.resetCombos();
    this.runShards = 0; this.killAcc = 0; this.unlockedTier = -1; this.secondUsed = false; this.islandPicks = 0; this.openPick = null; this.shardNote = ''; this.chest?.clear();
    this.player.hp = this.combat.stats.maxHp;
    this.combat.ult = profile.has(T.headstart) ? 0.3 : 0;
    this.pendingStart = profile.has(elId(this.combat.el, 'power')) || profile.has(T.prepared);
    this.refreshPerks();
  }

  /** Chosen Power (pick your F power), then Prepared (pick a transformer). */
  private startPicks(): void {
    const el = this.combat.el;
    const tf = () => { if (profile.has(T.prepared)) this.showPick('Prepared: choose a transformer', undefined, 'start-tf'); };
    if (profile.has(elId(el, 'power')) && !this.combat.stats.power) this.showPick('Chosen Power: pick your F power', tf, 'start-power');
    else tf();
  }

  /** An enemy died during a fight (seen by every player). */
  private onKill(id: number, type: Foe, x: number, y: number, z: number): void {
    this.killAcc += 1 / partyScale(this.party()).count;
    if (!this.combat.foeDied(id) || type === Foe.Boss) return;
    audio.kill();
    // my kill: talent drops, for me only
    if (this.tal.scavenger && Math.random() < 0.06) this.drops.spawn(Math.random() < 0.55 ? Drop.Ult : Drop.Ember, x, y, z);
    if (this.tal.prospector && type === Foe.Brute && Math.random() < 0.08) this.drops.spawn(Drop.Shard, x, y, z);
  }

  private killShards(): number {
    const n = Math.floor(this.killAcc / KILL_SHARDS);
    this.killAcc -= n * KILL_SHARDS;
    return n;
  }

  /** Shards are banked in the profile as soon as they are earned (quitting never loses them). */
  private earn(n: number): void {
    if (n <= 0) return;
    this.runShards += n;
    profile.addShards(n);
    this.vfx.number(this.player.pos.x, this.player.pos.y + 2.4, this.player.pos.z, `+${n} SHARDS`, '#e7a6ff', true);
  }

  /** Solo only: save the run at an island checkpoint (and after each pick), so it can be continued later. */
  private saveRun(): void {
    if (this.net.peers.size || !this.net.isHost()) return; // co-op runs aren't resumable
    const rs = this.run;
    if (rs.checkpoint < 1 || rs.checkpoint >= LAST || rs.phase !== 'explore') return;
    const st = this.combat.stats;
    profile.saveRun({
      el: this.combat.el, checkpoint: rs.checkpoint, picksGiven: this.islandPicks, pickNo: this.pickNo - (this.openPick === 'island' ? 1 : 0),
      hp: Math.max(1, this.player.down ? st.maxHp * REVIVE_HP : this.player.hp), ult: this.combat.ult, taken: [...this.taken],
      embers: this.combat.embers, stones: this.shards + (this.openPick === 'stone' ? 1 : 0), runShards: this.runShards, killAcc: this.killAcc,
      time: Math.round((performance.now() - this.startTime) / 1000), second: this.secondUsed,
    });
    this.ownsSave = true;
  }

  /** Continue a saved solo run: replay its picks on a fresh hero and put the level at its checkpoint. */
  resume(r: SavedRun): boolean {
    const el = this.combat.el;
    if (r.el !== el || r.checkpoint < 1 || r.checkpoint >= LAST) return false;
    const st = this.combat.stats = baseStats();
    this.applyTalents();
    this.taken = [];
    for (const id of r.taken) { const u = upgradeById(el, id); if (u) { u.apply(st); this.taken.push(id); } }
    for (let i = 0; i < r.embers; i++) st.dmg *= 1.03;
    this.combat.embers = r.embers;
    this.shards = r.stones;
    this.player.speedMul = st.speed;
    this.player.hp = Math.min(st.maxHp, r.hp);
    this.combat.ult = r.ult;
    this.picksGiven = this.islandPicks = r.picksGiven; this.pickNo = r.pickNo;
    this.runShards = r.runShards; this.killAcc = r.killAcc; this.secondUsed = r.second;
    this.startTime = performance.now() - r.time * 1000;
    this.pendingStart = false;
    this.run = { ...this.run, checkpoint: r.checkpoint, active: -1, wave: 0, waves: 0, left: 0, phase: 'explore' };
    const sp = spawnPoint(r.checkpoint);
    this.player.teleport(sp.x, sp.y, sp.z);
    this.ownsSave = true;
    this.refreshPerks();
    this.resumeFlash = 2.5; // shown once the loading veil is gone
    return true;
  }

  /** Debug / tests: the meta state of this run. */
  meta() {
    return { runShards: this.runShards, killAcc: this.killAcc, secondUsed: this.secondUsed, islandPicks: this.islandPicks, pickNo: this.pickNo, taken: this.taken, ownsSave: this.ownsSave, rerolls: this.rerolls, profile: profile.dump() };
  }

  /** A kit used an ability: hands in first person, the body in third person, and friends see it too. */
  private onCast(k: CastKind, alt = false): void {
    this.vm.cast(k);
    audio.cast(this.combat.el, k, this.player.pos, true);
    const charged = alt || (this.combat.el === El.Earth && k === 'basic' && this.lastCharge > 0.35);
    heroOf(this.player.avatar)?.cast(k, charged);
    this.player.castSeq = (this.player.castSeq + 1) % 1000;
    this.player.castKind = ['basic', 'tech', 'move', 'ult'].indexOf(k);
    this.player.castCharged = charged ? 1 : 0;
  }

  private hostId(): string {
    let best: RemotePeer | null = null;
    for (const p of this.net.peers.values()) if (p.hello && (!best || p.hello.joinedAt < best.hello!.joinedAt)) best = p;
    return best?.id ?? '';
  }

  // ---------------------------------------------------------------- host side

  /** `src` may carry CRIT_BIT (a crit-point hit, for the stats); the sim gets the move kind without it. */
  private hostHit(id: number, el: El, dmg: number, by: string, sx: number, sz: number, knock: number, src = -1): void {
    const crit = src >= 0 && (src & CRIT_BIT) !== 0;
    if (src >= 0) src &= CRIT_BIT - 1;
    const dealt = this.sim.hit(id, el, dmg, by, sx, sz, knock, src, crit);
    const s = this.statFor(by);
    s.dmg += dealt;
    if (crit && dealt > 0) s.crits++;
  }

  private statFor(id: string) {
    let s = this.stats.get(id);
    if (!s) { s = { dmg: 0, rx: 0, downs: 0, kills: 0, crits: 0, combos: 0 }; this.stats.set(id, s); }
    return s;
  }

  private targets(): TargetPlayer[] {
    const out: TargetPlayer[] = [{ id: SELF, x: this.player.pos.x, y: this.player.pos.y, z: this.player.pos.z, down: this.player.down }];
    for (const p of this.net.peers.values()) if (p.state) out.push({ id: p.id, x: p.state.p[0], y: p.state.p[1], z: p.state.p[2], down: p.state.anim === 2 });
    return out;
  }

  private spawnDummies(): void {
    for (const d of DUMMIES) {
      const e = this.sim.spawn(Foe.Spitter, 0, 6, d.x, d.z);
      e.dummy = true;
    }
  }

  /** Players in the game right now (me + connected peers). Read at every spawn, so joiners raise new waves. */
  private party(): number { return this.net.peers.size + 1; }

  private startWave(island = this.run.active, wave = this.run.wave, party = this.party()): void {
    const list = ENCOUNTERS[island][wave];
    const ps = partyScale(party);
    const foes = list.filter((f) => f !== Foe.Boss);
    // more players: more foes (count x ps.count, rounded) and tougher ones (hp x ps.hp)
    const extra = Math.round(foes.length * ps.count) - foes.length;
    const all = [...list];
    for (let i = 0; i < extra; i++) all.push(foes[i % foes.length]);
    const made: ReturnType<EnemySim["spawn"]>[] = [];
    for (const f of all) {
      const e = this.sim.spawn(f, island, f === Foe.Boss ? ps.boss : ps.hp);
      // attack sooner after spawning (they used to idle 1-2 s)
      e.cd = 0.4 + Math.random() * 0.6;
      made.push(e);
    }
    // elites (enemies.ts ELITE): none in the first area, then DIFF.elites per wave, one more per extra player
    if (island > 0 && !list.includes(Foe.Boss)) this.sim.promote(made, DIFF.elites + Math.floor((party - 1) / 2));
    if (island === this.run.active) this.waveSize = all.length;
  }

  /** Host: roll what a defeated foe drops and give every player their own copy. */
  private hostDrops(type: Foe, x: number, y: number, z: number): void {
    const list = rollDrops(type);
    if (!list.length) return;
    const flat: number[] = [];
    for (const d of list) { this.drops.spawn(d, x, y, z); flat.push(d, Math.round(x * 100) / 100, Math.round(y * 100) / 100, Math.round(z * 100) / 100); }
    this.send.drop(flat);
  }

  /** I collected a drop: apply it to me only. */
  private pickDrop(t: Drop, x: number, y: number, z: number): void {
    audio.pickup(t);
    const st = this.combat.stats;
    if (t === Drop.Health) this.player.hp = Math.min(st.maxHp, this.player.hp + HEALTH_DROP);
    else if (t === Drop.Ult) this.combat.ult = Math.min(1, this.combat.ult + 0.15);
    else if (t === Drop.Ember) { this.combat.embers++; st.dmg *= 1.03; this.refreshPerks(); }
    else if (t === Drop.Shard) { this.shards++; this.refreshPerks(); if (this.run.phase === 'fight') this.hud.flash('SHARDSTONE', DROP_CSS[t], 'A new ability to choose when this fight is over'); }
    const css = DROP_CSS[t];
    const rgb: [number, number, number] = t === Drop.Health ? [0.6, 3, 0.9] : t === Drop.Ult ? [0.7, 2, 3.5] : t === Drop.Ember ? [3.5, 1.5, 0.3] : [2.5, 1, 3.6];
    this.vfx.burst(this.player.pos.x, this.player.pos.y + 0.9, this.player.pos.z, t === Drop.Shard ? 2.2 : 1.1, rgb.map((v) => v * 0.45) as [number, number, number], 0.3, true);
    this.vfx.number(x, y + 0.6 + (this.pickStack++ % 3) * 0.45, z, DROP_NAME[t], css, true);
  }

  /** Island won: my own chest appears a few steps ahead (the first island of each level gives none: about 5 picks a run). */
  private dropChest(earned: number): void {
    if (this.chest.active) this.leaveChest();
    if (earned % LAST === 1) { this.islandPicks++; return; }
    const p = this.player.pos, yaw = this.player.camYaw;
    const x = p.x - Math.sin(yaw) * 4, z = p.z - Math.cos(yaw) * 4;
    const open = (gate: number) => this.run.checkpoint >= gate;
    const y = groundAt(x, z, open, p.y + 1.5) ?? p.y;
    this.chest.spawn(x, y, z, Math.atan2(p.x - x, p.z - z));
    this.tip('chest', 'A <b>treasure chest</b> appeared. Walk up and press <b>E</b> to open it, or leave it for Shards.');
  }

  /** The chest was left closed (or its pick closed): Shards instead, and the pick counts as used. */
  private leaveChest(): void {
    this.chest.clear();
    this.islandPicks++;
    this.earn(CHEST_SHARDS);
  }

  /** E at the chest: its pick screen opens (3 cards). Take one, or close it for Shards. */
  private openChest(): void {
    this.chest.clear();
    this.showPick('Treasure chest: take one');
    const foot = document.querySelector('.picks .pick-foot');
    if (!foot) return;
    const btn = document.createElement('button');
    btn.className = 'ghost';
    btn.innerHTML = `Leave it &middot; +${CHEST_SHARDS} Shards`;
    btn.addEventListener('click', () => {
      const h = this.hud as unknown as { picks: HTMLElement | null; onPickKey: unknown; onReroll: unknown };
      h.picks?.remove(); h.picks = null; h.onPickKey = null; h.onReroll = null;
      this.openPick = null; this.pickNo = Math.max(0, this.pickNo - 1);
      this.leaveChest();
    });
    foot.append(btn);
  }

  /** Show an upgrade pick (island reward, Shardstone, or a start-of-run talent pick), never two at once. */
  private showPick(title?: string, after?: (u: Upgrade) => void, kind: 'island' | 'stone' | 'start-tf' | 'start-power' = 'island'): void {
    const el = this.combat.el, shard = kind === 'stone', no = kind === 'island' ? this.pickNo++ : this.pickNo;
    const deal = (avoid: string[]): Upgrade[] => kind === 'start-tf' ? transformerOffers(el, this.combat.stats, this.taken, avoid, this.allow)
      : kind === 'start-power' ? POWER_CARDS[el].slice()
        : offers(el, this.combat.stats, this.taken, no, avoid, shard, this.allow);
    let hand = deal([]);
    if (!hand.length) { after?.(null as unknown as Upgrade); return; }
    this.openPick = kind === 'island' ? 'island' : kind === 'stone' ? 'stone' : 'start';
    this.hud.showPicks(hand, (u) => {
      this.openPick = null;
      if (kind === 'island') this.islandPicks++;
      const st = this.combat.stats;
      this.taken.push(u.id);
      const hadPower = st.power;
      u.apply(st);
      if (u.kind === 'power' && hadPower !== st.power) this.combat.powers.cd = 0;
      this.player.speedMul = st.speed;
      this.player.hp = Math.min(this.player.hp, st.maxHp);
      const k = classOf(u, el);
      this.hud.flash(u.name.toUpperCase(), k === 'keystone' ? '#ff7ab0' : '#' + INFO[el].color.toString(16).padStart(6, '0'), u.cost ? `${u.desc} / ${u.cost}` : u.desc);
      this.refreshPerks();
      if (kind === 'island' || kind === 'stone') this.saveRun();
      after?.(u);
    }, title, {
      classOf: (u) => classOf(u, el),
      reroll: kind === 'start-power' ? undefined : () => (hand = deal(hand.map((u) => u.id))),
      rerolls: this.rerolls,
      icon: (u) => (u.kind === 'power' ? powerDef(u.id)?.glyph ?? '' : ''),
      note: (u) => { const cur = this.combat.stats.power; return u.kind === 'power' && cur && cur !== u.id ? `Replaces ${powerDef(cur)?.name ?? 'your power'}` : ''; },
    });
  }

  /** I landed a learned combo: its name punches in, NEW the first time ever; friends see it over my head. */
  private onCombo(id: string): void {
    const el = this.combat.el;
    if (this.net.isHost()) this.statFor(SELF).combos++;
    const isNew = learn(id);
    audio.combo();
    this.hud.combo(comboName(el, id), isNew, '#' + INFO[el].color.toString(16).padStart(6, '0'));
    this.vfx.shake = Math.max(this.vfx.shake, 0.18);
    this.send.fx({ k: 'c', id });
  }

  /** A friend landed a combo: show its name on their name tag for a moment. */
  private remoteCombo(peerId: string, id: string): void {
    const r = this.remotes.get(peerId);
    if (!r || typeof id !== 'string') return;
    if (this.net.isHost()) this.statFor(peerId).combos++;
    r.combo = anyCombo(id)?.name ?? '';
    r.comboT = r.combo ? 1.6 : 0;
  }

  private refreshPerks(): void {
    const s = this.combat.stats;
    this.perks = perkList(this.combat.el, this.taken, [s.evo1, s.evo2, s.evo3], this.combat.embers, this.shards, s.mods, s.power);
    this.hud.setPerks(this.perks);
  }

  /** For the pause menu: everything you have this run. */
  perkSummary(): PerkView[] { return this.perks; }

  private hostUpdate(dt: number): void {
    if (!this.wasHost) {
      // Became host (start, or the previous host left): rebuild enemies from the level state.
      this.wasHost = true;
      this.sim.clear();
      this.spawnDummies();
      if (this.run.phase === 'fight' || this.run.phase === 'wipe') { this.run.phase = 'explore'; this.run.active = -1; }
      this.sim.onSummon = (island, count) => {
        const ps = partyScale(this.party());
        for (let i = 0; i < Math.round(count * ps.count); i++) this.sim.spawn(Foe.Grunt, island, ps.hp).cd = 0.5 + Math.random() * 0.5;
      };
      this.broadcastRun();
    }
    const players = this.targets();
    const rs = this.run;
    // stats: a fall counts once per player, whoever's machine it happened on; kills go to the last hitter
    for (const p of players) { if (p.down && !this.wasDown.get(p.id)) this.statFor(p.id).downs++; this.wasDown.set(p.id, p.down); }
    for (const by of this.sim.kills) this.statFor(by).kills++;
    this.sim.kills = [];
    const sideIsl = ISLANDS[SIDE.island]?.side ? SIDE.island : -1;
    const foes = () => this.sim.enemies.filter((e) => !e.dummy && e.island !== sideIsl).length;
    if (this.restartGrace <= 0) this.hostSide(dt, players);
    // players inside a running side map sit out the main path (a wipe needs everyone else down)
    const sideOn = (rs.sw ?? -1) >= 0;
    const mainPlayers = sideOn ? players.filter((p) => !this.inSide(p.x, p.y, p.z)) : players;

    if (this.restartGrace > 0) this.restartGrace -= dt;
    else if (rs.phase === 'explore' && rs.checkpoint < LAST) {
      const next = rs.checkpoint + 1;
      const isl = ISLANDS[next];
      const inside = players.some((p) => !p.down && (p.x - isl.x) ** 2 + (p.z - isl.z) ** 2 < (isl.r - 3.5) ** 2 && Math.abs(p.y - isl.y) < 2);
      if (inside) {
        rs.phase = 'fight'; rs.active = next; rs.wave = 0; rs.waves = ENCOUNTERS[next].length;
        this.startWave();
        this.broadcastRun();
      }
    } else if (rs.phase === 'fight') {
      if (mainPlayers.length > 0 && mainPlayers.every((p) => p.down)) {
        rs.phase = 'wipe'; this.waveDelay = 4;
        this.broadcastRun();
      } else if (rs.wave + 1 < rs.waves && rs.active !== LAST && foes() > 0 && foes() <= Math.max(1, Math.floor(this.waveSize * 0.25))) {
        // Reinforcements: the next wave pours in while the last few of this one are still standing,
        // so the fight never stalls on cleanup.
        this.waveDelay -= dt;
        if (this.waveDelay <= -2) { this.waveDelay = 0; rs.wave++; this.startWave(); this.broadcastRun(); }
      } else if (foes() === 0) {
        this.waveDelay -= dt;
        if (this.waveDelay <= -0.8) {
          this.waveDelay = 0;
          if (rs.wave + 1 < rs.waves) { rs.wave++; this.startWave(); }
          else {
            rs.checkpoint = rs.active; rs.active = -1;
            rs.phase = rs.checkpoint >= LAST ? 'victory' : 'explore';
            // a level's boss is down and another level follows: on to it (same run, upgrades kept)
            if (rs.phase === 'victory' && (rs.level ?? 0) + 1 < LEVELS.length) { rs.level = (rs.level ?? 0) + 1; rs.checkpoint = 0; rs.phase = 'explore'; rs.respawn++; this.sim.clear(); this.zones.clear(); }
            if (rs.phase === 'victory') { rs.stats = this.endStats(); rs.time = Math.round((performance.now() - this.startTime) / 1000); }
          }
          this.broadcastRun();
        }
      }
      rs.left = foes();
    } else if (rs.phase === 'wipe') {
      this.waveDelay -= dt;
      if (this.waveDelay <= 0) {
        this.sim.clear(); this.spawnDummies(); this.zones.clear();
        rs.phase = 'explore'; rs.active = -1; rs.respawn++;
        this.broadcastRun();
      }
    }

    this.zoneAcc += dt;
    if (this.zoneAcc >= 0.25) { this.sim.zoneTick(this.zones.list, this.zoneAcc); this.zoneAcc = 0; }
    this.sim.update(dt, players, 1);
    for (const h of this.sim.hurts) {
      if (h.to === SELF) this.hurtMe(h.dmg, h.x, h.z, h.knock);
      else this.send.hurt([h.dmg, h.x, h.z, h.knock], h.to);
    }
    this.sim.hurts = [];
    if (this.sim.reactions.length) {
      // one bad effect must never stop the game: the list is always cleared
      for (const e of this.sim.reactions) { this.statFor(e.by).rx++; try { this.showReaction(e); } catch (err) { console.error(err); } }
      this.send.rx(this.sim.reactions);
      this.sim.reactions = [];
    }
    if (this.sim.waveEvents.length) {
      const flat: number[] = [];
      for (const w of this.sim.waveEvents) { this.view.addWave(w.x, w.y, w.z, w.speed, w.maxR); flat.push(w.x, w.y, w.z, w.speed, w.maxR); }
      this.send.waves(flat);
      this.sim.waveEvents = [];
    }
    if (this.sim.hazardEvents.length) {
      const flat: number[] = [];
      for (const h of this.sim.hazardEvents) flat.push(h.k, h.x, h.y, h.z, h.dx, h.dz, h.len, h.w, h.t);
      this.view.addHazards(flat); this.send.hz(flat);
      this.sim.hazardEvents = [];
    }
    const { foes: fs, orbs } = this.sim.snapshot();
    this.view.apply(fs, orbs);
    this.snapAcc += dt;
    if (this.snapAcc >= 0.05) {
      this.snapAcc = 0;
      const buf = new Float32Array(2 + fs.length + orbs.length);
      buf[0] = fs.length; buf[1] = orbs.length; buf.set(fs, 2); buf.set(orbs, 2 + fs.length);
      this.send.snap(buf.buffer);
    }
    this.runAcc += dt;
    if (this.runAcc > 1) { this.runAcc = 0; this.send.run(this.run); }
    this.applyRun(this.run);
  }

  private endStats(): RunState['stats'] {
    const list = [{ id: SELF, name: this.net.me.name, el: this.net.me.el }];
    for (const p of this.net.peers.values()) if (p.hello) list.push({ id: p.id, name: p.hello.name, el: p.hello.el });
    const anyCrit = list.some((p) => this.statFor(p.id).crits > 0);
    return list.map((p) => {
      const s = this.statFor(p.id);
      return { name: p.name, el: p.el, dmg: Math.round(s.dmg), rx: s.rx + s.combos, downs: s.downs, kills: s.kills, ...(anyCrit ? { crits: s.crits } : {}), reactions: s.rx, combos: s.combos };
    });
  }

  private broadcastRun(): void { this.send.run(this.run); this.runAcc = 0; }

  isHost(): boolean { return this.net.isHost(); }

  /** Host: start the whole level again (after victory, or from the pause menu). */
  restart(): void {
    if (!this.net.isHost()) return;
    this.run = { id: this.run.id + 1, checkpoint: 0, active: -1, wave: 0, waves: 0, left: 0, phase: 'explore', respawn: this.run.respawn + 1, level: 0, diff: chosenDiff() };
    this.stats.clear(); this.wasDown.clear(); this.startTime = performance.now();
    // everyone is still standing where they were for a moment (remote positions lag): don't start a fight
    // on the island they are teleported away from
    this.restartGrace = 1.5;
    if (this.ownsSave) { profile.clearRun(); this.ownsSave = false; }
    this.sim.clear(); this.spawnDummies();
    this.drops.clear();
    this.broadcastRun();
  }

  // ---------------------------------------------------------------- everyone

  /** Everyone: the run moved to another level. Swap the world, clear what belonged to the old one. */
  /** Set by main.ts: a new level's world was just built (cover its shader compile with the loading veil). */
  onLevel?: (name: string) => void;

  private enterLevel(i: number): void {
    this.world.setLevel(i);
    this.onLevel?.(LEVEL.name);
    this.zones.clear(); this.drops.clear();
    if (this.net.isHost()) { this.sim.clear(); this.spawnDummies(); }
    if (i > 0) this.hud.flash(LEVEL.name.toUpperCase(), '#bfe8ff', 'A new level');
    const bn = document.querySelector('.boss-name'); if (bn) bn.textContent = LEVEL.boss.toUpperCase();
  }

  /** Effects when cover changes: wood catches fire or burns out, stone breaks, metal charges, ice melts or refreezes. */
  private coverEvent(ev: CoverEvent): void {
    const w = ev.w, y = ISLANDS[w.island].y, x = (w.ax + w.bx) / 2, z = (w.az + w.bz) / 2, len = Math.hypot(w.bx - w.ax, w.bz - w.az);
    const along = (f: (px: number, pz: number) => void, n: number) => { for (let i = 0; i < n; i++) { const t = (i + 0.5) / n; f(w.ax + (w.bx - w.ax) * t, w.az + (w.bz - w.az) * t); } };
    audio.wall(ev.k, x, y, z);
    switch (ev.k) {
      case 'ignite': along((px, pz) => this.vfx.burst(px, y + 1, pz, 1.2, [3, 1.2, 0.3], 0.5), Math.ceil(len / 1.5)); this.vfx.number(x, y + w.h + 0.8, z, 'BURNING', '#ffb060', true); break;
      case 'burnout': along((px, pz) => { this.vfx.burst(px, y + 0.8, pz, 1.5, [2.4, 0.9, 0.2], 0.6); this.vfx.burst(px, y + 1.6, pz, 1.2, [0.35, 0.3, 0.28], 1.2); }, Math.ceil(len / 1.2)); break;
      case 'out': along((px, pz) => this.vfx.burst(px, y + 1.4, pz, 1.2, [0.45, 0.47, 0.5], 0.9), Math.ceil(len / 1.5)); this.vfx.number(x, y + w.h + 0.8, z, 'PUT OUT', '#cfe6ff', true); break;
      case 'break':
        along((px, pz) => { for (let i = 0; i < 5; i++) this.vfx.rocks.add(px, y + 1 + Math.random() * w.h, pz, (Math.random() - 0.5) * 8, 2 + Math.random() * 5, (Math.random() - 0.5) * 8, 1, 0.1 + Math.random() * 0.14, 18); }, Math.ceil(len / 1));
        this.vfx.burst(x, y + 1, z, len * 0.7, [0.9, 0.8, 0.65], 0.6); this.vfx.number(x, y + w.h + 0.8, z, 'SMASHED', '#e8d2a8', true); break;
      case 'charge': this.vfx.bolt(x, y + w.h + 6, z, x, y + w.h + 1.2, z, 0.18); this.vfx.number(x, y + w.h + 1.6, z, 'CHARGED', '#bfe0ff', true); break;
      case 'melt': along((px, pz) => this.vfx.burst(px, y + 1, pz, 1.2, [0.45, 0.55, 0.65], 0.9), Math.ceil(len / 1.2)); this.vfx.number(x, y + w.h + 0.8, z, 'MELTED', '#bfe8ff', true); break;
      case 'freeze': along((px, pz) => this.vfx.burst(px, y + 1, pz, 1.4, [0.6, 1.0, 1.4], 0.4, true), Math.ceil(len / 1.2)); this.vfx.number(x, y + w.h + 0.8, z, 'FROZEN', '#bfe8ff', true); break;
    }
  }

  /** Is this level's side map still to be done, and its door reached (the area holding it is won)? */
  private sideOpen(rs: RunState): boolean {
    return !!ISLANDS[SIDE.island]?.side && rs.checkpoint >= SIDE.door.island && !((rs.side ?? 0) & (1 << (rs.level ?? 0)));
  }
  private inSide(x: number, y: number, z: number): boolean {
    const s = ISLANDS[SIDE.island];
    return !!s?.side && (x - s.x) ** 2 + (z - s.z) ** 2 < s.r * s.r && Math.abs(y - s.y) < 14;
  }
  private sideDelay = 0;
  /**
   * Host: the side map's fight, separate from the main path. It starts when someone walks in through the door,
   * only the players inside it count for its size, and the others carry on (they can join through the door any
   * time). It is lost when nobody standing is left inside (all down, or all walked out): its foes vanish and it
   * can be tried again. Won: the prize at the way out, once per level.
   */
  private hostSide(dt: number, players: ReturnType<Game['targets']>): void {
    const rs = this.run, isl = SIDE.island;
    if (!ISLANDS[isl]?.side) return;
    const inside = players.filter((p) => this.inSide(p.x, p.y, p.z));
    const on = (rs.sw ?? -1) >= 0;
    if (!on) {
      if (!this.sideOpen(rs) || !inside.some((p) => !p.down) || rs.phase === 'wipe' || rs.phase === 'victory') return;
      rs.sw = 0; rs.sws = ENCOUNTERS[isl].length; this.sideDelay = 0;
      this.startWave(isl, 0, inside.length);
      if (SIDE.kind === 'tide') this.sim.startFlood(isl);
      rs.sl = this.sim.enemies.filter((e) => e.island === isl).length;
      this.broadcastRun();
      return;
    }
    const left = this.sim.enemies.filter((e) => e.island === isl && !e.dummy).length;
    if (!inside.some((p) => !p.down)) {
      // lost: everyone in it is down or gone; the downed are sent back to the door (clients read sideFail)
      this.sim.enemies = this.sim.enemies.filter((e) => e.island !== isl);
      this.sim.stopFlood();
      rs.sw = -1; rs.sideFail = (rs.sideFail ?? 0) + 1;
      this.broadcastRun();
      return;
    }
    if (left === 0) {
      this.sideDelay -= dt;
      if (this.sideDelay > -0.8) return;
      this.sideDelay = 0;
      if (rs.sw! + 1 < (rs.sws ?? 1)) { rs.sw!++; this.startWave(isl, rs.sw!, inside.length); }
      else {
        rs.side = (rs.side ?? 0) | (1 << (rs.level ?? 0)); rs.sw = -1;
        this.sim.stopFlood();
        for (let k = 0; k < 2; k++) this.hostDrops(Foe.Boss, SIDE.exit.x + (k - 0.5) * 2, ISLANDS[isl].y, SIDE.exit.z + 2);
      }
      rs.sl = this.sim.enemies.filter((e) => e.island === isl).length;
      this.broadcastRun();
    } else if (rs.sl !== left) rs.sl = left;
  }

  /** Each player on their own: the hidden door takes you into the side map, the ring there takes you back out. */
  private sidePortals(): void {
    const s = ISLANDS[SIDE.island];
    if (!s?.side) return;
    const rs = this.run, door = this.sideOpen(rs), exit = true;
    this.world.setPortals(door, exit);
    if (this.player.down) return;
    const p = this.player.pos, di = ISLANDS[SIDE.door.island];
    const near = (x: number, z: number, y: number) => (p.x - x) ** 2 + (p.z - z) ** 2 < 1.6 * 1.6 && Math.abs(p.y - y) < 2;
    if (door && near(SIDE.door.x, SIDE.door.z, di.y)) {
      const a = Math.atan2(s.x - SIDE.exit.x, s.z - SIDE.exit.z);
      this.player.teleport(SIDE.exit.x + Math.sin(a) * 3, s.y + 0.2, SIDE.exit.z + Math.cos(a) * 3);
      this.vfx.burst(this.player.pos.x, s.y + 1, this.player.pos.z, 2.5, [0.6, 1.6, 2.2], 0.5, true);
    } else if (exit && near(SIDE.exit.x, SIDE.exit.z, s.y)) {
      const a = Math.atan2(di.x - SIDE.door.x, di.z - SIDE.door.z);
      this.player.teleport(SIDE.door.x + Math.sin(a) * 3, di.y + 0.2, SIDE.door.z + Math.cos(a) * 3);
      this.vfx.burst(this.player.pos.x, di.y + 1, this.player.pos.z, 2.5, [0.6, 1.6, 2.2], 0.5, true);
    }
  }

  private coverAcc = 0;
  /** Ongoing cover effects, drawn by everyone: arcs from charged metal to the foes it is shocking. */
  private coverFx(dt: number): void {
    this.coverAcc += dt;
    if (this.coverAcc < 0.18) return;
    this.coverAcc = 0;
    for (const w of WALLS_REF) {
      if (w.mat !== 'metal' || !w.charge) continue;
      const y = ISLANDS[w.island].y;
      let n = 0;
      for (const f of this.view.targets()) {
        if (n >= 3 || Math.abs(f.y - y) > 4 || wallGap(w, f.x, f.z).d > 7 + f.r) continue;
        const t = Math.random(), sx = w.ax + (w.bx - w.ax) * t, sz = w.az + (w.bz - w.az) * t;
        this.vfx.bolt(sx, y + w.h + 1.4, sz, f.x, f.y + f.h * 0.6, f.z, 0.1); n++;
      }
    }
  }

  /** Effects and labels when a special foe changes: shield shattered, shell flipped, flier downed, mirror up. */
  private foeEvent(k: FoeEvent, f: SeenFoe): void {
    const y = f.y + 1.2;
    audio.foeEvent(k, f.x, f.y, f.z);
    if (k === 'shatter') {
      this.vfx.burst(f.x, y, f.z, 2.2, [2.2, 1.4, 3.2], 0.35, true);
      for (let i = 0; i < 14; i++) this.vfx.rocks.add(f.x + Math.sin(f.yaw) * 1.1, y, f.z + Math.cos(f.yaw) * 1.1, (Math.random() - 0.5) * 7, 2 + Math.random() * 4, (Math.random() - 0.5) * 7, 1, 0.06 + Math.random() * 0.08, 18);
      this.vfx.number(f.x, y + 1.6, f.z, 'SHATTERED', '#ffd86a', true);
    } else if (k === 'flip') this.vfx.number(f.x, y + 0.8, f.z, 'FLIPPED', '#ffd86a', true);
    else if (k === 'downed') { this.vfx.burst(f.x, f.y + 0.2, f.z, 1.8, [2.2, 2.0, 1.2], 0.35, true); this.vfx.number(f.x, y + 0.8, f.z, 'DOWNED', '#ffd86a', true); }
    else if (k === 'mirror') this.vfx.number(f.x, y + 2.4, f.z, 'MIRROR', '#cfe6ff', true);
    else if (k === 'shieldBack') this.vfx.burst(f.x, y, f.z, 1.4, [1.4, 1.0, 2.2], 0.3, true);
  }

  private applyRun(rs: RunState): void {
    this.run = rs;
    setDifficulty(rs.diff ?? 0);
    if ((rs.level ?? 0) !== LEVEL.index) this.enterLevel(rs.level ?? 0);
    for (const b of BRIDGES) if (b.gate >= 0) this.world.setGate(b.gate, rs.checkpoint >= b.gate);
    ISLANDS.forEach((_, i) => this.world.setBarrier(i, ISLANDS[i].side ? (rs.sw ?? -1) >= 0 : rs.phase === 'fight' && rs.active === i));

    if (rs.id !== this.seenRunId) {
      // level restarted: fresh hero
      this.seenRunId = rs.id; this.picksGiven = 0; this.pickNo = 0; this.taken = []; this.combat.flow.reset(); this.chest.clear();
      this.combat.stats = baseStats(); this.combat.embers = 0; this.shards = 0; this.combat.powers.reset();
      this.combat.ult = 0; this.player.speedMul = 1;
      if (this.ownsSave) { profile.clearRun(); this.ownsSave = false; }
      this.freshRun();
      this.drops.clear(); this.refreshPerks(); resetWallState();
      this.startTime = performance.now();
    }
    if (rs.respawn !== this.seenRespawn) {
      this.seenRespawn = rs.respawn;
      const sp = spawnPoint(rs.checkpoint);
      this.player.teleport(sp.x + (Math.random() - 0.5) * 3, sp.y, sp.z + (Math.random() - 0.5) * 3);
      this.player.down = false; this.player.hp = this.combat.stats.maxHp;
    }
    // If a fight starts far from me (a friend ran ahead), bring me in so nobody is locked out.
    // Players at the edge or on the path walk in themselves: no snapping when you step into an area.
    const fightIsl = rs.phase === 'fight' ? ISLANDS[rs.active] : null;
    if (fightIsl && !this.player.down && !this.inSide(this.player.pos.x, this.player.pos.y, this.player.pos.z) && Math.hypot(this.player.pos.x - fightIsl.x, this.player.pos.z - fightIsl.z) > fightIsl.r + 30) {
      const isl = fightIsl;
      const a = Math.atan2(this.player.pos.x - isl.x, this.player.pos.z - isl.z);
      this.player.teleport(isl.x + Math.sin(a) * (isl.r - 3), isl.y + 0.2, isl.z + Math.cos(a) * (isl.r - 3));
    }
    // Upgrade picks for every island won (the boss gives no pick: the level is over).
    const earned = (rs.level ?? 0) * LAST + Math.min(rs.checkpoint, LAST - 1); // a level's boss counts as a win too
    if (earned > this.picksGiven && !this.hud.picking) {
      this.picksGiven++;
      this.dropChest(earned);
    }
    // Compared with the last state SEEN, not `prev`: the host mutates this.run in place, so prev === rs there
    // (before this fix the host, i.e. every solo player, never got phase events: no AREA CLEARED, no island heal).
    this.sideEvents(rs);
    const seen = this.seenPhase;
    if (seen.phase !== rs.phase || seen.wave !== rs.wave || seen.active !== rs.active) {
      const was = { ...seen };
      seen.phase = rs.phase; seen.wave = rs.wave; seen.active = rs.active; seen.checkpoint = rs.checkpoint;
      this.onPhase(was, rs);
    }
  }

  /** The side map's fight as I see it: only the players inside get its banners; losing it sends them to the door. */
  private sideEvents(rs: RunState): void {
    const sw = rs.sw ?? -1, ss = this.seenSide, p = this.player.pos;
    const mine = this.inSide(p.x, p.y, p.z);
    if (ss.fail < 0) ss.fail = rs.sideFail ?? 0;
    if (sw !== ss.sw) {
      const was = ss.sw; ss.sw = sw;
      if (mine && sw === 0 && was < 0) {
        this.hud.flash(ISLANDS[SIDE.island].name.toUpperCase(), '#ffffff', SIDE.kind === 'tide' ? 'The water is rising: climb!' : 'It learns the move you lean on');
        const bn = document.querySelector('.boss-name'); if (bn && SIDE.kind === 'duel') bn.textContent = 'MIRROR CHAMPION';
      } else if (mine && sw > was && was >= 0) this.hud.flash(`WAVE ${sw + 1}`, '#ffd27a');
      else if (mine && sw < 0 && ((rs.side ?? 0) & (1 << (rs.level ?? 0)))) this.hud.flash('CHALLENGE BEATEN', '#ffd86a', 'Two Shardstones wait by the way out');
    }
    if ((rs.sideFail ?? 0) !== ss.fail) {
      ss.fail = rs.sideFail ?? 0;
      if (mine) {
        const di = ISLANDS[SIDE.door.island], s = ISLANDS[SIDE.island];
        const a = Math.atan2(di.x - SIDE.door.x, di.z - SIDE.door.z);
        this.player.teleport(SIDE.door.x + Math.sin(a) * 3, di.y + 0.2, SIDE.door.z + Math.cos(a) * 3);
        if (this.player.down) this.reviveMe();
        this.hud.flash('CHALLENGE LOST', '#ff8a6a', `${s.name}: try again when you are ready`);
      }
    }
  }

  private onPhase(prev: Pick<RunState, 'phase' | 'wave' | 'active' | 'checkpoint'>, rs: RunState): void {
    const el = this.combat.el;
    if (rs.phase === 'fight' && prev.phase !== 'fight' && rs.active === 1 && rs.checkpoint === 0) profile.runStarted(el);
    if (rs.phase === 'explore' && prev.phase === 'fight' && rs.checkpoint > prev.checkpoint) {
      // island won: +5 Shards and the kill Shards so far, banked now; then the checkpoint save (solo)
      this.earn(ISLAND_SHARDS + this.killShards());
      profile.reachedIsland(el, rs.checkpoint);
      this.saveRun();
    } else if (rs.phase === 'victory' && prev.phase !== 'victory') {
      const kills = this.killShards();
      this.earn(BOSS_SHARDS + WIN_SHARDS + kills);
      this.shardNote = `${LEVEL.boss} +${BOSS_SHARDS} &middot; victory +${WIN_SHARDS}${kills ? ` &middot; kills +${kills}` : ''}`;
      profile.reachedIsland(el, LAST);
      profile.won(el, rs.time ?? Math.round((performance.now() - this.startTime) / 1000));
      if (this.ownsSave) { profile.clearRun(); this.ownsSave = false; }
    }
    if (rs.phase === 'fight' && prev.phase !== 'fight') {
      const sideSub = SIDE.kind === 'tide' ? 'The water is rising: climb!' : 'It learns the move you lean on';
      this.hud.flash(ISLANDS[rs.active].name.toUpperCase(), '#ffffff', rs.active === LAST ? `The ${LEVEL.boss} awakens` : ISLANDS[rs.active].side ? sideSub : 'Defeat every enemy');
      const bn = document.querySelector('.boss-name'); if (bn) bn.textContent = (ISLANDS[rs.active].side ? 'Mirror Champion' : LEVEL.boss).toUpperCase();
      if (LEVEL.index === 0 && rs.active === 1) this.tip('pools', 'Enemies in water get <b>Soaked</b>. Hit them with <b>Lightning</b> or <b>Fire</b> for a combo!');
      if (LEVEL.index === 0 && rs.active === 2) this.tip('cover', 'Spitters shoot from range. Use the columns for cover and your Shift move to close the gap.');
      if (LEVEL.index === 0 && rs.active === 3) this.tip('brute', 'Brutes slam the ground: get out of the red ring! <b>Earth</b> staggers them.');
      if (LEVEL.index === 1 && rs.active === 1) this.tip('ice', 'The pools are frozen. <b>Fire</b> melts them into water that soaks enemies. Soaked fliers fall out of the sky!');
      if (LEVEL.index === 0 && rs.active === LAST) this.tip('boss', 'Jump or dash over the shockwaves. Combos hit its crystal heart for double damage.');
    } else if (rs.phase === 'fight' && rs.wave > prev.wave) this.hud.flash(`WAVE ${rs.wave + 1}`, '#ffd27a');
    else if (rs.phase === 'explore' && prev.phase === 'fight') {
      if (ISLANDS[prev.active]?.side) this.hud.flash('CHALLENGE BEATEN', '#ffd86a', 'Two Shardstones wait by the way out');
      else this.hud.flash('AREA CLEARED', '#9dff6a', `Next: ${ISLANDS[rs.checkpoint + 1]?.name ?? ''}`);
      // a breather between islands, not a full heal
      this.player.hp = Math.min(this.combat.stats.maxHp, this.player.hp + this.combat.stats.maxHp * ISLAND_HEAL);
      if (this.player.down) this.reviveMe();
    } else if (rs.phase === 'wipe') this.hud.flash('EVERYONE IS DOWN', '#ff6a6a', 'Back to the last checkpoint...');
    else if (rs.phase === 'victory') {
      this.hud.flash(`${LEVEL.boss.toUpperCase()} SHATTERED`, '#ffdf9e', 'Run complete!');
      // unlock the next difficulty: highest tier cleared (the lobby reads it)
      const cleared = Number(localStorage.getItem('diff-cleared') ?? -1);
      if ((rs.diff ?? 0) > cleared) {
        localStorage.setItem('diff-cleared', String(rs.diff ?? 0));
        this.unlockedTier = DIFFICULTIES.findIndex((d) => d.unlock === (rs.diff ?? 0));
      }
    }
  }

  private tip(id: string, html: string): void {
    if (this.tips.has(id)) return;
    this.tips.add(id);
    const t = document.createElement('div');
    t.className = 'tip panel';
    t.innerHTML = html;
    document.getElementById('ui')!.append(t);
    setTimeout(() => t.remove(), 7000);
  }

  private showReaction(e: ReactionEvent): void {
    const col = REACTION_COLOR[e.rx];
    audio.reaction(e.rx, e.x, e.y, e.z);
    this.vfx.number(e.x, e.y + 0.8, e.z, REACTION_NAME[e.rx], col, true);
    const rgb: Record<number, [number, number, number]> = {
      [Rx.Conduct]: [2.5, 2, 5], [Rx.Steam]: [3, 3, 3.2], [Rx.Magma]: [4, 1.2, 0.2], [Rx.Overload]: [4, 0.6, 3.5], [Rx.Mud]: [1.2, 0.8, 0.4], [Rx.Swirl]: [1.6, 3.6, 3.0],
    };
    const r = e.rx === Rx.Overload ? 5.5 : e.rx === Rx.Steam ? 4.5 : e.rx === Rx.Magma ? 4 : e.rx === Rx.Mud ? 5.5 : 2;
    // Each reaction looks like what it is (steam, molten rock, lightning, mud), not a glowing ball.
    // Only a thin shockwave ring shows its reach.
    this.vfx.burst(e.x, e.y - 0.9, e.z, r, (rgb[e.rx] ?? [2, 2, 2]).map((v) => v * 0.6) as [number, number, number], 0.45, true);
    const P = this.vfx, rnd = Math.random;
    if (e.rx === Rx.Steam) {
      for (let i = 0; i < 14; i++) { const a = rnd() * 6.28, d = rnd() * r * 0.6; P.smoke.add(e.x + Math.cos(a) * d, e.y - 0.6, e.z + Math.sin(a) * d, Math.cos(a) * 1.5, 2.5 + rnd() * 3, Math.sin(a) * 1.5, 1.4 + rnd() * 0.8, 0.5 + rnd() * 0.4, -1.5, 1.5, 2.2); }
      for (let i = 0; i < 16; i++) P.drops.add(e.x, e.y - 0.4, e.z, (rnd() - 0.5) * 8, 3 + rnd() * 5, (rnd() - 0.5) * 8, 0.6, 0.08, 12);
    } else if (e.rx === Rx.Magma) {
      for (let i = 0; i < 12; i++) P.flames.add(e.x + (rnd() - 0.5) * r * 0.5, e.y - 0.6, e.z + (rnd() - 0.5) * r * 0.5, (rnd() - 0.5) * 4, 3 + rnd() * 4, (rnd() - 0.5) * 4, 0.5 + rnd() * 0.4, 0.3 + rnd() * 0.25, -2, 2, 2);
      for (let i = 0; i < 10; i++) P.rocks.add(e.x, e.y - 0.4, e.z, (rnd() - 0.5) * 9, 5 + rnd() * 5, (rnd() - 0.5) * 9, 1.2, 0.12 + rnd() * 0.12, 20);
    } else if (e.rx === Rx.Mud) {
      for (let i = 0; i < 12; i++) P.dust.add(e.x + (rnd() - 0.5) * r * 0.6, e.y - 0.8, e.z + (rnd() - 0.5) * r * 0.6, (rnd() - 0.5) * 3, 1 + rnd() * 2, (rnd() - 0.5) * 3, 1.2, 0.5 + rnd() * 0.4, -0.5, 1.5, 1.5);
      for (let i = 0; i < 10; i++) P.rocks.add(e.x, e.y - 0.5, e.z, (rnd() - 0.5) * 6, 3 + rnd() * 4, (rnd() - 0.5) * 6, 1, 0.08 + rnd() * 0.08, 20);
    } else if (e.rx === Rx.Swirl) {
      for (let i = 0; i < 10; i++) { const a = (i / 10) * 6.28; P.gusts.add(e.x, e.y - 0.4 + rnd(), e.z, Math.cos(a) * 6, 1 + rnd() * 2, Math.sin(a) * 6, 0.5, 0.5 + rnd() * 0.3, 0, 2, 2); }
    } else {
      for (let i = 0; i < 4; i++) { const a = rnd() * 6.28, d = r * (0.5 + rnd() * 0.5); P.bolt(e.x, e.y, e.z, e.x + Math.cos(a) * d, e.y - 0.9, e.z + Math.sin(a) * d, 0.08); }
    }
    const el = e.rx === Rx.Conduct || e.rx === Rx.Overload ? El.Lightning : e.rx === Rx.Mud ? El.Earth : e.rx === Rx.Steam ? El.Water : e.rx === Rx.Swirl ? El.Air : El.Fire;
    this.vfx.sparksAt(e.x, e.y, e.z, el, 26, 9, 0.12);
    if (e.chain) for (let i = 0; i + 2 < e.chain.length; i += 3) this.vfx.bolt(e.x, e.y, e.z, e.chain[i], e.chain[i + 1], e.chain[i + 2], 0.09);
    if (e.by === SELF ? this.net.isHost() : e.by === this.myId) this.combat.onMyReaction();
    if (this.player.pos.distanceTo(this.v.set(e.x, e.y, e.z)) < 20) this.vfx.shake = Math.max(this.vfx.shake, 0.2);
  }

  private hurtMe(dmg: number, x: number, z: number, knock: number): void {
    if (this.player.down || this.run.phase === 'victory') return;
    dmg = this.combat.powers.absorb(dmg);
    if (dmg <= 0) { this.vfx.shake = Math.max(this.vfx.shake, 0.12); return; }
    this.player.hp -= dmg;
    audio.hurt(dmg);
    this.combat.flow.hurt();
    this.hud.hit();
    heroOf(this.player.avatar)?.anim.hit();
    this.vfx.shake = Math.max(this.vfx.shake, 0.25);
    if (knock) {
      const dx = this.player.pos.x - x, dz = this.player.pos.z - z, d = Math.hypot(dx, dz) || 1;
      this.player.vel.x += (dx / d) * knock; this.player.vel.z += (dz / d) * knock; this.player.vel.y = Math.max(this.player.vel.y, knock * 0.35);
    }
    if (this.player.hp <= 0 && this.tal.second && !this.secondUsed && !this.net.peers.size) {
      // Second Chance (talent, solo): back up once per run
      this.secondUsed = true;
      this.player.hp = Math.round(this.combat.stats.maxHp * 0.35);
      this.vfx.burst(this.player.pos.x, this.player.pos.y + 1, this.player.pos.z, 3.5, [3, 2.4, 1], 0.6, true);
      this.hud.flash('SECOND CHANCE', '#ffd27a', 'Once per run');
      return;
    }
    if (this.player.hp <= 0) {
      this.player.hp = 0; this.player.down = true;
    }
  }

  private healAt(x: number, z: number, r: number, a: number): void {
    if (this.player.down) return;
    if ((this.player.pos.x - x) ** 2 + (this.player.pos.z - z) ** 2 < r * r) {
      this.player.hp = Math.min(this.combat.stats.maxHp, this.player.hp + a);
      this.vfx.sparksAt(this.player.pos.x, this.player.pos.y + 1, this.player.pos.z, El.Water, 8, 3);
    }
  }

  private reviveMe(): void {
    if (!this.player.down) return;
    this.player.down = false;
    this.player.hp = this.combat.stats.maxHp * REVIVE_HP;
    this.vfx.burst(this.player.pos.x, this.player.pos.y + 1, this.player.pos.z, 3, [2, 3, 1.5], 0.6, true);
    this.hud.flash('REVIVED', '#9dff6a');
  }

  private blink(dx: number, dz: number): { x: number; y: number; z: number } {
    const p = this.player.pos;
    const open = (g: number) => this.run.checkpoint >= g;
    let bx = p.x, bz = p.z;
    for (let i = 1; i <= 10; i++) {
      const x = p.x + (dx * i) / 10, z = p.z + (dz * i) / 10;
      const g = groundAt(x, z, open);
      if (g === null || Math.abs(g - p.y) > 1.5) break;
      if (solidAt(x, z, 0.4, p.y)) break; // no blinking through rocks, columns, walls or the sides of raised ground
      if (this.run.phase === 'fight') {
        const isl = ISLANDS[this.run.active];
        if ((x - isl.x) ** 2 + (z - isl.z) ** 2 > (isl.r - 0.8) ** 2) break;
      }
      bx = x; bz = z;
    }
    p.x = bx; p.z = bz;
    return { x: bx, y: p.y, z: bz };
  }

  // ---------------------------------------------------------------- frame

  update(dt: number, locked: boolean): void {
    if (this.net.isHost()) this.hostUpdate(dt);
    else this.wasHost = false;

    // Stay inside the arena wall while fighting.
    this.vfx.juice.cameraOffset(this.player.shakeOff, Math.max(this.vfx.shake, this.player.shake), this.player.third);
    this.player.shake = 0;
    this.player.update(dt, locked);
    if (this.run.phase === 'fight' && this.run.active >= 0) {
      const isl = ISLANDS[this.run.active];
      const dx = this.player.pos.x - isl.x, dz = this.player.pos.z - isl.z, d = Math.hypot(dx, dz), lim = isl.r - 0.6;
      if (d > lim && islandAt(this.player.pos.x, this.player.pos.z) === this.run.active) { this.player.pos.x = isl.x + (dx / d) * lim; this.player.pos.z = isl.z + (dz / d) * lim; }
    }

    // Aim: ray from the screen centre. First person: shots leave the hand of the viewmodel. Third person: the
    // camera is behind the shoulder, so targets between the camera and the hero are ignored and shots leave
    // the hero's casting hand toward the point under the crosshair.
    const third = this.player.third;
    nearScale.value = third ? 0.5 : 1;
    // see-through scenery near the camera and in front of my hero (third person only)
    occluder.on.value = third ? 1 : 0;
    this.camera.updateMatrixWorld();
    if (third) {
      this.v.set(this.player.pos.x, this.player.pos.y + 1.1, this.player.pos.z).project(this.camera);
      (occluder.center.value as THREE.Vector2).set(this.v.x * 0.5 + 0.5, 0.5 - this.v.y * 0.5);
      occluder.depth.value = this.player.camDist + 0.2;
      occluder.aspect.value = innerWidth / Math.max(1, innerHeight);
      occluder.radius.value = Math.min(0.3, 0.55 / Math.max(1, this.player.camDist));
    }
    const hero = heroOf(this.player.avatar);
    // aim from where the camera would be without shake, so shake never moves the crosshair's target
    this.camera.position.sub(this.player.shakeOff); this.camera.updateMatrixWorld();
    this.aimRay.setFromCamera(new THREE.Vector2(0, 0), this.camera);
    this.camera.position.add(this.player.shakeOff); this.camera.updateMatrixWorld();
    const o = this.aimRay.ray.origin, d = this.aimRay.ray.direction;
    const minK = third ? this.player.camDist + 0.6 : 2;
    let t = 70;
    for (const f of this.view.targets()) {
      const cx = f.x - o.x, cy = f.y + f.h * 0.5 - o.y, cz = f.z - o.z;
      const k = cx * d.x + cy * d.y + cz * d.z;
      if (k < minK || k > t) continue;
      const px = cx - d.x * k, py = cy - d.y * k, pz = cz - d.z * k;
      if (px * px + pz * pz < (f.r + 0.2) ** 2 && Math.abs(py) < f.h * 0.6) t = k;
    }
    if (d.y < -0.01) { const g = (this.player.pos.y - o.y) / d.y; if (g > minK && g < t) t = g; }
    const p = this.player.pos;
    this.camera.updateMatrixWorld();
    const m = third && hero ? hero.anim.muzzle(this.v, d) : this.vm.muzzle();
    const aim = { hx: m.x, hy: m.y, hz: m.z, ax: o.x + d.x * t, ay: o.y + d.y * t, az: o.z + d.z * t, px: p.x, py: p.y, pz: p.z };
    const canAct = locked && !this.player.down && this.run.phase !== 'victory';
    this.combat.powers.firstPerson = !third;
    this.syncMouse();
    // heroes you switched away from wind down first (no input), so the live hero's body settings win
    for (let i = this.retired.length - 1; i >= 0; i--) {
      const r = this.retired[i];
      r.t -= dt;
      try { r.c.update(dt, false, false, false, false, false, aim, false); } catch { r.t = 0; }
      if (r.t <= 0) this.retired.splice(i, 1);
    }
    this.combat.update(dt, canAct && this.mouse.left, canAct && this.mouse.right, canAct && held('ult'), canAct && held('move'), canAct && held('jump'), aim, canAct && held('power'));
    this.player.aura = this.combat.powers.auraBits();
    this.combat.powers.beginAuras();
    this.lastCharge = this.combat.charge;
    this.zones.update(dt);
    this.vm.setCharge(this.combat.el === El.Earth || this.combat.el === El.Water ? this.combat.charge : 0);
    this.vm.setSurf(this.player.riding, this.player.carve);
    this.vm.setVisible(!this.player.down && !third);
    this.vm.update(dt, Math.hypot(this.player.vel.x, this.player.vel.z), this.player.grounded);
    if (this.pendingHits.length) { this.send.hits(this.pendingHits); this.pendingHits = []; }

    // My hero's body (seen in third person, and by friends through the network state).
    this.holdL = canAct && this.mouse.left ? this.holdL + dt : 0;
    this.holdR = canAct && this.mouse.right ? this.holdR + dt : 0;
    const el = this.combat.el;
    const holding = (this.holdL > 0.22 && el !== El.Water) || (this.holdR > 0.12 && (el === El.Water || el === El.Fire));
    this.player.holding = holding;
    if (hero && third) {
      const pl = this.player, dv = this.drive;
      dv.vx = pl.vel.x; dv.vy = pl.vel.y; dv.vz = pl.vel.z; dv.grounded = pl.grounded; dv.down = pl.down; dv.riding = pl.riding; dv.carve = pl.carve;
      dv.sliding = pl.sliding > 0; dv.gliding = pl.gliding; dv.aimYaw = pl.camYaw; dv.aimPitch = pl.camPitch; dv.holding = holding; dv.hand = this.combat.kit.resource?.()?.hand ?? 0;
      hero.update(dt, dv);
    }

    // Remote heroes, revive by holding E.
    let reviving: string | null = null;
    let nAlly = 0;
    for (const [id, peer] of this.net.peers) {
      let r = this.remotes.get(id);
      const el = peer.hello?.el ?? 0;
      if (!r || r.el !== el) {
        if (r) { this.scene.remove(r.obj); r.label.remove(); }
        const label = document.createElement('div');
        label.className = 'label';
        document.getElementById('ui')!.append(label);
        r = { obj: makeAvatar(el as El), label, el, last: new THREE.Vector3(), vel: new THREE.Vector3(), cast: -1, hp: 100, air: false, slam: false, combo: '', comboT: 0, html: '' };
        if (peer.state) { r.obj.position.set(...peer.state.p); r.last.copy(r.obj.position); }
        this.scene.add(r.obj);
        this.remotes.set(id, r);
      }
      if (peer.state) {
        const st = peer.state;
        smoothRemote(r.obj, st, dt);
        // velocity from smoothed positions (feeds stride-matched locomotion)
        if (dt > 0) {
          const k = Math.min(1, dt * 10);
          r.vel.x += ((r.obj.position.x - r.last.x) / dt - r.vel.x) * k;
          r.vel.y += ((r.obj.position.y - r.last.y) / dt - r.vel.y) * k;
          r.vel.z += ((r.obj.position.z - r.last.z) / dt - r.vel.z) * k;
        }
        r.last.copy(r.obj.position);
        const h = heroOf(r.obj);
        if (h) {
          const mb = st.m ?? 0, air = st.anim === 1;
          if (st.c && st.c[0] !== r.cast) {
            if (r.cast >= 0) { const ck = (['basic', 'tech', 'move', 'ult'] as CastKind[])[st.c[1]] ?? 'basic'; h.cast(ck, st.c[2] === 1); audio.cast(r.el as El, ck, r.obj.position); }
            r.cast = st.c[0];
          }
          if (st.hp < r.hp - 0.5 && st.anim !== 2) h.anim.hit();
          r.hp = st.hp;
          if (r.air && !air && r.slam) h.anim.slam(20);
          r.slam = air ? (mb & 4) !== 0 : false;
          r.air = air;
          h.update(dt, { vx: r.vel.x, vy: r.vel.y, vz: r.vel.z, grounded: st.anim === 0, down: st.anim === 2, riding: st.anim === 3, carve: 0,
            sliding: (mb & 1) !== 0, gliding: (mb & 2) !== 0, aimYaw: st.yaw, aimPitch: st.pi ?? 0, holding: (mb & 8) !== 0, mantle: st.anim === 4 });
        }
        if (st.anim === 3) this.vfx.column(id, r.obj.position.x, r.obj.position.y, r.obj.position.z);
        // a teammate's power on their hero (Bubble Shell, Stone Armor, Slipstream)
        const aura = (st.m ?? 0) >> 4;
        if (aura) this.combat.powers.remoteAura(r.obj.position.x, r.obj.position.y, r.obj.position.z, aura);
        if (st.anim !== 2) { const ap = this.allyPos[nAlly] ?? (this.allyPos[nAlly] = { x: 0, y: 0, z: 0 }); ap.x = r.obj.position.x; ap.y = r.obj.position.y; ap.z = r.obj.position.z; nAlly++; }
        if (st.anim === 2 && !this.player.down && r.obj.position.distanceTo(p) < 2.6) reviving = id;
      }
      const down = peer.state?.anim === 2;
      if (r.comboT > 0 && (r.comboT -= dt) <= 0) r.combo = '';
      const html = `${r.combo ? `<div class="tm-combo" style="color:#${INFO[r.el as El].color.toString(16).padStart(6, '0')}">${escapeHtml(r.combo)}</div>` : ''}${escapeHtml(peer.hello?.name ?? '')}${down ? ' <span class="down">DOWN</span>' : ''}<div class="mini"><i style="width:${Math.max(0, Math.min(100, Math.round(peer.state?.hp ?? 100)))}%"></i></div>`;
      if (html !== r.html) { r.html = html; r.label.innerHTML = html; }
      this.v.copy(r.obj.position).setY(r.obj.position.y + 2.2).project(this.camera);
      const vis = this.v.z < 1;
      r.label.style.display = vis ? 'block' : 'none';
      if (vis) { r.label.style.left = `${(this.v.x * 0.5 + 0.5) * innerWidth}px`; r.label.style.top = `${(-this.v.y * 0.5 + 0.5) * innerHeight}px`; }
    }
    for (const [id, r] of this.remotes) if (!this.net.peers.has(id)) { this.scene.remove(r.obj); r.label.remove(); this.remotes.delete(id); }
    this.combat.powers.endAuras();
    // the list of teammates the powers see (same objects every frame; only the length changes)
    this.allyView.length = 0;
    for (let i = 0; i < nAlly; i++) this.allyView.push(this.allyPos[i]);
    // my chest: E opens it (when nobody needs reviving); walking on or the next fight leaves it behind
    const eNow = held('revive'), ePress = eNow && !this.eWas; this.eWas = eNow;
    let chestPrompt = '';
    if (this.chest.active) {
      if (this.run.phase !== 'explore' || this.player.down) this.leaveChest();
      else {
        let foeD = Infinity;
        if (this.chest.dist(p.x, p.z) < CHEST_REACH + 1) { const cx = this.chest.x, cz = this.chest.z; for (const o of this.combat.foes.targets()) if (!DUMMIES.some((d) => Math.hypot(d.x - o.x, d.z - o.z) < 3)) foeD = Math.min(foeD, Math.hypot(o.x - cx, o.z - cz) - o.r); } // practice dummies don't count
        const r = this.chest.update(dt, p.x, p.y, p.z, foeD, ePress && !reviving && !this.hud.picking && locked);
        if (r === 'leave') this.leaveChest(); else if (r === 'open') this.openChest();
        chestPrompt = this.hud.picking ? '' : this.chest.prompt;
      }
    }
    if (reviving && held('revive')) {
      this.reviveT += dt;
      if (this.reviveT >= 2) { this.reviveT = 0; this.send.revive(reviving); }
    } else this.reviveT = 0;

    this.vfx.update(dt);
    this.view.update(dt * this.vfx.juice.timeScale);
    this.sidePortals();
    for (const ev of tickWalls(dt, this.zones.list)) this.coverEvent(ev);
    this.coverFx(dt);
    for (const p of tickPools(dt, this.zones.list)) { // fire melted an ice pool
      const y = ISLANDS[p.island].y;
      this.vfx.burst(p.x, y + 0.4, p.z, p.r * 1.3, [1.2, 1.25, 1.35], 0.8);
      this.vfx.number(p.x, y + 1.4, p.z, 'MELTED', '#bfe8ff', true);
    }
    this.drops.update(dt, p.x, p.y, p.z, !this.player.down);
    // Shardstone picks wait until the fight is over (the pick screen never covers a fight)
    if (this.shards > 0 && !this.hud.picking && this.run.phase === 'explore') { this.shards--; this.refreshPerks(); this.showPick('Shardstone: change how you fight', undefined, 'stone'); }
    if (this.resumeFlash > 0 && (this.resumeFlash -= dt) <= 0) this.hud.flash('RUN CONTINUED', '#9dff6a', `${ISLANDS[this.run.checkpoint]?.name ?? ''} checkpoint`);
    // talent picks at the start of a run (Chosen Power, Prepared), once the game is on screen
    if (this.pendingStart && locked && !this.hud.picking && this.run.phase === 'explore') { this.pendingStart = false; this.startPicks(); }

    // HUD
    const st = this.combat.stats;
    this.hud.setHp(this.player.hp, st.maxHp);
    this.hud.setTech(this.combat.techCd, this.combat.techCooldown());
    this.hud.setTechPips(this.combat.pips, this.combat.pipsMax);
    const pw = st.power ? powerDef(st.power) : null;
    this.hud.setPower(pw?.glyph ?? '', pw?.name ?? '', this.combat.powers.cd, this.combat.powers.total);
    this.hud.setUlt(this.combat.ult);
    this.hud.setMove(this.combat.charges, this.combat.maxCharges);
    // the hero's own resource (kits/kit.ts KitRes) and the slam cooldown
    const res = this.combat.kit.resource?.() ?? null;
    this.hud.setResource(res ? res.v : -1, res?.label ?? '', res?.state ?? 0);
    this.hud.setSlam(this.player.slamCd, SLAM_CD);
    const flow = this.combat.flow;
    this.hud.setFlow(flow.v, flow.tier);
    this.player.flowSpeed = flow.speedMul() * this.combat.powers.speedMul();
    if (st.mods.has(KS.restless)) this.hud.perkState(KS.restless, flow.tier >= 1 && !this.combat.restlessDrain);
    if (st.mods.has(KS.daredevil)) this.hud.perkState(KS.daredevil, flow.tier >= 2);
    // conditional perks light up while they apply
    if (st.momentum > 0) { const f = this.combat.momentumFrac(); this.hud.perkState('momentum', f > 0.05, f); }
    if (st.leech > 0) {
      if (this.combat.leechPulses !== this.seenLeech) { this.seenLeech = this.combat.leechPulses; this.leechGlow = 0.8; }
      this.leechGlow -= dt;
      this.hud.perkState('vigor', this.leechGlow > 0);
    }
    const mp = this.player.pos, inSideFight = (this.run.sw ?? -1) >= 0 && this.inSide(mp.x, mp.y, mp.z);
    const boss = this.view.bossFoe(inSideFight);
    this.hud.setBoss(boss && (inSideFight || (this.run.active === LAST && this.run.phase === 'fight')) ? boss.hp : null);
    if (!inSideFight && this.run.active === LAST) { const bn = document.querySelector('.boss-name'); if (bn && bn.textContent !== LEVEL.boss.toUpperCase()) bn.textContent = LEVEL.boss.toUpperCase(); }
    this.hud.setObjective(this.objective());
    this.hud.setCenter(this.centerText(reviving) || chestPrompt);
    this.hud.update(dt);
  }

  private objective(): string {
    const rs = this.run;
    if (rs.phase === 'victory') return 'Level complete!';
    const me = this.player.pos;
    if ((rs.sw ?? -1) >= 0 && this.inSide(me.x, me.y, me.z)) return `<b>${ISLANDS[SIDE.island].name}</b> &middot; Wave ${rs.sw! + 1}/${rs.sws ?? 1} &middot; ${rs.sl ?? 0} left`;
    if (rs.phase === 'wipe') return 'Everyone is down...';
    if (rs.phase === 'fight') {
      if (rs.active === LAST) return `Defeat the <b>${LEVEL.boss}</b>`;
      return `<b>${ISLANDS[rs.active].name}</b> &middot; Wave ${rs.wave + 1}/${rs.waves} &middot; ${rs.left} left`;
    }
    if (rs.checkpoint === 0) return LEVEL.index === 0 ? `Practice on the crystals, then follow the path to <b>${ISLANDS[1].name}</b>` : `Follow the path to <b>${ISLANDS[1].name}</b>`;
    const next = ISLANDS[rs.checkpoint + 1];
    if (rs.checkpoint === 2 && LEVEL.index === 0) return `Step on the glowing pad to reach <b>${next.name}</b>`;
    return `Follow the path to <b>${next.name}</b>`;
  }

  /** For the victory screen (src/ui/victory.ts): null while the run is not won. */
  victoryView(): VictoryView | null {
    if (this.run.phase !== 'victory') return null;
    return { boss: LEVEL.boss, time: this.run.time ?? 0, stats: this.run.stats ?? [], shards: this.runShards, note: this.shardNote, host: this.net.isHost(), diff: this.run.diff ?? 0, unlocked: this.unlockedTier };
  }

  private centerText(reviving: string | null): string {
    if (this.run.phase === 'victory') return ''; // the victory screen shows it
    if (this.player.down) return this.net.peers.size ? '<h2>YOU\'RE DOWN</h2><p>A friend can revive you: they hold E next to you.</p>' : '<h2>YOU\'RE DOWN</h2>';
    if (reviving) return `<p>Hold <b>E</b> to revive &middot; ${Math.round((this.reviveT / 2) * 100)}%</p>`;
    return '';
  }
}

function escapeHtml(s: string): string {
  return s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}
