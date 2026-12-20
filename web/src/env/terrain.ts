import * as THREE from 'three/webgpu';
import { attribute, clamp, color, float, mix, mx_noise_float, normalWorld, positionWorld, sin, smoothstep, time, vec3 } from 'three/tsl';
import { POOLS, regionAt } from '../game/level';
import { FALLS, X0, X1, Z0, Z1, allOpen, beachSide, grassColor, heightAt, pathDist, smoothstep01, strataColor } from './shared';

/**
 * The valley floor and canyon walls as one height-field mesh. The CPU bakes a few masks per vertex
 * (wall, sand, worn path, wet shore, ambient occlusion); the shader paints them in world space with
 * noisy, brush-like transitions: meadow greens, layered sandstone strata, grass caps on ledges.
 */
export function buildTerrain(scene: THREE.Scene): THREE.Mesh {
  const g = buildTerrainSteps(scene);
  let r = g.next();
  while (!r.done) r = g.next();
  return r.value;
}

/** The same build as steps: each `yield` is a safe place to give the main thread back (startup keeps animating). */
export function* buildTerrainSteps(scene: THREE.Scene): Generator<void, THREE.Mesh, void> {
  const STEP = 1.1;
  const nx = Math.round((X1 - X0) / STEP), nz = Math.round((Z1 - Z0) / STEP);
  const geo = new THREE.PlaneGeometry(X1 - X0, Z1 - Z0, nx, nz);
  geo.rotateX(-Math.PI / 2);
  geo.translate((X0 + X1) / 2, 0, (Z0 + Z1) / 2);
  geo.deleteAttribute('uv');
  const p = geo.attributes.position;
  const H = new Float32Array(p.count);
  for (let i = 0; i < p.count; i++) { H[i] = heightAt(p.getX(i), p.getZ(i)); p.setY(i, H[i]); if ((i & 4095) === 4095) yield; }
  geo.computeVertexNormals();

  // Masks: x = wall (outside walkable), y = sand, z = worn path, w = ambient occlusion.
  const mask = new Float32Array(p.count * 4);
  const wet = new Float32Array(p.count);
  const W = nx + 1;
  for (let i = 0; i < p.count; i++) {
    if ((i & 1023) === 1023) yield;
    const x = p.getX(i), z = p.getZ(i), y = H[i];
    const r = regionAt(x, z, allOpen);
    const wall = smoothstep01((r.d + 0.2) / 1.4);
    const b = beachSide(x, z);
    const sand = r.d <= 0.3 ? b * smoothstep01((z + 4) / 6) : (b > 0.3 && y < 1.4 ? Math.min(1, b * 1.4) : 0);
    const path = r.d <= 1 ? smoothstep01(-pathDist(x, z) / 1.6) : 0;
    // concavity AO: compare with the neighbourhood (cliff feet and gullies go darker)
    const ix = i % W, iz = Math.floor(i / W);
    let sum = 0, cnt = 0;
    for (const [ox, oz] of [[-3, 0], [3, 0], [0, -3], [0, 3], [-2, -2], [2, 2], [-2, 2], [2, -2]]) {
      const jx = ix + ox, jz = iz + oz;
      if (jx < 0 || jz < 0 || jx >= W || jz > nz) continue;
      sum += H[jz * W + jx]; cnt++;
    }
    const conc = cnt ? sum / cnt - y : 0;
    let ao = 1 - THREE.MathUtils.clamp(conc * 0.09, 0, 0.45);
    // walkable ground darkens slightly right at the foot of the walls
    if (r.d <= 0) ao *= 1 - 0.18 * smoothstep01((r.d + 2.5) / 2.5);
    // damp ground around pools and the falls basin
    let w = 0;
    for (const pl of POOLS) { const d = Math.hypot(x - pl.x, z - pl.z) - pl.r; w = Math.max(w, 1 - smoothstep01(d / 1.3)); }
    const fx = x - FALLS.x, fz = z - FALLS.z;
    w = Math.max(w, Math.exp(-((fx * FALLS.dx + fz * FALLS.dz - 2) ** 2 + (fx * FALLS.px + fz * FALLS.pz) ** 2) / 22));
    mask.set([wall, sand, path, ao], i * 4);
    wet[i] = w;
  }
  geo.setAttribute('mask', new THREE.BufferAttribute(mask, 4));
  geo.setAttribute('wet', new THREE.BufferAttribute(wet, 1));

  const mat = new THREE.MeshStandardNodeMaterial({ roughness: 0.95, metalness: 0 });
  const m = attribute('mask', 'vec4');
  const wp = positionWorld;
  const ny = normalWorld.y;
  const nA = mx_noise_float(vec3(wp.x.mul(0.35), wp.y.mul(0.35), wp.z.mul(0.35))); // brush breakup
  const nB = mx_noise_float(vec3(wp.x.mul(1.3), 0.0, wp.z.mul(1.3)));

  // meadow, with a soft lighter sheen where it faces the sun
  const meadow = grassColor(wp);
  const grass = meadow.mul(nB.mul(0.05).add(1.0));
  // worn path: packed warm earth with pebble speckle
  const dirt = mix(color(0xc4884f), color(0xe0ac70), nB.mul(0.5).add(0.5)).mul(smoothstep(0.55, 0.75, nB).mul(-0.12).add(1.0));
  const ripple = sin(wp.x.mul(0.9).add(wp.z.mul(0.35)).add(nA.mul(4.0))).mul(0.5).add(0.5);
  const sandC = mix(color(0xe8c88e), color(0xf7e2b0), nA.mul(0.5).add(0.5)).mul(ripple.mul(0.08).add(0.94));
  const rock = strataColor(wp, ny);

  let c = grass;
  c = mix(c, dirt, smoothstep(0.35, 0.65, m.z.add(nA.mul(0.22))));
  c = mix(c, sandC, smoothstep(0.3, 0.6, m.y.add(nA.mul(0.15))));
  // walls: rock on steep faces, grass caps on ledges and plateaus (noisy edge like a brush stroke)
  const rockAmt = m.x.mul(smoothstep(0.84, 0.7, ny.add(nA.mul(0.07))));
  const capGrass = meadow.mul(vec3(1.05, 1.02, 0.92));
  c = mix(c, capGrass, m.x.mul(float(1).sub(rockAmt)).mul(float(1).sub(m.y)));
  c = mix(c, rock, rockAmt);
  // damp shore around pools and under the falls
  const wetM = attribute('wet', 'float');
  c = mix(c, c.mul(vec3(0.62, 0.72, 0.74)), smoothstep(0.25, 0.75, wetM.add(nA.mul(0.15))).mul(0.8));
  // sea edge: wet sand, then a white foam line lapping in and out, then sandy shallows under water
  const lap = sin(time.mul(1.1).add(wp.x.mul(0.15))).mul(0.12);
  const shoreY = wp.y.add(0.7).sub(lap);
  c = mix(c, c.mul(0.75), smoothstep(0.6, 0.1, shoreY).mul(m.y));
  c = mix(c, vec3(1.0, 1.0, 0.98), smoothstep(0.0, 0.06, shoreY).mul(smoothstep(0.22, 0.1, shoreY)).mul(m.y).mul(0.9));
  c = mix(c, mix(color(0x5fc7c2), color(0x2a8fb0), smoothstep(0.0, -2.5, shoreY)), smoothstep(0.0, -0.4, shoreY).mul(m.y));
  // Stormheart: violet scorch creeping across the summit
  const scorch = smoothstep(-175.0, -200.0, wp.z).mul(smoothstep(0.1, 0.5, mx_noise_float(vec3(wp.x.mul(0.08), 1.7, wp.z.mul(0.08)))));
  c = mix(c, c.mul(vec3(0.8, 0.7, 1.05)), scorch.mul(0.5));
  mat.colorNode = clamp(c.mul(m.w), 0.0, 2.0);
  const terrain = new THREE.Mesh(geo, mat);
  terrain.receiveShadow = true; terrain.castShadow = true;
  scene.add(terrain);
  return terrain;
}
