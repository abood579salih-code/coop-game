import * as THREE from 'three/webgpu';
import { color, interleavedGradientNoise, mix, mx_noise_float, positionView, positionWorld, screenCoordinate, smoothstep, time, vec3 } from 'three/tsl';
import type { Aim, Combat, Input, MoveBody } from '../combat';
import { El } from '../elements';
import { DYN_PILLARS } from '../level';
import { nearAt, stoneMaterial } from '../materials';
import { type Kit, type KitRes, slamDmg, slamK } from './kit';
import { ComboCds } from './combos';
import { cue } from './sfx';
import { stoneSteps } from './climb';
import { held } from '../../input/bindings';

/**
 * EARTH, "The Breaker": knockdown, cover, heavy hits. Break the ground and kick it at them.
 *  LMB       no rocks up: Stone Shard, a light aimed throw (~2/s, 9 dmg, crits). The old ground Fissure is gone from LMB
 *            (only Cataclysm still runs one).
 *  RMB       Raise Stone: stomp; a rock bursts out of the ground in front of you, then floats up to hover beside you
 *            (shoulder height, left and right of your hero, never across the crosshair). Up to 3 hover at once (one per
 *            1.6 s); a fourth crumbles the oldest. Rocks crumble on their own after 10 s.
 *  LMB       with rocks up: one click kicks one rock at the exact crosshair point (45 m/s, no homing, head crits, small
 *            1.5 m shatter). RMB then LMB = raise and kick at once; click while the fresh rock flashes (just after it
 *            tops its rise) for a PERFECT kick: 62 m/s, +50% damage, guaranteed stagger. Teammates prime a hovering rock:
 *            fire = Magma (molten, explodes into lava), lightning = Lodestone (zaps nearby), wind = Shrapnel (fast, splits).
 *  LMB       with no rocks up: Fissure (above).
 *  Shift     Pillar Launch: a stone column punches up under you, carries you 4 m up and throws you higher. Standing
 *            still you land back on top (a perch); running you arc forward off it. It stays as cover; enemies
 *            around its base are thrown up. In the air, a slab bursts under your feet and you spring off it.
 *  C         Faultline: slam; the ground ahead breaks into tilted slabs that launch enemies.
 *  Q         Cataclysm: three chained slams; a fissure races 25 m, the ground heaves, a wall of spires erupts, boulders rain.
 * Evolutions: evo1 boulder splits into 3 on first hit; evo2 the launch pillar is wider and lasts longer; evo3 fissure forks at its end.
 * Combos (combos.ts): Avalanche Kick (slide, then the slide's first RMB), Tectonic Quake (C at once while the
 * Pillar Launch is still rising: stomp it home), Shrapnel Burst (kick a boulder into a stone pillar: a fan of shards),
 * Tectonic Quake (Pillar Launch, then C in the air: three rings of rock heave up around your landing and launch everything),
 * Avalanche Kick (RMB while sliding: you rip a boulder up mid-slide and kick it rolling along the ground, bowling through).
 * Transformers (mods.ts): earth.aftershock (every fissure erupts a second time and launches),
 * earth.rampart (a fully charged fissure leaves a wall of stone pillars as cover), earth.quarry (5 smaller rocks, raised
 * faster), earth.grinder (rocks circle you at waist height and smash enemies who come close), earth.skystone (kicks lob
 * the rock high; it crashes down on the crosshair in a ring of spikes), earth.sentinel (the launch pillar hurls stones).
 * Network tags: up (rock rises), rk (hovering rock positions ~10 Hz), kick, shat, crm (crumbled), stn (sentinel throw).
 */

const SLABS = 90;
const TAP = 0.22;
/** Fissure teeth start this far ahead of you, so your own punch never fills your screen. */
const FIS_START = 2.4;
/** Fissure: a quick tap is a light line (it was 24 a hit, 1.8 m wide: mashing it beat everything else Earth does);
 *  charging (standing still up to 1 s) builds it back to the old full strength and width. */
const FIS_DMG = 14, FIS_CHARGE = 34, FIS_W = 1.5;
/** A ground punch is a heavy move: fissures come at 75% of the element rate (1.2/s; kicks keep their own pace). */
const FIS_RATE = 0.75;

/** Dithered fade for solid rock right in front of the camera: big in the world, never a wall of brown on screen. */
const nearMask = (near: number, far: number) => interleavedGradientNoise(screenCoordinate.xy).lessThan(nearAt(near, far));

interface Slab { mesh: THREE.Mesh; t: number; dur: number; h: number; rise: number; w: number }
interface Runner { x: number; y: number; z: number; dx: number; dz: number; d: number; len: number; w: number; next: number; gap: number; h: number; hit: Set<number>; dmg: number; up: number; endUp: number; rubble: boolean; live: boolean; fork: boolean }
type Prime = 'none' | 'magma' | 'lode' | 'shrap';
/** x/y/z = the rock's centre; gy = the ground it came out of; kickAt = rock time the kick started (-1: not yet). */
interface Boulder { perfect: boolean; own: boolean; slot: number; kickCast: boolean; kickStart: number; tx: number; ty: number; tz: number; seen: number; grav: number; sky: boolean; dmgMul: number; grindT: number; roll: boolean; rolled: number; id: number; x: number; y: number; z: number; gy: number; r: number; t: number; erupted: boolean; kickAt: number; kicked: boolean; vx: number; vy: number; vz: number; dx: number; dz: number; dist: number; hit: Set<number>; prime: Prime; zapT: number; sx: number; sz: number; live: boolean; mesh: THREE.Group }

// Raise Stone timing (s from the RMB press): the stomp's foot lands at ERUPT and the rock bursts out, it is up at
// UP and floats to its place beside you. A kick winds up for WINDUP before the foot connects.
const ERUPT = 0.12, UP = 0.3, WINDUP = 0.1;
/** Rock stockpile: seconds per rock, how many hover at once, how long one lasts, its size, LMB volley rhythm. */
const ROCK_CD = 1.6, ROCK_MAX = 3, ROCK_LIFE = 10, ROCK_R = 0.5, KICK_GAP = 0.3;
/** PERFECT KICK: the rock flashes and a ring pulses while it is at the top of its rise (rock time PERF_OPEN..PERF_END after
 *  the RMB). Press LMB inside that window: faster, +50% damage, guaranteed stagger. */
const PERF_OPEN = UP - 0.05, PERF_END = UP + 0.15, PERF_SPEED = 62, PERF_MUL = 1.5;
/** Stone shard (LMB with no rocks): light, quick and weak next to a kick. */
const SHARD_DMG = 9, SHARD_SPEED = 55, SHARD_RATE = 0.9;
/**
 * Where hovering rocks sit, in [right, up, forward] metres from your feet (your look direction). The third-person
 * crosshair runs 0.62 m right of you at 1.7 m up, so every slot keeps well clear of that line: two on your left
 * (shoulder and above the head), one low on the right. Quarry adds two more.
 */
const SLOTS: [number, number, number][] = [[-1.4, 1.45, 0.35], [1.75, 0.95, 0.45], [-0.55, 2.55, 0.6], [-1.95, 0.85, 0.7], [1.6, 2.2, 0.3]];
/** A kicked rock's crit weight: heavy and roomy, so its weak-point bonus is smaller than a precise shot's. */
const KICK_CRIT = 1, KICK_DMG = 48;
const KICK_SPEED = 45, ROCK_GRAV = 5, ROCK_RANGE = 42, ROCK_AHEAD = 2.0, SKY_GRAV = 24;
/** Pillar Launch: column height (zones.ts pillars are 4.2 m) and how long it takes to rise (matches its grow-in). */
const PILLAR_H = 4.2, RISE = 0.15;
/** Combos: Tectonic Quake = C within QUAKE_WINDOW of a Pillar Launch from the ground (stomp the rising pillar);
 *  Avalanche Kick = the first RMB of a slide, not if RMB was pressed in the AVA_GUARD before the slide started. */
const QUAKE_WINDOW = 0.45, AVA_GUARD = 0.4;
const _ax = new THREE.Vector3(), _q = new THREE.Quaternion();
/** Avalanche Kick: rolling speed and reach. Tectonic Quake ring radii. */
const ROLL_SPEED = 28, ROLL_RANGE = 30, QUAKE_RINGS = [2.4, 4.8, 7.4];
interface QuakeRing { x: number; y: number; z: number; t: number; i: number; s: number }
interface Aftershock { t: number; x: number; y: number; z: number; dx: number; dz: number; len: number; w: number; dmg: number }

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
      r.d = Math.min(r.len, r.d + dt * 40);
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

  // ---- the boulder: stomp, it jumps out of the ground and hangs in front of you, then you kick it
  const boulders: Boulder[] = [];
  /** My rocks raised and not kicked yet, oldest first (the one LMB kicks next). */
  const stock: Boulder[] = [];
  // pooled boulders (made once; hidden ones are compiled at spawn by the prewarm in main.ts), plus one hidden
  // mesh per primed material so priming a boulder never builds a pipeline mid-fight
  const haloGeo = new THREE.SphereGeometry(1.3, 14, 10);
  const haloMat = new THREE.MeshBasicMaterial({ color: 0xffd9a0, transparent: true, opacity: 0.4, blending: THREE.AdditiveBlending, depthWrite: false });
  const boulderPool: THREE.Group[] = [];
  const newBoulderMesh = (): THREE.Group => {
    const g = new THREE.Group();
    const m = new THREE.Mesh(boulderGeo, boulderRock);
    m.castShadow = true; m.receiveShadow = true;
    g.add(m);
    const h = new THREE.Mesh(haloGeo, haloMat); h.visible = false; h.frustumCulled = false; h.renderOrder = 3;
    g.add(h); g.visible = false;
    scene.add(g); boulderPool.push(g);
    return g;
  };
  for (let i = 0; i < 8; i++) newBoulderMesh();
  for (const mat of [molten, lode, windRock]) { const m = new THREE.Mesh(boulderGeo, mat); m.visible = false; m.castShadow = true; m.receiveShadow = true; scene.add(m); }
  /** Where the rock sits while it hangs (rises from the ground at ERUPT, reaches it at UP). */
  const hangY0 = (gy: number, r: number) => gy + 0.55 + r;
  const hangY = (b: Boulder) => hangY0(b.gy, b.r);
  const makeBoulder = (id: number, x: number, y: number, z: number, r: number, dx: number, dz: number): Boulder => {
    const g = boulderPool.find((q) => !q.visible) ?? newBoulderMesh();
    (g.children[0] as THREE.Mesh).material = boulderRock;
    g.visible = true; g.rotation.set(Math.random() * 6, Math.random() * 6, 0); g.children[1].visible = false;
    g.scale.setScalar(0.01);
    g.position.set(x, y - r, z);
    const b: Boulder = { perfect: false, own: false, slot: 0, kickCast: false, kickStart: 0, tx: x, ty: hangY0(y, r), tz: z, seen: clock, grav: ROCK_GRAV, sky: false, dmgMul: 1, grindT: 0,
      roll: false, rolled: 0, id, x, y: y - r, z, gy: y, r, t: 0, erupted: false, kickAt: -1, kicked: false, vx: 0, vy: 0, vz: 0, dx, dz, dist: 0, hit: new Set(), prime: 'none', zapT: 0, sx: 0, sz: 1, live: true, mesh: g };
    boulders.push(b);
    return b;
  };
  /** The foot lands: the ground cracks in a star, slabs heave up around the hole and the rock bursts out. */
  const eruptFx = (b: Boulder) => {
    c.vfx.juice.hit(El.Earth, b.x, b.y, b.z, 1.2); // juice.ts: flash, debris, decal, linger, shake
    const { x, z, gy: y } = b;
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2 + Math.random() * 0.4, ca = Math.cos(a), sa = Math.sin(a);
      slab(x + ca * 1.05, y, z + sa * 1.05, 0.45 + Math.random() * 0.3, 0.42, sa * 1.0, -ca * 1.0, 0.7, false);
    }
    c.vfx.burst(x, y + 0.08, z, 2.6, [2.4, 1.7, 0.9], 0.3, true);
    for (let i = 0; i < 12; i++) {
      const a = Math.random() * Math.PI * 2;
      c.vfx.rocks.add(x + Math.cos(a) * 0.6, y + 0.3, z + Math.sin(a) * 0.6, Math.cos(a) * (2 + Math.random() * 3), 5 + Math.random() * 4, Math.sin(a) * (2 + Math.random() * 3), 1.1, 0.08 + Math.random() * 0.16, 22);
    }
    // light dust right in front of you (you raise rocks often; it must never hide your hero)
    const nd = fromEye(x, z) < 6 ? 2 : 7;
    for (let i = 0; i < nd; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * 0.9, y + 0.15, z + Math.sin(a) * 0.9, Math.cos(a) * 3, 0.6 + Math.random(), Math.sin(a) * 3, 0.7, (0.45 + Math.random() * 0.25) * (nd < 7 ? 0.6 : 1), -0.2, 2.4, 1.6); }
  };
  const setPrime = (b: Boulder, p: Prime) => {
    if (b.prime === p) return;
    b.prime = p;
    (b.mesh.children[0] as THREE.Mesh).material = p === 'magma' ? molten : p === 'lode' ? lode : p === 'shrap' ? windRock : boulderRock;
    if (p !== 'none') c.vfx.impact(p === 'magma' ? El.Fire : p === 'lode' ? El.Lightning : El.Air, b.x, b.y, b.z, 1.6);
  };
  const removeBoulder = (b: Boulder) => { b.live = false; b.mesh.visible = false; };
  const shatter = (b: Boulder, live: boolean) => {
    c.vfx.juice.hit(El.Earth, b.x, b.y, b.z, b.prime === 'magma' ? 2.6 : 1.8); // juice.ts: flash, debris, decal, linger, shake
    const big = b.prime === 'magma' ? 2 : 1;
    const gy = c.groundY(b.x, b.z), low = gy > -50 && b.y - gy < 2.5;
    // the rock bursts into big chunks thrown on along its flight, plus a dust cloud
    const sp = Math.hypot(b.vx, b.vz) || 1, fx = b.vx / sp, fz = b.vz / sp;
    for (let i = 0; i < 16; i++) {
      const a = Math.random() * Math.PI * 2, k = 2 + Math.random() * 5;
      c.vfx.rocks.add(b.x + Math.cos(a) * b.r * 0.5, b.y + (Math.random() - 0.3) * b.r, b.z + Math.sin(a) * b.r * 0.5,
        Math.cos(a) * k + fx * 6, 3 + Math.random() * 6, Math.sin(a) * k + fz * 6, 1.6, 0.16 + Math.random() * 0.26, 22);
    }
    // dust cloud: lighter when it bursts close to you, so a point-blank kick never fogs your own hero
    const dEye = fromEye(b.x, b.z), near = dEye < 7 ? 0.22 : Math.min(1, Math.max(0.35, (dEye - 4) / 14));
    for (let i = 0; i < Math.round(9 * near); i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(b.x + Math.cos(a) * 0.6, b.y - b.r * 0.4, b.z + Math.sin(a) * 0.6, Math.cos(a) * 3.5 + fx * 2, 0.5 + Math.random() * 1.2, Math.sin(a) * 3.5 + fz * 2, 0.8, (0.4 + Math.random() * 0.35) * (0.6 + near * 0.4), -0.3, 2.4, 1.6); }
    c.vfx.burst(b.x, (low ? gy : b.y) + 0.1, b.z, 3.2 * big, [2.4, 1.7, 0.9], 0.35, true);
    if (b.prime === 'magma') { c.vfx.impact(El.Fire, b.x, b.y, b.z, 4); }
    if (b.prime === 'lode') c.vfx.impact(El.Lightning, b.x, b.y, b.z, 3);
    if (low) for (let i = 0; i < 5; i++) { const a = Math.random() * Math.PI * 2; slab(b.x + Math.cos(a) * 1.1, gy, b.z + Math.sin(a) * 1.1, 0.6 + Math.random() * 0.4, 0.45, Math.cos(a), -Math.sin(a), 0.8); }
    if (live) {
      c.area(b.x, b.z, 1.5 * big, 14 * big * b.dmgMul * (b.perfect ? PERF_MUL : 1), 7, b.y - b.r, 4);
      if (b.sky && low) skyImpact(b.x, gy, b.z, true);
      if (b.prime === 'magma') { c.zone('fire', b.x, b.z, 3.5, 6); if (c.stats.duo) c.zone('fire', b.x, b.z, 5, 4); }
      if (b.prime === 'lode') for (const o of c.foes.targets()) if ((o.x - b.x) ** 2 + (o.z - b.z) ** 2 < 49) { c.vfx.bolt(b.x, b.y, b.z, o.x, o.y + o.h * 0.6, o.z, 0.08); c.dealt(o.id, 20, 0, b.x, b.z, o.x, o.y + o.h, o.z); }
      if (low) rubble(b.x, b.z, 2.5, 7);
      if (c.stats.evo1 || b.prime === 'shrap') {
        for (let i = 0; i < 3; i++) {
          const a = Math.atan2(b.vx, b.vz) + (i - 1) * 0.5;
          c.vfx.addProj({ el: El.Earth, x: b.x, y: b.y, z: b.z, vx: Math.sin(a) * 20, vy: 4, vz: Math.cos(a) * 20, life: 1, dmg: 22, r: 0.35, splash: 1.8, pierce: false, mine: true, scale: 1.3, grav: 14, knock: 5, up: 2 });
        }
      }
      c.send('shat', [b.id, b.x, b.y, b.z, b.prime === 'magma' ? 1 : b.prime === 'lode' ? 2 : 0]);
    }
    c.vfx.shake = Math.max(c.vfx.shake, fromEye(b.x, b.z) < 12 ? 0.3 : 0.12);
    removeBoulder(b);
  };
  /** A rock that hovered too long (or was pushed out by a newer one) crumbles where it is: no damage. */
  const crumbleFx = (x: number, y: number, z: number) => {
    for (let i = 0; i < 12; i++) { const a = Math.random() * Math.PI * 2; c.vfx.rocks.add(x + Math.cos(a) * 0.3, y, z + Math.sin(a) * 0.3, Math.cos(a) * 2, Math.random() * 2, Math.sin(a) * 2, 1.2, 0.08 + Math.random() * 0.12, 22); }
    for (let i = 0; i < 2; i++) c.vfx.dust.add(x, y, z, (Math.random() - 0.5) * 1.5, -0.4, (Math.random() - 0.5) * 1.5, 0.6, 0.2, 0.2, 2.2, 1.4);
  };
  function crumble(b: Boulder, live: boolean): void {
    crumbleFx(b.x, b.y, b.z);
    if (live) c.send('crm', [b.id, b.x, b.y, b.z]);
    removeBoulder(b);
  }
  /** Skystone: the rock crashes down from high up and a ring of spikes bursts out around the crater. */
  const skyImpact = (x: number, y: number, z: number, live: boolean) => {
    c.vfx.juice.hit(El.Earth, x, y, z, 5); // juice.ts: flash, debris, decal, linger, shake
    for (let i = 0; i < 9; i++) { const a = (i / 9) * Math.PI * 2 + Math.random() * 0.3, ca = Math.cos(a), sa = Math.sin(a); slab(x + ca * 2.6, y, z + sa * 2.6, 1.2 + Math.random() * 0.8, 0.6, sa * 0.6, -ca * 0.6, 1.3, false); }
    c.vfx.burst(x, y + 0.1, z, 5, [2.4, 1.6, 0.8], 0.4, true);
    if (live) { c.area(x, z, 4.5, 28, 6, y, 9); c.send('sky', [x, y, z]); }
  };
  /** The foot connects: the rock leaves along the aim with a crack of dust off its back. */
  const launch = (b: Boulder, vx: number, vy: number, vz: number) => {
    b.kicked = true; b.mesh.children[1].visible = false; b.vx = vx; b.vy = vy; b.vz = vz;
    const sp = Math.hypot(vx, vy, vz) || 1;
    // spin axis: perpendicular to travel (top spin, like a kicked ball)
    b.sx = vz / sp; b.sz = -vx / sp;
    const bx = b.x - (vx / sp) * b.r, by = b.y - (vy / sp) * b.r, bz = b.z - (vz / sp) * b.r;
    for (let i = 0; i < 10; i++) {
      const a = Math.random() * Math.PI * 2, k = 2 + Math.random() * 3;
      c.vfx.rocks.add(bx, by, bz, Math.cos(a) * k + (vx / sp) * 8, Math.random() * 4 + 1, Math.sin(a) * k + (vz / sp) * 8, 0.9, 0.06 + Math.random() * 0.1, 20);
    }
    for (let i = 0; i < 3; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(bx + Math.cos(a) * 0.3, by, bz + Math.sin(a) * 0.3, Math.cos(a) * 2.5, Math.random() * 1.2, Math.sin(a) * 2.5, 0.4, 0.22 + Math.random() * 0.12, 0, 3, 1.2); }
  };
  /** The perfect kick lands: a bright shock ring at the foot, a crack of grit and a high ping. */
  const perfectFx = (b: Boulder) => {
    c.vfx.burst(b.x, b.y, b.z, 3.4, [4.2, 3.0, 1.4], 0.22, true);
    for (let i = 0; i < 14; i++) { const a = (i / 14) * Math.PI * 2; c.vfx.dust.add(b.x + Math.cos(a) * 0.5, b.y - b.r * 0.4, b.z + Math.sin(a) * 0.5, Math.cos(a) * 6, 0.2, Math.sin(a) * 6, 0.4, 0.3, -0.2, 2.8, 1.3); }
    cue(740);
    c.vfx.shake = Math.max(c.vfx.shake, 0.3);
  };
  const kickNow = (b: Boulder, aim: Aim) => {
    // Aimed, never homing: the rock flies at the exact point under the crosshair. The only help is a fixed drop
    // compensation for that distance (so it lands where you point), not a pull toward any enemy.
    b.perfect = b.kickAt >= PERF_OPEN && b.kickAt <= PERF_END;
    let dx = aim.ax - b.x, dy = aim.ay - b.y, dz = aim.az - b.z;
    let l = Math.hypot(dx, dy, dz);
    if (l < 3) { dx = aim.ax - aim.hx; dy = aim.ay - aim.hy; dz = aim.az - aim.hz; l = Math.hypot(dx, dy, dz) || 1; }
    dx /= l; dy /= l; dz /= l;
    const sp0 = b.prime === 'shrap' ? 46 : b.perfect ? PERF_SPEED : KICK_SPEED;
    dy += 0.5 * (b.prime === 'shrap' ? 0 : ROCK_GRAV) * (l / sp0) / sp0;
    const sp = sp0;
    if (b.perfect) { b.dmgMul *= PERF_MUL; perfectFx(b); }
    if (c.hasMod('earth.skystone')) {
      // Skystone: lob it high; it comes down on the crosshair (or the enemy under it)
      let tx = aim.ax, tz = aim.az;
      const hd = Math.hypot(tx - b.x, tz - b.z);
      if (hd > ROCK_RANGE) { tx = b.x + ((tx - b.x) / hd) * ROCK_RANGE; tz = b.z + ((tz - b.z) / hd) * ROCK_RANGE; }
      let ty = c.groundY(tx, tz); if (ty < -50) ty = b.gy;
      const T = Math.max(0.55, Math.min(1.3, Math.hypot(tx - b.x, tz - b.z) / 17));
      b.grav = SKY_GRAV; b.sky = true;
      launch(b, (tx - b.x) / T, (ty + 0.3 - b.y) / T + 0.5 * SKY_GRAV * T, (tz - b.z) / T);
    } else launch(b, dx * sp, dy * sp, dz * sp);
    c.vfx.shake = Math.max(c.vfx.shake, 0.22);
    c.send('kick', [b.id, b.x, b.y, b.z, b.vx, b.vy, b.vz, b.prime === 'magma' ? 1 : b.prime === 'lode' ? 2 : b.prime === 'shrap' ? 3 : 0, 0, b.grav, b.perfect ? 1 : 0]);
  };
  // ---- Combos
  /** Shrapnel Burst: the rock explodes against the pillar into a fan of shards thrown on along its flight. */
  const shardFx = (x: number, y: number, z: number, dx: number, dz: number, live: boolean) => {
    c.vfx.juice.hit(El.Earth, x, y, z, 2); // juice.ts: flash, debris, decal, linger, shake
    const base = Math.atan2(dx, dz);
    for (let i = 0; i < 11; i++) {
      const a = base + (i / 10 - 0.5) * 2.2, sp = 26 + Math.random() * 6;
      c.vfx.addProj({ el: El.Earth, x, y, z, vx: Math.sin(a) * sp, vy: 2 + Math.random() * 3, vz: Math.cos(a) * sp, life: 0.9, dmg: live ? 26 : 0, r: 0.3, splash: live ? 1.4 : 0, pierce: false, mine: live, scale: 0.9 + Math.random() * 0.5, grav: 12, knock: 6, up: 2 });
    }
    // chips and grit spraying off the impact, the pillar's face cracking
    for (let i = 0; i < 26; i++) {
      const a = base + (Math.random() - 0.5) * 3, k = 6 + Math.random() * 10;
      c.vfx.rocks.add(x, y, z, Math.sin(a) * k, 2 + Math.random() * 6, Math.cos(a) * k, 1.2, 0.08 + Math.random() * 0.2, 22);
    }
    for (let i = 0; i < 8; i++) { const a = base + (Math.random() - 0.5) * 2.5; c.vfx.dust.add(x, y, z, Math.sin(a) * 6, 0.5 + Math.random(), Math.cos(a) * 6, 0.8, 0.5 + Math.random() * 0.3, -0.2, 2.4, 1.7); }
    c.vfx.burst(x, y, z, 3.6, [2.6, 1.8, 0.9], 0.3, true);
    c.vfx.shake = Math.max(c.vfx.shake, fromEye(x, z) < 14 ? 0.35 : 0.15);
  };
  const shrapnel = (b: Boulder) => {
    const sp = Math.hypot(b.vx, b.vz) || 1, dx = b.vx / sp, dz = b.vz / sp;
    shardFx(b.x, b.y, b.z, dx, dz, true);
    c.send('shr', [b.x, b.y, b.z, dx, dz]);
    c.area(b.x, b.z, 4, 40, 8, b.y - b.r, 4);
    shatter(b, true);
    cds.start('earth.shrapnel');
    c.combo('earth.shrapnel');
  };

  /** Avalanche Kick: the rock rolls along the ground, bowling through everything, cracking the ground behind it. */
  const tickRoll = (b: Boulder, dt: number) => {
    const nx = b.x + b.vx * dt, nz = b.z + b.vz * dt, gy = c.groundY(nx, nz);
    const step = Math.hypot(b.vx, b.vz) * dt;
    b.dist += step;
    const owner = b.own;
    if (gy < -50 || gy - (b.y - b.r) > 1.1 || b.dist > ROLL_RANGE) { if (owner || !remote) shatter(b, owner); else removeBoulder(b); return; }
    b.x = nx; b.z = nz; b.y += (gy + b.r - b.y) * Math.min(1, dt * 20);
    b.mesh.position.set(b.x, b.y, b.z);
    _ax.set(b.sx, 0, b.sz); _q.setFromAxisAngle(_ax, step / b.r); b.mesh.quaternion.premultiply(_q);
    // a bow wave of dust and grit, pebbles spat out of the sides
    const sp = Math.hypot(b.vx, b.vz) || 1, ux = b.vx / sp, uz = b.vz / sp;
    if (Math.random() < 0.8) { const sd = Math.random() < 0.5 ? -1 : 1; c.vfx.dust.add(b.x - uz * sd * b.r * 0.8, gy + 0.2, b.z + ux * sd * b.r * 0.8, -uz * sd * 3 - ux, 0.6, ux * sd * 3 - uz, 0.6, 0.35 + Math.random() * 0.2, -0.2, 2.4, 1.6); }
    if (Math.random() < 0.7) c.vfx.rocks.add(b.x, gy + 0.2, b.z, -uz * (Math.random() - 0.5) * 10, 2 + Math.random() * 3, ux * (Math.random() - 0.5) * 10, 0.9, 0.06 + Math.random() * 0.1, 20);
    b.rolled += step;
    if (b.rolled > 1.7) { b.rolled = 0; slab(b.x - ux * b.r, gy, b.z - uz * b.r, 0.35 + Math.random() * 0.25, 0.5, (Math.random() - 0.5) * 0.6, (Math.random() - 0.5) * 0.6, 1.2, false); }
    if (!owner) return;
    for (const o of c.foes.targets()) {
      if (b.hit.has(o.id) || (o.x - b.x) ** 2 + (o.z - b.z) ** 2 > (o.r + b.r + 0.3) ** 2 || Math.abs(o.y - gy) > 2.5) continue;
      b.hit.add(o.id);
      c.dealt(o.id, 48, 11, b.x - ux * 2, b.z - uz * 2, o.x, o.y + o.h, o.z, 6);
      c.vfx.burst(o.x, o.y + 0.6, o.z, 1.6, [2.4, 1.7, 0.9], 0.2, true);
      for (let i = 0; i < 6; i++) c.vfx.rocks.add(o.x, o.y + 0.6, o.z, (Math.random() - 0.5) * 6, 3 + Math.random() * 4, (Math.random() - 0.5) * 6, 1, 0.08 + Math.random() * 0.1, 22);
      b.vx *= 0.93; b.vz *= 0.93;
      c.vfx.shake = Math.max(c.vfx.shake, 0.15);
    }
  };
  const avalanche = (aim: Aim) => {
    const p = c.body.pos;
    const [dx, dz] = aimDir(aim);
    const x = p.x + dx * 1.8, z = p.z + dz * 1.8;
    let y = c.groundY(x, z);
    if (y < -50 || Math.abs(y - aim.py) > 1.5) y = aim.py;
    const id = (Math.random() * 1e9) | 0, r = 1.0 * c.stats.size;
    const b = makeBoulder(id, x, y, z, r, dx, dz);
    b.own = true;
    b.erupted = true; b.t = UP; b.roll = true; b.y = y + r;
    b.mesh.scale.setScalar(r); b.mesh.position.set(x, b.y, z);
    eruptFx(b);
    c.send('up', [id, x, y, z, r, dx, dz]);
    launch(b, dx * ROLL_SPEED, 0, dz * ROLL_SPEED);
    c.send('kick', [b.id, b.x, b.y, b.z, b.vx, b.vy, b.vz, 0, 1]);
    c.vfx.shake = Math.max(c.vfx.shake, 0.25);
    cds.start('earth.avalanche');
    c.combo('earth.avalanche');
  };

  /** Tectonic Quake: rings of rock slabs heave up around the landing, one after another, leaning outward. */
  const quakes: QuakeRing[] = [];
  const quakeRing = (x: number, y: number, z: number, r: number, s: number) => {
    c.vfx.juice.hit(El.Earth, x, y, z, r * s * 0.8); // juice.ts: flash, debris, decal, linger, shake
    const n = Math.round(r * 3.2);
    // roughly where my camera is (over the shoulder, behind me): no dust there, or the ring fogs my own view
    const look = c.body.look(v), hl = Math.hypot(look.x, look.z) || 1;
    const cx = c.body.pos.x - (look.x / hl) * 3.6, cz = c.body.pos.z - (look.z / hl) * 3.6;
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2 + Math.random() * 0.2, ca = Math.cos(a), sa = Math.sin(a);
      const px = x + ca * r * s, pz = z + sa * r * s, gy = c.groundY(px, pz);
      if (gy < -50) continue;
      slab(px, gy, pz, (1.1 + Math.random() * 1.1) * (1.2 - r / 14), 0.8 + Math.random() * 0.4, sa * 0.55, -ca * 0.55, 1.6 + r * 0.06, false);
      if ((px - cx) ** 2 + (pz - cz) ** 2 < 16) continue;
      if (i % 2 === 0) c.vfx.dust.add(px, gy + 0.2, pz, ca * 4, 0.6, sa * 4, 0.7, 0.45 + Math.random() * 0.25, -0.2, 2.4, 1.7);
      if (i % 3 === 0) c.vfx.rocks.add(px, gy + 0.4, pz, ca * 3, 5 + Math.random() * 4, sa * 3, 1.2, 0.1 + Math.random() * 0.14, 22);
    }
    c.vfx.burst(x, y + 0.1, z, r * s + 1, [2.4, 1.6, 0.8], 0.35, true);
  };
  const startQuake = (x: number, y: number, z: number, s: number) => {
    quakes.push({ x, y, z, t: 0, i: 0, s });
    // the ground bursts under your feet: rock thrown up and out (no dust cloud here, it would fill your own view)
    for (let i = 0; i < 18; i++) { const a = Math.random() * Math.PI * 2, k = 3 + Math.random() * 5; c.vfx.rocks.add(x + Math.cos(a) * 0.8, y + 0.3, z + Math.sin(a) * 0.8, Math.cos(a) * k, 6 + Math.random() * 6, Math.sin(a) * k, 1.4, 0.12 + Math.random() * 0.22, 22); }
    c.vfx.burst(x, y + 0.1, z, 3.2 * s, [2.4, 1.6, 0.8], 0.3, true);
  };
  const tickQuakes = (dt: number) => {
    for (let k = quakes.length - 1; k >= 0; k--) {
      const q = quakes[k];
      q.t -= dt;
      if (q.t > 0) continue;
      quakeRing(q.x, q.y, q.z, QUAKE_RINGS[q.i], q.s);
      q.t = 0.13; q.i++;
      if (q.i >= QUAKE_RINGS.length) quakes.splice(k, 1);
    }
  };

  // ---- Transformers: Aftershock (the fissure erupts again) and Rampart (charged fissures leave pillars)
  const shocks: Aftershock[] = [];
  const fanAim: Aim = { hx: 0, hy: 0, hz: 0, ax: 0, ay: 0, az: 0, px: 0, py: 0, pz: 0 };

  const tickBoulders = (dt: number) => {
    for (const b of boulders) {
      if (!b.live) continue;
      b.t += dt;
      if (!b.kicked) {
        // buried until the foot lands, then it bursts out of the ground in front of you
        if (b.t >= ERUPT && !b.erupted) { b.erupted = true; eruptFx(b); }
        if (b.t < UP) {
          const k = b.t < ERUPT ? 0 : Math.min(1, (b.t - ERUPT) / (UP - ERUPT));
          const e = 1 - (1 - k) ** 3;
          b.y = b.gy - b.r + (hangY(b) - b.gy + b.r) * e * (1 + 0.12 * Math.sin(k * Math.PI));
          b.mesh.position.set(b.x, b.y, b.z);
          b.mesh.scale.setScalar(b.r * (0.35 + e * 0.65));
          b.mesh.rotation.y += dt * 7; b.mesh.rotation.x += dt * 3;
          continue;
        }
        // up: it floats to its place beside you (or swoops in front of your foot for the kick) and hovers there,
        // turning slowly and shedding grit
        b.mesh.scale.setScalar(b.r);
        let k = 1 - Math.exp(-dt * 9);
        if (b.own) {
          const body = c.body, look = body.look(v), hl = Math.hypot(look.x, look.z) || 1, fx = look.x / hl, fz = look.z / hl, rx = -fz, rz = fx;
          if (b.kickCast) {
            // the kick: pulled down in front of your kicking foot
            b.tx = body.pos.x + fx * 1.4 + rx * 0.3; b.ty = body.pos.y + 0.95; b.tz = body.pos.z + fz * 1.4 + rz * 0.3;
            k = 1 - Math.exp(-dt * 34);
          } else if (c.hasMod('earth.grinder')) {
            // Grinding Orbit: a ring of stone circling you at waist height
            const n = Math.max(1, stock.length), a = clock * 2.4 + (stock.indexOf(b) / n) * Math.PI * 2;
            b.tx = body.pos.x + Math.cos(a) * 2.3; b.ty = body.pos.y + 0.9 + Math.sin(clock * 3 + b.slot) * 0.1; b.tz = body.pos.z + Math.sin(a) * 2.3;
            k = 1 - Math.exp(-dt * 14);
          } else {
            const sl = SLOTS[b.slot % SLOTS.length], bob = Math.sin(clock * 2.1 + b.slot * 1.7) * 0.12;
            b.tx = body.pos.x + rx * sl[0] + fx * sl[2]; b.ty = body.pos.y + sl[1] + bob; b.tz = body.pos.z + rz * sl[0] + fz * sl[2];
          }
        }
        b.x += (b.tx - b.x) * k; b.y += (b.ty - b.y) * k; b.z += (b.tz - b.z) * k;
        b.mesh.position.set(b.x, b.y, b.z);
        b.mesh.rotation.y += dt * 1.2; b.mesh.rotation.x += dt * 0.4;
        // the perfect-kick window: a pulsing glow around the rock, and one ring when it opens
        const win = b.t >= PERF_OPEN && b.t <= PERF_END && b.kickAt < 0;
        const halo = b.mesh.children[1];
        if (win !== halo.visible) {
          halo.visible = win;
          if (win && b.own) c.vfx.burst(b.x, b.y, b.z, 2.6, [3.6, 2.6, 1.2], 0.2, true);
        }
        if (win) halo.scale.setScalar(1 + 0.18 * Math.sin(b.t * 60));
        if (Math.random() < dt * 4) c.vfx.rocks.add(b.x + (Math.random() - 0.5) * b.r, b.y - b.r * 0.6, b.z + (Math.random() - 0.5) * b.r, 0, -0.5, 0, 0.8, 0.04 + Math.random() * 0.05, 18);
        if (Math.random() < dt * 1.2) c.vfx.dust.add(b.x, b.y - b.r * 0.8, b.z, (Math.random() - 0.5), -0.3, (Math.random() - 0.5), 0.6, 0.22, 0.3, 2, 1.2);
        if (b.own && !remote) {
          // teammates prime it by hitting it with their element
          const z = c.zoneAt(b.x, b.z, ['fire', 'shock', 'charged', 'wind']);
          if (z) setPrime(b, z.k === 'fire' ? 'magma' : z.k === 'wind' ? 'shrap' : 'lode');
          if (b.prime === 'lode' && (b.zapT -= dt) <= 0) {
            b.zapT = 0.5;
            for (const o of c.foes.targets()) if ((o.x - b.x) ** 2 + (o.z - b.z) ** 2 < 36) { c.vfx.bolt(b.x, b.y, b.z, o.x, o.y + o.h * 0.6, o.z, 0.06); c.dealt(o.id, 10, 0, b.x, b.z, o.x, o.y + o.h, o.z); break; }
          }
          if (c.hasMod('earth.grinder') && !b.kickCast && (b.grindT -= dt) <= 0) {
            for (const o of c.foes.targets()) {
              if ((o.x - b.x) ** 2 + (o.z - b.z) ** 2 > (o.r + b.r + 0.25) ** 2 || b.y < o.y - 0.3 || b.y > o.y + o.h + 0.4) continue;
              b.grindT = 0.7;
              c.dealt(o.id, 18 * b.dmgMul, 7, c.body.pos.x, c.body.pos.z, o.x, o.y + o.h, o.z, 2);
              c.vfx.burst(b.x, b.y, b.z, 1.2, [2.4, 1.7, 0.9], 0.2, true);
              for (let i = 0; i < 5; i++) c.vfx.rocks.add(b.x, b.y, b.z, (Math.random() - 0.5) * 6, 2 + Math.random() * 3, (Math.random() - 0.5) * 6, 0.9, 0.06 + Math.random() * 0.08, 22);
              break;
            }
          }
          if (b.t > ROCK_LIFE && !b.kickCast) crumble(b, true);
        } else if (!b.own && clock - b.seen > 2.5) removeBoulder(b); // a remote rock we stopped hearing about
        continue;
      }
      if (b.roll) { tickRoll(b, dt); continue; }
      // flying: heavy, a slight drop, tumbling end over end
      b.vy -= b.grav * dt;
      const nx = b.x + b.vx * dt, ny = b.y + b.vy * dt, nz = b.z + b.vz * dt;
      const step = Math.hypot(b.vx, b.vy, b.vz) * dt;
      b.dist += step;
      const gy = c.groundY(nx, nz);
      b.x = nx; b.y = ny; b.z = nz;
      b.mesh.position.set(b.x, b.y, b.z);
      _ax.set(b.sx, 0, b.sz); _q.setFromAxisAngle(_ax, (step / b.r) * 0.8); b.mesh.quaternion.premultiply(_q);
      // trail: dust puffs and pebbles shed behind it
      // (thin near the camera so the trail never fogs the crosshair)
      if (Math.random() < (fromEye(b.x, b.z) < 7 ? 0.15 : 0.6)) c.vfx.dust.add(b.x - b.vx * 0.02, b.y, b.z - b.vz * 0.02, -b.vx * 0.04 + (Math.random() - 0.5), 0.3, -b.vz * 0.04 + (Math.random() - 0.5), 0.45, 0.2 + b.r * 0.15, 0, 2.6, 1.4);
      if (Math.random() < 0.6) c.vfx.rocks.add(b.x, b.y, b.z, b.vx * 0.15 + (Math.random() - 0.5) * 3, 1 + Math.random() * 2, b.vz * 0.15 + (Math.random() - 0.5) * 3, 0.9, 0.05 + Math.random() * 0.08, 20);
      if (b.prime === 'magma' && Math.random() < 0.6) c.vfx.flames.add(b.x, b.y, b.z, 0, 2, 0, 0.4, 0.5, -3, 0, 1.5);
      const owner = b.own;
      const wall = c.coverAt(b.x, b.y, b.z); // cover stops a kicked rock; a stone wall breaks (game/cover.ts)
      if (gy < -50 || b.y - b.r * 0.6 < gy || b.dist > ROCK_RANGE || wall) { if (wall && owner) rubble(b.x, b.z, 1.8, 5); if (owner || !remote) shatter(b, owner); else removeBoulder(b); continue; }
      if (owner) {
        // combo: a kicked rock that meets a stone pillar bursts into a fan of shrapnel
        if (b.dist > 3) {
          let hitP = false;
          for (const p of DYN_PILLARS) if ((b.x - p.x) ** 2 + (b.z - p.z) ** 2 < (p.r + b.r * 0.8) ** 2 && b.y < p.top + 0.4) { hitP = true; break; }
          if (hitP) { if (cds.ok(c, 'earth.shrapnel')) shrapnel(b); else shatter(b, true); continue; }
        }
        if (b.prime === 'magma' && Math.random() < dt * 8 && b.y - gy < 2) c.zone('fire', b.x, b.z, 1.4, 4);
        for (const o of c.foes.targets()) {
          if (b.hit.has(o.id)) continue;
          // the rock's flight this frame against the foe's hit volume (a big rock: a generous pad, a weaker crit)
          const h = c.sweepHit(o, b.x - b.vx * dt, b.y - b.vy * dt, b.z - b.vz * dt, b.x, b.y, b.z, b.r * 0.6, b.r * 0.6, b.r * 0.25);
          if (!h) continue;
          b.hit.add(o.id);
          // a heavy hit: big damage, staggers (Earth status), knocks back and up
          c.dealt(o.id, (b.prime === 'none' ? KICK_DMG : 55) * b.dmgMul, 12, b.x - b.vx, b.z - b.vz, h.x, h.y + 0.3, h.z, b.perfect ? 7 : 5, c.critFrom(o, h, KICK_CRIT));
          if (b.perfect) c.statusHit(o.id, El.Earth, b.x - b.vx, b.z - b.vz);
          if (b.perfect && c.hasMod('earth.rampart')) {
            // Rampart: three stone pillars rise around the target
            for (let i = 0; i < 3; i++) {
              const a = b.t * 3 + i * 2.094, px = o.x + Math.cos(a) * 3, pz = o.z + Math.sin(a) * 3, py = c.groundY(px, pz);
              if (py > -50) c.zone('pillar', px, pz, 1.2, 6, py + PILLAR_H);
            }
          }
          c.vfx.shake = Math.max(c.vfx.shake, 0.2);
          shatter(b, true);
          break;
        }
      }
    }
    for (let i = boulders.length - 1; i >= 0; i--) if (!boulders[i].live) boulders.splice(i, 1);
    for (let i = stock.length - 1; i >= 0; i--) if (!stock[i].live || stock[i].kicked) stock.splice(i, 1);
  };

  // ---- the ground punch at the start of a fissure: a crack crown just ahead, chips arcing away from you
  const punchFx = (x: number, y: number, z: number, dx: number, dz: number, ch: number) => {
    c.vfx.juice.hit(El.Earth, x + dx * 1.5, y, z + dz * 1.5, 1.3); // juice.ts: flash, debris, decal, linger, shake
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

  // ---- Pillar Launch: a column of rock punches up under your feet and throws you high; it stays as a perch
  // and cover. Craggy shards break out around its base and cling to its sides; enemies around it are thrown up.
  const stepFx = (x: number, base: number, z: number, life: number, local: boolean) => {
    c.vfx.juice.hit(El.Earth, x, base, z, 2.4); // juice.ts: flash, debris, decal, linger, shake
    // shards leaning on the column (they last as long as it does, so it reads as raw rock, not a tube)
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2 + Math.random() * 0.5, ca = Math.cos(a), sa = Math.sin(a);
      slab(x + ca * 1.05, base, z + sa * 1.05, 1.8 + Math.random() * 1.6, 0.65 + Math.random() * 0.25, sa * 0.22, -ca * 0.22, life, false);
    }
    // the crown: the ground heaves up in slabs leaning away from the column
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2 + Math.random() * 0.3, ca = Math.cos(a), sa = Math.sin(a);
      slab(x + ca * 2.0, base, z + sa * 2.0, 0.7 + Math.random() * 0.6, 0.55 + Math.random() * 0.25, sa * 0.8, -ca * 0.8, 1.2 + Math.random() * 0.4, false);
    }
    c.vfx.burst(x, base + 0.1, z, 4.4, [2.4, 1.7, 0.9], 0.35, true);
    // rubble pouring off the column as it rises (thrown outward, never into the camera above)
    for (let i = 0; i < 16; i++) { const a = Math.random() * Math.PI * 2; c.vfx.rocks.add(x + Math.cos(a) * 1.3, base + 0.5 + Math.random() * 3, z + Math.sin(a) * 1.3, Math.cos(a) * (4 + Math.random() * 3), 3 + Math.random() * 5, Math.sin(a) * (4 + Math.random() * 3), 1.4, 0.12 + Math.random() * 0.22, 22); }
    for (let i = 0; i < 12; i++) { const a = Math.random() * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * 1.8, base + 0.2, z + Math.sin(a) * 1.8, Math.cos(a) * 5, 0.6, Math.sin(a) * 5, 0.9, 0.6 + Math.random() * 0.4, -0.3, 2.4, 1.8); }
    if (local) {
      // a few chips riding up beside you, wide so they frame the view
      for (let i = 0; i < 6; i++) {
        const a = Math.random() * Math.PI * 2;
        c.vfx.rocks.add(x + Math.cos(a) * 2.2, base + 1, z + Math.sin(a) * 2.2, Math.cos(a) * 1.5, 14 + Math.random() * 5, Math.sin(a) * 1.5, 1.2, 0.08 + Math.random() * 0.1, 22);
      }
    }
  };
  const landFx = (x: number, y: number, z: number) => {
    c.vfx.juice.hit(El.Earth, x, y, z, 1.6); // juice.ts: flash, debris, decal, linger, shake
    c.vfx.burst(x, y + 0.08, z, 2.4, [2.2, 1.6, 0.9], 0.25, true);
    for (let i = 0; i < 8; i++) { const a = (i / 8) * Math.PI * 2; c.vfx.dust.add(x + Math.cos(a) * 0.9, y + 0.12, z + Math.sin(a) * 0.9, Math.cos(a) * 4, 0.3, Math.sin(a) * 4, 0.5, 0.35 + Math.random() * 0.2, -0.2, 2.6, 1.5); }
    for (let i = 0; i < 6; i++) { const a = Math.random() * Math.PI * 2; c.vfx.rocks.add(x + Math.cos(a) * 1.5, y + 0.2, z + Math.sin(a) * 1.5, Math.cos(a) * 3, 2 + Math.random() * 2, Math.sin(a) * 3, 0.7, 0.06 + Math.random() * 0.06, 22); }
  };
  let stepAir = false, stepT = 0;
  /** The column's rise, while it carries you (x, z, base, how long, where you leave it with what velocity). */
  const ride = { on: false, t: 0, x: 0, z: 0, base: 0, h: PILLAR_H, vx: 0, vy: 0, vz: 0, hold: false };
  // combo state (see QUAKE_WINDOW, AVA_GUARD)
  let eclock = 0, avaBlocked = false, launchAt = -9, techAt = -9, wasSliding = false, slideTech = 0, cPrev = false, cueGlow = 0;
  /** A combo window opened: grit and pebbles swirl up around both hands, and a low ping. */
  const handCue = (aim: Aim) => {
    for (let i = 0; i < 10; i++) { const a = Math.random() * Math.PI * 2; c.vfx.rocks.add(aim.hx + Math.cos(a) * 0.3, aim.hy - 0.2, aim.hz + Math.sin(a) * 0.3, -Math.sin(a) * 2, 2 + Math.random() * 2, Math.cos(a) * 2, 0.5, 0.04 + Math.random() * 0.04, 10); }
    cue(440);
    cueGlow = 0.35;
  };
  /** Tectonic Quake: stomp the pillar that is still rising under you. It slams home and three rings of rock heave
   *  up around its foot; you stay standing on top (no throw). */
  const tectonicQuake = () => {
    const b = c.body;
    launchAt = -9;
    cds.start('earth.quake');
    const x = ride.x, z = ride.z, y = ride.base, s = c.stats.size;
    if (ride.on) ride.hold = true; else { b.vel.set(0, Math.min(0, b.vel.y), 0); stepAir = false; }
    (b as MoveBody & { slamming?: boolean }).slamming = false;
    startQuake(x, y, z, s);
    c.send('qk', [x, y, z, s]);
    c.area(x, z, 8.2 * s, 62, 7, y, 11);
    for (let i = 0; i < 3; i++) { const a = Math.random() * Math.PI * 2, d = 2.5 + Math.random() * 5; rubble(x + Math.cos(a) * d, z + Math.sin(a) * d, 1.8, 7); }
    c.vfx.shake = Math.max(c.vfx.shake, 0.6);
    c.io.cast('ult');
    c.combo('earth.quake');
  };

  // ---- LMB state
  const aimDir = (aim: Aim): [number, number] => { const dx = aim.ax - aim.px, dz = aim.az - aim.pz, l = Math.hypot(dx, dz) || 1; return [dx / l, dz / l]; };
  const v = new THREE.Vector3();
  let quake: { t: number; step: number; x: number; y: number; z: number; dx: number; dz: number } | null = null;
  const pl = c.body as MoveBody & { sliding?: number };
  /** LMB kick rhythm, and whether this LMB press is kicking rocks (then it never turns into a fissure). */
  let kickCd = 0, rkSendT = 0;
  const rkMsg: number[] = [];
  const maxRocks = () => (c.hasMod('earth.quarry') ? 5 : ROCK_MAX);
  /** Sentinel Pillar: launch pillars that hurl stones at the nearest enemy while they stand. */
  const sentinels: { x: number; z: number; top: number; t: number; fire: number }[] = [];
  const sentAim = { hx: 0, hy: 0, hz: 0, ax: 0, ay: 0, az: 0, px: 0, py: 0, pz: 0 };
  const sentFx = (x: number, y: number, z: number) => {
    for (let i = 0; i < 8; i++) { const a = Math.random() * Math.PI * 2; c.vfx.rocks.add(x, y, z, Math.cos(a) * 3, 2 + Math.random() * 3, Math.sin(a) * 3, 1, 0.07 + Math.random() * 0.1, 22); }
    c.vfx.dust.add(x, y, z, 0, 0.6, 0, 0.6, 0.45, -0.2, 2.4, 1.4);
  };
  /** RMB: stomp a rock out of the ground in front of you; it floats up beside you. A fourth pushes out the oldest. */
  const raise = (aim: Aim, free = false) => {
    const max = maxRocks();
    if (free && stock.length >= max) return;
    while (stock.length >= max) { const old = stock.shift()!; crumble(old, true); }
    const quarry = c.hasMod('earth.quarry');
    if (!free) {
      c.techCd = ROCK_CD * c.stats.cd * (quarry ? 0.6 : 1);
      c.io.cast('tech');
      c.verb('tech');
    }
    const [dx, dz] = aimDir(aim);
    // in front and a little to the kicking (right) side, so a quick kick meets it
    const x = aim.px + dx * ROCK_AHEAD - dz * 0.25, z = aim.pz + dz * ROCK_AHEAD + dx * 0.25;
    let y = c.groundY(x, z);
    if (y < -50 || Math.abs(y - aim.py) > 1.5) y = aim.py;
    const id = (Math.random() * 1e9) | 0, r = ROCK_R * c.stats.size * (quarry ? 0.8 : 1);
    const b = makeBoulder(id, x, y, z, r, dx, dz);
    b.own = true; b.dmgMul = quarry ? 0.7 : 1;
    // the first free place beside you
    let slot = 0;
    for (; slot < max; slot++) { let used = false; for (const q of stock) if (q.slot === slot) { used = true; break; } if (!used) break; }
    b.slot = slot;
    stock.push(b);
    if (!free) c.area(x, z, 2.0, 8, 3, y, 4);
    c.vfx.shake = Math.max(c.vfx.shake, 0.15);
    c.send('up', [id, x, y, z, r, dx, dz]);
  };
  const res: KitRes = { v: 0, label: 'STONES', state: 0, hand: 0 };
  const stoneLabels = new Map<number, string>();
  const stoneLabel = (n: number, max: number) => { const k = n * 16 + max; let l = stoneLabels.get(k); if (!l) { l = `STONES ${n}/${max}`; stoneLabels.set(k, l); } return l; };
  const cds = new ComboCds();
  // Stone Steps: Earth's wall climb (kits/climb.ts)
  const stepTick = remote ? null : stoneSteps(c);

  return {
    resource() {
      const max = maxRocks();
      res.v = stock.length / max; res.label = stoneLabel(stock.length, max);
      res.state = stock.length >= max ? 1 : 0;
      res.hand = cueGlow > 0 ? 1 : 0;
      return res;
    },
    update(dt, inp: Input) {
      tickSlabs(dt);
      tickRunners(dt);
      tickBoulders(dt);
      tickQuakes(dt);
      if (remote) return;
      stepTick?.(dt);
      const aim = inp.aim, b = c.body;
      cds.tick(dt);
      eclock += dt;
      cueGlow = Math.max(0, cueGlow - dt);
      // combo bookkeeping: the slide (Avalanche Kick) and C straight after a Pillar Launch (Tectonic Quake)
      const sliding = (pl.sliding ?? 0) > 0 && b.grounded;
      if (sliding && !wasSliding) { slideTech = 0; avaBlocked = eclock - techAt <= AVA_GUARD; if (!avaBlocked && cds.ok(c, 'earth.avalanche')) handCue(aim); }
      wasSliding = sliding;
      if (inp.techDown) { techAt = eclock; if (sliding) slideTech++; }
      const cNow = held('slide'), cDown = cNow && !cPrev;
      cPrev = cNow;
      if (cDown && eclock - launchAt < QUAKE_WINDOW && cds.ok(c, 'earth.quake')) tectonicQuake();
      // Aftershock: the fissure's line erupts a second time
      for (let i = shocks.length - 1; i >= 0; i--) {
        const q = shocks[i];
        if ((q.t -= dt) > 0) continue;
        shocks.splice(i, 1);
        startRunner(q.x, q.y, q.z, q.dx, q.dz, q.len, q.w * 1.15, q.dmg, 7, 10, false, true);
        c.vfx.shake = Math.max(c.vfx.shake, 0.12);
      }
      // RMB first, so RMB then LMB on the same frame still finds the fresh rock: Raise Stone (one per 1.6 s; up to 3
      // hover beside you). While sliding: Avalanche Kick.
      if (inp.techDown && c.techCd <= 0 && sliding && slideTech === 1 && !avaBlocked && cds.ok(c, 'earth.avalanche')) { c.techCd = ROCK_CD * c.stats.cd; c.io.cast('tech'); avalanche(aim); c.verb('tech'); }
      else if (inp.techDown && c.techCd <= 0) raise(aim);
      // LMB with rocks up: one click = one kick. The rock you just raised goes first while it is still rising (RMB then
      // LMB = raise and kick at once, a PERFECT kick if you click while it flashes); otherwise the oldest.
      // LMB with no rock: a light Stone Shard.
      kickCd -= dt;
      if (inp.fireDown && kickCd <= 0) {
        let next: Boulder | null = null;
        const fresh = stock[stock.length - 1];
        if (fresh && fresh.kickAt < 0 && fresh.t <= PERF_END) next = fresh;
        else for (const q of stock) if (q.kickAt < 0) { next = q; break; }
        if (next) { next.kickAt = next.t; kickCd = KICK_GAP / c.stats.rate; c.charge = 0; }
      }
      if (inp.fire && kickCd <= 0 && c.fireCd <= 0 && !stock.some((q) => q.kickAt < 0) && !ride.on && c.useFire(SHARD_RATE)) {
        if (c.hasMod('earth.shard_storm')) {
          // Shard Storm: a fan of three shards (half damage each), through one reused aim
          for (let i = -1; i <= 1; i++) {
            const dx = aim.ax - aim.hx, dz = aim.az - aim.hz, cs = Math.cos(i * 0.12), sn = Math.sin(i * 0.12);
            fanAim.hx = aim.hx; fanAim.hy = aim.hy; fanAim.hz = aim.hz; fanAim.px = aim.px; fanAim.py = aim.py; fanAim.pz = aim.pz;
            fanAim.ax = aim.hx + dx * cs - dz * sn; fanAim.ay = aim.ay; fanAim.az = aim.hz + dx * sn + dz * cs;
            c.shoot(fanAim, { el: El.Earth, speed: SHARD_SPEED, grav: 6, dmg: SHARD_DMG * 0.5, splash: 0, radius: 0.22, pierce: false, scale: 0.5, knock: 1.5, crit: 1, life: 1.2 });
          }
        } else
        c.shoot(aim, { el: El.Earth, speed: SHARD_SPEED, grav: 6, dmg: SHARD_DMG, splash: 0, radius: 0.22, pierce: false, scale: 0.55, knock: 2, crit: 1, life: 1.2 });
        c.verb('basic');
        c.vfx.rocks.add(aim.hx, aim.hy, aim.hz, (Math.random() - 0.5) * 2, 1 + Math.random() * 2, (Math.random() - 0.5) * 2, 0.5, 0.05, 20);
      }
      // the kick starts once the rock is up (RMB then LMB at once: it is kicked the moment it rises), and the foot
      // connects a beat later
      for (const q of stock) {
        if (q.kickAt < 0 || q.kicked) continue;
        if (!q.kickCast && q.t >= Math.max(q.kickAt, UP - WINDUP)) { q.kickCast = true; q.kickStart = q.t; c.io.cast('tech', true); }
        if (q.kickCast && q.t >= q.kickStart + WINDUP && q.t >= UP) { kickNow(q, aim); c.verb('earth.kick'); }
      }
      c.pips = stock.length; c.pipsMax = maxRocks();
      // teammates see my rocks where they hover
      if (stock.length && (rkSendT -= dt) <= 0) {
        rkSendT = 0.1; rkMsg.length = 0;
        for (const q of stock) rkMsg.push(q.id, q.x, q.y, q.z);
        c.send('rk', rkMsg);
      }
      // Sentinel Pillar
      for (let i = sentinels.length - 1; i >= 0; i--) {
        const s = sentinels[i];
        if ((s.t -= dt) <= 0) { sentinels.splice(i, 1); continue; }
        if ((s.fire -= dt) > 0) continue;
        s.fire = 1.4;
        let best: ReturnType<typeof c.rayHit> = null, bd = 16 * 16;
        for (const o of c.foes.targets()) { const d2 = (o.x - s.x) ** 2 + (o.z - s.z) ** 2; if (d2 < bd) { bd = d2; best = o; } }
        if (!best) continue;
        const a = sentAim;
        a.hx = s.x; a.hy = s.top + 0.4; a.hz = s.z; a.ax = best.x; a.ay = best.y + best.h * 0.5; a.az = best.z;
        c.shoot(a, { el: El.Earth, speed: 26, grav: 10, dmg: 26, splash: 1.8, scale: 1.5, knock: 5, up: 2, radius: 0.4, pierce: false, life: 1.6 });
        sentFx(s.x, s.top + 0.4, s.z);
        c.send('stn', [s.x, s.top + 0.4, s.z]);
      }
      // Shift: Pillar Launch. The column rises under you (carrying you), then throws you up. Standing still you
      // come back down on top of it (a perch); running, you arc forward off it. Look up for extra height.
      if (inp.moveDown && !ride.on && c.useCharge()) {
        c.verb('move');
        const p = b.pos, look = b.look(v);
        const big = c.stats.evo2 ? 1.35 : 1;
        const gy = c.groundY(p.x, p.z);
        const onGround = gy > -50 && p.y - gy < 1.6;
        const hs = Math.hypot(b.vel.x, b.vel.z), keep = Math.min(1, 7 / Math.max(7, hs)) * 0.55;
        ride.vx = b.vel.x * keep; ride.vz = b.vel.z * keep;
        ride.vy = look.y > 0.35 ? 15 : 12;
        const life = 7 * big;
        if (onGround) {
          ride.on = true; ride.t = 0; ride.x = p.x; ride.z = p.z; ride.base = gy; ride.hold = false;
          launchAt = eclock;
          if (cds.ok(c, 'earth.quake')) handCue(aim);
          c.zone('pillar', p.x, p.z, 1.3 * big, life, gy + PILLAR_H);
          c.area(p.x, p.z, 3.2, 25, 7, gy, 11);
          stepFx(p.x, gy, p.z, life, true);
          c.send('step', [p.x, gy, p.z, life]);
          if (c.hasMod('earth.sentinel')) sentinels.push({ x: p.x, z: p.z, top: gy + PILLAR_H, t: life, fire: 0.9 });
          // the column sheds a stone as it punches up: it joins your hovering rocks if there is room
          raise(aim, true);
        } else {
          // in the air: a slab of rock bursts out under your feet and you spring off it
          b.impulse(ride.vx, ride.vy, ride.vz, true);
          landFx(p.x, p.y - 0.2, p.z);
          c.send('land', [p.x, p.y - 0.2, p.z]);
          stepAir = true; stepT = 0;
        }
        c.vfx.shake = Math.max(c.vfx.shake, 0.3);
      }
      if (ride.on) {
        ride.t += dt;
        const k = Math.min(1, ride.t / RISE);
        b.pos.set(ride.x, ride.base + ride.h * k + 0.02, ride.z);
        b.vel.set(0, ride.h / RISE, 0);
        if (k >= 1) { ride.on = false; if (ride.hold) b.vel.set(0, 0, 0); else { b.impulse(ride.vx, ride.vy, ride.vz, true); stepAir = true; stepT = 0; } }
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
      c.verb('ult');
      c.vfx.impact(El.Earth, aim.px, aim.py, aim.pz, 5, 1.5);
    },

    slam(x, y, z, fall) {
      // Faultline: the ground ahead breaks into tilted slabs
      const look = c.body.look(v), l = Math.hypot(look.x, look.z) || 1, dx = look.x / l, dz = look.z / l;
      const power = 0.8 + 0.6 * slamK(fall), size = c.stats.size;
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
        if (Math.abs(o.y - y) < 4 && ((along > -1 && along < 11 * size && side < 1.5 + along * 0.45) || rx * rx + rz * rz < 9)) c.dealt(o.id, 75 * slamDmg(fall), 6, x, z, o.x, o.y + o.h, o.z, 9);
      }
      c.send('slam', [x, y, z, dx, dz]);
    },

    remote(t, d) {
      if (t === 'pun') punchFx(d[0], d[1], d[2], d[3], d[4], d[5]);
      else if (t === 'step') stepFx(d[0], d[1], d[2], d[3], false);
      else if (t === 'land') landFx(d[0], d[1], d[2]);
      else if (t === 'fis') startRunner(d[0], d[1], d[2], d[3], d[4], d[5], d[6], 0, 0, 0, false, false);
      else if (t === 'up') { const b = makeBoulder(d[0], d[1], d[2], d[3], d[4], d[5] ?? 0, d[6] ?? 1); b.tx = d[1]; b.ty = hangY(b); b.tz = d[3]; }
      else if (t === 'kick') { const b = boulders.find((q) => q.id === d[0]); if (b) { b.x = d[1]; b.y = d[2]; b.z = d[3]; if (!b.erupted) { b.erupted = true; eruptFx(b); } setPrime(b, (['none', 'magma', 'lode', 'shrap'] as Prime[])[d[7]] ?? 'none'); b.roll = d[8] === 1; b.grav = d[9] || ROCK_GRAV; b.perfect = d[10] === 1; b.mesh.scale.setScalar(b.r); launch(b, d[4], d[5], d[6]); } }
      else if (t === 'rk') { for (let i = 0; i + 3 < d.length; i += 4) for (const b of boulders) if (b.id === d[i] && !b.kicked) { b.tx = d[i + 1]; b.ty = d[i + 2]; b.tz = d[i + 3]; b.seen = clock; break; } }
      else if (t === 'crm') { const b = boulders.find((q) => q.id === d[0]); if (b) crumble(b, false); else crumbleFx(d[1], d[2], d[3]); }
      else if (t === 'sky') skyImpact(d[0], d[1], d[2], false);
      else if (t === 'stn') sentFx(d[0], d[1], d[2]);
      else if (t === 'shr') shardFx(d[0], d[1], d[2], d[3], d[4], false);
      else if (t === 'qk') startQuake(d[0], d[1], d[2], d[3]);
      else if (t === 'shat') { const b = boulders.find((q) => q.id === d[0]); if (b) { b.x = d[1]; b.y = d[2]; b.z = d[3]; shatter(b, false); } }
      else if (t === 'slam') { for (let i = 0; i < 14; i++) { const dd = 1.5 + (i / 14) * 9; const sx = d[0] + d[3] * dd + (Math.random() - 0.5) * dd * 0.6, sz = d[2] + d[4] * dd + (Math.random() - 0.5) * dd * 0.6; slab(sx, c.groundY(sx, sz), sz, 1.2 + Math.random(), 1, d[4] * 0.6, -d[3] * 0.6, 1.4); } }
    },
    tickRemote(dt) { tickSlabs(dt); tickRunners(dt); tickBoulders(dt); tickQuakes(dt); },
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
