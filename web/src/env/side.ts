import * as THREE from 'three/webgpu';
import { color, mix, mx_noise_float, positionWorld, smoothstep, time, uniform, uv, vec3 } from 'three/tsl';
import { nearFade } from '../game/materials';
import { ISLANDS, LEVEL, SIDE } from '../game/level';

/**
 * Side map dressing: the two portals (the hidden door in a main area and the way back out) and, for
 * Rising Tide, the flood water that climbs the sunken court (its height comes from the host's sim).
 */
export interface SideView { update(dt: number): void; setTide(y: number): void; setPortals(door: boolean, exit: boolean): void }

// eslint-disable-next-line @typescript-eslint/no-explicit-any
function portal(scene: THREE.Scene, x: number, y: number, z: number, yaw: number, tint: THREE.Color): { g: THREE.Group; on: any } {
  const on = uniform(1.0);
  const g = new THREE.Group();
  g.position.set(x, y, z); g.rotation.y = yaw;
  // a ring of standing stone with a glowing rim
  const stone = new THREE.MeshStandardNodeMaterial({ roughness: 0.8, color: LEVEL.index === 1 ? 0x6a7398 : 0xb8ab94 });
  const ring = new THREE.Mesh(new THREE.TorusGeometry(1.55, 0.28, 10, 28), stone);
  ring.position.y = 1.75; ring.castShadow = true;
  const rim = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
  rim.colorNode = vec3(tint.r, tint.g, tint.b).mul(on.mul(1.6).add(0.15));
  const glowRing = new THREE.Mesh(new THREE.TorusGeometry(1.55, 0.36, 8, 28), rim);
  glowRing.position.y = 1.75; glowRing.scale.set(1, 1, 0.4);
  // the swirling surface inside the ring
  const face = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending });
  const c = uv().sub(0.5), r = c.length().mul(2);
  const swirl = mx_noise_float(vec3(c.x.mul(4).add(time.mul(0.6)), c.y.mul(4).sub(time.mul(0.9)), r.mul(3).sub(time.mul(1.4)))).mul(0.5).add(0.5);
  face.colorNode = mix(vec3(tint.r, tint.g, tint.b).mul(0.6), vec3(1.4, 1.5, 1.6), swirl.mul(swirl));
  face.opacityNode = smoothstep(1.0, 0.7, r).mul(swirl.mul(0.5).add(0.35)).mul(on).mul(nearFade);
  const disc = new THREE.Mesh(new THREE.CircleGeometry(1.4, 32), face);
  disc.position.y = 1.75;
  // stone feet
  for (const s of [-1, 1]) { const f = new THREE.Mesh(new THREE.BoxGeometry(0.7, 0.5, 0.8), stone); f.position.set(s * 1.4, 0.1, 0); f.castShadow = true; g.add(f); }
  g.add(ring, glowRing, disc);
  scene.add(g);
  return { g, on };
}

export function buildSide(scene: THREE.Scene): SideView {
  const side = ISLANDS[SIDE.island];
  if (!side?.side) return { update() {}, setTide() {}, setPortals() {} };
  const tint = LEVEL.index === 1 ? new THREE.Color(0.5, 0.9, 1.4) : new THREE.Color(0.4, 1.2, 1.3);
  const doorIsl = ISLANDS[SIDE.door.island];
  // the door faces the middle of its area; the exit faces the middle of the side map
  const door = portal(scene, SIDE.door.x, doorIsl.y, SIDE.door.z, Math.atan2(doorIsl.x - SIDE.door.x, doorIsl.z - SIDE.door.z) + Math.PI / 2, tint);
  const exit = portal(scene, SIDE.exit.x, side.y, SIDE.exit.z, Math.atan2(side.x - SIDE.exit.x, side.z - SIDE.exit.z) + Math.PI / 2, tint);

  // flood water (Rising Tide only)
  let water: THREE.Mesh | null = null, target = side.y - 3, cur = side.y - 3;
  if (SIDE.kind === 'tide') {
    const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.08, metalness: 0.1, transparent: true, opacity: 0.82, side: THREE.DoubleSide });
    const wp = positionWorld;
    const n = mx_noise_float(vec3(wp.x.mul(0.25).add(time.mul(0.3)), time.mul(0.2), wp.z.mul(0.25))).mul(0.5).add(0.5);
    const foam = smoothstep(0.72, 0.9, mx_noise_float(vec3(wp.x.mul(0.9), time.mul(0.6), wp.z.mul(0.9).add(time.mul(0.5)))).mul(0.5).add(0.5));
    m.colorNode = mix(mix(color(0x1d6e8e), color(0x3fb0c8), n), color(0xe8fbff), foam.mul(0.7));
    m.emissiveNode = vec3(0.02, 0.08, 0.1);
    water = new THREE.Mesh(new THREE.CircleGeometry(side.r + 4, 48).rotateX(-Math.PI / 2), m);
    water.position.set(side.x, cur, side.z);
    water.visible = false;
    scene.add(water);
  }
  return {
    update(dt) {
      if (!water) return;
      cur += (target - cur) * Math.min(1, dt * 2.5);
      water.position.y = cur;
      water.visible = cur > side.y - 2;
    },
    setTide(y) { target = y; },
    setPortals(d, x) { door.on.value = d ? 1 : 0; exit.on.value = x ? 1 : 0; },
  };
}
