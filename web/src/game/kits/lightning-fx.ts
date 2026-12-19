import * as THREE from 'three/webgpu';
import { abs, dot, float, mix, mx_noise_float, normalView, positionLocal, positionView, positionWorld, pow, smoothstep, time, uniform, uv, vec3 } from 'three/tsl';

/**
 * Lightning visuals: pooled, instanced bolt segments (white-hot core + violet glow tube),
 * metal rods with a glowing coil, a storm cloud, a ground marker ring and a triangle field.
 * Nothing here allocates per shot.
 */

const SEG_MAX = 1600;
const F = 11; // floats per segment: x0 y0 z0 x1 y1 z1 w t life after kind
const PTS = 65;

const CORE = [3.4, 3.2, 4.6] as const;
const GLOW = [1.5, 0.75, 4.2] as const;

/** Opacity that is 1 in the middle of a tube and fades to 0 at its silhouette. */
const inner = (p = 2) => pow(abs(dot(normalView, positionView.normalize().negate())), p);

export interface ForkOpts { w?: number; life?: number; after?: number; branch?: number; jag?: number; levels?: number }

export class Bolts {
  private seg = new Float32Array(SEG_MAX * F);
  private n = 0;
  private core: THREE.InstancedMesh;
  private glow: THREE.InstancedMesh;
  private bufs: Float32Array[] = [];
  private m = new THREE.Matrix4();
  private q = new THREE.Quaternion();
  private p = new THREE.Vector3();
  private s = new THREE.Vector3();
  private d = new THREE.Vector3();
  private z = new THREE.Vector3(0, 0, 1);
  private col = new THREE.Color();

  constructor(scene: THREE.Scene) {
    const geo = new THREE.CylinderGeometry(0.5, 0.5, 1, 6, 1, true);
    geo.rotateX(Math.PI / 2);
    geo.translate(0, 0, 0.5);
    const coreMat = new THREE.MeshBasicNodeMaterial();
    coreMat.colorNode = vec3(...CORE);
    const glowMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
    glowMat.colorNode = vec3(...GLOW);
    glowMat.opacityNode = inner(1.6).mul(0.55);
    this.core = new THREE.InstancedMesh(geo, coreMat, SEG_MAX);
    this.glow = new THREE.InstancedMesh(geo, glowMat, SEG_MAX);
    for (const im of [this.core, this.glow]) {
      im.count = 0; im.frustumCulled = false;
      im.setColorAt(0, new THREE.Color(1, 1, 1));
      scene.add(im);
    }
    this.glow.renderOrder = 3;
    for (let i = 0; i < 4; i++) this.bufs.push(new Float32Array(PTS * 3));
  }

  /** One straight piece. kind 0 = timed, 1 = drawn for one frame only. */
  private push(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, w: number, life: number, after: number, kind: number): void {
    if (this.n >= SEG_MAX) return;
    const o = this.n++ * F, s = this.seg;
    s[o] = x0; s[o + 1] = y0; s[o + 2] = z0; s[o + 3] = x1; s[o + 4] = y1; s[o + 5] = z1;
    s[o + 6] = w; s[o + 7] = 0; s[o + 8] = life; s[o + 9] = after; s[o + 10] = kind;
  }

  /** Jagged path a->b into buffer `depth` (midpoint displacement). Returns the point count. */
  private path(depth: number, ax: number, ay: number, az: number, bx: number, by: number, bz: number, jag: number, levels: number): number {
    const b = this.bufs[Math.min(depth, 3)];
    const n = (1 << levels) + 1;
    b[0] = ax; b[1] = ay; b[2] = az;
    b[(n - 1) * 3] = bx; b[(n - 1) * 3 + 1] = by; b[(n - 1) * 3 + 2] = bz;
    let amp = Math.hypot(bx - ax, by - ay, bz - az) * jag;
    for (let step = n - 1; step > 1; step >>= 1) {
      const h = step >> 1;
      for (let i = 0; i + step < n; i += step) {
        const a = i * 3, c = (i + step) * 3, m = (i + h) * 3;
        b[m] = (b[a] + b[c]) * 0.5 + (Math.random() - 0.5) * amp;
        b[m + 1] = (b[a + 1] + b[c + 1]) * 0.5 + (Math.random() - 0.5) * amp;
        b[m + 2] = (b[a + 2] + b[c + 2]) * 0.5 + (Math.random() - 0.5) * amp;
      }
      amp *= 0.55;
    }
    return n;
  }

  /** A forked bolt with sub-forks and an afterimage. */
  fork(ax: number, ay: number, az: number, bx: number, by: number, bz: number, o: ForkOpts = {}, depth = 0): void {
    const w = o.w ?? 0.13, life = o.life ?? 0.09, after = o.after ?? 0.14, branch = o.branch ?? 2, jag = o.jag ?? 0.16;
    const len = Math.hypot(bx - ax, by - ay, bz - az);
    const levels = o.levels ?? (len > 10 ? 5 : len > 3 ? 4 : 3);
    const n = this.path(depth, ax, ay, az, bx, by, bz, jag, levels);
    const b = this.bufs[Math.min(depth, 3)];
    for (let i = 0; i + 1 < n; i++) {
      const k = i * 3;
      this.push(b[k], b[k + 1], b[k + 2], b[k + 3], b[k + 4], b[k + 5], w * (1 - (i / n) * 0.35), life, after, 0);
    }
    if (branch <= 0 || depth >= 3) return;
    const forks = 1 + Math.floor(Math.random() * (1 + branch)) + (len > 8 ? 1 : 0);
    for (let f = 0; f < forks; f++) {
      // copy the start point first: the child reuses deeper buffers only
      const i = 1 + Math.floor(Math.random() * (n - 2) * 0.8), k = i * 3;
      const sx = b[k], sy = b[k + 1], sz = b[k + 2];
      const rem = len * (1 - i / n) * (0.3 + Math.random() * 0.35);
      const dx = (bx - ax) / (len || 1), dy = (by - ay) / (len || 1), dz = (bz - az) / (len || 1);
      const ex = sx + dx * rem + (Math.random() - 0.5) * rem * 1.1;
      const ey = sy + dy * rem + (Math.random() - 0.5) * rem * 0.9;
      const ez = sz + dz * rem + (Math.random() - 0.5) * rem * 1.1;
      this.fork(sx, sy, sz, ex, ey, ez, { w: w * 0.5, life, after: after * 0.8, branch: branch - 1, jag: jag * 1.2, levels: Math.max(2, levels - 2) }, depth + 1);
    }
  }

  /** A crackling line drawn for this frame only (tethers, tripwires). */
  line(ax: number, ay: number, az: number, bx: number, by: number, bz: number, w: number, jag: number, levels = 4): void {
    const n = this.path(0, ax, ay, az, bx, by, bz, jag, levels);
    const b = this.bufs[0];
    for (let i = 0; i + 1 < n; i++) { const k = i * 3; this.push(b[k], b[k + 1], b[k + 2], b[k + 3], b[k + 4], b[k + 5], w, 1e-6, 0, 1); }
  }

  /** Age, compact and draw everything. Call once per frame after adding this frame's pieces. */
  update(dt: number): void {
    const s = this.seg;
    let w = 0, kept = 0;
    for (let r = 0; r < this.n; r++) {
      const o = r * F;
      const t = s[o + 7], life = s[o + 8], after = s[o + 9];
      if (t > life + after) continue;
      const main = t <= life;
      const k = main ? 0.75 + Math.random() * 0.5 : Math.max(0, 1 - (t - life) / (after || 1));
      const x0 = s[o], y0 = s[o + 1], z0 = s[o + 2];
      this.d.set(s[o + 3] - x0, s[o + 4] - y0, s[o + 5] - z0);
      const len = this.d.length();
      if (len > 1e-4) {
        const wd = s[o + 6];
        this.q.setFromUnitVectors(this.z, this.d.divideScalar(len));
        const cw = wd * (main ? k : 0.35 * k);
        this.p.set(x0 - this.d.x * cw * 0.5, y0 - this.d.y * cw * 0.5, z0 - this.d.z * cw * 0.5);
        this.m.compose(this.p, this.q, this.s.set(cw, cw, len + cw));
        this.core.setMatrixAt(w, this.m);
        this.core.setColorAt(w, this.col.setScalar(main ? 1 : 0.5 + 0.5 * k));
        const gw = wd * (main ? 7 : 5) * (0.6 + 0.4 * k);
        this.p.set(x0 - this.d.x * gw * 0.3, y0 - this.d.y * gw * 0.3, z0 - this.d.z * gw * 0.3);
        this.m.compose(this.p, this.q, this.s.set(gw, gw, len + gw * 0.6));
        this.glow.setMatrixAt(w, this.m);
        this.glow.setColorAt(w, this.col.setScalar(main ? k : k * 0.45));
        w++;
      }
      // keep it (compact) unless it was a one-frame piece
      s[o + 7] = t + dt;
      if (s[o + 10] === 1) continue;
      if (kept !== r) s.copyWithin(kept * F, o, o + F);
      kept++;
    }
    this.n = kept;
    for (const im of [this.core, this.glow]) {
      im.count = w;
      im.instanceMatrix.needsUpdate = true;
      if (im.instanceColor) im.instanceColor.needsUpdate = true;
    }
  }
}

// ------------------------------------------------------------------ rods

export interface RodMesh { g: THREE.Group; disc: THREE.Mesh }

export class RodArt {
  private shaftGeo: THREE.BufferGeometry;
  private coilGeo: THREE.BufferGeometry;
  private headGeo: THREE.BufferGeometry;
  private discGeo: THREE.BufferGeometry;
  private metal: THREE.Material;
  private coil: THREE.Material;
  private head: THREE.Material;
  private discMat: THREE.Material;

  constructor() {
    const shaft = new THREE.CylinderGeometry(0.055, 0.02, 2.0, 6);
    shaft.translate(0, 0.7, 0); // tip at -0.3 (in the ground), top at 1.7
    this.shaftGeo = shaft;
    const pts: THREE.Vector3[] = [];
    for (let i = 0; i <= 80; i++) { const t = i / 80, a = t * Math.PI * 2 * 4.5; pts.push(new THREE.Vector3(Math.cos(a) * 0.12, 1.05 + t * 0.55, Math.sin(a) * 0.12)); }
    this.coilGeo = new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts), 120, 0.028, 5, false);
    this.headGeo = new THREE.OctahedronGeometry(0.13, 0).translate(0, 1.82, 0);
    this.discGeo = new THREE.CircleGeometry(1, 28).rotateX(-Math.PI / 2);
    const metal = new THREE.MeshStandardNodeMaterial({ color: 0x2b2836, metalness: 0.75, roughness: 0.32 });
    metal.emissiveNode = vec3(0.25, 0.12, 0.6).mul(smoothstep(0.9, 1.7, positionLocal.y));
    this.metal = metal;
    const hum = mx_noise_float(vec3(positionLocal.y.mul(9).sub(time.mul(14)), time.mul(22), 0)).mul(0.5).add(0.5);
    const coil = new THREE.MeshBasicNodeMaterial();
    coil.colorNode = mix(vec3(0.9, 0.45, 3.2), vec3(3.2, 3.0, 4.6), smoothstep(0.55, 0.85, hum));
    this.coil = coil;
    const head = new THREE.MeshBasicNodeMaterial();
    head.colorNode = vec3(3.6, 3.3, 5).mul(mx_noise_float(vec3(time.mul(30), 0, 0)).mul(0.35).add(0.9));
    this.head = head;
    const disc = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    const r = uv().sub(0.5).length().mul(2);
    const crawl = mx_noise_float(vec3(positionWorld.x.mul(3), positionWorld.z.mul(3), time.mul(8))).mul(0.5).add(0.5);
    disc.colorNode = vec3(1.2, 0.6, 3.4);
    disc.opacityNode = smoothstep(1, 0.2, r).mul(smoothstep(0.55, 0.75, crawl).mul(0.7).add(0.15));
    this.discMat = disc;
  }

  make(scene: THREE.Scene): RodMesh {
    const g = new THREE.Group();
    const s = new THREE.Mesh(this.shaftGeo, this.metal); s.castShadow = true;
    g.add(s, new THREE.Mesh(this.coilGeo, this.coil), new THREE.Mesh(this.headGeo, this.head));
    g.visible = false;
    const disc = new THREE.Mesh(this.discGeo, this.discMat);
    disc.visible = false; disc.renderOrder = 2;
    scene.add(g, disc);
    return { g, disc };
  }
}

// ------------------------------------------------------------------ storm cloud + marker ring + triangle field

export interface Cloud { g: THREE.Group; ring: THREE.Mesh; flash: ReturnType<typeof uniform>; t: number; dur: number; x: number; y: number; z: number; r: number }

export function makeCloud(scene: THREE.Scene): Cloud {
  const flash = uniform(0);
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 1, flatShading: false });
  const n = mx_noise_float(positionWorld.mul(0.45).add(vec3(0, time.mul(0.3), 0))).mul(0.5).add(0.5);
  m.colorNode = mix(vec3(0.09, 0.08, 0.14), vec3(0.3, 0.27, 0.4), n);
  m.emissiveNode = vec3(1.4, 0.8, 4).mul(float(flash)).mul(n.add(0.3)).add(vec3(0.06, 0.03, 0.14).mul(smoothstep(0.2, -0.6, positionLocal.y)));
  const geo = new THREE.IcosahedronGeometry(1, 2);
  const g = new THREE.Group();
  for (let i = 0; i < 18; i++) {
    const a = (i / 18) * Math.PI * 2 + Math.random() * 0.2, d = 0.55 + Math.random() * 0.45;
    const p = new THREE.Mesh(geo, m);
    const s = 0.22 + Math.random() * 0.14;
    p.position.set(Math.cos(a) * d, (Math.random() - 0.5) * 0.08, Math.sin(a) * d);
    p.scale.set(s * (1.2 + Math.random() * 0.5), s * 0.55, s * (1.1 + Math.random() * 0.4));
    g.add(p);
  }
  g.visible = false;
  const rm = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
  const rr = uv().sub(0.5).length().mul(2);
  const ang = mx_noise_float(vec3(positionWorld.x.mul(0.8), positionWorld.z.mul(0.8), time.mul(3))).mul(0.5).add(0.5);
  rm.colorNode = vec3(1.4, 0.7, 4.0);
  rm.opacityNode = smoothstep(0.9, 0.98, rr).mul(smoothstep(1.0, 0.985, rr)).mul(0.9).add(smoothstep(0.98, 0.2, rr).mul(smoothstep(0.6, 0.8, ang)).mul(0.18)).mul(float(flash).mul(0.6).add(0.7));
  const ring = new THREE.Mesh(new THREE.CircleGeometry(1, 64).rotateX(-Math.PI / 2), rm);
  ring.visible = false; ring.renderOrder = 2; ring.frustumCulled = false;
  scene.add(g, ring);
  return { g, ring, flash, t: 9, dur: 0, x: 0, y: 0, z: 0, r: 10 };
}

/** A flat electric triangle between three rods (Triangle evolution). */
export function makeField(scene: THREE.Scene): { mesh: THREE.Mesh; pos: THREE.BufferAttribute } {
  const g = new THREE.BufferGeometry();
  const pos = new THREE.BufferAttribute(new Float32Array(9), 3);
  g.setAttribute('position', pos);
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
  const n = mx_noise_float(vec3(positionWorld.x.mul(1.6), positionWorld.z.mul(1.6), time.mul(6))).mul(0.5).add(0.5);
  const veins = smoothstep(0.04, 0.0, abs(n.sub(0.5)));
  m.colorNode = mix(vec3(0.8, 0.4, 2.6), vec3(3, 2.8, 4.6), veins);
  m.opacityNode = veins.mul(0.75).add(0.08);
  const mesh = new THREE.Mesh(g, m);
  mesh.visible = false; mesh.frustumCulled = false; mesh.renderOrder = 2;
  scene.add(mesh);
  return { mesh, pos };
}
