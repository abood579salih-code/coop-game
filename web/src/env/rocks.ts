import * as THREE from 'three/webgpu';
import { attribute, clamp, mix, mx_noise_float, normalWorld, positionWorld, smoothstep, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { BRIDGES, ISLANDS, POOLS, gateSpot, regionAt } from '../game/level';
import { seeThrough } from '../game/materials';
import { FALLS, X0, X1, Z0, Z1, allOpen, nearArch, beachSide, grassColor, heightAt, propsFromInstances, rockGeometry, stoneColor, strataColor } from './shared';

/** Rock material: 'strata' = sandstone banded like the cliffs, 'stone' = cool weathered boulder. Moss on top faces. */
export function rockMaterial(kind: 'strata' | 'stone', moss = 0.8): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.88, metalness: 0 });
  const wp = positionWorld, ny = normalWorld.y;
  const base = kind === 'strata' ? strataColor(wp, ny) : stoneColor(wp, ny);
  const n = mx_noise_float(wp.mul(0.8));
  const mossAmt = smoothstep(0.62, 0.8, ny.add(n.mul(0.22))).mul(moss);
  const c = mix(base, grassColor(wp).mul(0.92), mossAmt);
  m.colorNode = clamp(c.mul(attribute('ao', 'float')), 0.0, 1.6);
  return seeThrough(m);
}

const tmpM = new THREE.Matrix4(), tmpQ = new THREE.Quaternion(), tmpS = new THREE.Vector3(), tmpP = new THREE.Vector3(), tmpE = new THREE.Euler();

/** `solid` (a shrink factor, see propsFromInstances) makes the pieces block walking. */
function scatter(scene: THREE.Scene, geos: THREE.BufferGeometry[], mat: THREE.Material, items: THREE.Matrix4[], shadow = true, solid = 0): void {
  const per: THREE.Matrix4[][] = geos.map(() => []);
  items.forEach((m, i) => per[i % geos.length].push(m));
  geos.forEach((g, k) => {
    if (!per[k].length) return;
    if (solid) propsFromInstances(g, per[k], solid);
    const im = new THREE.InstancedMesh(g, mat, per[k].length);
    per[k].forEach((m, i) => im.setMatrixAt(i, m));
    im.castShadow = shadow; im.receiveShadow = true;
    im.computeBoundingSphere();
    scene.add(im);
  });
}

/** Walls, boulders, pool rims and pebbles. Returns the shared rock material for gates. */
export function buildRocks(scene: THREE.Scene, rnd: () => number): { stone: THREE.MeshStandardNodeMaterial; geos: THREE.BufferGeometry[] } {
  const strata = rockMaterial('strata', 0.9);
  const stone = rockMaterial('stone', 0.7);
  const slabGeos = [0, 1, 2].map(() => rockGeometry(rnd, { seg: 3, bevel: 0.22, taper: 0.12, lump: 0.18, flatTop: 0.55 }));
  const boulderGeos = [0, 1, 2].map(() => rockGeometry(rnd, { seg: 4, bevel: 0.45, taper: 0.3, lump: 0.3, flatTop: 0.5 }));

  // Cliff slabs: wide layered ledges set into the canyon walls, aligned with the slope.
  const slabs: THREE.Matrix4[] = [];
  let tries = 0;
  while (slabs.length < 150 && tries++ < 40000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    if (r.d < 1.8 || r.d > 22 || beachSide(x, z) > 0.15 || nearArch(x, z, 9)) continue;
    const fx = x - FALLS.x, fz = z - FALLS.z;
    if (Math.abs(fx * FALLS.px + fz * FALLS.pz) < 7 && fx * FALLS.dx + fz * FALLS.dz > -3 && fx * FALLS.dx + fz * FALLS.dz < 24) continue;
    const y = heightAt(x, z);
    const gx = heightAt(x + 0.8, z) - heightAt(x - 0.8, z), gz = heightAt(x, z + 0.8) - heightAt(x, z - 0.8);
    const slope = Math.hypot(gx, gz) / 1.6;
    if (slope < 0.45) continue;
    const yaw = Math.atan2(gx, gz); // local z faces uphill
    const w = 1.8 + rnd() * 2.8, hgt = 1.0 + rnd() * 1.6, dp = 1.6 + rnd() * 1.6;
    tmpQ.setFromEuler(tmpE.set((rnd() - 0.5) * 0.12, yaw, (rnd() - 0.5) * 0.12));
    tmpP.set(x + Math.sin(yaw) * dp * 0.5, y - hgt * 0.4, z + Math.cos(yaw) * dp * 0.5);
    tmpM.compose(tmpP, tmpQ, tmpS.set(w, hgt, dp));
    slabs.push(tmpM.clone());
  }
  scatter(scene, slabGeos, strata, slabs, true, 0.6);

  // Boulders along the foot of the walls, sunk into the ground so none float.
  const bould: THREE.Matrix4[] = [];
  tries = 0;
  while (bould.length < 150 && tries++ < 30000) {
    const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
    const r = regionAt(x, z, allOpen);
    if (r.d < 0.5 || r.d > 3.5 || beachSide(x, z) > 0.5 || nearArch(x, z)) continue;
    const s = 0.6 + rnd() * 1.3;
    const y = Math.min(heightAt(x, z), heightAt(x + s, z), heightAt(x - s, z), heightAt(x, z + s), heightAt(x, z - s));
    tmpQ.setFromEuler(tmpE.set((rnd() - 0.5) * 0.3, rnd() * 6.28, (rnd() - 0.5) * 0.3));
    tmpM.compose(tmpP.set(x, y + s * 0.35, z), tmpQ, tmpS.set(s * (1 + rnd() * 0.5), s * (0.7 + rnd() * 0.4), s));
    bould.push(tmpM.clone());
    // a small companion stone
    if (rnd() < 0.5) {
      const a = rnd() * 6.28, d = s * 1.4, cs = s * (0.3 + rnd() * 0.25);
      const cx = x + Math.cos(a) * d, cz = z + Math.sin(a) * d;
      tmpM.compose(tmpP.set(cx, heightAt(cx, cz) + cs * 0.3, cz), tmpQ, tmpS.set(cs, cs * 0.8, cs));
      bould.push(tmpM.clone());
    }
  }
  // Pool rims: a ring of rounded stones half in the water.
  for (const p of POOLS) {
    const isl = ISLANDS[p.island];
    const n = Math.round(p.r * 6);
    for (let k = 0; k < n; k++) {
      const a = (k / n) * Math.PI * 2 + rnd() * 0.2;
      const s = 0.2 + rnd() * 0.2;
      const d = p.r + 0.1 + (rnd() - 0.5) * 0.3;
      tmpQ.setFromEuler(tmpE.set(0, rnd() * 6.28, 0));
      tmpM.compose(tmpP.set(p.x + Math.cos(a) * d, isl.y + s * 0.02, p.z + Math.sin(a) * d), tmpQ, tmpS.set(s * 1.4, s * 0.6, s));
      bould.push(tmpM.clone());
    }
  }
  scatter(scene, boulderGeos, stone, bould, true, 0.8);

  // Pebbles scattered on the walkable ground (tiny, so walking through them never looks wrong).
  const peb: THREE.Matrix4[] = [];
  tries = 0;
  while (peb.length < 110 && tries++ < 20000) {
    const isl = ISLANDS[Math.floor(rnd() * ISLANDS.length)];
    const a = rnd() * 6.28, d = Math.sqrt(rnd()) * (isl.r + 1);
    const x = isl.x + Math.cos(a) * d, z = isl.z + Math.sin(a) * d;
    if (POOLS.some((p) => (x - p.x) ** 2 + (z - p.z) ** 2 < (p.r + 0.6) ** 2)) continue;
    const s = 0.06 + rnd() * 0.1;
    tmpQ.setFromEuler(tmpE.set(0, rnd() * 6.28, 0));
    tmpM.compose(tmpP.set(x, heightAt(x, z) + s * 0.2, z), tmpQ, tmpS.set(s * 1.3, s * 0.6, s));
    peb.push(tmpM.clone());
  }
  scatter(scene, [rockGeometry(rnd, { seg: 2, bevel: 0.4, lump: 0.3 })], stone, peb, false);
  return { stone, geos: boulderGeos };
}

/** Rock gate: a stacked wall of chunky stones merged into one mesh, with a glowing rune seal. */
export function buildGateMeshes(rnd: () => number, geos: THREE.BufferGeometry[], mat: THREE.Material): { group: THREE.Group; gate: number }[] {
  const out: { group: THREE.Group; gate: number }[] = [];
  for (const b of BRIDGES) {
    if (b.gate < 0) continue;
    const s = gateSpot(b);
    const g = new THREE.Group();
    const across = b.w + 6;
    const parts: THREE.BufferGeometry[] = [];
    const rows = [{ n: 6, y: 1.2, r: 2.0 }, { n: 5, y: 3.1, r: 1.75 }, { n: 4, y: 4.7, r: 1.45 }];
    for (const row of rows) {
      for (let k = 0; k < row.n; k++) {
        const r = row.r * (0.85 + rnd() * 0.3);
        const x = -across / 2 + ((k + 0.5) / row.n) * across + (rnd() - 0.5) * 0.6;
        const gg = geos[(k + row.n) % geos.length].clone();
        tmpQ.setFromEuler(tmpE.set((rnd() - 0.5) * 0.3, rnd() * 6.28, (rnd() - 0.5) * 0.3));
        tmpM.compose(tmpP.set(x * (row.y > 4 ? 0.8 : 1), row.y, (rnd() - 0.5) * 0.8), tmpQ, tmpS.set(r * 1.15, r * 0.95, r));
        gg.applyMatrix4(tmpM);
        parts.push(gg);
      }
    }
    const wall = new THREE.Mesh(mergeGeometries(parts), mat);
    wall.castShadow = true; wall.receiveShadow = true;
    g.add(wall);
    const sealMat = new THREE.MeshBasicNodeMaterial();
    sealMat.colorNode = vec3(1.8, 0.55, 2.6);
    const seal = new THREE.Mesh(new THREE.TorusGeometry(1.5, 0.13, 6, 40), sealMat);
    seal.position.set(0, 3.4, 2.1);
    const inner = new THREE.Mesh(new THREE.OctahedronGeometry(0.55, 0), sealMat);
    inner.position.copy(seal.position);
    inner.scale.set(0.7, 1.3, 0.3);
    g.add(seal, inner);
    g.position.set(s.x, s.y, s.z);
    g.rotation.y = s.yaw;
    out.push({ group: g, gate: b.gate });
  }
  return out;
}
