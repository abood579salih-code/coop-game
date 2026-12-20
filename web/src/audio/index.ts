/**
 * BOMBA audio: the one object the game talks to.
 *
 *   audio.cast(el, 'tech', pos)        an ability went off (mine or a friend's)
 *   audio.fx(fx, who, pos)             a networked effect (kit tags, impacts, bolts): see TAGS below
 *   audio.hit(x, y, z, crit)           my hit landed (flat hit marker; crit = brighter)
 *   audio.play('name', pos)            any sound by name (synth.ts RECIPES)
 *   audio.frame(dt, camera, game)      once per frame: listener, footsteps, music state
 *
 * Everything is made in the browser (synth.ts, music.ts): no files, nothing to load, nothing to license.
 */
import * as THREE from 'three/webgpu';
import { engine, type V3 } from './engine';
import { music, type StyleId } from './music';
import { El, Rx } from '../game/elements';
import { Foe, LEVEL, bossIsland } from '../game/level';
import { HZ } from '../game/enemies';
import type { Fx } from '../game/combat';

const EL_NAME = ['fire', 'water', 'earth', 'lightning', 'air'];
type Kind = 'basic' | 'tech' | 'move' | 'ult';
const v3 = (x: number, y: number, z: number): V3 => ({ x, y, z });

/**
 * Kit tags (combat send(t, d)): sound, where the position sits in d ('p0' = d[0..2], 'p1' = d[1..3],
 * 'p2' = d[2..4], 'xz' = x d[0], z d[1], 'src' = the caster), and how it plays: 'hold' keeps a loop running
 * while the tag keeps arriving, 'stop' ends one, number = volume.
 */
type TagRule = [sound: string, at: 'p0' | 'p1' | 'p2' | 'xz' | 'src', mode?: 'hold' | 'stop' | number, loopKey?: string];
const TAGS: Record<string, TagRule> = {
  // fire
  'fire:lash': ['fire.whip', 'p0'], 'fire:seed': ['ignite', 'p0', 0.6], 'fire:ovh': ['steam.hiss', 'p0'], 'fire:boom': ['fire.impact', 'p0'],
  'fire:fb': ['ignite', 'p0'], 'fire:ring': ['fire.tech', 'p0', 0.8], 'fire:bd': ['fire.impact', 'p0'], 'fire:kin': ['ignite', 'p0'],
  'fire:comet': ['loop.flame', 'p0', 'hold', 'comet'], 'fire:met': ['fire.big', 'p0'], 'fire:dive': ['fire.impact', 'p0'], 'fire:whl': ['fire.tech', 'p0', 0.8],
  'fire:emx': ['fire.impact', 'xz', 0.7], 'fire:emine': ['ignite', 'p0', 0.5], 'fire:vent': ['loop.steam', 'p0', 'hold', 'vent'],
  'fire:fs': ['loop.flame', 'p0', 'hold', 'fs'], 'fire:wf': ['fire.wall', 'p0'],
  // water
  'water:spl': ['water.impact', 'p0'], 'water:cux': ['', 'p1', 'stop', 'cur'], 'water:spr': ['water.move', 'p0'], 'water:gey': ['geyser', 'p0'],
  'water:wh': ['water.whip', 'p0'], 'water:cur': ['loop.water', 'p1', 'hold', 'cur'], 'water:crt': ['loop.surf', 'p0', 'hold', 'crt'],
  'water:sf': ['loop.surf', 'p1', 'hold', 'sf'], 'water:hit': ['water.impact', 'p0'], 'water:mae': ['water.ult', 'p0', 0.8],
  // earth
  'earth:fis': ['earth.tech', 'p0'], 'earth:shat': ['rock.shatter', 'p1'], 'earth:crm': ['rock.crumble', 'p1'], 'earth:sky': ['earth.big', 'p0'],
  'earth:kick': ['earth.kick', 'p1'], 'earth:shr': ['rock.shatter', 'p0', 0.7], 'earth:up': ['rock.rise', 'p1'], 'earth:qk': ['quake', 'p0'],
  'earth:stn': ['earth.impact', 'p0', 0.6], 'earth:pun': ['earth.impact', 'p0'], 'earth:land': ['earth.impact', 'p0', 0.7], 'earth:slam': ['earth.big', 'p0'],
  // air
  'air:cyc': ['air.tech', 'p1', 0.6], 'air:cds': ['loop.wind', 'p0', 'hold', 'cds'], 'air:tws': ['air.tech', 'p0'], 'air:pd': ['air.impact', 'p0'],
  'air:cut': ['air.basic', 'p0'], 'air:gale': ['loop.wind', 'p1', 'hold', 'gale'], 'air:jmp': ['air.jump', 'p0'], 'air:hov': ['loop.hover', 'p1', 'hold', 'hov'],
  'air:leap': ['air.move', 'p0'], 'air:down': ['air.slam', 'p0'], 'air:ride': ['loop.wind', 'p1', 'hold', 'ride'], 'air:ww': ['chime', 'p0'],
  'air:eye': ['air.ult', 'p0', 0.7], 'air:brc': ['air.impact', 'p0', 0.5], 'air:imp': ['air.impact', 'p0'],
  // lightning
  'lightning:rodl': ['metal.ping', 'p1'], 'lightning:nova': ['lightning.nova', 'src'], 'lightning:arc': ['lightning.impact', 'src', 0.7],
  'lightning:tx': ['', 'src', 'stop', 'teth'], 'lightning:teth': ['loop.tether', 'p1', 'hold', 'teth'], 'lightning:rod': ['air.basic', 'p2', 0.5],
  'lightning:pw': ['lightning.impact', 'p0', 0.6], 'lightning:blink': ['lightning.move', 'p0'], 'lightning:skyb': ['thunder', 'src', 0.8],
  'lightning:cap': ['charge.up', 'p0'], 'lightning:capx': ['lightning.nova', 'xz', 0.7], 'lightning:ric': ['lightning.impact', 'src', 0.6],
  'lightning:surge': ['lightning.nova', 'src'], 'lightning:tfall': ['thunder', 'p0'], 'lightning:jlt': ['lightning.impact', 'p0', 0.4],
  'lightning:sup': ['lightning.ult', 'p0', 0.8], 'lightning:sky': ['thunder', 'p0', 0.6], 'lightning:drop': ['thunder', 'p0', 0.7],
};
/** F powers (k: 'f'), all positioned at d[0..2]. */
const POWERS: Record<string, string> = {
  arx: 'rock.shatter', fw: 'fire.tech', sf: 'fire.basic', sfx: 'fire.impact', bs: 'shield.up', tb: 'water.basic', tbx: 'water.impact',
  ar: 'rock.rise', arb: 'rock.shatter', bw: 'earth.tech', py: 'charge.up', bl: 'lightning.tech', ud: 'air.move', ss: 'air.tech',
};

/** Hit-feel per reaction: each combo lands with its own colour on top of the sting. */
const RX_SOUND: Partial<Record<Rx, string>> = { [Rx.Conduct]: 'lightning.impact', [Rx.Steam]: 'steam.hiss', [Rx.Magma]: 'fire.impact', [Rx.Overload]: 'lightning.nova', [Rx.Mud]: 'rock.crumble', [Rx.Swirl]: 'air.tech' };
const RX_PITCH: Partial<Record<Rx, number>> = { [Rx.Conduct]: 1.12, [Rx.Steam]: 1, [Rx.Magma]: 0.84, [Rx.Overload]: 1.26, [Rx.Mud]: 0.75, [Rx.Swirl]: 1.06 };

/** What audio reads from the game each frame (kept narrow on purpose). */
export interface AudioGame {
  player: { pos: THREE.Vector3; vel: THREE.Vector3; grounded: boolean; hp: number; down: boolean; riding?: boolean };
  combat: { el: El; stats: { maxHp: number } };
  run: { phase: string; active: number; wave: number; level?: number };
  view: { targets(): unknown[] };
}

class Audio {
  private strideAcc = 0;
  private wasGround = true;
  private fallV = 0;
  private seen = { phase: '', active: -2, wave: -1, game: false };
  private calmT = 0;
  private level = 0;
  private hoverEl: Element | null = null;
  private lastStyle: StyleId = 'lobby';

  constructor() {
    if (typeof document === 'undefined') return;
    const unlock = () => { const first = !engine.ctx; engine.unlock(); if (first && engine.ctx) music.set(this.lastStyle, Math.max(0, this.lastLevel)); };
    addEventListener('pointerdown', unlock, true);
    addEventListener('keydown', unlock, true);
    // menu sounds everywhere: any button, card or tile
    document.addEventListener('click', (e) => {
      const t = (e.target as Element | null)?.closest?.('button, .card, .tile, [role="button"], a');
      if (t && !(t as HTMLButtonElement).disabled) engine.play('ui.click', null, { bus: 'ui' });
    }, true);
    document.addEventListener('pointerover', (e) => {
      const t = (e.target as Element | null)?.closest?.('button, .card, .tile, [role="button"]') ?? null;
      if (t !== this.hoverEl) { this.hoverEl = t; if (t && !(t as HTMLButtonElement).disabled && !document.pointerLockElement) engine.play('ui.hover', null, { bus: 'ui' }); }
    }, true);
  }

  /** Any sound by name. */
  play(name: string, pos: V3 | null = null, vol = 1, rate?: number): void { engine.play(name, pos, { vol, rate }); }

  /** An ability went off. Mine plays a little louder and flat-ish; friends' at their position. */
  cast(el: El, kind: Kind, pos: V3, mine = false): void {
    const name = `${EL_NAME[el]}.${kind}`;
    engine.play(name, pos, { vol: (mine ? 0.85 : 0.7) * (kind === 'basic' ? 0.7 : 1), prio: mine ? 2 : undefined });
  }

  /** A networked effect. `who` keys held loops per player ('me' or a peer id); `src` is the caster. */
  fx(f: Fx, who: string, src: V3 | null): void {
    switch (f.k) {
      case 'x': {
        const name = `${EL_NAME[f.e]}.impact`;
        const p = v3(f.p[0], f.p[1], f.p[2]);
        if (f.r >= 4.5) engine.play(f.e === El.Earth ? 'earth.big' : f.e === El.Fire ? 'fire.big' : f.e === El.Water ? 'water.big' : f.e === El.Lightning ? 'lightning.nova' : 'air.slam', p);
        else engine.play(name, p, { vol: 0.55 + Math.min(0.45, f.r * 0.12) });
        return;
      }
      case 'b': if (f.pts.length >= 6) engine.play('thunder', v3(f.pts[3], f.pts[4], f.pts[5]), { vol: 0.6 }); return;
      case 'c': if (src) engine.play('combo', src, { vol: 0.5 }); return;
      case 'f': { const n = POWERS[f.t]; if (n && f.d.length >= 3) engine.play(n, v3(f.d[0], f.d[1], f.d[2])); return; }
      case 'k': {
        const rule = TAGS[`${EL_NAME[f.e]}:${f.t}`];
        if (f.e === El.Fire && f.t === 'jet') { this.jet(f.d, who); return; }
        if (!rule) return;
        const [name, at, mode, key] = rule, d = f.d;
        const p = at === 'p0' && d.length >= 3 ? v3(d[0], d[1], d[2]) : at === 'p1' && d.length >= 4 ? v3(d[1], d[2], d[3])
          : at === 'p2' && d.length >= 5 ? v3(d[2], d[3], d[4]) : at === 'xz' && d.length >= 2 ? v3(d[0], src?.y ?? engine.ear.y, d[1]) : src;
        if (mode === 'stop') { engine.release(`${who}:${key}`); return; }
        if (mode === 'hold') { engine.hold(`${who}:${key}`, name, p, who === 'me' ? 1 : 0.8, 0.35); return; }
        engine.play(name, p, { vol: typeof mode === 'number' ? mode : 1 });
        return;
      }
    }
  }

  /** Fire's jet: d0 = 0 stop, 1 start, 2 still going. */
  private jet(d: number[], who: string): void {
    const p = d.length >= 4 ? v3(d[1], d[2], d[3]) : null;
    if (d[0] === 0) { engine.release(`${who}:jet`); return; }
    if (d[0] === 1 && p) engine.play('fire.move', p);
    engine.hold(`${who}:jet`, 'loop.jet', p, 1, 0.6);
  }

  /** My hit landed: a flat marker (crits/weak spots get the bright one). */
  hit(crit = false): void { engine.play(crit ? 'hit.crit' : 'hit', null, { prio: 3 }); }
  kill(): void { engine.play('kill', null, { prio: 3 }); }
  hurt(dmg: number): void { engine.play('hurt', null, { vol: Math.min(1, 0.5 + dmg / 40), prio: 4 }); }
  combo(): void { engine.play('combo', null, { prio: 4 }); }
  reaction(rx: Rx, x: number, y: number, z: number): void {
    const p = v3(x, y, z);
    engine.play('reaction', p, { rate: RX_PITCH[rx] ?? 1 });
    const s = RX_SOUND[rx]; if (s) engine.play(s, p, { vol: 0.8 });
  }
  slam(el: El, x: number, y: number, z: number, fall: number): void {
    const big = fall > 18;
    engine.play(el === El.Earth ? (big ? 'earth.big' : 'earth.impact') : `${EL_NAME[el]}.impact`, v3(x, y, z), { vol: big ? 1 : 0.8 });
  }
  pickup(t: number): void { engine.play(['pick.health', 'pick.ult', 'pick.ember', 'pick.shard'][t] ?? 'pick.health', null, { bus: 'ui' }); }

  // ---------------------------------------------------------------- foes
  foeDeath(type: Foe, x: number, y: number, z: number): void {
    engine.play(type === Foe.Boss ? 'boss.death' : 'foe.death', v3(x, y + 1, z), { rate: type === Foe.Brute ? 0.8 : type === Foe.Skywing ? 1.15 : undefined });
  }
  foeEvent(k: string, x: number, y: number, z: number): void {
    const p = v3(x, y + 1, z);
    if (k === 'shatter') engine.play('shield.break', p);
    else if (k === 'shieldBack') engine.play('shield.up', p);
    else if (k === 'flip' || k === 'downed') engine.play('earth.impact', p, { vol: 0.7 });
    else if (k === 'mirror') engine.play('shield.up', p, { rate: 1.3 });
  }
  /** A foe changed state (enemyView.apply). 1 = wind-up, 2 = attack. */
  foeState(type: Foe, state: number, x: number, y: number, z: number): void {
    const p = v3(x, y + 1, z);
    if (state === 1) {
      if (type === Foe.Brute || type === Foe.Boss) engine.play('foe.windup', p, { rate: type === Foe.Boss ? 0.7 : 1 });
      else engine.play('foe.windup.small', p, { rate: type === Foe.Skywing ? 1.3 : type === Foe.Spitter ? 0.9 : 1 });
    } else if (state === 2) {
      if (type === Foe.Spitter || type === Foe.Skywing) engine.play('orb.fire', p);
      else if (type === Foe.Grunt) engine.play('foe.lunge', p);
    } else if (state === 6 && type === Foe.Boss) engine.play('boss.roar', p);
  }
  /** Brute / boss ground slam landed. */
  foeSlam(type: Foe, x: number, y: number, z: number): void { engine.play('foe.slam', v3(x, y, z), { rate: type === Foe.Boss ? 0.75 : 1 }); }
  /** A telegraph appeared (warning) / went off. */
  hazard(k: number, x: number, y: number, z: number): void {
    if (k === HZ.Tide) return;
    engine.play(k === HZ.Mortar ? 'hz.mortar' : k === HZ.Strike ? 'hz.strike' : k === HZ.Lunge ? 'foe.windup.small' : 'hz.line', v3(x, y, z));
  }
  hazardHit(k: number, x: number, y: number, z: number): void {
    if (k === HZ.Tide || k === HZ.Lunge) return;
    engine.play(k === HZ.Arc ? 'lightning.impact' : 'hz.boom', v3(x, y, z), { vol: k === HZ.Line ? 0.8 : 1 });
  }
  /** Elemental cover walls reacting. */
  wall(kind: string, x: number, y: number, z: number): void {
    const p = v3(x, y + 1, z);
    const n = kind === 'ignite' ? 'fire.wall' : kind === 'burnout' ? 'rock.crumble' : kind === 'out' || kind === 'melt' ? 'steam.hiss'
      : kind === 'break' ? 'rock.shatter' : kind === 'charge' ? 'lightning.nova' : kind === 'freeze' ? 'wall.freeze' : '';
    if (n) engine.play(n, p);
  }
  /** Upgrade cards dealt: a whoosh per card and the rarest card's stinger as it turns over. */
  cards(root: Element): void {
    const cards = root.querySelectorAll('.card');
    const order = ['common', 'rare', 'epic', 'legendary'];
    let best = 0;
    cards.forEach((c, i) => {
      engine.play('card.reveal', null, { bus: 'ui', delay: i * 0.07, vol: 0.8 });
      order.forEach((r, k) => { if (c.classList.contains(r)) best = Math.max(best, k); });
    });
    engine.play(`rarity.${order[best]}`, null, { bus: 'ui', delay: 0.25 + cards.length * 0.07 });
  }

  // ---------------------------------------------------------------- per frame

  frame(dt: number, camera: THREE.Camera, game: AudioGame | null): void {
    const c = engine.ctx;
    camera.getWorldDirection(this.dir);
    const p = camera.getWorldPosition(this.cam);
    engine.listen(p.x, p.y, p.z, this.dir.x, this.dir.y, this.dir.z);
    engine.tick();
    if (!game) { this.setMusic('lobby', 0); this.seen.game = false; return; }
    if (!c) return;
    this.steps(dt, game);
    this.director(dt, game);
  }
  private dir = new THREE.Vector3();
  private cam = new THREE.Vector3();

  private steps(dt: number, g: AudioGame): void {
    const pl = g.player, el = g.combat.el;
    const sp = Math.hypot(pl.vel.x, pl.vel.z);
    const feet = v3(pl.pos.x, pl.pos.y, pl.pos.z);
    if (pl.grounded && !this.wasGround && this.fallV < -7 && el !== El.Earth) engine.play('land', feet, { vol: Math.min(1, -this.fallV / 20) });
    if (!pl.grounded && this.wasGround && pl.vel.y > 3 && el !== El.Air) engine.play('jump', feet);
    this.wasGround = pl.grounded;
    this.fallV = pl.vel.y;
    // footsteps (the Air hero hovers: none; riding a wave: none)
    if (!pl.grounded || pl.down || pl.riding || el === El.Air || sp < 1.2) { this.strideAcc = Math.min(this.strideAcc, 1.2); return; }
    this.strideAcc += sp * dt;
    const stride = 1.55 + Math.min(0.9, sp * 0.04);
    if (this.strideAcc >= stride) {
      this.strideAcc -= stride;
      engine.play(LEVEL.index === 1 ? 'step.snow' : 'step.grass', feet, { vol: Math.min(1, 0.6 + sp / 20) });
    }
  }

  private director(dt: number, g: AudioGame): void {
    const rs = g.run, s = this.seen;
    if (!s.game) { s.game = true; s.phase = rs.phase; s.active = rs.active; s.wave = rs.wave; }
    const boss = rs.phase === 'fight' && rs.active === bossIsland();
    if (rs.phase !== s.phase || rs.active !== s.active || rs.wave !== s.wave) {
      if (rs.phase === 'victory' && s.phase !== 'victory') music.stinger('victory');
      else if (rs.phase === 'wipe' && s.phase !== 'wipe') music.stinger('defeat');
      else if (rs.phase === 'fight' && s.phase !== 'fight') {
        if (boss) { music.stinger('boss'); engine.play('boss.roar', null, { vol: 0.8 }); } else engine.play('wave.start', null, { bus: 'ui' });
      } else if (rs.phase === 'fight' && rs.wave > s.wave) engine.play('wave.start', null, { bus: 'ui', vol: 0.7 });
      else if (rs.phase === 'explore' && s.phase === 'fight') engine.play('area.clear', null, { bus: 'ui' });
      s.phase = rs.phase; s.active = rs.active; s.wave = rs.wave;
    }
    // intensity: fight = 1, crowded or hurting = 2 (eases back down after a few calm seconds)
    let want = 0;
    if (rs.phase === 'fight') {
      const many = g.view.targets().length >= (boss ? 3 : 6), low = g.player.hp < g.combat.stats.maxHp * 0.35;
      want = many || low || rs.wave >= 2 ? 2 : 1;
    }
    if (want >= this.level) { this.level = want; this.calmT = 0; } else if ((this.calmT += dt) > 5) { this.level = want; this.calmT = 0; }
    const style: StyleId = rs.phase === 'victory' ? 'victory' : boss ? 'boss' : LEVEL.index === 1 ? 'frost' : 'valley';
    this.setMusic(style, this.level, boss && LEVEL.index === 1 ? 3 : 0);
  }

  private setMusic(id: StyleId, level: number, tr = 0): void {
    if (id === this.lastStyle && level === this.lastLevel) return;
    this.lastStyle = id; this.lastLevel = level;
    music.set(id, level, tr);
  }
  private lastLevel = -1;

  /** Debug / tests. */
  stats() { return { ctx: engine.ctx?.state ?? 'none', voices: engine.voiceCount(), style: this.lastStyle, level: this.lastLevel, played: Object.fromEntries(engine.played) }; }
}

export const audio = new Audio();
export { engine, music };
if (typeof window !== 'undefined') (window as unknown as Record<string, unknown>).bombaAudio = audio;
