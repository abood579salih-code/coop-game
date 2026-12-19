import * as THREE from 'three/webgpu';
import { attribute, cameraProjectionMatrix, cameraViewMatrix, clamp, cos, float, mix, mod, sin, smoothstep, time, uniform, vec2, vec3, vec4 } from 'three/tsl';
import type { N } from './shared';

/**
 * Drifting pollen (soft glowing specks) and a few tumbling leaves in a box that wraps around the
 * player, so the air always feels alive without spawning anything. Pure vertex-shader animation.
 */
export function buildAtmosphere(scene: THREE.Scene, rnd: () => number): { update: (focus: THREE.Vector3) => void } {
  const focus = uniform(new THREE.Vector3());
  const make = (count: number, box: [number, number, number], leaf: boolean) => {
    const seeds = new Float32Array(count * 4 * 4), corners = new Float32Array(count * 4 * 2);
    const idx: number[] = [];
    for (let i = 0; i < count; i++) {
      const s = [rnd(), rnd(), rnd(), rnd() * 100];
      for (let k = 0; k < 4; k++) {
        seeds.set(s, (i * 4 + k) * 4);
        corners.set([k & 1 ? 1 : -1, k & 2 ? 1 : -1], (i * 4 + k) * 2);
      }
      const b = i * 4;
      idx.push(b, b + 1, b + 2, b + 2, b + 1, b + 3);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(seeds.slice(0, count * 4 * 3), 3)); // unused, keeps three happy
    g.setAttribute('seed', new THREE.BufferAttribute(seeds, 4));
    g.setAttribute('corner', new THREE.BufferAttribute(corners, 2));
    g.setIndex(idx);
    const mat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, fog: false, side: THREE.DoubleSide, blending: leaf ? THREE.NormalBlending : THREE.AdditiveBlending });
    const seed = attribute('seed', 'vec4');
    const corner = attribute('corner', 'vec2');
    const B = vec3(...box);
    const ph = seed.w;
    const drift = leaf
      ? vec3(time.mul(1.4).add(sin(time.mul(0.9).add(ph)).mul(1.5)), time.mul(-0.9), time.mul(0.6).add(cos(time.mul(0.7).add(ph)).mul(1.2)))
      : vec3(time.mul(0.35).add(sin(time.mul(0.5).add(ph)).mul(0.8)), sin(time.mul(0.33).add(ph.mul(1.3))).mul(1.2).add(time.mul(0.12)), time.mul(0.18).add(cos(time.mul(0.4).add(ph)).mul(0.8)));
    const p = seed.xyz.mul(B).add(drift);
    const local = mod(p.sub(focus).add(B.mul(0.5)), B).sub(B.mul(0.5));
    const world = focus.add(local).add(vec3(0, box[1] * 0.35, 0));
    const q = local.div(B).abs();
    const edge = smoothstep(0.5, 0.36, q.x.max(q.y).max(q.z));
    const vp: N = cameraViewMatrix.mul(vec4(world, 1.0));
    const size = leaf ? float(0.09) : float(0.035).mul(seed.w.fract().mul(0.8).add(0.6));
    let c2: N = corner;
    if (leaf) {
      const a = time.mul(seed.y.mul(3).add(1)).add(ph);
      c2 = vec2(corner.x.mul(cos(a)).sub(corner.y.mul(sin(a))), corner.x.mul(sin(a)).add(corner.y.mul(cos(a)))).mul(vec2(1.0, sin(time.mul(2.5).add(ph)).mul(0.5).add(0.6)));
    }
    mat.vertexNode = cameraProjectionMatrix.mul(vec4(vp.xy.add(c2.mul(size).mul(vec2(1.0, leaf ? 0.55 : 1.0))), vp.z, 1.0));
    const r = corner.length();
    const near = smoothstep(1.2, 4.0, vp.z.negate()); // never smear across the lens
    if (leaf) {
      const shade = seed.x.fract();
      mat.colorNode = mix(vec3(0.42, 0.68, 0.2), vec3(0.95, 0.72, 0.22), smoothstep(0.55, 0.9, shade));
      mat.opacityNode = smoothstep(1.0, 0.85, r).mul(edge).mul(near);
    } else {
      mat.colorNode = vec3(1.6, 1.35, 0.85).mul(smoothstep(1.0, 0.0, r).pow(2.0)).mul(edge).mul(near);
      mat.opacityNode = clamp(edge, 0.0, 1.0);
    }
    const mesh = new THREE.Mesh(g, mat);
    mesh.frustumCulled = false;
    mesh.renderOrder = 5;
    scene.add(mesh);
  };
  make(700, [70, 16, 70], false);
  make(90, [50, 14, 50], true);
  return { update(f) { focus.value.copy(f); } };
}
