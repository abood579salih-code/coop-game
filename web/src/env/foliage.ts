import * as THREE from 'three/webgpu';
import { seeThrough } from '../game/materials';
import { attribute, clamp, color, cos, mix, mx_noise_float, normalViewGeometry, positionLocal, positionWorld, sin, smoothstep, time, varying, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { ISLANDS, POOLS, groundAt, noise2, regionAt } from '../game/level';
import { FALLS, X0, X1, Z0, Z1, allOpen, nearArch, beachSide, grassColor, heightAt, pathDist, smoothstep01 } from './shared';
import type { N } from './shared';

/**
 * Trees, bushes, grass and flowers. Canopies use "fluffy" normals (bent out from the canopy centre)
 * so each tree reads as one soft painted mass with a warm lit side and a cool shaded side; grass
 * takes its root colour from the same meadow function as the ground and lightens toward the tips.
 */

/** Adds a float attribute filled by fn(x, y, z). */
function addAttr(g: THREE.BufferGeometry, name: string, fn: (x: number, y: number, z: number) => number): void {
  const p = g.attributes.position;
  const a = new Float32Array(p.count);
  for (let i = 0; i < p.count; i++) a[i] = fn(p.getX(i), p.getY(i), p.getZ(i));
  g.setAttribute(name, new THREE.BufferAttribute(a, 1));
}

/** Bends normals away from a centre so a cluster of blobs shades like one soft volume. */
function fluffNormals(g: THREE.BufferGeometry, cx: number, cy: number, cz: number, k: number, sy = 1): void {
  const p = g.attributes.position, n = g.attributes.normal;
  const v = new THREE.Vector3(), w = new THREE.Vector3();
  for (let i = 0; i < p.count; i++) {
    v.set(p.getX(i) - cx, (p.getY(i) - cy) * sy, p.getZ(i) - cz).normalize();
    w.fromBufferAttribute(n, i).lerp(v, k).normalize();
    n.setXYZ(i, w.x, w.y, w.z);
  }
}

function deform(g: THREE.BufferGeometry, amt: number, seed: number): void {
  const p = g.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    const n = noise2(x * 1.3 + seed, z * 1.3 + y * 0.9) * amt;
    p.setXYZ(i, x * (1 + n), y * (1 + n * 0.6), z * (1 + n));
  }
}

function broadleafCanopy(seed: number): THREE.BufferGeometry {
  const blobs: [number, number, number, number][] = [[0, 3.9, 0, 1.75], [1.15, 3.35, 0.35, 1.25], [-1.05, 3.45, -0.45, 1.3], [0.2, 3.3, -1.15, 1.15], [-0.35, 3.4, 1.1, 1.15], [0.25, 4.9, 0.15, 1.15]];
  const parts = blobs.map(([x, y, z, r], i) => {
    const g = new THREE.IcosahedronGeometry(r, 1);
    deform(g, 0.14, seed + i * 3.7);
    g.translate(x, y, z);
    return g;
  });
  const g = mergeGeometries(parts);
  g.computeVertexNormals();
  fluffNormals(g, 0, 3.6, 0, 0.75, 1.15);
  addAttr(g, 'ch', (_x, y) => smoothstep01((y - 2.2) / 3.6));
  addAttr(g, 'ao', (x, y, z) => 0.62 + 0.38 * smoothstep01((y - 2.2) / 2.6) * (0.8 + 0.2 * smoothstep01(Math.hypot(x, z) / 2)));
  addAttr(g, 'sw', (_x, y) => smoothstep01((y - 2) / 3.5));
  return g;
}

function conifer(seed: number): THREE.BufferGeometry {
  const tiers: THREE.BufferGeometry[] = [];
  const n = 4;
  for (let k = 0; k < n; k++) {
    const r = 1.9 - k * 0.38, h = 2.4 - k * 0.25;
    const g = new THREE.ConeGeometry(r, h, 9, 2);
    deform(g, 0.1, seed + k);
    g.translate(0, 2.2 + k * 1.25 + h / 2, 0);
    tiers.push(g);
  }
  const g = mergeGeometries(tiers);
  g.computeVertexNormals();
  fluffNormals(g, 0, 3.8, 0, 0.45, 0.6);
  addAttr(g, 'ch', (_x, y) => smoothstep01((y - 2.2) / 5.5));
  addAttr(g, 'ao', (x, y, z) => 0.55 + 0.45 * Math.min(1, Math.hypot(x, z) / (2.2 - (y - 2.2) * 0.3)));
  addAttr(g, 'sw', (_x, y) => smoothstep01((y - 2) / 5));
  return g;
}

function trunkGeo(tall: number): THREE.BufferGeometry {
  const t = new THREE.CylinderGeometry(0.16, 0.36, tall, 7, 4);
  t.translate(0, tall / 2, 0);
  // root flare and a gentle lean
  const p = t.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const y = p.getY(i), f = 1 + 0.9 * Math.max(0, 1 - y / 0.7) ** 2;
    p.setXYZ(i, p.getX(i) * f + y * y * 0.02, y, p.getZ(i) * f);
  }
  const parts: THREE.BufferGeometry[] = [t];
  for (const [a, h] of [[0.6, 2.2], [2.7, 2.5], [4.4, 2.0]]) {
    const b = new THREE.CylinderGeometry(0.06, 0.12, 1.4, 5);
    b.translate(0, 0.7, 0);
    b.rotateZ(0.85);
    b.rotateY(a);
    b.translate(0, h, 0);
    parts.push(b);
  }
  const g = mergeGeometries(parts.map((q) => q.toNonIndexed()));
  g.computeVertexNormals();
  addAttr(g, 'ao', (_x, y) => 0.6 + 0.4 * smoothstep01(y / 1.5));
  return g;
}

function leafMaterial(dark: number, light: number, sun: number): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.82, metalness: 0 });
  const ch = attribute('ch', 'float');
  const n = mx_noise_float(positionWorld.mul(0.9)).mul(0.5).add(0.5);
  const clumps = smoothstep(0.45, 0.6, mx_noise_float(positionWorld.mul(0.35)).mul(0.5).add(0.5));
  const albedo = mix(color(dark), mix(color(light), color(sun), clumps.mul(0.5)), clamp(ch.mul(0.85).add(n.mul(0.3)).sub(0.12), 0.0, 1.0));
  m.colorNode = albedo.mul(attribute('ao', 'float'));
  m.emissiveNode = albedo.mul(0.07);
  const sw = attribute('sw', 'float');
  const ph = positionLocal.x.mul(0.21).add(positionLocal.z.mul(0.17));
  m.positionNode = positionLocal.add(vec3(sin(time.mul(1.25).add(ph)), sin(time.mul(1.9).add(ph.mul(1.7))).mul(0.3), cos(time.mul(1.05).add(ph))).mul(sw.mul(0.09)));
  return seeThrough(m);
}

function barkMaterial(): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.9 });
  const streak = mx_noise_float(vec3(positionWorld.x.mul(6), positionWorld.y.mul(0.8), positionWorld.z.mul(6))).mul(0.5).add(0.5);
  m.colorNode = mix(color(0x5a3a2a), color(0x8f6446), streak).mul(attribute('ao', 'float'));
  return seeThrough(m);
}

const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), P = new THREE.Vector3(), E = new THREE.Euler();

export function buildTrees(scene: THREE.Scene, rnd: () => number): { canopy: THREE.BufferGeometry; leaf: THREE.Material; bark: THREE.Material; trunk: THREE.BufferGeometry } {
  const leafGreen = leafMaterial(0x24633a, 0x7fc44d, 0xc6dd5e);
  const leafPine = leafMaterial(0x164b45, 0x4f9a5a, 0x86b85a);
  const leafBloom = leafMaterial(0xb2506e, 0xffb3c4, 0xffe0d0);
  const leafGold = leafMaterial(0xb0582a, 0xf2a43a, 0xffd36a);
  const bark = barkMaterial();
  const canopy = broadleafCanopy(1.3), pine = conifer(4.2), trunk = trunkGeo(3.6), pineTrunk = trunkGeo(3.0);

  const lists: Record<string, THREE.Matrix4[]> = { green: [], pine: [], bloom: [], gold: [], trunkB: [], trunkP: [], bush: [] };
  let tries = 0, n = 0;
  while (n < 210 && tries++ < 40000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    if (r.d < 3 || r.d > 46 || beachSide(x, z) > 0.2 || nearArch(x, z, 9)) continue;
    const fx = x - FALLS.x, fz = z - FALLS.z;
    if (Math.abs(fx * FALLS.px + fz * FALLS.pz) < 4 && fx * FALLS.dx + fz * FALLS.dz < 22) continue;
    // clusters: thin out where a low-frequency noise says "clearing"
    if (noise2(x * 0.05 + 9, z * 0.05) < -0.25 && rnd() < 0.7) continue;
    const y = Math.min(heightAt(x, z), heightAt(x + 0.6, z), heightAt(x - 0.6, z), heightAt(x, z + 0.6), heightAt(x, z - 0.6));
    const high = y > 15 || z < -170;
    const s = 0.85 + rnd() * 0.75;
    Q.setFromEuler(E.set((rnd() - 0.5) * 0.08, rnd() * 6.28, (rnd() - 0.5) * 0.08));
    M.compose(P.set(x, y - 0.25, z), Q, S.set(s, s * (0.9 + rnd() * 0.35), s));
    const isPine = high ? rnd() < 0.75 : rnd() < 0.18;
    if (isPine) { lists.pine.push(M.clone()); lists.trunkP.push(M.clone()); }
    else {
      const accent = rnd();
      const zone = (z < -70 && z > -165) ? 0.22 : 0.06;
      (accent < zone * 0.5 ? lists.bloom : accent < zone ? lists.gold : lists.green).push(M.clone());
      lists.trunkB.push(M.clone());
    }
    n++;
  }
  // Bushes: low canopy clumps along the foot of the walls, softening the ground-to-cliff seam.
  tries = 0;
  while (lists.bush.length < 120 && tries++ < 30000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    if (r.d < 0.6 || r.d > 4.5 || beachSide(x, z) > 0.3 || nearArch(x, z)) continue;
    const s = 0.35 + rnd() * 0.3;
    Q.setFromEuler(E.set(0, rnd() * 6.28, 0));
    const by = Math.min(heightAt(x, z), heightAt(x + 1, z), heightAt(x - 1, z), heightAt(x, z + 1), heightAt(x, z - 1));
    M.compose(P.set(x, by - 2.7 * s, z), Q, S.set(s * 1.3, s * 0.9, s * 1.3));
    lists.bush.push(M.clone());
  }
  const add = (geo: THREE.BufferGeometry, mat: THREE.Material, list: THREE.Matrix4[], cast = true) => {
    if (!list.length) return;
    const im = new THREE.InstancedMesh(geo, mat, list.length);
    list.forEach((m, i) => im.setMatrixAt(i, m));
    im.castShadow = cast; im.receiveShadow = true;
    im.computeBoundingSphere();
    scene.add(im);
  };
  add(canopy, leafGreen, lists.green);
  add(canopy, leafBloom, lists.bloom);
  add(canopy, leafGold, lists.gold);
  add(canopy, leafGreen, lists.bush);
  add(pine, leafPine, lists.pine);
  add(trunk, bark, lists.trunkB);
  add(pineTrunk, bark, lists.trunkP);
  return { canopy, leaf: leafGreen, bark, trunk };
}

/** Grass tufts merged into per-area chunks (frustum culled), plus flower heads. */
/** Grass and flowers; `setDensity(0..1)` thins them evenly (the Detail setting) without rebuilding anything. */
export function buildGrass(scene: THREE.Scene, rnd: () => number): { setDensity: (f: number) => void } {
  const g = buildGrassSteps(scene, rnd);
  let r = g.next();
  while (!r.done) r = g.next();
  return r.value;
}

/** The same build as steps: each `yield` is a safe place to give the main thread back (startup keeps animating). */
export function* buildGrassSteps(scene: THREE.Scene, rnd: () => number): Generator<void, { setDensity: (f: number) => void }, void> {
  const mat = new THREE.MeshStandardNodeMaterial({ side: THREE.DoubleSide, roughness: 0.9, metalness: 0 });
  const t = attribute('bt', 'float');
  const wp = positionWorld;
  const base: N = varying(grassColor(wp)); // per vertex: cheap, and blades are tiny
  const root = base.mul(0.62);
  const tip = base.mul(1.22).add(vec3(0.07, 0.06, 0.0));
  mat.colorNode = mix(root, tip, t.pow(0.8));
  const gust = mx_noise_float(vec3(positionLocal.x.mul(0.04).sub(time.mul(0.35)), 0.0, positionLocal.z.mul(0.04).sub(time.mul(0.2)))).mul(0.5).add(0.5);
  const wave = sin(time.mul(2.2).add(positionLocal.x.mul(0.5)).add(positionLocal.z.mul(0.3)));
  const bend = wave.mul(0.35).add(gust.mul(1.1)).mul(t.mul(t)).mul(0.16);
  mat.positionNode = positionLocal.add(vec3(bend, bend.abs().mul(-0.3), bend.mul(0.55)));
  mat.normalNode = normalViewGeometry; // blades shade like the ground under them (no dark back faces)

  const chunks = new Map<string, { pos: number[]; bt: number[] }>();
  const bladeVerts = (x: number, y: number, z: number, h: number, w: number, yaw: number, lean: number, out: { pos: number[]; bt: number[] }) => {
    const cx = Math.cos(yaw), sz = Math.sin(yaw);
    const fx = -sz, fz = cx; // lean direction
    const pts: [number, number, number][] = [];
    const rows = [0, 0.4, 0.75];
    for (const r of rows) {
      const ww = w * (1 - r * 0.75), off = lean * r * r * h;
      pts.push([x - cx * ww + fx * off, y + r * h, z - sz * ww + fz * off]);
      pts.push([x + cx * ww + fx * off, y + r * h, z + sz * ww + fz * off]);
    }
    pts.push([x + fx * lean * h, y + h, z + fz * lean * h]);
    const tri = (a: number, b: number, c: number) => {
      for (const k of [a, b, c]) { out.pos.push(...pts[k]); out.bt.push(k === 6 ? 1 : rows[k >> 1]); }
    };
    tri(0, 1, 3); tri(0, 3, 2); tri(2, 3, 5); tri(2, 5, 4); tri(4, 5, 6);
  };
  const flowers: THREE.Matrix4[] = [], fcol: THREE.Color[] = [];
  const palette = [0xfff4d6, 0xffd34d, 0xff8fb0, 0x9fb8ff, 0xffffff, 0xff9a4d];
  let placed = 0, tries = 0;
  const TARGET = 9500;
  while (placed < TARGET && tries++ < TARGET * 6) {
    if (tries % 2500 === 0) yield;
    const isl = ISLANDS[Math.floor(rnd() * ISLANDS.length)];
    const a = rnd() * Math.PI * 2, d = Math.sqrt(rnd()) * (isl.r + 9);
    const x = isl.x + Math.cos(a) * d, z = isl.z + Math.sin(a) * d;
    const r = regionAt(x, z, allOpen);
    if (r.d > 1.8) continue;
    const gy = r.d <= 0 ? groundAt(x, z, allOpen) : heightAt(x, z);
    if (gy === null || beachSide(x, z) > 0.25) continue;
    if (POOLS.some((p) => (x - p.x) ** 2 + (z - p.z) ** 2 < (p.r + 0.45) ** 2)) continue;
    const pd = pathDist(x, z);
    if (pd < 0.4 && rnd() < smoothstep01((0.4 - pd) / 1.2) * 0.95) continue;
    if (r.d > 0 && heightAt(x, z) - r.y > 1.2) continue;
    const key = `${Math.floor(x / 36)},${Math.floor(z / 36)}`;
    let c = chunks.get(key);
    if (!c) { c = { pos: [], bt: [] }; chunks.set(key, c); }
    const dens = 0.75 + 0.25 * noise2(x * 0.2, z * 0.2);
    const blades = 4;
    const H = (0.35 + rnd() * 0.35) * (0.7 + dens * 0.5) * (pd < 1 ? 0.7 : 1);
    for (let k = 0; k < blades; k++) {
      const ox = (rnd() - 0.5) * 0.35, oz = (rnd() - 0.5) * 0.35;
      bladeVerts(x + ox, gy - 0.02, z + oz, H * (0.7 + rnd() * 0.5), 0.05 + rnd() * 0.02, rnd() * Math.PI, (rnd() - 0.3) * 0.45, c);
    }
    if (rnd() < 0.05) {
      // small flower cluster
      const col = new THREE.Color(palette[Math.floor(rnd() * palette.length)]);
      for (let k = 0; k < 3 + Math.floor(rnd() * 4); k++) {
        const fx = x + (rnd() - 0.5) * 1.2, fz = z + (rnd() - 0.5) * 1.2;
        const s = 0.06 + rnd() * 0.04;
        M.compose(P.set(fx, gy + H * (0.75 + rnd() * 0.4), fz), Q.identity(), S.set(s, s * 0.6, s));
        flowers.push(M.clone()); fcol.push(col.clone().multiplyScalar(0.85 + rnd() * 0.3));
      }
    }
    placed++;
  }
  const meshes: { g: THREE.BufferGeometry; verts: number }[] = [];
  for (const c of chunks.values()) {
    const g = new THREE.BufferGeometry();
    meshes.push({ g, verts: c.pos.length / 3 });
    g.setAttribute('position', new THREE.Float32BufferAttribute(c.pos, 3));
    const nrm = new Float32Array(c.pos.length);
    for (let i = 1; i < nrm.length; i += 3) nrm[i] = 1;
    g.setAttribute('normal', new THREE.BufferAttribute(nrm, 3));
    g.setAttribute('bt', new THREE.Float32BufferAttribute(c.bt, 1));
    g.computeBoundingSphere();
    if (g.boundingSphere) g.boundingSphere.radius += 1;
    const mesh = new THREE.Mesh(g, mat);
    mesh.receiveShadow = true;
    scene.add(mesh);
  }
  // flower heads
  const fmat = new THREE.MeshStandardNodeMaterial({ roughness: 0.6 });
  fmat.colorNode = vec3(1, 1, 1);
  fmat.emissiveNode = vec3(0.12, 0.1, 0.08);
  const fl = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(1, 0), fmat, flowers.length);
  flowers.forEach((m, i) => { fl.setMatrixAt(i, m); fl.setColorAt(i, fcol[i]); });
  fl.computeBoundingSphere();
  scene.add(fl);
  // Tufts were placed in random order, so drawing only the first part of each chunk thins the meadow evenly.
  const TUFT = 4 * 15; // vertices per tuft (4 blades x 5 triangles)
  return {
    setDensity(f) {
      f = Math.max(0, Math.min(1, f));
      for (const m of meshes) m.g.setDrawRange(0, f >= 1 ? Infinity : Math.floor((m.verts / TUFT) * f) * TUFT);
      fl.count = Math.floor(flowers.length * f);
    },
  };
}
