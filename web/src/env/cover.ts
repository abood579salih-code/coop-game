import * as THREE from 'three/webgpu';
import { color, mix, mx_fractal_noise_float, mx_noise_float, normalWorld, positionWorld, smoothstep, time, uniform, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { seeThrough } from '../game/materials';
import { ISLANDS, WALLS, type Wall, wallUp } from '../game/level';
import { rockGeometry } from './shared';

/**
 * Cover pieces drawn from WALLS (game/level.ts), following their state from game/cover.ts:
 * wood = log palisade (glows and chars while burning, leaves black stumps), stone = rough-cut block wall
 * (leaves a low rubble line when broken), metal = iron posts and plates with a copper rod (blue-white
 * pulse while charged), ice = leaning glassy slabs (sink away when melted, grow back when frozen).
 * One merged mesh per wall, so the whole set is a handful of draw calls.
 */
export interface CoverView { update(dt: number): void }

// eslint-disable-next-line @typescript-eslint/no-explicit-any
type U = any; // a float uniform (TSL typings are too strict for mixing it in)

function woodMat(heat: U, char: U): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.85, metalness: 0 });
  const wp = positionWorld;
  const grain = mx_noise_float(vec3(wp.x.mul(6), wp.y.mul(0.6), wp.z.mul(6))).mul(0.5).add(0.5);
  let c = mix(color(0x7a5232), color(0xa77a4c), grain);
  c = mix(c, color(0xd8cdb8), smoothstep(0.7, 0.95, normalWorld.y).mul(0.35)); // snow/sun-bleached tops
  c = mix(c, color(0x1c1410), char);
  m.colorNode = c;
  const flick = mx_noise_float(vec3(wp.x.mul(2), wp.y.mul(2).sub(time.mul(3)), wp.z.mul(2))).mul(0.5).add(0.5);
  m.emissiveNode = vec3(4.2, 1.3, 0.25).mul(heat).mul(flick.mul(flick).mul(1.6).add(0.1));
  return seeThrough(m);
}

function stoneMat(): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.8, metalness: 0 });
  const n = mx_fractal_noise_float(positionWorld.mul(0.7), 2, 2.0, 0.5).mul(0.5).add(0.5);
  let c = mix(color(0x8d8578), color(0xc9bfae), n);
  c = mix(c, color(0x6f8a4a), smoothstep(0.75, 0.95, normalWorld.y.add(n.mul(0.2))).mul(0.6));
  m.colorNode = c;
  return seeThrough(m);
}

function metalMat(charge: U): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.42, metalness: 0.3 });
  const n = mx_noise_float(positionWorld.mul(1.3)).mul(0.5).add(0.5);
  m.colorNode = mix(mix(color(0x6d7885), color(0x9fb0bf), normalWorld.y.mul(0.5).add(0.5)), color(0xa0643a), smoothstep(0.6, 0.85, n).mul(0.5)); // blue steel with rust
  const crawl = mx_noise_float(vec3(positionWorld.x.mul(3), positionWorld.y.mul(3).add(time.mul(9)), positionWorld.z.mul(3))).mul(0.5).add(0.5);
  m.emissiveNode = vec3(0.45, 0.85, 1.7).mul(charge).mul(smoothstep(0.58, 0.72, crawl).mul(2.2).add(0.12));
  return seeThrough(m);
}

function copperMat(charge: U): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.35, metalness: 0.35, color: 0xe39a55 });
  m.emissiveNode = vec3(0.9, 1.4, 2.4).mul(charge);
  return seeThrough(m);
}

function iceMat(): THREE.MeshPhysicalNodeMaterial {
  const m = new THREE.MeshPhysicalNodeMaterial({ roughness: 0.12, metalness: 0, transparent: true, opacity: 0.82 });
  const n = mx_fractal_noise_float(positionWorld.mul(1.1), 2, 2.0, 0.5).mul(0.5).add(0.5);
  m.colorNode = mix(color(0x7fc4ec), color(0xdff6ff), n);
  // bright rim on edges facing up, faint inner glow so it reads at sunset
  m.emissiveNode = vec3(0.12, 0.3, 0.45).mul(smoothstep(0.4, 1.0, normalWorld.y).add(0.35));
  return m;
}

const darkMat = (() => { const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.95, color: 0x231a14 }); return m; })();

export function buildCover(scene: THREE.Scene): CoverView {
  let seed = 7;
  const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
  const M = new THREE.Matrix4(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), P = new THREE.Vector3(), E = new THREE.Euler();
  const place = (g: THREE.BufferGeometry, x: number, y: number, z: number, rx = 0, ry = 0, rz = 0) => {
    M.compose(P.set(x, y, z), Q.setFromEuler(E.set(rx, ry, rz)), S.set(1, 1, 1));
    g = g.index ? g.toNonIndexed() : g;
    for (const k of Object.keys(g.attributes)) if (k !== 'position' && k !== 'normal') g.deleteAttribute(k);
    if (!g.attributes.normal) g.computeVertexNormals();
    return g.applyMatrix4(M);
  };
  const rough = (w: number, h: number, d: number) => {
    const g = rockGeometry(rnd, { seg: 2, bevel: 0.16, taper: 0, lump: 0.08, flatTop: 9 });
    g.scale(w / 2, h / 2, d / 2);
    g.computeVertexNormals();
    return g;
  };

  interface Piece { w: Wall; root: THREE.Group; up: THREE.Object3D; down?: THREE.Object3D; heat?: U; char?: U; charge?: U; grow: number }
  const pieces: Piece[] = [];

  for (const w of WALLS) {
    const len = Math.hypot(w.bx - w.ax, w.bz - w.az), yaw = Math.atan2(w.bx - w.ax, w.bz - w.az);
    const root = new THREE.Group();
    root.position.set((w.ax + w.bx) / 2, ISLANDS[w.island].y - 0.25, (w.az + w.bz) / 2);
    root.rotation.y = yaw; // local +z runs along the wall
    const H = w.h + 0.25;
    const p: Piece = { w, root, up: new THREE.Group(), grow: 1 };
    const parts: THREE.BufferGeometry[] = [], extra: THREE.BufferGeometry[] = [], rubble: THREE.BufferGeometry[] = [];

    if (w.mat === 'wood') {
      p.heat = uniform(0.0); p.char = uniform(0.0);
      const n = Math.max(3, Math.round(len / 0.42));
      for (let i = 0; i < n; i++) {
        const z = -len / 2 + (i + 0.5) * (len / n), r = 0.19 + rnd() * 0.05, h = H * (0.85 + rnd() * 0.2);
        parts.push(place(new THREE.CylinderGeometry(r * 0.9, r, h, 7), (rnd() - 0.5) * 0.12, h / 2, z, (rnd() - 0.5) * 0.06, 0, (rnd() - 0.5) * 0.06));
        parts.push(place(new THREE.ConeGeometry(r * 0.9, 0.35, 7), 0, h + 0.17, z));
        rubble.push(place(new THREE.CylinderGeometry(r * 0.8, r, 0.25 + rnd() * 0.35, 6), 0, 0.3, z));
      }
      for (const y of [H * 0.32, H * 0.72]) parts.push(place(new THREE.BoxGeometry(0.14, 0.2, len + 0.2), w.t / 2 - 0.08, y, 0));
      const mesh = new THREE.Mesh(mergeGeometries(parts), woodMat(p.heat, p.char));
      p.up = mesh;
      p.down = new THREE.Mesh(mergeGeometries(rubble), darkMat);
    } else if (w.mat === 'stone') {
      const rows = Math.max(2, Math.round(H / 0.75)), bh = H / rows;
      for (let r = 0; r < rows; r++) {
        let z = -len / 2 + (r % 2 ? 0.45 : 0);
        while (z < len / 2 - 0.1) {
          const bl = Math.min(0.8 + rnd() * 0.6, len / 2 - z);
          // jagged, broken top: the last row thins out
          if (r === rows - 1 && rnd() < 0.3) { z += bl; continue; }
          parts.push(place(rough(bl * 0.97, bh * 0.95, w.t * (0.92 + rnd() * 0.12)), (rnd() - 0.5) * 0.06, r * bh + bh / 2, z + bl / 2, 0, (rnd() - 0.5) * 0.08, 0));
          z += bl;
        }
      }
      parts.push(place(rough(w.t + 0.3, 0.3, len + 0.4), 0, 0.12, 0)); // footing
      const mesh = new THREE.Mesh(mergeGeometries(parts), stoneMat());
      p.up = mesh;
      for (let i = 0; i < Math.round(len * 1.6); i++) rubble.push(place(rough(0.4 + rnd() * 0.4, 0.3 + rnd() * 0.25, 0.4 + rnd() * 0.4), (rnd() - 0.5) * 2.4, 0.3, (rnd() - 0.5) * len, rnd(), rnd() * 3, rnd()));
      p.down = new THREE.Mesh(mergeGeometries(rubble), stoneMat());
    } else if (w.mat === 'metal') {
      p.charge = uniform(0.0);
      const posts = Math.max(2, Math.round(len / 1.4) + 1);
      for (let i = 0; i < posts; i++) {
        const z = -len / 2 + (i / (posts - 1)) * len;
        parts.push(place(new THREE.BoxGeometry(w.t, H + 0.2, 0.3), 0, (H + 0.2) / 2, z));
        parts.push(place(new THREE.BoxGeometry(w.t + 0.12, 0.14, 0.42), 0, H + 0.25, z));
        extra.push(place(new THREE.CylinderGeometry(0.05, 0.07, 1.1, 6), 0, H + 0.85, z));
        extra.push(place(new THREE.SphereGeometry(0.12, 8, 6), 0, H + 1.42, z));
      }
      for (let i = 0; i < posts - 1; i++) {
        const z0 = -len / 2 + (i / (posts - 1)) * len, z1 = -len / 2 + ((i + 1) / (posts - 1)) * len;
        parts.push(place(new THREE.BoxGeometry(w.t * 0.45, H * 0.8, z1 - z0 - 0.1), 0, H * 0.45, (z0 + z1) / 2));
        extra.push(place(new THREE.BoxGeometry(w.t * 0.5, 0.08, z1 - z0), 0, H * 0.86, (z0 + z1) / 2)); // copper band
      }
      const g = new THREE.Group();
      g.add(new THREE.Mesh(mergeGeometries(parts), metalMat(p.charge)), new THREE.Mesh(mergeGeometries(extra), copperMat(p.charge)));
      p.up = g;
    } else {
      // ice: a solid frozen slab with sharp crystals rising out of its top
      const slab = rough(w.t, H * 0.62, len + 0.1);
      parts.push(place(slab, 0, H * 0.31, 0));
      const n = Math.max(3, Math.round(len / 0.8));
      for (let i = 0; i < n; i++) {
        const z = -len / 2 + (i + 0.5) * (len / n), h = H * (0.55 + rnd() * 0.5), wd = len / n + 0.2;
        const g = new THREE.CylinderGeometry(0.04, 0.5, h, 5, 1);
        g.scale(w.t * 1.1, 1, wd * 1.2);
        parts.push(place(g, (rnd() - 0.5) * 0.2, H * 0.45 + h / 2, z, (rnd() - 0.5) * 0.3, rnd() * 3, (rnd() - 0.5) * 0.3));
      }
      p.up = new THREE.Mesh(mergeGeometries(parts), iceMat());
    }
    for (const o of [p.up, p.down]) if (o) o.traverse((c) => { const m = c as THREE.Mesh; if (m.isMesh) { m.castShadow = true; m.receiveShadow = true; } });
    root.add(p.up);
    if (p.down) { p.down.visible = false; root.add(p.down); }
    scene.add(root);
    pieces.push(p);
  }

  return {
    update(dt) {
      for (const p of pieces) {
        const w = p.w, up = wallUp(w);
        // ice grows back / sinks; others pop
        p.grow = w.mat === 'ice' ? Math.max(0, Math.min(1, p.grow + (up ? dt / 0.5 : -dt / 0.35))) : up ? 1 : 0;
        p.up.visible = p.grow > 0.01;
        p.up.scale.y = w.mat === 'ice' ? Math.max(0.01, p.grow) : 1;
        if (p.down) p.down.visible = !up;
        if (p.heat) {
          const b = w.burn ?? 0;
          p.heat.value = b > 0 ? Math.min(1, 0.6 + (1 - b / 3.5) * 0.8) : 0;
          p.char!.value = b > 0 ? Math.min(0.85, 1 - b / 3.5 + 0.2) : 0;
        }
        if (p.charge) p.charge.value = Math.min(1, (w.charge ?? 0) * 1.5);
      }
    },
  };
}
