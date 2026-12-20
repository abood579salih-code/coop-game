import * as THREE from 'three/webgpu';
import { settings } from '../settings';
import { float, interleavedGradientNoise, positionView, screenCoordinate, smoothstep, uniform, vec3 } from 'three/tsl';
import { El, INFO } from './elements';
import { Juice } from './juice';
import { electricMaterial, fxCamera, puffSpriteMaterial, flameMaterial, nearAt, nearFade, puffMaterial, stoneMaterial, waterMaterial, windMaterial } from './materials';

/**
 * Pooled visual effects: projectiles, bursts, bolts, spires, sparks and floating numbers.
 * Everything is allocated once; nothing is created during a fight.
 */

const PROJ_MAX = 192;
const SPARK_MAX = 600;
const BURST_MAX = 48;
const BOLT_MAX = 96;

export interface Proj {
  el: El; x: number; y: number; z: number; vx: number; vy: number; vz: number; life: number;
  dmg: number; r: number; splash: number; pierce: boolean; mine: boolean; hit: Set<number>; scale: number; grav: number; knock: number;
  up: number; spear?: boolean;
  /** Seconds since launch (squash and stretch). Set by addProj. */
  age?: number;
  /** Crit weight of a direct hit (0 = this projectile can't crit; see hitboxes.ts critMul). */
  crit?: number;
}

interface Burst { mesh: THREE.Mesh; op: ReturnType<typeof uniform>; t: number; dur: number; r0: number; r1: number; ring: boolean }
interface Spark { x: number; y: number; z: number; vx: number; vy: number; vz: number; life: number; max: number; c: THREE.Color; s: number }
const sparkFree: Spark[] = [];
interface Bolt { mesh: THREE.Mesh; t: number }


interface Part { x: number; y: number; z: number; vx: number; vy: number; vz: number; life: number; max: number; s: number; grav: number; drag: number; grow: number; rx: number; ry: number }

/** One pooled instanced particle type (drops, rock chunks, smoke...). Particle records are recycled: no garbage per frame. */
class Particles {
  list: Part[] = [];
  private free: Part[] = [];
  private evict = 0;
  mesh: THREE.InstancedMesh;
  private data: THREE.InstancedBufferAttribute | null = null;
  /** Camera for 'sprite' mode (camera-facing puffs). */
  cam: THREE.Camera | null = null;
  constructor(scene: THREE.Scene, geo: THREE.BufferGeometry, mat: THREE.Material, private max: number, private mode: 'stretch' | 'spin' | 'none' | 'sprite' = 'none', shadow = false) {
    if (mode === 'sprite') {
      // per-instance age (0..1) and seed, read by puffSpriteMaterial
      this.data = new THREE.InstancedBufferAttribute(new Float32Array(max * 2), 2);
      this.data.setUsage(THREE.DynamicDrawUsage);
      geo.setAttribute('iData', this.data);
    }
    this.mesh = new THREE.InstancedMesh(geo, mat, max);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.castShadow = shadow;
    scene.add(this.mesh);
  }
  add(x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, s: number, grav: number, drag = 0, grow = 0): void {
    let p: Part;
    if (this.list.length >= this.max) { p = this.list[this.evict]; this.evict = (this.evict + 1) % this.max; } // full: reuse one in turn
    else { p = this.free.pop() ?? ({} as Part); this.list.push(p); }
    p.x = x; p.y = y; p.z = z; p.vx = vx; p.vy = vy; p.vz = vz; p.life = life; p.max = life; p.s = s; p.grav = grav; p.drag = drag; p.grow = grow;
    p.rx = Math.random() * 6; p.ry = Math.random() * 6;
  }
  update(dt: number, ground: (x: number, z: number) => number): void {
    let n = 0, w = 0;
    const list = this.list;
    for (let i = 0; i < list.length; i++) {
      const p = list[i];
      p.life -= dt;
      p.vy -= p.grav * dt;
      if (p.drag) { const f = Math.exp(-p.drag * dt); p.vx *= f; p.vy *= f; p.vz *= f; }
      p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
      if (p.grav > 0) { const g = ground(p.x, p.z); if (p.y < g + p.s * 0.5) { p.y = g + p.s * 0.5; p.vy *= -0.3; p.vx *= 0.6; p.vz *= 0.6; if (this.mode === 'stretch') p.life = Math.min(p.life, 0.05); } }
      const k = p.life / p.max;
      const size = p.s * (p.grow ? 1 + (1 - k) * p.grow : Math.min(1, k * 3));
      if (this.mode === 'sprite') {
        // camera-facing, slowly turning; grows as it rises and erodes away (the shader eats the edges with age)
        const sz = p.s * (p.grow ? 1 + (1 - k) * p.grow : 1) * (0.55 + 0.45 * Math.min(1, (1 - k) * 8)) * 2.3;
        _q.copy(this.cam!.quaternion).multiply(_qz.setFromAxisAngle(_z, p.rx + (1 - k) * (p.ry - 3) * 0.35));
        _m.compose(_a.set(p.x, p.y, p.z), _q, _b.setScalar(sz));
        const d = this.data!.array as Float32Array;
        d[n * 2] = 1 - k; d[n * 2 + 1] = p.ry / 6;
      } else if (this.mode === 'stretch') {
        const sp = Math.hypot(p.vx, p.vy, p.vz) || 1;
        _q.setFromUnitVectors(_a.set(0, 0, 1), _b.set(p.vx / sp, p.vy / sp, p.vz / sp));
        _m.compose(_a.set(p.x, p.y, p.z), _q, _b.set(size, size, size * Math.min(3, 1 + sp * 0.08)));
      } else {
        if (this.mode === 'spin') { p.rx += dt * 5; p.ry += dt * 4; }
        _q.setFromEuler(_e.set(p.rx, p.ry, 0));
        _m.compose(_a.set(p.x, p.y, p.z), _q, _b.setScalar(size));
      }
      this.mesh.setMatrixAt(n++, _m);
      if (p.life > 0) list[w++] = p; else this.free.push(p);
    }
    list.length = w;
    if (this.evict >= w) this.evict = 0;
    this.mesh.count = n;
    uploadUsed(this.mesh.instanceMatrix, n);
    if (this.data) uploadUsed(this.data, n);
  }
}
const _qz = new THREE.Quaternion(), _z = new THREE.Vector3(0, 0, 1);
/** Upload only the first n instances (nothing when none are drawn). */
function uploadUsed(attr: THREE.BufferAttribute, n: number): void {
  if (n <= 0) return;
  attr.clearUpdateRanges();
  attr.addUpdateRange(0, n * attr.itemSize);
  attr.needsUpdate = true;
}
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _a = new THREE.Vector3(), _b = new THREE.Vector3(), _e = new THREE.Euler();

interface Orb { mesh: THREE.Mesh; x: number; y: number; z: number; r: number; seen: number; t: number }
interface Wave { mesh: THREE.Mesh; x: number; y: number; z: number; dx: number; dz: number; d: number; len: number; w: number }
interface Column { mesh: THREE.Mesh; foam: THREE.Mesh; seen: number }

export class Vfx {
  projs: Proj[] = [];
  private projMesh: Record<El, THREE.InstancedMesh>;
  private sparks: Spark[] = [];
  private sparkEvict = 0;
  private counts = [0, 0, 0, 0, 0];
  private systems!: Particles[];
  private sparkMesh: THREE.InstancedMesh;
  private bursts: Burst[] = [];
  private bolts: Bolt[] = [];
  private spires: { mesh: THREE.Mesh; t: number }[] = [];
  private m = new THREE.Matrix4();
  private q = new THREE.Quaternion();
  private v = new THREE.Vector3();
  private s = new THREE.Vector3();
  private numbers: HTMLDivElement[] = [];
  private numberState: { el: HTMLDivElement; x: number; y: number; z: number; t: number; dur: number }[] = [];
  private tmp = new THREE.Vector3();
  shake = 0;
  /** Game-feel layer: flash, debris, decals, lingering ambience, shake, hit-stop (juice.ts). */
  juice!: Juice;
  ground: (x: number, z: number) => number = () => 0;
  drops!: Particles; rocks!: Particles; dust!: Particles; smoke!: Particles; flames!: Particles; foam!: Particles; gusts!: Particles;
  private orbs = new Map<number, Orb>();
  private waves: Wave[] = [];
  private columns = new Map<string, Column>();
  /** Ground zones to give a living look (steam vents up, fire smokes). game.ts points this at zones.list. */
  zoneSource: () => readonly { k: string; x: number; y: number; z: number; r: number }[] = () => [];
  private waterRings: { mesh: THREE.Mesh; t: number; dur: number; r: number }[] = [];
  private waterMat!: THREE.Material;
  private colMat!: THREE.Material;

  constructor(private scene: THREE.Scene, private camera: THREE.Camera, private ui: HTMLElement) {
    const geos: Record<El, THREE.BufferGeometry> = {
      [El.Fire]: new THREE.SphereGeometry(1, 12, 10),
      [El.Water]: new THREE.IcosahedronGeometry(1, 3),
      [El.Earth]: new THREE.DodecahedronGeometry(1, 0),
      [El.Lightning]: new THREE.OctahedronGeometry(1, 0),
      [El.Air]: new THREE.TorusGeometry(1, 0.18, 4, 16, Math.PI).rotateX(Math.PI / 2),
    };
    this.projMesh = {} as Record<El, THREE.InstancedMesh>;
    for (const el of [El.Fire, El.Water, El.Earth, El.Lightning, El.Air]) {
      const g = INFO[el].glow;
      let mat: THREE.Material;
      if (el === El.Earth) mat = stoneMaterial(0x7a5a3e, 0xb08a60);
      else if (el === El.Water) mat = waterMaterial({ opacity: 0.92, flow: 2.5, scale: 1.6, foam: 0.7 });
      else if (el === El.Fire) mat = flameMaterial();
      else if (el === El.Air) mat = windMaterial();
      else if (el === El.Lightning) mat = electricMaterial();
      else { const m = new THREE.MeshBasicNodeMaterial(); m.colorNode = vec3(...g); mat = m; }
      const im = new THREE.InstancedMesh(geos[el], mat, PROJ_MAX);
      im.count = 0; im.frustumCulled = false; im.castShadow = el === El.Earth;
      scene.add(im);
      this.projMesh[el] = im;
    }

    const sparkMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    this.sparkMesh = new THREE.InstancedMesh(new THREE.OctahedronGeometry(1, 0), sparkMat, SPARK_MAX);
    this.sparkMesh.count = 0; this.sparkMesh.frustumCulled = false;
    this.sparkMesh.setColorAt(0, new THREE.Color());
    scene.add(this.sparkMesh);

    const sphere = new THREE.IcosahedronGeometry(1, 3);
    const ring = new THREE.RingGeometry(0.8, 1, 64); ring.rotateX(-Math.PI / 2);
    for (let i = 0; i < BURST_MAX; i++) {
      const op = uniform(0);
      const mat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
      const col = uniform(new THREE.Color(1, 1, 1));
      mat.colorNode = col;
      mat.opacityNode = float(op).mul(nearFade);
      const isRing = i % 2 === 1;
      const mesh = new THREE.Mesh(isRing ? ring : sphere, mat);
      mesh.visible = false;
      mesh.userData.col = col;
      scene.add(mesh);
      this.bursts.push({ mesh, op, t: 1, dur: 1, r0: 0, r1: 1, ring: isRing });
    }

    const boltGeo = new THREE.BoxGeometry(1, 1, 1); boltGeo.translate(0, 0, 0.5);
    for (let i = 0; i < BOLT_MAX; i++) {
      const mat = new THREE.MeshBasicNodeMaterial();
      mat.colorNode = vec3(...INFO[El.Lightning].glow).mul(1.6);
      const mesh = new THREE.Mesh(boltGeo, mat);
      mesh.visible = false;
      scene.add(mesh);
      this.bolts.push({ mesh, t: 0 });
    }

    const spireGeo = new THREE.ConeGeometry(1, 1, 6); spireGeo.translate(0, 0.5, 0);
    const spireMat = new THREE.MeshStandardNodeMaterial({ color: 0x8a6a45, roughness: 0.95, flatShading: true });
    for (let i = 0; i < 6; i++) {
      const mesh = new THREE.Mesh(spireGeo, spireMat);
      mesh.visible = false; mesh.castShadow = true;
      scene.add(mesh);
      this.spires.push({ mesh, t: 9 });
    }

    this.initElemental(scene);
    this.juice = new Juice(scene, camera, this);
    fxCamera.cam = camera;

    for (let i = 0; i < 48; i++) {
      const d = document.createElement('div');
      d.className = 'dmg';
      d.style.display = 'none';
      ui.append(d);
      this.numbers.push(d);
    }
  }

  addProj(p: Omit<Proj, 'hit'>): void {
    if (this.projs.length >= PROJ_MAX) this.projs.shift();
    this.projs.push({ ...p, hit: new Set(), age: 0 });
    // release burst at the hand
    this.juice.cast(p.el, p.x, p.y, p.z, p.vx, p.vy, p.vz, Math.min(1.6, 0.6 + p.scale * 0.4));
  }

  sparksAt(x: number, y: number, z: number, el: El, n: number, speed = 6, size = 0.08): void {
    const g = INFO[el].glow;
    for (let i = 0; i < n; i++) {
      let sk: Spark;
      if (this.sparks.length >= SPARK_MAX) { sk = this.sparks[this.sparkEvict]; this.sparkEvict = (this.sparkEvict + 1) % SPARK_MAX; }
      else { sk = sparkFree.pop() ?? { x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, life: 0, max: 0, c: new THREE.Color(), s: 0 }; this.sparks.push(sk); }
      const a = Math.random() * Math.PI * 2, u = Math.random() * 2 - 1, sp = speed * (0.4 + Math.random() * 0.8);
      const k = Math.sqrt(1 - u * u);
      const life = 0.35 + Math.random() * 0.45;
      sk.x = x; sk.y = y; sk.z = z; sk.vx = Math.cos(a) * k * sp; sk.vy = Math.abs(u) * sp + 2; sk.vz = Math.sin(a) * k * sp;
      sk.life = life; sk.max = life; sk.c.setRGB(g[0] * 0.55, g[1] * 0.55, g[2] * 0.55); sk.s = Math.min(0.12, size) * (0.6 + Math.random());
    }
  }

  burst(x: number, y: number, z: number, r: number, rgb: [number, number, number], dur = 0.45, ring = false): void {
    const b = this.bursts.find((q) => q.ring === ring && q.t >= q.dur);
    if (!b) return;
    b.t = 0; b.dur = dur; b.r0 = r * 0.2; b.r1 = r;
    b.mesh.position.set(x, y, z);
    (b.mesh.userData.col as { value: THREE.Color }).value.setRGB(rgb[0], rgb[1], rgb[2]);
    b.mesh.visible = true;
  }

  /** A jagged bolt between two points. */
  bolt(ax: number, ay: number, az: number, bx: number, by: number, bz: number, width = 0.07): void {
    const segs = 6;
    let px = ax, py = ay, pz = az;
    const len = Math.hypot(bx - ax, by - ay, bz - az);
    for (let i = 1; i <= segs; i++) {
      const t = i / segs, j = i === segs ? 0 : len * 0.06;
      const nx = ax + (bx - ax) * t + (Math.random() - 0.5) * j;
      const ny = ay + (by - ay) * t + (Math.random() - 0.5) * j;
      const nz = az + (bz - az) * t + (Math.random() - 0.5) * j;
      const b = this.bolts.find((q) => q.t <= 0);
      if (!b) return;
      b.t = 0.11;
      const d = Math.hypot(nx - px, ny - py, nz - pz);
      b.mesh.position.set(px, py, pz);
      b.mesh.lookAt(nx, ny, nz);
      b.mesh.scale.set(width, width, d);
      b.mesh.visible = true;
      px = nx; py = ny; pz = nz;
    }
  }

  spire(x: number, y: number, z: number, r: number): void {
    const s = this.spires.find((q) => q.t > 1.6) ?? this.spires[0];
    s.t = 0;
    s.mesh.position.set(x, y, z);
    s.mesh.rotation.y = Math.random() * 6;
    s.mesh.userData.r = r;
    s.mesh.visible = true;
  }

  number(x: number, y: number, z: number, text: string, color: string, big = false): void {
    if (!settings.numbers) return;
    const el = this.numbers.find((d) => d.style.display === 'none');
    if (!el) return;
    el.textContent = text;
    el.style.textShadow = '';
    el.style.fontWeight = '';
    el.style.color = color;
    el.style.fontSize = big ? '26px' : '16px';
    el.style.display = 'block';
    this.numberState.push({ el, x: x + (Math.random() - 0.5) * 0.6, y, z: z + (Math.random() - 0.5) * 0.6, t: 0, dur: big ? 1.3 : 0.7 });
  }

  /**
   * A critical hit: a bigger gold number with its weak point named above it (HEADSHOT, CORE...), held a little
   * longer and rising less, so it reads apart from the stream of normal numbers.
   */
  critNumber(x: number, y: number, z: number, dmg: number, label: string): void {
    if (!settings.numbers) return;
    const el = this.numbers.find((d) => d.style.display === 'none');
    if (!el) return;
    el.textContent = '';
    const tag = document.createElement('span');
    tag.textContent = label;
    tag.style.cssText = 'display:block;font-size:11px;letter-spacing:.18em;color:#fff3c4;font-weight:800';
    el.append(tag, String(dmg));
    el.style.color = '#ffd23a';
    el.style.fontSize = '25px';
    el.style.fontWeight = '900';
    el.style.textShadow = '0 0 8px rgba(255,150,20,.9), 0 2px 2px #000';
    el.style.display = 'block';
    this.numberState.push({ el, x: x + (Math.random() - 0.5) * 0.3, y: y + 0.2, z: z + (Math.random() - 0.5) * 0.3, t: 0, dur: 0.95 });
  }

  private initElemental(scene: THREE.Scene): void {
    this.waterMat = waterMaterial({ opacity: 0.9, flow: 2.2, scale: 1.3, foam: 0.8 });
    this.colMat = waterMaterial({ opacity: 0.88, flow: 3.5, scale: 1.1, foam: 1 });
    const rockGeo = new THREE.DodecahedronGeometry(1, 0);
    const flameGeo = new THREE.SphereGeometry(1, 10, 8); flameGeo.scale(0.7, 1.4, 0.7);
    this.drops = new Particles(scene, new THREE.IcosahedronGeometry(1, 1), this.waterMat, 700, 'stretch');
    this.foam = new Particles(scene, new THREE.PlaneGeometry(1, 1), puffSpriteMaterial(0xf4fbff, 0xb9d2e6, 0.7), 200, 'sprite');
    const rockMat = stoneMaterial(0x7d6247, 0xc9a77c);
    // flying rock chunks dissolve (dithered) right in front of the camera instead of covering the screen
    rockMat.maskNode = interleavedGradientNoise(screenCoordinate.xy).lessThan(nearAt(0.9, 2.2));
    this.rocks = new Particles(scene, rockGeo, rockMat, 400, 'spin', true);
    this.dust = new Particles(scene, new THREE.PlaneGeometry(1, 1), puffSpriteMaterial(0xead6ae, 0xa88a62, 0.6), 300, 'sprite');
    this.smoke = new Particles(scene, new THREE.PlaneGeometry(1, 1), puffSpriteMaterial(0x8a807a, 0x3a3432, 0.8), 260, 'sprite');
    for (const ps of [this.foam, this.dust, this.smoke]) ps.cam = this.camera;
    this.flames = new Particles(scene, flameGeo, flameMaterial(), 360);
    this.gusts = new Particles(scene, new THREE.TorusGeometry(1, 0.12, 4, 20, Math.PI * 1.3), windMaterial(), 160, 'spin');
    // waves and surf columns are made on first use: a hidden stand-in with their material gets it built at warm-up
    const colWarm = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 1, 6, 1, true), this.colMat);
    colWarm.visible = false;
    scene.add(colWarm);
    const ringGeo = new THREE.TorusGeometry(1, 0.22, 8, 48); ringGeo.rotateX(Math.PI / 2);
    for (let i = 0; i < 16; i++) {
      const mesh = new THREE.Mesh(ringGeo, this.waterMat);
      mesh.visible = false; mesh.frustumCulled = false;
      scene.add(mesh);
      this.waterRings.push({ mesh, t: 1, dur: 1, r: 1 });
    }
  }

  /** Element-true impact: water splashes, rock breaks with dust, fire flares with smoke. */
  impact(el: El, x: number, y: number, z: number, r: number, power = 1): void {
    this.juice.hit(el, x, y, z, r * (0.55 + 0.45 * Math.min(2, power)));
    const rnd = Math.random;
    const out = (sp: number, upMin: number, upMax: number): [number, number, number] => {
      const a = rnd() * Math.PI * 2, k = sp * (0.5 + rnd() * 0.7);
      return [Math.cos(a) * k, upMin + rnd() * (upMax - upMin), Math.sin(a) * k];
    };
    if (el === El.Water) {
      const n = Math.round(14 + r * 6 * power);
      for (let i = 0; i < n; i++) { const [vx, vy, vz] = out(3 + r * 1.6, 3, 7 + r); this.drops.add(x, y, z, vx, vy, vz, 0.9, 0.09 + rnd() * 0.12, 16); }
      for (let i = 0; i < 4 + r; i++) { const [vx, vy, vz] = out(r * 0.8, 0.3, 1.2); this.foam.add(x, y, z, vx, vy, vz, 0.6, 0.35 + rnd() * 0.3 * r, 0, 2.5, 1.5); }
      this.waterRing(x, this.ground(x, z) + 0.08, z, r * 1.1);
    } else if (el === El.Earth) {
      for (let i = 0; i < Math.round(8 + r * 3 * power); i++) { const [vx, vy, vz] = out(3 + r, 4, 9 + r); this.rocks.add(x, y + 0.2, z, vx, vy, vz, 1.4, 0.12 + rnd() * 0.25 * Math.min(2, power), 22); }
      for (let i = 0; i < 5 + r * 1.5; i++) { const [vx, vy, vz] = out(r * 1.2, 0.2, 1.5); this.dust.add(x, y + 0.3, z, vx, vy, vz, 1.1, 0.5 + rnd() * 0.4 * r, -0.4, 2.2, 1.8); }
    } else if (el === El.Fire) {
      for (let i = 0; i < 6 + r * 2; i++) { const [vx, vy, vz] = out(r * 1.4, 1, 4); this.flames.add(x, y + 0.2, z, vx, vy, vz, 0.45 + rnd() * 0.3, 0.3 + rnd() * 0.25 * r, -5, 2.5); }
      for (let i = 0; i < 3 + r; i++) { const [vx, vy, vz] = out(r * 0.6, 1.5, 3); this.smoke.add(x, y + 0.6, z, vx, vy, vz, 1.4, 0.35 + rnd() * 0.25 * r, -1.2, 1.6, 2.2); }
      this.sparksAt(x, y, z, El.Fire, 10, 6, 0.06);
    } else if (el === El.Air) {
      for (let i = 0; i < 4 + r * 0.6; i++) { const [vx, vy, vz] = out(r * 2, 0.5, 2.5); this.gusts.add(x, y + 0.5, z, vx, vy, vz, 0.45, Math.min(0.9, 0.3 + rnd() * 0.12 * r), 0, 2, 1.4); } // capped: big swirls used to cover the screen
      for (let i = 0; i < 3; i++) { const [vx, vy, vz] = out(r, 0, 1); this.dust.add(x, y + 0.2, z, vx, vy, vz, 0.7, 0.4, 0, 2, 1.5); }
    } else {
      this.sparksAt(x, y, z, el, 14, 8);
    }
  }

  /** Fire meets water: a thick white cloud that rolls up and out, then hangs for a moment. */
  steamBurst(x: number, y: number, z: number, r: number): void {
    const n = Math.round((8 + r * 4) * this.juice.quality);
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2, k = (0.4 + Math.random()) * (1.2 + r * 0.5);
      this.foam.add(x + Math.cos(a) * r * 0.4, y + 0.3 + Math.random() * 0.6, z + Math.sin(a) * r * 0.4, Math.cos(a) * k, 2.2 + Math.random() * 2.5, Math.sin(a) * k, 1.4 + Math.random() * 0.8, 0.45 + Math.random() * 0.35 * Math.min(3, r), -0.6, 1.6, 2.4);
    }
    this.juice.hit(El.Water, x, y, z, Math.max(1, r * 0.6), { decal: false, debris: 0.4 });
  }

  /** Living ground zones: steam keeps venting up, fire patches send up thin smoke. */
  private tickZones(dt: number): void {
    const q = this.juice.quality;
    for (const z of this.zoneSource()) {
      if (z.k === 'steam') {
        if (Math.random() < dt * (3 + z.r * 2.5) * q) {
          const a = Math.random() * Math.PI * 2, d = Math.sqrt(Math.random()) * z.r * 0.8;
          this.foam.add(z.x + Math.cos(a) * d, z.y + 0.15, z.z + Math.sin(a) * d, (Math.random() - 0.5) * 0.5, 1.3 + Math.random() * 1.2, (Math.random() - 0.5) * 0.5, 1.5 + Math.random() * 0.8, 0.3 + Math.random() * 0.25, -0.4, 0.8, 2.6);
        }
      } else if (z.k === 'fire') {
        if (Math.random() < dt * (0.8 + z.r * 0.6) * q) {
          const a = Math.random() * Math.PI * 2, d = Math.sqrt(Math.random()) * z.r * 0.7;
          this.smoke.add(z.x + Math.cos(a) * d, z.y + 0.6, z.z + Math.sin(a) * d, (Math.random() - 0.5) * 0.3, 1.1 + Math.random() * 0.6, (Math.random() - 0.5) * 0.3, 1.6 + Math.random() * 0.8, 0.22 + Math.random() * 0.15, -0.3, 0.8, 2.4);
        }
      }
    }
  }

  private waterRing(x: number, y: number, z: number, r: number): void {
    const w = this.waterRings.find((q) => q.t >= q.dur);
    if (!w) return;
    w.t = 0; w.dur = 0.55; w.r = r;
    w.mesh.position.set(x, y, z);
    w.mesh.visible = true;
  }

  /** A steered water orb (mine or a teammate's). Call every frame (or on each network update) while it lives. */
  orb(id: number, x: number, y: number, z: number, r: number): void {
    let o = this.orbs.get(id);
    if (!o) {
      const mesh = new THREE.Mesh(this.projMesh[El.Water].geometry, this.waterMat);
      mesh.frustumCulled = false;
      this.scene.add(mesh);
      o = { mesh, x, y, z, r, seen: 0, t: 0 };
      this.orbs.set(id, o);
    }
    const dx = x - o.x, dy = y - o.y, dz = z - o.z;
    o.x = x; o.y = y; o.z = z; o.r = r; o.seen = 0;
    // shed droplets behind it
    if (Math.random() < 0.7) this.drops.add(x + (Math.random() - 0.5) * r, y + (Math.random() - 0.5) * r, z + (Math.random() - 0.5) * r, -dx * 8 + (Math.random() - 0.5) * 2, 1 + Math.random() * 2, -dz * 8 + (Math.random() - 0.5) * 2, 0.6, 0.05 + Math.random() * 0.07, 14);
  }
  orbEnd(id: number): void {
    const o = this.orbs.get(id);
    if (!o) return;
    this.scene.remove(o.mesh);
    this.orbs.delete(id);
  }

  /** A forward breaking wave (Tide Push). Visual only; damage is done by the caster. */
  wave(x: number, y: number, z: number, dx: number, dz: number, len: number, w: number): void {
    const geo = new THREE.CylinderGeometry(1, 1, 1, 18, 1, true, -Math.PI * 0.15, Math.PI * 1.05);
    geo.rotateZ(Math.PI / 2); // axis across the wave
    const mesh = new THREE.Mesh(geo, this.colMat);
    mesh.frustumCulled = false;
    this.scene.add(mesh);
    this.waves.push({ mesh, x, y, z, dx, dz, d: 0, len, w });
  }

  /** The water column under a wave-rider. `id` = 'me' or a peer id. */
  column(id: string, x: number, top: number, z: number): void {
    let c = this.columns.get(id);
    if (!c) {
      const g = new THREE.CylinderGeometry(0.55, 1.1, 1, 20, 6, true); g.translate(0, 0.5, 0);
      const mesh = new THREE.Mesh(g, this.colMat);
      const fg = new THREE.TorusGeometry(1.3, 0.35, 8, 28); fg.rotateX(Math.PI / 2);
      const foam = new THREE.Mesh(fg, this.waterMat);
      mesh.frustumCulled = foam.frustumCulled = false;
      this.scene.add(mesh, foam);
      c = { mesh, foam, seen: 0 };
      this.columns.set(id, c);
    }
    const g = this.ground(x, z);
    const h = Math.max(0.3, top - g);
    c.mesh.position.set(x, g, z);
    c.mesh.scale.set(1, h, 1);
    c.mesh.rotation.y += 0.2;
    c.foam.position.set(x, g + 0.15, z);
    c.foam.scale.setScalar(1 + Math.sin(performance.now() * 0.01) * 0.08);
    c.mesh.visible = c.foam.visible = true;
    c.seen = 0;
    if (Math.random() < 0.9) {
      const a = Math.random() * Math.PI * 2;
      this.drops.add(x + Math.cos(a) * 0.6, top - 0.1, z + Math.sin(a) * 0.6, Math.cos(a) * 3, 2 + Math.random() * 2, Math.sin(a) * 3, 0.8, 0.07 + Math.random() * 0.08, 14);
      this.drops.add(x + Math.cos(a) * 1.1, g + 0.2, z + Math.sin(a) * 1.1, Math.cos(a) * 4, 2.5, Math.sin(a) * 4, 0.6, 0.08, 14);
    }
  }

  private updateElemental(dt: number): void {
    this.systems ??= [this.drops, this.foam, this.rocks, this.dust, this.smoke, this.flames, this.gusts];
    for (let i = 0; i < this.systems.length; i++) this.systems[i].update(dt, this.ground);
    for (const w of this.waterRings) {
      if (w.t >= w.dur) continue;
      w.t += dt;
      const k = Math.min(1, w.t / w.dur);
      const e = 1 - (1 - k) * (1 - k);
      w.mesh.scale.set(w.r * (0.3 + e), 1.6 * (1 - k) + 0.1, w.r * (0.3 + e));
      if (k >= 1) w.mesh.visible = false;
    }
    for (const [id, o] of this.orbs) {
      o.seen += dt; o.t += dt;
      if (o.seen > 0.5) { this.orbEnd(id); continue; }
      const wob = Math.sin(o.t * 14) * 0.08;
      o.mesh.position.set(o.x, o.y, o.z);
      o.mesh.scale.set(o.r * (1 + wob), o.r * (1 - wob), o.r * (1 + wob * 0.5));
      o.mesh.rotation.y += dt * 3;
    }
    for (const w of this.waves) {
      w.d += dt * 20;
      const k = w.d / w.len;
      const px = w.x + w.dx * w.d, pz = w.z + w.dz * w.d;
      const g = this.ground(px, pz);
      const h = 1.8 * Math.sin(Math.min(1, k) * Math.PI) + 0.4;
      w.mesh.position.set(px, g + h * 0.35, pz);
      w.mesh.rotation.y = Math.atan2(w.dx, w.dz);
      w.mesh.scale.set(w.w * (0.6 + k * 0.6), h, h * 0.9);
      for (let i = 0; i < 3; i++) {
        const side = (Math.random() - 0.5) * w.w, nx = -w.dz, nz = w.dx;
        this.drops.add(px + nx * side, g + h, pz + nz * side, w.dx * 10, 2 + Math.random() * 3, w.dz * 10, 0.7, 0.08 + Math.random() * 0.1, 14);
      }
      if (Math.random() < 0.5) this.foam.add(px + (Math.random() - 0.5) * w.w * -w.dz, g + 0.2, pz + (Math.random() - 0.5) * w.w * w.dx, 0, 0.3, 0, 0.8, 0.5, 0, 1, 1.4);
      if (k >= 1) { this.scene.remove(w.mesh); w.mesh.geometry.dispose(); }
    }
    if (this.waves.length) this.waves = this.waves.filter((w) => w.d < w.len);
    for (const c of this.columns.values()) { c.seen += dt; if (c.seen > 0.15) c.mesh.visible = c.foam.visible = false; }
  }

  update(realDt: number): void {
    this.juice.ground = this.ground;
    // hit-stop: effects slow to a near freeze for a few frames on big hits
    const dt = this.juice.update(realDt);
    this.tickZones(dt);
    this.updateElemental(dt);
    // projectiles (movement and drawing; hits are checked by combat for my own)
    const counts = this.counts;
    counts.fill(0);
    const projs = this.projs;
    let pw = 0;
    for (let pi = 0; pi < projs.length; pi++) {
      const p = projs[pi];
      p.vy -= p.grav * dt;
      p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; p.life -= dt;
      const im = this.projMesh[p.el];
      const i = counts[p.el]++;
      this.q.setFromUnitVectors(this.v.set(0, 0, 1), this.tmp.set(p.vx, p.vy, p.vz).normalize());
      const stretch = p.el === El.Water ? 1.8 : p.el === El.Fire ? 1.5 : p.spear ? 3 : p.el === El.Air ? 0.4 : 1;
      // squash and stretch: born squashed and wide, snaps long with a little overshoot in the first 0.15 s
      const age = (p.age = (p.age ?? 1) + dt);
      const pop = age < 0.15 ? Math.sin((age / 0.15) * Math.PI) : 0;
      const sq = age < 0.04 ? 1.45 - age * 6 : 1 + pop * 0.12;
      const ln = age < 0.04 ? 0.55 + age * 10 : 1 + pop * 0.35;
      const rs = p.r * p.scale;
      this.m.compose(this.v.set(p.x, p.y, p.z), this.q, this.s.set(rs * sq, rs * sq, rs * stretch * ln));
      im.setMatrixAt(i, this.m);
      if (p.el === El.Fire) { if (Math.random() < 0.6) this.flames.add(p.x, p.y, p.z, p.vx * 0.05, 1, p.vz * 0.05, 0.3, p.r * p.scale * 0.8, -3); if (Math.random() < 0.2) this.smoke.add(p.x, p.y, p.z, 0, 1, 0, 0.8, p.r * p.scale * 0.6, -0.5, 1, 2); }
      if (p.el === El.Water && Math.random() < 0.6) this.drops.add(p.x, p.y, p.z, (Math.random() - 0.5) * 2, 1, (Math.random() - 0.5) * 2, 0.5, 0.05 + Math.random() * 0.06, 14);
      if (p.el === El.Earth && Math.random() < 0.25) this.dust.add(p.x, p.y, p.z, 0, 0.2, 0, 0.6, p.r * p.scale * 0.6, 0, 2, 1.5);
      if (p.life > 0) projs[pw++] = p;
    }
    projs.length = pw;
    for (let el = 0; el < 5; el++) {
      const im = this.projMesh[el as El];
      im.count = counts[el]; uploadUsed(im.instanceMatrix, counts[el]);
    }

    // sparks
    let n = 0, w = 0;
    const sparks = this.sparks;
    for (let i = 0; i < sparks.length; i++) {
      const s = sparks[i];
      s.life -= dt; s.vy -= 9 * dt;
      s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt;
      const k = Math.max(0, s.life / s.max);
      const sp = Math.hypot(s.vx, s.vy, s.vz) || 1;
      this.q.setFromUnitVectors(this.tmp.set(0, 0, 1), this.v.set(s.vx / sp, s.vy / sp, s.vz / sp));
      this.m.compose(this.v.set(s.x, s.y, s.z), this.q, this.s.set(s.s * k * 0.6, s.s * k * 0.6, s.s * k * (1.5 + sp * 0.5)));
      this.sparkMesh.setMatrixAt(n, this.m);
      this.sparkMesh.setColorAt(n, s.c);
      n++;
      if (s.life > 0) sparks[w++] = s; else sparkFree.push(s);
    }
    sparks.length = w;
    if (this.sparkEvict >= w) this.sparkEvict = 0;
    this.sparkMesh.count = n;
    uploadUsed(this.sparkMesh.instanceMatrix, n);
    if (this.sparkMesh.instanceColor) uploadUsed(this.sparkMesh.instanceColor, n);

    for (const b of this.bursts) {
      if (b.t >= b.dur) continue;
      b.t += dt;
      const k = Math.min(1, b.t / b.dur);
      const e = 1 - (1 - k) * (1 - k) * (1 - k);
      const r = b.r0 + (b.r1 - b.r0) * e;
      b.mesh.scale.setScalar(r);
      b.op.value = b.ring ? (1 - k) : (1 - k) * (1 - k) * 0.3; // spheres are only a brief flash; particles carry the look
      if (k >= 1) b.mesh.visible = false;
    }
    for (const b of this.bolts) {
      if (b.t <= 0) continue;
      b.t -= dt;
      if (b.t <= 0) b.mesh.visible = false;
    }
    for (const s of this.spires) {
      if (s.t > 1.6) continue;
      s.t += dt;
      const r = s.mesh.userData.r as number;
      const up = s.t < 0.12 ? s.t / 0.12 : s.t > 1.2 ? Math.max(0, 1 - (s.t - 1.2) / 0.4) : 1;
      s.mesh.scale.set(r * 0.55, 4.5 * up, r * 0.55);
      if (s.t > 1.6) s.mesh.visible = false;
    }

    // floating numbers
    for (const d of this.numberState) {
      d.t += realDt;
      const k = d.t / d.dur;
      this.tmp.set(d.x, d.y + k * 1.2, d.z).project(this.camera);
      if (this.tmp.z > 1 || k >= 1) { d.el.style.display = 'none'; continue; }
      d.el.style.transform = `translate(${(this.tmp.x * 0.5 + 0.5) * innerWidth}px, ${(-this.tmp.y * 0.5 + 0.5) * innerHeight}px) translate(-50%, -50%) scale(${1 + (1 - k) * 0.3})`;
      d.el.style.opacity = String(Math.min(1, (1 - k) * 2.5));
    }
    if (this.numberState.length) this.numberState = this.numberState.filter((d) => d.t < d.dur);
    this.shake = Math.max(0, this.shake - realDt * 2.5);
  }
}
