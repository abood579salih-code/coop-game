import * as THREE from 'three/webgpu';
import {
  abs, attribute, cameraPosition, clamp, color, dot, exp, float, floor, fog, fract, max, mix, mx_fractal_noise_float, mx_noise_float,
  normalView, normalWorld, positionLocal, positionView, positionWorld, pow, sin, smoothstep, time, vec2, vec3,
} from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { BOSS_SPIRE, ISLANDS, PILLARS, POOLS, noise2, regionAt } from '../game/level';
import { seeThrough } from '../game/materials';
import { settings } from '../settings';
import { mulberry32 } from '../util';
import { buildGateMeshes } from '../env/rocks';
import { pathDist, propsFromInstances, rockGeometry, smoothstep01, type N } from '../env/shared';
import { addProp } from '../game/level';
import { poolWater } from '../env/water';
import type { LevelWorld } from '../world';

/**
 * Level 2 visuals: Rimefall Pass, a frozen mountain pass at sunset in the same hand-painted style as the valley.
 * A low orange sun rakes across blue snow and granite; the sky runs peach to violet; ice glows cyan.
 * Warm light on cool snow keeps every element readable (fire pops on blue, water reads against warm light).
 */

/** Toward the low sun: right of the route and ahead, just above the ridges. */
const SUN = new THREE.Vector3(0.7, 0.38, -0.6).normalize();
const sunNode = vec3(SUN.x, SUN.y, SUN.z);
const X0 = -115, X1 = 140, Z0 = -340, Z1 = 65; // grown with the areas (level.ts GROW)
const allOpen = (): boolean => true;

/** Visual ground height: walkable ground exact; outside it, benched granite walls that rise into peaks. */
export function heightAt(x: number, z: number): number {
  const r = regionAt(x, z, allOpen);
  if (r.d <= 0) return r.y;
  const cliffT = smoothstep01(r.d / 4);
  const ridge = 12 + noise2(x * 0.03, z * 0.03) * 8 + noise2(x * 0.1, z * 0.1) * 3;
  let c = cliffT * ridge + Math.max(0, r.d - 5) * 0.45 + smoothstep01((r.d - 12) / 30) * 26;
  const T = 4.2, k = c / T, f = k - Math.floor(k);
  const terr = (Math.floor(k) + smoothstep01((f - 0.5) / 0.5)) * T; // sharp granite benches
  c += (terr - c) * 0.6 * smoothstep01((r.d - 1.5) / 3);
  // a soft snowbank right at the foot of the walls
  c += Math.exp(-((r.d - 1.2) ** 2) / 1.2) * 0.5;
  return r.y + c;
}

// ---- palette -------------------------------------------------------------------------------

function snowColor(wp: N): N {
  const big = mx_fractal_noise_float(vec3(wp.x.mul(0.04), 0.0, wp.z.mul(0.04)), 2, 2.0, 0.5).mul(0.5).add(0.5);
  const fine = mx_noise_float(vec3(wp.x.mul(0.7), 1.3, wp.z.mul(0.7))).mul(0.5).add(0.5);
  let c = mix(color(0xe6e8fb), color(0xfbf6fa), smoothstep(0.3, 0.75, big));
  c = mix(c, color(0xcad6f6), smoothstep(0.62, 0.85, fine).mul(0.35)); // wind-carved blue hollows
  return c;
}

function graniteColor(wp: N, ny: N): N {
  const warp = mx_noise_float(vec3(wp.x.mul(0.05), wp.y.mul(0.02), wp.z.mul(0.05))).mul(1.4);
  const yy = wp.y.add(warp).mul(0.36);
  const layer = floor(yy), band = fract(yy);
  const pick = fract(sin(layer.mul(12.9898)).mul(43758.5453));
  const tones = mix(mix(color(0x4a5370), color(0x6c7796), smoothstep(0.0, 0.55, pick)), color(0x8f97b2), smoothstep(0.6, 1.0, pick));
  const crev = smoothstep(0.0, 0.14, band).mul(0.35).add(0.65);
  const fine = mx_noise_float(wp.mul(0.7)).mul(0.05);
  let c = tones.mul(crev).add(fine);
  c = mix(c, c.mul(1.1).add(vec3(0.04, 0.02, 0.0)), smoothstep(0.4, 0.9, ny));
  return c;
}

/** Glints in fresh snow that twinkle as the camera moves (cheap: noise keyed to the eye position). */
function sparkle(wp: N): N {
  const s = mx_noise_float(wp.mul(7.0).add(cameraPosition.mul(0.35)));
  return smoothstep(0.78, 0.9, s);
}

/** Glowing ice: pale cyan with a deep blue heart, bright rim, slow light veins. For crystals and columns. */
function iceMaterial(heightScale = 1): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.18, metalness: 0, flatShading: true });
  const fres = pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), 2.0);
  const h = positionLocal.y.mul(heightScale);
  const veins = smoothstep(0.85, 1.0, sin(positionWorld.y.mul(2.2).add(positionWorld.x.mul(0.8)).add(time.mul(0.6))).mul(0.5).add(0.5));
  m.colorNode = mix(color(0x6fb6e8), color(0xd8f3ff), fres.add(smoothstep(0.0, 1.0, h).mul(0.3)).min(1));
  m.emissiveNode = vec3(0.2, 0.75, 1.3).mul(fres.mul(0.7).add(veins.mul(0.35)).add(0.12));
  return seeThrough(m);
}

/** Granite boulders and slabs with snow settled on every upward face. */
function rockMat(): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.9, metalness: 0 });
  const wp = positionWorld, ny = normalWorld.y;
  const n = mx_noise_float(wp.mul(0.9));
  const snow = smoothstep(0.5, 0.72, ny.add(n.mul(0.25)));
  const c = mix(graniteColor(wp, ny), snowColor(wp), snow);
  m.colorNode = clamp(c.mul(attribute('ao', 'float')), 0.0, 1.6);
  m.emissiveNode = vec3(1.4, 1.3, 1.1).mul(sparkle(wp).mul(snow).mul(0.35));
  return seeThrough(m);
}

// ---- pieces ----------------------------------------------------------------------------------

function buildSky(scene: THREE.Scene): THREE.Mesh {
  const mat = new THREE.MeshBasicNodeMaterial({ side: THREE.BackSide, depthWrite: false, fog: false });
  const dir = positionLocal.normalize();
  const h = dir.y;
  const sd = max(dot(dir, sunNode), 0.0);
  const toward = pow(max(dot(dir.xz.normalize(), vec2(SUN.x, SUN.z).normalize()), 0.0), 2.0); // sunward half of the sky
  let sky = mix(color(0xffb08a), color(0xf59ab3), smoothstep(-0.02, 0.1, h));
  sky = mix(sky, color(0xa58ad6), smoothstep(0.08, 0.32, h));
  sky = mix(sky, color(0x34478f), smoothstep(0.3, 0.95, h));
  // the far side of the sky (away from the sun) is cooler and darker: dusk creeping in
  sky = mix(sky, sky.mul(vec3(0.72, 0.74, 0.95)), float(1).sub(toward).mul(0.45));
  sky = sky.add(vec3(1.0, 0.55, 0.25).mul(pow(sd, 5.0).mul(0.6)));
  sky = sky.add(vec3(1.0, 0.75, 0.45).mul(pow(sd, 60.0)));

  // cel-shaded clouds: hot orange edges toward the sun, lavender undersides
  const hy = h.max(0.0).add(0.08);
  const p = dir.xz.div(hy).mul(0.5).add(vec2(time.mul(0.004), time.mul(0.002)));
  const n = mx_fractal_noise_float(vec3(p.x, p.y, 1.0), 4, 2.0, 0.5).mul(0.5).add(0.5);
  const sv = vec2(SUN.x, SUN.z).normalize().mul(0.06);
  const n2 = mx_fractal_noise_float(vec3(p.x.add(sv.x), p.y.add(sv.y), 1.0), 4, 2.0, 0.5).mul(0.5).add(0.5);
  const streak = mx_fractal_noise_float(vec3(p.x.mul(0.18), p.y.mul(0.9), 4.0), 2, 2.0, 0.5).mul(0.5).add(0.5); // long stratus
  const dens = n.mul(0.7).add(streak.mul(0.5)).sub(0.1);
  const mask = smoothstep(0.5, 0.56, dens).mul(smoothstep(0.0, 0.1, h));
  const lit = smoothstep(-0.02, 0.03, n2.sub(n).negate());
  let cloud = mix(color(0x8a7bb8), color(0xffc59a), lit.mul(0.8).mul(toward.mul(0.6).add(0.4)));
  cloud = cloud.add(vec3(1.2, 0.55, 0.25).mul(pow(sd, 8.0).mul(0.8)));
  sky = mix(sky, cloud, mask.mul(0.92));
  // sun disc, big and soft, low over the peaks
  sky = sky.add(vec3(7.0, 4.2, 2.2).mul(smoothstep(0.9988, 0.9993, sd)));
  mat.colorNode = sky;
  const mesh = new THREE.Mesh(new THREE.SphereGeometry(950, 48, 24), mat);
  mesh.renderOrder = -1; mesh.frustumCulled = false;
  mesh.userData.sky = true; // baked on lower graphics presets (src/render/skybake.ts)
  scene.add(mesh);

  // haze: lavender in shadow, peach toward the sun, thicker low down (valley mist)
  const toFrag = positionWorld.sub(cameraPosition);
  const dist = toFrag.length();
  const vdir = toFrag.div(dist.max(0.001));
  const fogCol = mix(color(0xb9b0dc), color(0xffc6a6), pow(max(dot(vdir, sunNode), 0.0), 2.5).mul(0.85));
  const heightFall = exp(positionWorld.y.max(0.0).mul(-0.02));
  const f = float(1).sub(exp(dist.sub(35.0).max(0.0).mul(-0.0048))).mul(heightFall.mul(0.5).add(0.5));
  scene.fogNode = fog(fogCol, clamp(f, 0.0, 0.93));
  return mesh;
}

function buildLights(scene: THREE.Scene): { update: (focus: THREE.Vector3) => void; setShadowSize: (n: number) => void } {
  const hemi = new THREE.HemisphereLight(0x9aaaf0, 0xd6c0cc, 1.15); // blue sky, snow bounce
  scene.add(hemi);
  const sun = new THREE.DirectionalLight(0xffb27c, 4.3);
  sun.name = 'sun';
  sun.castShadow = settings.shadows;
  sun.shadow.mapSize.set(2048, 2048);
  const R = 38, sc = sun.shadow.camera;
  sc.left = sc.bottom = -R; sc.right = sc.top = R; sc.near = 1; sc.far = 300;
  sun.shadow.bias = -0.0005; sun.shadow.normalBias = 0.05; sun.shadow.radius = 2.5;
  scene.add(sun, sun.target);
  const rim = new THREE.DirectionalLight(0x8fa8ff, 0.9);
  rim.position.set(-SUN.x, 0.4, -SUN.z).multiplyScalar(100);
  rim.userData.noShadow = true;
  scene.add(rim);
  let texel = (2 * R) / 2048;
  const lz = SUN.clone(), lx = new THREE.Vector3().crossVectors(new THREE.Vector3(0, 1, 0), lz).normalize(), ly = new THREE.Vector3().crossVectors(lz, lx);
  const c = new THREE.Vector3();
  return {
    update(focus) {
      const u = focus.dot(lx), v = focus.dot(ly);
      c.copy(focus).addScaledVector(lx, Math.round(u / texel) * texel - u).addScaledVector(ly, Math.round(v / texel) * texel - v);
      sun.target.position.copy(c);
      sun.position.copy(c).addScaledVector(lz, 140);
    },
    setShadowSize(n) { if (sun.shadow.mapSize.x !== n) { sun.shadow.mapSize.set(n, n); texel = (2 * R) / n; } },
  };
}

function buildTerrain(scene: THREE.Scene): void {
  const STEP = 1.1;
  const nx = Math.round((X1 - X0) / STEP), nz = Math.round((Z1 - Z0) / STEP);
  const geo = new THREE.PlaneGeometry(X1 - X0, Z1 - Z0, nx, nz);
  geo.rotateX(-Math.PI / 2);
  geo.translate((X0 + X1) / 2, 0, (Z0 + Z1) / 2);
  geo.deleteAttribute('uv');
  const p = geo.attributes.position;
  const H = new Float32Array(p.count);
  for (let i = 0; i < p.count; i++) { H[i] = heightAt(p.getX(i), p.getZ(i)); p.setY(i, H[i]); }
  geo.computeVertexNormals();
  // masks: x = wall, y = lake ice, z = trodden path, w = ambient occlusion
  const mask = new Float32Array(p.count * 4);
  const W = nx + 1;
  const lake = ISLANDS[1];
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), z = p.getZ(i), y = H[i];
    const r = regionAt(x, z, allOpen);
    const wall = smoothstep01((r.d + 0.2) / 1.4);
    const ld = Math.hypot(x - lake.x, z - lake.z) / lake.r + noise2(x * 0.12, z * 0.12) * 0.12;
    const ice = r.d <= 0 ? 1 - smoothstep01((ld - 0.62) / 0.12) : 0;
    const path = r.d <= 1 ? smoothstep01(-pathDist(x, z) / 1.8) : 0;
    const ix = i % W, iz = Math.floor(i / W);
    let sum = 0, cnt = 0;
    for (const [ox, oz] of [[-3, 0], [3, 0], [0, -3], [0, 3], [-2, -2], [2, 2], [-2, 2], [2, -2]]) {
      const jx = ix + ox, jz = iz + oz;
      if (jx < 0 || jz < 0 || jx >= W || jz > nz) continue;
      sum += H[jz * W + jx]; cnt++;
    }
    let ao = 1 - THREE.MathUtils.clamp((cnt ? sum / cnt - y : 0) * 0.08, 0, 0.4);
    if (r.d <= 0) ao *= 1 - 0.15 * smoothstep01((r.d + 2.5) / 2.5);
    mask.set([wall, ice, path, ao], i * 4);
  }
  geo.setAttribute('mask', new THREE.BufferAttribute(mask, 4));

  const mat = new THREE.MeshStandardNodeMaterial({ metalness: 0 });
  const m = attribute('mask', 'vec4');
  const wp = positionWorld, ny = normalWorld.y;
  const nA = mx_noise_float(vec3(wp.x.mul(0.35), wp.y.mul(0.35), wp.z.mul(0.35)));
  const snow = snowColor(wp);
  // trodden path: packed blue-grey snow with darker scuffs and old footprints
  const prints = smoothstep(0.55, 0.7, mx_noise_float(vec3(wp.x.mul(2.4), 0.0, wp.z.mul(2.4))));
  const trod = mix(color(0xc3cce4), color(0xa7aec8), prints.mul(0.6));
  // lake ice: glassy cyan, darker deep patches, white crack web
  const deep = mx_fractal_noise_float(vec3(wp.x.mul(0.06), 2.0, wp.z.mul(0.06)), 2, 2.0, 0.5).mul(0.5).add(0.5);
  const crack = float(1).sub(smoothstep(0.0, 0.035, abs(mx_noise_float(vec3(wp.x.mul(0.32), 5.0, wp.z.mul(0.32))))));
  const crack2 = float(1).sub(smoothstep(0.0, 0.05, abs(mx_noise_float(vec3(wp.x.mul(0.9), 9.0, wp.z.mul(0.9)))))).mul(0.5);
  const iceC = mix(mix(color(0x8fd2f0), color(0x3d86c4), smoothstep(0.35, 0.75, deep)), color(0xf2fbff), crack.max(crack2));
  const rock = graniteColor(wp, ny);

  let c = snow;
  c = mix(c, trod, smoothstep(0.35, 0.65, m.z.add(nA.mul(0.22))));
  const iceAmt = smoothstep(0.4, 0.6, m.y.add(nA.mul(0.1)));
  c = mix(c, iceC, iceAmt);
  const rockAmt = m.x.mul(smoothstep(0.8, 0.62, ny.add(nA.mul(0.08))));
  c = mix(c, rock, rockAmt);
  mat.colorNode = clamp(c.mul(m.w), 0.0, 2.0);
  mat.roughnessNode = mix(float(0.9), float(0.12), iceAmt);
  const snowAmt = float(1).sub(rockAmt).mul(float(1).sub(iceAmt)).mul(float(1).sub(m.z.mul(0.7)));
  mat.emissiveNode = vec3(1.5, 1.4, 1.25).mul(sparkle(wp).mul(snowAmt).mul(0.5)).add(vec3(0.05, 0.16, 0.26).mul(iceAmt).mul(crack.add(0.4)));
  const terrain = new THREE.Mesh(geo, mat);
  terrain.receiveShadow = true; terrain.castShadow = true;
  scene.add(terrain);
}

const tq = new THREE.Quaternion(), te = new THREE.Euler(), tp = new THREE.Vector3(), ts = new THREE.Vector3(), tm = new THREE.Matrix4();

/** `solid` (a shrink factor, see propsFromInstances) makes the pieces block walking. */
function instanced(scene: THREE.Scene, geo: THREE.BufferGeometry, mat: THREE.Material, list: THREE.Matrix4[], shadow = true, solid = 0): void {
  if (!list.length) return;
  if (solid) propsFromInstances(geo, list, solid);
  const im = new THREE.InstancedMesh(geo, mat, list.length);
  list.forEach((m, i) => im.setMatrixAt(i, m));
  im.castShadow = shadow; im.receiveShadow = true;
  im.computeBoundingSphere();
  scene.add(im);
}

function buildRocks(scene: THREE.Scene, rnd: () => number): { geos: THREE.BufferGeometry[]; mat: THREE.Material } {
  const mat = rockMat();
  const slabGeos = [0, 1, 2].map(() => rockGeometry(rnd, { seg: 3, bevel: 0.16, taper: 0.1, lump: 0.22, flatTop: 0.5 }));
  const boulderGeos = [0, 1, 2].map(() => rockGeometry(rnd, { seg: 4, bevel: 0.35, taper: 0.35, lump: 0.3, flatTop: 0.45 }));
  const slabs: THREE.Matrix4[][] = [[], [], []], boulders: THREE.Matrix4[][] = [[], [], []];
  let tries = 0, n = 0;
  while (n < 170 && tries++ < 40000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    if (r.d < 1.8 || r.d > 24) continue;
    const y = heightAt(x, z);
    const gx = heightAt(x + 0.8, z) - heightAt(x - 0.8, z), gz = heightAt(x, z + 0.8) - heightAt(x, z - 0.8);
    if (Math.hypot(gx, gz) / 1.6 < 0.45) continue;
    const yaw = Math.atan2(gx, gz);
    const w = 1.6 + rnd() * 3, hgt = 1.2 + rnd() * 2.2, dp = 1.4 + rnd() * 1.6;
    tq.setFromEuler(te.set((rnd() - 0.5) * 0.2, yaw, (rnd() - 0.5) * 0.25));
    tm.compose(tp.set(x + Math.sin(yaw) * dp * 0.5, y - hgt * 0.35, z + Math.cos(yaw) * dp * 0.5), tq, ts.set(w, hgt, dp));
    slabs[n++ % 3].push(tm.clone());
  }
  tries = 0; n = 0;
  while (n < 130 && tries++ < 30000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    if (r.d < 0.4 || r.d > 3.5) continue;
    if (POOLS.some((p) => (x - p.x) ** 2 + (z - p.z) ** 2 < (p.r + 1) ** 2)) continue;
    const s = 0.6 + rnd() * 1.4;
    const y = Math.min(heightAt(x, z), heightAt(x + s, z), heightAt(x - s, z), heightAt(x, z + s), heightAt(x, z - s));
    tq.setFromEuler(te.set((rnd() - 0.5) * 0.3, rnd() * 6.28, (rnd() - 0.5) * 0.3));
    tm.compose(tp.set(x, y + s * 0.3, z), tq, ts.set(s * (1 + rnd() * 0.5), s * (0.75 + rnd() * 0.5), s));
    boulders[n++ % 3].push(tm.clone());
  }
  slabGeos.forEach((g, i) => instanced(scene, g, mat, slabs[i], true, 0.6));
  boulderGeos.forEach((g, i) => instanced(scene, g, mat, boulders[i], true, 0.8));
  return { geos: boulderGeos, mat };
}

/** Snowy pines: a short trunk and three stacked, jagged cones, snow piled on every upward face. */
function buildPines(scene: THREE.Scene, rnd: () => number): void {
  const part = (g: THREE.BufferGeometry, k: number) => {
    const ng = g.index ? g.toNonIndexed() : g; ng.deleteAttribute('uv');
    ng.setAttribute('trunk', new THREE.Float32BufferAttribute(new Array(ng.attributes.position.count).fill(k), 1));
    return ng;
  };
  const geos = [0, 1].map(() => {
    const tiers = [[1.35, 1.7, 1.15], [1.05, 1.5, 1.95], [0.72, 1.35, 2.7]].map(([r, h, y]) => {
      const c = new THREE.ConeGeometry(r, h, 7, 2);
      const pp = c.attributes.position;
      for (let i = 0; i < pp.count; i++) if (pp.getY(i) < h * 0.4) { const j = 1 + (rnd() - 0.5) * 0.25; pp.setXYZ(i, pp.getX(i) * j, pp.getY(i) + (rnd() - 0.5) * 0.15, pp.getZ(i) * j); }
      c.translate(0, y, 0);
      return part(c, 0);
    });
    const trunk = new THREE.CylinderGeometry(0.12, 0.2, 1.4, 6); trunk.translate(0, 0.5, 0);
    const g = mergeGeometries([part(trunk, 1), ...tiers])!;
    g.computeVertexNormals();
    return g;
  });
  const mat = new THREE.MeshStandardNodeMaterial({ roughness: 0.85, flatShading: true });
  const wp = positionWorld;
  const n = mx_noise_float(wp.mul(1.6));
  const snowAmt = smoothstep(0.2, 0.55, normalWorld.y.add(n.mul(0.35)));
  const needles = mix(color(0x1d4a4f), color(0x2f6a5c), mx_noise_float(wp.mul(0.2)).mul(0.5).add(0.5));
  const c = mix(mix(needles, snowColor(wp), snowAmt), color(0x5a3d33), attribute('trunk', 'float'));
  mat.colorNode = c;
  mat.emissiveNode = vec3(1.2, 1.1, 1.0).mul(sparkle(wp).mul(snowAmt).mul(0.3));
  seeThrough(mat);
  const lists: THREE.Matrix4[][] = [[], []];
  let tries = 0, k = 0;
  while (k < 320 && tries++ < 40000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    // a few stand inside the camp and on the edges of open areas; most crowd the ledges and slopes
    const inside = r.d < -2 && r.d > -6 && rnd() < 0.06 && Math.hypot(x - ISLANDS[0].x, z - ISLANDS[0].z) > 8;
    if (!inside && (r.d < 1.5 || r.d > 40)) continue;
    if (POOLS.some((p) => (x - p.x) ** 2 + (z - p.z) ** 2 < (p.r + 2) ** 2)) continue;
    const y = heightAt(x, z);
    const s = 1.4 + rnd() * 2.2 + (r.d > 12 ? 1 : 0);
    tq.setFromEuler(te.set((rnd() - 0.5) * 0.08, rnd() * 6.28, (rnd() - 0.5) * 0.08));
    tm.compose(tp.set(x, y - 0.25, z), tq, ts.set(s, s * (0.9 + rnd() * 0.35), s));
    lists[k++ % 2].push(tm.clone());
  }
  geos.forEach((g, i) => instanced(scene, g, mat, lists[i], true, 0.35)); // pines: the trunk and dense lower boughs
}

/** A faceted ice crystal: hexagonal prism with a pointed tip. Height 1, base radius 1. */
function crystalGeo(rnd: () => number): THREE.BufferGeometry {
  const body = new THREE.CylinderGeometry(0.85, 1, 0.78, 6, 1); body.translate(0, 0.39, 0);
  const tip = new THREE.ConeGeometry(0.85, 0.3, 6, 1); tip.translate(0, 0.93, 0);
  let g = mergeGeometries([body.toNonIndexed(), tip.toNonIndexed()])!;
  g.deleteAttribute('uv');
  const p = g.attributes.position;
  const lean = (rnd() - 0.5) * 0.2;
  for (let i = 0; i < p.count; i++) p.setX(i, p.getX(i) + p.getY(i) * lean);
  g = g.toNonIndexed(); g.computeVertexNormals();
  return g;
}

/** Ice columns (the cover pillars), crystal clusters along the walls and the Crown behind the boss arena. */
function buildIce(scene: THREE.Scene, rnd: () => number): void {
  const mat = iceMaterial();
  const geos = [0, 1, 2].map(() => crystalGeo(rnd));
  const lists: THREE.Matrix4[][] = [[], [], []];
  let k = 0;
  const put = (x: number, y: number, z: number, r: number, h: number, tilt = 0, yaw = rnd() * 6.28) => {
    tq.setFromEuler(te.set(tilt * (rnd() - 0.5), yaw, tilt * (rnd() - 0.5)));
    tm.compose(tp.set(x, y, z), tq, ts.set(r, h, r));
    lists[k++ % 3].push(tm.clone());
  };
  // cover columns: one tall crystal plus two small ones at its foot
  for (const c of PILLARS) {
    if (c.hidden) continue;
    const y = ISLANDS[c.island].y;
    put(c.x, y - 0.3, c.z, c.r * 1.05, c.h + 0.9, 0.05);
    for (let j = 0; j < 2; j++) { const a = rnd() * 6.28; put(c.x + Math.cos(a) * c.r * 0.9, y - 0.2, c.z + Math.sin(a) * c.r * 0.9, c.r * 0.4, c.h * (0.3 + rnd() * 0.2), 0.8); }
  }
  // clusters at the foot of the walls
  let tries = 0, n = 0;
  while (n < 55 && tries++ < 20000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    if (r.d < 0.8 || r.d > 9) continue;
    const y = heightAt(x, z);
    const s = 0.5 + rnd() * 1.1;
    const cnt = 2 + Math.floor(rnd() * 3);
    for (let j = 0; j < cnt; j++) put(x + (rnd() - 0.5) * s * 2, y - 0.3, z + (rnd() - 0.5) * s * 2, s * (0.4 + rnd() * 0.4), s * (2 + rnd() * 3), 1.0);
    n++;
  }
  // the Crown: a ring of huge crystals behind the summit arena
  for (let j = 0; j < 9; j++) {
    const a = -Math.PI / 2 + (j - 4) * 0.23;
    const R = 6 + Math.abs(j - 4) * 1.6;
    put(BOSS_SPIRE.x + Math.cos(a) * R, BOSS_SPIRE.y - 1, BOSS_SPIRE.z + Math.sin(a) * R * 0.5, 1.6 + rnd() * 1.4, 14 + (4 - Math.abs(j - 4)) * 4.5 + rnd() * 3, 0.5);
  }
  geos.forEach((g, i) => instanced(scene, g, mat, lists[i], true, 0.7));
}

/** Far peaks beyond the walls, snow-capped, fading into the dusk haze. */
function buildPeaks(scene: THREE.Scene, rnd: () => number): void {
  const geo = new THREE.ConeGeometry(1, 1, 7, 4);
  const p = geo.attributes.position;
  for (let i = 0; i < p.count; i++) { const y = p.getY(i); if (y < 0.49) { const j = 1 + (rnd() - 0.5) * 0.35; p.setXYZ(i, p.getX(i) * j, y + (rnd() - 0.5) * 0.08, p.getZ(i) * j); } }
  geo.translate(0, 0.5, 0);
  const g = geo.toNonIndexed(); g.computeVertexNormals();
  const mat = new THREE.MeshStandardNodeMaterial({ roughness: 0.9, flatShading: true });
  const wp = positionWorld;
  const cap = smoothstep(0.0, 0.25, wp.y.sub(45.0).div(60.0).add(normalWorld.y.mul(0.35)).add(mx_noise_float(wp.mul(0.05)).mul(0.15)));
  mat.colorNode = mix(color(0x55608a), color(0xeef0ff), cap);
  const list: THREE.Matrix4[] = [];
  const cx = 12, cz = -138;
  for (let j = 0; j < 46; j++) {
    const a = (j / 46) * Math.PI * 2 + rnd() * 0.1;
    const d = 190 + rnd() * 110;
    const h = 70 + rnd() * 110, r = 40 + rnd() * 45;
    tm.compose(tp.set(cx + Math.cos(a) * d * 0.75, -10, cz + Math.sin(a) * d), tq.setFromEuler(te.set(0, rnd() * 6.28, 0)), ts.set(r, h, r * (0.8 + rnd() * 0.4)));
    list.push(tm.clone());
  }
  instanced(scene, g, mat, list, false);
}

/** The camp: two tents, crates and a crackling fire so the start feels like a place, not a menu. */
function buildCamp(scene: THREE.Scene, rnd: () => number): { update: (t: number) => void } {
  const c = ISLANDS[0];
  const cloth = (col: number) => { const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.8, flatShading: true }); m.colorNode = color(col); return m; };
  const tentGeo = new THREE.ConeGeometry(1.8, 2.2, 4, 1); tentGeo.translate(0, 1.1, 0);
  for (const [x, z, col, yaw] of [[-7, 2, 0xc2523e, 0.6], [-4.5, 6.5, 0xd98a3a, -0.3]] as const) {
    const t = new THREE.Mesh(tentGeo, cloth(col)); t.position.set(c.x + x, c.y, c.z + z); t.rotation.y = yaw + Math.PI / 4;
    t.castShadow = true; t.receiveShadow = true; scene.add(t);
    addProp(c.x + x, c.z + z, 1.3, c.y, c.y + 2.2);
  }
  const wood = cloth(0x7a5236);
  const crate = new THREE.BoxGeometry(0.9, 0.9, 0.9);
  for (const [x, z, s] of [[6.5, 3.5, 1], [7.4, 4.2, 0.7], [6.8, 4.6, 0.8]]) {
    const b = new THREE.Mesh(crate, wood); b.position.set(c.x + x, c.y + 0.45 * s, c.z + z); b.scale.setScalar(s); b.rotation.y = rnd(); b.castShadow = true; scene.add(b);
    addProp(c.x + x, c.z + z, 0.55 * s, c.y, c.y + 0.9 * s);
  }
  // fire: crossed logs and three flickering flame tongues (unlit, HDR so bloom makes them glow)
  const fire = new THREE.Group(); fire.position.set(c.x - 2, c.y, c.z + 6);
  const log = new THREE.CylinderGeometry(0.12, 0.12, 1.3, 6); log.rotateZ(Math.PI / 2);
  for (let i = 0; i < 3; i++) { const l = new THREE.Mesh(log, wood); l.rotation.y = (i / 3) * Math.PI; l.position.y = 0.12; fire.add(l); }
  const flameMat = new THREE.MeshBasicNodeMaterial();
  const fh = positionLocal.y.add(0.5);
  flameMat.colorNode = mix(vec3(4.0, 1.6, 0.35), vec3(3.2, 0.5, 0.1), fh);
  const tongues: THREE.Mesh[] = [];
  for (let i = 0; i < 3; i++) {
    const f = new THREE.Mesh(new THREE.ConeGeometry(0.22 - i * 0.04, 0.9 - i * 0.15, 5), flameMat);
    f.position.set((i - 1) * 0.15, 0.55, (i % 2) * 0.1); fire.add(f); tongues.push(f);
  }
  const ring = new THREE.Mesh(new THREE.TorusGeometry(0.7, 0.14, 5, 10), cloth(0x6a7088)); ring.rotation.x = Math.PI / 2; ring.position.y = 0.05; fire.add(ring);
  scene.add(fire);
  return {
    update(t) { tongues.forEach((f, i) => { f.scale.set(1, 0.8 + Math.sin(t * (9 + i * 3) + i) * 0.2 + Math.sin(t * 23 + i) * 0.08, 1); f.rotation.y = t * (1 + i); }); },
  };
}

/** Frozen pools: ice discs with a frost rim; when fire melts one, water shows instead until it freezes again. */
function buildPools(scene: THREE.Scene): { update: () => void } {
  const iceMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.1, metalness: 0, transparent: true, depthWrite: false });
  const d = positionLocal.xy.length(); // disc lies in its local xy plane, radius 1
  const crack = float(1).sub(smoothstep(0.0, 0.05, abs(mx_noise_float(vec3(positionWorld.x.mul(0.8), 3.0, positionWorld.z.mul(0.8))))));
  const rim = smoothstep(0.78, 0.98, d);
  iceMat.colorNode = mix(mix(color(0x2f7fc0), color(0x9fe0ff), d.mul(0.8)), color(0xffffff), crack.mul(0.8).max(rim));
  iceMat.emissiveNode = vec3(0.15, 0.45, 0.8).mul(crack.add(0.25));
  iceMat.opacityNode = float(0.92).mul(smoothstep(1.0, 0.97, d));
  const waterMat = poolWater({ disc: true });
  const disc = new THREE.CircleGeometry(1, 48);
  const meshes = POOLS.map((p) => {
    const y = ISLANDS[p.island].y + 0.05;
    const ice = new THREE.Mesh(disc, iceMat); ice.rotation.x = -Math.PI / 2; ice.position.set(p.x, y, p.z); ice.scale.setScalar(p.r); ice.renderOrder = 1;
    const water = new THREE.Mesh(new THREE.CircleGeometry(p.r, 48), waterMat); water.rotation.x = -Math.PI / 2; water.position.set(p.x, y, p.z); water.renderOrder = 1; water.visible = false;
    scene.add(ice, water);
    return { p, ice, water };
  });
  return {
    update() {
      for (const m of meshes) {
        const melt = m.p.melt ?? 0;
        m.water.visible = melt > 0;
        // the last seconds before refreezing: ice creeps back in from the rim
        m.ice.visible = melt < 3;
        if (melt > 0) m.ice.scale.setScalar(m.p.r * Math.max(0.01, 1 - melt / 3));
        else m.ice.scale.setScalar(m.p.r);
      }
    },
  };
}

/** Light snowfall around the camera: a few hundred flakes drifting and swaying (cheap CPU update). */
function buildSnow(scene: THREE.Scene, rnd: () => number): { update: (dt: number, focus: THREE.Vector3) => void } {
  const N = 700, BOX = 36, H = 22;
  const mat = new THREE.MeshBasicNodeMaterial({ fog: false });
  mat.colorNode = vec3(1.25, 1.2, 1.3);
  const im = new THREE.InstancedMesh(new THREE.OctahedronGeometry(0.035, 0), mat, N);
  im.frustumCulled = false; im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
  scene.add(im);
  const f = Array.from({ length: N }, () => ({ x: (rnd() - 0.5) * BOX, y: rnd() * H, z: (rnd() - 0.5) * BOX, s: 0.6 + rnd() * 0.9, ph: rnd() * 6.28, v: 0.8 + rnd() * 0.9 }));
  let t = 0;
  return {
    update(dt, focus) {
      t += dt;
      for (let i = 0; i < N; i++) {
        const q = f[i];
        q.y -= q.v * dt;
        if (q.y < 0) q.y += H;
        const wx = Math.sin(t * 0.7 + q.ph) * 0.6 + t * 0.9, wz = Math.cos(t * 0.5 + q.ph) * 0.5 - t * 0.4;
        const x = ((((q.x + wx - focus.x) % BOX) + BOX * 1.5) % BOX) - BOX / 2 + focus.x;
        const z = ((((q.z + wz - focus.z) % BOX) + BOX * 1.5) % BOX) - BOX / 2 + focus.z;
        tm.compose(tp.set(x, focus.y - 4 + q.y, z), tq.identity(), ts.setScalar(q.s));
        im.setMatrixAt(i, tm);
      }
      im.instanceMatrix.needsUpdate = true;
    },
  };
}

export function buildFrost(scene: THREE.Scene): LevelWorld {
  const rnd = mulberry32(23);
  const sky = buildSky(scene);
  const lights = buildLights(scene);
  buildTerrain(scene);
  const rocks = buildRocks(scene, rnd);
  buildPines(scene, rnd);
  buildIce(scene, rnd);
  buildPeaks(scene, rnd);
  const camp = buildCamp(scene, rnd);
  const pools = buildPools(scene);
  const snow = buildSnow(scene, rnd);

  const gates = buildGateMeshes(rnd, rocks.geos, rocks.mat).map(({ group, gate }) => {
    scene.add(group);
    group.userData.y = group.position.y; group.userData.x = group.position.x;
    return { gate, group, open: false, t: 0 };
  });

  // arena barriers: the same curtain of light as in the valley (one visual language for "fight on")
  const barrierMat = new THREE.MeshBasicNodeMaterial({ transparent: true, side: THREE.DoubleSide, depthWrite: false, blending: THREE.AdditiveBlending, fog: false });
  const hgt = positionLocal.y.add(1.75).div(3.5);
  const fres = pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), 1.5);
  const ribs = smoothstep(0.85, 1.0, sin(positionWorld.x.add(positionWorld.z).mul(1.3)).mul(0.5).add(0.5));
  const rise = smoothstep(0.75, 1.0, fract(hgt.mul(2.0).sub(time.mul(0.6))));
  barrierMat.colorNode = mix(vec3(1.3, 0.35, 1.5), vec3(2.0, 0.9, 2.2), rise);
  barrierMat.opacityNode = smoothstep(1.0, 0.0, hgt).mul(fres.mul(0.1).add(0.025).add(ribs.mul(0.04)).add(rise.mul(0.08)));
  const barriers = ISLANDS.map((isl) => {
    const m = new THREE.Mesh(new THREE.CylinderGeometry(isl.r + 0.4, isl.r + 0.4, 3.5, 72, 1, true), barrierMat);
    m.position.set(isl.x, isl.y + 1.75, isl.z); m.visible = false;
    scene.add(m);
    return m;
  });

  let t = 0;
  return {
    update(dt, focus) {
      t += dt;
      lights.update(focus);
      sky.position.set(focus.x, 0, focus.z);
      camp.update(t);
      pools.update();
      snow.update(dt, focus);
      for (const g of gates) {
        if (!g.open || g.t >= 1) continue;
        g.t = Math.min(1, g.t + dt / 1.6);
        g.group.position.y = (g.group.userData.y as number) - g.t * g.t * 9;
        g.group.position.x = (g.group.userData.x as number) + (g.t < 1 ? (Math.random() - 0.5) * 0.25 : 0);
        if (g.t >= 1) g.group.visible = false;
      }
    },
    setGate(gate, open) {
      for (const g of gates) if (g.gate === gate && g.open !== open) { g.open = open; g.t = open ? 0 : 1; if (!open) { g.group.visible = true; g.group.position.y = g.group.userData.y as number; } }
    },
    setBarrier(island, on) { barriers[island].visible = on; },
    setDetail(_g, shadowSize) { lights.setShadowSize(shadowSize); },
  };
}
