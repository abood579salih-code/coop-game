import * as THREE from 'three/webgpu';
import { settings } from '../settings';
import { float, uniform, vec3 } from 'three/tsl';
import { El, INFO } from './elements';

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
}

interface Burst { mesh: THREE.Mesh; op: ReturnType<typeof uniform>; t: number; dur: number; r0: number; r1: number; ring: boolean }
interface Spark { x: number; y: number; z: number; vx: number; vy: number; vz: number; life: number; max: number; c: THREE.Color; s: number }
interface Bolt { mesh: THREE.Mesh; t: number }

export class Vfx {
  projs: Proj[] = [];
  private projMesh: Record<El, THREE.InstancedMesh>;
  private sparks: Spark[] = [];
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

  constructor(private scene: THREE.Scene, private camera: THREE.Camera, private ui: HTMLElement) {
    const geos: Record<El, THREE.BufferGeometry> = {
      [El.Fire]: new THREE.IcosahedronGeometry(1, 1),
      [El.Water]: new THREE.SphereGeometry(1, 12, 8),
      [El.Earth]: new THREE.DodecahedronGeometry(1, 0),
      [El.Lightning]: new THREE.OctahedronGeometry(1, 0),
      [El.Air]: new THREE.TorusGeometry(1, 0.18, 4, 16, Math.PI).rotateX(Math.PI / 2),
    };
    this.projMesh = {} as Record<El, THREE.InstancedMesh>;
    for (const el of [El.Fire, El.Water, El.Earth, El.Lightning, El.Air]) {
      const g = INFO[el].glow;
      let mat: THREE.Material;
      if (el === El.Earth) {
        const m = new THREE.MeshStandardNodeMaterial({ color: 0x6b5236, roughness: 0.9, flatShading: true });
        m.emissiveNode = vec3(0.6, 0.3, 0.1);
        mat = m;
      } else {
        const m = new THREE.MeshBasicNodeMaterial();
        m.colorNode = vec3(...g);
        mat = m;
      }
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
      mat.opacityNode = float(op);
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
    this.projs.push({ ...p, hit: new Set() });
  }

  sparksAt(x: number, y: number, z: number, el: El, n: number, speed = 6, size = 0.08): void {
    const g = INFO[el].glow;
    for (let i = 0; i < n; i++) {
      if (this.sparks.length >= SPARK_MAX) this.sparks.shift();
      const a = Math.random() * Math.PI * 2, u = Math.random() * 2 - 1, sp = speed * (0.4 + Math.random() * 0.8);
      const k = Math.sqrt(1 - u * u);
      const life = 0.35 + Math.random() * 0.45;
      this.sparks.push({ x, y, z, vx: Math.cos(a) * k * sp, vy: Math.abs(u) * sp + 2, vz: Math.sin(a) * k * sp, life, max: life, c: new THREE.Color(g[0], g[1], g[2]), s: size * (0.6 + Math.random()) });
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
    el.style.color = color;
    el.style.fontSize = big ? '26px' : '16px';
    el.style.display = 'block';
    this.numberState.push({ el, x: x + (Math.random() - 0.5) * 0.6, y, z: z + (Math.random() - 0.5) * 0.6, t: 0, dur: big ? 1.3 : 0.7 });
  }

  update(dt: number): void {
    // projectiles (movement and drawing; hits are checked by combat for my own)
    const counts: Record<number, number> = { 0: 0, 1: 0, 2: 0, 3: 0, 4: 0 };
    for (const p of this.projs) {
      p.vy -= p.grav * dt;
      p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; p.life -= dt;
      const im = this.projMesh[p.el];
      const i = counts[p.el]++;
      this.q.setFromUnitVectors(this.v.set(0, 0, 1), this.tmp.set(p.vx, p.vy, p.vz).normalize());
      const stretch = p.el === El.Water ? 2.2 : p.el === El.Fire ? 1.6 : p.spear ? 3 : p.el === El.Air ? 0.4 : 1;
      this.m.compose(this.v.set(p.x, p.y, p.z), this.q, this.s.set(p.r * p.scale, p.r * p.scale, p.r * p.scale * stretch));
      im.setMatrixAt(i, this.m);
      if (p.el === El.Fire && Math.random() < 0.5) this.sparksAt(p.x, p.y, p.z, El.Fire, 1, 1.2, 0.07);
      if (p.el === El.Water && Math.random() < 0.3) this.sparksAt(p.x, p.y, p.z, El.Water, 1, 1, 0.05);
    }
    this.projs = this.projs.filter((p) => p.life > 0);
    for (const el of [El.Fire, El.Water, El.Earth, El.Lightning, El.Air]) {
      const im = this.projMesh[el];
      im.count = counts[el]; im.instanceMatrix.needsUpdate = true;
    }

    // sparks
    let n = 0;
    for (const s of this.sparks) {
      s.life -= dt; s.vy -= 9 * dt;
      s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt;
      const k = Math.max(0, s.life / s.max);
      this.m.compose(this.v.set(s.x, s.y, s.z), this.q.identity(), this.s.setScalar(s.s * k));
      this.sparkMesh.setMatrixAt(n, this.m);
      this.sparkMesh.setColorAt(n, s.c);
      n++;
    }
    this.sparks = this.sparks.filter((s) => s.life > 0);
    this.sparkMesh.count = n;
    this.sparkMesh.instanceMatrix.needsUpdate = true;
    if (this.sparkMesh.instanceColor) this.sparkMesh.instanceColor.needsUpdate = true;

    for (const b of this.bursts) {
      if (b.t >= b.dur) continue;
      b.t += dt;
      const k = Math.min(1, b.t / b.dur);
      const e = 1 - (1 - k) * (1 - k) * (1 - k);
      const r = b.r0 + (b.r1 - b.r0) * e;
      b.mesh.scale.setScalar(r);
      b.op.value = (1 - k) * (b.ring ? 1 : 0.6);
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
      d.t += dt;
      const k = d.t / d.dur;
      this.tmp.set(d.x, d.y + k * 1.2, d.z).project(this.camera);
      if (this.tmp.z > 1 || k >= 1) { d.el.style.display = 'none'; continue; }
      d.el.style.transform = `translate(${(this.tmp.x * 0.5 + 0.5) * innerWidth}px, ${(-this.tmp.y * 0.5 + 0.5) * innerHeight}px) translate(-50%, -50%) scale(${1 + (1 - k) * 0.3})`;
      d.el.style.opacity = String(Math.min(1, (1 - k) * 2.5));
    }
    this.numberState = this.numberState.filter((d) => d.t < d.dur);
    this.shake = Math.max(0, this.shake - dt * 2.5);
  }
}
