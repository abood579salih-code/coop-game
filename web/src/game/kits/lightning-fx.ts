import * as THREE from 'three/webgpu';
import {
  abs, atan, attribute, cameraPosition, cameraProjectionMatrix, cameraViewMatrix, clamp, cross, float, min, mix, mx_fractal_noise_float, mx_noise_float,
  normalize, positionGeometry, positionLocal, positionView, positionWorld, pow, sin, smoothstep, time, uniform, uv, varying, vec3, vec4,
} from 'three/tsl';

/**
 * Lightning visuals (Live Wire kit). Everything is pooled; per-frame code only writes typed arrays.
 *
 *  Bolts     Jagged forked bolts drawn as camera-facing ribbons: a thin white-hot core inside a wide
 *            blue-violet glow, tapered ends. Live bolts re-strike (new path) every ~40-60 ms and leave a
 *            fading afterimage. `line()` draws a per-frame arc (tethers, tripwires) whose jag changes
 *            at the same strobe rate, with optional writhing.
 *  Flashes   Billboard starbursts (core + jagged rays) for impacts; size capped by distance so they never
 *            fill the screen up close.
 *  Decals    Ground shock rings (jagged electric edge, veins inside) and Lichtenberg scorch marks.
 *  Crawlers  Little arcs that skitter outward along the ground after big hits.
 *  RodArt    Lightning rod: dark metal, brass bands, glowing coil, tesla prongs, spinning halo, ground ring.
 *  Cloud     Storm cloud made of billboard puff cards with internal lightning glow.
 *
 * Screen safety: every additive piece fades out inside ~1.5 m of the camera and ribbons / flashes clamp
 * their on-screen size by distance (thin near, never thinner than ~1 px far away).
 */

const rnd = Math.random;
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _p = new THREE.Vector3(), _s = new THREE.Vector3(), _e = new THREE.Euler();

/** Fade for additive effects close to the eye (by distance), so nothing whites out the screen up close. */
const EYE0 = 0.4, EYE1 = 2.0;

// ------------------------------------------------------------------ bolts (ribbons)

const SEG_MAX = 7000;
const PMAX = 180; // points per bolt path (main + branches)
const RMAX = 10; // polylines per bolt path
const BOLT_MAX = 240;
const GLOW_K = 5.5; // glow half-width / core width

const CORE_COL = [2.3, 2.3, 2.9] as const;

class Path {
  p = new Float32Array(PMAX * 5); // x y z w s
  rs = new Int16Array(RMAX);
  rl = new Int16Array(RMAX);
  nr = 0;
  np = 0;
}

interface BoltRec {
  on: boolean; ax: number; ay: number; az: number; bx: number; by: number; bz: number;
  w: number; jag: number; branch: number; levels: number; life: number; after: number; restrike: number;
  t: number; rt: number; ghost: number; inten: number; p: Path; g: Path;
}

export interface ForkOpts {
  /** Core width (m). Glow is ~5.5x wider. */ w?: number;
  /** Seconds of live re-striking. */ life?: number;
  /** Seconds of fading afterimage. */ after?: number;
  /** 0..3 sub-branches. */ branch?: number;
  /** Jaggedness (fraction of length). */ jag?: number;
  /** Subdivision levels (2^n segments on the main path). */ levels?: number;
  /** Re-strike period (s); 0 = never. */ restrike?: number;
  /** Brightness multiplier. */ inten?: number;
}

export class Bolts {
  private pos: Float32Array;
  private at: Float32Array;
  private aw: Float32Array;
  private posA: THREE.BufferAttribute;
  private atA: THREE.BufferAttribute;
  private awA: THREE.BufferAttribute;
  private geo: THREE.BufferGeometry;
  private n = 0; // segments written this frame
  private recs: BoltRec[] = [];
  private tmp = new Path();
  private o1 = new Float32Array(65);
  private o2 = new Float32Array(65);
  private seed = 1;
  time = 0;

  constructor(scene: THREE.Scene) {
    const vcount = SEG_MAX * 4;
    this.pos = new Float32Array(vcount * 3);
    this.at = new Float32Array(vcount * 4);
    this.aw = new Float32Array(vcount * 4);
    const g = new THREE.BufferGeometry();
    this.posA = new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage);
    this.atA = new THREE.BufferAttribute(this.at, 4).setUsage(THREE.DynamicDrawUsage);
    this.awA = new THREE.BufferAttribute(this.aw, 4).setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('position', this.posA);
    g.setAttribute('aT', this.atA);
    g.setAttribute('aW', this.awA);
    const idx = new Uint16Array(SEG_MAX * 6);
    for (let i = 0; i < SEG_MAX; i++) {
      const v = i * 4, o = i * 6;
      idx[o] = v; idx[o + 1] = v + 1; idx[o + 2] = v + 2; idx[o + 3] = v + 2; idx[o + 4] = v + 1; idx[o + 5] = v + 3;
    }
    g.setIndex(new THREE.BufferAttribute(idx, 1));
    g.setDrawRange(0, 0);
    this.geo = g;

    const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
    const aT = attribute('aT', 'vec4'), aW = attribute('aW', 'vec4');
    const P = positionGeometry;
    const toCam = cameraPosition.sub(P);
    const dist = toCam.length();
    const side = normalize(cross(aT.xyz, toCam).add(vec3(0, 1e-6, 1e-6)));
    // core and glow half-widths, clamped by distance: thin near the eye, never sub-pixel far away
    const wc = clamp(aW.x.mul(0.5), dist.mul(0.0017), dist.mul(0.007));
    const wq = clamp(aW.x.mul(GLOW_K), dist.mul(0.0075), dist.mul(0.032));
    m.positionNode = P.add(side.mul(aT.w.mul(wq)));
    const ratio = varying(wc.div(wq));
    const vDist = varying(dist);
    const a = abs(aT.w);
    const g1 = clamp(float(1).sub(a), 0, 1);
    // wide soft violet halo + a tighter electric-blue sheath hugging the core
    const halo = g1.mul(g1);
    const sheath = pow(g1, float(7));
    const core = smoothstep(ratio, ratio.mul(0.3), a);
    const n = mx_noise_float(vec3(aW.w.mul(11).sub(time.mul(23)), time.mul(7), aW.w)).mul(0.4).add(1);
    const col = vec3(0.6, 0.24, 2.1).mul(halo.mul(0.55)).add(vec3(0.5, 0.9, 3.0).mul(sheath.mul(0.9))).add(vec3(...CORE_COL).mul(core).mul(aW.z));
    m.colorNode = col.mul(aW.y).mul(n).mul(smoothstep(EYE0, EYE1, vDist));
    m.opacityNode = float(1);
    const mesh = new THREE.Mesh(g, m);
    mesh.frustumCulled = false;
    mesh.renderOrder = 4;
    mesh.matrixAutoUpdate = false;
    scene.add(mesh);

    for (let i = 0; i < BOLT_MAX; i++) {
      this.recs.push({ on: false, ax: 0, ay: 0, az: 0, bx: 0, by: 0, bz: 0, w: 0, jag: 0, branch: 0, levels: 3, life: 0, after: 0, restrike: 0, t: 0, rt: 0, ghost: 0, inten: 1, p: new Path(), g: new Path() });
    }
  }

  // -------------------------------------------------------- random (seedable, so per-frame arcs hold still between strobes)
  private r(): number {
    let t = (this.seed = (this.seed + 0x6d2b79f5) | 0);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }

  /** Append one jagged polyline a->b. prof 0 = main (soft start, mild taper), 1 = branch (tapers to a point). */
  private poly(path: Path, ax: number, ay: number, az: number, bx: number, by: number, bz: number, levels: number, jag: number, w0: number, w1: number, prof: number, writhe: number): number {
    const n = (1 << levels) + 1;
    if (path.nr >= RMAX || path.np + n > PMAX) return -1;
    let dx = bx - ax, dy = by - ay, dz = bz - az;
    const len = Math.hypot(dx, dy, dz) || 1e-4;
    dx /= len; dy /= len; dz /= len;
    // perpendicular basis
    let ux = 0, uy = 1;
    if (Math.abs(dy) > 0.9) { ux = 1; uy = 0; }
    let e1x = -dz * uy, e1y = dz * ux, e1z = dx * uy - dy * ux;
    const el = Math.hypot(e1x, e1y, e1z) || 1; e1x /= el; e1y /= el; e1z /= el;
    const e2x = dy * e1z - dz * e1y, e2y = dz * e1x - dx * e1z, e2z = dx * e1y - dy * e1x;
    const o1 = this.o1, o2 = this.o2;
    o1[0] = o2[0] = o1[n - 1] = o2[n - 1] = 0;
    let amp = len * jag;
    for (let step = n - 1; step > 1; step >>= 1) {
      const h = step >> 1;
      for (let i = 0; i + step < n; i += step) {
        o1[i + h] = (o1[i] + o1[i + step]) * 0.5 + (this.r() - 0.5) * amp;
        o2[i + h] = (o2[i] + o2[i + step]) * 0.5 + (this.r() - 0.5) * amp;
      }
      amp *= 0.56;
    }
    if (writhe > 0) {
      const T = this.time, wr = writhe * len, ph = this.r() * 0.6;
      for (let i = 1; i < n - 1; i++) {
        const s = i / (n - 1), env = Math.sin(Math.PI * s);
        o1[i] += Math.sin(s * 8.2 + T * 9 + ph) * wr * env;
        o2[i] += Math.sin(s * 5.1 - T * 7.3 + ph * 2) * wr * env;
      }
    }
    const start = path.np, p = path.p;
    for (let i = 0; i < n; i++) {
      const s = i / (n - 1), o = (start + i) * 5;
      const l = s * len;
      p[o] = ax + dx * l + e1x * o1[i] + e2x * o2[i];
      p[o + 1] = ay + dy * l + e1y * o1[i] + e2y * o2[i];
      p[o + 2] = az + dz * l + e1z * o1[i] + e2z * o2[i];
      let w = w0 + (w1 - w0) * s;
      if (prof === 0) w *= 0.4 + 0.6 * Math.min(1, s / 0.1);
      p[o + 3] = w;
      p[o + 4] = s;
    }
    path.rs[path.nr] = start; path.rl[path.nr] = n; path.nr++;
    path.np += n;
    return start;
  }

  /** Full bolt: main path + 1..3 branches (+ a twig or two). */
  private gen(path: Path, ax: number, ay: number, az: number, bx: number, by: number, bz: number, w: number, jag: number, levels: number, branch: number, writhe: number): void {
    path.nr = 0; path.np = 0;
    const main = this.poly(path, ax, ay, az, bx, by, bz, levels, jag, w, w * 0.6, 0, writhe);
    if (main < 0 || branch <= 0) return;
    const len = Math.hypot(bx - ax, by - ay, bz - az) || 1;
    const dx = (bx - ax) / len, dy = (by - ay) / len, dz = (bz - az) / len;
    const n = (1 << levels) + 1;
    const nb = Math.min(3, 1 + Math.floor(this.r() * branch + (len > 8 ? 0.6 : 0)));
    const p = path.p;
    for (let k = 0; k < nb; k++) {
      const i = Math.floor((0.12 + this.r() * 0.62) * (n - 1)), o = (main + i) * 5;
      const sx = p[o], sy = p[o + 1], sz = p[o + 2], sw = p[o + 3];
      const bl = len * (0.14 + this.r() * 0.3) * (1 - (i / n) * 0.5);
      let ex = dx + (this.r() - 0.5) * 1.5, ey = dy + (this.r() - 0.5) * 1.2, ez = dz + (this.r() - 0.5) * 1.5;
      const el = Math.hypot(ex, ey, ez) || 1; ex /= el; ey /= el; ez /= el;
      const lv = Math.max(2, levels - 2);
      const b = this.poly(path, sx, sy, sz, sx + ex * bl, sy + ey * bl, sz + ez * bl, lv, jag * 1.3, sw * 0.62, sw * 0.08, 1, 0);
      if (b >= 0 && branch >= 2 && this.r() < 0.55) {
        const o2 = (b + ((1 << lv) >> 1)) * 5;
        const bl2 = bl * 0.45;
        let fx = ex + (this.r() - 0.5) * 1.6, fy = ey + (this.r() - 0.5) * 1.2, fz = ez + (this.r() - 0.5) * 1.6;
        const fl = Math.hypot(fx, fy, fz) || 1; fx /= fl; fy /= fl; fz /= fl;
        this.poly(path, p[o2], p[o2 + 1], p[o2 + 2], p[o2] + fx * bl2, p[o2 + 1] + fy * bl2, p[o2 + 2] + fz * bl2, Math.max(1, lv - 1), jag * 1.4, p[o2 + 3] * 0.6, p[o2 + 3] * 0.06, 1, 0);
      }
    }
  }

  private vtx(v: number, x: number, y: number, z: number, tx: number, ty: number, tz: number, side: number, w: number, inten: number, core: number, s: number): void {
    const a = v * 3, b = v * 4;
    this.pos[a] = x; this.pos[a + 1] = y; this.pos[a + 2] = z;
    this.at[b] = tx; this.at[b + 1] = ty; this.at[b + 2] = tz; this.at[b + 3] = side;
    this.aw[b] = w; this.aw[b + 1] = inten; this.aw[b + 2] = core; this.aw[b + 3] = s;
  }

  /** Write a path's ribbons into this frame's buffers. */
  private emit(path: Path, inten: number, core: number, wmul: number, seed: number): void {
    const p = path.p;
    for (let r = 0; r < path.nr; r++) {
      const st = path.rs[r], len = path.rl[r];
      const o = st * 5;
      let px = p[o], py = p[o + 1], pz = p[o + 2], pw = p[o + 3], ps = p[o + 4];
      let tx = p[o + 5] - px, ty = p[o + 6] - py, tz = p[o + 7] - pz;
      for (let j = 0; j + 1 < len; j++) {
        if (this.n >= SEG_MAX) return;
        const o1 = (st + j + 1) * 5;
        const qx = p[o1], qy = p[o1 + 1], qz = p[o1 + 2], qw = p[o1 + 3], qs = p[o1 + 4];
        // tangent at q: next - prev (or the last segment)
        let ux: number, uy: number, uz: number;
        if (j + 2 < len) { const o2 = o1 + 5; ux = p[o2] - px; uy = p[o2 + 1] - py; uz = p[o2 + 2] - pz; } else { ux = qx - px; uy = qy - py; uz = qz - pz; }
        const tl = Math.hypot(tx, ty, tz) || 1, ul = Math.hypot(ux, uy, uz) || 1;
        const v = this.n * 4;
        const s0 = seed + ps, s1 = seed + qs;
        this.vtx(v, px, py, pz, tx / tl, ty / tl, tz / tl, -1, pw * wmul, inten, core, s0);
        this.vtx(v + 1, px, py, pz, tx / tl, ty / tl, tz / tl, 1, pw * wmul, inten, core, s0);
        this.vtx(v + 2, qx, qy, qz, ux / ul, uy / ul, uz / ul, -1, qw * wmul, inten, core, s1);
        this.vtx(v + 3, qx, qy, qz, ux / ul, uy / ul, uz / ul, 1, qw * wmul, inten, core, s1);
        this.n++;
        px = qx; py = qy; pz = qz; pw = qw; ps = qs; tx = ux; ty = uy; tz = uz;
      }
    }
  }

  /** One straight glowing streak for this frame (sparks). */
  streak(ax: number, ay: number, az: number, bx: number, by: number, bz: number, w: number, inten: number): void {
    if (this.n >= SEG_MAX) return;
    let tx = bx - ax, ty = by - ay, tz = bz - az;
    const l = Math.hypot(tx, ty, tz) || 1; tx /= l; ty /= l; tz /= l;
    const v = this.n * 4, s = (ax * 7.3) % 5;
    this.vtx(v, ax, ay, az, tx, ty, tz, -1, w * 0.4, inten, 1, s);
    this.vtx(v + 1, ax, ay, az, tx, ty, tz, 1, w * 0.4, inten, 1, s);
    this.vtx(v + 2, bx, by, bz, tx, ty, tz, -1, w, inten, 1, s + 0.2);
    this.vtx(v + 3, bx, by, bz, tx, ty, tz, 1, w, inten, 1, s + 0.2);
    this.n++;
  }

  /** A forked bolt that re-strikes while alive and leaves an afterimage. */
  fork(ax: number, ay: number, az: number, bx: number, by: number, bz: number, o: ForkOpts = {}): void {
    let rec: BoltRec | null = null, oldest = -Infinity;
    for (const r of this.recs) {
      if (!r.on) { rec = r; break; }
      const age = r.t - r.life;
      if (age > oldest) { oldest = age; rec = r; }
    }
    if (!rec) return;
    const len = Math.hypot(bx - ax, by - ay, bz - az);
    rec.on = true;
    rec.ax = ax; rec.ay = ay; rec.az = az; rec.bx = bx; rec.by = by; rec.bz = bz;
    rec.w = o.w ?? 0.1; rec.jag = o.jag ?? 0.16; rec.branch = o.branch ?? 2;
    rec.levels = Math.min(6, o.levels ?? (len > 10 ? 5 : len > 3 ? 4 : 3));
    rec.life = o.life ?? 0.1; rec.after = o.after ?? 0.16; rec.restrike = o.restrike ?? 0.05;
    rec.inten = o.inten ?? 1;
    rec.t = 0; rec.rt = rec.restrike * (0.8 + rnd() * 0.4); rec.ghost = 0;
    this.seed = (rnd() * 4294967296) | 0;
    this.gen(rec.p, ax, ay, az, bx, by, bz, rec.w, rec.jag, rec.levels, rec.branch, 0);
  }

  /**
   * An arc drawn for this frame only (tethers, tripwires). `key` keeps its shape steady between strobes
   * (~every 50 ms) so it crackles instead of fizzing; `writhe` adds a slow snake-like sway.
   */
  line(ax: number, ay: number, az: number, bx: number, by: number, bz: number, w: number, jag: number, levels = 4, key = 0, writhe = 0, inten = 1, branch = 0): void {
    const step = Math.floor(this.time * 20 + (key % 7) * 0.13);
    this.seed = (Math.imul(key | 0, 0x9e3779b1) ^ Math.imul(step, 0x85ebca6b)) | 0;
    this.gen(this.tmp, ax, ay, az, bx, by, bz, w, jag, Math.min(6, levels), branch, writhe);
    const fl = 0.8 + this.r() * 0.4;
    this.emit(this.tmp, inten * fl, 1, 1, (key % 97) * 0.37);
  }

  private upload(attr: THREE.BufferAttribute, count: number): void {
    attr.clearUpdateRanges();
    attr.addUpdateRange(0, count);
    attr.needsUpdate = true;
  }

  /** Age, re-strike and draw everything. Call once per frame after this frame's lines. */
  update(dt: number): void {
    this.time += dt;
    for (const r of this.recs) {
      if (!r.on) continue;
      r.t += dt;
      if (r.t > r.life + r.after) { r.on = false; continue; }
      const live = r.t <= r.life;
      if (live && r.restrike > 0) {
        r.rt -= dt;
        if (r.rt <= 0) {
          r.rt = r.restrike * (0.8 + rnd() * 0.4);
          const t = r.g; r.g = r.p; r.p = t; r.ghost = 1;
          this.seed = (rnd() * 4294967296) | 0;
          this.gen(r.p, r.ax, r.ay, r.az, r.bx, r.by, r.bz, r.w, r.jag, r.levels, r.branch, 0);
        }
      }
      const sd = Math.abs(r.ax * 3.1 + r.bz * 1.7) % 13;
      if (live) {
        // strobing: brightest right at the strike, flickering after
        const fresh = 1 + Math.max(0, 1 - r.t / 0.05) * 0.5;
        this.emit(r.p, r.inten * fresh * (0.8 + rnd() * 0.35), 1, 1, sd);
      } else {
        const k = 1 - (r.t - r.life) / (r.after || 1);
        this.emit(r.p, r.inten * k * 0.75, k * k * 0.7, 0.55 + 0.45 * k, sd);
      }
      if (r.ghost > 0) {
        this.emit(r.g, r.inten * 0.32 * r.ghost, 0.25 * r.ghost, 0.8, sd + 3);
        r.ghost = Math.max(0, r.ghost - dt * 9);
      }
    }
    const n = this.n;
    this.geo.setDrawRange(0, n * 6);
    if (n > 0) {
      this.upload(this.posA, n * 12);
      this.upload(this.atA, n * 16);
      this.upload(this.awA, n * 16);
    }
    this.n = 0;
  }
}

// ------------------------------------------------------------------ flashes (billboard starbursts)

function quadGeo(cap: number, attrs: string[]): { g: THREE.InstancedBufferGeometry; bufs: THREE.InstancedBufferAttribute[] } {
  const base = new THREE.PlaneGeometry(2, 2);
  const g = new THREE.InstancedBufferGeometry();
  g.setIndex(base.getIndex());
  g.setAttribute('position', base.getAttribute('position'));
  g.setAttribute('uv', base.getAttribute('uv'));
  const bufs = attrs.map((name) => {
    const b = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    b.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute(name, b);
    return b;
  });
  g.instanceCount = 0;
  return { g, bufs };
}

export class Flashes {
  private x: Float32Array; private y: Float32Array; private z: Float32Array; private size: Float32Array;
  private t: Float32Array; private dur: Float32Array; private seed: Float32Array; private inten: Float32Array;
  private g: THREE.InstancedBufferGeometry;
  private iP: THREE.InstancedBufferAttribute; private iD: THREE.InstancedBufferAttribute;
  private next = 0;

  constructor(scene: THREE.Scene, private cap = 48) {
    const { g, bufs } = quadGeo(cap, ['iP', 'iD']);
    this.g = g; this.iP = bufs[0]; this.iD = bufs[1];
    const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    const iP = attribute('iP', 'vec4'), iD = attribute('iD', 'vec4');
    const age = iD.x, seed = iD.y;
    const mv = cameraViewMatrix.mul(vec4(iP.xyz, 1));
    const dist = mv.z.negate();
    const size = min(iP.w.mul(age.sqrt().mul(0.55).add(0.6)), dist.mul(0.17));
    m.vertexNode = cameraProjectionMatrix.mul(vec4(mv.xy.add(positionGeometry.xy.mul(size)), mv.z, 1));
    const vDist = varying(dist);
    const q = uv().mul(2).sub(1);
    const r = q.length();
    const ang = atan(q.y, q.x).add(seed.mul(6.28));
    const wob = mx_noise_float(vec3(r.mul(5), seed.mul(13), age.mul(3))).mul(0.25);
    const fall = clamp(float(1).sub(r), 0, 1);
    const rays = pow(abs(sin(ang.mul(3).add(wob))), float(28)).mul(fall.mul(fall)).add(pow(abs(sin(ang.mul(2).add(1.1).sub(wob))), float(70)).mul(fall));
    const core = pow(smoothstep(0.34, 0.0, r), float(2));
    const halo = pow(fall, float(3)).mul(0.3);
    const fade = float(1).sub(age).mul(float(1).sub(age));
    const col = vec3(...CORE_COL).mul(core.mul(float(1).sub(age.mul(0.7)))).add(vec3(0.65, 0.42, 2.4).mul(halo.add(rays.mul(0.85))));
    m.colorNode = col.mul(fade).mul(iD.z).mul(smoothstep(EYE0, EYE1, vDist));
    m.opacityNode = float(1);
    const mesh = new THREE.Mesh(g, m);
    mesh.frustumCulled = false; mesh.renderOrder = 5; mesh.matrixAutoUpdate = false;
    scene.add(mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.size = f(); this.t = f(); this.dur = f(); this.seed = f(); this.inten = f();
  }

  add(x: number, y: number, z: number, size: number, dur = 0.16, inten = 1): void {
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y; this.z[i] = z; this.size[i] = size; this.t[i] = 0; this.dur[i] = dur; this.seed[i] = rnd(); this.inten[i] = inten;
  }

  update(dt: number): void {
    let n = 0;
    const P = this.iP.array as Float32Array, D = this.iD.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.t[i] >= this.dur[i]) continue;
      this.t[i] += dt;
      if (this.t[i] >= this.dur[i]) continue;
      const o = n * 4;
      P[o] = this.x[i]; P[o + 1] = this.y[i]; P[o + 2] = this.z[i]; P[o + 3] = this.size[i];
      D[o] = this.t[i] / this.dur[i]; D[o + 1] = this.seed[i]; D[o + 2] = this.inten[i] * (0.85 + rnd() * 0.3);
      n++;
    }
    this.g.instanceCount = n;
    if (n) { this.iP.needsUpdate = true; this.iD.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ ground decals: shock rings + scorches

function ringMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y, inten = d.z;
  const q = uv().mul(2).sub(1);
  const r = q.length();
  const n = mx_noise_float(vec3(q.x.mul(6), q.y.mul(6), seed.mul(17).add(time.mul(5)))).mul(0.5).add(0.5);
  const rr = r.add(n.sub(0.5).mul(0.09));
  const thick = mix(float(0.07), float(0.02), age);
  const edge = smoothstep(thick, float(0), abs(rr.sub(0.9)));
  // electric veins inside (zero-crossings of noise) that crawl outward with the ring
  const vn = mx_noise_float(vec3(q.x.mul(4.5), q.y.mul(4.5), seed.mul(9).add(time.mul(2.5))));
  const veins = smoothstep(0.06, 0.0, abs(vn)).mul(smoothstep(0.92, 0.45, r)).mul(smoothstep(0.1, 0.5, r));
  const inner = smoothstep(0.92, 0.2, r).mul(0.1);
  const fade = pow(float(1).sub(age), float(1.6));
  const col = mix(vec3(0.7, 0.35, 2.4), vec3(2.6, 2.5, 3.5), edge.mul(edge)).mul(edge.mul(1.2)).add(vec3(0.6, 0.45, 2.2).mul(veins.mul(0.9).add(inner)));
  m.colorNode = col.mul(fade).mul(inten).mul(smoothstep(0.4, 2.0, positionView.z.negate()));
  m.opacityNode = float(1);
  return m;
}

function scorchMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -1 });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y;
  const q = uv().mul(2).sub(1);
  const r = q.length();
  const wp = positionWorld;
  const n = mx_fractal_noise_float(vec3(wp.x.mul(1.3), wp.z.mul(1.3), seed.mul(7)), 2, 2.0, 0.5, 1.0);
  // Lichtenberg-ish: ridges of fractal noise, thicker near the centre
  const ridge = abs(mx_fractal_noise_float(vec3(q.x.mul(3.2), q.y.mul(3.2), seed.mul(11)), 3, 2.1, 0.55, 1.0));
  const lines = smoothstep(mix(float(0.03), float(0.11), smoothstep(1, 0, r)), float(0), ridge);
  const body = smoothstep(1.0, 0.25, r.add(n.mul(0.35)));
  const mask = clamp(body.mul(0.75).add(lines.mul(smoothstep(1.0, 0.6, r))), 0, 1);
  const hot = smoothstep(0.35, 0.0, age);
  const char = mix(vec3(0.03, 0.025, 0.045), vec3(0.09, 0.07, 0.1), n.mul(0.5).add(0.5));
  m.colorNode = char.add(vec3(1.3, 0.6, 3.6).mul(lines.mul(hot)));
  m.opacityNode = mask.mul(smoothstep(1.0, 0.7, age)).mul(0.85);
  return m;
}

class Decals {
  readonly mesh: THREE.InstancedMesh;
  private x: Float32Array; private y: Float32Array; private z: Float32Array; private r0: Float32Array; private r1: Float32Array;
  private t: Float32Array; private dur: Float32Array; private seed: Float32Array; private inten: Float32Array;
  private data: THREE.InstancedBufferAttribute;
  private next = 0;

  constructor(scene: THREE.Scene, mat: THREE.Material, private cap: number, order: number) {
    const g = new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2);
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, mat, cap);
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = order;
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.r0 = f(); this.r1 = f(); this.t = f(); this.dur = f(); this.seed = f(); this.inten = f();
  }

  add(x: number, y: number, z: number, r0: number, r1: number, dur: number, inten = 1): void {
    if (y < -50) return;
    const i = this.next;
    this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y + 0.04 + rnd() * 0.02; this.z[i] = z; this.r0[i] = r0; this.r1[i] = r1;
    this.t[i] = 0; this.dur[i] = dur; this.seed[i] = rnd(); this.inten[i] = inten;
  }

  update(dt: number): void {
    let n = 0;
    const arr = this.data.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.t[i] >= this.dur[i]) continue;
      this.t[i] += dt;
      if (this.t[i] >= this.dur[i]) continue;
      const k = this.t[i] / this.dur[i];
      const e = 1 - (1 - k) ** 3;
      _p.set(this.x[i], this.y[i], this.z[i]);
      _q.setFromEuler(_e.set(0, this.seed[i] * 6.28, 0));
      _m.compose(_p, _q, _s.setScalar(this.r0[i] + (this.r1[i] - this.r0[i]) * e));
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = k; arr[n * 4 + 1] = this.seed[i]; arr[n * 4 + 2] = this.inten[i];
      n++;
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ the bundle

interface Crawler { on: boolean; x: number; z: number; a: number; sp: number; t: number; dur: number; key: number; tx: number; tz: number }

const SPARK_MAX = 360;

/** All lightning effect pools for one kit instance. */
export class LightningFx {
  readonly bolts: Bolts;
  readonly flashes: Flashes;
  readonly rings: Decals;
  readonly scorches: Decals;
  private crawlers: Crawler[] = [];
  private ck = 1;
  // sparks: tiny white-violet streaks (drawn through the bolt ribbons so they fade near the eye)
  private sp = new Float32Array(SPARK_MAX * 10); // x y z vx vy vz life max floor w
  private sn = 0;

  constructor(scene: THREE.Scene, private ground: (x: number, z: number) => number) {
    this.bolts = new Bolts(scene);
    this.flashes = new Flashes(scene, 48);
    this.rings = new Decals(scene, ringMaterial(), 24, 2);
    this.scorches = new Decals(scene, scorchMaterial(), 32, 1);
    for (let i = 0; i < 64; i++) this.crawlers.push({ on: false, x: 0, z: 0, a: 0, sp: 0, t: 0, dur: 0, key: 0, tx: 0, tz: 0 });
  }

  flash(x: number, y: number, z: number, size: number, dur = 0.16, inten = 1): void { this.flashes.add(x, y, z, size, dur, inten); }
  ring(x: number, y: number, z: number, r: number, dur = 0.45, inten = 1): void { this.rings.add(x, y, z, r * 0.25, r, dur, inten); }
  scorch(x: number, y: number, z: number, r: number, dur = 6): void { this.scorches.add(x, y, z, r * 0.8, r, dur); }

  /** `n` sparks bursting from a point at ~`speed` m/s. */
  sparks(x: number, y: number, z: number, n: number, speed = 6, size = 0.06): void {
    let floor = this.ground(x, z);
    if (floor < -50) floor = y - 30;
    for (let i = 0; i < n; i++) {
      let o: number;
      if (this.sn < SPARK_MAX) o = this.sn++ * 10;
      else o = Math.floor(rnd() * SPARK_MAX) * 10;
      const a = rnd() * Math.PI * 2, u = rnd() * 2 - 1, k = Math.sqrt(1 - u * u), v = speed * (0.35 + rnd() * 0.8);
      const life = 0.2 + rnd() * 0.35;
      const s = this.sp;
      s[o] = x; s[o + 1] = y; s[o + 2] = z;
      s[o + 3] = Math.cos(a) * k * v; s[o + 4] = Math.abs(u) * v + 1.5; s[o + 5] = Math.sin(a) * k * v;
      s[o + 6] = life; s[o + 7] = life; s[o + 8] = floor; s[o + 9] = Math.min(0.1, size) * (0.6 + rnd() * 0.8);
    }
  }

  private tickSparks(dt: number): void {
    const s = this.sp, drag = Math.exp(-2.5 * dt);
    let w = 0;
    for (let r = 0; r < this.sn; r++) {
      const o = r * 10;
      const life = s[o + 6] - dt;
      if (life <= 0) continue;
      s[o + 6] = life;
      s[o + 4] -= 12 * dt;
      s[o + 3] *= drag; s[o + 4] *= drag; s[o + 5] *= drag;
      s[o] += s[o + 3] * dt; s[o + 1] += s[o + 4] * dt; s[o + 2] += s[o + 5] * dt;
      if (s[o + 1] < s[o + 8] + 0.03) { s[o + 1] = s[o + 8] + 0.03; s[o + 4] = Math.abs(s[o + 4]) * 0.35; s[o + 3] *= 0.6; s[o + 5] *= 0.6; }
      const k = life / s[o + 7], tl = 0.028 + 0.012 * k;
      this.bolts.streak(s[o] - s[o + 3] * tl, s[o + 1] - s[o + 4] * tl, s[o + 2] - s[o + 5] * tl, s[o], s[o + 1], s[o + 2], s[o + 9] * (0.4 + 0.6 * k), (0.5 + 0.8 * k) * (rnd() < 0.15 ? 0.3 : 1));
      if (w !== r) s.copyWithin(w * 10, o, o + 10);
      w++;
    }
    this.sn = w;
  }

  /** `n` little arcs that skitter outward along the ground from (x, z) up to ~`reach` m. */
  crawl(x: number, z: number, n: number, reach: number): void {
    for (let i = 0; i < n; i++) {
      const c = this.crawlers.find((k) => !k.on);
      if (!c) return;
      const a = (i / n) * Math.PI * 2 + rnd() * 0.8;
      const dur = 0.3 + rnd() * 0.35;
      c.on = true; c.x = c.tx = x; c.z = c.tz = z; c.a = a; c.t = 0; c.dur = dur; c.sp = (reach * (0.6 + rnd() * 0.5)) / dur; c.key = this.ck++;
    }
  }

  update(dt: number): void {
    for (const c of this.crawlers) {
      if (!c.on) continue;
      c.t += dt;
      if (c.t >= c.dur) { c.on = false; continue; }
      c.a += (rnd() - 0.5) * dt * 10;
      c.x += Math.cos(c.a) * c.sp * dt; c.z += Math.sin(c.a) * c.sp * dt;
      // the tail lags behind the head
      const lag = Math.min(1, dt * 9);
      c.tx += (c.x - c.tx) * lag; c.tz += (c.z - c.tz) * lag;
      const gh = this.ground(c.x, c.z), gt = this.ground(c.tx, c.tz);
      if (gh < -50) { c.on = false; continue; }
      const k = 1 - c.t / c.dur;
      this.bolts.line(c.tx, (gt > -50 ? gt : gh) + 0.06, c.tz, c.x, gh + 0.08, c.z, 0.035 * (0.5 + k), 0.28, 3, c.key, 0, 0.7 + k * 0.5);
      if (rnd() < dt * 14) this.sparks(c.x, gh + 0.1, c.z, 1, 2.5, 0.04);
    }
    this.tickSparks(dt);
    this.flashes.update(dt);
    this.rings.update(dt);
    this.scorches.update(dt);
  }
}

// ------------------------------------------------------------------ rods

export interface RodMesh { g: THREE.Group; disc: THREE.Mesh; halo: THREE.Mesh }

export class RodArt {
  private shaftGeo: THREE.BufferGeometry;
  private bandGeo: THREE.BufferGeometry;
  private coilGeo: THREE.BufferGeometry;
  private prongGeo: THREE.BufferGeometry;
  private headGeo: THREE.BufferGeometry;
  private haloGeo: THREE.BufferGeometry;
  private discGeo: THREE.BufferGeometry;
  private metal: THREE.Material;
  private brass: THREE.Material;
  private coil: THREE.Material;
  private head: THREE.Material;
  private haloMat: THREE.Material;
  private discMat: THREE.Material;

  constructor() {
    // shaft: tip at -0.3 (in the ground), top at 1.7; local -y leads in flight
    const shaft = new THREE.CylinderGeometry(0.06, 0.018, 2.0, 8);
    shaft.translate(0, 0.7, 0);
    this.shaftGeo = shaft;
    this.bandGeo = new THREE.CylinderGeometry(0.085, 0.085, 0.07, 10);
    const pts: THREE.Vector3[] = [];
    for (let i = 0; i <= 90; i++) { const t = i / 90, a = t * Math.PI * 2 * 5; pts.push(new THREE.Vector3(Math.cos(a) * 0.115, 1.0 + t * 0.55, Math.sin(a) * 0.115)); }
    this.coilGeo = new THREE.TubeGeometry(new THREE.CatmullRomCurve3(pts), 140, 0.018, 5, false);
    // tesla prongs: three thin spikes splaying out from the top
    const prong = new THREE.ConeGeometry(0.03, 0.42, 5);
    prong.translate(0, 0.21, 0);
    this.prongGeo = prong;
    this.headGeo = new THREE.OctahedronGeometry(0.1, 0).scale(1, 1.6, 1).translate(0, 1.86, 0);
    this.haloGeo = new THREE.TorusGeometry(0.21, 0.013, 6, 40).rotateX(Math.PI / 2);
    this.discGeo = new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2);

    const metal = new THREE.MeshStandardNodeMaterial({ color: 0x24222e, metalness: 0.8, roughness: 0.3 });
    metal.emissiveNode = vec3(0.3, 0.14, 0.75).mul(smoothstep(0.85, 1.75, positionLocal.y));
    this.metal = metal;
    this.brass = new THREE.MeshStandardNodeMaterial({ color: 0xb08a4a, metalness: 0.85, roughness: 0.35 });
    const hum = mx_noise_float(vec3(positionLocal.y.mul(9).sub(time.mul(14)), time.mul(22), 0)).mul(0.5).add(0.5);
    const coil = new THREE.MeshBasicNodeMaterial();
    coil.colorNode = mix(vec3(0.22, 0.09, 0.85), vec3(2.4, 2.4, 3.6), smoothstep(0.6, 0.85, hum));
    this.coil = coil;
    const head = new THREE.MeshBasicNodeMaterial();
    head.colorNode = vec3(2.8, 2.6, 4.2).mul(mx_noise_float(vec3(time.mul(30), 0, 0)).mul(0.35).add(0.9));
    this.head = head;
    const halo = new THREE.MeshBasicNodeMaterial();
    const hn = mx_noise_float(vec3(positionLocal.x.mul(8), positionLocal.z.mul(8), time.mul(9))).mul(0.5).add(0.5);
    halo.colorNode = mix(vec3(0.3, 0.12, 1.2), vec3(2.4, 2.4, 3.6), smoothstep(0.62, 0.8, hn));
    this.haloMat = halo;
    // electrified ground ring: thin bright circle, a dashed inner circle that rotates, veins between
    const disc = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
    const q = uv().mul(2).sub(1);
    const r = q.length();
    const ang = atan(q.y, q.x);
    const crawl = mx_noise_float(vec3(q.x.mul(5), q.y.mul(5), time.mul(6))).mul(0.5).add(0.5);
    const rim = smoothstep(0.035, 0.0, abs(r.add(crawl.sub(0.5).mul(0.05)).sub(0.9)));
    const dash = smoothstep(0.02, 0.0, abs(r.sub(0.66))).mul(smoothstep(0.2, 0.6, sin(ang.mul(9).add(time.mul(2.5)))));
    const veins = smoothstep(0.05, 0.0, abs(mx_noise_float(vec3(q.x.mul(3.5), q.y.mul(3.5), time.mul(3))))).mul(smoothstep(0.88, 0.2, r));
    const flick = smoothstep(0.35, 0.75, crawl);
    disc.colorNode = vec3(0.75, 0.4, 2.6).mul(rim.mul(flick.mul(0.8).add(0.5)).add(dash.mul(0.5)).add(veins.mul(flick).mul(0.6))).add(vec3(0.25, 0.12, 0.8).mul(smoothstep(0.9, 0.0, r).mul(0.12)));
    disc.opacityNode = smoothstep(0.4, 1.8, positionView.z.negate());
    this.discMat = disc;
  }

  make(scene: THREE.Scene): RodMesh {
    const g = new THREE.Group();
    const s = new THREE.Mesh(this.shaftGeo, this.metal); s.castShadow = true;
    const b1 = new THREE.Mesh(this.bandGeo, this.brass); b1.position.y = 0.45;
    const b2 = new THREE.Mesh(this.bandGeo, this.brass); b2.position.y = 0.95;
    const b3 = new THREE.Mesh(this.bandGeo, this.brass); b3.position.y = 1.6; b3.scale.set(1.2, 1, 1.2);
    g.add(s, b1, b2, b3, new THREE.Mesh(this.coilGeo, this.coil), new THREE.Mesh(this.headGeo, this.head));
    for (let i = 0; i < 3; i++) {
      const p = new THREE.Mesh(this.prongGeo, this.metal);
      p.position.set(0, 1.62, 0);
      p.rotation.set(0.42, (i / 3) * Math.PI * 2, 0, 'YXZ');
      g.add(p);
    }
    const halo = new THREE.Mesh(this.haloGeo, this.haloMat);
    halo.position.y = 1.35;
    g.add(halo);
    g.visible = false;
    const disc = new THREE.Mesh(this.discGeo, this.discMat);
    disc.visible = false; disc.renderOrder = 2;
    scene.add(g, disc);
    return { g, disc, halo };
  }
}

// ------------------------------------------------------------------ storm cloud + marker ring + triangle field

const CARDS = 46;

export interface Cloud {
  g: THREE.Mesh; ring: THREE.Mesh;
  flash: ReturnType<typeof uniform>; flashPos: ReturnType<typeof uniform>; center: ReturnType<typeof uniform>; scale: ReturnType<typeof uniform>; alpha: ReturnType<typeof uniform>;
  t: number; dur: number; x: number; y: number; z: number; r: number;
}

export function makeCloud(scene: THREE.Scene): Cloud {
  const flash = uniform(0), alpha = uniform(0), scale = uniform(10);
  const flashPos = uniform(new THREE.Vector3()), center = uniform(new THREE.Vector3());
  const { g, bufs } = quadGeo(CARDS, ['iP', 'iD']);
  const P = bufs[0].array as Float32Array, D = bufs[1].array as Float32Array;
  for (let i = 0; i < CARDS; i++) {
    // dense, dark lower deck + a lighter billowing top; a few wisps hang lower at the rim
    const top = i >= 30, wisp = i >= 40;
    const a = rnd() * Math.PI * 2, d = wisp ? 0.75 + rnd() * 0.25 : Math.sqrt(rnd()) * (top ? 0.7 : 0.95);
    P[i * 4] = Math.cos(a) * d;
    P[i * 4 + 1] = wisp ? -0.12 - rnd() * 0.08 : top ? 0.08 + rnd() * 0.12 : -0.05 + rnd() * 0.1 - d * 0.05;
    P[i * 4 + 2] = Math.sin(a) * d;
    P[i * 4 + 3] = wisp ? 0.16 + rnd() * 0.08 : top ? 0.28 + rnd() * 0.14 : 0.3 + rnd() * 0.16;
    D[i * 4] = rnd(); D[i * 4 + 1] = top ? 1 : wisp ? 0.3 : 0;
  }
  g.instanceCount = CARDS;
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const iP = attribute('iP', 'vec4'), iD = attribute('iD', 'vec4');
  const seed = iD.x, layer = iD.y;
  const wc = vec3(center).add(iP.xyz.mul(scale));
  const mv = cameraViewMatrix.mul(vec4(wc, 1));
  const size = iP.w.mul(scale);
  m.vertexNode = cameraProjectionMatrix.mul(vec4(mv.xy.add(positionGeometry.xy.mul(size)), mv.z, 1));
  const vW = varying(wc);
  const q = uv().mul(2).sub(1);
  const r = q.length();
  const n = mx_fractal_noise_float(vec3(q.x.mul(1.6).add(seed.mul(9)), q.y.mul(1.6).add(time.mul(0.12)), seed.mul(5).add(time.mul(0.08))), 3, 2.0, 0.5, 1.0);
  const puff = smoothstep(0.98, 0.4, r.add(n.mul(0.42)));
  // fake light: lighter towards each puff's top, darker underneath and in the lower deck
  const shade = clamp(q.y.mul(0.45).add(0.5).add(n.mul(0.35)).add(layer.mul(0.25)), 0, 1);
  const base = mix(vec3(0.018, 0.016, 0.04), vec3(0.19, 0.17, 0.28), shade);
  const rimL = smoothstep(0.45, 0.9, r.add(n.mul(0.3))).mul(puff).mul(0.12);
  // internal lightning: a strike lights up puffs near it; idle flickers move through the cloud
  const fd = vW.sub(vec3(flashPos)).length().div(scale);
  const lit = float(flash).mul(smoothstep(0.75, 0.0, fd)).mul(n.mul(0.6).add(0.7));
  const idle = pow(mx_noise_float(vec3(seed.mul(31), time.mul(5), 0)).mul(0.5).add(0.5), float(7)).mul(1.4);
  const glowC = vec3(1.1, 0.75, 3.0);
  m.colorNode = base.add(vec3(0.5, 0.45, 0.9).mul(rimL)).add(glowC.mul(lit.add(idle).mul(smoothstep(0.9, 0.2, r))));
  m.opacityNode = puff.mul(float(alpha)).mul(0.93);
  const mesh = new THREE.Mesh(g, m);
  mesh.frustumCulled = false; mesh.renderOrder = 3; mesh.matrixAutoUpdate = false; mesh.visible = false;

  // marker ring on the ground: jagged electric circle + slow veins inside
  const rm = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 });
  const rq = uv().mul(2).sub(1);
  const rr = rq.length();
  const rn = mx_noise_float(vec3(rq.x.mul(9), rq.y.mul(9), time.mul(4))).mul(0.5).add(0.5);
  const edge = smoothstep(0.018, 0.0, abs(rr.add(rn.sub(0.5).mul(0.025)).sub(0.96)));
  const sweep = smoothstep(0.05, 0.0, abs(mx_noise_float(vec3(rq.x.mul(2.5), rq.y.mul(2.5), time.mul(1.6))))).mul(smoothstep(0.96, 0.3, rr)).mul(0.35);
  rm.colorNode = vec3(0.8, 0.42, 2.7).mul(edge.mul(rn.mul(0.6).add(0.6)).add(sweep)).mul(float(flash).mul(0.6).add(0.8)).mul(float(alpha));
  rm.opacityNode = smoothstep(0.4, 1.8, positionView.z.negate());
  const ring = new THREE.Mesh(new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2), rm);
  ring.visible = false; ring.renderOrder = 2; ring.frustumCulled = false;
  scene.add(mesh, ring);
  return { g: mesh, ring, flash, flashPos, center, scale, alpha, t: 9, dur: 0, x: 0, y: 0, z: 0, r: 10 };
}

/** A flat electric triangle between three rods (Triangle evolution). */
export function makeField(scene: THREE.Scene): { mesh: THREE.Mesh; pos: THREE.BufferAttribute } {
  const g = new THREE.BufferGeometry();
  const pos = new THREE.BufferAttribute(new Float32Array(9), 3);
  g.setAttribute('position', pos);
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
  const n = mx_noise_float(vec3(positionWorld.x.mul(1.6), positionWorld.z.mul(1.6), time.mul(6))).mul(0.5).add(0.5);
  const veins = smoothstep(0.035, 0.0, abs(n.sub(0.5)));
  m.colorNode = mix(vec3(0.5, 0.25, 1.8), vec3(2.4, 2.3, 3.8), veins).mul(veins.mul(0.8).add(0.06)).mul(smoothstep(0.4, 1.8, positionView.z.negate()));
  m.opacityNode = float(1);
  const mesh = new THREE.Mesh(g, m);
  mesh.visible = false; mesh.frustumCulled = false; mesh.renderOrder = 2;
  scene.add(mesh);
  return { mesh, pos };
}
