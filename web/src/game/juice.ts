import * as THREE from 'three/webgpu';
import { abs, atan, attribute, cos, float, max, mix, mx_noise_float, positionWorld, sin, smoothstep, uv, vec3 } from 'three/tsl';
import { El } from './elements';
import { nearAt } from './materials';
import { settings, tier } from '../settings';

/**
 * Game feel ("juice") layer shared by every element. One call per landing does the whole stack:
 *   impact flash (white-hot star at the hit) -> debris (element chunks that bounce) -> ground decal that fades
 *   (scorch, wet patch, cracks, burn lines, wind scuff) -> lingering ambience (embers + smoke, mist + drips,
 *   dust + pebbles, wisps, sparks + small arcs) -> shake scaled by size and distance -> a short hit-stop on big hits.
 *
 * Shake NEVER turns the camera: it only moves the camera's position (smooth noise + a small downward thud),
 * and the aim ray is cast from the unshaken position (game.ts), so the crosshair never moves.
 * Hit-stop freezes only effects and enemy animation for a few frames; the player, input and network keep running.
 * Everything is pooled; counts scale with the quality preset.
 */

const TAU = Math.PI * 2;
const rnd = Math.random;
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _p = new THREE.Vector3(), _s = new THREE.Vector3(), _n = new THREE.Vector3(), _c = new THREE.Color();
const _up = new THREE.Vector3(0, 1, 0);

/** Effect amount per quality preset (particles, emit rates). */
const QUALITY: Record<string, number> = { low: 0.45, medium: 0.7, high: 1, ultra: 1.25 };

// ------------------------------------------------------------------ motes (small glowing bits)

interface Mote { x: number; y: number; z: number; vx: number; vy: number; vz: number; life: number; max: number; s: number; grav: number; drag: number; r: number; g: number; b: number; tw: number; swirl: number; cx: number; cz: number; st: number; bounce: number }

/** Tiny additive bits: embers, sparkles, sparks, wisps, drips. Colour fades out through the instance colour. */
class Motes {
  readonly mesh: THREE.InstancedMesh;
  private list: Mote[] = [];
  private free: Mote[] = [];
  private evict = 0;
  private t = 0;
  constructor(scene: THREE.Scene, private cap: number) {
    const mat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    mat.opacityNode = nearAt(0.5, 2.0);
    this.mesh = new THREE.InstancedMesh(new THREE.OctahedronGeometry(1, 0), mat, cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = 5;
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.setColorAt(0, _c.setRGB(0, 0, 0));
    scene.add(this.mesh);
  }
  add(x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, s: number, rgb: readonly number[], o: { grav?: number; drag?: number; tw?: number; swirl?: number; st?: number; bounce?: number } = {}): void {
    let m: Mote;
    if (this.list.length >= this.cap) { m = this.list[this.evict]; this.evict = (this.evict + 1) % this.cap; }
    else { m = this.free.pop() ?? ({} as Mote); this.list.push(m); }
    m.x = x; m.y = y; m.z = z; m.vx = vx; m.vy = vy; m.vz = vz; m.life = life; m.max = life; m.s = s * 1.8; // sizes below are authored small; 1.8x reads at fight distance
    m.r = rgb[0]; m.g = rgb[1]; m.b = rgb[2];
    m.grav = o.grav ?? 0; m.drag = o.drag ?? 0; m.tw = o.tw ?? 0; m.swirl = o.swirl ?? 0; m.st = o.st ?? 0; m.bounce = o.bounce ?? 0;
    m.cx = x; m.cz = z;
  }
  update(dt: number, ground: (x: number, z: number) => number): void {
    this.t += dt;
    const list = this.list;
    let n = 0, w = 0;
    for (let i = 0; i < list.length; i++) {
      const m = list[i];
      m.life -= dt;
      m.vy -= m.grav * dt;
      if (m.drag) { const f = Math.exp(-m.drag * dt); m.vx *= f; m.vy *= f; m.vz *= f; }
      if (m.swirl) {
        // curl around the spot it was born at (wind wisps)
        const dx = m.x - m.cx, dz = m.z - m.cz;
        m.vx += -dz * m.swirl * dt; m.vz += dx * m.swirl * dt;
      }
      m.x += m.vx * dt; m.y += m.vy * dt; m.z += m.vz * dt;
      if (m.bounce) {
        const g = ground(m.x, m.z);
        if (g > -50 && m.y < g + m.s) { m.y = g + m.s; m.vy = Math.abs(m.vy) * m.bounce; m.vx *= 0.55; m.vz *= 0.55; }
      }
      const k = Math.max(0, m.life / m.max);
      // fade in fast, out slow; twinkle = flicker for frost-like sparkles
      let f = Math.min(1, (1 - k) * 12) * Math.min(1, k * 2.2);
      if (m.tw) f *= 0.45 + 0.55 * Math.max(0, Math.sin(this.t * m.tw + m.cx * 13.1 + m.cz * 7.7));
      const size = m.s * (0.4 + 0.6 * Math.min(1, k * 2));
      if (m.st) {
        const sp = Math.hypot(m.vx, m.vy, m.vz) || 1;
        _q.setFromUnitVectors(_s.set(0, 0, 1), _n.set(m.vx / sp, m.vy / sp, m.vz / sp));
        _m.compose(_p.set(m.x, m.y, m.z), _q, _s.set(size * 0.6, size * 0.6, size * (1 + Math.min(m.st, sp * m.st * 0.15))));
      } else {
        _q.identity();
        _m.compose(_p.set(m.x, m.y, m.z), _q, _s.setScalar(size));
      }
      this.mesh.setMatrixAt(n, _m);
      this.mesh.setColorAt(n, _c.setRGB(m.r * f, m.g * f, m.b * f));
      n++;
      if (m.life > 0) list[w++] = m; else this.free.push(m);
    }
    list.length = w;
    if (this.evict >= w) this.evict = 0;
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; if (this.mesh.instanceColor) this.mesh.instanceColor.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ impact flash (camera-facing star)

class Flashes {
  readonly mesh: THREE.InstancedMesh;
  private x = new Float32Array(32); private y = new Float32Array(32); private z = new Float32Array(32);
  private s = new Float32Array(32); private t = new Float32Array(32).fill(1); private d = new Float32Array(32).fill(1);
  private col: number[][] = [];
  private next = 0;
  constructor(scene: THREE.Scene) {
    const mat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    const p = uv().sub(0.5).mul(2);
    const r = p.length();
    const core = smoothstep(1.0, 0.0, r).pow(4);
    // a hot core with four tapered spikes (no ring): reads as a hard "hit" instead of a soft glow ball
    const ax = abs(p.x), ay = abs(p.y);
    const spikes = max(smoothstep(ay.mul(0.0).add(0.05).mul(float(1).sub(ax)), 0.0, ay).mul(smoothstep(1, 0.0, ax)), smoothstep(float(0.05).mul(float(1).sub(ay)), 0.0, ax).mul(smoothstep(1, 0.0, ay)));
    mat.colorNode = vec3(1, 1, 1).mul(core.mul(1.8).add(spikes.mul(1.1)));
    mat.opacityNode = nearAt(1.2, 4.0);
    this.mesh = new THREE.InstancedMesh(new THREE.PlaneGeometry(2, 2), mat, 32);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = 6;
    this.mesh.setColorAt(0, _c.setRGB(0, 0, 0));
    scene.add(this.mesh);
    for (let i = 0; i < 32; i++) this.col.push([1, 1, 1]);
  }
  add(x: number, y: number, z: number, size: number, rgb: readonly number[], dur = 0.13): void {
    const i = this.next; this.next = (this.next + 1) % 32;
    this.x[i] = x; this.y[i] = y; this.z[i] = z; this.s[i] = size; this.t[i] = 0; this.d[i] = dur;
    // white-hot core tinted toward the element
    const c = this.col[i]; c[0] = 0.8 + rgb[0] * 0.6; c[1] = 0.8 + rgb[1] * 0.6; c[2] = 0.8 + rgb[2] * 0.6;
  }
  update(dt: number, cam: THREE.Camera): void {
    let n = 0;
    for (let i = 0; i < 32; i++) {
      if (this.t[i] >= this.d[i]) continue;
      this.t[i] += dt;
      const k = Math.min(1, this.t[i] / this.d[i]);
      // pops big in the first frames, then snaps shut
      const sc = this.s[i] * (k < 0.25 ? 0.6 + k * 2.4 : 1.2 - (k - 0.25) * 0.9);
      const f = (1 - k) * (1 - k);
      _m.compose(_p.set(this.x[i], this.y[i], this.z[i]), cam.quaternion, _s.setScalar(sc));
      this.mesh.setMatrixAt(n, _m);
      const c = this.col[i];
      this.mesh.setColorAt(n, _c.setRGB(c[0] * f, c[1] * f, c[2] * f));
      n++;
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; if (this.mesh.instanceColor) this.mesh.instanceColor.needsUpdate = true; }
  }
}

// ------------------------------------------------------------------ ground decals (one material per element)

function decalMat(el: El): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -4 });
  const d = attribute('iData', 'vec4');
  const age = d.x, seed = d.y;
  const p = uv().sub(0.5).mul(2);
  const r = p.length();
  const wp = positionWorld;
  const n = mx_noise_float(vec3(wp.x.mul(1.3), wp.z.mul(1.3), seed.mul(9)));
  const blot = smoothstep(1.0, 0.45, r.add(n.mul(0.3)));
  const fade = float(1).sub(smoothstep(0.55, 1.0, age));
  if (el === El.Fire) {
    // char scorch with ember cracks that glow, then cool
    const cr = smoothstep(0.07, 0.0, abs(mx_noise_float(vec3(wp.x.mul(2.6), wp.z.mul(2.6), seed.mul(5))))).mul(smoothstep(0.95, 0.25, r));
    const hot = cr.mul(float(1).sub(smoothstep(0.0, 0.4, age)));
    m.colorNode = mix(vec3(0.05, 0.03, 0.02), vec3(4.0, 1.2, 0.25), hot);
    m.opacityNode = max(blot.mul(0.72), hot).mul(fade);
  } else if (el === El.Water) {
    // wet, darker ground with a lighter tide line
    const rim = smoothstep(0.12, 0.0, abs(r.add(n.mul(0.25)).sub(0.82)));
    m.colorNode = mix(vec3(0.03, 0.07, 0.11), vec3(0.55, 0.8, 0.95), rim);
    m.opacityNode = max(blot.mul(0.42), rim.mul(0.18)).mul(fade);
  } else if (el === El.Earth) {
    // radial cracks from the centre and a dark crater
    const a = vec3(cos(atan(p.y, p.x)).mul(1.9), sin(atan(p.y, p.x)).mul(1.9), r.mul(1.1).add(seed.mul(7)));
    const crack = smoothstep(0.13, 0.02, abs(mx_noise_float(a))).mul(smoothstep(1.0, 0.15, r)).mul(smoothstep(0.05, 0.2, r));
    const crater = smoothstep(0.45, 0.0, r.add(n.mul(0.15)));
    const rim = smoothstep(0.15, 0.0, abs(r.add(n.mul(0.2)).sub(0.55))).mul(0.4);
    m.colorNode = mix(vec3(0.07, 0.05, 0.035), vec3(0.62, 0.52, 0.38), rim.mul(float(1).sub(crack)));
    m.opacityNode = max(max(crack.mul(0.92), crater.mul(0.5)), rim).mul(fade);
  } else if (el === El.Lightning) {
    // burn with branching lines that flash blue-white, then stay dark
    const ln = smoothstep(0.05, 0.0, abs(mx_noise_float(vec3(wp.x.mul(1.9), wp.z.mul(1.9), seed.mul(11))))).mul(smoothstep(1.0, 0.1, r));
    const hot = ln.mul(float(1).sub(smoothstep(0.0, 0.25, age)));
    const scorch = smoothstep(0.6, 0.0, r.add(n.mul(0.25)));
    m.colorNode = mix(vec3(0.04, 0.035, 0.06), vec3(2.2, 2.6, 5.0), hot);
    m.opacityNode = max(max(ln.mul(0.8), scorch.mul(0.55)), hot).mul(fade);
  } else {
    // wind scuff: a pale spiral swept into the dust
    const sw = sin(atan(p.y, p.x).mul(3).add(r.mul(9)).sub(seed.mul(20)).add(n.mul(1.5))).mul(0.5).add(0.5);
    const ring = smoothstep(1.0, 0.6, r).mul(smoothstep(0.15, 0.4, r));
    m.colorNode = vec3(0.86, 0.84, 0.76);
    m.opacityNode = smoothstep(0.6, 0.95, sw).mul(ring).mul(0.38).mul(fade);
  }
  return m;
}

class Decals {
  readonly mesh: THREE.InstancedMesh;
  private data: THREE.InstancedBufferAttribute;
  private x: Float32Array; private y: Float32Array; private z: Float32Array; private r: Float32Array;
  private t: Float32Array; private life: Float32Array; private seed: Float32Array; private yaw: Float32Array;
  private nx: Float32Array; private nz: Float32Array;
  private next = 0;
  constructor(scene: THREE.Scene, el: El, private cap: number) {
    const g = new THREE.CircleGeometry(1, 20).rotateX(-Math.PI / 2);
    this.data = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4);
    this.data.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iData', this.data);
    this.mesh = new THREE.InstancedMesh(g, decalMat(el), cap);
    this.mesh.count = 0; this.mesh.frustumCulled = false; this.mesh.renderOrder = 1;
    this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scene.add(this.mesh);
    const f = () => new Float32Array(cap);
    this.x = f(); this.y = f(); this.z = f(); this.r = f(); this.t = f(); this.life = f(); this.seed = f(); this.yaw = f(); this.nx = f(); this.nz = f();
  }
  add(x: number, y: number, z: number, r: number, life: number, nx: number, nz: number): void {
    const i = this.next; this.next = (this.next + 1) % this.cap;
    this.x[i] = x; this.y[i] = y + 0.03; this.z[i] = z; this.r[i] = r; this.t[i] = 0; this.life[i] = life;
    this.seed[i] = rnd(); this.yaw[i] = rnd() * TAU; this.nx[i] = nx; this.nz[i] = nz;
  }
  update(dt: number): void {
    let n = 0;
    const arr = this.data.array as Float32Array;
    for (let i = 0; i < this.cap; i++) {
      if (this.t[i] >= this.life[i]) continue;
      this.t[i] += dt;
      if (this.t[i] >= this.life[i]) continue;
      const k = this.t[i] / this.life[i];
      // stamps in quickly (0.1 s), then just fades
      const sc = this.r[i] * (0.55 + 0.45 * Math.min(1, this.t[i] / 0.1));
      _n.set(this.nx[i], 1, this.nz[i]).normalize();
      _q.setFromUnitVectors(_up, _n);
      _q.multiply(_qy.setFromAxisAngle(_up, this.yaw[i]));
      _m.compose(_p.set(this.x[i], this.y[i], this.z[i]), _q, _s.set(sc, 1, sc));
      this.mesh.setMatrixAt(n, _m);
      arr[n * 4] = k; arr[n * 4 + 1] = this.seed[i];
      n++;
    }
    this.mesh.count = n;
    if (n) { this.mesh.instanceMatrix.needsUpdate = true; this.data.needsUpdate = true; }
  }
}
const _qy = new THREE.Quaternion();

// ------------------------------------------------------------------ lingering ambience

interface Linger { el: El; x: number; y: number; z: number; r: number; t: number; life: number; acc: number; acc2: number }

/** Colours per element (HDR, > 1 blooms). */
const EMBER = [2.2, 0.55, 0.1], EMBER2 = [2.6, 1.2, 0.25];
const FROST = [1.5, 2.6, 3.6], DRIP = [0.5, 1.4, 2.6];
const DUSTM = [0.9, 0.75, 0.55];
const WISP = [1.3, 1.7, 1.6];
const SPARK = [2.2, 2.4, 5.0], SPARK2 = [3.5, 3.6, 4.5];
const TINT: Record<El, readonly number[]> = { [El.Fire]: EMBER, [El.Water]: FROST, [El.Earth]: [2.0, 1.5, 0.9], [El.Lightning]: SPARK, [El.Air]: WISP };

/** What Juice needs from the main effects (pooled particle sets and short bolts). */
interface PartSet { add(x: number, y: number, z: number, vx: number, vy: number, vz: number, life: number, s: number, grav: number, drag?: number, grow?: number): void }
export interface JuiceHost {
  smoke: PartSet; dust: PartSet; rocks: PartSet; foam: PartSet; gusts: PartSet;
  bolt(ax: number, ay: number, az: number, bx: number, by: number, bz: number, width?: number): void;
}

interface Pending { at: number; el: El; x: number; y: number; z: number; size: number; ring: number }

export class Juice {
  private motes: Motes;
  private flashes: Flashes;
  private decals: Record<El, Decals>;
  private lingers: Linger[] = [];
  private pending: Pending[] = [];
  private stopT = 0;
  private time = 0;
  /** Shake trauma from juice hits (0..1), added to the kits' own shake. */
  private trauma = 0;
  /** Downward thud: spring position and speed (m, m/s). */
  private thud = 0; private thudV = 0;
  ground: (x: number, z: number) => number = () => 0;

  constructor(scene: THREE.Scene, private camera: THREE.Camera, readonly host: JuiceHost) {
    this.motes = new Motes(scene, 900);
    this.flashes = new Flashes(scene);
    this.decals = {
      [El.Fire]: new Decals(scene, El.Fire, 28), [El.Water]: new Decals(scene, El.Water, 28), [El.Earth]: new Decals(scene, El.Earth, 28),
      [El.Lightning]: new Decals(scene, El.Lightning, 28), [El.Air]: new Decals(scene, El.Air, 20),
    };
    for (let i = 0; i < 24; i++) this.lingers.push({ el: El.Fire, x: 0, y: 0, z: 0, r: 0, t: 1, life: 0, acc: 0, acc2: 0 });
  }

  private get q(): number { return QUALITY[tier()] ?? 1; }
  /** Effect amount for the current Quality preset (0.45 low .. 1.25 ultra). */
  get quality(): number { return this.q; }

  /** Effects and enemy animation run at this speed (0 during a hit-stop). */
  get timeScale(): number { return this.stopT > 0 ? 0.04 : 1; }

  /** Freeze effects for a moment (seconds). */
  stop(s: number): void { this.stopT = Math.max(this.stopT, Math.min(0.09, s)); }

  /** Distance from the camera to a point (m). */
  private dist(x: number, y: number, z: number): number {
    const c = this.camera.position;
    return Math.hypot(x - c.x, y - c.y, z - c.z);
  }

  /** Shake scaled by distance. `amount` 0..1 at the source. */
  shake(amount: number, x: number, y: number, z: number, reach = 14): void {
    const d = this.dist(x, y, z);
    const f = Math.max(0, 1 - d / reach);
    if (f <= 0) return;
    const a = amount * f * f;
    this.trauma = Math.min(1, 1 - (1 - this.trauma) * (1 - a));
  }

  /** A short downward thud of the camera (big landings), scaled by distance. */
  thudAt(amount: number, x: number, y: number, z: number, reach = 16): void {
    const f = Math.max(0, 1 - this.dist(x, y, z) / reach);
    this.thudV -= amount * f * 2.6;
  }

  /**
   * The full juice stack where an attack lands. `size` is roughly the blast radius in metres
   * (0.5 small hit, 2 strong hit, 4-6 slam, 8+ ultimate). Safe to call for other players' attacks too:
   * shake, thud and hit-stop fall off with distance from your camera.
   */
  hit(el: El, x: number, y: number, z: number, size: number, o: { decal?: boolean; linger?: number; flash?: boolean; debris?: number } = {}): void {
    const q = this.q;
    const s = Math.max(0.3, size);
    const gy = this.ground(x, z);
    const onGround = gy > -50 && y - gy < 1.6;
    // 1. impact flash: white-hot star, tinted
    if (o.flash !== false) this.flashes.add(x, onGround ? gy + Math.min(1.2, 0.35 + s * 0.15) : y, z, Math.min(3, 0.5 + s * 0.3), TINT[el], s > 3 ? 0.17 : 0.12);
    // 2. debris that flies out and bounces
    this.debris(el, x, onGround ? gy + 0.15 : y, z, s, (o.debris ?? 1) * q);
    // 3. a mark on the ground that fades
    if (onGround && o.decal !== false && s >= 0.8) {
      const e = 0.6;
      const nx = (this.ground(x - e, z) - this.ground(x + e, z)) / (2 * e), nz = (this.ground(x, z - e) - this.ground(x, z + e)) / (2 * e);
      const life = el === El.Air ? 2.2 : el === El.Water ? 5 : 7;
      this.decals[el].add(x, gy, z, Math.min(9, s * (el === El.Earth ? 1.25 : 0.9)), life, Math.max(-1, Math.min(1, nx)), Math.max(-1, Math.min(1, nz)));
    }
    // 4. lingering ambience over the spot
    const lg = o.linger ?? (s >= 1 ? 1 : 0);
    if (lg > 0) this.linger(el, x, onGround ? gy : y, z, s, lg);
    // 5. big hits: staggered outer rings of debris (spawn in a wave, not all at once)
    if (s >= 3) {
      this.pending.push({ at: this.time + 0.06, el, x, y: onGround ? gy : y, z, size: s, ring: 0.5 });
      this.pending.push({ at: this.time + 0.13, el, x, y: onGround ? gy : y, z, size: s, ring: 0.85 });
    }
    // 6. feel: shake + thud + hit-stop, all by size and distance
    this.shake(Math.min(0.6, 0.04 + s * 0.075), x, y, z, 10 + s * 3);
    if (s >= 2.5) this.thudAt(Math.min(0.5, s * 0.06), x, y, z, 12 + s * 2);
    if (s >= 3 && this.dist(x, y, z) < 10 + s * 2) this.stop(0.035 + Math.min(0.05, s * 0.007));
  }

  /** Cast burst at the hand: a small flash and bits thrown along the shot (the "release" after the wind-up). */
  cast(el: El, x: number, y: number, z: number, dx: number, dy: number, dz: number, size = 1): void {
    const l = Math.hypot(dx, dy, dz) || 1;
    dx /= l; dy /= l; dz /= l;
    this.flashes.add(x + dx * 0.25, y + dy * 0.25, z + dz * 0.25, 0.35 * size, TINT[el], 0.08);
    const n = Math.round(5 * size * this.q);
    const c = TINT[el];
    for (let i = 0; i < n; i++) {
      const sp = 4 + rnd() * 5;
      this.motes.add(x, y, z, dx * sp + (rnd() - 0.5) * 2.5, dy * sp + (rnd() - 0.3) * 2.5, dz * sp + (rnd() - 0.5) * 2.5, 0.18 + rnd() * 0.15, 0.03 + rnd() * 0.025, c, { drag: 5, st: 4 });
    }
  }

  private debris(el: El, x: number, y: number, z: number, s: number, q: number): void {
    const h = this.host;
    const n = Math.round(Math.min(40, 6 + s * 5) * q);
    const out = (sp: number): [number, number] => { const a = rnd() * TAU, k = sp * (0.4 + rnd() * 0.8); return [Math.cos(a) * k, Math.sin(a) * k]; };
    if (el === El.Fire) {
      // glowing ember chunks that arc and bounce, a few staying lit on the ground
      for (let i = 0; i < n; i++) { const [vx, vz] = out(2 + s * 1.2); this.motes.add(x, y + 0.2, z, vx, 3 + rnd() * (4 + s), vz, 0.7 + rnd() * 0.9, 0.04 + rnd() * 0.05, rnd() < 0.5 ? EMBER : EMBER2, { grav: 12, bounce: 0.35, st: 2 }); }
    } else if (el === El.Water) {
      // bright droplets that catch the light and sparkle (the clip's "tiny sparkles")
      for (let i = 0; i < n; i++) { const [vx, vz] = out(1.5 + s); this.motes.add(x, y + 0.2, z, vx, 2.5 + rnd() * (3 + s), vz, 0.6 + rnd() * 0.6, 0.025 + rnd() * 0.035, rnd() < 0.4 ? FROST : DRIP, { grav: 10, tw: 22, st: 1.5 }); }
    } else if (el === El.Earth) {
      // chunks and pebbles kicked up (the clip's "little chunks")
      for (let i = 0; i < Math.round(n * 0.7); i++) { const [vx, vz] = out(2 + s * 0.9); h.rocks.add(x + vx * 0.08, y + 0.1, z + vz * 0.08, vx, 4 + rnd() * (4 + s * 0.8), vz, 1.2 + rnd() * 0.6, 0.05 + rnd() * Math.min(0.22, 0.05 + s * 0.03), 20); }
      for (let i = 0; i < n * 0.5; i++) { const [vx, vz] = out(1 + s * 0.6); this.motes.add(x, y + 0.1, z, vx, 2 + rnd() * 3, vz, 0.5 + rnd() * 0.5, 0.03, DUSTM, { grav: 9, bounce: 0.3 }); }
    } else if (el === El.Lightning) {
      // hot sparks that streak and skip along the ground
      for (let i = 0; i < n; i++) { const [vx, vz] = out(4 + s * 1.5); this.motes.add(x, y + 0.2, z, vx, 2 + rnd() * (5 + s), vz, 0.35 + rnd() * 0.5, 0.03 + rnd() * 0.03, rnd() < 0.5 ? SPARK : SPARK2, { grav: 14, bounce: 0.45, st: 5 }); }
      if (s >= 1) for (let i = 0; i < Math.min(4, 1 + s * 0.6); i++) { const a = rnd() * TAU, l = s * (0.5 + rnd() * 0.6); h.bolt(x, y + 0.2, z, x + Math.cos(a) * l, this.ground(x + Math.cos(a) * l, z + Math.sin(a) * l) + 0.1, z + Math.sin(a) * l, 0.035); }
    } else {
      // grit swept outward in a curl
      for (let i = 0; i < n; i++) { const [vx, vz] = out(3 + s * 1.2); this.motes.add(x, y + 0.3, z, vx, 1 + rnd() * 2.5, vz, 0.5 + rnd() * 0.5, 0.03 + rnd() * 0.02, WISP, { drag: 2, swirl: 6, st: 6 }); }
      for (let i = 0; i < Math.min(8, 2 + s); i++) { const [vx, vz] = out(2 + s); h.dust.add(x, y + 0.2, z, vx, 0.3, vz, 0.7, 0.3 + rnd() * 0.25 * s, 0, 2.2, 1.8); }
    }
  }

  /** Keep an element's ambience alive over a spot for a few seconds. */
  linger(el: El, x: number, y: number, z: number, r: number, amount = 1): void {
    let best = this.lingers[0];
    for (const l of this.lingers) { if (l.t >= l.life) { best = l; break; } if (l.life - l.t < best.life - best.t) best = l; }
    best.el = el; best.x = x; best.y = y; best.z = z; best.r = Math.min(7, r); best.t = 0;
    best.life = (el === El.Air ? 1.4 : el === El.Lightning ? 1.8 : 2.8) * Math.min(1.6, 0.8 + r * 0.12) * amount;
    best.acc = 0; best.acc2 = 0;
  }

  private tickLinger(l: Linger, dt: number): void {
    l.t += dt;
    const k = l.t / l.life;
    const fall = 1 - k;
    const q = this.q, h = this.host, r = l.r;
    const area = Math.min(1.8, 0.6 + r * 0.25);
    l.acc += dt * (14 + r * 6) * q * area * fall;
    l.acc2 += dt * (2 + r * 0.6) * q * fall;
    const at = (spread: number): [number, number] => { const a = rnd() * TAU, d = Math.sqrt(rnd()) * r * spread; return [l.x + Math.cos(a) * d, l.z + Math.sin(a) * d]; };
    while (l.acc >= 1) {
      l.acc -= 1;
      const [px, pz] = at(0.85);
      const gy = this.ground(px, pz);
      const by = gy > -50 ? gy : l.y;
      if (l.el === El.Fire) this.motes.add(px, by + 0.1 + rnd() * 0.3, pz, (rnd() - 0.5) * 0.6, 0.9 + rnd() * 1.4, (rnd() - 0.5) * 0.6, 1.2 + rnd() * 1.2, 0.035 + rnd() * 0.03, rnd() < 0.6 ? EMBER : EMBER2, { drag: 0.6, tw: 9, swirl: 0.6 });
      else if (l.el === El.Water) {
        // fine mist sparkles hanging in the air, and drips falling out of it
        if (rnd() < 0.7) this.motes.add(px, by + 0.3 + rnd() * (0.6 + r * 0.25), pz, (rnd() - 0.5) * 0.3, 0.1 + rnd() * 0.25, (rnd() - 0.5) * 0.3, 1.2 + rnd() * 1.2, 0.03 + rnd() * 0.025, FROST, { drag: 1.5, tw: 16 });
        else this.motes.add(px, by + 0.8 + rnd() * 0.8, pz, 0, -0.5, 0, 0.5 + rnd() * 0.3, 0.025, DRIP, { grav: 9, st: 3 });
      } else if (l.el === El.Earth) this.motes.add(px, by + 0.1 + rnd() * 0.5, pz, (rnd() - 0.5) * 0.4, 0.2 + rnd() * 0.4, (rnd() - 0.5) * 0.4, 1.4 + rnd(), 0.03 + rnd() * 0.025, DUSTM, { drag: 1 });
      else if (l.el === El.Lightning) this.motes.add(px, by + 0.05 + rnd() * 0.6, pz, (rnd() - 0.5) * 3, 1 + rnd() * 2.5, (rnd() - 0.5) * 3, 0.15 + rnd() * 0.2, 0.035, rnd() < 0.5 ? SPARK : SPARK2, { grav: 8, st: 5, bounce: 0.4 });
      else this.motes.add(px, by + 0.2 + rnd() * 1.2, pz, (rnd() - 0.5) * 1.5, 0.3 + rnd() * 0.5, (rnd() - 0.5) * 1.5, 0.8 + rnd() * 0.6, 0.035, WISP, { swirl: 3.5, st: 7, drag: 0.4 });
    }
    while (l.acc2 >= 1) {
      l.acc2 -= 1;
      const [px, pz] = at(0.6);
      const gy = this.ground(px, pz);
      const by = gy > -50 ? gy : l.y;
      if (l.el === El.Fire) h.smoke.add(px, by + 0.3, pz, (rnd() - 0.5) * 0.4, 0.9 + rnd() * 0.6, (rnd() - 0.5) * 0.4, 1.8 + rnd() * 0.8, 0.25 + rnd() * 0.2 * Math.min(3, r), -0.3, 0.8, 2.6);
      else if (l.el === El.Water) h.foam.add(px, by + 0.25, pz, (rnd() - 0.5) * 0.5, 0.15, (rnd() - 0.5) * 0.5, 1.8 + rnd(), 0.3 + rnd() * 0.2 * Math.min(3, r), 0, 1, 2.2);
      else if (l.el === El.Earth) h.dust.add(px, by + 0.25, pz, (rnd() - 0.5) * 0.6, 0.25, (rnd() - 0.5) * 0.6, 2 + rnd(), 0.35 + rnd() * 0.25 * Math.min(3, r), -0.1, 0.8, 2.4);
      else if (l.el === El.Lightning) { if (rnd() < 0.7) { const a = rnd() * TAU, d = 0.4 + rnd() * 0.9; h.bolt(px, by + 0.1, pz, px + Math.cos(a) * d, by + 0.1 + rnd() * 0.4, pz + Math.sin(a) * d, 0.025); } }
      else h.gusts.add(px, by + 0.5 + rnd(), pz, (rnd() - 0.5), 0.3, (rnd() - 0.5), 0.6, 0.25 + rnd() * 0.2, 0, 1.5, 1.5);
    }
  }

  /** Every frame with the real frame time. Returns the time step effects should use (0-ish during hit-stop). */
  update(dt: number): number {
    this.time += dt;
    this.stopT = Math.max(0, this.stopT - dt);
    const fx = dt * this.timeScale;
    for (let i = this.pending.length - 1; i >= 0; i--) {
      const p = this.pending[i];
      if (this.time < p.at) continue;
      this.pending.splice(i, 1);
      const n = Math.round(6 * this.q);
      for (let j = 0; j < n; j++) {
        const a = (j / n) * TAU + rnd() * 0.5, d = p.size * p.ring;
        const px = p.x + Math.cos(a) * d, pz = p.z + Math.sin(a) * d;
        this.debris(p.el, px, this.ground(px, pz) + 0.1, pz, p.size * 0.25, 0.5 * this.q);
      }
    }
    for (const l of this.lingers) if (l.t < l.life) this.tickLinger(l, fx);
    this.motes.update(fx, this.ground);
    this.flashes.update(fx, this.camera);
    for (const el of [El.Fire, El.Water, El.Earth, El.Lightning, El.Air]) this.decals[el].update(dt);
    this.trauma = Math.max(0, this.trauma - dt * 1.7);
    // thud spring: quick drop, firm return
    this.thudV += (-this.thud * 260 - this.thudV * 22) * dt;
    this.thud += this.thudV * dt;
    if (Math.abs(this.thud) < 1e-4 && Math.abs(this.thudV) < 1e-3) { this.thud = 0; this.thudV = 0; }
    return fx;
  }

  /**
   * The camera's position offset for this frame (never a rotation). `legacy` = the kits' own shake value.
   * Smooth noise, not per-frame jitter, scaled by trauma squared so small hits barely move and big ones punch.
   */
  cameraOffset(out: THREE.Vector3, legacy: number, third: boolean): THREE.Vector3 {
    const t = Math.min(1, 1 - (1 - this.trauma) * (1 - Math.min(1, legacy * 0.9)));
    const amp = t * t * (third ? 0.3 : 0.16) * settings.shake;
    const T = this.time;
    out.set(
      (Math.sin(T * 41.3) * 0.6 + Math.sin(T * 67.1 + 1.3) * 0.4) * amp,
      (Math.sin(T * 47.9 + 2.1) * 0.6 + Math.sin(T * 73.7 + 0.4) * 0.4) * amp * 0.8 + Math.max(-0.22, this.thud) * settings.shake,
      (Math.sin(T * 37.7 + 4.2) * 0.6 + Math.sin(T * 59.3 + 3.3) * 0.4) * amp,
    );
    return out;
  }
}
