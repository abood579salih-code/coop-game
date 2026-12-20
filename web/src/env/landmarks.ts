import * as THREE from 'three/webgpu';
import { seeThrough } from '../game/materials';
import { abs, attribute, clamp, color, dot, float, fract, mix, mx_fractal_noise_float, mx_noise_float, normalView, normalWorld, positionLocal, positionView, positionWorld, pow, sin, smoothstep, time, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { BOSS_SPIRE, ISLANDS, noise2, regionAt } from '../game/level';
import { FALLS, allOpen, beachSide, heightAt, propsFromInstances, smoothstep01 } from './shared';
import { fallsWater, poolWater } from './water';

/**
 * Set pieces that give each area a silhouette you can navigate by:
 * the Tide Pools waterfall, the Stormheart crystal spire with crystal fields, the great tree above
 * The Rise, palms on the beach, and painted mountain ranges around the valley.
 */
export interface Landmarks { update: (dt: number) => void }

const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), P = new THREE.Vector3(), E = new THREE.Euler();

export function buildLandmarks(scene: THREE.Scene, rnd: () => number, tree: { canopy: THREE.BufferGeometry; leaf: THREE.Material; bark: THREE.Material; trunk: THREE.BufferGeometry }): Landmarks {
  const updaters: ((dt: number) => void)[] = [];

  // ---- Waterfall into Tide Pools ----------------------------------------------------------------
  {
    const { dx, dz, px, pz, x: ex, z: ez, isl } = FALLS;
    const at = (along: number, across: number) => [ex + dx * along + px * across, ez + dz * along + pz * across] as const;
    const lipAlong = 8.5, baseAlong = 2.2;
    const [lx, lz] = at(lipAlong, 0);
    const lipY = heightAt(lx, lz) + 0.25;
    const baseY = isl.y - 0.3;
    const W = 16, Hn = 28;
    const geo = new THREE.PlaneGeometry(1, 1, W, Hn);
    const p = geo.attributes.position, uvA = geo.attributes.uv;
    for (let i = 0; i < p.count; i++) {
      const u = uvA.getX(i), v = 1 - uvA.getY(i);
      uvA.setY(i, v);
      const h = 1 - Math.pow(1 - v, 2.2);
      const along = lipAlong + (baseAlong + 0.6 - lipAlong) * h;
      const width = 2.6 + v * 1.6;
      const across = (u - 0.5) * width;
      const [x, z] = at(along, across);
      const y = lipY + (baseY - lipY) * v * v + Math.sin(u * 9) * 0.04;
      p.setXYZ(i, x, y, z);
    }
    geo.computeVertexNormals();
    const falls = new THREE.Mesh(geo, fallsWater(1.8));
    falls.renderOrder = 2;
    scene.add(falls);
    // stream feeding the lip from the plateau
    const sGeo = new THREE.PlaneGeometry(1, 1, 6, 20);
    const sp = sGeo.attributes.position, su = sGeo.attributes.uv;
    for (let i = 0; i < sp.count; i++) {
      const u = su.getX(i), v = su.getY(i);
      su.setY(i, 1 - v);
      const along = lipAlong + v * 16;
      const across = (u - 0.5) * (2.4 + v * 0.8) + Math.sin(v * 5) * 1.2 * v;
      const [x, z] = at(along, across);
      sp.setXYZ(i, x, Math.max(heightAt(x, z), lipY - 0.2 + v * 0.6) + 0.12, z);
    }
    const stream = new THREE.Mesh(sGeo, fallsWater(0.7));
    scene.add(stream);
    // plunge basin and churning foam
    const [bx, bz] = at(baseAlong, 0);
    const basin = new THREE.Mesh(new THREE.CircleGeometry(3.4, 40), poolWater({ disc: true }));
    basin.rotation.x = -Math.PI / 2;
    basin.position.set(bx, baseY, bz);
    scene.add(basin);
    const foamMat = new THREE.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, roughness: 1 });
    foamMat.colorNode = mix(color(0xcfe9f2), vec3(1.1, 1.1, 1.1), normalWorld.y.mul(0.5).add(0.5));
    foamMat.emissiveNode = vec3(0.25, 0.3, 0.32);
    foamMat.opacityNode = float(0.55).mul(float(1).sub(pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), 2.5)));
    const NF = 9;
    const foam = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(1, 2), foamMat, NF);
    foam.renderOrder = 3;
    const seeds = Array.from({ length: NF }, () => [(rnd() - 0.5) * 3, (rnd() - 0.5) * 1.6, rnd() * 6, 0.5 + rnd() * 0.5]);
    scene.add(foam);
    let ft = 0;
    updaters.push((dt) => {
      ft += dt;
      for (let k = 0; k < NF; k++) {
        const [ac, al, ph, sz] = seeds[k];
        const cyc = (ft * 0.9 + ph) % 1;
        const along = baseAlong + 0.6 + al;
        const x = ex + dx * along + px * ac, z = ez + dz * along + pz * ac; // no per-frame arrays
        const s = sz * (0.3 + cyc * 0.8) * (1 - cyc * cyc * 0.7);
        M.compose(P.set(x, baseY + 0.1 + cyc * 0.9, z), Q.identity(), S.set(s, s * 0.75, s));
        foam.setMatrixAt(k, M);
      }
      foam.instanceMatrix.needsUpdate = true;
    });
  }

  // ---- Stormheart crystal spire ------------------------------------------------------------------
  const crystal = (dim = 1) => {
    const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.2, metalness: 0.1, flatShading: true });
    const hh = clamp(positionWorld.y.sub(BOSS_SPIRE.y).div(34), 0.0, 1.0);
    const fr = pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), 2.0);
    m.colorNode = mix(color(0x2a1452), color(0x9b5ce0), hh.mul(0.8).add(fr.mul(0.3)));
    const bands = smoothstep(0.9, 1.0, fract(positionWorld.y.mul(0.12).sub(time.mul(0.35)))).mul(0.8);
    const pulse = sin(time.mul(1.3).add(positionWorld.y.mul(0.2))).mul(0.25).add(0.75);
    const inner = mix(vec3(0.55, 0.08, 0.85), vec3(1.6, 0.45, 2.2), hh);
    m.emissiveNode = inner.mul(pulse.mul(0.45).add(bands)).add(vec3(1.2, 0.6, 2.2).mul(fr.mul(0.9))).mul(dim);
    return m;
  };
  const crystalMat = crystal(1);
  const prism = (r: number, h: number) => {
    const body = new THREE.CylinderGeometry(r * 0.82, r, h, 6, 1).translate(0, h / 2, 0);
    const tip = new THREE.ConeGeometry(r * 0.82, h * 0.32, 6, 1).translate(0, h + h * 0.16, 0);
    return mergeGeometries([body.toNonIndexed(), tip.toNonIndexed()]);
  };
  const spire = new THREE.Group();
  const big = new THREE.Mesh(prism(3.6, 26), crystalMat);
  big.position.y = -1;
  spire.add(big);
  for (let i = 0; i < 7; i++) {
    const a = (i / 7) * Math.PI * 2 + rnd() * 0.4;
    const c = new THREE.Mesh(prism(1.2 + rnd() * 0.6, 7 + rnd() * 7), crystalMat);
    c.position.set(Math.cos(a) * 4.2, -0.5, Math.sin(a) * 4.2);
    c.rotation.set(Math.sin(a) * 0.45, rnd(), -Math.cos(a) * 0.45);
    spire.add(c);
  }
  spire.position.set(BOSS_SPIRE.x, BOSS_SPIRE.y, BOSS_SPIRE.z);
  spire.traverse((o) => { o.castShadow = true; });
  scene.add(spire);
  // orbiting shards
  const shards = new THREE.InstancedMesh(new THREE.OctahedronGeometry(1, 0), crystalMat, 14);
  for (let i = 0; i < 14; i++) {
    const a = (i / 14) * Math.PI * 2, r = 9 + rnd() * 5;
    M.compose(P.set(Math.cos(a) * r, 10 + rnd() * 18, Math.sin(a) * r), Q.setFromEuler(E.set(rnd(), rnd(), rnd())), S.set(0.5 + rnd() * 0.5, 1.2 + rnd(), 0.5 + rnd() * 0.5));
    shards.setMatrixAt(i, M);
  }
  shards.position.copy(spire.position);
  shards.computeBoundingSphere();
  scene.add(shards);
  // crystal fields around the summit rim (outside the arena floor)
  const cluster = mergeGeometries([0, 1, 2, 3, 4].map((k) => {
    const g = prism(0.35 + rnd() * 0.3, 1.4 + rnd() * 2.2);
    const a = k * 1.3;
    g.rotateX(k ? Math.sin(a) * 0.5 : 0); g.rotateZ(k ? Math.cos(a) * 0.5 : 0);
    g.translate(k ? Math.cos(a) * 0.6 : 0, 0, k ? Math.sin(a) * 0.6 : 0);
    return g;
  }));
  const fieldMat = crystal(0.7);
  const fields: THREE.Matrix4[] = [];
  let tries = 0;
  while (fields.length < 26 && tries++ < 4000) {
    const a = rnd() * Math.PI * 2;
    const isl = rnd() < 0.75 ? ISLANDS[4] : ISLANDS[3];
    const d = isl.r + 1.5 + rnd() * 9;
    const x = isl.x + Math.cos(a) * d, z = isl.z + Math.sin(a) * d;
    const r = regionAt(x, z, allOpen);
    if (r.d < 1.2) continue;
    const s = 0.8 + rnd() * 1.4;
    M.compose(P.set(x, heightAt(x, z) - 0.3, z), Q.setFromEuler(E.set((rnd() - 0.5) * 0.3, rnd() * 6, (rnd() - 0.5) * 0.3)), S.set(s, s, s));
    fields.push(M.clone());
  }
  propsFromInstances(cluster, fields, 0.6);
  const fieldMesh = new THREE.InstancedMesh(cluster, fieldMat, fields.length);
  fields.forEach((m, i) => fieldMesh.setMatrixAt(i, m));
  fieldMesh.castShadow = true;
  fieldMesh.computeBoundingSphere();
  scene.add(fieldMesh);
  // storm wheel above the spire
  const stormMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, fog: false });
  const sn = mx_fractal_noise_float(vec3(positionLocal.x.mul(0.05), positionLocal.y.mul(0.05), time.mul(0.06)), 3, 2.0, 0.5).mul(0.5).add(0.5);
  const rr = positionLocal.xy.length();
  const swirl = sin(rr.mul(0.18).sub(time.mul(0.6)).add(sn.mul(6))).mul(0.5).add(0.5);
  stormMat.colorNode = mix(mix(color(0x2a1e44), color(0x7c56b0), sn), vec3(1.4, 0.7, 2.0), smoothstep(0.92, 1.0, swirl).mul(smoothstep(40.0, 10.0, rr)).mul(0.6));
  stormMat.opacityNode = smoothstep(0.32, 0.62, sn.add(swirl.mul(0.12))).mul(smoothstep(75.0, 22.0, rr)).mul(0.88);
  const storm = new THREE.Mesh(new THREE.CircleGeometry(75, 64), stormMat);
  storm.rotation.x = -Math.PI / 2;
  storm.position.set(BOSS_SPIRE.x, BOSS_SPIRE.y + 44, BOSS_SPIRE.z);
  scene.add(storm);
  updaters.push((dt) => { storm.rotation.z += dt * 0.05; big.rotation.y += dt * 0.12; shards.rotation.y += dt * 0.18; });

  // ---- The great tree above The Rise ----------------------------------------------------------------
  {
    const isl = ISLANDS[3];
    const a = Math.PI * 0.92, d = isl.r + 7;
    const x = isl.x + Math.cos(a) * d, z = isl.z + Math.sin(a) * d;
    const y = heightAt(x, z) - 1.2;
    const s = 3.6;
    const t = new THREE.Mesh(tree.trunk, tree.bark), c = new THREE.Mesh(tree.canopy, tree.leaf);
    for (const o of [t, c]) { o.position.set(x, y, z); o.scale.set(s, s * 1.1, s); o.rotation.y = 0.7; o.castShadow = true; o.receiveShadow = true; scene.add(o); }
  }

  // ---- Palms on the beach ---------------------------------------------------------------------------
  {
    const trunkParts: THREE.BufferGeometry[] = [], frondParts: THREE.BufferGeometry[] = [];
    const spots: [number, number][] = [];
    tries = 0;
    while (spots.length < 12 && tries++ < 8000) {
      const x = -50 + rnd() * 100, z = -6 + rnd() * 30;
      const r = regionAt(x, z, allOpen);
      if (r.d < 1.2 || r.d > 16 || beachSide(x, z) < 0.15 || heightAt(x, z) < -0.3 || heightAt(x, z) > 6) continue;
      if (spots.some(([sx, sz]) => Math.hypot(sx - x, sz - z) < 6)) continue;
      spots.push([x, z]);
    }
    for (const [x, z] of spots) {
      const y0 = heightAt(x, z) - 0.2;
      const lean = rnd() * 6.28, H = 6 + rnd() * 2.5, bend = 1.2 + rnd() * 1.5;
      const lx = Math.cos(lean), lz = Math.sin(lean);
      const seg = 7;
      let top = new THREE.Vector3();
      for (let k = 0; k < seg; k++) {
        const t0 = k / seg, t1 = (k + 1) / seg;
        const pt = (t: number) => new THREE.Vector3(x + lx * bend * t * t, y0 + H * t, z + lz * bend * t * t);
        const a = pt(t0), b = pt(t1);
        const len = a.distanceTo(b);
        const g = new THREE.CylinderGeometry(0.2 - t1 * 0.06, 0.24 - t0 * 0.06, len * 1.05, 7, 1);
        g.translate(0, len / 2, 0);
        g.applyQuaternion(Q.setFromUnitVectors(new THREE.Vector3(0, 1, 0), b.clone().sub(a).normalize()));
        g.translate(a.x, a.y, a.z);
        trunkParts.push(g.toNonIndexed());
        top = b;
      }
      const nF = 8;
      for (let f = 0; f < nF; f++) {
        const ang = (f / nF) * Math.PI * 2 + rnd() * 0.3;
        const L = 2.8 + rnd() * 0.8;
        const g = new THREE.PlaneGeometry(1, 1, 1, 6);
        const gp = g.attributes.position;
        for (let i = 0; i < gp.count; i++) {
          const u = gp.getX(i) + 0.5, v = gp.getY(i) + 0.5; // v along the frond
          const w = Math.sin(v * Math.PI) * 0.55 * (0.4 + v * 0.6);
          const along = v * L, droop = -v * v * 1.6 + v * 0.5;
          const side = (u - 0.5) * 2 * w;
          gp.setXYZ(i, Math.cos(ang) * along - Math.sin(ang) * side, droop - Math.abs(side) * 0.25, Math.sin(ang) * along + Math.cos(ang) * side);
        }
        g.translate(top.x, top.y, top.z);
        g.computeVertexNormals();
        frondParts.push(g.toNonIndexed());
      }
    }
    if (spots.length) {
      const bark = new THREE.MeshStandardNodeMaterial({ roughness: 0.9 });
      bark.colorNode = mix(color(0x8a6a48), color(0xc4a074), smoothstep(0.3, 0.7, fract(positionWorld.y.mul(2.2))));
      const trunk = new THREE.Mesh(mergeGeometries(trunkParts.map((g) => { g.deleteAttribute('uv'); return g; })), bark);
      const frondMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.8, side: THREE.DoubleSide });
      frondMat.colorNode = mix(color(0x2f7f3a), color(0x8ccf4c), mx_noise_float(positionWorld.mul(1.2)).mul(0.3).add(0.6));
      frondMat.emissiveNode = vec3(0.02, 0.05, 0.01);
      const fr = new THREE.Mesh(mergeGeometries(frondParts), frondMat);
      seeThrough(bark); seeThrough(frondMat);
      for (const o of [trunk, fr]) { o.castShadow = true; o.receiveShadow = true; scene.add(o); }
    }
  }

  // ---- Distant mountain ranges ----------------------------------------------------------------------
  {
    const mat = new THREE.MeshStandardNodeMaterial({ roughness: 1, flatShading: true });
    const hy = attribute('hf', 'float');
    const n = mx_noise_float(positionWorld.mul(0.02)).mul(0.5).add(0.5);
    const rock = mix(color(0x8a86a8), color(0xc6a99a), n.mul(0.6).add(normalWorld.y.mul(0.3)));
    const snow = smoothstep(0.68, 0.74, hy.add(n.mul(0.1)).add(normalWorld.y.mul(0.1)));
    mat.colorNode = mix(mix(color(0x6f8f7a), rock, smoothstep(0.15, 0.4, hy)), vec3(0.98, 0.97, 1.0), snow);
    for (const [R, Hmax, seed] of [[330, 120, 3], [520, 200, 11]]) {
      const N = 180, rows = 6;
      const pos: number[] = [], hf: number[] = [];
      const cx = 10, cz = -100;
      const vert = (i: number, j: number): [number, number, number, number] => {
        const a = (i / N) * Math.PI * 2;
        const sea = smoothstep01((Math.sin(a) - 0.25) / 0.5); // +z side opens onto the ocean
        const prof = Math.abs(noise2(a * 6 + seed, 0.5)) * 0.6 + Math.abs(noise2(a * 17 + seed, 2.5)) * 0.3 + noise2(a * 41, seed) * 0.08;
        const peak = Hmax * (0.35 + prof) * (1 - sea * 0.85);
        const t = j / rows;
        const rr = R + (1 - t) * Hmax * 0.6 + noise2(i * 0.7, j * 1.3 + seed) * 6;
        const y = -15 + (peak + 15) * Math.pow(t, 0.9) + (j > 0 && j < rows ? noise2(i * 0.9 + seed, j) * 5 : 0);
        return [cx + Math.cos(a) * rr, y, cz + Math.sin(a) * rr, t];
      };
      for (let i = 0; i < N; i++) {
        for (let j = 0; j < rows; j++) {
          const a = vert(i, j), b = vert(i + 1, j), c = vert(i + 1, j + 1), d = vert(i, j + 1);
          for (const v of [a, c, b, a, d, c]) { pos.push(v[0], v[1], v[2]); hf.push(v[3]); }
        }
      }
      const g = new THREE.BufferGeometry();
      g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
      g.setAttribute('hf', new THREE.Float32BufferAttribute(hf, 1));
      g.computeVertexNormals();
      const mesh = new THREE.Mesh(g, mat);
      mesh.frustumCulled = false;
      scene.add(mesh);
    }
  }

  return { update(dt) { for (const u of updaters) u(dt); } };
}
