import * as THREE from 'three/webgpu';
import { clamp, color, float, floor, fract, mix, mx_fractal_noise_float, mx_noise_float, sin, smoothstep, vec3 } from 'three/tsl';
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';
import { BRIDGES, ISLANDS, addProp, noise2, regionAt, segT } from '../game/level';

/**
 * Shared environment helpers: the visual height field (same walkable ground as level.ts, plus the
 * cliffs, beach and carved details outside it), the light direction, and colour functions that
 * terrain, grass and rocks all use so everything sits in one painted palette.
 */

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export type N = any; // TSL node (the bundled typings are too loose to be useful for helper signatures)

/** Direction toward the sun: right of the main route, slightly behind, mid-afternoon height. */
export const SUN_DIR = new THREE.Vector3(0.66, 0.56, 0.5).normalize();
export const sunDirNode = vec3(SUN_DIR.x, SUN_DIR.y, SUN_DIR.z);

export const X0 = -100, X1 = 125, Z0 = -330, Z1 = 70; // world bounds (areas were grown 1.25x, see level.ts GROW)
export const allOpen = (): boolean => true;

export function smoothstep01(t: number): number { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); }

/** 1 on the beach / sea side of the landing cove. */
export function beachSide(x: number, z: number): number { return smoothstep01((z - 2) / 10) * smoothstep01(1 - Math.abs(x) / 70); }

/** Signed distance to the worn middle of the nearest path (negative = on the dirt). */
export function pathDist(x: number, z: number): number {
  let d = 1e9;
  for (const b of BRIDGES) {
    const t = segT(x, z, b.ax, b.az, b.bx, b.bz);
    d = Math.min(d, Math.hypot(x - (b.ax + (b.bx - b.ax) * t), z - (b.az + (b.bz - b.az) * t)) - b.w * 0.26);
  }
  return d;
}

/** The waterfall that spills down the west cliff into Tide Pools. */
export const FALLS = (() => {
  const isl = ISLANDS[1];
  const a = Math.atan2(-0.32, -1); // west, slightly south
  const dx = Math.cos(a), dz = Math.sin(a);
  return { isl, dx, dz, px: -dz, pz: dx, x: isl.x + dx * isl.r, z: isl.z + dz * isl.r };
})();

/** The broken arch on the east rim of Pillar Court (kept clear of rocks and trees). */
export const ARCH = (() => {
  const isl = ISLANDS[2];
  const a = 0.12, R = isl.r + 1.6;
  return { isl, x: isl.x + Math.cos(a) * R, z: isl.z + Math.sin(a) * R, tx: -Math.sin(a), tz: Math.cos(a) };
})();
export const nearArch = (x: number, z: number, r = 7.5): boolean => (x - ARCH.x) ** 2 + (z - ARCH.z) ** 2 < r * r;

/** Visual ground height: walkable areas are exact; outside them, terraced canyon walls. */
export function heightAt(x: number, z: number): number {
  const r = regionAt(x, z, allOpen);
  if (r.d <= 0) return r.y;
  const cliffT = smoothstep01(r.d / 5);
  const ridge = 10 + noise2(x * 0.035, z * 0.035) * 6 + noise2(x * 0.12, z * 0.12) * 2.2;
  let c = cliffT * ridge + Math.max(0, r.d - 6) * 0.35 + smoothstep01((r.d - 14) / 30) * 16;
  // soft terraces: broad ledges and steeper risers, the layered-mesa look
  const T = 3.4, k = c / T, f = k - Math.floor(k);
  const terr = (Math.floor(k) + smoothstep01((f - 0.35) / 0.65)) * T;
  c = c + (terr - c) * 0.7 * smoothstep01((r.d - 1.5) / 3);
  // waterfall gully: a notch cut into the wall above the falls, and a plunge basin at its foot
  const fx = x - FALLS.x, fz = z - FALLS.z;
  const along = fx * FALLS.dx + fz * FALLS.dz, across = fx * FALLS.px + fz * FALLS.pz;
  if (along > -2 && along < 26) {
    const w = Math.exp(-(across * across) / 7) * smoothstep01((along + 2) / 3);
    c -= w * (2.2 + smoothstep01((along - 6) / 10) * 1.5);
    const basin = Math.exp(-((along - 2.2) ** 2 + across * across * 0.55) / 5);
    c = c * (1 - basin) - basin * 0.9;
  }
  const cliff = r.y + c;
  const beach = r.y - smoothstep01(r.d / 9) * 3.2;
  const b = beachSide(x, z);
  return cliff * (1 - b) + beach * b;
}

/** Moves vertices by a per-position random offset (keeps shared corners together). */
export function jitter(g: THREE.BufferGeometry, amt: number, rnd: () => number): void {
  const p = g.attributes.position;
  const seen = new Map<string, [number, number, number]>();
  for (let i = 0; i < p.count; i++) {
    const key = `${p.getX(i).toFixed(3)},${p.getY(i).toFixed(3)},${p.getZ(i).toFixed(3)}`;
    let d = seen.get(key);
    if (!d) { d = [(rnd() - 0.5) * amt, (rnd() - 0.5) * amt, (rnd() - 0.5) * amt]; seen.set(key, d); }
    p.setXYZ(i, p.getX(i) + d[0], p.getY(i) + d[1], p.getZ(i) + d[2]);
  }
  g.computeVertexNormals();
}

/**
 * Chunky stylized rock: a rounded box (broad flat faces, soft bevelled edges) pushed around by
 * low-frequency noise and tapered toward the top. Unit size ~2 before scaling.
 * Bakes a per-vertex 'ao' attribute (darker underneath).
 */
export function rockGeometry(rnd: () => number, o: { seg?: number; bevel?: number; taper?: number; lump?: number; flatTop?: number } = {}): THREE.BufferGeometry {
  const { seg = 4, bevel = 0.28, taper = 0.25, lump = 0.28, flatTop = 0.65 } = o;
  let g: THREE.BufferGeometry = new THREE.BoxGeometry(2, 2, 2, seg, seg, seg);
  g.deleteAttribute('normal'); g.deleteAttribute('uv');
  g = mergeVertices(g);
  const p = g.attributes.position;
  const inner = 1 - bevel;
  const ox = rnd() * 50, oz = rnd() * 50;
  const v = new THREE.Vector3(), q = new THREE.Vector3();
  for (let i = 0; i < p.count; i++) {
    v.fromBufferAttribute(p, i);
    q.set(THREE.MathUtils.clamp(v.x, -inner, inner), THREE.MathUtils.clamp(v.y, -inner, inner), THREE.MathUtils.clamp(v.z, -inner, inner));
    const d = v.sub(q);
    if (d.lengthSq() > 1e-8) d.setLength(bevel);
    v.copy(q).add(d);
    const n = noise2(v.x * 0.9 + ox, v.z * 0.9 + v.y * 0.7 + oz) * lump;
    v.multiplyScalar(1 + n);
    const t = (v.y + 1) * 0.5;
    v.x *= 1 - taper * t; v.z *= 1 - taper * t * 0.8;
    if (v.y > flatTop) v.y = flatTop + (v.y - flatTop) * 0.35; // broad top face
    p.setXYZ(i, v.x, v.y, v.z);
  }
  g.computeVertexNormals();
  const ao = new Float32Array(p.count);
  for (let i = 0; i < p.count; i++) ao[i] = 0.55 + 0.45 * smoothstep01((p.getY(i) + 1.1) / 1.6);
  g.setAttribute('ao', new THREE.BufferAttribute(ao, 1));
  return g;
}

// ---- Palette (TSL) --------------------------------------------------------------------------

/** Painterly meadow colour at a world position: big soft patches of warm and cool greens. */
export function grassColor(wp: N): N {
  const big = mx_fractal_noise_float(vec3(wp.x.mul(0.03), 0.0, wp.z.mul(0.03)), 2, 2.0, 0.5).mul(0.5).add(0.5);
  const mid = mx_noise_float(vec3(wp.x.mul(0.13), 3.1, wp.z.mul(0.13))).mul(0.5).add(0.5);
  let c = mix(color(0x3f8f3c), color(0x86c24a), smoothstep(0.25, 0.75, big));
  c = mix(c, color(0xb3c552), smoothstep(0.62, 0.8, mid).mul(0.55)); // sun-dried yellow patches
  c = mix(c, color(0x2f7a4a), smoothstep(0.38, 0.2, mid).mul(0.35)); // cool clover patches
  // the storm summit is darker and bluer
  const storm = smoothstep(-160.0, -195.0, wp.z);
  return mix(c, c.mul(vec3(0.72, 0.8, 0.95)), storm.mul(0.6));
}

/** Layered sandstone, banded by world height so cliffs and rocks line up. */
export function strataColor(wp: N, ny: N): N {
  const warp = mx_noise_float(vec3(wp.x.mul(0.045), wp.y.mul(0.02), wp.z.mul(0.045))).mul(1.6);
  const yy = wp.y.add(warp).mul(0.42);
  const layer = floor(yy), band = fract(yy);
  const pick = fract(sin(layer.mul(12.9898)).mul(43758.5453));
  const tones = mix(mix(color(0xb36a42), color(0xd99760), smoothstep(0.0, 0.5, pick)), color(0xeec08a), smoothstep(0.55, 1.0, pick));
  // dark crevice under each ledge, sunlit lip on top
  const crev = smoothstep(0.0, 0.16, band).mul(0.35).add(0.65);
  const lip = smoothstep(0.82, 1.0, band).mul(0.12);
  const fine = mx_noise_float(wp.mul(0.6)).mul(0.06);
  let c = tones.mul(crev).add(lip).add(fine);
  c = mix(c, c.mul(1.12).add(vec3(0.03, 0.02, 0.0)), smoothstep(0.4, 0.9, ny)); // lighter ledges
  return clamp(c, 0.0, 1.5);
}

/** Cool weathered stone for boulders and ruins' rubble (warm top, lilac-grey sides). */
export function stoneColor(wp: N, ny: N): N {
  const n = mx_fractal_noise_float(wp.mul(0.45), 2, 2.0, 0.5).mul(0.5).add(0.5);
  const side = mix(color(0x9a8a86), color(0xc4b2a0), n);
  const top = mix(color(0xe2cda6), color(0xf2e2c2), n);
  return mix(side, top, smoothstep(0.2, 0.85, ny.add(n.mul(0.2))));
}

export const one = float(1);

const propBox = new THREE.Box3();
/**
 * Registers solid scenery with the collision (level.ts addProp): one circle per piece, from its bounding box in
 * world space. `shrink` trims the circle to the solid core (lumpy rocks, tilted slabs, cone-shaped pines).
 * Pieces wholly overhead (above `ground + 1.9`) are skipped: you walk under them.
 */
export function propsFromInstances(geo: THREE.BufferGeometry, mats: THREE.Matrix4[], shrink = 0.8, ground?: number): void {
  if (!geo.boundingBox) geo.computeBoundingBox();
  for (const m of mats) propFromBox(propBox.copy(geo.boundingBox!).applyMatrix4(m), shrink, ground);
}
/** Same for a piece already baked into world space. */
export function propFromGeometry(g: THREE.BufferGeometry, shrink = 0.8, ground?: number): void {
  g.computeBoundingBox();
  propFromBox(propBox.copy(g.boundingBox!), shrink, ground);
}
function propFromBox(b: THREE.Box3, shrink: number, ground?: number): void {
  if (ground !== undefined && b.min.y > ground + 1.9) return;
  const r = (Math.max(b.max.x - b.min.x, b.max.z - b.min.z) / 2) * shrink;
  addProp((b.min.x + b.max.x) / 2, (b.min.z + b.max.z) / 2, r, b.min.y, b.max.y);
}
