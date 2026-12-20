import * as THREE from 'three/webgpu';
import { color, mix, mx_fractal_noise_float, mx_noise_float, normalWorld, positionWorld, smoothstep, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { seeThrough } from '../game/materials';
import { ISLANDS, LEVEL, PLATFORMS } from '../game/level';
import { grassColor, propFromGeometry, rockGeometry, strataColor } from './shared';

/**
 * Raised ground (PLATFORMS in game/level.ts): rock shelves, ruin rooftops, ice floes.
 * Flat walkable tops exactly at the platform height; sides sink a little into the floor. Tops get grass
 * (valley) or snow (frost) so the walkable surface reads at a glance; sheer faces (climb: false) get
 * darker, smoother sides so players can tell which ones they can't mantle. One merged mesh per look.
 */
export function buildPlatforms(scene: THREE.Scene): void {
  const frost = LEVEL.index === 1;
  let seed = 31;
  const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
  const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), P = new THREE.Vector3(), E = new THREE.Euler();
  const bake = (g: THREE.BufferGeometry, x: number, y: number, z: number, ry: number) => {
    M.compose(P.set(x, y, z), Q.setFromEuler(E.set(0, ry, 0)), S.set(1, 1, 1));
    g = g.index ? g.toNonIndexed() : g;
    for (const k of Object.keys(g.attributes)) if (k !== 'position') g.deleteAttribute(k);
    g.applyMatrix4(M);
    g.computeVertexNormals();
    return g;
  };
  /** A chunky block whose top face is flat at y = 0 (so it can be placed by its top). */
  const block = (w: number, h: number, d: number, lump = 0.1) => {
    const g = rockGeometry(rnd, { seg: 4, bevel: 0.18, taper: 0.1, lump: lump * 1.6, flatTop: 9 });
    g.computeBoundingBox();
    const bb = g.boundingBox!;
    g.translate(0, -bb.max.y, 0);
    g.scale(w / (bb.max.x - bb.min.x), h / (bb.max.y - bb.min.y), d / (bb.max.z - bb.min.z));
    return g;
  };
  const groups: Record<string, THREE.BufferGeometry[]> = { rock: [], sheer: [], ruin: [], ice: [] };
  for (const p of PLATFORMS) {
    const base = ISLANDS[p.island].y, top = base + p.h, H = p.h + 0.8, key = p.kind === 'ice' ? 'ice' : p.climb === false && p.kind === 'rock' ? 'sheer' : p.kind === 'ruin' ? 'ruin' : 'rock';
    const w = p.r ? p.r * 2 : p.w!, d = p.r ? p.r * 2 : p.d!;
    if (p.kind === 'ruin') {
      // stacked courses of cut stone, a little narrower toward the top, the top course flush with the roof
      const rows = Math.max(1, Math.round(H / 1.1));
      for (let i = 0; i < rows; i++) {
        const hh = H / rows, grow = Math.min(0.3, i * 0.06); // lower courses step out a little (within the collider's reach)
        groups.ruin.push(bake(block(w + 0.1 + grow, hh * 1.02, d + 0.1 + grow, 0.03), p.x, top - i * hh, p.z, p.yaw ?? 0));
      }
    } else groups[key].push(bake(block(w + 0.15, H, d + 0.15, p.kind === 'ice' ? 0.04 : 0.14), p.x, top, p.z, p.yaw ?? 0));
    // a few loose stones at the foot so it sits in the ground
    if (p.kind !== 'ice' && !p.tier) for (let k = 0; k < 3; k++) {
      const a = rnd() * Math.PI * 2, rr = Math.max(w, d) / 2 + 0.3;
      const st = bake(block(0.5 + rnd() * 0.5, 0.4 + rnd() * 0.3, 0.5 + rnd() * 0.4, 0.2), p.x + Math.cos(a) * rr, base + 0.25, p.z + Math.sin(a) * rr, rnd() * 3);
      propFromGeometry(st, 0.8, base);
      groups[key === 'sheer' ? 'sheer' : key].push(st);
    }
  }
  const wp = positionWorld, ny = normalWorld.y;
  const topMask = smoothstep(0.62, 0.8, ny);
  const cover = frost ? mix(color(0xd9e2f5), color(0xffffff), mx_noise_float(wp.mul(0.6)).mul(0.5).add(0.5)) : grassColor(wp);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const mat = (side: any, rough: number) => {
    const m = new THREE.MeshStandardNodeMaterial({ roughness: rough, metalness: 0 });
    m.colorNode = mix(side, cover, topMask);
    return seeThrough(m);
  };
  const n = mx_fractal_noise_float(wp.mul(0.5), 2, 2.0, 0.5).mul(0.5).add(0.5);
  const rockSide = frost ? mix(color(0x58628c), color(0x8790b8), n) : strataColor(wp, ny);
  const sheerSide = frost ? mix(color(0x3e4670), color(0x5a6390), n) : mix(color(0x7a5848), color(0x9a7260), n);
  const ruinSide = mix(color(0xb9ad98), color(0xe6dcc8), n);
  const iceM = new THREE.MeshPhysicalNodeMaterial({ roughness: 0.15, metalness: 0, transparent: true, opacity: 0.9 });
  iceM.colorNode = mix(mix(color(0x86c8ee), color(0xd8f2ff), n), color(0xf4fbff), topMask.mul(0.7));
  iceM.emissiveNode = vec3(0.08, 0.2, 0.32);
  const mats: Record<string, THREE.Material> = { rock: mat(rockSide, 0.9), sheer: mat(sheerSide, 0.6), ruin: mat(ruinSide, 0.75), ice: iceM };
  for (const [k, list] of Object.entries(groups)) {
    if (!list.length) continue;
    const mesh = new THREE.Mesh(mergeGeometries(list), mats[k]);
    mesh.castShadow = true; mesh.receiveShadow = true;
    scene.add(mesh);
  }
}
