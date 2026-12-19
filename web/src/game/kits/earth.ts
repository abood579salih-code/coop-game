import * as THREE from 'three/webgpu';
import { color, interleavedGradientNoise, mix, mx_noise_float, positionView, positionWorld, screenCoordinate, smoothstep, time, vec3 } from 'three/tsl';
import type { Aim, Combat, Input } from '../combat';
import { El } from '../elements';
import { DYN_PILLARS } from '../level';
import { stoneMaterial } from '../materials';
import type { Kit } from './kit';

/**
 * EARTH, "The Breaker": knockdown, cover, heavy hits. Break the ground and kick it at them.
 *  LMB tap   Fissure: a ground punch sends a 10 m line of rock teeth forward.
 *  LMB hold  Deep Fissure: charge up to 1 s for a longer, wider line; the last spike launches. Leaves rubble.
 *  RMB       Uproot and Kick: stomp, a boulder of fused rock rises in front (cover). Press RMB or LMB to kick it
 *            along your aim; it bowls through enemies and shatters on walls. Prime it first:
 *            fire = Magma (molten, explodes into lava), lightning = Lodestone (zaps nearby), wind = Shrapnel (fast, splits).
 *  Shift     Stone Step: a slanted pillar bursts under you and vaults you forward (or up if you look up). Stays as cover.
 *  C         Faultline: slam; the ground ahead breaks into tilted slabs that launch enemies.
 *  Q         Cataclysm: three chained slams; a fissure races 25 m, the ground heaves, a wall of spires erupts, boulders rain.
 * Evolutions: evo1 boulder splits into 3 on first hit; evo2 Stone Step pillar is wider and lasts longer; evo3 fissure forks at its end.
 */

const SLABS = 90;
const TAP = 0.22;
/** Fissure teeth start this far ahead of you, so your own punch never fills your screen. */
const FIS_START = 2.4;

/** Dithered fade for solid rock right in front of the camera: big in the world, never a wall of brown on screen. */
const nearMask = (near: number, far: number) => interleavedGradientNoise(screenCoordinate.xy).lessThan(smoothstep(near, far, positionView.z.negate()));

interface Slab { mesh: THREE.Mesh; t: number; dur: number; h: number; rise: number; w: number }
interface Runner { x: number; y: number; z: number; dx: number; dz: number; d: number; len: number; w: number; next: number; gap: number; h: number; hit: Set<number>; dmg: number; up: number; endUp: number; rubble: boolean; live: boolean; fork: boolean }
type Prime = 'none' | 'magma' | 'lode' | 'shrap';
interface Boulder { id: number; x: number; y: number; z: number; r: number; t: number; kicked: boolean; vx: number; vz: number; dist: number; hit: Set<number>; prime: Prime; zapT: number; spin: number; live: boolean; mesh: THREE.Group }

export function earthKit(c: Combat, remote: boolean): Kit {
  const scene = c.scene;
  // ---- visuals: slab pool + boulder materials
  const slabGeo = new THREE.CylinderGeometry(0.28, 0.75, 1, 5, 2);
  jitter(slabGeo, 0.12);
  slabGeo.translate(0, 0.5, 0);
  // chunky erupting blocks mixed in with the spikes (wider at the base, broken top)
  const chunkGeo = new THREE.DodecahedronGeometry(0.62, 0);
  jitter(chunkGeo, 0.16);
  chunkGeo.scale(1, 1.25, 1); chunkGeo.translate(0, 0.38, 0);
  const rock = stoneMaterial(0x7b6146, 0xc9a77c);
  rock.maskNode = nearMask(1.1, 2.6);
  const slabs: Slab[] = [];
  for (let i = 0; i < SLABS; i++) {
    const mesh = new THREE.Mesh(i % 3 === 2 ? chunkGeo : slabGeo, rock);
    mesh.rotation.order = 'XZY'; // spin about its own axis first, then lean: (tiltX, tiltZ) = (lz, -lx) * angle leans toward (lx, lz)
    mesh.visible = false; mesh.castShadow = true; mesh.receiveShadow = true; mesh.frustumCulled = false;
    scene.add(mesh);
    slabs.push({ mesh, t: 9, dur: 1, h: 1, rise: 0.1, w: 1 });
  }
  // the boulder stands far enough out to never need the near dither (it reads better solid)
  const boulderRock = stoneMaterial(0x7b6146, 0xc9a77c);
  const molten = stoneMaterial(0x3b2418, 0x6b3a22);
  const cracks = smoothstep(0.55, 0.62, mx_noise_float(positionWorld.mul(1.4)).mul(0.5).add(0.5));
  molten.emissiveNode = mix(vec3(0, 0, 0), vec3(4.0, 1.3, 0.2), cracks).mul(mx_noise_float(vec3(positionWorld.x, positionWorld.y.add(time), positionWorld.z)).mul(0.3).add(0.9));
  const lode = stoneMaterial(0x4a4f63, 0x8a90a8);
  lode.emissiveNode = mix(vec3(0, 0, 0), vec3(1.2, 1.6, 4.0), cracks).mul(mx_noise_float(vec3(positionWorld.x.mul(3), time.mul(20), positionWorld.z.mul(3))).mul(0.5).add(0.6));
  const windRock = stoneMaterial(0x8a8f7c, 0xd5dccb);
  windRock.emissiveNode = color(0x2a4a40).mul(0.6);
  const boulderGeo = (() => {
    const parts: THREE.BufferGeometry[] = [];
    for (let i = 0; i < 6; i++) {
      const g = new THREE.DodecahedronGeometry(0.55 + Math.random() * 0.35, 0);
      jitter(g, 0.18);
      g.translate((Math.random() - 0.5) * 0.7, (Math.random() - 0.5) * 0.7, (Math.random() - 0.5) * 0.7);
      parts.push(g.toNonIndexed());
    }
    const merged = new THREE.BufferGeometry();
    let n = 0; for (const p of parts) n += p.attributes.position.count;
    const pos = new Float32Array(n * 3); let o = 0;
    for (const p of parts) { pos.set(p.attributes.position.array as Float32Array, o); o += p.attributes.position.count * 3; }
    merged.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    merged.computeVertexNormals();
    return merged;
  })();

  let slabCur = 0;
  /**
   * One rock tooth erupting from the ground. Teeth never pile up: a new one where a tooth is still standing
   * (spamming the same line) re-pops and grows that one a little instead of stacking a second inside it.
   */
  const slab = (x: number, y: number, z: number, h: number, w: number, tiltX: number, tiltZ: number, dur: number, merge = true) => {
    if (merge) {
      for (const q of slabs) {
        if (q.t >= q.dur - 0.2) continue;
        const r = (q.w + w) * 0.42;
        if ((q.mesh.position.x - x) ** 2 + (q.mesh.position.z - z) ** 2 > r * r) continue;
        q.h = Math.min(Math.max(q.h, h) * 1.08, h * 1.5);
        q.t = Math.min(q.t, q.rise * 0.4); q.dur = Math.max(q.dur, dur);
        return;
      }
    }
    // oldest-first ring: when the pool is full the oldest tooth goes, never one that just rose
    let s = slabs[slabCur];
    for (let i = 0; i < SLABS && s.t < s.dur; i++) { slabCur = (slabCur + 1) % SLABS; s = slabs[slabCur]; }
    slabCur = (slabCur + 1) % SLABS;
    s.t = 0; s.dur = dur; s.h = h; s.rise = 0.075 + Math.random() * 0.04; s.w = w;
    s.mesh.position.set(x, y - 0.15, z);
    s.mesh.rotation.set(tiltX, Math.random() * 6, tiltZ);
    s.mesh.scale.set(w, 0.01, w);
    s.mesh.visible = true;
  };
  const tickSlabs = (dt: number) => {
    for (const s of slabs) {
      if (s.t >= s.dur) continue;
      s.t += dt;
      // erupt with a little overshoot, settle, then sink back into the ground
      let e: number;
      if (s.t < s.rise) { const k = s.t / s.rise; e = 1 - (1 - k) ** 3; e *= 1.18; }
      else if (s.t < s.rise + 0.12) e = 1.18 - 0.18 * ((s.t - s.rise) / 0.12);
      else if (s.t > s.dur - 0.3) e = Math.max(0, (s.dur - s.t) / 0.3);
      else e = 1;
      s.mesh.scale.y = s.h * e;
      if (s.t >= s.dur) s.mesh.visible = false;
    }
  };
  // rubble patches: never a second one on top of a fresh one
  const rubbleAt: { x: number; z: number; t: number }[] = [];
  let clock = 0;
  const rubble = (x: number, z: number, r: number, life: number, y?: number) => {
    for (const q of rubbleAt) if (clock - q.t < life * 0.7 && (q.x - x) ** 2 + (q.z - z) ** 2 < (r * 1.4) ** 2) return;
    rubbleAt.push({ x, z, t: clock });
    if (rubbleAt.length > 24) rubbleAt.shift();
    c.zone('rubble', x, z, r, life, y);
  };
  /** How far a point is from my eye (horizontal), to keep debris out of my face. */
  const fromEye = (x: number, z: number) => Math.hypot(x - c.body.pos.x, z - c.body.pos.z);

  // ---- fissure runners (a line of teeth racing along the ground)
  const runners: Runner[] = [];
  const startRunner = (x: number, y: number, z: number, dx: number, dz: number, len: number, w: number, dmg: number, up: number, endUp: number, rubble: boolean, live: boolean, fork = false, start = FIS_START) => {
    runners.push({ x, y, z, dx, dz, d: start, len: Math.max(len, start + 2), w, next: start, gap: 0.95, h: 0.9 + w * 0.32, hit: new Set(), dmg, up, endUp, rubble, live, fork });
    if (live) c.send('fis', [x, y, z, dx, dz, len, w]);
  };
  const tickRunners = (dt: number) => {
    clock += dt;
    for (const r of runners) {
      const prev = r.d;
      r.d = Math.min(r.len, r.d + dt * 32);
      while (r.next <= r.d) {
        const px = r.x + r.dx * r.next, pz = r.z + r.dz * r.next;
        const gy = c.groundY(px, pz);
        if (gy < -50) { r.len = r.next; break; }
        const last = r.next + r.gap > r.len;
        // the crack splits open: teeth burst up on alternating sides and lean outward and forward, leaving the
        // line itself (where you aim) readable. Close to you they are low; they grow as the fissure runs away.
        const sg = Math.round(r.next / r.gap) % 2 ? 1 : -1;
        const side = last ? 0 : sg * (0.3 + Math.random() * 0.2) * r.w;
        const sx = px - r.dz * side, sz = pz + r.dx * side;
        const grow = Math.min(1, 0.22 + (r.next - FIS_START) / 8);
        const h = r.h * (0.75 + Math.random() * 0.5) * grow * (last ? 2.1 : 1);
        const out = last ? 0 : 0.45 + Math.random() * 0.2, fwd = 0.25 + Math.random() * 0.15;
        const lx = -r.dz * sg * out + r.dx * fwd, lz = r.dx * sg * out + r.dz * fwd;
        slab(sx, gy, sz, h, (0.55 + r.w * 0.22 + Math.random() * 0.25) * (0.75 + grow * 0.25) * (last ? 1.4 : 1), lz, -lx, last ? 1.5 : 0.75 + Math.random() * 0.25);
        // chips burst off each tooth, thrown forward and out to the sides (away from the caster)
        const near = fromEye(sx, sz) < 4.5;
        for (let i = 0; i < (last ? 6 : near ? 1 : 2); i++) {
          const sd = (Math.random() - 0.5) * 2;
          c.vfx.rocks.add(sx, gy + 0.3, sz, r.dx * (2 + Math.random() * 4) - r.dz * sd * 3, (near ? 2.5 : 4) + Math.random() * 4, r.dz * (2 + Math.random() * 4) + r.dx * sd * 3, 1.1, (last ? 0.16 : 0.08) + Math.random() * 0.14, 22);
        }
        if (!near || Math.random() < 0.3) c.vfx.dust.add(sx + r.dx * 0.4, gy + 0.15, sz + r.dz * 0.4, r.dx * 1.5 + (Math.random() - 0.5) * 1.5, 0.35, r.dz * 1.5 + (Math.random() - 0.5) * 1.5, 0.55 + Math.random() * 0.2, 0.35 + r.w * 0.12, -0.2, 2.6, 1.4);
        if (last) {
          for (let i = 0; i < 4; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(sx + Math.cos(a) * 0.6, gy + 0.15, sz + Math.sin(a) * 0.6, Math.cos(a) * 2.5, 0.4, Math.sin(a) * 2.5, 0.6, 0.35 + r.w * 0.08, -0.2, 2.6, 1.2); }
          c.vfx.burst(sx, gy + 0.1, sz, 1.4 + r.w * 0.5, [2.4, 1.6, 0.8], 0.3, true); }
        if (r.live && r.rubble && Math.random() < 0.4) rubble(sx, sz, 1.3, 6, gy);
        r.next += r.gap;
      }
      if (r.live) {
        const ax = r.x + r.dx * prev, az = r.z + r.dz * prev, bx = r.x + r.dx * r.d, bz = r.z + r.dz * r.d;
        for (const o of c.inLine(ax, az, bx, bz, r.w)) {
          if (r.hit.has(o.id) || Math.abs(o.y - r.y) > 4) continue;
          r.hit.add(o.id);
          const end = r.d >= r.len - 1.5;
          c.dealt(o.id, r.dmg, 3, o.x - r.dx, o.z - r.dz, o.x, o.y + o.h, o.z, end ? r.endUp : r.up);
        }
      }
      if (r.d >= r.len && r.fork && r.live) {
        r.fork = false;
        const ex = r.x + r.dx * r.len, ez = r.z + r.dz * r.len;
        for (const a of [-0.6, 0.6]) {
          const cs = Math.cos(a), sn = Math.sin(a);
          startRunner(ex, r.y, ez, r.dx * cs - r.dz * sn, r.dx * sn + r.dz * cs, r.len * 0.5, r.w * 0.8, r.dmg * 0.7, r.up, r.endUp, r.rubble, true, false, 0.6);
        }
      }
    }
    for (let i = runners.length - 1; i >= 0; i--) if (runners[i].d >= runners[i].len) runners.splice(i, 1);
  };

  // ---- the boulder
  const boulders: Boulder[] = [];
  let mine: Boulder | null = null;
  const pillarId = -777;
  // pooled boulders (made once; hidden ones are compiled at spawn by the prewarm in main.ts), plus one hidden
  // mesh per primed material so priming a boulder never builds a pipeline mid-fight
  const boulderPool: THREE.Group[] = [];
  const newBoulderMesh = (): THREE.Group => {
    const g = new THREE.Group();
    const m = new THREE.Mesh(boulderGeo, boulderRock);
    m.castShadow = true; m.receiveShadow = true;
    g.add(m); g.visible = false;
    scene.add(g); boulderPool.push(g);
    return g;
  };
  for (let i = 0; i < 3; i++) newBoulderMesh();
  for (const mat of [molten, lode, windRock]) { const m = new THREE.Mesh(boulderGeo, mat); m.visible = false; m.castShadow = true; m.receiveShadow = true; scene.add(m); }
  const makeBoulder = (id: number, x: number, y: number, z: number, r: number): Boulder => {
    const g = boulderPool.find((q) => !q.visible) ?? newBoulderMesh();
    (g.children[0] as THREE.Mesh).material = boulderRock;
    g.visible = true; g.rotation.set(0, 0, 0);
    g.scale.setScalar(r);
    g.position.set(x, y - r * 2, z);
    const b: Boulder = { id, x, y, z, r, t: 0, kicked: false, vx: 0, vz: 0, dist: 0, hit: new Set(), prime: 'none', zapT: 0, spin: 0, live: true, mesh: g };
    boulders.push(b);
    // the ground cracks in a star and chunks pull together
    for (let i = 0; i < 14; i++) {
      const a = Math.random() * Math.PI * 2, d = 1.5 + Math.random() * 2.5;
      const px = x + Math.cos(a) * d, pz = z + Math.sin(a) * d;
      if (fromEye(px, pz) < 2.2) continue;
      c.vfx.rocks.add(px, y + 0.2, pz, -Math.cos(a) * d * 2.2, 5 + Math.random() * 3, -Math.sin(a) * d * 2.2, 0.5, 0.15 + Math.random() * 0.2, 14);
    }
    for (let i = 0; i < 6; i++) { const a = (i / 6) * Math.PI * 2; slab(x + Math.cos(a) * 1.7, y, z + Math.sin(a) * 1.7, 0.7, 0.5, Math.sin(a) * 0.9, -Math.cos(a) * 0.9, 0.9, false); }
    c.vfx.burst(x, y + 0.1, z, 3.2, [2.4, 1.7, 0.9], 0.35, true);
    for (let i = 0; i < 6; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * 1.8, y + 0.15, z + Math.sin(a) * 1.8, Math.cos(a) * 3, 0.4, Math.sin(a) * 3, 0.6, 0.45, -0.2, 2.4, 1.4); }
    return b;
  };
  const setPrime = (b: Boulder, p: Prime) => {
    if (b.prime === p) return;
    b.prime = p;
    (b.mesh.children[0] as THREE.Mesh).material = p === 'magma' ? molten : p === 'lode' ? lode : p === 'shrap' ? windRock : boulderRock;
    if (p !== 'none') c.vfx.impact(p === 'magma' ? El.Fire : p === 'lode' ? El.Lightning : El.Air, b.x, b.y + b.r, b.z, 1.6);
  };
  const removeBoulder = (b: Boulder) => {
    b.live = false;
    b.mesh.visible = false;
    const i = DYN_PILLARS.findIndex((p) => p.id === pillarId); if (b === mine && i >= 0) DYN_PILLARS.splice(i, 1);
  };
  const shatter = (b: Boulder, live: boolean) => {
    const big = b.prime === 'magma' ? 2 : 1;
    c.vfx.impact(El.Earth, b.x, b.y + 0.3, b.z, 3 * big, 2);
    if (b.prime === 'magma') { c.vfx.impact(El.Fire, b.x, b.y + 0.3, b.z, 4); }
    if (b.prime === 'lode') c.vfx.impact(El.Lightning, b.x, b.y + 0.5, b.z, 3);
    for (let i = 0; i < 6; i++) { const a = Math.random() * Math.PI * 2; slab(b.x + Math.cos(a) * 1.2, c.groundY(b.x, b.z), b.z + Math.sin(a) * 1.2, 0.8, 0.45, Math.cos(a), -Math.sin(a), 0.8); }
    if (live) {
      c.area(b.x, b.z, 3.2 * big, 30 * big, 9, b.y, 4);
      if (b.prime === 'magma') { c.zone('fire', b.x, b.z, 3.5, 6); if (c.stats.duo) c.zone('fire', b.x, b.z, 5, 4); }
      if (b.prime === 'lode') for (const o of c.foes.targets()) if ((o.x - b.x) ** 2 + (o.z - b.z) ** 2 < 49) { c.vfx.bolt(b.x, b.y + 1, b.z, o.x, o.y + o.h * 0.6, o.z, 0.08); c.dealt(o.id, 20, 0, b.x, b.z, o.x, o.y + o.h, o.z); }
      rubble(b.x, b.z, 2.5, 7);
      if (c.stats.evo1 || b.prime === 'shrap') {
        for (let i = 0; i < 3; i++) {
          const a = Math.atan2(b.vx, b.vz) + (i - 1) * 0.5;
          c.vfx.addProj({ el: El.Earth, x: b.x, y: b.y + 0.5, z: b.z, vx: Math.sin(a) * 20, vy: 4, vz: Math.cos(a) * 20, life: 1, dmg: 22, r: 0.35, splash: 1.8, pierce: false, mine: true, scale: 1.3, grav: 14, knock: 5, up: 2 });
        }
      }
      c.send('shat', [b.id, b.x, b.y, b.z, b.prime === 'magma' ? 1 : b.prime === 'lode' ? 2 : 0]);
    }
    c.vfx.shake = Math.max(c.vfx.shake, 0.3);
    removeBoulder(b);
  };
  const kick = (b: Boulder, aim: Aim) => {
    let dx = aim.ax - b.x, dz = aim.az - b.z;
    const l = Math.hypot(dx, dz) || 1; dx /= l; dz /= l;
    const sp = b.prime === 'shrap' ? 46 : 28;
    b.kicked = true; b.vx = dx * sp; b.vz = dz * sp;
    const i = DYN_PILLARS.findIndex((p) => p.id === pillarId); if (i >= 0) DYN_PILLARS.splice(i, 1);
    c.vfx.burst(b.x, b.y + b.r, b.z, 2.5, [2.2, 2.0, 1.6], 0.3, true);
    c.vfx.impact(El.Earth, b.x, b.y + 0.3, b.z, 1.5, 0.6);
    c.vfx.shake = Math.max(c.vfx.shake, 0.25);
    c.send('kick', [b.id, b.x, b.y, b.z, b.vx, b.vz, b.prime === 'magma' ? 1 : b.prime === 'lode' ? 2 : b.prime === 'shrap' ? 3 : 0]);
  };
  const tickBoulders = (dt: number) => {
    for (const b of boulders) {
      if (!b.live) continue;
      b.t += dt;
      if (!b.kicked) {
        // rising out of the ground, then standing as cover
        const k = Math.min(1, b.t / 0.5);
        b.mesh.position.set(b.x, b.y - b.r * 2 * (1 - k) * (1 - k) + b.r * 0.95, b.z);
        b.mesh.rotation.y += dt * 0.2;
        if (b === mine) {
          // teammates prime it by hitting it with their element
          const z = c.zoneAt(b.x, b.z, ['fire', 'shock', 'charged', 'wind']);
          if (z) setPrime(b, z.k === 'fire' ? 'magma' : z.k === 'wind' ? 'shrap' : 'lode');
          if (b.prime === 'lode' && (b.zapT -= dt) <= 0) {
            b.zapT = 0.5;
            for (const o of c.foes.targets()) if ((o.x - b.x) ** 2 + (o.z - b.z) ** 2 < 36) { c.vfx.bolt(b.x, b.y + b.r * 1.6, b.z, o.x, o.y + o.h * 0.6, o.z, 0.06); c.dealt(o.id, 10, 0, b.x, b.z, o.x, o.y + o.h, o.z); break; }
          }
          if (b.t > 8) shatter(b, true);
        }
        continue;
      }
      // rolling
      const nx = b.x + b.vx * dt, nz = b.z + b.vz * dt;
      const gy = c.groundY(nx, nz);
      const step = Math.hypot(b.vx, b.vz) * dt;
      b.dist += step;
      if (gy < -50 || gy > b.y + 1.5 || b.dist > 38) { if (b === mine || !remote) shatter(b, b === mine); else removeBoulder(b); continue; }
      b.x = nx; b.z = nz; b.y += (gy - b.y) * Math.min(1, dt * 12);
      b.spin += step / b.r;
      b.mesh.position.set(b.x, b.y + b.r * 0.95, b.z);
      b.mesh.rotation.set(b.spin * (b.vz / (Math.hypot(b.vx, b.vz) || 1)), 0, -b.spin * (b.vx / (Math.hypot(b.vx, b.vz) || 1)));
      if (Math.random() < 0.8) c.vfx.dust.add(b.x, b.y + 0.2, b.z, -b.vx * 0.05, 0.5, -b.vz * 0.05, 0.8, 0.6, -0.2, 2, 1.5);
      if (Math.random() < 0.3) c.vfx.rocks.add(b.x, b.y + 0.3, b.z, (Math.random() - 0.5) * 3, 3, (Math.random() - 0.5) * 3, 0.8, 0.1, 20);
      if (b.prime === 'magma' && Math.random() < 0.6) c.vfx.flames.add(b.x, b.y + b.r, b.z, 0, 2, 0, 0.4, 0.5, -3, 0, 1.5);
      if (b === mine) {
        if (b.prime === 'magma' && Math.random() < dt * 8) c.zone('fire', b.x, b.z, 1.4, 4);
        for (const o of c.foes.targets()) {
          if (b.hit.has(o.id) || (o.x - b.x) ** 2 + (o.z - b.z) ** 2 > (o.r + b.r * 1.2) ** 2) continue;
          b.hit.add(o.id);
          c.dealt(o.id, b.prime === 'none' ? 60 : 75, 12, b.x - b.vx, b.z - b.vz, o.x, o.y + o.h, o.z, 6);
          c.vfx.impact(El.Earth, o.x, o.y + 0.8, o.z, 1.2, 0.6);
          c.vfx.shake = Math.max(c.vfx.shake, 0.15);
          if (c.stats.evo1 && b.hit.size === 1) { shatter(b, true); break; }
        }
      }
    }
    for (let i = boulders.length - 1; i >= 0; i--) if (!boulders[i].live) boulders.splice(i, 1);
    if (mine && !mine.live) mine = null;
  };

  // ---- the ground punch at the start of a fissure: a crack crown just ahead, chips arcing away from you
  const punchFx = (x: number, y: number, z: number, dx: number, dz: number, ch: number) => {
    const cx = x + dx * (FIS_START - 0.2), cz = z + dz * (FIS_START - 0.2), gy = c.groundY(cx, cz);
    if (gy < -50) return;
    for (const sg of [-1, 1]) {
      const ox = -dz * sg, oz = dx * sg;
      slab(cx + ox * 0.6, gy, cz + oz * 0.6, 0.35 + ch * 0.35, 0.45 + ch * 0.2, oz * 0.9, -ox * 0.9, 0.45, false);
    }
    c.vfx.burst(cx, gy + 0.08, cz, 1.6 + ch * 1.6, [2.4, 1.7, 0.9], 0.28, true);
    for (let i = 0; i < 5 + ch * 6; i++) {
      const sd = (Math.random() - 0.5) * 2;
      c.vfx.rocks.add(cx + dx * 0.6, gy + 0.2, cz + dz * 0.6, dx * (4 + Math.random() * 4) - dz * sd * 3, 3 + Math.random() * 3, dz * (4 + Math.random() * 4) + dx * sd * 3, 0.9, 0.07 + Math.random() * 0.1 * (1 + ch), 22);
    }
    for (let i = 0; i < 3; i++) c.vfx.dust.add(cx + dx * (0.8 + i * 0.6), gy + 0.12, cz + dz * (0.8 + i * 0.6), dx * 2, 0.3, dz * 2, 0.5, 0.3 + ch * 0.2, -0.2, 2.6, 1.3);
  };

  // ---- Stone Step: the ground erupts under you and throws you. A crown of slabs breaks open around the pillar,
  // and the debris it throws flies alongside you (in the corners of your view) so you feel the launch.
  const stepFx = (x: number, y: number, z: number, fx: number, fz: number, local: boolean) => {
    const gy = c.groundY(x, z), base = gy > -50 && y - gy < 2 ? gy : y;
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2 + Math.random() * 0.3, ca = Math.cos(a), sa = Math.sin(a);
      slab(x + ca * 1.75, base, z + sa * 1.75, 0.9 + Math.random() * 0.8, 0.55 + Math.random() * 0.25, sa * 0.75, -ca * 0.75, 1.3 + Math.random() * 0.4, false);
    }
    c.vfx.burst(x, base + 0.1, z, 4.2, [2.4, 1.7, 0.9], 0.35, true);
    // fountain of rubble off the pillar (behind you; what teammates see)
    for (let i = 0; i < 14; i++) { const a = Math.random() * Math.PI * 2; c.vfx.rocks.add(x + Math.cos(a) * 1.2, base + 0.6 + Math.random() * 2, z + Math.sin(a) * 1.2, Math.cos(a) * 5 - fx * 2, 5 + Math.random() * 5, Math.sin(a) * 5 - fz * 2, 1.4, 0.12 + Math.random() * 0.22, 22); }
    for (let i = 0; i < 10; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * 1.6, base + 0.2, z + Math.sin(a) * 1.6, Math.cos(a) * 5, 0.6, Math.sin(a) * 5, 0.8, 0.6 + Math.random() * 0.4, -0.3, 2.4, 1.8); }
    if (local) {
      // chips riding the launch with you, low and wide so they frame the view instead of covering it
      for (let i = 0; i < 8; i++) {
        const sd = (i % 2 ? 1 : -1) * (1.6 + Math.random() * 1.2), sp = 13 + Math.random() * 6;
        c.vfx.rocks.add(x - fz * sd, base + 0.6 + Math.random() * 0.8, z + fx * sd, fx * sp - fz * sd * 0.8, 6 + Math.random() * 4, fz * sp + fx * sd * 0.8, 1.2, 0.1 + Math.random() * 0.12, 18);
      }
    }
  };
  const landFx = (x: number, y: number, z: number) => {
    c.vfx.burst(x, y + 0.08, z, 2.4, [2.2, 1.6, 0.9], 0.25, true);
    for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * 0.9, y + 0.12, z + Math.sin(a) * 0.9, Math.cos(a) * 4, 0.3, Math.sin(a) * 4, 0.5, 0.35 + Math.random() * 0.2, -0.2, 2.6, 1.5); }
    for (let i = 0; i < 6; i++) { const a = Math.random() * Math.PI * 2; c.vfx.rocks.add(x + Math.cos(a) * 1.5, y + 0.2, z + Math.sin(a) * 1.5, Math.cos(a) * 3, 2 + Math.random() * 2, Math.sin(a) * 3, 0.7, 0.06 + Math.random() * 0.06, 22); }
  };
  let stepAir = false, stepT = 0;

  // ---- LMB state
  let holdT = 0;
  const aimDir = (aim: Aim): [number, number] => { const dx = aim.ax - aim.px, dz = aim.az - aim.pz, l = Math.hypot(dx, dz) || 1; return [dx / l, dz / l]; };
  const v = new THREE.Vector3();
  let quake: { t: number; step: number; x: number; y: number; z: number; dx: number; dz: number } | null = null;

  return {
    update(dt, inp: Input) {
      tickSlabs(dt);
      tickRunners(dt);
      tickBoulders(dt);
      if (remote) return;
      const aim = inp.aim, b = c.body;
      // LMB: tap fissure / hold deep fissure. LMB also kicks a standing boulder.
      if (inp.fireDown && mine && !mine.kicked && mine.t > 0.3) { kick(mine, aim); holdT = -1; }
      if (inp.fire && holdT >= 0 && c.fireCd <= 0) { holdT += dt; c.charge = Math.min(1, Math.max(0, holdT - TAP) / 0.8); }
      if (!inp.fire) {
        if (holdT > 0 && c.useFire()) {
          const ch = Math.min(1, Math.max(0, holdT - TAP) / 0.8);
          const [dx, dz] = aimDir(aim);
          const size = c.stats.size;
          startRunner(aim.px, aim.py, aim.pz, dx, dz, (11 + ch * 8) * size, (1.8 + ch * 1.4) * size, 24 + ch * 24, 3 + ch * 2, ch > 0.5 ? 11 : 5, ch > 0.3, true, c.stats.evo3);
          punchFx(aim.px, aim.py, aim.pz, dx, dz, ch);
          c.send('pun', [aim.px, aim.py, aim.pz, dx, dz, ch]);
          c.vfx.shake = Math.max(c.vfx.shake, 0.12 + ch * 0.2);
        }
        holdT = 0; c.charge = 0;
      }
      // RMB: uproot, then kick
      if (inp.techDown) {
        if (mine && !mine.kicked && mine.t > 0.3) kick(mine, aim);
        else if (!mine && c.useTech()) {
          const [dx, dz] = aimDir(aim);
          const x = aim.px + dx * 4.4, z = aim.pz + dz * 4.4, y = c.groundY(x, z);
          if (y > -50) {
            const id = (Math.random() * 1e9) | 0, r = 1.25 * c.stats.size;
            mine = makeBoulder(id, x, y, z, r);
            DYN_PILLARS.push({ id: pillarId, x, z, r: r * 1.1, top: y + r * 1.9 });
            c.area(x, z, 2.2, 15, 4, y, 3);
            c.vfx.shake = Math.max(c.vfx.shake, 0.2);
            c.send('up', [id, x, y, z, r]);
          }
        }
      }
      // Shift: Stone Step. A pillar erupts under your feet and catapults you along your aim (straight up if
      // you look up); it stays as cover. The launch is a bit stronger the further it carries you forward.
      if (inp.moveDown && c.useCharge()) {
        const p = b.pos, look = b.look(v);
        const big = c.stats.evo2 ? 1.4 : 1;
        const l = Math.hypot(look.x, look.z) || 1, fx = look.x / l, fz = look.z / l;
        c.zone('pillar', p.x, p.z, 1.35 * big, 8 * big, p.y + 4.2);
        if (look.y > 0.35) b.impulse(b.vel.x * 0.3, 16, b.vel.z * 0.3, true);
        else { const k = 15 + Math.max(0, -look.y) * 3; b.impulse(fx * k, 10 + Math.max(0, look.y) * 6, fz * k, true); }
        c.area(p.x, p.z, 2.6, 25, 8, p.y, 8);
        stepFx(p.x, p.y, p.z, fx, fz, true);
        c.send('step', [p.x, p.y, p.z, fx, fz]);
        c.vfx.shake = Math.max(c.vfx.shake, 0.3);
        stepAir = true; stepT = 0;
      }
      if (stepAir) {
        stepT += dt;
        if (b.grounded && stepT > 0.25) { stepAir = false; landFx(b.pos.x, b.pos.y, b.pos.z); c.send('land', [b.pos.x, b.pos.y, b.pos.z]); c.vfx.shake = Math.max(c.vfx.shake, 0.15); }
        else if (stepT > 4) stepAir = false;
      }
      // Q: Cataclysm steps
      if (quake && (quake.t -= dt) <= 0) {
        const q = quake;
        q.step++;
        if (q.step === 1) {
          startRunner(q.x, q.y, q.z, q.dx, q.dz, 25 * c.stats.size, 3.2, 45, 6, 12, true, true);
          q.t = 0.55;
        } else if (q.step === 2) {
          c.area(q.x + q.dx * 8, q.z + q.dz * 8, 10, 40, 6, q.y, 12);
          for (let i = 0; i < 26; i++) { const a = Math.random() * Math.PI * 2, d = Math.random() * 10; slab(q.x + q.dx * 8 + Math.cos(a) * d, c.groundY(q.x + q.dx * 8 + Math.cos(a) * d, q.z + q.dz * 8 + Math.sin(a) * d), q.z + q.dz * 8 + Math.sin(a) * d, 0.8 + Math.random(), 0.7, (Math.random() - 0.5) * 1.2, (Math.random() - 0.5) * 1.2, 1.2); }
          c.vfx.impact(El.Earth, q.x + q.dx * 8, q.y, q.z + q.dz * 8, 8, 2);
          c.vfx.shake = 0.7;
          q.t = 0.55;
        } else {
          for (let d = 4; d <= 24; d += 3.2) { const x = q.x + q.dx * d, z = q.z + q.dz * d, y = c.groundY(x, z); if (y > -50) c.zone('pillar', x - q.dz * 3, z + q.dx * 3, 1.2, 8, y + 4.2); }
          const targets = c.foes.targets().filter((o) => (o.x - q.x) ** 2 + (o.z - q.z) ** 2 < 28 * 28).slice(0, 10);
          for (const o of targets) c.vfx.addProj({ el: El.Earth, x: o.x + (Math.random() - 0.5) * 2, y: o.y + 16 + Math.random() * 6, z: o.z + (Math.random() - 0.5) * 2, vx: 0, vy: -18, vz: 0, life: 2, dmg: 40, r: 0.9, splash: 2.6, pierce: false, mine: true, scale: 2.2, grav: 20, knock: 6, up: 3 });
          quake = null;
        }
      }
    },

    ultimate(aim) {
      const [dx, dz] = aimDir(aim);
      quake = { t: 0, step: 0, x: aim.px, y: aim.py, z: aim.pz, dx, dz };
      c.vfx.impact(El.Earth, aim.px, aim.py, aim.pz, 5, 1.5);
    },

    slam(x, y, z, fall) {
      // Faultline: the ground ahead breaks into tilted slabs
      const look = c.body.look(v), l = Math.hypot(look.x, look.z) || 1, dx = look.x / l, dz = look.z / l;
      const power = 1 + Math.min(1, fall / 30), size = c.stats.size;
      c.vfx.impact(El.Earth, x, y, z, 3 * power, 1.5);
      for (let i = 0; i < 18; i++) {
        const d = 1.5 + (i / 18) * 9 * size, a = (Math.random() - 0.5) * 0.9 * (d / 10 + 0.4);
        const sx = x + (dx * Math.cos(a) - dz * Math.sin(a)) * d, sz = z + (dz * Math.cos(a) + dx * Math.sin(a)) * d;
        const gy = c.groundY(sx, sz); if (gy < -50) continue;
        slab(sx, gy, sz, 1 + Math.random() * 1.4 * power, 0.9 + Math.random() * 0.6, dz * 0.6 + (Math.random() - 0.5) * 0.5, -dx * 0.6 + (Math.random() - 0.5) * 0.5, 1.4);
        if (i % 3 === 0) rubble(sx, sz, 1.6, 6, gy);
      }
      for (const o of c.foes.targets()) {
        const rx = o.x - x, rz = o.z - z, along = rx * dx + rz * dz, side = Math.abs(rx * -dz + rz * dx);
        if (Math.abs(o.y - y) < 4 && ((along > -1 && along < 11 * size && side < 1.5 + along * 0.45) || rx * rx + rz * rz < 9)) c.dealt(o.id, (26 + Math.min(40, fall)) * power, 6, x, z, o.x, o.y + o.h, o.z, 9);
      }
      c.send('slam', [x, y, z, dx, dz]);
    },

    remote(t, d) {
      if (t === 'pun') punchFx(d[0], d[1], d[2], d[3], d[4], d[5]);
      else if (t === 'step') stepFx(d[0], d[1], d[2], d[3], d[4], false);
      else if (t === 'land') landFx(d[0], d[1], d[2]);
      else if (t === 'fis') startRunner(d[0], d[1], d[2], d[3], d[4], d[5], d[6], 0, 0, 0, false, false);
      else if (t === 'up') makeBoulder(d[0], d[1], d[2], d[3], d[4]);
      else if (t === 'kick') { const b = boulders.find((q) => q.id === d[0]); if (b) { b.x = d[1]; b.y = d[2]; b.z = d[3]; b.vx = d[4]; b.vz = d[5]; b.kicked = true; setPrime(b, (['none', 'magma', 'lode', 'shrap'] as Prime[])[d[6]] ?? 'none'); } }
      else if (t === 'shat') { const b = boulders.find((q) => q.id === d[0]); if (b) { b.x = d[1]; b.y = d[2]; b.z = d[3]; shatter(b, false); } }
      else if (t === 'slam') { for (let i = 0; i < 14; i++) { const dd = 1.5 + (i / 14) * 9; const sx = d[0] + d[3] * dd + (Math.random() - 0.5) * dd * 0.6, sz = d[2] + d[4] * dd + (Math.random() - 0.5) * dd * 0.6; slab(sx, c.groundY(sx, sz), sz, 1.2 + Math.random(), 1, d[4] * 0.6, -d[3] * 0.6, 1.4); } }
    },
    tickRemote(dt) { tickSlabs(dt); tickRunners(dt); tickBoulders(dt); },
  };
}

function jitter(g: THREE.BufferGeometry, amt: number): void {
  const p = g.attributes.position;
  const seen = new Map<string, [number, number, number]>();
  for (let i = 0; i < p.count; i++) {
    const key = `${p.getX(i).toFixed(3)},${p.getY(i).toFixed(3)},${p.getZ(i).toFixed(3)}`;
    let d = seen.get(key);
    if (!d) { d = [(Math.random() - 0.5) * amt, (Math.random() - 0.5) * amt, (Math.random() - 0.5) * amt]; seen.set(key, d); }
    p.setXYZ(i, p.getX(i) + d[0], p.getY(i) + d[1], p.getZ(i) + d[2]);
  }
  g.computeVertexNormals();
}
