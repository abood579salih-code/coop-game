import * as THREE from 'three/webgpu';
import { Foe } from './level';

/**
 * Loot that pops out of defeated enemies. The host rolls the drops and tells everyone; each player then
 * gets their own copy of every drop and collects it locally, so nobody fights over loot.
 *
 * Drawn as glowing crystals (one instanced mesh for the cores, one for the soft additive halos), pooled:
 * nothing is allocated while playing.
 */

export enum Drop { Health = 0, Ult = 1, Ember = 2, Shard = 3 }

export const DROP_NAME: Record<Drop, string> = { [Drop.Health]: '+18 HEALTH', [Drop.Ult]: '+15% ULTIMATE', [Drop.Ember]: 'EMBER +3% DAMAGE', [Drop.Shard]: 'SHARDSTONE' };
export const DROP_CSS: Record<Drop, string> = { [Drop.Health]: '#7dff8a', [Drop.Ult]: '#7fd8ff', [Drop.Ember]: '#ffb347', [Drop.Shard]: '#e7a6ff' };
/** HDR colours (values above 1 bloom). */
const CORE: Record<Drop, [number, number, number]> = { [Drop.Health]: [0.6, 3.2, 0.9], [Drop.Ult]: [0.7, 2.2, 3.6], [Drop.Ember]: [3.6, 1.6, 0.35], [Drop.Shard]: [2.6, 1.0, 3.8] };
const SIZE: Record<Drop, number> = { [Drop.Health]: 0.27, [Drop.Ult]: 0.27, [Drop.Ember]: 0.25, [Drop.Shard]: 0.4 };

/** Normal enemies: 12% chance of ultimate charge or an ember, never health. Elites (brutes) always drop. */
export const DROP_CHANCE = 0.12;
/** Elites: chance that their first drop is a Shardstone (a new ability pick). The boss always drops one. */
export const SHARD_CHANCE = 0.1;

/**
 * Host: what a defeated foe drops. Returns a flat list [type, type, ...].
 * Health only comes from elites and the boss (healing is scarce on purpose); Shardstones only from them too.
 */
export function rollDrops(type: Foe): Drop[] {
  if (type === Foe.Boss) return [Drop.Shard, Drop.Ember, Drop.Ember, Drop.Health, Drop.Ult];
  if (type === Foe.Pylon) return []; // boss pylons are part of the fight, not loot
  if (type === Foe.Brute || type === Foe.Bulwark || type === Foe.Shellback) {
    const elite = (): Drop => { const r = Math.random(); return r < 0.35 ? Drop.Health : r < 0.7 ? Drop.Ult : Drop.Ember; };
    const first = Math.random() < SHARD_CHANCE ? Drop.Shard : elite();
    return Math.random() < 0.4 ? [first, elite()] : [first];
  }
  return Math.random() < DROP_CHANCE ? [Math.random() < 0.55 ? Drop.Ult : Drop.Ember] : [];
}

interface Item { type: Drop; x: number; y: number; z: number; vx: number; vy: number; vz: number; age: number; settled: boolean; spin: number; alive: boolean }

const MAX = 64;
const LIFE = 40;
const MAGNET = 4;
const _m = new THREE.Matrix4();
const _q = new THREE.Quaternion();
const _p = new THREE.Vector3();
const _s = new THREE.Vector3();
const _e = new THREE.Euler();
const _c = new THREE.Color();

export class Drops {
  private items: Item[] = [];
  private core: THREE.InstancedMesh;
  private halo: THREE.InstancedMesh;
  private t = 0;
  /** Ground height (set by the game). */
  ground: (x: number, z: number) => number = () => 0;
  /** Called when I collect one. */
  onPick: (type: Drop, x: number, y: number, z: number) => void = () => {};

  constructor(scene: THREE.Scene) {
    for (let i = 0; i < MAX; i++) this.items.push({ type: Drop.Health, x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, age: 0, settled: false, spin: 0, alive: false });
    const geo = new THREE.OctahedronGeometry(1, 0);
    geo.scale(0.75, 1.5, 0.75);
    const coreMat = new THREE.MeshBasicNodeMaterial({ color: 0xffffff });
    this.core = new THREE.InstancedMesh(geo, coreMat, MAX);
    const haloMat = new THREE.MeshBasicNodeMaterial({ color: 0xffffff, transparent: true, opacity: 0.13, depthWrite: false, blending: THREE.AdditiveBlending });
    this.halo = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(1, 2), haloMat, MAX);
    for (const im of [this.core, this.halo]) {
      im.count = 0; im.frustumCulled = false;
      for (let i = 0; i < MAX; i++) im.setColorAt(i, _c.setRGB(1, 1, 1));
      scene.add(im);
    }
  }

  get count(): number { let n = 0; for (const it of this.items) if (it.alive) n++; return n; }

  /** A drop pops out of (x, y, z) with a little arc. */
  spawn(type: Drop, x: number, y: number, z: number): void {
    let it = this.items.find((q) => !q.alive);
    if (!it) { it = this.items[0]; for (const q of this.items) if (q.age > it.age) it = q; } // replace the oldest
    const a = Math.random() * Math.PI * 2, sp = 1 + Math.random() * 1.4;
    it.type = type; it.x = x; it.y = y + 0.6; it.z = z;
    it.vx = Math.cos(a) * sp; it.vz = Math.sin(a) * sp; it.vy = 6 + Math.random() * 2.5;
    it.age = 0; it.settled = false; it.spin = Math.random() * 6; it.alive = true;
  }

  clear(): void { for (const it of this.items) it.alive = false; }

  /** Move, magnetize toward me (px, py, pz = my feet), collect, and draw. `canPick` false while I'm down. */
  update(dt: number, px: number, py: number, pz: number, canPick: boolean): void {
    this.t += dt;
    let n = 0;
    for (const it of this.items) {
      if (!it.alive) continue;
      it.age += dt;
      if (it.age > LIFE) { it.alive = false; continue; }
      const dx = px - it.x, dy = py + 1 - it.y, dz = pz - it.z, d = Math.hypot(dx, dy, dz);
      if (canPick && it.age > 0.45 && d < MAGNET) {
        // magnet: pulled in faster and faster the closer it gets
        const pull = 10 + (MAGNET - d) * 9;
        it.vx += (dx / d) * pull * dt * 6 - it.vx * dt * 4; it.vy += (dy / d) * pull * dt * 6 - it.vy * dt * 4; it.vz += (dz / d) * pull * dt * 6 - it.vz * dt * 4;
        it.settled = false;
        it.x += it.vx * dt; it.y += it.vy * dt; it.z += it.vz * dt;
        if (d < 0.8) { it.alive = false; this.onPick(it.type, it.x, it.y, it.z); continue; }
      } else if (!it.settled) {
        it.vy -= 18 * dt;
        it.x += it.vx * dt; it.y += it.vy * dt; it.z += it.vz * dt;
        const g = this.ground(it.x, it.z);
        if (g < -50) { it.vx = -it.vx * 0.5; it.vz = -it.vz * 0.5; it.x += it.vx * dt * 2; it.z += it.vz * dt * 2; }
        else if (it.y < g + 0.75 && it.vy < 0) {
          it.y = g + 0.75;
          if (it.vy < -3) { it.vy *= -0.35; it.vx *= 0.5; it.vz *= 0.5; } else { it.vy = 0; it.vx = 0; it.vz = 0; it.settled = true; }
        }
      }
      // bob and spin once resting; blink in the last seconds
      const bob = it.settled ? Math.sin(this.t * 3 + it.spin) * 0.12 : 0;
      const blink = LIFE - it.age < 5 && Math.sin(it.age * 18) < 0 ? 0.35 : 1;
      const pop = Math.min(1, it.age * 4);
      const s = SIZE[it.type] * pop * blink;
      _q.setFromEuler(_e.set(0, this.t * 2 + it.spin, 0));
      _p.set(it.x, it.y + bob, it.z);
      this.core.setMatrixAt(n, _m.compose(_p, _q, _s.setScalar(s)));
      const pulse = 1 + Math.sin(this.t * 5 + it.spin) * 0.12;
      this.halo.setMatrixAt(n, _m.compose(_p, _q, _s.setScalar(s * 2.1 * pulse)));
      const c = CORE[it.type];
      this.core.setColorAt(n, _c.setRGB(c[0], c[1], c[2]));
      this.halo.setColorAt(n, _c.setRGB(c[0] * 0.5, c[1] * 0.5, c[2] * 0.5));
      n++;
    }
    this.flush(this.core, n); this.flush(this.halo, n);
  }

  private flush(im: THREE.InstancedMesh, n: number): void {
    im.count = n;
    im.instanceMatrix.needsUpdate = true;
    if (im.instanceColor) im.instanceColor.needsUpdate = true;
  }

  /** One resting crystal far below the world, so its shaders compile during the warm-up frames. */
  warm(): void {
    this.spawn(Drop.Shard, 5000, -500, 5000);
    const it = this.items.find((q) => q.alive && q.x === 5000)!;
    it.settled = true; it.age = LIFE - 2;
  }
}
