import * as THREE from 'three/webgpu';
import { color, mix, mx_noise_float, positionWorld, time, vec3 } from 'three/tsl';
import type { Aim, Combat } from '../combat';
import { El } from '../elements';
import { electricMaterial, flameMaterial, stoneMaterial, waterMaterial, windMaterial } from '../materials';
import { powerDef } from './powerdefs';

/**
 * New powers on F (see powerdefs.ts): one per player, picked from upgrade cards. Each player's copy simulates its own
 * power (damage through c.dealt / c.area, ground through c.zone) and tells the others what to draw with
 * c.sendPower(tag, numbers). Every player's Powers also draws the teammates' powers and applies the team buffs
 * (Bubble Shell, Updraft, Slipstream) to its own hero, so a teammate's shell protects you on your own screen.
 *
 * Everything is pooled and made up front (hidden meshes are compiled in the warm-up frame): nothing is allocated
 * per frame.
 */

const rnd = Math.random;
const FIRE_GLOW: [number, number, number] = [4.0, 1.3, 0.35];
const WATER_GLOW: [number, number, number] = [0.5, 2.0, 4.0];
const EARTH_GLOW: [number, number, number] = [2.4, 1.6, 0.8];
const SHOCK_GLOW: [number, number, number] = [2.6, 2.2, 5.0];
const AIR_GLOW: [number, number, number] = [1.6, 3.6, 3.0];

/** Aura bits carried in the player state (`m` >> 4): which power effect hangs on a hero, so teammates see it. */
export const AURA = { shell: 1, armor: 2, slip: 4 };

interface Ward { on: boolean; mine: boolean; x: number; y: number; z: number; t: number; fire: number; g: THREE.Group; flame: THREE.Mesh }
interface Orb { on: boolean; mine: boolean; x: number; y: number; z: number; vx: number; vy: number; vz: number; t: number; mesh: THREE.Mesh }
interface Prison { on: boolean; id: number; t: number; tick: number; mine: boolean; mesh: THREE.Mesh; x: number; y: number; z: number }
interface Pylon { on: boolean; mine: boolean; x: number; y: number; z: number; t: number; tick: number; arc: number; g: THREE.Group }
interface Ball { on: boolean; mine: boolean; x: number; y: number; z: number; vx: number; vz: number; t: number; tick: number; mesh: THREE.Mesh }
interface Draft { on: boolean; mine: boolean; x: number; y: number; z: number; t: number; tick: number; mesh: THREE.Mesh }

const ARMOR_PLATES = 7;
const AURA_SLOTS = 5; // me + up to 4 teammates

export class Powers {
  /** Cooldown left / total of my power (HUD). */
  cd = 0;
  total = 1;
  /** Shield on my hero (Bubble Shell or Stone Armor), seconds left, which (AURA bit). */
  shield = 0;
  shieldT = 0;
  private shieldKind = 0;
  /** Slipstream speed buff on my hero. */
  private slipT = 0;
  /** Set by the game: first person (my own shell / armor is not drawn around the camera). */
  firstPerson = false;
  /** Set by the game: where my teammates are (Storm Pylon links, shells). */
  allies: () => readonly { x: number; y: number; z: number }[] = () => [];

  private wards: Ward[] = [];
  private suns: Orb[] = [];
  private bubbles: Orb[] = [];
  private prisons: Prison[] = [];
  private pylons: Pylon[] = [];
  private balls: Ball[] = [];
  private drafts: Draft[] = [];
  private armorT = 0;
  private thornT = 0;
  private shells: THREE.Mesh[] = [];
  private plates: THREE.InstancedMesh;
  private plateCount = 0;
  private auraUsed = 0;
  private clock = 0;
  private aim: Aim = { hx: 0, hy: 0, hz: 0, ax: 0, ay: 0, az: 0, px: 0, py: 0, pz: 0 };
  private _m = new THREE.Matrix4();
  private _q = new THREE.Quaternion();
  private _p = new THREE.Vector3();
  private _s = new THREE.Vector3();
  private _e = new THREE.Euler();

  constructor(private c: Combat, scene: THREE.Scene) {
    const add = <T extends THREE.Object3D>(o: T): T => { o.visible = false; o.frustumCulled = false; scene.add(o); return o; };
    // Flare Ward: a squat dark stone brazier with a living flame on top
    const brazier = stoneMaterial(0x2e2622, 0x5a4636);
    const coal = new THREE.MeshStandardNodeMaterial({ roughness: 0.8 });
    coal.colorNode = color(0x2a1a12);
    coal.emissiveNode = mix(vec3(0, 0, 0), vec3(4, 1.1, 0.15), mx_noise_float(positionWorld.mul(3).add(vec3(0, time.mul(-1.5), 0))).mul(0.5).add(0.5).pow(2));
    const flame = flameMaterial();
    for (let i = 0; i < 3; i++) {
      const g = new THREE.Group();
      const base = new THREE.Mesh(new THREE.CylinderGeometry(0.42, 0.62, 0.9, 7), brazier); base.position.y = 0.45; base.castShadow = true;
      const bowl = new THREE.Mesh(new THREE.CylinderGeometry(0.62, 0.38, 0.32, 7), brazier); bowl.position.y = 1.05; bowl.castShadow = true;
      const coals = new THREE.Mesh(new THREE.CylinderGeometry(0.5, 0.5, 0.08, 7), coal); coals.position.y = 1.2;
      const f = new THREE.Mesh(new THREE.SphereGeometry(1, 10, 8), flame); f.position.y = 1.75; f.scale.set(0.42, 0.62, 0.42);
      g.add(base, bowl, coals, f);
      this.wards.push({ on: false, mine: false, x: 0, y: 0, z: 0, t: 0, fire: 0, g: add(g), flame: f });
    }
    // Solar Flare: a blazing sun (flame shell over a white-hot core)
    const sunCore = new THREE.MeshBasicNodeMaterial();
    sunCore.colorNode = vec3(5, 3.2, 1.2);
    for (let i = 0; i < 3; i++) {
      const m = new THREE.Mesh(new THREE.SphereGeometry(1, 14, 10), flame);
      const core = new THREE.Mesh(new THREE.IcosahedronGeometry(0.55, 1), sunCore); m.add(core);
      this.suns.push({ on: false, mine: false, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, t: 0, mesh: add(m) });
    }
    // water: bubbles in flight, prisons, shells
    const bubbleMat = waterMaterial({ opacity: 0.5, flow: 1.4, foam: 0.6, scale: 1.4 });
    for (let i = 0; i < 3; i++) this.bubbles.push({ on: false, mine: false, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, t: 0, mesh: add(new THREE.Mesh(new THREE.SphereGeometry(0.55, 16, 12), bubbleMat)) });
    for (let i = 0; i < 4; i++) this.prisons.push({ on: false, id: 0, t: 0, tick: 0, mine: false, x: 0, y: 0, z: 0, mesh: add(new THREE.Mesh(new THREE.SphereGeometry(1, 20, 14), bubbleMat)) });
    const shellMat = waterMaterial({ opacity: 0.2, flow: 0.8, foam: 0.3, scale: 1.1 });
    for (let i = 0; i < AURA_SLOTS; i++) this.shells.push(add(new THREE.Mesh(new THREE.SphereGeometry(1.15, 20, 14), shellMat)));
    // Stone Armor: rock plates hugging a hero (instanced: 7 per hero)
    const plateGeo = new THREE.DodecahedronGeometry(0.26, 0);
    plateGeo.scale(1.25, 0.8, 0.55);
    this.plates = new THREE.InstancedMesh(plateGeo, stoneMaterial(0x7b6146, 0xc9a77c), ARMOR_PLATES * AURA_SLOTS);
    this.plates.count = 0; this.plates.castShadow = true; this.plates.frustumCulled = false;
    scene.add(this.plates);
    // Storm Pylon: a dark iron mast with a crackling head
    const iron = new THREE.MeshStandardNodeMaterial({ roughness: 0.45, metalness: 0.8 });
    iron.colorNode = color(0x3b3f52);
    const spark = electricMaterial();
    for (let i = 0; i < 3; i++) {
      const g = new THREE.Group();
      const mast = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.13, 2.6, 6), iron); mast.position.y = 1.3; mast.castShadow = true;
      const foot = new THREE.Mesh(new THREE.ConeGeometry(0.45, 0.35, 6), iron); foot.position.y = 0.17;
      const ring = new THREE.Mesh(new THREE.TorusGeometry(0.32, 0.05, 6, 16), iron); ring.position.y = 2.2; ring.rotation.x = Math.PI / 2;
      const head = new THREE.Mesh(new THREE.IcosahedronGeometry(0.2, 1), spark); head.position.y = 2.7;
      g.add(mast, foot, ring, head);
      this.pylons.push({ on: false, mine: false, x: 0, y: 0, z: 0, t: 0, tick: 0, arc: 0, g: add(g) });
    }
    for (let i = 0; i < 3; i++) this.balls.push({ on: false, mine: false, x: 0, y: 0, z: 0, vx: 0, vz: 0, t: 0, tick: 0, mesh: add(new THREE.Mesh(new THREE.IcosahedronGeometry(0.42, 2), spark)) });
    // Updraft: an open column of rising wind
    const draftGeo = new THREE.CylinderGeometry(2.6, 3.0, 9, 24, 1, true);
    draftGeo.translate(0, 4.5, 0);
    const wind = windMaterial();
    for (let i = 0; i < 2; i++) this.drafts.push({ on: false, mine: false, x: 0, y: 0, z: 0, t: 0, tick: 0, mesh: add(new THREE.Mesh(draftGeo, wind)) });
  }

  /** My power's id, or '' (from stats). */
  get id(): string { return this.c.stats.power; }

  /** Speed multiplier for my hero (Slipstream). */
  speedMul(): number { return this.slipT > 0 ? 1.3 : 1; }

  /** What hangs on my hero, for teammates (AURA bits). */
  auraBits(): number { return (this.shieldT > 0 && this.shieldKind === AURA.shell ? AURA.shell : 0) | (this.armorT > 0 ? AURA.armor : 0) | (this.slipT > 0 ? AURA.slip : 0); }

  /** Damage that reaches my hero after my shield. Stone Armor throws shards back at enemies near me. */
  absorb(dmg: number): number {
    if (this.armorT > 0 && this.thornT <= 0) {
      this.thornT = 0.3;
      const p = this.c.body.pos;
      this.c.area(p.x, p.z, 3.5, 15, 6, p.y, 2);
      this.shardsFx(p.x, p.y + 1, p.z, 10);
      this.c.sendPower('arx', [p.x, p.y + 1, p.z]);
    }
    if (this.shieldT <= 0 || this.shield <= 0) return dmg;
    const took = Math.min(this.shield, dmg);
    this.shield -= took;
    const p = this.c.body.pos;
    if (this.shieldKind === AURA.shell) for (let i = 0; i < 6; i++) this.c.vfx.drops.add(p.x, p.y + 1.1, p.z, (rnd() - 0.5) * 5, 1 + rnd() * 3, (rnd() - 0.5) * 5, 0.5, 0.06, 12);
    if (this.shield <= 0) this.breakShield();
    return dmg - took;
  }

  private breakShield(): void {
    const p = this.c.body.pos;
    if (this.shieldKind === AURA.shell) {
      // the shell pops into droplets thrown outward (no splash sphere on your own hero)
      for (let i = 0; i < 16; i++) { const a = (i / 16) * Math.PI * 2; this.c.vfx.drops.add(p.x + Math.cos(a) * 1.3, p.y + 1 + (rnd() - 0.3), p.z + Math.sin(a) * 1.3, Math.cos(a) * 4, 1 + rnd() * 2, Math.sin(a) * 4, 0.5, 0.06, 12); }
    }
    else if (this.shieldKind === AURA.armor) this.armorBurst(true);
    this.shieldT = 0; this.shield = 0; this.shieldKind = 0;
  }

  // ------------------------------------------------------------------ casting

  /** F pressed with a power and no cooldown. */
  private cast(aim: Aim): void {
    const def = powerDef(this.id);
    if (!def) return;
    const c = this.c, p = c.body.pos;
    this.total = def.cd * c.stats.cd;
    this.cd = this.total;
    c.io.cast('tech');
    c.verb('power');
    // the point on the ground under the crosshair, at most `reach` away
    const ground = (reach: number): [number, number, number] => {
      let x = aim.ax, z = aim.az;
      const dx = x - p.x, dz = z - p.z, d = Math.hypot(dx, dz);
      if (d > reach) { x = p.x + (dx / d) * reach; z = p.z + (dz / d) * reach; }
      let y = c.groundY(x, z);
      if (y < -50) { x = p.x + (dx / (d || 1)) * 2.5; z = p.z + (dz / (d || 1)) * 2.5; y = c.groundY(x, z); }
      if (y < -50) { x = p.x; z = p.z; y = p.y; }
      return [x, y, z];
    };
    let dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz;
    const l = Math.hypot(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    switch (this.id) {
      case 'p.flare_ward': { const [x, y, z] = ground(10); this.startWard(x, y, z, true); c.sendPower('fw', [x, y, z]); break; }
      case 'p.solar_flare': {
        // it forms a stride ahead of your hand, so it never swallows your own view
        const sx = aim.hx + dx * 1.6, sy = aim.hy + dy * 1.6 + 0.3, sz = aim.hz + dz * 1.6;
        this.startSun(sx, sy, sz, dx * 20, dy * 20 + 2.5, dz * 20, true); c.sendPower('sf', [sx, sy, sz, dx * 20, dy * 20 + 2.5, dz * 20]); break;
      }
      case 'p.bubble_shell': this.shellCast(p.x, p.y, p.z, 7); c.sendPower('bs', [p.x, p.y, p.z, 7]); break;
      case 'p.tide_prison': {
        // launched a stride ahead of the hand so the bubble never fills your view
        const bx = aim.hx + dx * 1.4, by = aim.hy + dy * 1.4, bz = aim.hz + dz * 1.4;
        this.startBubble(bx, by, bz, dx * 30, dy * 30, dz * 30, true); c.sendPower('tb', [bx, by, bz, dx * 30, dy * 30, dz * 30]); break;
      }
      case 'p.stone_armor': this.armorCast(); break;
      case 'p.bulwark': { const [x, y, z] = ground(16); this.bulwark(x, y, z, p.x, p.z); break; }
      case 'p.storm_pylon': {
        // planted a few steps ahead, so the mast never stands between you and the crosshair
        const hl = Math.hypot(dx, dz) || 1, px = p.x + (dx / hl) * 3, pz = p.z + (dz / hl) * 3;
        const gy = c.groundY(px, pz), py = gy > -50 ? gy : p.y;
        this.startPylon(px, py, pz, true); c.sendPower('py', [px, py, pz]); break;
      }
      case 'p.ball_lightning': { const hl = Math.hypot(dx, dz) || 1; this.startBall(aim.hx + dx, aim.hy, aim.hz + dz, (dx / hl) * 7, (dz / hl) * 7, true); c.sendPower('bl', [aim.hx + dx, aim.hy, aim.hz + dz, (dx / hl) * 7, (dz / hl) * 7]); break; }
      case 'p.updraft': { const [x, y, z] = ground(14); this.startDraft(x, y, z, true); c.sendPower('ud', [x, y, z]); break; }
      case 'p.slipstream': this.slipCast(p.x, p.y, p.z, 9); c.sendPower('ss', [p.x, p.y, p.z, 9]); break;
    }
  }

  // ------------------------------------------------------------------ Fire

  private startWard(x: number, y: number, z: number, mine: boolean): void {
    const w = this.wards.find((q) => !q.on) ?? this.wards[0];
    w.on = true; w.mine = mine; w.x = x; w.y = y; w.z = z; w.t = 8; w.fire = 0.5;
    w.g.position.set(x, y - 1.3, z); w.g.visible = true;
    const c = this.c;
    c.vfx.burst(x, y + 0.1, z, 2.4, FIRE_GLOW.map((v) => v * 0.5) as [number, number, number], 0.35, true);
    for (let i = 0; i < 10; i++) { const a = rnd() * 6.28; c.vfx.rocks.add(x, y + 0.2, z, Math.cos(a) * 3, 3 + rnd() * 3, Math.sin(a) * 3, 1, 0.06 + rnd() * 0.08, 22); }
  }
  private tickWards(dt: number): void {
    const c = this.c;
    for (const w of this.wards) {
      if (!w.on) continue;
      w.t -= dt;
      // rises out of the ground, sinks back at the end
      const up = Math.min(1, (8 - w.t) / 0.25), down = Math.min(1, w.t / 0.4);
      w.g.position.y = w.y - 1.3 * (1 - Math.min(up, down));
      const fl = 1 + Math.sin(this.clock * 17 + w.x) * 0.08 + Math.sin(this.clock * 9.3) * 0.06;
      w.flame.scale.set(0.42 * fl, 0.62 * (2 - fl), 0.42 * fl);
      const top = w.g.position.y + 1.6;
      if (rnd() < dt * 26) c.vfx.flames.add(w.x + (rnd() - 0.5) * 0.4, top, w.z + (rnd() - 0.5) * 0.4, (rnd() - 0.5) * 0.8, 1.5 + rnd() * 1.5, (rnd() - 0.5) * 0.8, 0.45, 0.16 + rnd() * 0.1, -3, 2, 2);
      if (rnd() < dt * 4) c.vfx.smoke.add(w.x, top + 0.8, w.z, (rnd() - 0.5) * 0.5, 1.2, (rnd() - 0.5) * 0.5, 1.4, 0.25, -0.6, 1, 2);
      if (w.t <= 0) { w.on = false; w.g.visible = false; continue; }
      if (!w.mine || (w.fire -= dt) > 0) continue;
      w.fire = 0.6;
      let best: { x: number; y: number; z: number; h: number } | null = null, bd = 14 * 14;
      for (const o of c.foes.targets()) { const d2 = (o.x - w.x) ** 2 + (o.z - w.z) ** 2; if (d2 < bd && Math.abs(o.y - w.y) < 6) { bd = d2; best = o; } }
      if (!best) continue;
      const a = this.aim;
      a.hx = w.x; a.hy = top + 0.3; a.hz = w.z; a.ax = best.x; a.ay = best.y + best.h * 0.6; a.az = best.z;
      c.shoot(a, { el: El.Fire, speed: 30, dmg: 14, scale: 1.3, radius: 0.32, splash: 1.2, knock: 2, pierce: false, life: 1 });
    }
  }

  private startSun(x: number, y: number, z: number, vx: number, vy: number, vz: number, mine: boolean): void {
    const s = this.suns.find((q) => !q.on) ?? this.suns[0];
    s.on = true; s.mine = mine; s.x = x; s.y = y; s.z = z; s.vx = vx; s.vy = vy; s.vz = vz; s.t = 0;
    s.mesh.position.set(x, y, z); s.mesh.scale.setScalar(0.3); s.mesh.visible = true;
  }
  private tickSuns(dt: number): void {
    const c = this.c;
    for (const s of this.suns) {
      if (!s.on) continue;
      s.t += dt;
      s.vy -= 5 * dt;
      s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt;
      const k = Math.min(1, s.t / 0.25), pulse = 1 + Math.sin(this.clock * 20) * 0.06;
      s.mesh.position.set(s.x, s.y, s.z);
      s.mesh.scale.setScalar((0.3 + 0.75 * k) * pulse);
      s.mesh.rotation.y += dt * 3;
      // a trail of flame and embers (thin while it is still close to you)
      const near = s.t < 0.3 ? 0.35 : 1;
      if (rnd() < near) c.vfx.flames.add(s.x + (rnd() - 0.5) * 0.5, s.y + (rnd() - 0.5) * 0.5, s.z + (rnd() - 0.5) * 0.5, -s.vx * 0.1, 1 + rnd(), -s.vz * 0.1, 0.35, (0.16 + rnd() * 0.12) * near, -2, 2, 1.4);
      if (s.t > 0.3 && rnd() < 0.2) c.vfx.smoke.add(s.x, s.y, s.z, -s.vx * 0.1, 1, -s.vz * 0.1, 1.1, 0.3, -0.5, 1.2, 1.8);
      const g = c.groundY(s.x, s.z);
      let hit = g > -50 && s.y < g + 0.5;
      if (g < -50 && s.t > 2.5) hit = true;
      if (s.mine && !hit) for (const o of c.foes.targets()) if ((o.x - s.x) ** 2 + (o.z - s.z) ** 2 < (o.r + 0.9) ** 2 && s.y > o.y - 0.5 && s.y < o.y + o.h + 0.8) { hit = true; break; }
      if (!hit && s.t < 3) continue;
      if (s.mine) {
        const y = g > -50 ? Math.max(g, Math.min(s.y, g + 2)) : s.y;
        this.sunBoom(s.x, y, s.z);
        c.sendPower('sfx', [s.x, y, s.z]);
        c.area(s.x, s.z, 5 * c.stats.size, 60, 9, y, 5);
        if (g > -50) c.zone('fire', s.x, s.z, 3.2 * c.stats.size, 4, g);
        c.vfx.shake = Math.max(c.vfx.shake, 0.35);
        s.on = false; s.mesh.visible = false;
      } else if (s.t > 3.5) { s.on = false; s.mesh.visible = false; }
    }
  }
  private sunBoom(x: number, y: number, z: number): void {
    const c = this.c;
    c.vfx.impact(El.Fire, x, y + 0.3, z, 3.5, 1.4);
    c.vfx.burst(x, y + 0.1, z, 6, FIRE_GLOW.map((v) => v * 0.5) as [number, number, number], 0.45, true);
    for (let i = 0; i < 26; i++) { const a = rnd() * 6.28, k = 3 + rnd() * 6; c.vfx.flames.add(x, y + 0.4, z, Math.cos(a) * k, 2 + rnd() * 5, Math.sin(a) * k, 0.6 + rnd() * 0.3, 0.35 + rnd() * 0.3, -3, 2.5, 2.2); }
    for (let i = 0; i < 6; i++) c.vfx.smoke.add(x + (rnd() - 0.5) * 2, y + 1, z + (rnd() - 0.5) * 2, (rnd() - 0.5) * 2, 2 + rnd() * 2, (rnd() - 0.5) * 2, 1.8, 0.6, -1, 1.2, 2.5);
    for (const s of this.suns) if (s.on && !s.mine && (s.x - x) ** 2 + (s.z - z) ** 2 < 16) { s.on = false; s.mesh.visible = false; }
  }

  // ------------------------------------------------------------------ Water

  /** Bubble Shell: everyone within r of (x, z) gets a shell; each screen applies it to its own hero. */
  private shellCast(x: number, y: number, z: number, r: number): void {
    const c = this.c, p = c.body.pos;
    // a ring of water rolling outward along the ground (never a splash on the caster: it would fill their view)
    c.vfx.burst(x, y + 0.2, z, r, WATER_GLOW.map((v) => v * 0.45) as [number, number, number], 0.5, true);
    for (let i = 0; i < 18; i++) { const a = (i / 18) * 6.28; c.vfx.drops.add(x + Math.cos(a) * 1.8, y + 0.25, z + Math.sin(a) * 1.8, Math.cos(a) * r * 0.8, 1.2 + rnd(), Math.sin(a) * r * 0.8, 0.5, 0.04, 10); }
    if ((p.x - x) ** 2 + (p.z - z) ** 2 < r * r && Math.abs(p.y - y) < 5 && this.shieldKind !== AURA.armor) {
      this.shield = 30; this.shieldT = 5; this.shieldKind = AURA.shell;
    }
  }

  private startBubble(x: number, y: number, z: number, vx: number, vy: number, vz: number, mine: boolean): void {
    const b = this.bubbles.find((q) => !q.on) ?? this.bubbles[0];
    b.on = true; b.mine = mine; b.x = x; b.y = y; b.z = z; b.vx = vx; b.vy = vy; b.vz = vz; b.t = 0;
    b.mesh.position.set(x, y, z); b.mesh.visible = true;
  }
  private tickBubbles(dt: number): void {
    const c = this.c;
    for (const b of this.bubbles) {
      if (!b.on) continue;
      b.t += dt;
      b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt;
      b.mesh.position.set(b.x, b.y + Math.sin(b.t * 18) * 0.05, b.z);
      b.mesh.scale.set(1 + Math.sin(b.t * 20) * 0.08, 1 - Math.sin(b.t * 20) * 0.08, 1);
      if (rnd() < 0.5) c.vfx.drops.add(b.x, b.y, b.z, -b.vx * 0.1 + (rnd() - 0.5), rnd(), -b.vz * 0.1 + (rnd() - 0.5), 0.4, 0.05, 10);
      const g = c.groundY(b.x, b.z);
      let end = b.t > 1.1 || (g > -50 && b.y < g + 0.3);
      if (b.mine && !end) {
        for (const o of c.foes.targets()) {
          if ((o.x - b.x) ** 2 + (o.z - b.z) ** 2 > (o.r + 0.6) ** 2 || b.y < o.y - 0.4 || b.y > o.y + o.h + 0.6) continue;
          this.startPrison(o.id, true);
          c.sendPower('tp', [o.id]);
          end = true;
          break;
        }
      }
      if (end) { b.on = false; b.mesh.visible = false; c.vfx.impact(El.Water, b.x, b.y, b.z, 0.8); if (b.mine) c.sendPower('tbx', [b.x, b.y, b.z]); }
    }
  }
  private startPrison(id: number, mine: boolean): void {
    const pr = this.prisons.find((q) => !q.on) ?? this.prisons[0];
    pr.on = true; pr.id = id; pr.t = 3; pr.tick = 0; pr.mine = mine; pr.mesh.visible = false;
  }
  private tickPrisons(dt: number): void {
    const c = this.c;
    for (const pr of this.prisons) {
      if (!pr.on) continue;
      pr.t -= dt;
      let o: { id: number; x: number; y: number; z: number; r: number; h: number } | null = null;
      for (const q of c.foes.targets()) if (q.id === pr.id) { o = q; break; }
      if (!o || pr.t <= 0) {
        pr.on = false; pr.mesh.visible = false;
        if (pr.mesh.userData.shown) c.vfx.impact(El.Water, pr.x, pr.y, pr.z, 2.2);
        pr.mesh.userData.shown = false;
        continue;
      }
      pr.x = o.x; pr.y = o.y + o.h * 0.55; pr.z = o.z;
      const s = Math.max(o.r * 1.6, o.h * 0.75) * (1 + Math.sin(this.clock * 6 + pr.id) * 0.04);
      pr.mesh.position.set(pr.x, pr.y, pr.z); pr.mesh.scale.setScalar(s); pr.mesh.visible = true; pr.mesh.userData.shown = true;
      pr.mesh.rotation.y += dt * 0.8;
      if (rnd() < dt * 10) c.vfx.drops.add(pr.x + (rnd() - 0.5) * s, pr.y - s * 0.8, pr.z + (rnd() - 0.5) * s, 0, -1, 0, 0.6, 0.05, 12);
      if (pr.mine && (pr.tick -= dt) <= 0) { pr.tick = 0.5; c.dealt(o.id, 6, 0, o.x, o.z, o.x, o.y + o.h, o.z, 4.5); }
    }
  }

  // ------------------------------------------------------------------ Earth

  private armorCast(): void {
    const c = this.c, p = c.body.pos;
    this.armorT = 6; this.shield = 45; this.shieldT = 6; this.shieldKind = AURA.armor;
    this.shardsFx(p.x, p.y + 1, p.z, 14);
    c.vfx.burst(p.x, p.y + 0.1, p.z, 2.6, EARTH_GLOW.map((v) => v * 0.5) as [number, number, number], 0.3, true);
    c.sendPower('ar', [p.x, p.y + 1, p.z]);
  }
  private shardsFx(x: number, y: number, z: number, n: number): void {
    const c = this.c;
    for (let i = 0; i < n; i++) { const a = rnd() * 6.28, k = 4 + rnd() * 5; c.vfx.rocks.add(x, y, z, Math.cos(a) * k, 1 + rnd() * 4, Math.sin(a) * k, 1, 0.08 + rnd() * 0.12, 22); }
    c.vfx.dust.add(x, y - 0.6, z, 0, 0.4, 0, 0.6, 0.4, -0.2, 2.4, 1.4);
  }
  /** The armor ends: the plates burst outward. */
  private armorBurst(live: boolean): void {
    const c = this.c, p = c.body.pos;
    this.armorT = 0;
    this.shardsFx(p.x, p.y + 1, p.z, 22);
    c.vfx.burst(p.x, p.y + 0.6, p.z, 4, EARTH_GLOW.map((v) => v * 0.5) as [number, number, number], 0.35, true);
    if (live) { c.area(p.x, p.z, 4, 22, 8, p.y, 4); c.sendPower('arb', [p.x, p.y + 1, p.z]); }
  }

  /** Bulwark: five columns in an arc facing the caster, the ground heaving under them. */
  private bulwark(x: number, y: number, z: number, fromX: number, fromZ: number): void {
    const c = this.c;
    let fx = x - fromX, fz = z - fromZ; const fl = Math.hypot(fx, fz) || 1; fx /= fl; fz /= fl;
    const rx = -fz, rz = fx;
    for (let i = -2; i <= 2; i++) {
      const px = x + rx * i * 1.9 - fx * Math.abs(i) * 0.55, pz = z + rz * i * 1.9 - fz * Math.abs(i) * 0.55, gy = c.groundY(px, pz);
      if (gy < -50) continue;
      c.zone('pillar', px, pz, 0.95, 8, gy + 3.4);
    }
    c.area(x, z, 5.5, 20, 6, y, 8);
    this.bulwarkFx(x, y, z, rx, rz);
    c.sendPower('bw', [x, y, z, rx, rz]);
    c.vfx.shake = Math.max(c.vfx.shake, 0.3);
  }
  private bulwarkFx(x: number, y: number, z: number, rx: number, rz: number): void {
    const c = this.c;
    for (let i = 0; i < 28; i++) { const k = (rnd() - 0.5) * 9, a = rnd() * 6.28; c.vfx.rocks.add(x + rx * k, y + 0.3, z + rz * k, Math.cos(a) * 3, 4 + rnd() * 5, Math.sin(a) * 3, 1.3, 0.1 + rnd() * 0.2, 22); }
    for (let i = 0; i < 8; i++) { const k = (rnd() - 0.5) * 9; c.vfx.dust.add(x + rx * k, y + 0.2, z + rz * k, (rnd() - 0.5) * 3, 0.6, (rnd() - 0.5) * 3, 0.9, 0.55 + rnd() * 0.3, -0.3, 2.4, 1.8); }
    c.vfx.burst(x, y + 0.1, z, 6, EARTH_GLOW.map((v) => v * 0.5) as [number, number, number], 0.4, true);
  }

  // ------------------------------------------------------------------ Lightning

  private startPylon(x: number, y: number, z: number, mine: boolean): void {
    const py = this.pylons.find((q) => !q.on) ?? this.pylons[0];
    py.on = true; py.mine = mine; py.x = x; py.y = y; py.z = z; py.t = 8; py.tick = 0; py.arc = 0;
    py.g.position.set(x, y, z); py.g.visible = true;
    const c = this.c;
    c.vfx.bolt(x, y + 14, z, x, y + 2.7, z, 0.14);
    c.vfx.burst(x, y + 0.1, z, 3, SHOCK_GLOW.map((v) => v * 0.5) as [number, number, number], 0.35, true);
    c.vfx.sparksAt(x, y + 2.7, z, El.Lightning, 14, 6);
  }
  private tickPylons(dt: number): void {
    const c = this.c;
    for (const py of this.pylons) {
      if (!py.on) continue;
      py.t -= dt;
      if (py.t <= 0) { py.on = false; py.g.visible = false; c.vfx.sparksAt(py.x, py.y + 2.7, py.z, El.Lightning, 10, 5); continue; }
      const hx = py.x, hy = py.y + 2.7, hz = py.z;
      if (rnd() < dt * 8) c.vfx.sparksAt(hx, hy, hz, El.Lightning, 2, 3, 0.06);
      // links to every hero within 14 m (me and teammates, as this screen knows them)
      const me = c.body.pos, allies = this.allies();
      const drawLinks = (py.arc -= dt) <= 0;
      if (drawLinks) py.arc = 0.09;
      const shock = py.mine && (py.tick -= dt) <= 0;
      if (shock) py.tick = 0.4;
      for (let k = -1; k < allies.length; k++) {
        const a = k < 0 ? me : allies[k];
        if ((a.x - hx) ** 2 + (a.z - hz) ** 2 > 14 * 14) continue;
        if (drawLinks) c.vfx.bolt(hx, hy, hz, a.x, a.y + 1.1, a.z, 0.05);
        if (shock) for (const o of c.inLine(hx, hz, a.x, a.z, 1.4)) if (Math.abs(o.y - py.y) < 4) c.dealt(o.id, 12, 0, hx, hz, o.x, o.y + o.h * 0.6, o.z);
      }
    }
  }

  private startBall(x: number, y: number, z: number, vx: number, vz: number, mine: boolean): void {
    const b = this.balls.find((q) => !q.on) ?? this.balls[0];
    b.on = true; b.mine = mine; b.x = x; b.y = y; b.z = z; b.vx = vx; b.vz = vz; b.t = 0; b.tick = 0.15;
    b.mesh.position.set(x, y, z); b.mesh.visible = true;
  }
  private tickBalls(dt: number): void {
    const c = this.c;
    for (const b of this.balls) {
      if (!b.on) continue;
      b.t += dt;
      b.x += b.vx * dt; b.z += b.vz * dt;
      const g = c.groundY(b.x, b.z);
      if (g > -50) b.y += (g + 1.4 - b.y) * Math.min(1, dt * 3);
      const s = 1 + Math.sin(this.clock * 31) * 0.12 + Math.sin(this.clock * 13) * 0.08;
      b.mesh.position.set(b.x, b.y, b.z); b.mesh.scale.setScalar(s); b.mesh.rotation.set(this.clock * 5, this.clock * 7, 0);
      // little arcs crawling over it
      if (rnd() < dt * 14) { const a = rnd() * 6.28, u = rnd() * 2 - 1; c.vfx.bolt(b.x, b.y, b.z, b.x + Math.cos(a) * 1.1, b.y + u, b.z + Math.sin(a) * 1.1, 0.035); }
      if ((b.tick -= dt) <= 0) {
        b.tick = 0.3;
        let n = 0;
        for (const o of c.foes.targets()) {
          if ((o.x - b.x) ** 2 + (o.z - b.z) ** 2 > 25 || Math.abs(o.y - b.y) > 4) continue;
          c.vfx.bolt(b.x, b.y, b.z, o.x, o.y + o.h * 0.6, o.z, 0.07);
          if (b.mine) c.dealt(o.id, 10, 0.5, b.x, b.z, o.x, o.y + o.h * 0.6, o.z);
          if (++n >= 2) break;
        }
      }
      if (b.t > 4 || g < -50) { b.on = false; b.mesh.visible = false; c.vfx.burst(b.x, b.y, b.z, 2.2, SHOCK_GLOW.map((v) => v * 0.5) as [number, number, number], 0.3); c.vfx.sparksAt(b.x, b.y, b.z, El.Lightning, 16, 7); }
    }
  }

  // ------------------------------------------------------------------ Air

  private startDraft(x: number, y: number, z: number, mine: boolean): void {
    const d = this.drafts.find((q) => !q.on) ?? this.drafts[0];
    d.on = true; d.mine = mine; d.x = x; d.y = y; d.z = z; d.t = 6; d.tick = 0;
    d.mesh.position.set(x, y, z); d.mesh.visible = true;
    this.c.vfx.burst(x, y + 0.1, z, 4, AIR_GLOW.map((v) => v * 0.4) as [number, number, number], 0.4, true);
  }
  private tickDrafts(dt: number): void {
    const c = this.c, b = c.body;
    for (const d of this.drafts) {
      if (!d.on) continue;
      d.t -= dt;
      const grow = Math.min(1, (6 - d.t) / 0.3) * Math.min(1, d.t / 0.4);
      d.mesh.scale.set(grow, Math.max(0.05, grow), grow);
      d.mesh.rotation.y += dt * 2.2;
      if (d.t <= 0) { d.on = false; d.mesh.visible = false; continue; }
      // streaks and dust spiralling up the column
      for (let i = 0; i < 2; i++) { const a = rnd() * 6.28, r = rnd() * 2.6; c.vfx.gusts.add(d.x + Math.cos(a) * r, d.y + 0.3 + rnd() * 2, d.z + Math.sin(a) * r, -Math.sin(a) * 2, 7 + rnd() * 4, Math.cos(a) * 2, 0.7, 0.25 + rnd() * 0.2, 0, 1, 1.5); }
      if (rnd() < dt * 6) c.vfx.dust.add(d.x + (rnd() - 0.5) * 4, d.y + 0.2, d.z + (rnd() - 0.5) * 4, 0, 2, 0, 0.8, 0.3, -2, 1.5, 1.4);
      // my hero inside: float up (strong lift, then it holds you near the top)
      const inside = (b.pos.x - d.x) ** 2 + (b.pos.z - d.z) ** 2 < 2.8 * 2.8 && b.pos.y > d.y - 1 && b.pos.y < d.y + 10;
      if (inside) {
        const h = b.pos.y - d.y, want = h < 7 ? 8 : 1;
        if (b.vel.y < want) { b.vel.y = Math.min(want, b.vel.y + 30 * dt); b.grounded = false; }
      }
      if (d.mine && (d.tick -= dt) <= 0) {
        d.tick = 0.6;
        for (const o of c.foes.targets()) if ((o.x - d.x) ** 2 + (o.z - d.z) ** 2 < (2.8 + o.r) ** 2 && Math.abs(o.y - d.y) < 8) c.dealt(o.id, 5, 0, d.x, d.z, o.x, o.y + o.h, o.z, 7);
      }
    }
  }

  private slipCast(x: number, y: number, z: number, r: number): void {
    const c = this.c, p = c.body.pos;
    for (let i = 0; i < 24; i++) { const a = (i / 24) * 6.28; c.vfx.gusts.add(x, y + 0.6, z, Math.cos(a) * r * 1.4, 0.5, Math.sin(a) * r * 1.4, 0.5, 0.35, 0, 2, 2); }
    c.vfx.burst(x, y + 0.1, z, r, AIR_GLOW.map((v) => v * 0.35) as [number, number, number], 0.45, true);
    if ((p.x - x) ** 2 + (p.z - z) ** 2 < r * r && Math.abs(p.y - y) < 6) { this.slipT = 6; }
  }

  // ------------------------------------------------------------------ auras on heroes

  /** Draw what hangs on one hero (mine, or a teammate from their state bits). */
  private drawAura(x: number, y: number, z: number, bits: number, mine: boolean): void {
    const i = this.auraUsed++;
    if (i >= AURA_SLOTS) return;
    const sh = this.shells[i];
    sh.visible = (bits & AURA.shell) !== 0 && !(mine && this.firstPerson);
    if (sh.visible) { const w = 1 + Math.sin(this.clock * 5 + i) * 0.03; sh.position.set(x, y + 1.05, z); sh.scale.set(w, 1.02 / w, w); }
    if ((bits & AURA.armor) && !(mine && this.firstPerson)) {
      for (let k = 0; k < ARMOR_PLATES; k++) {
        const a = (k / ARMOR_PLATES) * 6.28 + this.clock * 0.9, hgt = 0.45 + (k % 3) * 0.48;
        this._p.set(x + Math.cos(a) * 0.62, y + hgt, z + Math.sin(a) * 0.62);
        this._q.setFromEuler(this._e.set(0.3 * Math.sin(k), -a + Math.PI / 2, 0));
        this.plates.setMatrixAt(this.plateCount++, this._m.compose(this._p, this._q, this._s.setScalar(1)));
      }
    }
    if ((bits & AURA.slip) && rnd() < 0.5) {
      const c = this.c, a = rnd() * 6.28;
      c.vfx.gusts.add(x + Math.cos(a) * 0.7, y + 0.3 + rnd() * 1.4, z + Math.sin(a) * 0.7, -Math.sin(a) * 3, 0.5, Math.cos(a) * 3, 0.35, 0.18, 0, 2, 1.5);
    }
  }
  /** A teammate's hero with these aura bits (called by the game for each teammate, every frame). */
  remoteAura(x: number, y: number, z: number, bits: number): void { if (bits) this.drawAura(x, y, z, bits, false); }

  // ------------------------------------------------------------------ frame

  /** Every frame: my F press, my buffs, and every power in the world (mine and teammates'). */
  update(dt: number, fDown: boolean, aim: Aim): void {
    this.clock += dt;
    this.cd = Math.max(0, this.cd - dt);
    if (fDown && this.cd <= 0 && this.id) this.cast(aim);
    if (this.shieldT > 0 && (this.shieldT -= dt) <= 0) this.breakShield();
    if (this.armorT > 0 && (this.armorT -= dt) <= 0) this.armorBurst(true);
    this.thornT -= dt;
    if (this.slipT > 0) this.slipT -= dt;
    this.tickWards(dt); this.tickSuns(dt); this.tickBubbles(dt); this.tickPrisons(dt);
    this.tickPylons(dt); this.tickBalls(dt); this.tickDrafts(dt);
  }

  /** Before the game draws auras this frame (mine first, teammates after via remoteAura). */
  beginAuras(): void {
    this.auraUsed = 0; this.plateCount = 0;
    const p = this.c.body.pos;
    this.drawAura(p.x, p.y, p.z, this.auraBits(), true);
  }
  endAuras(): void {
    for (let i = this.auraUsed; i < AURA_SLOTS; i++) this.shells[i].visible = false;
    this.plates.count = this.plateCount;
    this.plates.instanceMatrix.needsUpdate = true;
  }

  /** A teammate's power: draw it here (and apply team buffs to my hero). */
  remote(t: string, d: number[]): void {
    if (t === 'fw') this.startWard(d[0], d[1], d[2], false);
    else if (t === 'sf') this.startSun(d[0], d[1], d[2], d[3], d[4], d[5], false);
    else if (t === 'sfx') this.sunBoom(d[0], d[1], d[2]);
    else if (t === 'bs') this.shellCast(d[0], d[1], d[2], d[3]);
    else if (t === 'tb') this.startBubble(d[0], d[1], d[2], d[3], d[4], d[5], false);
    else if (t === 'tbx') { for (const b of this.bubbles) if (b.on && !b.mine) { b.on = false; b.mesh.visible = false; } this.c.vfx.impact(El.Water, d[0], d[1], d[2], 0.8); }
    else if (t === 'tp') this.startPrison(d[0], false);
    else if (t === 'ar' || t === 'arx') this.shardsFx(d[0], d[1], d[2], t === 'ar' ? 14 : 10);
    else if (t === 'arb') this.shardsFx(d[0], d[1], d[2], 22);
    else if (t === 'bw') this.bulwarkFx(d[0], d[1], d[2], d[3], d[4]);
    else if (t === 'py') this.startPylon(d[0], d[1], d[2], false);
    else if (t === 'bl') this.startBall(d[0], d[1], d[2], d[3], d[4], false);
    else if (t === 'ud') this.startDraft(d[0], d[1], d[2], false);
    else if (t === 'ss') this.slipCast(d[0], d[1], d[2], d[3]);
  }

  /** Clear everything (new run). */
  reset(): void {
    this.cd = 0; this.shield = 0; this.shieldT = 0; this.shieldKind = 0; this.armorT = 0; this.slipT = 0;
    for (const w of this.wards) { w.on = false; w.g.visible = false; }
    for (const s of this.suns) { s.on = false; s.mesh.visible = false; }
    for (const b of this.bubbles) { b.on = false; b.mesh.visible = false; }
    for (const p of this.prisons) { p.on = false; p.mesh.visible = false; }
    for (const p of this.pylons) { p.on = false; p.g.visible = false; }
    for (const b of this.balls) { b.on = false; b.mesh.visible = false; }
    for (const d of this.drafts) { d.on = false; d.mesh.visible = false; }
  }
}
