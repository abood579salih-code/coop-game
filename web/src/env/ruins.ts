import * as THREE from 'three/webgpu';
import { seeThrough } from '../game/materials';
import { attribute, clamp, color, mix, mx_fractal_noise_float, mx_noise_float, normalWorld, positionWorld, smoothstep, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { ISLANDS, PILLARS } from '../game/level';
import { ARCH, grassColor, heightAt, propFromGeometry, rockGeometry, smoothstep01 } from './shared';

/**
 * Old marble ruins: fluted columns with plinths and capitals (gold neck band), a broken arch of
 * chunky voussoirs at Pillar Court, tumbled wall runs and fallen drums. Everything static is merged
 * into one mesh per material.
 */
function marbleMaterial(): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.7, metalness: 0 });
  const wp = positionWorld, ny = normalWorld.y;
  const n = mx_fractal_noise_float(wp.mul(0.5), 2, 2.0, 0.5).mul(0.5).add(0.5);
  const veins = smoothstep(0.47, 0.5, mx_noise_float(vec3(wp.x.mul(0.8).add(wp.y.mul(0.5)), wp.y.mul(1.6), wp.z.mul(0.8))).mul(0.5).add(0.5)).mul(smoothstep(0.53, 0.5, mx_noise_float(vec3(wp.x.mul(0.8).add(wp.y.mul(0.5)), wp.y.mul(1.6), wp.z.mul(0.8))).mul(0.5).add(0.5)));
  let c = mix(color(0xcfc0a6), color(0xf4ecdc), n);
  c = mix(c, color(0xb8a896), veins.mul(0.18));
  const ao = attribute('ao', 'float');
  // grime rising from the ground, moss on top faces and in the grime
  c = mix(c.mul(vec3(0.78, 0.74, 0.66)), c, smoothstep(0.55, 1.0, ao));
  const moss = smoothstep(0.75, 0.95, ny.add(mx_noise_float(wp.mul(0.9)).mul(0.45)).sub(0.1)).add(smoothstep(0.75, 0.55, ao.add(n.mul(0.15))).mul(0.8));
  c = mix(c, grassColor(wp).mul(0.85), clamp(moss, 0.0, 1.0).mul(0.85));
  m.colorNode = c.mul(ao.mul(0.35).add(0.65));
  return seeThrough(m);
}

function fluted(h: number, r0: number, r1: number): THREE.BufferGeometry {
  const g = new THREE.CylinderGeometry(r1, r0, h, 32, 4);
  const p = g.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), z = p.getZ(i), a = Math.atan2(z, x);
    const f = 1 - 0.07 * Math.max(0, Math.cos(a * 16));
    p.setXYZ(i, x * f, p.getY(i), z * f);
  }
  g.translate(0, h / 2, 0);
  g.computeVertexNormals();
  return g.toNonIndexed();
}

export function buildRuins(scene: THREE.Scene, rnd: () => number): void {
  const parts: THREE.BufferGeometry[] = [];
  const gold: THREE.BufferGeometry[] = [];
  const box = (w: number, h: number, d: number, bevel = 0.14) => {
    const g = rockGeometry(rnd, { seg: 2, bevel, taper: 0, lump: 0, flatTop: 9 });
    g.scale(w / 2, h / 2, d / 2);
    g.deleteAttribute('ao');
    return g.toNonIndexed();
  };
  const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), P = new THREE.Vector3(), E = new THREE.Euler();
  /** bakes transform + ground grime (ao) into a part */
  const put = (g: THREE.BufferGeometry, x: number, y: number, z: number, rx: number, ry: number, rz: number, ground: number, list = parts) => {
    M.compose(P.set(x, y, z), Q.setFromEuler(E.set(rx, ry, rz)), S.set(1, 1, 1));
    g = g.clone();
    if (g.attributes.uv) g.deleteAttribute('uv');
    g.applyMatrix4(M);
    const pp = g.attributes.position;
    const ao = new Float32Array(pp.count);
    for (let i = 0; i < pp.count; i++) ao[i] = 0.5 + 0.5 * smoothstep01((pp.getY(i) - ground) / 1.8);
    g.setAttribute('ao', new THREE.BufferAttribute(ao, 1));
    list.push(g);
    if (list === parts) propFromGeometry(g, 0.8, ground); // drums, fallen stones, wall runs, arch legs block walking
  };
  const neckBand = new THREE.TorusGeometry(1, 0.09, 6, 32).rotateX(Math.PI / 2).toNonIndexed();
  /** a full column on the ground at y0 */
  const column = (x: number, z: number, y0: number, r: number, h: number, broken: boolean, yaw: number) => {
    put(box(r * 2.9, 0.35, r * 2.9), x, y0 + 0.17, z, 0, yaw, 0, y0);
    put(box(r * 2.5, 0.35, r * 2.5), x, y0 + 0.5, z, 0, yaw, 0, y0);
    const shaftH = broken ? h * (0.45 + rnd() * 0.3) : h;
    const shaft = fluted(shaftH, r, r * 0.88);
    put(shaft, x, y0 + 0.67, z, 0, yaw, 0, y0);
    if (!broken) {
      const top = y0 + 0.67 + shaftH;
      const flare = new THREE.CylinderGeometry(r * 1.32, r * 0.9, 0.4, 24, 1).translate(0, 0.2, 0).toNonIndexed();
      put(flare, x, top, z, 0, 0, 0, y0);
      put(box(r * 2.5, 0.6, r * 2.5, 0.12), x, top + 0.68, z, 0, yaw, 0, y0);
      const band = neckBand.clone().scale(r * 0.92, 1, r * 0.92);
      put(band, x, top - 0.18, z, 0, 0, 0, y0, gold);
    } else {
      // jagged break on top
      const cap = new THREE.ConeGeometry(r * 0.9, 0.7, 9, 1);
      const cp = cap.attributes.position;
      for (let i = 0; i < cp.count; i++) if (cp.getY(i) > 0) cp.setXYZ(i, cp.getX(i) + (rnd() - 0.5) * r, cp.getY(i) - rnd() * 0.3, cp.getZ(i) + (rnd() - 0.5) * r);
      cap.computeVertexNormals();
      put(cap.toNonIndexed(), x, y0 + 0.67 + shaftH + 0.3, z, 0, rnd() * 6, 0, y0);
      // fallen drums nearby
      const drumA = rnd() * 6.28;
      for (let k = 0; k < 2; k++) {
        const dx = x + Math.cos(drumA) * (r * 2.2 + k * 1.6), dz = z + Math.sin(drumA) * (r * 2.2 + k * 1.6);
        put(fluted(1.3, r * 0.9, r * 0.9).translate(0, -0.65, 0), dx, y0 + r * 0.82, dz, Math.PI / 2, drumA + Math.PI / 2 + (rnd() - 0.5) * 0.4, 0, y0);
      }
    }
  };
  for (const p of PILLARS) {
    if (p.hidden) continue;
    const isl = ISLANDS[p.island];
    column(p.x, p.z, isl.y, p.r * 0.62, p.h, rnd() < 0.35, rnd() * 6);
  }

  // The broken arch at Pillar Court: two columns and a half-fallen ring of voussoirs, east rim.
  {
    const { isl, x: cx, z: cz, tx, tz } = ARCH; // tangent (tx, tz): the arch spans along it
    const span = 5.2, colH = 7.0, cr = 1.35;
    const yL = Math.min(heightAt(cx - tx * span, cz - tz * span), isl.y + 1.2) - 0.2;
    const yR = Math.min(heightAt(cx + tx * span, cz + tz * span), isl.y + 1.2) - 0.2;
    const yaw = Math.atan2(tx, tz);
    column(cx - tx * span, cz - tz * span, yL, cr, colH, false, yaw);
    column(cx + tx * span, cz + tz * span, yR, cr, colH * 0.8, true, yaw);
    const springY = yL + 0.67 + colH + 1.3;
    const N = 11;
    for (let k = 0; k < N - 4; k++) {
      const th = Math.PI - ((k + 0.5) / N) * Math.PI; // from the left column up over the top
      const bx = Math.cos(th) * span, by = Math.sin(th) * span;
      const tv = new THREE.Vector3(tx, 0, tz), up = new THREE.Vector3(0, 1, 0);
      const radial = tv.clone().multiplyScalar(Math.cos(th)).addScaledVector(up, Math.sin(th));
      const arcT = tv.clone().multiplyScalar(-Math.sin(th)).addScaledVector(up, Math.cos(th));
      const nrm = new THREE.Vector3().crossVectors(arcT, radial);
      M.makeBasis(arcT, radial, nrm).setPosition(cx + tx * bx, springY + by, cz + tz * bx);
      const gg = box(1.65, 1.9, 2.6, 0.16);
      gg.applyMatrix4(M);
      const pp = gg.attributes.position, ao = new Float32Array(pp.count);
      for (let i = 0; i < pp.count; i++) ao[i] = 0.8 + 0.2 * smoothstep01((pp.getY(i) - springY) / 2);
      gg.setAttribute('ao', new THREE.BufferAttribute(ao, 1));
      parts.push(gg);
    }
    // fallen voussoirs in the grass below the gap
    for (let k = 0; k < 3; k++) {
      const fx = cx + tx * (2 + k * 1.3) + (rnd() - 0.5) * 1.5, fz = cz + tz * (2 + k * 1.3) + (rnd() - 0.5) * 1.5;
      put(box(1.25, 1.45, 1.6, 0.12), fx, heightAt(fx, fz) + 0.4, fz, (rnd() - 0.5) * 0.8, rnd() * 6, 1.2 + rnd(), heightAt(fx, fz));
    }
  }

  // Tumbled wall runs on the rims of Pillar Court and The Rise.
  const wallRun = (isl: (typeof ISLANDS)[number], a0: number, a1: number, rows: number) => {
    const R = isl.r + 1.6;
    const n = Math.round(((a1 - a0) * R) / 1.5);
    for (let k = 0; k < n; k++) {
      const a = a0 + ((k + 0.5) / n) * (a1 - a0);
      const x = isl.x + Math.cos(a) * R, z = isl.z + Math.sin(a) * R;
      const gy = Math.min(heightAt(x, z), isl.y + 0.6);
      const hgt = Math.max(1, Math.round(rows * (0.4 + 0.6 * Math.abs(Math.sin(k * 1.7 + a0 * 3)))));
      for (let j = 0; j < hgt; j++) {
        if (j > 0 && rnd() < 0.2) break;
        put(box(1.45, 0.75, 0.95, 0.1), x + (rnd() - 0.5) * 0.15, gy + 0.3 + j * 0.76, z + (rnd() - 0.5) * 0.15, 0, -a + (rnd() - 0.5) * 0.12 + (j % 2) * 0.05, (rnd() - 0.5) * 0.05, gy);
      }
    }
  };
  wallRun(ISLANDS[2], 0.55, 1.05, 3);
  wallRun(ISLANDS[2], -0.75, -0.3, 2);
  wallRun(ISLANDS[3], 2.6, 3.4, 3);
  wallRun(ISLANDS[3], -0.5, 0.1, 2);
  wallRun(ISLANDS[4], 3.6, 4.2, 2);

  const marble = new THREE.Mesh(mergeGeometries(parts), marbleMaterial());
  marble.castShadow = true; marble.receiveShadow = true;
  scene.add(marble);
  const goldMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.4, metalness: 0.35, color: 0xe0a940 });
  const g = new THREE.Mesh(mergeGeometries(gold), goldMat);
  scene.add(g);
}
