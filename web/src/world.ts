import * as THREE from 'three/webgpu';
import { color, float, mix, positionLocal, positionWorld, sin, time, uniform, vec3 } from 'three/tsl';

/**
 * Placeholder stage for the shared base: a moonlit clearing in a dark forest with a
 * glowing lantern, fireflies and fog. It exists to prove looks and speed, and will be
 * replaced by the chosen game's world.
 */
export function buildWorld(scene: THREE.Scene): { update: (dt: number, focus: THREE.Vector3) => void; sun: THREE.DirectionalLight } {
  scene.background = new THREE.Color(0x070a12);
  scene.fog = new THREE.FogExp2(0x0a0f1a, 0.028);

  scene.add(new THREE.HemisphereLight(0x5a6c9a, 0x1a140c, 0.55));

  const sun = new THREE.DirectionalLight(0xa8b8ff, 1.1);
  sun.position.set(-20, 40, 12);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  const sc = sun.shadow.camera;
  sc.left = sc.bottom = -30; sc.right = sc.top = 30; sc.near = 1; sc.far = 120;
  sun.shadow.bias = -0.0005;
  sun.shadow.normalBias = 0.03;
  scene.add(sun, sun.target);

  // Ground: soft colour noise so it isn't a flat sheet.
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(400, 400, 1, 1), new THREE.MeshStandardNodeMaterial({ roughness: 0.95 }));
  const gm = ground.material as THREE.MeshStandardNodeMaterial;
  const n = sin(positionWorld.x.mul(0.37)).mul(sin(positionWorld.z.mul(0.29))).mul(0.5).add(0.5);
  gm.colorNode = mix(color(0x1a2414), color(0x2c3320), n);
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  // Trees: two instanced meshes (trunks + foliage), a few thousand trees for 2 draw calls.
  const COUNT = 2200;
  const trunkGeo = new THREE.CylinderGeometry(0.18, 0.28, 1, 6);
  trunkGeo.translate(0, 0.5, 0);
  const leafGeo = new THREE.ConeGeometry(1, 1, 7);
  leafGeo.translate(0, 0.5, 0);
  const trunks = new THREE.InstancedMesh(trunkGeo, new THREE.MeshStandardNodeMaterial({ color: 0x2b1f16, roughness: 1 }), COUNT);
  const leaves = new THREE.InstancedMesh(leafGeo, new THREE.MeshStandardNodeMaterial({ color: 0x1d3322, roughness: 0.9 }), COUNT);
  const m = new THREE.Matrix4();
  const q = new THREE.Quaternion();
  const tint = new THREE.Color();
  let placed = 0;
  const rnd = mulberry32(7);
  while (placed < COUNT) {
    const x = (rnd() - 0.5) * 220;
    const z = (rnd() - 0.5) * 220;
    if (Math.hypot(x, z) < 16) continue; // keep the clearing open
    const h = 4 + rnd() * 7;
    q.setFromAxisAngle(new THREE.Vector3(0, 1, 0), rnd() * Math.PI * 2);
    m.compose(new THREE.Vector3(x, 0, z), q, new THREE.Vector3(1, h * 0.45, 1));
    trunks.setMatrixAt(placed, m);
    const w = 1.2 + rnd() * 1.4;
    m.compose(new THREE.Vector3(x, h * 0.3, z), q, new THREE.Vector3(w, h, w));
    leaves.setMatrixAt(placed, m);
    leaves.setColorAt(placed, tint.setHSL(0.33 + rnd() * 0.06, 0.35, 0.12 + rnd() * 0.08));
    placed++;
  }
  for (const im of [trunks, leaves]) { im.castShadow = true; im.receiveShadow = true; scene.add(im); }

  // The lantern: a bright core, a warm light, and a gentle flicker.
  const lantern = new THREE.Group();
  const glow = uniform(1);
  const coreMat = new THREE.MeshBasicNodeMaterial();
  coreMat.colorNode = vec3(1.0, 0.62, 0.25).mul(float(6).mul(glow));
  const core = new THREE.Mesh(new THREE.IcosahedronGeometry(0.35, 2), coreMat);
  const post = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.08, 1.6, 8), new THREE.MeshStandardNodeMaterial({ color: 0x3a2d22, metalness: 0.6, roughness: 0.5 }));
  post.position.y = -1;
  post.castShadow = true;
  const light = new THREE.PointLight(0xffa04a, 40, 22, 1.6);
  lantern.add(core, post, light);
  lantern.position.set(0, 1.8, 0);
  scene.add(lantern);

  // Fireflies: one draw call, animated entirely on the GPU.
  const FLIES = 600;
  const pos = new Float32Array(FLIES * 3);
  for (let i = 0; i < FLIES; i++) {
    pos[i * 3] = (rnd() - 0.5) * 60;
    pos[i * 3 + 1] = 0.4 + rnd() * 3.5;
    pos[i * 3 + 2] = (rnd() - 0.5) * 60;
  }
  const flyGeo = new THREE.BufferGeometry();
  flyGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const flyMat = new THREE.PointsNodeMaterial({ size: 3, sizeAttenuation: false, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
  const blink = sin(time.mul(2.3).add(positionLocal.x.mul(1.7)).add(positionLocal.z.mul(1.3))).mul(0.5).add(0.5);
  flyMat.colorNode = vec3(0.9, 1.0, 0.45).mul(blink.pow(3).mul(4));
  flyMat.positionNode = positionLocal.add(vec3(sin(time.add(positionLocal.z)).mul(0.4), sin(time.mul(1.3).add(positionLocal.x)).mul(0.25), 0));
  scene.add(new THREE.Points(flyGeo, flyMat));

  let t = 0;
  return {
    sun,
    update(dt, focus) {
      t += dt;
      const f = 0.88 + 0.08 * Math.sin(t * 7.1) + 0.05 * Math.sin(t * 13.7 + 1.3);
      glow.value = f;
      light.intensity = 40 * f;
      lantern.position.y = 1.8 + Math.sin(t * 1.4) * 0.05;
      // The shadow box follows the local player so shadows stay sharp without a huge map.
      sun.position.set(focus.x - 20, 40, focus.z + 12);
      sun.target.position.copy(focus);
    },
  };
}

export function mulberry32(seed: number): () => number {
  return () => {
    seed |= 0; seed = (seed + 0x6d2b79f5) | 0;
    let r = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    r = (r + Math.imul(r ^ (r >>> 7), 61 | r)) ^ r;
    return ((r ^ (r >>> 14)) >>> 0) / 4294967296;
  };
}
