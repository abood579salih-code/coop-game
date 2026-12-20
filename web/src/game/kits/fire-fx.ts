import * as THREE from 'three/webgpu';
import { nearFade } from '../materials';
import { abs, attribute, clamp, dot, float, mix, modelPosition, mx_noise_float, normalView, positionGeometry, positionLocal, positionView, positionWorld, pow, sin, smoothstep, time, uniform, uv, vec3 } from 'three/tsl';

/**
 * Fire visuals for the Kiln kit: hand-painted hero-shooter flames.
 * Everything here is pooled and allocated once per kit; per-frame code only writes typed arrays and matrices.
 *
 *  FlameParts  instanced lumpy puffs whose colour ramps with age: white-yellow -> orange -> red -> black smoke,
 *              eroded by scrolling noise into tongues (stream, jets, comet trail, explosions).
 *  Embers      tiny additive sparks that rise and flicker.  Ash: grey flakes that tumble down.
 *  Tongues     standing flame tongues (lathe teardrops that sway and lick upward) for fire lines and fronts.
 *  Scorch      charred ground decals with glowing cracks that cool off.
 *  Lash        CPU-built flame ribbons (dark red core + eroded orange sheath) for Ember Lash.
 *  Crest/Ring  flame sheets: the Wildfire breaking wave and the Meteor Drop rolling ring.
 */

const fres = (p: number) => pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), p);
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _p = new THREE.Vector3(), _s = new THREE.Vector3(), _u = new THREE.Vector3(0, 1, 0), _d = new THREE.Vector3(), _e = new THREE.Euler();
const rnd = Math.random;
const mkFade = () => uniform(0);
type Fade = ReturnType<typeof mkFade>;

// ------------------------------------------------------------------ materials

function flamePuffMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y;
  const n = mx_noise_float(positionGeometry.mul(1.8).add(vec3(seed.mul(17), seed.mul(5).sub(time.mul(2.6)), seed.mul(11)))).mul(0.5).add(0.5);
  const f = fres(1.4);
  const a = age.add(f.mul(0.2)).add(n.sub(0.5).mul(0.16));
  const hot = vec3(2.4, 2.0, 1.05), org = vec3(2.2, 0.78, 0.12), red = vec3(1.05, 0.13, 0.03), smk = vec3(0.075, 0.06, 0.055);
  let col = mix(hot, org, smoothstep(0.1, 0.17, a));
  col = mix(col, red, smoothstep(0.36, 0.43, a));
  col = mix(col, smk, smoothstep(0.58, 0.66, a));
  m.colorNode = (col).mul(0.6);
  const smoke = smoothstep(0.58, 0.66, a);
  m.opacityNode = (smoothstep(age.mul(0.8).sub(0.02), age.mul(0.8).add(0.1), n.mul(0.75).add(float(1).sub(f).mul(0.4))).mul(mix(float(1), float(0.72), smoke))).mul(nearFade);
  return m;
}

function emberMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y;
  const flick = sin(time.mul(31).add(seed.mul(60))).mul(0.3).add(0.75);
  m.colorNode = (mix(vec3(4.0, 2.2, 0.6), vec3(2.6, 0.45, 0.06), smoothstep(0.2, 0.7, age)).mul(flick)).mul(0.6);
  m.opacityNode = (float(1).sub(age.mul(age))).mul(nearFade);
  return m;
}

function ashMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y;
  // flakes start with a glowing edge and cool to pale grey
  const glow = smoothstep(0.35, 0.0, age);
  m.colorNode = (mix(mix(vec3(0.62, 0.58, 0.55), vec3(0.26, 0.23, 0.22), seed), vec3(2.6, 0.7, 0.12), glow.mul(0.6))).mul(0.6);
  m.opacityNode = (smoothstep(1.0, 0.75, age).mul(0.9)).mul(nearFade);
  return m;
}

function tongueMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const d = attribute('iData', 'vec4');
  const seed = d.y, height = d.z;
  const h = positionGeometry.y; // 0 base .. 1 tip
  // sway: tip licks sideways, more the taller it is
  const sx = mx_noise_float(vec3(seed.mul(9), time.mul(1.9), 0.5));
  const sz = mx_noise_float(vec3(0.5, time.mul(2.1), seed.mul(7)));
  m.positionNode = positionLocal.add(vec3(sx, 0, sz).mul(h.mul(h).mul(height).mul(0.3)));
  const n = mx_noise_float(vec3(positionGeometry.x.mul(3.2).add(seed.mul(13)), positionGeometry.y.mul(2.4).sub(time.mul(3.4)), positionGeometry.z.mul(3.2))).mul(0.5).add(0.5);
  const f = fres(1.3);
  const g = h.add(n.sub(0.5).mul(0.3)).add(f.mul(0.28));
  const hot = vec3(2.5, 2.05, 1.0), org = vec3(2.3, 0.8, 0.12), red = vec3(1.15, 0.15, 0.03), deep = vec3(0.35, 0.04, 0.02);
  let col = mix(hot, org, smoothstep(0.3, 0.38, g));
  col = mix(col, red, smoothstep(0.62, 0.7, g));
  col = mix(col, deep, smoothstep(0.92, 1.0, g));
  m.colorNode = (col).mul(0.6);
  m.opacityNode = (smoothstep(0.0, 0.1, n.add(0.55).sub(h.mul(0.9)))).mul(nearFade);
  return m;
}

function scorchMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y, glow = d.z;
  const r = uv().sub(0.5).length().mul(2);
  const wp = positionWorld;
  const n = mx_noise_float(vec3(wp.x.mul(1.1), wp.z.mul(1.1), seed.mul(5))).mul(0.5).add(0.5);
  const edge = smoothstep(1.0, 0.62, r.add(n.mul(0.3)));
  const char = mix(vec3(0.025, 0.018, 0.016), vec3(0.1, 0.065, 0.045), n);
  // glowing cracks: zero-crossings of a noise field form a web of lines
  const lines = smoothstep(0.09, 0.0, abs(mx_noise_float(vec3(wp.x.mul(1.5), wp.z.mul(1.5), seed.mul(3)))));
  const cool = float(1).sub(age).pow(2);
  const pulse = sin(time.mul(3).add(seed.mul(20))).mul(0.15).add(0.85);
  m.colorNode = (char.add(vec3(3.6, 1.0, 0.12).mul(lines.mul(glow).mul(cool).mul(pulse).mul(smoothstep(1.0, 0.3, r))))).mul(0.6);
  m.opacityNode = (edge.mul(smoothstep(1.0, 0.7, age)).mul(0.92)).mul(nearFade);
  return m;
}

function lashSheathMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const s = uv().x, fade = uv().y;
  const n = mx_noise_float(vec3(positionWorld.x.mul(2.6), positionWorld.y.mul(2.6).sub(time.mul(5)), positionWorld.z.mul(2.6))).mul(0.5).add(0.5);
  const f = fres(1.3);
  let col = mix(vec3(2.6, 2.0, 0.75), vec3(2.4, 0.82, 0.12), smoothstep(0.42, 0.52, n.add(f.mul(0.3))));
  col = mix(col, vec3(1.1, 0.13, 0.03), smoothstep(0.55, 0.75, f.add(s.mul(0.2))));
  m.colorNode = (col).mul(0.6);
  m.opacityNode = (smoothstep(0.0, 0.12, n.add(fade.mul(0.95)).sub(0.6).sub(s.mul(0.18))).mul(clamp(fade.mul(3), 0, 1))).mul(nearFade);
  return m;
}

function lashCoreMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const fade = uv().y;
  const f = fres(2);
  m.colorNode = (mix(vec3(0.9, 0.07, 0.02), vec3(2.2, 0.5, 0.06), f)).mul(0.6);
  m.opacityNode = (clamp(fade.mul(1.6), 0, 1)).mul(nearFade);
  return m;
}

/** Flame sheet (wildfire crest, rolling ring). uv.y 0 = base .. 1 = lip; uv.x across. `wrap` = closed loop (no side fade). */
function sheetMaterial(fade: Fade, wrap: boolean): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const u = uv();
  const along = u.y, across = u.x;
  const k = wrap ? 40 : 14;
  const n = mx_noise_float(vec3(across.mul(k), along.mul(3).sub(time.mul(3.4)), time.mul(0.4))).mul(0.5).add(0.5);
  const n2 = mx_noise_float(vec3(across.mul(k * 2.2), along.mul(6).sub(time.mul(6)), 3.0)).mul(0.5).add(0.5);
  const g = along.add(n.sub(0.5).mul(0.35));
  let col = mix(vec3(2.5, 2.05, 1.0), vec3(2.3, 0.8, 0.12), smoothstep(0.26, 0.34, g));
  col = mix(col, vec3(1.15, 0.15, 0.03), smoothstep(0.6, 0.68, g));
  col = mix(col, vec3(0.3, 0.04, 0.02), smoothstep(0.9, 0.98, g));
  m.colorNode = (col).mul(0.6);
  const sides = wrap ? float(1) : smoothstep(0.0, 0.14, across.add(n.mul(0.06))).mul(smoothstep(1.0, 0.86, across.sub(n.mul(0.06))));
  m.opacityNode = (smoothstep(0.0, 0.1, n.mul(0.6).add(n2.mul(0.4)).add(0.78).sub(along.mul(0.95))).mul(sides).mul(fade)).mul(nearFade);
  return m;
}

// ------------------------------------------------------------------ instanced particle set

/** Pooled instanced particles with a per-instance `iData` (age 0..1, seed, extra, 0). */
export class FireParts {
  readonly mesh: THREE.InstancedMesh;
  private x: Float32Array; private y: Float32Array; private z: Float32Array;
  private vx: Float32Array; private vy: Float32Array; private vz: Float32Array;
  private life: Float32Array; private max: Float32Array; private size: Float32Array;
  private grav: Float32Array; private drag: Float32Array; private grow: Float32Array; private seed: Float32Array; private floor: Float32Array;
  private data: THREE.InstancedBufferAttribute;
  private next = 0;
  alive = 0;

  constructor(scene: THREE.Scene, geo: THREE.BufferGeometry, mat: THREE.Material, private cap: number, private mode: 'stretch' | 'spin' | 'round', private ground?: (x: number, z: number) => number) {
    const g = geo.clone();
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, mat, cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false;
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.vx = f(); this.vy = f(); this.vz = f();
    this.life = f(); this.max = f(); this.size = f(); this.grav = f(); this.drag = f(); this.grow = f(); this.seed = f(); this.floor = f();
  }

  /** grav > 0 falls, < 0 rises. grow = extra size multiple over life. floor = lowest y (flames pile on the ground). */
  add(x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, size: number, grav = 0, drag = 0, grow = 0, floor = -1e9): void {
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y; this.z[i] = z; this.vx[i] = vx; this.vy[i] = vy; this.vz[i] = vz;
    this.life[i] = life; this.max[i] = life; this.size[i] = size; this.grav[i] = grav; this.drag[i] = drag; this.grow[i] = grow;
    this.seed[i] = rnd(); this.floor[i] = floor;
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
      const age = 1 - this.life[i] / this.max[i];
      let s = this.size[i] * (1 + age * this.grow[i]);
      if (this.grav[i] > 0 && this.ground) {
        const g = this.ground(this.x[i], this.z[i]);
        if (this.y[i] < g + 0.03) { this.y[i] = g + 0.03; this.vy[i] = 0; this.vx[i] *= 0.5; this.vz[i] *= 0.5; }
      } else if (this.y[i] < this.floor[i] + s * 0.45) {
        // flames hitting the ground spread out along it
        this.y[i] = this.floor[i] + s * 0.45;
        if (this.vy[i] < 0) { const k = -this.vy[i] * 0.5; this.vy[i] = 0.5; const h = Math.hypot(this.vx[i], this.vz[i]) || 1; this.vx[i] += (this.vx[i] / h) * k; this.vz[i] += (this.vz[i] / h) * k; }
      }
      if (this.mode === 'round') s *= age < 0.08 ? 0.4 + age * 7.5 : 1;
      _p.set(this.x[i], this.y[i], this.z[i]);
      if (this.mode === 'stretch') {
        const sp = Math.hypot(this.vx[i], this.vy[i], this.vz[i]);
        if (sp > 0.01) _q.setFromUnitVectors(_u, _d.set(this.vx[i] / sp, this.vy[i] / sp, this.vz[i] / sp)); else _q.identity();
        _s.set(s, s * Math.min(4, 1 + sp * 0.12), s);
      } else if (this.mode === 'spin') {
        const r = this.seed[i] * 40 + age * 9;
        _q.setFromEuler(_e.set(r, r * 0.7, r * 0.3));
        _s.setScalar(s);
      } else {
        _q.setFromEuler(_e.set(this.seed[i] * 6, this.seed[i] * 17, 0));
        _s.set(s, s * 1.15, s);
      }
      _m.compose(_p, _q, _s);
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = age; arr[n * 4 + 1] = this.seed[i]; arr[n * 4 + 2] = s;
      n++;
    }
    this.alive = n;
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ standing flame tongues

export class Tongues {
  readonly mesh: THREE.InstancedMesh;
  private x: Float32Array; private y: Float32Array; private z: Float32Array; private w: Float32Array; private h: Float32Array;
  private t: Float32Array; private life: Float32Array; private seed: Float32Array;
  private data: THREE.InstancedBufferAttribute;
  private next = 0;

  constructor(scene: THREE.Scene, private cap: number, private embers: FireParts, private puffs: FireParts) {
    const pts = [[0, 0], [0.42, 0.03], [0.5, 0.14], [0.46, 0.3], [0.35, 0.5], [0.21, 0.7], [0.09, 0.88], [0, 1]].map(([r, y]) => new THREE.Vector2(r, y));
    const g = new THREE.LatheGeometry(pts, 9);
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, tongueMaterial(), cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false;
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.w = f(); this.h = f(); this.t = f(); this.life = f(); this.seed = f();
  }

  /** A tongue of width w and height h that stands up after `delay` s and burns for `life` s. */
  add(x: number, y: number, z: number, w: number, h: number, life: number, delay = 0): void {
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y; this.z[i] = z; this.w[i] = w; this.h[i] = h; this.t[i] = -delay; this.life[i] = life; this.seed[i] = rnd();
  }

  /** Make every tongue within r of (x, z) flare taller for a moment (ring closing). */
  flare(x: number, z: number, r: number, k: number): void {
    for (let i = 0; i < this.cap; i++) if (this.t[i] < this.life[i] && (this.x[i] - x) ** 2 + (this.z[i] - z) ** 2 < r * r) this.h[i] *= k;
  }

  update(dt: number): void {
    let n = 0;
    const arr = this.data.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.t[i] >= this.life[i]) continue;
      this.t[i] += dt;
      const t = this.t[i];
      if (t < 0 || t >= this.life[i]) continue;
      // pop up with an overshoot, flicker, sink at the end
      const k = Math.min(1, t / 0.16);
      const pop = k < 1 ? 1 - (1 - k) * (1 - k) * (1 - 2.6 * k) : 1;
      const end = Math.min(1, (this.life[i] - t) / 0.45);
      const flick = 1 + 0.13 * Math.sin(t * 13 + this.seed[i] * 40) + 0.07 * Math.sin(t * 29 + this.seed[i] * 9);
      const h = this.h[i] * pop * end * flick, w = this.w[i] * (0.6 + 0.4 * Math.min(1, k * 2)) * (0.5 + 0.5 * end);
      _p.set(this.x[i], this.y[i] - 0.05, this.z[i]);
      _q.setFromEuler(_e.set(0, this.seed[i] * 6.28, 0));
      _m.compose(_p, _q, _s.set(w, Math.max(0.01, h), w));
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = t / this.life[i]; arr[n * 4 + 1] = this.seed[i]; arr[n * 4 + 2] = h;
      n++;
      if (rnd() < dt * 1.6) this.embers.add(this.x[i] + (rnd() - 0.5) * w, this.y[i] + h * 0.8, this.z[i] + (rnd() - 0.5) * w, (rnd() - 0.5) * 1.5, 2 + rnd() * 2.5, (rnd() - 0.5) * 1.5, 0.9 + rnd() * 0.6, 0.035, -0.6, 0.8);
      if (rnd() < dt * 0.9) this.puffs.add(this.x[i], this.y[i] + h * 0.85, this.z[i], (rnd() - 0.5) * 0.5, 1.6 + rnd(), (rnd() - 0.5) * 0.5, 1.0, 0.18 + w * 0.2, -1.2, 1, 2.2);
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ scorch decals

export class Scorch {
  readonly mesh: THREE.InstancedMesh;
  private x: Float32Array; private y: Float32Array; private z: Float32Array; private r: Float32Array; private t: Float32Array; private life: Float32Array; private seed: Float32Array; private glow: Float32Array;
  private data: THREE.InstancedBufferAttribute;
  private next = 0;

  constructor(scene: THREE.Scene, private cap: number) {
    const g = new THREE.CircleGeometry(1, 28).rotateX(-Math.PI / 2);
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, scorchMaterial(), cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = 1;
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.r = f(); this.t = f(); this.life = f(); this.seed = f(); this.glow = f();
  }

  add(x: number, y: number, z: number, r: number, life: number, glow = 1): void {
    if (y < -50) return;
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y + 0.025 + rnd() * 0.01; this.z[i] = z; this.r[i] = r; this.t[i] = 0; this.life[i] = life; this.seed[i] = rnd(); this.glow[i] = glow;
  }

  update(dt: number): void {
    let n = 0;
    const arr = this.data.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.t[i] >= this.life[i]) continue;
      this.t[i] += dt;
      if (this.t[i] >= this.life[i]) continue;
      const k = Math.min(1, this.t[i] / 0.25);
      _p.set(this.x[i], this.y[i], this.z[i]);
      _q.setFromEuler(_e.set(0, this.seed[i] * 6.28, 0));
      _m.compose(_p, _q, _s.setScalar(this.r[i] * (0.5 + 0.5 * k)));
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = this.t[i] / this.life[i]; arr[n * 4 + 1] = this.seed[i]; arr[n * 4 + 2] = this.glow[i];
      n++;
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ Ember Lash ribbons

const LASH_SEG = 28, LASH_RAD = 7;

interface LashRib { core: THREE.Mesh; sheath: THREE.Mesh; t: number; on: boolean; hx: number; hy: number; hz: number; ex: number; ey: number; ez: number; phase: number; amp: number; cracked: boolean }

export class Lashes {
  private ribs: LashRib[] = [];
  private cx = new Float32Array(LASH_SEG + 1); private cy = new Float32Array(LASH_SEG + 1); private cz = new Float32Array(LASH_SEG + 1); private rad = new Float32Array(LASH_SEG + 1);
  onCrack: (x: number, y: number, z: number, dx: number, dy: number, dz: number) => void = () => {};
  static readonly EXTEND = 0.085;
  static readonly LIFE = 0.42;

  constructor(scene: THREE.Scene, n: number) {
    const sheathMat = lashSheathMaterial(), coreMat = lashCoreMaterial();
    const make = (mat: THREE.Material) => {
      const g = new THREE.BufferGeometry();
      const verts = (LASH_SEG + 1) * (LASH_RAD + 1);
      g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(verts * 3), 3).setUsage(THREE.DynamicDrawUsage));
      g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(verts * 3), 3).setUsage(THREE.DynamicDrawUsage));
      g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(verts * 2), 2).setUsage(THREE.DynamicDrawUsage));
      const idx: number[] = [];
      for (let i = 0; i < LASH_SEG; i++) for (let j = 0; j < LASH_RAD; j++) {
        const a = i * (LASH_RAD + 1) + j, b = a + LASH_RAD + 1;
        idx.push(a, b, a + 1, b, b + 1, a + 1);
      }
      g.setIndex(idx);
      const mesh = new THREE.Mesh(g, mat);
      mesh.frustumCulled = false; mesh.visible = false;
      scene.add(mesh);
      return mesh;
    };
    for (let i = 0; i < n; i++) {
      const core = make(coreMat), sheath = make(sheathMat);
      core.renderOrder = 3; sheath.renderOrder = 4;
      this.ribs.push({ core, sheath, t: 9, on: false, hx: 0, hy: 0, hz: 0, ex: 0, ey: 0, ez: 0, phase: 0, amp: 0, cracked: true });
    }
  }

  fire(hx: number, hy: number, hz: number, ex: number, ey: number, ez: number, swing: number): void {
    const r = this.ribs.find((q) => !q.on) ?? this.ribs[0];
    r.t = 0; r.on = true; r.cracked = false;
    r.hx = hx; r.hy = hy; r.hz = hz; r.ex = ex; r.ey = ey; r.ez = ez;
    r.phase = rnd() * 6; r.amp = swing;
    r.core.visible = r.sheath.visible = true;
  }

  update(dt: number): void {
    for (const r of this.ribs) {
      if (!r.on) continue;
      r.t += dt;
      if (r.t >= Lashes.LIFE) { r.on = false; r.core.visible = r.sheath.visible = false; continue; }
      const ext = Math.min(1, r.t / Lashes.EXTEND);
      const after = Math.max(0, r.t - Lashes.EXTEND) / (Lashes.LIFE - Lashes.EXTEND);
      const fade = 1 - after;
      const dx = r.ex - r.hx, dy = r.ey - r.hy, dz = r.ez - r.hz;
      const len = Math.hypot(dx, dy, dz) || 1;
      const fx = dx / len, fy = dy / len, fz = dz / len;
      // side vector (horizontal) and up vector of the lash plane
      let sx = -fz, sz = fx; const sl = Math.hypot(sx, sz) || 1; sx /= sl; sz /= sl;
      const ux = -sz * fy, uy = sz * fx - sx * fz, uz = sx * fy;
      if (!r.cracked && ext >= 1) { r.cracked = true; this.onCrack(r.ex, r.ey, r.ez, fx, fy, fz); }
      // whip shape: an S-wave that travels to the tip and straightens as it cracks, then the ribbon drifts up and curls
      const wave = r.amp * (1 - ext * 0.75) * (1 - after * 0.5);
      for (let i = 0; i <= LASH_SEG; i++) {
        const s = i / LASH_SEG;
        const d = s * len * ext;
        const env = Math.sin(Math.PI * Math.min(1, s * 1.1));
        const lat = Math.sin(s * 6.0 - r.t * 34 + r.phase) * wave * env;
        const vert = Math.cos(s * 4.5 - r.t * 26 + r.phase) * wave * 0.4 * env;
        const tip = Math.max(0, (s - 0.82) / 0.18);
        const curl = tip * tip * (0.45 + after * 0.6);
        const rise = after * after * 1.4 * s;
        this.cx[i] = r.hx + fx * (d - curl * 0.6) + sx * lat + ux * (vert + curl);
        this.cy[i] = r.hy + fy * (d - curl * 0.6) + uy * (vert + curl) + rise;
        this.cz[i] = r.hz + fz * (d - curl * 0.6) + sz * lat + uz * (vert + curl);
        const body = Math.sin(Math.PI * Math.min(1, 0.08 + s * 0.98));
        this.rad[i] = (0.045 + 0.2 * body * (1 - tip * 0.7)) * (1 - after * 0.55);
      }
      writeTube(r.sheath.geometry, this.cx, this.cy, this.cz, this.rad, 1, fade);
      writeTube(r.core.geometry, this.cx, this.cy, this.cz, this.rad, 0.38, fade);
    }
  }
}

function writeTube(g: THREE.BufferGeometry, cx: Float32Array, cy: Float32Array, cz: Float32Array, rad: Float32Array, rMul: number, fade: number): void {
  const pos = g.attributes.position as THREE.BufferAttribute, nor = g.attributes.normal as THREE.BufferAttribute, uvs = g.attributes.uv as THREE.BufferAttribute;
  const P = pos.array as Float32Array, N = nor.array as Float32Array, U = uvs.array as Float32Array;
  let v = 0;
  for (let i = 0; i <= LASH_SEG; i++) {
    const a = Math.max(0, i - 1), b = Math.min(LASH_SEG, i + 1);
    let tx = cx[b] - cx[a], ty = cy[b] - cy[a], tz = cz[b] - cz[a];
    const tl = Math.hypot(tx, ty, tz) || 1; tx /= tl; ty /= tl; tz /= tl;
    // side = t x up, nrm = side x t
    let sx = -tz, sy = 0, sz = tx;
    let sl = Math.hypot(sx, sy, sz);
    if (sl < 1e-3) { sx = 1; sy = 0; sz = 0; sl = 1; }
    sx /= sl; sy /= sl; sz /= sl;
    const nx = sy * tz - sz * ty, ny = sz * tx - sx * tz, nz = sx * ty - sy * tx;
    const r = rad[i] * rMul;
    for (let j = 0; j <= LASH_RAD; j++) {
      const ang = (j / LASH_RAD) * Math.PI * 2, c = Math.cos(ang), s = Math.sin(ang);
      const ox = sx * c + nx * s, oy = sy * c + ny * s, oz = sz * c + nz * s;
      P[v * 3] = cx[i] + ox * r; P[v * 3 + 1] = cy[i] + oy * r; P[v * 3 + 2] = cz[i] + oz * r;
      N[v * 3] = ox; N[v * 3 + 1] = oy; N[v * 3 + 2] = oz;
      U[v * 2] = i / LASH_SEG; U[v * 2 + 1] = fade;
      v++;
    }
  }
  pos.needsUpdate = true; nor.needsUpdate = true; uvs.needsUpdate = true;
}

// ------------------------------------------------------------------ flame sheets: wildfire crest, rolling ring

export interface Sheet { mesh: THREE.Mesh; fade: Fade; busy: boolean }

export function makeCrests(scene: THREE.Scene, n: number): Sheet[] {
  // breaking-wave profile in (z forward, y up), in units of the wave height
  const prof = new THREE.CatmullRomCurve3([
    [-1.7, 0], [-1.1, 0.22], [-0.55, 0.52], [-0.12, 0.84], [0.25, 1.0], [0.62, 0.97], [0.88, 0.8], [0.93, 0.58], [0.76, 0.44],
  ].map(([z, y]) => new THREE.Vector3(0, y, z))).getPoints(22);
  const W = 26, P = prof.length;
  const pos: number[] = [], uvs: number[] = [], idx: number[] = [];
  for (let i = 0; i <= W; i++) {
    const x = i / W - 0.5;
    for (let j = 0; j < P; j++) {
      // the middle of the wave leads a little, ends lag (a curved front)
      const lag = (x * 2) ** 2 * 0.35;
      pos.push(x, prof[j].y * (1 - lag * 0.5), prof[j].z - lag);
      uvs.push(i / W, j / (P - 1));
    }
  }
  for (let i = 0; i < W; i++) for (let j = 0; j < P - 1; j++) { const a = i * P + j, b = a + P; idx.push(a, b, a + 1, b, b + 1, a + 1); }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  g.setIndex(idx);
  g.computeVertexNormals();
  const out: Sheet[] = [];
  for (let i = 0; i < n; i++) {
    const fade = mkFade();
    const mesh = new THREE.Mesh(g, sheetMaterial(fade, false));
    mesh.visible = false; mesh.frustumCulled = false; mesh.renderOrder = 5;
    scene.add(mesh);
    out.push({ mesh, fade, busy: false });
  }
  return out;
}

export function makeRings(scene: THREE.Scene, n: number): Sheet[] {
  const g = new THREE.CylinderGeometry(1, 1.06, 1, 56, 3, true);
  g.translate(0, 0.5, 0);
  const out: Sheet[] = [];
  for (let i = 0; i < n; i++) {
    const fade = mkFade();
    const mesh = new THREE.Mesh(g, sheetMaterial(fade, true));
    mesh.visible = false; mesh.frustumCulled = false; mesh.renderOrder = 5;
    scene.add(mesh);
    out.push({ mesh, fade, busy: false });
  }
  return out;
}


// ------------------------------------------------------------------ fireballs: a tapered, flickering flame head

/** Fireball body: a hard-edged teardrop of flame. uv.y 0 = the round head .. 1 = the tail. Noise is sampled in local space and
 *  scrolls toward the tail, so the flame streams backward; the edge is eroded more toward the tail; core white-yellow, rim orange-red. */
function fireballMaterial(core: boolean): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const along = uv().y;
  const ph = modelPosition.x.add(modelPosition.z).mul(0.7);
  const lp = positionLocal;
  const n = mx_noise_float(vec3(lp.x.mul(2.6).add(ph), lp.y.mul(1.7).add(time.mul(9)), lp.z.mul(2.6))).mul(0.5).add(0.5);
  const n2 = mx_noise_float(vec3(lp.x.mul(5.5), lp.y.mul(3.4).add(time.mul(15)).add(ph), lp.z.mul(5.5))).mul(0.5).add(0.5);
  const f = fres(1.3);
  const g = along.add(n.sub(0.5).mul(0.3)).add(f.mul(0.22));
  let col = mix(vec3(2.6, 2.3, 1.3), vec3(2.4, 0.9, 0.14), smoothstep(0.14, 0.22, g));
  col = mix(col, vec3(1.15, 0.16, 0.03), smoothstep(0.45, 0.58, g));
  if (core) col = mix(vec3(3.0, 2.8, 2.0), vec3(2.6, 1.5, 0.35), smoothstep(0.1, 0.5, along));
  m.colorNode = col.mul(0.6);
  // hard edge: opacity steps on eroded noise, the tail breaking into licks
  const edge = n.mul(0.62).add(n2.mul(0.38)).add(0.74).sub(along.mul(core ? 1.25 : 0.98));
  m.opacityNode = smoothstep(0.0, 0.07, edge).mul(core ? 1 : 0.96).mul(nearFade);
  return m;
}

function fireballGeometry(): THREE.BufferGeometry {
  // head first (uv.y = 0) to the tail tip (uv.y = 1); radius, y along the flight axis (head toward +y)
  const prof: [number, number][] = [[0, 0.62], [0.26, 0.55], [0.46, 0.4], [0.55, 0.12], [0.52, -0.2], [0.42, -0.6], [0.3, -1.1], [0.19, -1.7], [0.08, -2.3], [0, -2.8]];
  const g = new THREE.LatheGeometry(prof.map(([r, y]) => new THREE.Vector2(r, y)), 14);
  return g;
}

/** Pooled fireball meshes. A kit owns the motion; this only places a ball (head at x,y,z, flying along d) and hides it. */
export class FireBalls {
  private meshes: THREE.Mesh[] = [];
  private cores: THREE.Mesh[] = [];
  private used: boolean[] = [];
  constructor(scene: THREE.Scene, n: number) {
    const geo = fireballGeometry(), mat = fireballMaterial(false), cmat = fireballMaterial(true);
    for (let i = 0; i < n; i++) {
      const m = new THREE.Mesh(geo, mat), c = new THREE.Mesh(geo, cmat);
      m.visible = c.visible = false; m.frustumCulled = c.frustumCulled = false;
      m.renderOrder = 4; c.renderOrder = 5;
      scene.add(m); scene.add(c);
      this.meshes.push(m); this.cores.push(c); this.used.push(false);
    }
  }
  /** Take a slot (-1 when the pool is full). */
  take(): number { const i = this.used.indexOf(false); if (i >= 0) this.used[i] = true; return i; }
  free(i: number): void { if (i < 0) return; this.used[i] = false; this.meshes[i].visible = this.cores[i].visible = false; }
  /** Place ball i: head at (x, y, z), flying along unit d, `s` = size (1 = a normal ball), `len` = tail length multiple. */
  place(i: number, x: number, y: number, z: number, dx: number, dy: number, dz: number, s: number, len = 1): void {
    if (i < 0) return;
    const m = this.meshes[i], c = this.cores[i];
    _d.set(dx, dy, dz);
    _q.setFromUnitVectors(_u, _d);
    const fl = 1 + (Math.random() - 0.5) * 0.14;
    m.visible = c.visible = true;
    m.position.set(x - dx * 0.05 * s, y - dy * 0.05 * s, z - dz * 0.05 * s); c.position.copy(m.position);
    m.quaternion.copy(_q); c.quaternion.copy(_q);
    m.scale.set(s * fl, s * len, s * fl); c.scale.set(s * 0.6 * fl, s * len * 0.62, s * 0.6 * fl);
  }
}

// ------------------------------------------------------------------ the bundle a kit owns

export class FireFx {
  flames: FireParts; embers: FireParts; ash: FireParts; tongues: Tongues; scorch: Scorch; lashes: Lashes; crests: Sheet[]; rings: Sheet[]; balls: FireBalls;

  constructor(scene: THREE.Scene, ground: (x: number, z: number) => number, lashN = 6) {
    const puff = new THREE.IcosahedronGeometry(1, 1);
    jitter(puff, 0.22);
    this.flames = new FireParts(scene, puff, flamePuffMaterial(), 900, 'stretch');
    this.embers = new FireParts(scene, new THREE.OctahedronGeometry(1, 0), emberMaterial(), 500, 'stretch', ground);
    this.ash = new FireParts(scene, new THREE.PlaneGeometry(1, 0.7), ashMaterial(), 260, 'spin', ground);
    this.tongues = new Tongues(scene, 260, this.embers, this.flames);
    this.scorch = new Scorch(scene, 56);
    this.lashes = new Lashes(scene, lashN);
    this.balls = new FireBalls(scene, 14);
    this.crests = makeCrests(scene, 2);
    this.rings = makeRings(scene, 3);
  }

  update(dt: number): void {
    this.flames.update(dt); this.embers.update(dt); this.ash.update(dt);
    this.tongues.update(dt); this.scorch.update(dt); this.lashes.update(dt);
  }

  /** A ball of fire: hot core puffs, rolling outer flames turning to smoke, embers. */
  explode(x: number, y: number, z: number, r: number, floor: number): void {
    const n = Math.round(14 + r * 7);
    for (let i = 0; i < n; i++) {
      const a = rnd() * Math.PI * 2, u = rnd() * 0.9 + 0.1, sp = r * (2.2 + rnd() * 2.5);
      const k = Math.sqrt(1 - u * u);
      this.flames.add(x, y + 0.3, z, Math.cos(a) * k * sp, u * sp * 0.9 + 1.5, Math.sin(a) * k * sp, 0.55 + rnd() * 0.45, 0.25 + r * 0.12 * rnd() + 0.12, -2.5, 3.2, 2.6, floor);
    }
    for (let i = 0; i < 6 + r * 2; i++) this.flames.add(x + (rnd() - 0.5) * r * 0.4, y + 0.4, z + (rnd() - 0.5) * r * 0.4, (rnd() - 0.5) * 2, 3 + rnd() * 3, (rnd() - 0.5) * 2, 1.1 + rnd() * 0.5, 0.4 + r * 0.1, -2, 1.2, 2.5, floor);
    for (let i = 0; i < 14 + r * 5; i++) {
      const a = rnd() * Math.PI * 2, sp = 4 + rnd() * 6 + r;
      this.embers.add(x, y + 0.3, z, Math.cos(a) * sp, 3 + rnd() * 7, Math.sin(a) * sp, 0.6 + rnd() * 0.8, 0.04 + rnd() * 0.03, 7, 1.2);
    }
  }
}

function jitter(g: THREE.BufferGeometry, amt: number): void {
  const p = g.attributes.position;
  const seen = new Map<string, number>();
  for (let i = 0; i < p.count; i++) {
    const key = `${p.getX(i).toFixed(3)},${p.getY(i).toFixed(3)},${p.getZ(i).toFixed(3)}`;
    let d = seen.get(key);
    if (d === undefined) { d = 1 + (rnd() - 0.5) * amt * 2; seen.set(key, d); }
    p.setXYZ(i, p.getX(i) * d, p.getY(i) * d, p.getZ(i) * d);
  }
  g.computeVertexNormals();
}
