import * as THREE from 'three/webgpu';
import { nearFade } from '../materials';
import { abs, clamp, color, float, instancedDynamicBufferAttribute, mix, mx_noise_float, normalWorld, positionWorld, pow, sin, smoothstep, time, uniform, uv, vec3 } from 'three/tsl';

/**
 * AIR visuals (stylized hero-shooter wind): white-mint streak lines, swirling ribbons, tumbling leaves,
 * carried sand and pebbles, crescent wind blades, a gale cone and a storm funnel with a dark cloud ring.
 * Everything is pooled and instanced; per-instance fade goes through an instanced attribute.
 */

export interface Center { x: number; y: number; z: number }

type FloatNode = ReturnType<typeof float>;

interface P {
  live: boolean; x: number; y: number; z: number; vx: number; vy: number; vz: number;
  life: number; max: number; w: number; len: number; drag: number; grav: number;
  rx: number; ry: number; spin: number;
  ctr: Center | null; ang: number; rad: number; av: number; rv: number; h: number; hv: number;
  r: number; g: number; b: number;
}

const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _p = new THREE.Vector3(), _s = new THREE.Vector3();
const _d = new THREE.Vector3(), _z = new THREE.Vector3(0, 0, 1), _e = new THREE.Euler(), _c = new THREE.Color();

/** Pooled instanced particles. 'streak' = oriented along motion and stretched, 'tumble' = spinning chunk/leaf. */
export class Swarm {
  private ps: P[] = [];
  private cur = 0;
  readonly mesh: THREE.InstancedMesh;
  private fade: THREE.InstancedBufferAttribute;
  constructor(scene: THREE.Scene, geo: THREE.BufferGeometry, mat: (fade: FloatNode) => THREE.Material, private max: number,
    private mode: 'streak' | 'tumble', private ground: ((x: number, z: number) => number) | null = null, shadow = false) {
    this.fade = new THREE.InstancedBufferAttribute(new Float32Array(max), 1);
    this.fade.setUsage(THREE.DynamicDrawUsage);
    const fadeNode = instancedDynamicBufferAttribute(this.fade, 'float') as unknown as FloatNode;
    this.mesh = new THREE.InstancedMesh(geo, mat(fadeNode), max);
    // always visible: count 0 draws nothing, and a hidden mesh only gets its GPU pipeline on first use,
    // mid-fight (see prewarm in main.ts)
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.castShadow = shadow;
    this.mesh.setColorAt(0, _c.setRGB(1, 1, 1));
    scene.add(this.mesh);
    for (let i = 0; i < max; i++) this.ps.push({ live: false, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, life: 0, max: 1, w: 1, len: 1, drag: 0, grav: 0, rx: 0, ry: 0, spin: 0, ctr: null, ang: 0, rad: 0, av: 0, rv: 0, h: 0, hv: 0, r: 1, g: 1, b: 1 });
  }

  /** Spawn one (reuses the oldest slot when full). Returns it so callers can tint / orbit it. */
  add(x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, w: number, len = 1, drag = 0, grav = 0): P {
    const p = this.ps[this.cur];
    this.cur = (this.cur + 1) % this.max;
    p.live = true; p.x = x; p.y = y; p.z = z; p.vx = vx; p.vy = vy; p.vz = vz; p.life = life; p.max = life;
    p.w = w; p.len = len; p.drag = drag; p.grav = grav; p.ctr = null; p.r = p.g = p.b = 1;
    p.rx = Math.random() * 6; p.ry = Math.random() * 6; p.spin = 0;
    return p;
  }

  /** Make a particle circle a (moving) centre: angle, radius, angular speed, radial speed, height, rise speed. */
  static orbit(p: P, ctr: Center, ang: number, rad: number, av: number, rv: number, h: number, hv: number): P {
    p.ctr = ctr; p.ang = ang; p.rad = rad; p.av = av; p.rv = rv; p.h = h; p.hv = hv;
    p.x = ctr.x + Math.cos(ang) * rad; p.y = ctr.y + h; p.z = ctr.z + Math.sin(ang) * rad;
    return p;
  }

  static tint(p: P, r: number, g: number, b: number): P { p.r = r; p.g = g; p.b = b; return p; }

  update(dt: number): void {
    let n = 0;
    const arr = this.fade.array as Float32Array;
    for (const p of this.ps) {
      if (!p.live) continue;
      p.life -= dt;
      if (p.life <= 0) { p.live = false; continue; }
      let dx: number, dy: number, dz: number;
      if (p.ctr) {
        p.ang += p.av * dt; p.rad = Math.max(0.15, p.rad + p.rv * dt); p.h += p.hv * dt;
        const ca = Math.cos(p.ang), sa = Math.sin(p.ang), sg = p.av >= 0 ? 1 : -1;
        p.x = p.ctr.x + ca * p.rad; p.y = p.ctr.y + p.h; p.z = p.ctr.z + sa * p.rad;
        const tan = Math.abs(p.av) * p.rad;
        dx = -sa * sg * tan + ca * p.rv; dy = p.hv; dz = ca * sg * tan + sa * p.rv;
      } else {
        p.vy -= p.grav * dt;
        if (p.drag) { const f = Math.exp(-p.drag * dt); p.vx *= f; p.vy *= f; p.vz *= f; }
        p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
        if (this.ground && p.grav > 0) {
          const g = this.ground(p.x, p.z);
          if (g > -50 && p.y < g + p.w * 0.5) { p.y = g + p.w * 0.5; p.vy *= -0.3; p.vx *= 0.5; p.vz *= 0.5; p.spin *= 0.5; }
        }
        dx = p.vx; dy = p.vy; dz = p.vz;
      }
      const k = p.life / p.max; // 1 -> 0
      if (this.mode === 'streak') {
        const l = Math.hypot(dx, dy, dz);
        if (l < 1e-4) _q.identity(); else _q.setFromUnitVectors(_z, _d.set(dx / l, dy / l, dz / l));
        _m.compose(_p.set(p.x, p.y, p.z), _q, _s.set(p.w, p.w, p.len * (0.6 + 0.4 * Math.min(1, (1 - k) * 5))));
        arr[n] = Math.min(1, (1 - k) * 7) * Math.min(1, k * 2.2);
      } else {
        p.rx += p.spin * dt; p.ry += p.spin * 0.73 * dt;
        _q.setFromEuler(_e.set(p.rx, p.ry, p.rx * 0.5));
        const s = p.w * Math.min(1, k * 4) * Math.min(1, (1 - k) * 12 + 0.3);
        _m.compose(_p.set(p.x, p.y, p.z), _q, _s.set(s, s, s));
        arr[n] = 1;
      }
      this.mesh.setMatrixAt(n, _m);
      this.mesh.setColorAt(n, _c.setRGB(p.r, p.g, p.b));
      n++;
    }
    this.mesh.count = n;
    if (n > 0) {
      this.mesh.instanceMatrix.needsUpdate = true;
      if (this.mesh.instanceColor) this.mesh.instanceColor.needsUpdate = true;
      this.fade.needsUpdate = true;
    }
  }
}

// ------------------------------------------------------------------ shared geometry and materials

/** Two crossed ribbons along +Z (length 1, width 1): reads as a line from any angle. uv.y = tail 0 .. head 1. */
function streakGeo(): THREE.BufferGeometry {
  const g = new THREE.BufferGeometry();
  const pos = new Float32Array([
    -0.5, 0, -0.5, 0.5, 0, -0.5, 0.5, 0, 0.5, -0.5, 0, 0.5,
    0, -0.5, -0.5, 0, 0.5, -0.5, 0, 0.5, 0.5, 0, -0.5, 0.5,
  ]);
  const uvs = new Float32Array([0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 0, 1, 1, 0, 1]);
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  g.setIndex([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7]);
  return g;
}

/** Wind streak: bright white core, mint edge, tapered tail, bright head. Tinted per instance. */
function streakMat(fade: FloatNode): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const across = float(1).sub(abs(uv().x.sub(0.5)).mul(2));
  const along = uv().y;
  const core = pow(across, 2.2);
  m.colorNode = (mix(vec3(0.55, 1.25, 1.05), vec3(1.45, 1.55, 1.5), core)).mul(0.75);
  const shape = smoothstep(0.0, 0.55, along).mul(smoothstep(1.0, 0.85, along));
  m.opacityNode = (core.mul(shape).mul(fade).mul(0.85)).mul(nearFade);
  return m;
}

/** Leaf: a slightly cupped diamond. */
function leafGeo(): THREE.BufferGeometry {
  const g = new THREE.BufferGeometry();
  const pos = new Float32Array([0, 0, -0.6, 0.28, 0.06, -0.05, 0, 0.02, 0.6, -0.28, 0.06, -0.05, 0, -0.03, 0]);
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setIndex([0, 1, 4, 1, 2, 4, 2, 3, 4, 3, 0, 4]);
  g.computeVertexNormals();
  return g;
}

function leafMat(): THREE.Material {
  const m = new THREE.MeshStandardNodeMaterial({ side: THREE.DoubleSide, roughness: 0.8 });
  const n = mx_noise_float(positionWorld.mul(3)).mul(0.5).add(0.5);
  m.colorNode = (mix(color(0x4f9a3a), color(0x9fd35a), n)).mul(0.75);
  return m;
}

function bitMat(): THREE.Material {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.95, flatShading: true });
  m.colorNode = (mix(color(0x8a6e52), color(0xd8bf94), smoothstep(0.2, 0.9, normalWorld.y))).mul(0.75);
  return m;
}

/** Crescent blade lying flat, convex edge toward +Z. uv.x = along the arc, uv.y = inner 0 .. leading edge 1. */
function crescentGeo(): THREE.BufferGeometry {
  const N = 24, A = 1.15, R = 1;
  const pos: number[] = [], uvs: number[] = [], idx: number[] = [];
  for (let i = 0; i <= N; i++) {
    const u = i / N, th = -A + 2 * A * u;
    const thick = 0.42 * Math.pow(Math.cos((u - 0.5) * Math.PI), 1.3);
    const ri = R - thick;
    // trailing (inner) edge, then leading (outer) edge; the middle sags back so it reads as a blade
    pos.push(Math.sin(th) * ri, 0, Math.cos(th) * ri - 0.75);
    pos.push(Math.sin(th) * R, 0, Math.cos(th) * R - 0.75);
    uvs.push(u, 0, u, 1);
    if (i < N) { const a = i * 2; idx.push(a, a + 1, a + 3, a, a + 3, a + 2); }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  g.setIndex(idx);
  return g;
}

function crescentMat(fade: FloatNode): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const u = uv().x, v = uv().y;
  const tips = pow(sin(u.mul(Math.PI)), 0.7);
  const edge = smoothstep(0.62, 0.97, v);
  const n = mx_noise_float(vec3(u.mul(6).sub(time.mul(3)), v.mul(2), time.mul(2)));
  const lines = pow(abs(sin(v.mul(Math.PI * 3.5).add(n.mul(1.2)))), 8);
  const dash = smoothstep(0.1, 0.7, sin(u.mul(26).add(v.mul(9)).add(time.mul(30))).mul(0.5).add(0.5));
  // fade > 1 = air bonus: whiter, brighter edge (fade is capped at 1 for opacity)
  const bonus = clamp(fade.sub(1), 0, 1), fo = fade.min(1);
  m.colorNode = (mix(mix(vec3(0.35, 1.15, 0.95), vec3(1.4, 1.9, 1.8), bonus), vec3(1.6, 1.7, 1.65).add(bonus.mul(1.2)), clamp(edge.add(lines.mul(0.6)), 0, 1))).mul(0.75);
  m.opacityNode = (tips.mul(float(0.18).add(edge.mul(0.8)).add(lines.mul(dash).mul(0.6)).add(v.mul(0.15))).mul(fo)).mul(nearFade);
  return m;
}

/** Spiralling ribbon stripes for open cones (uv.x around, uv.y along). */
function ribbonMat(op: ReturnType<typeof uniform>, base: [number, number, number], hi: [number, number, number], twist: number, speed: number, alpha: number): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const u = uv().x, v = uv().y;
  const band = pow(sin(u.mul(Math.PI * 7).add(v.mul(twist)).add(time.mul(1.2))).mul(0.5).add(0.5), 6);
  const band2 = pow(sin(u.mul(Math.PI * 11).sub(v.mul(twist * 0.6)).sub(time.mul(0.8))).mul(0.5).add(0.5), 10);
  const dash = smoothstep(0.15, 0.85, sin(v.mul(18).sub(time.mul(speed)).add(u.mul(25))).mul(0.5).add(0.5));
  const ends = smoothstep(0.0, 0.12, v).mul(smoothstep(1.0, 0.7, v));
  const s = clamp(band.mul(dash).add(band2.mul(0.6)), 0, 1);
  m.colorNode = (mix(vec3(...base), vec3(...hi), s)).mul(0.75);
  m.opacityNode = (s.mul(alpha).add(0.035).mul(ends).mul(op as unknown as FloatNode)).mul(nearFade);
  return m;
}

/** Gale stream: an open cone from the hand along +Z (length 10). */
export class Cone {
  group = new THREE.Group();
  op = uniform(0);
  seen = 9;
  private inner: THREE.Mesh;
  constructor(scene: THREE.Scene, geo: THREE.BufferGeometry) {
    const outer = new THREE.Mesh(geo, ribbonMat(this.op, [0.6, 1.2, 1.05], [1.5, 1.6, 1.55], 5, 26, 0.55));
    this.inner = new THREE.Mesh(geo, ribbonMat(this.op, [0.7, 1.3, 1.1], [1.6, 1.7, 1.6], -7, 32, 0.45));
    this.inner.scale.set(0.55, 0.55, 0.95);
    outer.frustumCulled = this.inner.frustumCulled = false;
    this.group.add(outer, this.inner);
    this.group.visible = false;
    scene.add(this.group);
  }
  show(x: number, y: number, z: number, dx: number, dy: number, dz: number): void {
    this.group.position.set(x, y, z);
    this.group.quaternion.setFromUnitVectors(_z, _d.set(dx, dy, dz).normalize());
    this.seen = 0;
  }
  tick(dt: number): void {
    this.seen += dt;
    const on = this.seen < 0.16;
    this.op.value = Math.max(0, Math.min(1, (this.op.value as number) + (on ? dt * 8 : -dt * 6)));
    this.group.visible = (this.op.value as number) > 0.01;
    this.inner.rotation.z += dt * 5;
    this.group.children[0].rotation.z -= dt * 3;
  }
}

/** The Eye of the Storm: a huge funnel, a bright inner core and a dark cloud ring overhead. */
export class Storm {
  group = new THREE.Group();
  op = uniform(0);
  ctr: Center = { x: 0, y: 0, z: 0 };
  t = 9; dur = 0;
  private outer: THREE.Mesh; private inner: THREE.Mesh; private cloud: THREE.Mesh;
  constructor(scene: THREE.Scene, outerGeo: THREE.BufferGeometry, innerGeo: THREE.BufferGeometry, cloudGeo: THREE.BufferGeometry) {
    this.outer = new THREE.Mesh(outerGeo, ribbonMat(this.op, [0.55, 0.65, 0.75], [1.35, 1.5, 1.5], 9, 14, 0.75));
    this.inner = new THREE.Mesh(innerGeo, ribbonMat(this.op, [0.5, 1.3, 1.1], [1.7, 1.9, 1.8], -12, 20, 0.6));
    const cm = new THREE.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, roughness: 1 });
    const n = mx_noise_float(vec3(positionWorld.x.mul(0.25).add(time.mul(0.4)), positionWorld.y.mul(0.3), positionWorld.z.mul(0.25))).mul(0.5).add(0.5);
    cm.colorNode = (mix(color(0x2c3550), color(0x6d7f9e), clamp(n.add(normalWorld.y.mul(0.35)), 0, 1))).mul(0.75);
    cm.opacityNode = (smoothstep(0.25, 0.6, n).mul(0.55).add(0.3).mul(this.op as unknown as FloatNode)).mul(nearFade);
    this.cloud = new THREE.Mesh(cloudGeo, cm);
    for (const m of [this.outer, this.inner, this.cloud]) m.frustumCulled = false;
    this.group.add(this.outer, this.inner, this.cloud);
    this.group.visible = false;
    scene.add(this.group);
  }
  get active(): boolean { return this.t < this.dur; }
  start(x: number, y: number, z: number, dur: number): void {
    this.ctr.x = x; this.ctr.y = y; this.ctr.z = z; this.t = 0; this.dur = dur;
    this.group.position.set(x, y, z); this.group.visible = true;
  }
  tick(dt: number): void {
    if (this.t >= this.dur) return;
    this.t += dt;
    const grow = Math.min(1, this.t / 0.45), out = Math.max(0, Math.min(1, (this.dur - this.t) / 0.6));
    const e = 1 - (1 - grow) ** 3;
    this.op.value = Math.min(e, out);
    this.group.scale.set(0.3 + 0.7 * e, e * (0.6 + 0.4 * out), 0.3 + 0.7 * e);
    this.outer.rotation.y += dt * 3.2;
    this.inner.rotation.y -= dt * 5;
    this.cloud.rotation.y += dt * 0.7;
    if (this.t >= this.dur) this.group.visible = false;
  }
}

/** One kit instance's visuals. */
export class AirFx {
  streaks: Swarm; leaves: Swarm; bits: Swarm;
  cones: Cone[] = [];
  storms: Storm[] = [];
  bladeMesh: THREE.InstancedMesh;
  private bladeFade: THREE.InstancedBufferAttribute;
  private bladeN = 0;

  constructor(scene: THREE.Scene, ground: (x: number, z: number) => number) {
    const R = getShared();
    this.streaks = new Swarm(scene, R.streak, streakMat, 900, 'streak');
    this.leaves = new Swarm(scene, R.leaf, () => R.leafMat, 220, 'tumble', ground);
    this.bits = new Swarm(scene, R.bit, () => R.bitMat, 240, 'tumble', ground, true);
    this.bladeFade = new THREE.InstancedBufferAttribute(new Float32Array(96), 1);
    this.bladeFade.setUsage(THREE.DynamicDrawUsage);
    this.bladeMesh = new THREE.InstancedMesh(R.crescent, crescentMat(instancedDynamicBufferAttribute(this.bladeFade, 'float') as unknown as FloatNode), 96);
    this.bladeMesh.count = 0; this.bladeMesh.frustumCulled = false;
    scene.add(this.bladeMesh);
    for (let i = 0; i < 4; i++) this.cones.push(new Cone(scene, R.cone));
    for (let i = 0; i < 2; i++) this.storms.push(new Storm(scene, R.funnel, R.core, R.cloud));
  }

  /** Blades are rebuilt every frame: begin, put each, end. */
  bladesBegin(): void { this.bladeN = 0; }
  blade(x: number, y: number, z: number, dx: number, dy: number, dz: number, roll: number, scale: number, fade: number): void {
    if (this.bladeN >= 96) return;
    _q.setFromUnitVectors(_z, _d.set(dx, dy, dz).normalize());
    if (roll) _q.multiply(_qr.setFromAxisAngle(_z, roll)); // roll about the travel axis
    _m.compose(_p.set(x, y, z), _q, _s.set(scale, scale, scale));
    this.bladeMesh.setMatrixAt(this.bladeN, _m);
    (this.bladeFade.array as Float32Array)[this.bladeN] = fade;
    this.bladeN++;
  }
  bladesEnd(): void {
    this.bladeMesh.count = this.bladeN;
    if (this.bladeN > 0) { this.bladeMesh.instanceMatrix.needsUpdate = true; this.bladeFade.needsUpdate = true; }
  }

  update(dt: number): void {
    this.streaks.update(dt); this.leaves.update(dt); this.bits.update(dt);
    for (const c of this.cones) c.tick(dt);
    for (const s of this.storms) s.tick(dt);
  }
}
const _qr = new THREE.Quaternion();

interface Shared { streak: THREE.BufferGeometry; leaf: THREE.BufferGeometry; bit: THREE.BufferGeometry; crescent: THREE.BufferGeometry; cone: THREE.BufferGeometry; funnel: THREE.BufferGeometry; core: THREE.BufferGeometry; cloud: THREE.BufferGeometry; leafMat: THREE.Material; bitMat: THREE.Material }
let shared: Shared | null = null;
function getShared(): Shared {
  if (shared) return shared;
  const cone = new THREE.CylinderGeometry(4.2, 0.35, 10, 28, 1, true); cone.translate(0, 5, 0); cone.rotateX(Math.PI / 2);
  const funnel = new THREE.CylinderGeometry(7.5, 1.4, 15, 40, 8, true); funnel.translate(0, 7.5, 0);
  const core = new THREE.CylinderGeometry(3.4, 0.7, 14, 28, 4, true); core.translate(0, 7, 0);
  const cloud = new THREE.TorusGeometry(9, 2.8, 10, 44); cloud.rotateX(Math.PI / 2); cloud.scale(1, 0.55, 1); cloud.translate(0, 15, 0);
  const bit = new THREE.DodecahedronGeometry(1, 0);
  shared = { streak: streakGeo(), leaf: leafGeo(), bit, crescent: crescentGeo(), cone, funnel, core, cloud, leafMat: leafMat(), bitMat: bitMat() };
  return shared;
}
