import * as THREE from 'three/webgpu';
import type { Net, RemotePeer } from '../net';
import { LocalPlayer, heroOf, isDown, makeAvatar, smoothRemote } from '../player';
import { changed, settings } from '../settings';
import type { CastKind, Drive } from './animator';
import { nearScale, occluder } from './materials';
import type { World } from '../world';
import { Combat, baseStats, type Fx } from './combat';
import { El, INFO, REACTION_COLOR, REACTION_NAME, Rx } from './elements';
import { EnemySim, type ReactionEvent, type TargetPlayer } from './enemies';
import { EnemyView } from './enemyView';
import { Hud } from './hud';
import { BRIDGES, DUMMIES, ENCOUNTERS, Foe, ISLANDS, groundAt, inPool, islandAt, partyScale, spawnPoint } from './level';
import { classOf, offers, type Upgrade } from './upgrades';
import { KS } from './flow';
import { anyCombo, comboName, learn } from './movebook';
import { Drop, DROP_CSS, DROP_NAME, Drops, rollDrops } from './drops';
import { perkList, type PerkView } from './perks';
import { powerDef } from './kits/powerdefs';
import { Vfx } from './vfx';
import { ViewModel } from './viewmodel';
import { Zones, type ZoneMsg } from './zones';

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
  stats?: { name: string; el: number; dmg: number; rx: number; downs: number }[];
  time?: number;
}

const LAST = ISLANDS.length - 1;
/** Healing (tuned so a good player still loses health in fights): share of max health back after an island,
 *  health on revive, and what a health crystal gives. */
const ISLAND_HEAL = 0.3, REVIVE_HP = 0.35, HEALTH_DROP = 18;
const SELF = 'self';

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
  run: RunState = { id: 1, checkpoint: 0, active: -1, wave: 0, waves: 0, left: 0, phase: 'explore', respawn: 0 };
  private wasHost = false;
  private myId = '';
  private remotes = new Map<string, { obj: THREE.Group; label: HTMLDivElement; el: number; last: THREE.Vector3; vel: THREE.Vector3; cast: number; hp: number; air: boolean; slam: boolean; combo: string; comboT: number; html: string }>();
  /** Mouse buttons held time (s), for held-ability poses. */
  private holdL = 0;
  private holdR = 0;
  private lastCharge = 0;
  private drive: Drive = { vx: 0, vy: 0, vz: 0, grounded: true, down: false, riding: false, carve: 0, sliding: false, gliding: false, aimYaw: 0, aimPitch: 0, holding: false };
  private pendingHits: number[] = [];
  private snapAcc = 0;
  private runAcc = 0;
  private waveDelay = 0;
  private picksGiven = 0;
  /** Pick screens shown this run (every third one offers a keystone). */
  private pickNo = 0;
  private freshness = (tag: string) => this.combat.flow.freshness(tag);
  private taken: string[] = [];
  private seenRespawn = 0;
  private seenRunId = 1;
  private reviveT = 0;
  private stats = new Map<string, { dmg: number; rx: number; downs: number }>();
  private startTime = performance.now();
  private tips = new Set<string>();
  private aimRay = new THREE.Raycaster();
  private v = new THREE.Vector3();
  private mouse = { left: false, right: false };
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
  };

  constructor(private scene: THREE.Scene, private camera: THREE.PerspectiveCamera, private canvas: HTMLCanvasElement, private net: Net, private world: World, ui: HTMLElement, el: El) {
    this.hud = new Hud(ui);
    this.vfx = new Vfx(scene, camera, ui);
    this.view = new EnemyView(scene);
    const open = (gate: number) => this.run.checkpoint >= gate;
    this.zones = new Zones(scene);
    this.drops = new Drops(scene);
    this.drops.ground = (x, z) => groundAt(x, z, open) ?? -100;
    this.drops.onPick = (t, x, y, z) => this.pickDrop(t, x, y, z);
    this.player = new LocalPlayer(makeAvatar(el), camera, canvas, (x, z, y) => groundAt(x, z, open, y));
    scene.add(this.player.avatar);
    this.player.onFall = () => { this.hurtMe(15, this.player.pos.x, this.player.pos.z, 0); this.hud.flash('FELL!', '#ffd27a'); };
    const sp = spawnPoint(0);
    this.player.teleport(sp.x, sp.y, sp.z);

    this.combat = new Combat(el, this.vfx, this.view, {
      hit: (h) => {
        if (this.net.isHost()) this.hostHit(h.id, h.el, h.dmg, SELF, h.sx, h.sz, h.knock);
        if (this.net.isHost()) { if (h.up) this.sim.launch(h.id, h.up); }
        else this.pendingHits.push(h.id, h.el, h.dmg, h.knock, Math.round(h.sx * 10) / 10, Math.round(h.sz * 10) / 10, h.up);
      },
      fx: (f) => this.send.fx(f),
      heal: (x, z, r, a) => { this.healAt(x, z, r, a); this.send.heal([x, z, r, a]); },
      blink: (dx, dz) => this.blink(dx, dz),
      cast: (k, alt) => this.onCast(k, alt),
      zone: (z) => { this.zones.add(z); this.send.zone(z); },
      body: this.player,
    }, scene);
    this.player.onVerb = (tag) => this.combat.flow.verb(tag);
    this.combat.powers.allies = () => this.allyView;
    this.combat.onCombo = (id) => this.onCombo(id);
    this.player.onSlam = (x, y, z, fall) => { this.combat.flow.verb('slam'); this.vm.gesture('slam'); heroOf(this.player.avatar)?.anim.slam(fall); this.combat.slam(x, y, z, fall); };
    // V switches third / first person
    addEventListener('keydown', (e) => { if (e.code === 'KeyV' && !e.repeat && !(e.target instanceof HTMLInputElement)) { settings.view = settings.view === 'first' ? 'third' : 'first'; changed(); } });
    this.zones.onSteam = (x, y, z, r) => { this.vfx.burst(x, y + 0.6, z, r * 1.2, [1.1, 1.1, 1.2], 0.7); this.vfx.number(x, y + 1.5, z, 'STEAM', '#e8f4ff', true); };
    this.zones.onCharge = (x, y, z, r) => { this.vfx.burst(x, y + 0.2, z, r * 1.2, [2.5, 2, 5], 0.5, true); this.vfx.number(x, y + 1.2, z, 'CHARGED', '#c9b6ff', true); };
    scene.add(camera);
    this.vm = new ViewModel(camera, el);
    this.combat.groundY = (x, z) => groundAt(x, z, open) ?? -100;
    this.vfx.ground = (x, z) => groundAt(x, z, open) ?? -100;
    this.combat.zoneAt = (x, z, kinds) => this.zones.at(x, z, kinds);
    this.combat.wet = (x, z) => inPool(x, z) || this.zones.list.some((q) => q.k === 'water' && (q.x - x) ** 2 + (q.z - z) ** 2 < q.r * q.r);
    this.hud.setElement(el);

    this.view.onDeath = (f) => {
      if (this.net.isHost() && this.run.phase === 'fight') this.hostDrops(f.type, f.x, f.y, f.z);
      // the crystal creature shatters into shards instead of a glowing ball
      const boss = f.type === Foe.Boss;
      this.vfx.sparksAt(f.x, f.y + 1, f.z, El.Lightning, boss ? 60 : 12, boss ? 12 : 6, 0.1);
      for (let i = 0; i < (boss ? 40 : 10); i++) this.vfx.rocks.add(f.x, f.y + 1, f.z, (Math.random() - 0.5) * 8, 2 + Math.random() * 5, (Math.random() - 0.5) * 8, 1.1, 0.07 + Math.random() * 0.09, 18);
      this.vfx.burst(f.x, f.y + 0.1, f.z, boss ? 8 : 1.6, [1.6, 0.25, 1.1], 0.35, true);
    };
    this.view.onSlam = (f) => {
      if (f.type === Foe.Brute) {
        this.vfx.burst(f.x, f.y + 0.1, f.z, 4.2, [3, 0.6, 0.5], 0.4, true);
        this.vfx.sparksAt(f.x, f.y, f.z, El.Earth, 20, 8, 0.15);
        if (this.player.pos.distanceTo(this.v.set(f.x, f.y, f.z)) < 14) this.vfx.shake = Math.max(this.vfx.shake, 0.35);
      }
    };

    canvas.addEventListener('mousedown', (e) => { if (e.button === 0) this.mouse.left = true; if (e.button === 2) this.mouse.right = true; });
    addEventListener('mouseup', (e) => { if (e.button === 0) this.mouse.left = false; if (e.button === 2) this.mouse.right = false; });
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
    };
    drop.onMessage((d) => { if (!net.isHost()) for (let i = 0; i + 3 < d.length; i += 4) this.drops.spawn(d[i] as Drop, d[i + 1], d[i + 2], d[i + 3]); });
    zone.onMessage((d) => this.zones.add(d));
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
      for (let i = 0; i + 6 < d.length; i += 7) { this.hostHit(d[i], d[i + 1] as El, d[i + 2], peerId, d[i + 4], d[i + 5], d[i + 3]); if (d[i + 6]) this.sim.launch(d[i], d[i + 6]); }
    });
    rx.onMessage((d) => { if (!net.isHost()) d.forEach((e) => { try { this.showReaction(e); } catch (err) { console.error(err); } }); });
    waves.onMessage((d) => { for (let i = 0; i + 4 < d.length; i += 5) this.view.addWave(d[i], d[i + 1], d[i + 2], d[i + 3], d[i + 4]); });
    hurt.onMessage((d) => this.hurtMe(d[0], d[1], d[2], d[3]));
    fx.onMessage((d, { peerId }) => {
      if (d.k === 'c') { this.remoteCombo(peerId, d.id); return; }
      this.combat.showRemote(d);
    });
    heal.onMessage((d) => this.healAt(d[0], d[1], d[2], d[3]));
    revive.onMessage(() => this.reviveMe());
    void r.getSelf().then((s) => { this.myId = s.peerId; });
  }

  /** A kit used an ability: hands in first person, the body in third person, and friends see it too. */
  private onCast(k: CastKind, alt = false): void {
    this.vm.cast(k);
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

  private hostHit(id: number, el: El, dmg: number, by: string, sx: number, sz: number, knock: number): void {
    const dealt = this.sim.hit(id, el, dmg, by, sx, sz, knock);
    const s = this.statFor(by);
    s.dmg += dealt;
  }

  private statFor(id: string) {
    let s = this.stats.get(id);
    if (!s) { s = { dmg: 0, rx: 0, downs: 0 }; this.stats.set(id, s); }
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

  private startWave(): void {
    const list = ENCOUNTERS[this.run.active][this.run.wave];
    const ps = partyScale(this.party());
    const foes = list.filter((f) => f !== Foe.Boss);
    // more players: more foes (count x ps.count, rounded) and tougher ones (hp x ps.hp)
    const extra = Math.round(foes.length * ps.count) - foes.length;
    const all = [...list];
    for (let i = 0; i < extra; i++) all.push(foes[i % foes.length]);
    for (const f of all) {
      const e = this.sim.spawn(f, this.run.active, f === Foe.Boss ? ps.boss : ps.hp);
      // attack sooner after spawning (they used to idle 1-2 s)
      e.cd = 0.4 + Math.random() * 0.6;
    }
    this.waveSize = all.length;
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

  /** Show an upgrade pick (island reward or Shardstone), never two at once. */
  private showPick(title?: string, after?: (u: Upgrade) => void, shard = false): void {
    const el = this.combat.el, no = shard ? this.pickNo : this.pickNo++;
    let hand = offers(el, this.combat.stats, this.taken, no, [], shard);
    this.hud.showPicks(hand, (u) => {
      const st = this.combat.stats;
      this.taken.push(u.id);
      const hadPower = st.power;
      u.apply(st);
      if (u.kind === 'power' && hadPower !== st.power) this.combat.powers.cd = 0;
      this.player.speedMul = st.speed;
      if (u.id === 'vigor') this.player.hp += 40; // the new health only, never a full heal
      this.player.hp = Math.min(this.player.hp, st.maxHp);
      const k = classOf(u, el);
      this.hud.flash(u.name.toUpperCase(), k === 'keystone' ? '#ff7ab0' : k === 'boost' ? '#ffd27a' : '#' + INFO[el].color.toString(16).padStart(6, '0'), u.cost ? `${u.desc} / ${u.cost}` : u.desc);
      this.refreshPerks();
      after?.(u);
    }, title, {
      classOf: (u) => classOf(u, el),
      reroll: () => (hand = offers(el, this.combat.stats, this.taken, no, hand.map((u) => u.id), shard)),
      icon: (u) => (u.kind === 'power' ? powerDef(u.id)?.glyph ?? '' : ''),
      note: (u) => { const cur = this.combat.stats.power; return u.kind === 'power' && cur && cur !== u.id ? `Replaces ${powerDef(cur)?.name ?? 'your power'}` : ''; },
    });
  }

  /** I landed a learned combo: its name punches in, NEW the first time ever; friends see it over my head. */
  private onCombo(id: string): void {
    const el = this.combat.el;
    const isNew = learn(id);
    this.hud.combo(comboName(el, id), isNew, '#' + INFO[el].color.toString(16).padStart(6, '0'));
    this.vfx.shake = Math.max(this.vfx.shake, 0.18);
    this.send.fx({ k: 'c', id });
  }

  /** A friend landed a combo: show its name on their name tag for a moment. */
  private remoteCombo(peerId: string, id: string): void {
    const r = this.remotes.get(peerId);
    if (!r || typeof id !== 'string') return;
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
    const foes = () => this.sim.enemies.filter((e) => !e.dummy).length;

    if (rs.phase === 'explore' && rs.checkpoint < LAST) {
      const next = rs.checkpoint + 1;
      const isl = ISLANDS[next];
      const inside = players.some((p) => !p.down && (p.x - isl.x) ** 2 + (p.z - isl.z) ** 2 < (isl.r - 3.5) ** 2 && Math.abs(p.y - isl.y) < 2);
      if (inside) {
        rs.phase = 'fight'; rs.active = next; rs.wave = 0; rs.waves = ENCOUNTERS[next].length;
        this.startWave();
        this.broadcastRun();
      }
    } else if (rs.phase === 'fight') {
      if (players.every((p) => p.down)) {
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
    return list.map((p) => { const s = this.statFor(p.id); return { name: p.name, el: p.el, dmg: Math.round(s.dmg), rx: s.rx, downs: s.downs }; });
  }

  private broadcastRun(): void { this.send.run(this.run); this.runAcc = 0; }

  isHost(): boolean { return this.net.isHost(); }

  /** Host: start the whole level again (after victory, or from the pause menu). */
  restart(): void {
    if (!this.net.isHost()) return;
    this.run = { id: this.run.id + 1, checkpoint: 0, active: -1, wave: 0, waves: 0, left: 0, phase: 'explore', respawn: this.run.respawn + 1 };
    this.stats.clear(); this.startTime = performance.now();
    this.sim.clear(); this.spawnDummies();
    this.drops.clear();
    this.broadcastRun();
  }

  // ---------------------------------------------------------------- everyone

  private applyRun(rs: RunState): void {
    const prev = this.run;
    this.run = rs;
    for (const b of BRIDGES) if (b.gate >= 0) this.world.setGate(b.gate, rs.checkpoint >= b.gate);
    ISLANDS.forEach((_, i) => this.world.setBarrier(i, rs.phase === 'fight' && rs.active === i));

    if (rs.id !== this.seenRunId) {
      // level restarted: fresh hero
      this.seenRunId = rs.id; this.picksGiven = 0; this.pickNo = 0; this.taken = []; this.combat.flow.reset();
      this.combat.stats = baseStats(); this.combat.embers = 0; this.shards = 0; this.combat.powers.reset();
      this.combat.ult = 0; this.player.speedMul = 1;
      this.drops.clear(); this.refreshPerks();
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
    if (fightIsl && !this.player.down && Math.hypot(this.player.pos.x - fightIsl.x, this.player.pos.z - fightIsl.z) > fightIsl.r + 30) {
      const isl = fightIsl;
      const a = Math.atan2(this.player.pos.x - isl.x, this.player.pos.z - isl.z);
      this.player.teleport(isl.x + Math.sin(a) * (isl.r - 3), isl.y + 0.2, isl.z + Math.cos(a) * (isl.r - 3));
    }
    // Upgrade picks for every island won (the boss gives no pick: the level is over).
    const earned = Math.min(rs.checkpoint, LAST - 1);
    if (earned > this.picksGiven && !this.hud.picking) {
      this.picksGiven++;
      this.showPick();
    }
    if (prev.phase !== rs.phase || prev.wave !== rs.wave || prev.active !== rs.active) this.onPhase(prev, rs);
  }

  private onPhase(prev: RunState, rs: RunState): void {
    if (rs.phase === 'fight' && prev.phase !== 'fight') {
      this.hud.flash(ISLANDS[rs.active].name.toUpperCase(), '#ffffff', rs.active === LAST ? 'The Stormheart awakens' : 'Defeat every enemy');
      if (rs.active === 1) this.tip('pools', 'Enemies in water get <b>Soaked</b>. Hit them with <b>Lightning</b> or <b>Fire</b> for a combo!');
      if (rs.active === 2) this.tip('cover', 'Spitters shoot from range. Use the columns for cover and your Shift move to close the gap.');
      if (rs.active === 3) this.tip('brute', 'Brutes slam the ground: get out of the red ring! <b>Earth</b> staggers them.');
      if (rs.active === LAST) this.tip('boss', 'Jump or dash over the shockwaves. Combos hit its crystal heart for double damage.');
    } else if (rs.phase === 'fight' && rs.wave > prev.wave) this.hud.flash(`WAVE ${rs.wave + 1}`, '#ffd27a');
    else if (rs.phase === 'explore' && prev.phase === 'fight') {
      this.hud.flash('AREA CLEARED', '#9dff6a', `Next: ${ISLANDS[rs.checkpoint + 1]?.name ?? ''}`);
      // a breather between islands, not a full heal
      this.player.hp = Math.min(this.combat.stats.maxHp, this.player.hp + this.combat.stats.maxHp * ISLAND_HEAL);
      if (this.player.down) this.reviveMe();
    } else if (rs.phase === 'wipe') this.hud.flash('EVERYONE IS DOWN', '#ff6a6a', 'Back to the last checkpoint...');
    else if (rs.phase === 'victory') this.hud.flash('STORMHEART SHATTERED', '#ffdf9e', 'Level complete!');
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
    this.combat.flow.hurt();
    this.hud.hit();
    heroOf(this.player.avatar)?.anim.hit();
    this.vfx.shake = Math.max(this.vfx.shake, 0.25);
    if (knock) {
      const dx = this.player.pos.x - x, dz = this.player.pos.z - z, d = Math.hypot(dx, dz) || 1;
      this.player.vel.x += (dx / d) * knock; this.player.vel.z += (dz / d) * knock; this.player.vel.y = Math.max(this.player.vel.y, knock * 0.35);
    }
    if (this.player.hp <= 0) {
      this.player.hp = 0; this.player.down = true;
      if (this.net.isHost()) this.statFor(SELF).downs++;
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
    this.player.update(dt, locked);
    if (this.run.phase === 'fight' && this.run.active >= 0) {
      const isl = ISLANDS[this.run.active];
      const dx = this.player.pos.x - isl.x, dz = this.player.pos.z - isl.z, d = Math.hypot(dx, dz), lim = isl.r - 0.6;
      if (d > lim && islandAt(this.player.pos.x, this.player.pos.z) === this.run.active) { this.player.pos.x = isl.x + (dx / d) * lim; this.player.pos.z = isl.z + (dz / d) * lim; }
    }
    this.player.shake = this.vfx.shake;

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
    this.aimRay.setFromCamera(new THREE.Vector2(0, 0), this.camera);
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
    this.combat.update(dt, canAct && this.mouse.left, canAct && this.mouse.right, canAct && isDown('KeyQ'), canAct && (isDown('ShiftLeft') || isDown('ShiftRight')), canAct && isDown('Space'), aim, canAct && isDown('KeyF'));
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
      dv.sliding = pl.sliding > 0; dv.gliding = pl.gliding; dv.aimYaw = pl.camYaw; dv.aimPitch = pl.camPitch; dv.holding = holding;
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
            if (r.cast >= 0) h.cast((['basic', 'tech', 'move', 'ult'] as CastKind[])[st.c[1]] ?? 'basic', st.c[2] === 1);
            r.cast = st.c[0];
          }
          if (st.hp < r.hp - 0.5 && st.anim !== 2) h.anim.hit();
          r.hp = st.hp;
          if (r.air && !air && r.slam) h.anim.slam(20);
          r.slam = air ? (mb & 4) !== 0 : false;
          r.air = air;
          h.update(dt, { vx: r.vel.x, vy: r.vel.y, vz: r.vel.z, grounded: st.anim === 0, down: st.anim === 2, riding: st.anim === 3, carve: 0,
            sliding: (mb & 1) !== 0, gliding: (mb & 2) !== 0, aimYaw: st.yaw, aimPitch: st.pi ?? 0, holding: (mb & 8) !== 0 });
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
    if (reviving && isDown('KeyE')) {
      this.reviveT += dt;
      if (this.reviveT >= 2) { this.reviveT = 0; this.send.revive(reviving); }
    } else this.reviveT = 0;

    this.vfx.update(dt);
    this.view.update(dt);
    this.drops.update(dt, p.x, p.y, p.z, !this.player.down);
    // Shardstone picks wait until the fight is over (the pick screen never covers a fight)
    if (this.shards > 0 && !this.hud.picking && this.run.phase === 'explore') { this.shards--; this.refreshPerks(); this.showPick('Shardstone: change how you fight', undefined, true); }

    // HUD
    const st = this.combat.stats;
    this.hud.setHp(this.player.hp, st.maxHp);
    this.hud.setTech(this.combat.techCd, this.combat.techCooldown());
    this.hud.setTechPips(this.combat.pips, this.combat.pipsMax);
    const pw = st.power ? powerDef(st.power) : null;
    this.hud.setPower(pw?.glyph ?? '', pw?.name ?? '', this.combat.powers.cd, this.combat.powers.total);
    this.hud.setUlt(this.combat.ult);
    this.hud.setMove(this.combat.charges, this.combat.maxCharges);
    const flow = this.combat.flow;
    this.hud.setFlow(flow.v, flow.tier, this.freshness);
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
    const boss = this.view.bossFoe();
    this.hud.setBoss(boss && this.run.active === LAST ? boss.hp : null);
    this.hud.setObjective(this.objective());
    this.hud.setCenter(this.centerText(reviving));
    this.hud.update(dt);
  }

  private objective(): string {
    const rs = this.run;
    if (rs.phase === 'victory') return 'Level complete!';
    if (rs.phase === 'wipe') return 'Everyone is down...';
    if (rs.phase === 'fight') {
      if (rs.active === LAST) return 'Defeat the <b>Stormheart</b>';
      return `<b>${ISLANDS[rs.active].name}</b> &middot; Wave ${rs.wave + 1}/${rs.waves} &middot; ${rs.left} left`;
    }
    if (rs.checkpoint === 0) return 'Practice on the crystals, then follow the path to <b>Tide Pools</b>';
    const next = ISLANDS[rs.checkpoint + 1];
    if (rs.checkpoint === 2) return `Step on the glowing pad to reach <b>${next.name}</b>`;
    return `Follow the path to <b>${next.name}</b>`;
  }

  private centerText(reviving: string | null): string {
    if (this.run.phase === 'victory') {
      const rows = (this.run.stats ?? []).map((s) => `<tr><td style="color:#${INFO[s.el as El].color.toString(16).padStart(6, '0')}">${escapeHtml(s.name)}</td><td>${s.dmg}</td><td>${s.rx}</td><td>${s.downs}</td></tr>`).join('');
      const t = this.run.time ?? 0;
      return `<h2>STORMHEART SHATTERED</h2><p>Cleared in ${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}</p><table><tr><th></th><th>Damage</th><th>Combos</th><th>Downs</th></tr>${rows}</table><p class="muted">${this.net.isHost() ? 'Press R to play again' : 'Waiting for the host to restart'}</p>`;
    }
    if (this.player.down) return this.net.peers.size ? '<h2>YOU\'RE DOWN</h2><p>A friend can revive you: they hold E next to you.</p>' : '<h2>YOU\'RE DOWN</h2>';
    if (reviving) return `<p>Hold <b>E</b> to revive &middot; ${Math.round((this.reviveT / 2) * 100)}%</p>`;
    return '';
  }
}

function escapeHtml(s: string): string {
  return s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}
