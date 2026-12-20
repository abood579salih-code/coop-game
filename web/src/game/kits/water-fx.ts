import { fxCamera, nearAt, puffSpriteMaterial } from '../materials';
import * as THREE from 'three/webgpu';
import {
  abs, attribute, cameraPosition, clamp, cos, dot, float, max, mix, mx_noise_float, normalLocal, normalView, normalWorld,
  positionGeometry, positionLocal, positionView, positionWorld, pow, sin, smoothstep, time, uniform, uv, vec3,
} from 'three/tsl';

/**
 * Water visuals for the Tide kit: stylized, glossy hero-shooter water (deep blue body, bright cyan rim,
 * sparkling highlight, white lacy foam). Everything is pooled and allocated once per kit; per-frame code only
 * writes typed arrays, matrices and pooled buffers.
 *
 *  Drops/Spray/Mist  instanced particles (glossy stretched droplets, eroding white spray puffs, soft mist).
 *  Crowns            splash crowns: flaring lathe sheets whose rims break into fingers.
 *  Decals            foam on the ground: lacy wake blobs and expanding foam rings.
 *  Streams           Current: a twisting, tapered tube of water from the hand through the head's recent path,
 *                    with a churning blob at its head.
 *  Whips             Water Whip: an arcing lash of water from the hand to the target; the wide hit throws a crescent.
 *  Riders            Surf: a swell under the rider with curling bow-wave fins, foam wake and spray. Riptide adds a
 *                    big breaking crest under/behind the rider.
 */

// TSL node expressions (loosely typed: the r187 typings reject mixing ConstNode and computed nodes)
// eslint-disable-next-line @typescript-eslint/no-explicit-any
type Node = any;
const mkFade = () => uniform(1);
type Fade = ReturnType<typeof mkFade>;
const rnd = Math.random;
const TAU = Math.PI * 2;
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _p = new THREE.Vector3(), _s = new THREE.Vector3(), _d = new THREE.Vector3(), _e = new THREE.Euler();
const _up = new THREE.Vector3(0, 1, 0), _z = new THREE.Vector3(0, 0, 1);
const _qz = new THREE.Quaternion(), _zAxis = new THREE.Vector3(0, 0, 1);

// ------------------------------------------------------------------ shading

const fres = (p: number) => pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), p);
/** Fade by view depth: water close to the camera thins out so it never covers the screen. */
const near = nearAt;
const LIGHT = vec3(0.35, 0.85, 0.4).normalize();

/** Glossy stylized water colour. `foam` 0..1 whitens. Returns colour and the fresnel term. */
function waterShade(foam: Node, depth: Node = float(0)): { col: Node; fr: Node } {
  const fr = fres(2.2);
  const up = normalWorld.y.mul(0.5).add(0.5);
  const deep = vec3(0.0, 0.07, 0.3), mid = vec3(0.01, 0.3, 0.72), hi = vec3(0.3, 0.85, 1.0);
  let col = mix(deep, mid, clamp(up.mul(0.8).add(0.2).sub(depth), 0, 1));
  col = mix(col, hi, fr.mul(0.8));
  const V = cameraPosition.sub(positionWorld).normalize();
  const H = LIGHT.add(V).normalize();
  const spec = pow(clamp(dot(normalWorld, H), 0, 1), 70).mul(1.6);
  col = col.add(vec3(spec, spec, spec));
  col = mix(col, vec3(0.94, 0.99, 1.0), clamp(foam, 0, 1));
  return { col, fr };
}

function tubeMaterial(n0: number, n1: number, flow: number): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const d = attribute('aData', 'vec2');
  const fade = d.x, along = d.y;
  const ang = uv().y.mul(TAU);
  const ca = cos(ang), sa = sin(ang);
  const s1 = mx_noise_float(vec3(ca.mul(1.2), sa.mul(1.2), along.mul(0.5).add(time.mul(flow))));
  const s2 = mx_noise_float(vec3(ca.mul(2.6), sa.mul(2.6), along.mul(1.4).add(time.mul(flow * 1.7)).add(7.3)));
  const foam = smoothstep(0.3, 0.5, s1).mul(0.75).add(smoothstep(0.45, 0.6, s2).mul(0.55));
  const { col, fr } = waterShade(foam);
  m.colorNode = col;
  m.opacityNode = clamp(float(0.84).add(fr.mul(0.3)).add(foam.mul(0.3)), 0, 1).mul(fade).mul(near(n0, n1));
  return m;
}

function headMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const p = positionGeometry;
  const n = mx_noise_float(vec3(p.x.mul(1.7), p.y.mul(1.7).add(time.mul(3.1)), p.z.mul(1.7).sub(time.mul(2.3))));
  const n2 = mx_noise_float(vec3(p.x.mul(3.4).add(time.mul(4)), p.y.mul(3.4), p.z.mul(3.4)));
  m.positionNode = positionLocal.mul(float(1).add(n.mul(0.26)).add(n2.mul(0.08)));
  const foam = smoothstep(0.2, 0.45, n.add(n2.mul(0.5)));
  const { col, fr } = waterShade(foam);
  m.colorNode = col;
  m.opacityNode = clamp(float(0.78).add(fr.mul(0.25)).add(foam.mul(0.2)), 0, 1).mul(near(0.6, 2.4));
  return m;
}

/** Water Whip bolt: a teardrop slug (front at +y) with foam streaming back along it. */
function slugMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const p = positionGeometry;
  const n = mx_noise_float(vec3(p.x.mul(2.5), p.y.mul(1.2).add(time.mul(9)), p.z.mul(2.5)));
  m.positionNode = positionLocal.add(normalLocal.mul(n.mul(0.12)));
  const ang = mx_noise_float(vec3(p.x.mul(4), p.y.mul(0.8).add(time.mul(7)), p.z.mul(4)));
  const foam = smoothstep(0.25, 0.5, ang).mul(0.8).add(smoothstep(-0.2, -0.8, p.y).mul(0.4));
  const { col, fr } = waterShade(foam);
  m.colorNode = col;
  m.opacityNode = clamp(float(0.85).add(fr.mul(0.2)), 0, 1).mul(smoothstep(-1.0, -0.6, p.y)).mul(near(0.6, 2.2));
  return m;
}

function dropMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const age = attribute('iData', 'vec4').x;
  const f = fres(1.3);
  const V = cameraPosition.sub(positionWorld).normalize();
  const spec = pow(clamp(dot(normalWorld, LIGHT.add(V).normalize()), 0, 1), 30).mul(1.2);
  m.colorNode = mix(vec3(0.55, 0.88, 1.0), vec3(0.02, 0.3, 0.78), f.mul(0.8).add(0.15)).add(vec3(spec, spec, spec));
  m.opacityNode = float(0.85).mul(float(1).sub(age.mul(age).mul(age))).mul(near(1.0, 3.0));
  return m;
}

/** White spray that erodes away with age. `op` = base opacity (mist is faint). */
function sprayMaterial(op: number): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y;
  const n = mx_noise_float(positionGeometry.mul(2.0).add(vec3(seed.mul(17), seed.mul(5).add(time.mul(0.8)), seed.mul(11)))).mul(0.5).add(0.5);
  const n2 = mx_noise_float(positionGeometry.mul(5.0).add(vec3(seed.mul(7), seed.mul(3), time.mul(1.5)))).mul(0.5).add(0.5);
  const f = fres(1.2);
  const shade = float(1).sub(normalWorld.y).mul(0.3).add(f.mul(0.5));
  m.colorNode = mix(vec3(0.97, 1.0, 1.0), vec3(0.45, 0.75, 0.95), clamp(shade, 0, 1));
  // broken, wispy spray: the silhouette breaks into flecks, and it erodes as it ages
  const body = n.mul(0.55).add(n2.mul(0.3)).add(float(1).sub(f).mul(0.4));
  m.opacityNode = smoothstep(age.mul(0.6).add(0.42), age.mul(0.6).add(0.55), body).mul(op).mul(near(1.2, 4.0));
  return m;
}

function crownMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y;
  const h = uv().y, a = uv().x.mul(TAU);
  const ca = cos(a), sa = sin(a);
  const fing = mx_noise_float(vec3(ca.mul(2.4), sa.mul(2.4), seed.mul(13))).mul(0.5).add(0.5);
  const fing2 = mx_noise_float(vec3(ca.mul(7), sa.mul(7), seed.mul(7).add(h.mul(1.5)))).mul(0.5).add(0.5);
  const top = float(1.05).sub(age.mul(0.6)).sub(fing.mul(0.55)).sub(fing2.mul(0.25));
  const streak = mx_noise_float(vec3(ca.mul(5), sa.mul(5), h.mul(2).sub(time.mul(3)).add(seed.mul(3))));
  const foam = smoothstep(top.sub(0.18), top.sub(0.02), h).add(smoothstep(0.45, 0.65, streak).mul(0.4)).add(age.mul(age).mul(0.35));
  const { col, fr } = waterShade(foam);
  m.colorNode = col;
  const cut = smoothstep(top, top.sub(0.05), h);
  m.opacityNode = clamp(float(0.78).add(fr.mul(0.2)).add(foam.mul(0.2)), 0, 1).mul(cut).mul(smoothstep(0.0, 0.1, h)).mul(float(1).sub(age.mul(age).mul(age))).mul(near(0.8, 2.6));
  return m;
}

/** Ground foam: kind 0 = lacy wake blob, 1 = expanding ring. */
function decalMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y, kind = d.z;
  const r = uv().sub(0.5).length().mul(2);
  const wp = positionWorld;
  const n = mx_noise_float(vec3(wp.x.mul(1.7), wp.z.mul(1.7), seed.mul(5)));
  const n2 = mx_noise_float(vec3(wp.x.mul(0.8), wp.z.mul(0.8), seed.mul(3).add(age))).mul(0.5).add(0.5);
  const lace = smoothstep(0.14, 0.0, abs(n));
  const patch = smoothstep(0.58, 0.72, n2);
  const foam = max(lace, patch).mul(smoothstep(age.sub(0.15), age.add(0.15), n2.add(0.15)));
  const blob = smoothstep(1.0, 0.55, r.add(n2.mul(0.35)));
  const ring = smoothstep(0.5, 0.8, r.add(n.mul(0.08))).mul(smoothstep(1.0, 0.86, r));
  const mask = mix(blob, ring, kind);
  m.colorNode = mix(vec3(0.12, 0.52, 0.8), vec3(0.95, 0.99, 1.0), foam);
  m.opacityNode = mask.mul(mix(float(0.18), float(0.9), foam)).mul(float(1).sub(age.mul(age)));
  return m;
}

/**
 * Water sheet (surf swell, riptide crest, whip crescent). `foam(u, v)` = where the white water is,
 * `edge(u, v, n)` = opacity mask. Local z scrolls (`flow`) so the water streams backward.
 */
function sheetMaterial(fade: Fade, flow: number, disp: number, foamFn: (u: Node, v: Node, n: Node) => Node, edge: (u: Node, v: Node, n: Node) => Node, n0 = 0.8, n1 = 2.6): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const p = positionGeometry;
  const u = uv().x as unknown as Node, v = uv().y as unknown as Node;
  const n = mx_noise_float(vec3(p.x.mul(1.1), p.y.mul(1.1), p.z.mul(0.9).add(time.mul(flow))));
  m.positionNode = positionLocal.add(normalLocal.mul(n.mul(disp)));
  const streak = mx_noise_float(vec3(p.x.mul(2.8), p.y.mul(2.8), p.z.mul(0.45).add(time.mul(flow * 0.8))));
  const foam = clamp(foamFn(u, v, n).add(smoothstep(0.42, 0.62, streak).mul(0.55)), 0, 1);
  const { col, fr } = waterShade(foam);
  m.colorNode = col;
  m.opacityNode = clamp(float(0.84).add(fr.mul(0.2)).add(foam.mul(0.2)), 0, 1).mul(edge(u, v, n)).mul(fade).mul(near(n0, n1));
  return m;
}

// ------------------------------------------------------------------ instanced particles

/** Pooled instanced particles with per-instance `iData` (age 0..1, seed, size, 0). */
export class WaterParts {
  readonly mesh: THREE.InstancedMesh;
  private x: Float32Array; private y: Float32Array; private z: Float32Array;
  private vx: Float32Array; private vy: Float32Array; private vz: Float32Array;
  private life: Float32Array; private max: Float32Array; private size: Float32Array;
  private grav: Float32Array; private drag: Float32Array; private grow: Float32Array; private seed: Float32Array;
  private data: THREE.InstancedBufferAttribute;
  private next = 0;

  constructor(scene: THREE.Scene, geo: THREE.BufferGeometry, mat: THREE.Material, private cap: number, private mode: 'stretch' | 'round' | 'sprite', private ground: (x: number, z: number) => number) {
    const g = geo.clone();
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, mat, cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = 6;
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.vx = f(); this.vy = f(); this.vz = f();
    this.life = f(); this.max = f(); this.size = f(); this.grav = f(); this.drag = f(); this.grow = f(); this.seed = f();
  }

  add(x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, size: number, grav = 0, drag = 0, grow = 0): void {
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y; this.z[i] = z; this.vx[i] = vx; this.vy[i] = vy; this.vz[i] = vz;
    this.life[i] = life; this.max[i] = life; this.size[i] = size; this.grav[i] = grav; this.drag[i] = drag; this.grow[i] = grow; this.seed[i] = rnd();
  }

  update(dt: number): void {
    let n = 0;
    const arr = this.data.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.life[i] <= 0) continue;
      this.life[i] -= dt;
      if (this.life[i] <= 0) continue;
      this.vy[i] -= this.grav[i] * dt;
      if (this.drag[i]) { const f = Math.exp(-this.drag[i] * dt); this.vx[i] *= f; this.vy[i] *= f; this.vz[i] *= f; }
      this.x[i] += this.vx[i] * dt; this.y[i] += this.vy[i] * dt; this.z[i] += this.vz[i] * dt;
      if (this.grav[i] > 0 && this.vy[i] < 0) {
        const g = this.ground(this.x[i], this.z[i]);
        if (g > -50 && this.y[i] < g) { this.life[i] = 0; continue; }
      }
      const age = 1 - this.life[i] / this.max[i];
      let s = this.size[i] * (1 + age * this.grow[i]);
      _p.set(this.x[i], this.y[i], this.z[i]);
      if (this.mode === 'stretch') {
        const sp = Math.hypot(this.vx[i], this.vy[i], this.vz[i]);
        if (sp > 0.01) _q.setFromUnitVectors(_up, _d.set(this.vx[i] / sp, this.vy[i] / sp, this.vz[i] / sp)); else _q.identity();
        s *= 1 - age * 0.4;
        _s.set(s * 0.75, s * Math.min(5, 1 + sp * 0.22), s * 0.75);
      } else if (this.mode === 'sprite' && fxCamera.cam) {
        // painted puff facing the camera, turning slowly (shape eroded by the material)
        s *= (age < 0.1 ? 0.45 + age * 5.5 : 1) * 2.3;
        _q.copy(fxCamera.cam.quaternion).multiply(_qz.setFromAxisAngle(_zAxis, this.seed[i] * 40 + age * (this.seed[i] - 0.5) * 1.2));
        _s.set(s, s, s);
      } else {
        s *= age < 0.1 ? 0.45 + age * 5.5 : 1;
        _q.setFromEuler(_e.set(this.seed[i] * 6, this.seed[i] * 17 + age * 1.5, 0));
        _s.set(s, s * 0.9, s);
      }
      _m.compose(_p, _q, _s);
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = age; arr[n * 4 + 1] = this.seed[i]; arr[n * 4 + 2] = s;
      n++;
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ splash crowns and ground foam

class Crowns {
  readonly mesh: THREE.InstancedMesh;
  private x: Float32Array; private y: Float32Array; private z: Float32Array; private r: Float32Array; private h: Float32Array;
  private t: Float32Array; private life: Float32Array; private seed: Float32Array;
  private data: THREE.InstancedBufferAttribute;
  private next = 0;

  constructor(scene: THREE.Scene, private cap: number) {
    // a flaring rim: straight at the base, opening outward toward the lip
    const pts = [[0.55, 0], [0.62, 0.15], [0.72, 0.32], [0.86, 0.5], [1.02, 0.68], [1.2, 0.84], [1.38, 1.0]].map(([r, y]) => new THREE.Vector2(r, y));
    const g = new THREE.LatheGeometry(pts, 28);
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, crownMaterial(), cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = 5;
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.r = f(); this.h = f(); this.t = f(); this.life = f(); this.seed = f();
  }

  add(x: number, y: number, z: number, r: number, h: number, life: number): void {
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y; this.z[i] = z; this.r[i] = r; this.h[i] = h; this.t[i] = 0; this.life[i] = life; this.seed[i] = rnd();
  }

  update(dt: number): void {
    let n = 0;
    const arr = this.data.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.t[i] >= this.life[i]) continue;
      this.t[i] += dt;
      if (this.t[i] >= this.life[i]) continue;
      const k = this.t[i] / this.life[i];
      const open = 1 - (1 - k) * (1 - k) * (1 - k);
      const rise = Math.sin(Math.PI * Math.min(1, k * 1.15)) * (1 - k * 0.25);
      _p.set(this.x[i], this.y[i] - 0.05, this.z[i]);
      _q.setFromEuler(_e.set(0, this.seed[i] * 6.28, 0));
      _m.compose(_p, _q, _s.set(this.r[i] * (0.45 + 0.75 * open), Math.max(0.02, this.h[i] * rise), this.r[i] * (0.45 + 0.75 * open)));
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = k; arr[n * 4 + 1] = this.seed[i];
      n++;
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}

class Decals {
  readonly mesh: THREE.InstancedMesh;
  private x: Float32Array; private y: Float32Array; private z: Float32Array; private r: Float32Array; private len: Float32Array; private yaw: Float32Array;
  private t: Float32Array; private life: Float32Array; private seed: Float32Array; private kind: Float32Array;
  private data: THREE.InstancedBufferAttribute;
  private next = 0;

  constructor(scene: THREE.Scene, private cap: number) {
    const g = new THREE.CircleGeometry(1, 24).rotateX(-Math.PI / 2);
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, decalMaterial(), cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = 2;
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.r = f(); this.len = f(); this.yaw = f(); this.t = f(); this.life = f(); this.seed = f(); this.kind = f();
  }

  /** kind 0 = foam blob (stretched by `len` along `yaw`), 1 = foam ring that expands to r. */
  add(x: number, y: number, z: number, r: number, life: number, kind: 0 | 1, yaw = 0, len = 1): void {
    if (y < -50) return;
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y + 0.04 + rnd() * 0.02; this.z[i] = z; this.r[i] = r; this.t[i] = 0; this.life[i] = life;
    this.seed[i] = rnd(); this.kind[i] = kind; this.yaw[i] = yaw; this.len[i] = len;
  }

  update(dt: number): void {
    let n = 0;
    const arr = this.data.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.t[i] >= this.life[i]) continue;
      this.t[i] += dt;
      if (this.t[i] >= this.life[i]) continue;
      const k = this.t[i] / this.life[i];
      const sc = this.kind[i] ? this.r[i] * (0.25 + 0.75 * (1 - (1 - k) ** 3)) : this.r[i] * (0.7 + 0.5 * Math.min(1, k * 3));
      _p.set(this.x[i], this.y[i], this.z[i]);
      _q.setFromEuler(_e.set(0, this.yaw[i], 0));
      _m.compose(_p, _q, _s.set(sc, 1, sc * this.len[i]));
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = k; arr[n * 4 + 1] = this.seed[i]; arr[n * 4 + 2] = this.kind[i];
      n++;
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ dynamic tubes

class Tube {
  readonly mesh: THREE.Mesh;
  readonly cx: Float32Array; readonly cy: Float32Array; readonly cz: Float32Array; readonly rad: Float32Array; readonly fade: Float32Array;
  constructor(scene: THREE.Scene, mat: THREE.Material, readonly seg: number, readonly ring: number) {
    const g = new THREE.BufferGeometry();
    const verts = (seg + 1) * (ring + 1);
    g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(verts * 3), 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(verts * 3), 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('aData', new THREE.BufferAttribute(new Float32Array(verts * 2), 2).setUsage(THREE.DynamicDrawUsage));
    const uvs = new Float32Array(verts * 2);
    for (let i = 0; i <= seg; i++) for (let j = 0; j <= ring; j++) { const v = i * (ring + 1) + j; uvs[v * 2] = i / seg; uvs[v * 2 + 1] = j / ring; }
    g.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
    const idx: number[] = [];
    for (let i = 0; i < seg; i++) for (let j = 0; j < ring; j++) { const a = i * (ring + 1) + j, b = a + ring + 1; idx.push(a, a + 1, b, b, a + 1, b + 1); }
    g.setIndex(idx);
    this.mesh = new THREE.Mesh(g, mat);
    this.mesh.frustumCulled = false; this.mesh.visible = false; this.mesh.renderOrder = 4;
    scene.add(this.mesh);
    const f = () => new Float32Array(seg + 1);
    this.cx = f(); this.cy = f(); this.cz = f(); this.rad = f(); this.fade = f();
  }

  /** Rebuild from the centreline arrays. `twist` turns the cross-section; `lobes` = rope-like wobble amount. */
  write(twist: number, lobes: number): void {
    const g = this.mesh.geometry;
    const P = g.attributes.position.array as Float32Array, N = g.attributes.normal.array as Float32Array, D = g.attributes.aData.array as Float32Array;
    const { cx, cy, cz, rad, fade, seg, ring } = this;
    let v = 0, along = 0;
    for (let i = 0; i <= seg; i++) {
      const a = Math.max(0, i - 1), b = Math.min(seg, i + 1);
      let tx = cx[b] - cx[a], ty = cy[b] - cy[a], tz = cz[b] - cz[a];
      const tl = Math.hypot(tx, ty, tz) || 1; tx /= tl; ty /= tl; tz /= tl;
      if (i > 0) along += Math.hypot(cx[i] - cx[i - 1], cy[i] - cy[i - 1], cz[i] - cz[i - 1]);
      let sx = -tz, sz = tx; const sy = 0;
      let sl = Math.hypot(sx, sz);
      if (sl < 1e-3) { sx = 1; sz = 0; sl = 1; }
      sx /= sl; sz /= sl;
      const nx = sy * tz - sz * ty, ny = sz * tx - sx * tz, nz = sx * ty - sy * tx;
      const tw = twist + i * 0.35;
      for (let j = 0; j <= ring; j++) {
        const ang = (j / ring) * TAU, c = Math.cos(ang), s = Math.sin(ang);
        const ox = sx * c + nx * s, oy = sy * c + ny * s, oz = sz * c + nz * s;
        const r = rad[i] * (1 + lobes * Math.sin(ang * 3 + tw));
        P[v * 3] = cx[i] + ox * r; P[v * 3 + 1] = cy[i] + oy * r; P[v * 3 + 2] = cz[i] + oz * r;
        N[v * 3] = ox; N[v * 3 + 1] = oy; N[v * 3 + 2] = oz;
        D[v * 2] = fade[i]; D[v * 2 + 1] = along;
        v++;
      }
    }
    g.attributes.position.needsUpdate = true; g.attributes.normal.needsUpdate = true; g.attributes.aData.needsUpdate = true;
  }
}

// ------------------------------------------------------------------ Current (steered stream)

const HIST = 48, HIST_DT = 1 / 60;

interface Stream {
  id: number; on: boolean; seen: number; t: number; tube: Tube; head: THREE.Mesh;
  hx: number; hy: number; hz: number; x: number; y: number; z: number; tx: number; ty: number; tz: number; r: number; tr: number;
  hist: Float32Array; histN: number; acc: number; remote: boolean;
}

// ------------------------------------------------------------------ Water Whip

interface Whip { tube: Tube; t: number; on: boolean; hx: number; hy: number; hz: number; ex: number; ey: number; ez: number; side: number; seed: number; tipped: boolean }
interface Crescent { mesh: THREE.Mesh; fade: Fade; t: number; on: boolean; x: number; y: number; z: number; dx: number; dy: number; dz: number }
const WHIP_EXT = 0.13, WHIP_LIFE = 0.34, CRES_LIFE = 0.42;

// ------------------------------------------------------------------ Surf riders

interface Rider {
  id: number; on: boolean; seen: number; remote: boolean;
  x: number; y: number; z: number; dx: number; dz: number; spd: number; big: number; carve: number;
  vis: number; h: number; wakeT: number;
  swell: THREE.Mesh; swellFade: Fade; crest: THREE.Mesh; crestFade: Fade;
}

/** The surf swell: a mound under the rider with curling bow-wave fins on both sides, trailing back into a wake. */
function swellGeometry(): THREE.BufferGeometry {
  // right half of the cross-section from the centre to the fin lip: (x, y); first 6 = mound, rest = fin
  const half = [[0, 1.0], [0.28, 0.95], [0.52, 0.76], [0.72, 0.46], [0.88, 0.2], [1.0, 0.1], [1.1, 0.32], [1.24, 0.6], [1.42, 0.8], [1.62, 0.8], [1.76, 0.6]];
  const cs: number[][] = [];
  for (let i = half.length - 1; i > 0; i--) cs.push([-half[i][0], half[i][1], i]);
  for (let i = 0; i < half.length; i++) cs.push([half[i][0], half[i][1], i]);
  const C = cs.length, R = 30;
  const pos: number[] = [], uvs: number[] = [], idx: number[] = [];
  for (let r = 0; r <= R; r++) {
    const v = r / R;
    // the crest sits just ahead of the rider (z = 1.1) so it shows at the bottom of the first-person view
    const z = 3.3 - v * 9.8, zp = 1.1;
    const mH = z > zp ? 1.12 * Math.max(0, 1 - ((z - zp) / 2.2) ** 2) : z > -0.5 ? 1.12 - (zp - z) * 0.1 : 0.96 * Math.exp((z + 0.5) * 0.33);
    const finH = (z > 1.3 ? Math.max(0, 1 - ((z - 1.3) / 1.9) ** 2) : Math.exp((z - 1.3) * 0.26)) * 0.95;
    const w = 0.66 + Math.max(0, -z) * 0.15 - Math.max(0, z - 1) * 0.12;
    const spread = 1 + Math.max(0, 1.3 - z) * 0.11;
    for (let c = 0; c < C; c++) {
      const [x, y, k] = cs[c];
      const fin = k >= 6;
      const ax = Math.abs(x);
      const xx = Math.sign(x) * (fin ? w + (ax - 1) * w * spread * 1.2 + (ax - 1) * 0.5 : ax * w);
      const yy = k === 5 ? 0.1 * mH : fin ? y * finH : y * mH;
      pos.push(xx, yy, z);
      uvs.push(v, c / (C - 1));
    }
  }
  for (let r = 0; r < R; r++) for (let c = 0; c < C - 1; c++) { const a = r * C + c, b = a + C; idx.push(a, b, a + 1, b, b + 1, a + 1); }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  return g;
}

/** Riptide's breaking crest: back slope rising to a lip that curls forward, extruded across; ends trail back. */
function crestGeometry(): THREE.BufferGeometry {
  const prof = new THREE.CatmullRomCurve3([
    [-2.2, 0], [-1.5, 0.2], [-0.8, 0.5], [-0.25, 0.8], [0.15, 0.97], [0.55, 1.02], [0.9, 0.9], [1.08, 0.68], [1.02, 0.46], [0.84, 0.36],
  ].map(([z, y]) => new THREE.Vector3(0, y, z))).getPoints(24);
  const W = 30, P = prof.length;
  const pos: number[] = [], uvs: number[] = [], idx: number[] = [];
  for (let i = 0; i <= W; i++) {
    const x = i / W - 0.5;
    const lag = (x * 2) ** 2;
    for (let j = 0; j < P; j++) {
      pos.push(x, prof[j].y * (1 - lag * 0.45), prof[j].z - lag * 1.6);
      uvs.push(i / W, j / (P - 1));
    }
  }
  for (let i = 0; i < W; i++) for (let j = 0; j < P - 1; j++) { const a = i * P + j, b = a + P; idx.push(a, b, a + 1, b, b + 1, a + 1); }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  return g;
}

/** The wide whip: a crescent band of water, convex side forward (+z), leading edge at v = 1. */
function crescentGeometry(): THREE.BufferGeometry {
  const A = 28, Rr = 6;
  const pos: number[] = [], uvs: number[] = [], idx: number[] = [];
  for (let i = 0; i <= A; i++) {
    const u = i / A, ph = (u - 0.5) * 2.3;
    const span = Math.sin(Math.PI * u) ** 0.8;
    for (let j = 0; j <= Rr; j++) {
      const v = j / Rr;
      // a leaning wall of water: rises from the inner base to a lip that tips forward
      const rr = 1 - 0.3 * span * (1 - v) + 0.12 * span * v * v;
      const y = span * 0.62 * Math.sin(v * Math.PI * 0.55);
      pos.push(Math.sin(ph) * rr, y, Math.cos(ph) * rr);
      uvs.push(u, v);
    }
  }
  for (let i = 0; i < A; i++) for (let j = 0; j < Rr; j++) { const a = i * (Rr + 1) + j, b = a + Rr + 1; idx.push(a, b, a + 1, b, b + 1, a + 1); }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  return g;
}

// ------------------------------------------------------------------ the bundle a kit owns

/** Draws every water projectile (mine and teammates') as a slug of water. One WaterFx owns this. */
interface ProjLike { el: number; x: number; y: number; z: number; vx: number; vy: number; vz: number; r: number; scale: number; life: number }
let slugOwner: WaterFx | null = null, slugOwnerT = 0;

export class WaterFx {
  drops: WaterParts; spray: WaterParts; mist: WaterParts;
  crowns: Crowns; decals: Decals;
  private streams: Stream[] = [];
  private whips: Whip[] = [];
  private crescents: Crescent[] = [];
  private riders: Rider[] = [];
  private clock = 0;
  /** Hide the shared Vfx surf columns (called every frame; the kit swaps their look for the swell). */
  hideColumns: () => void = () => {};
  /** All live projectiles (filtered to water when drawn). */
  projs: () => ProjLike[] = () => [];
  private slugs: THREE.InstancedMesh;
  /** Frames left drawing every pooled mesh once out of sight, so their shaders compile now and not on first use. */
  private warm = 3;

  constructor(private scene: THREE.Scene, private ground: (x: number, z: number) => number) {
    const ico = new THREE.IcosahedronGeometry(1, 1);
    const puff = new THREE.IcosahedronGeometry(1, 2);
    this.drops = new WaterParts(scene, ico, dropMaterial(), 900, 'stretch', ground);
    this.spray = new WaterParts(scene, new THREE.PlaneGeometry(1, 1), puffSpriteMaterial(0xf6fdff, 0x7fb6dc, 0.9, true), 420, 'sprite', ground);
    this.mist = new WaterParts(scene, new THREE.PlaneGeometry(1, 1), puffSpriteMaterial(0xf2faff, 0xa9c8de, 0.4, true), 90, 'sprite', ground);
    this.crowns = new Crowns(scene, 24);
    this.decals = new Decals(scene, 140);
    const sp = [[0, -1.0], [0.12, -0.75], [0.3, -0.45], [0.55, -0.12], [0.8, 0.18], [0.92, 0.4], [0.85, 0.6], [0.55, 0.8], [0, 0.9]].map(([r, y]) => new THREE.Vector2(r, y));
    this.slugs = new THREE.InstancedMesh(new THREE.LatheGeometry(sp, 14), slugMaterial(), 96);
    this.slugs.count = 0; this.slugs.frustumCulled = false; this.slugs.renderOrder = 5;
    this.slugs.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scene.add(this.slugs);

    const streamMat = tubeMaterial(0.35, 1.6, 4.5), headMat = headMaterial(), headGeo = new THREE.IcosahedronGeometry(1, 4);
    for (let i = 0; i < 3; i++) {
      const head = new THREE.Mesh(headGeo, headMat);
      head.visible = false; head.frustumCulled = false; head.renderOrder = 5;
      scene.add(head);
      this.streams.push({ id: -1, on: false, seen: 0, t: 0, tube: new Tube(scene, streamMat, 44, 12), head, hx: 0, hy: 0, hz: 0, x: 0, y: 0, z: 0, tx: 0, ty: 0, tz: 0, r: 0.5, tr: 0.5, hist: new Float32Array(HIST * 3), histN: 0, acc: 0, remote: false });
    }
    const whipMat = tubeMaterial(0.3, 1.3, 7);
    for (let i = 0; i < 6; i++) this.whips.push({ tube: new Tube(scene, whipMat, 28, 9), t: 9, on: false, hx: 0, hy: 0, hz: 0, ex: 0, ey: 0, ez: 0, side: 1, seed: 0, tipped: true });
    const cg = crescentGeometry();
    for (let i = 0; i < 3; i++) {
      const fade = mkFade();
      const mat = sheetMaterial(fade, 3, 0.05,
        (u, v) => smoothstep(0.55, 0.95, v).add(smoothstep(0.25, 0.0, abs(u.sub(0.5)).sub(0.25)).mul(0)),
        (u, v, n) => smoothstep(0.0, 0.12, u.mul(float(1).sub(u)).mul(4).sub(0.05).add(n.mul(0.08))).mul(smoothstep(0.0, 0.25, v.add(0.05))), 0.5, 2.0);
      const mesh = new THREE.Mesh(cg, mat);
      mesh.visible = false; mesh.frustumCulled = false; mesh.renderOrder = 5;
      scene.add(mesh);
      this.crescents.push({ mesh, fade, t: 9, on: false, x: 0, y: 0, z: 0, dx: 0, dy: 0, dz: 1 });
    }
    const sg = swellGeometry(), crg = crestGeometry();
    for (let i = 0; i < 3; i++) {
      const swellFade = mkFade(), crestFade = mkFade();
      // swell: uv.x = along (0 front .. 1 back), uv.y = across (0 left lip .. 1 right lip)
      const swellMat = sheetMaterial(swellFade, 5, 0.07,
        (u, v, n) => {
          const lip = abs(v.mul(2).sub(1));
          return smoothstep(0.84, 0.97, lip.add(n.mul(0.06))).add(smoothstep(0.12, 0.0, u).mul(0.8)).add(smoothstep(0.5, 1.0, u).mul(0.5));
        },
        (u, v, n) => smoothstep(1.0, 0.55, u.add(n.mul(0.15))).mul(smoothstep(1.0, 0.97, abs(v.mul(2).sub(1)))), 0.3, 1.2);
      const swell = new THREE.Mesh(sg, swellMat);
      swell.visible = false; swell.frustumCulled = false; swell.renderOrder = 3;
      // crest: uv.x = across, uv.y = up the profile (1 = the lip)
      const crestMat = sheetMaterial(crestFade, 4, 0.1,
        (u, v, n) => smoothstep(0.72, 0.9, v.add(n.mul(0.08))).add(smoothstep(0.2, 0.0, v).mul(0.6)),
        (u, v, n) => smoothstep(0.02, 0.3, u.add(n.mul(0.08))).mul(smoothstep(0.98, 0.7, u.sub(n.mul(0.08)))), 1.2, 3.2);
      const crest = new THREE.Mesh(crg, crestMat);
      crest.visible = false; crest.frustumCulled = false; crest.renderOrder = 3;
      scene.add(swell, crest);
      this.riders.push({ id: -1, on: false, seen: 0, remote: false, x: 0, y: 0, z: 0, dx: 0, dz: 1, spd: 0, big: 0, carve: 0, vis: 0, h: 1.25, wakeT: 0, swell, swellFade, crest, crestFade });
    }
  }

  private g(x: number, z: number, y: number): number {
    const g = this.ground(x, z);
    return g < -50 || g > y + 1 ? y - 1.2 : g;
  }

  // ---------------------------------------------------------------- one-shot effects

  /** A splash: crown of water, droplets, spray, foam ring on the ground, a breath of mist. */
  splash(x: number, y: number, z: number, r: number, big = false): void {
    const g = this.ground(x, z);
    const onGround = g > -50 && y - g < 1.6;
    const by = onGround ? g : y;
    if (onGround) {
      this.crowns.add(x, by, z, r * 0.6, 0.45 + r * 0.22, 0.5 + r * 0.04);
      if (big) this.crowns.add(x, by, z, r * 0.3, 1.1 + r * 0.55, 0.7);
      this.decals.add(x, by, z, r * 1.25, 0.9 + r * 0.1, 1);
      this.decals.add(x, by, z, r * 0.85, 2.4, 0, rnd() * 6, 1);
    }
    const n = Math.round(16 + r * 9);
    for (let i = 0; i < n; i++) {
      const a = rnd() * TAU, sp = (2 + r * 1.5) * (0.5 + rnd() * 0.7);
      const ox = Math.cos(a) * r * 0.5, oz = Math.sin(a) * r * 0.5;
      this.drops.add(x + ox, by + 0.15, z + oz, Math.cos(a) * sp, 3.5 + rnd() * (4 + r * 1.4), Math.sin(a) * sp, 0.7 + rnd() * 0.4, 0.035 + rnd() * 0.05, 16);
    }
    for (let i = 0; i < 4 + r * 1.5; i++) {
      const a = rnd() * TAU, sp = r * (0.9 + rnd());
      this.spray.add(x + Math.cos(a) * r * 0.55, by + 0.1 + rnd() * 0.2, z + Math.sin(a) * r * 0.55, Math.cos(a) * sp, 0.8 + rnd() * 1.6, Math.sin(a) * sp, 0.5 + rnd() * 0.35, 0.09 + rnd() * 0.035 * r, 1.5, 2.6, 1.2);
    }
    for (let i = 0; i < (big ? 3 : 1); i++) this.mist.add(x + (rnd() - 0.5) * r, by + 0.4 + rnd() * r * 0.2, z + (rnd() - 0.5) * r, (rnd() - 0.5) * 1.5, 0.5, (rnd() - 0.5) * 1.5, 1.1, 0.4 + r * 0.18, 0, 1.5, 1.6);
  }

  /** A hit: a small burst of droplets and a foam puff, thrown along (dx, dz). */
  hit(x: number, y: number, z: number, dx = 0, dz = 0, s = 1): void {
    for (let i = 0; i < 12 * s; i++) {
      const a = rnd() * TAU, sp = 2 + rnd() * 3;
      this.drops.add(x, y, z, Math.cos(a) * sp + dx * 4, 1.5 + rnd() * 4, Math.sin(a) * sp + dz * 4, 0.55 + rnd() * 0.3, 0.045 + rnd() * 0.05, 15);
    }
    for (let i = 0; i < 3 * s; i++) this.spray.add(x, y, z, (rnd() - 0.5) * 2 + dx * 2, 0.5 + rnd(), (rnd() - 0.5) * 2 + dz * 2, 0.45, 0.2 + rnd() * 0.12 * s, 0, 3, 1.6);
    const g = this.ground(x, z);
    if (g > -50 && y - g < 0.8) { this.crowns.add(x, g, z, 0.35 * s, 0.45 * s, 0.38); this.decals.add(x, g, z, 0.9 * s, 0.7, 1); }
  }

  // ---------------------------------------------------------------- Current

  /** Draw a stream this frame. Local: call every frame with `snap`. Remote: call on each network update. */
  stream(id: number, hx: number, hy: number, hz: number, x: number, y: number, z: number, r: number, snap: boolean): void {
    let s = this.streams.find((q) => q.on && q.id === id);
    if (!s) {
      s = this.streams.find((q) => !q.on) ?? this.streams[0];
      s.id = id; s.on = true; s.t = 0; s.histN = 0; s.acc = 0; s.x = x; s.y = y; s.z = z; s.r = r;
      s.tube.mesh.visible = s.head.visible = true;
    }
    s.remote = !snap; s.seen = 0;
    s.hx = hx; s.hy = hy; s.hz = hz; s.tx = x; s.ty = y; s.tz = z; s.tr = r;
    if (snap) { s.x = x; s.y = y; s.z = z; s.r = r; }
  }

  /** The stream crashes down: splash and the body dumps its water. */
  streamEnd(id: number, power: number): void {
    const s = this.streams.find((q) => q.on && q.id === id);
    if (!s) return;
    const t = s.tube;
    for (let i = 2; i <= t.seg; i += 2) {
      for (let k = 0; k < 2; k++) this.drops.add(t.cx[i] + (rnd() - 0.5) * 0.3, t.cy[i], t.cz[i] + (rnd() - 0.5) * 0.3, (rnd() - 0.5) * 2, -1 - rnd() * 2, (rnd() - 0.5) * 2, 0.8, 0.02 + rnd() * 0.035 * (1 - i / t.seg) + 0.015, 14);
    }
    this.splash(s.x, s.y, s.z, 1.4 + power * 1.6, true);
    s.on = false; t.mesh.visible = s.head.visible = false;
  }

  private updateStreams(dt: number): void {
    for (const s of this.streams) {
      if (!s.on) continue;
      s.seen += dt; s.t += dt;
      if (s.seen > (s.remote ? 0.4 : 0.3)) { s.on = false; s.tube.mesh.visible = s.head.visible = false; continue; }
      if (s.remote) {
        const k = Math.min(1, dt * 14);
        s.x += (s.tx - s.x) * k; s.y += (s.ty - s.y) * k; s.z += (s.tz - s.z) * k; s.r += (s.tr - s.r) * k;
      }
      // record the head's path
      s.acc += dt;
      while (s.acc >= HIST_DT) {
        s.acc -= HIST_DT;
        s.hist.copyWithin(3, 0, (HIST - 1) * 3);
        s.hist[0] = s.x; s.hist[1] = s.y; s.hist[2] = s.z;
        s.histN = Math.min(HIST, s.histN + 1);
      }
      if (s.histN === 0) { s.hist[0] = s.x; s.hist[1] = s.y; s.hist[2] = s.z; s.histN = 1; }
      const t = s.tube, grow = Math.min(1, s.t / 0.12);
      for (let i = 0; i <= t.seg; i++) {
        const u = i / t.seg;
        // sample the path back in time; blend into the palm toward the tail
        const f = Math.min(s.histN - 1, u * 0.34 / HIST_DT);
        const a = Math.floor(f), b = Math.min(s.histN - 1, a + 1), w = f - a;
        let px = s.hist[a * 3] + (s.hist[b * 3] - s.hist[a * 3]) * w;
        let py = s.hist[a * 3 + 1] + (s.hist[b * 3 + 1] - s.hist[a * 3 + 1]) * w;
        let pz = s.hist[a * 3 + 2] + (s.hist[b * 3 + 2] - s.hist[a * 3 + 2]) * w;
        if (i === 0) { px = s.x; py = s.y; pz = s.z; }
        const hb = u * u * (3 - 2 * u);
        const sag = Math.sin(Math.PI * u) * 0.35;
        const wig = Math.sin(u * 9 - this.clock * 11) * 0.12 * Math.sin(Math.PI * u);
        t.cx[i] = px + (s.hx - px) * hb + wig;
        t.cy[i] = py + (s.hy - py) * hb - sag + wig * 0.5;
        t.cz[i] = pz + (s.hz - pz) * hb;
        const body = 1 - u;
        t.rad[i] = s.r * (0.16 + 0.62 * body * body + 0.12 * Math.sin(u * 14 - this.clock * 16) * body) * grow;
        t.fade[i] = Math.min(1, (1 - u) * 6);
      }
      t.write(-this.clock * 9, 0.18);
      s.head.position.set(s.x, s.y, s.z);
      s.head.scale.setScalar(s.r * 1.05 * grow);
      s.head.rotation.set(this.clock * 2.1, this.clock * 3.3, 0);
      // shed droplets and spray from the head, a few along the body
      const vx = (s.hist[0] - s.hist[3]) / HIST_DT, vy = (s.hist[1] - s.hist[4]) / HIST_DT, vz = (s.hist[2] - s.hist[5]) / HIST_DT;
      if (rnd() < dt * 40) {
        const a = rnd() * TAU, sp = 1.5 + rnd() * 2.5;
        this.drops.add(s.x + Math.cos(a) * s.r * 0.8, s.y, s.z + Math.sin(a) * s.r * 0.8, Math.cos(a) * sp - vx * 0.15, 1 + rnd() * 2.5, Math.sin(a) * sp - vz * 0.15, 0.6, 0.04 + rnd() * 0.06, 14);
      }
      if (rnd() < dt * 9) this.spray.add(s.x, s.y + s.r * 0.4, s.z, -vx * 0.1 + (rnd() - 0.5), 0.6, -vz * 0.1 + (rnd() - 0.5), 0.45, s.r * 0.45, 0, 2, 1.2);
      if (rnd() < dt * 18) {
        const i = 4 + Math.floor(rnd() * (t.seg - 12));
        this.drops.add(t.cx[i], t.cy[i] - t.rad[i] * 0.7, t.cz[i], (rnd() - 0.5) * 0.6 + vx * 0.05, -0.5, (rnd() - 0.5) * 0.6 + vz * 0.05, 0.5, 0.03 + rnd() * 0.04, 14);
      }
      void vy;
    }
  }

  // ---------------------------------------------------------------- Water Whip

  /** A lash of water from the hand (h) to the target (e). `side` = which way it swings (+1/-1). */
  whip(hx: number, hy: number, hz: number, ex: number, ey: number, ez: number, side: number, wide: boolean): void {
    const w = this.whips.find((q) => !q.on) ?? this.whips[0];
    // reach at most 16 m: the projectile carries the rest
    let dx = ex - hx, dy = ey - hy, dz = ez - hz;
    const l = Math.hypot(dx, dy, dz) || 1, L = Math.min(l, 11);
    dx /= l; dy /= l; dz /= l;
    w.on = true; w.t = 0; w.tipped = false; w.side = side; w.seed = rnd() * 6;
    w.hx = hx; w.hy = hy; w.hz = hz; w.ex = hx + dx * L; w.ey = hy + dy * L; w.ez = hz + dz * L;
    w.tube.mesh.visible = true;
    // water leaves the palm
    for (let i = 0; i < 5; i++) this.drops.add(hx, hy, hz, dx * 6 + (rnd() - 0.5) * 2, dy * 6 + rnd() * 1.5, dz * 6 + (rnd() - 0.5) * 2, 0.35, 0.03 + rnd() * 0.03, 12);
    if (wide) {
      const c = this.crescents.find((q) => !q.on) ?? this.crescents[0];
      c.on = true; c.t = 0; c.x = hx; c.y = hy - 0.75; c.z = hz; c.dx = dx; c.dy = dy; c.dz = dz;
      c.mesh.visible = true;
    }
  }

  private updateWhips(dt: number): void {
    for (const w of this.whips) {
      if (!w.on) continue;
      w.t += dt;
      if (w.t >= WHIP_LIFE) { w.on = false; w.tube.mesh.visible = false; continue; }
      const ext = Math.min(1, w.t / WHIP_EXT);
      const e = 1 - (1 - ext) * (1 - ext);
      const after = Math.max(0, w.t - WHIP_EXT) / (WHIP_LIFE - WHIP_EXT);
      const tail = Math.min(1, after * 1.1) ** 1.4;
      const dx = w.ex - w.hx, dy = w.ey - w.hy, dz = w.ez - w.hz;
      const len = Math.hypot(dx, dy, dz) || 1;
      let sx = -dz / len, sz = dx / len; const sl = Math.hypot(sx, sz) || 1; sx /= sl; sz /= sl;
      // bend: swings in from the side and a little over the top
      const bend = Math.min(1.6, len * 0.12) * w.side * (1 - after * 0.6), lift = Math.min(0.6, len * 0.04);
      const t = w.tube;
      for (let i = 0; i <= t.seg; i++) {
        const s = i / t.seg;
        const u = tail + (e - tail) * (1 - s); // i = 0 is the tip
        const arc = 4 * u * (1 - u);
        const ripple = Math.sin(u * 14 - w.t * 40 + w.seed) * 0.08 * arc;
        t.cx[i] = w.hx + dx * u + sx * (bend * arc + ripple);
        t.cy[i] = w.hy + dy * u + lift * arc - after * after * 1.2 * u + ripple;
        t.cz[i] = w.hz + dz * u + sz * (bend * arc + ripple);
        const fat = Math.sin(Math.PI * Math.min(1, 0.06 + s * 0.94));
        t.rad[i] = (0.04 + 0.13 * fat * (0.35 + 0.65 * s)) * (1 - after * 0.5) * (0.6 + 0.4 * Math.min(1, len / 8));
        t.fade[i] = (1 - after * after) * Math.min(1, s * 8 + 0.3);
      }
      t.write(w.t * 30, 0.22);
      if (!w.tipped && ext >= 1) {
        w.tipped = true;
        const tx = t.cx[0], ty = t.cy[0], tz = t.cz[0];
        for (let i = 0; i < 9; i++) this.drops.add(tx, ty, tz, (dx / len) * 7 + (rnd() - 0.5) * 4, (dy / len) * 7 + rnd() * 3, (dz / len) * 7 + (rnd() - 0.5) * 4, 0.5, 0.04 + rnd() * 0.05, 14);
        this.spray.add(tx, ty, tz, (dx / len) * 3, 0.4, (dz / len) * 3, 0.4, 0.28, 0, 3, 1.5);
      }
      // the lash sheds water as it falls apart
      if (after > 0 && rnd() < dt * 50) {
        const i = Math.floor(rnd() * t.seg);
        this.drops.add(t.cx[i], t.cy[i], t.cz[i], (rnd() - 0.5) * 1.5, -0.5 - rnd(), (rnd() - 0.5) * 1.5, 0.5, 0.03 + rnd() * 0.04, 14);
      }
    }
    for (const c of this.crescents) {
      if (!c.on) continue;
      c.t += dt;
      if (c.t >= CRES_LIFE) { c.on = false; c.mesh.visible = false; continue; }
      const k = c.t / CRES_LIFE;
      const R = 1.1 + k * 2.6;
      const d = 30 * c.t;
      c.mesh.position.set(c.x + c.dx * (d - R + 0.6), c.y + c.dy * (d - R + 0.6), c.z + c.dz * (d - R + 0.6));
      c.mesh.quaternion.setFromEuler(_e.set(-Math.asin(Math.max(-1, Math.min(1, c.dy))) * 0.5, Math.atan2(c.dx, c.dz), 0, 'YXZ'));
      c.mesh.scale.set(R * 1.05, 0.8 + R * 0.35, R);
      c.fade.value = Math.min(1, c.t * 14) * (1 - k * k);
      if (rnd() < dt * 60) {
        const a = (rnd() - 0.5) * 2.0;
        _d.set(Math.sin(a) * R, 0.1, Math.cos(a) * R).applyQuaternion(c.mesh.quaternion).add(c.mesh.position);
        this.drops.add(_d.x, _d.y, _d.z, c.dx * 14 + (rnd() - 0.5) * 3, 1 + rnd() * 2, c.dz * 14 + (rnd() - 0.5) * 3, 0.45, 0.04 + rnd() * 0.05, 14);
      }
    }
  }

  // ---------------------------------------------------------------- Surf / Riptide

  /** A surfer this frame (feet at y). Local: call every frame with snap. Remote: call on each network update. */
  ride(id: number, x: number, y: number, z: number, dx: number, dz: number, spd: number, big: boolean, carve: number, snap: boolean): void {
    let r = this.riders.find((q) => q.on && q.id === id);
    if (!r) {
      r = this.riders.find((q) => !q.on) ?? this.riders[0];
      r.id = id; r.on = true; r.vis = 0; r.x = x; r.y = y; r.z = z; r.wakeT = 0; r.big = big ? 1 : 0;
      r.h = Math.max(0.6, y - this.g(x, z, y));
      r.swell.visible = true;
    }
    r.remote = !snap; r.seen = 0;
    if (snap || Math.hypot(x - r.x, z - r.z) > 6) { r.x = x; r.y = y; r.z = z; }
    else { r.x += (x - r.x) * 0.5; r.y += (y - r.y) * 0.5; r.z += (z - r.z) * 0.5; }
    const l = Math.hypot(dx, dz) || 1;
    r.dx = dx / l; r.dz = dz / l; r.spd = spd; r.carve = carve;
    if (big) r.big = 1;
    else r.big = Math.max(0, r.big);
  }

  private updateRiders(dt: number): void {
    for (const r of this.riders) {
      if (!r.on) continue;
      r.seen += dt;
      const alive = r.seen < 0.3;
      r.vis = alive ? Math.min(1, r.vis + dt * 6) : r.vis - dt * 3;
      if (!alive && r.big > 0) r.big = Math.max(0, r.big - dt * 2);
      if (r.vis <= 0) { r.on = false; r.swell.visible = r.crest.visible = false; continue; }
      if (r.remote && alive) { r.x += r.dx * r.spd * dt; r.z += r.dz * r.spd * dt; }
      const g = this.g(r.x, r.z, r.y);
      r.h += (Math.max(0.5, r.y - g) - r.h) * Math.min(1, dt * 10);
      const yaw = Math.atan2(r.dx, r.dz);
      const grow = 1 - (1 - r.vis) ** 2;
      const wob = 1 + Math.sin(this.clock * 7) * 0.04;
      const W = (1 + r.big * 0.9) * (0.85 + Math.min(1, r.spd / 25) * 0.35);
      r.swell.position.set(r.x, g, r.z);
      r.swell.rotation.set(0, yaw, r.carve * 0.18);
      r.swell.scale.set(W * grow, r.h * grow * wob, (1 + r.big * 0.6) * (0.8 + r.spd / 60));
      r.swellFade.value = r.vis;
      r.crest.visible = r.big > 0.01;
      if (r.crest.visible) {
        const H = r.h + 0.35;
        r.crest.position.set(r.x - r.dx * 0.9, g, r.z - r.dz * 0.9);
        r.crest.rotation.set(0, yaw, 0);
        r.crest.scale.set(7.5 * grow, H * grow * (1 + Math.sin(this.clock * 5) * 0.03), 2.3);
        r.crestFade.value = r.big * r.vis;
      }
      if (!alive) continue;
      // foam wake left on the ground
      r.wakeT -= dt;
      if (r.wakeT <= 0) {
        r.wakeT = 0.05;
        const s = 0.9 + r.spd * 0.03 + r.big * 1.6;
        this.decals.add(r.x - r.dx * 1.2, g, r.z - r.dz * 1.2, s, 1.6 + r.big, 0, yaw, 1.5);
      }
      // spray off the fins, heavier on the outside of a carve; mist off the back
      const sx = r.dz, sz = -r.dx; // right side
      const n = Math.round((1 + Math.abs(r.carve) * 3 + r.big * 4) * dt * 30 * (0.6 + rnd() * 0.8));
      for (let i = 0; i < n; i++) {
        const side = r.carve > 0.15 ? -1 : r.carve < -0.15 ? 1 : (rnd() < 0.5 ? -1 : 1);
        const wd = 1.35 * W, ox = sx * side * wd, oz = sz * side * wd;
        const out = 2 + rnd() * 3 + Math.abs(r.carve) * 4;
        this.drops.add(r.x + ox - r.dx * (0.5 + rnd()), g + r.h * 0.7, r.z + oz - r.dz * (0.5 + rnd()), sx * side * out - r.dx * r.spd * 0.25, 2.5 + rnd() * 3.5, sz * side * out - r.dz * r.spd * 0.25, 0.5 + rnd() * 0.3, 0.025 + rnd() * 0.04, 14);
        if (rnd() < 0.15) this.spray.add(r.x + ox - r.dx * 1.5, g + r.h * 0.5, r.z + oz - r.dz * 1.5, sx * side * out * 0.4 - r.dx * 3, 1 + rnd(), sz * side * out * 0.4 - r.dz * 3, 0.5, 0.13 + rnd() * 0.08 + r.big * 0.12, 0.5, 2.2, 1.3);
      }
      if (r.big > 0.5) {
        // the Riptide lip throws heavy white water ahead and sideways
        for (let i = 0; i < 3; i++) {
          if (rnd() > dt * 5) continue;
          const across = (rnd() - 0.5) * 6;
          const lx = r.x + sx * across + r.dx * 0.3, lz = r.z + sz * across + r.dz * 0.3;
          this.spray.add(lx, g + r.h * 0.9, lz, r.dx * 5 + (rnd() - 0.5) * 2, 1.5 + rnd() * 2, r.dz * 5 + (rnd() - 0.5) * 2, 0.6, 0.2 + rnd() * 0.15, 2, 1.5, 1.1);
          if (rnd() < 0.6) this.drops.add(lx, g + r.h, lz, r.dx * 9, 3 + rnd() * 3, r.dz * 9, 0.6, 0.06 + rnd() * 0.07, 14);
        }
        if (rnd() < dt * 2) this.mist.add(r.x - r.dx * 3 + sx * (rnd() - 0.5) * 5, g + 1.2, r.z - r.dz * 3 + sz * (rnd() - 0.5) * 5, -r.dx * 2, 0.5, -r.dz * 2, 1.0, 0.7, 0, 1.2, 1.3);
      } else if (rnd() < dt * 8) this.spray.add(r.x - r.dx * 2.6, g + r.h * 0.25, r.z - r.dz * 2.6, -r.dx * 2, 0.6, -r.dz * 2, 0.6, 0.18, 0, 2, 1.4);
    }
  }

  private updateSlugs(dt: number): void {
    let n = 0;
    for (const p of this.projs()) {
      if (p.el !== 1 || p.life <= 0 || n >= 96) continue;
      const sp = Math.hypot(p.vx, p.vy, p.vz) || 1;
      const s = p.r * p.scale * 0.85;
      _q.setFromUnitVectors(_up, _d.set(p.vx / sp, p.vy / sp, p.vz / sp));
      _m.compose(_p.set(p.x, p.y, p.z), _q, _s.set(s, s * 2.6, s));
      this.slugs.setMatrixAt(n++, _m);
      if (rnd() < dt * 40) this.drops.add(p.x - p.vx * 0.02 + (rnd() - 0.5) * s, p.y + (rnd() - 0.5) * s, p.z - p.vz * 0.02 + (rnd() - 0.5) * s, p.vx * 0.1 + (rnd() - 0.5) * 1.5, 0.5 + rnd(), p.vz * 0.1 + (rnd() - 0.5) * 1.5, 0.4, 0.025 + rnd() * 0.03, 12);
    }
    this.slugs.count = n;
    if (n) this.slugs.instanceMatrix.needsUpdate = true;
  }

  /** Draw every pool once, far below the world, so the first cast doesn't stall on shader compiles. */
  private warmUp(): void {
    const meshes: THREE.Mesh[] = [this.slugs, this.drops.mesh, this.spray.mesh, this.mist.mesh, this.crowns.mesh, this.decals.mesh];
    for (const s of this.streams) meshes.push(s.tube.mesh, s.head);
    meshes.push(this.whips[0].tube.mesh, this.crescents[0].mesh, this.riders[0].swell, this.riders[0].crest);
    const done = --this.warm <= 0;
    _m.compose(_p.set(0, -9999, 0), _q.identity(), _s.setScalar(0.001));
    for (const m of meshes) {
      if (m instanceof THREE.InstancedMesh) { if (m.count === 0) { if (!done) { m.setMatrixAt(0, _m); m.count = 1; m.instanceMatrix.needsUpdate = true; } } continue; }
      if (done) { m.visible = false; m.position.set(0, 0, 0); continue; }
      m.visible = true; m.position.set(0, -9999, 0);
    }
  }

  update(dt: number): void {
    if (this.warm > 0) { this.warmUp(); return; }
    this.clock += dt;
    this.updateStreams(dt);
    this.updateWhips(dt);
    this.updateRiders(dt);
    this.hideColumns();
    // one live WaterFx draws the bolts; a newer one takes over if the owner stopped ticking (kit swapped)
    const now = performance.now();
    if (!slugOwner || slugOwner === this || now - slugOwnerT > 300) { slugOwner = this; slugOwnerT = now; this.updateSlugs(dt); }
    this.drops.update(dt); this.spray.update(dt); this.mist.update(dt);
    this.crowns.update(dt); this.decals.update(dt);
  }
}
