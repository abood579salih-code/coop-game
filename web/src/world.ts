import * as THREE from 'three/webgpu';
import { color, float, mix, mx_fractal_noise_float, positionLocal, positionWorld, sin, smoothstep, time, vec2, vec3 } from 'three/tsl';
import { BOSS_SPIRE, BRIDGES, ISLANDS, PADS, PILLARS, POOLS } from './game/level';
import { mulberry32 } from './util';

/**
 * Level 1 visuals: floating islands above a sea of clouds at golden hour.
 * Stylized and bright so the four element colours read clearly against it.
 */
export interface World {
  update: (dt: number, focus: THREE.Vector3) => void;
  setGate: (gate: number, open: boolean) => void;
  setBarrier: (island: number, on: boolean) => void;
}

const GRASS = [0x6fae4a, 0x5fa55a, 0x8fb04a, 0x7a9c52, 0x6b8f6f];

export function buildWorld(scene: THREE.Scene): World {
  const rnd = mulberry32(11);

  // Sky dome with a soft gradient and sun glow.
  const skyMat = new THREE.MeshBasicNodeMaterial({ side: THREE.BackSide, depthWrite: false, fog: false });
  const h = positionLocal.normalize().y;
  const sunDir = vec3(0.45, 0.18, -0.87).normalize();
  const sunAmt = positionLocal.normalize().dot(sunDir).max(0).pow(64);
  skyMat.colorNode = mix(color(0xffd2a1), color(0x3f7cc8), smoothstep(-0.05, 0.55, h)).add(vec3(1.4, 0.9, 0.5).mul(sunAmt));
  const sky = new THREE.Mesh(new THREE.SphereGeometry(900, 32, 16), skyMat);
  sky.renderOrder = -1;
  scene.add(sky);
  scene.fog = new THREE.Fog(0xf2c9a2, 90, 520);

  scene.add(new THREE.HemisphereLight(0xbcd8ff, 0x6b5a48, 1.1));
  const sun = new THREE.DirectionalLight(0xffe0b8, 2.6);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  const sc = sun.shadow.camera;
  sc.left = sc.bottom = -38; sc.right = sc.top = 38; sc.near = 1; sc.far = 200;
  sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.04;
  scene.add(sun, sun.target);

  // Cloud sea far below: cheap animated noise, fogged into the horizon.
  const cloudMat = new THREE.MeshBasicNodeMaterial({ fog: true });
  const uv2 = positionWorld.xz.mul(0.006).add(vec2(time.mul(0.004), time.mul(0.002)));
  const n = mx_fractal_noise_float(vec3(uv2.x, uv2.y, time.mul(0.01)), 4, 2.0, 0.5, 1.0).mul(0.5).add(0.5);
  cloudMat.colorNode = mix(color(0xb7a6c9), color(0xfff1e0), smoothstep(0.3, 0.75, n));
  const clouds = new THREE.Mesh(new THREE.PlaneGeometry(2400, 2400), cloudMat);
  clouds.rotation.x = -Math.PI / 2;
  clouds.position.y = -70;
  scene.add(clouds);

  // Islands: grassy top, layered rock underside that tapers into a jagged point.
  const grassMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.92 });
  const gn = mx_fractal_noise_float(positionWorld.xz.mul(0.09), 3, 2.0, 0.5, 1.0).mul(0.5).add(0.5);
  grassMat.colorNode = mix(color(0x4e8a3c), color(0x9cc25a), gn).mul(mix(float(0.85), float(1.08), sin(positionWorld.x.mul(0.5)).mul(sin(positionWorld.z.mul(0.43))).mul(0.5).add(0.5)));
  const rockMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.95, flatShading: true });
  const rn = mx_fractal_noise_float(positionWorld.mul(0.18), 2, 2.0, 0.5, 1.0).mul(0.5).add(0.5);
  rockMat.colorNode = mix(color(0x6f5b4a), color(0xa88c6c), rn).mul(mix(float(0.55), float(1.0), smoothstep(-40.0, 5.0, positionWorld.y)));

  for (const isl of ISLANDS) {
    const top = new THREE.Mesh(new THREE.CylinderGeometry(isl.r, isl.r * 0.97, 1.2, 64, 1), grassMat);
    top.position.set(isl.x, isl.y - 0.6, isl.z);
    top.receiveShadow = true;
    scene.add(top);
    const depth = isl.r * 1.6 + 10;
    const under = new THREE.ConeGeometry(isl.r * 0.98, depth, 18, 6);
    jitter(under, 1.3, rnd);
    under.rotateX(Math.PI);
    const u = new THREE.Mesh(under, rockMat);
    u.position.set(isl.x, isl.y - 1.2 - depth / 2, isl.z);
    u.castShadow = true;
    scene.add(u);
    // a rim of boulders breaks the perfect circle
    const rim = new THREE.InstancedMesh(new THREE.DodecahedronGeometry(1, 0), rockMat, Math.floor(isl.r * 1.6));
    const m = new THREE.Matrix4(), q = new THREE.Quaternion(), s = new THREE.Vector3();
    for (let i = 0; i < rim.count; i++) {
      const a = (i / rim.count) * Math.PI * 2 + rnd() * 0.2;
      const size = 0.6 + rnd() * 1.3;
      q.setFromEuler(new THREE.Euler(rnd() * 3, rnd() * 3, rnd() * 3));
      m.compose(new THREE.Vector3(isl.x + Math.cos(a) * (isl.r + 0.2), isl.y - 0.3, isl.z + Math.sin(a) * (isl.r + 0.2)), q, s.set(size, size * 0.7, size));
      rim.setMatrixAt(i, m);
    }
    rim.castShadow = true; rim.receiveShadow = true;
    scene.add(rim);
  }

  // Grass tufts and flowers: thousands of tiny instanced blades, gently swaying, for life and scale.
  scatterGrass(scene, rnd);

  // Rock pillars for cover.
  const pillarGeo = new THREE.CylinderGeometry(0.8, 1, 1, 7, 3);
  jitter(pillarGeo, 0.08, rnd);
  pillarGeo.translate(0, 0.5, 0);
  for (const p of PILLARS) {
    const isl = ISLANDS[p.island];
    const mesh = new THREE.Mesh(pillarGeo, rockMat);
    mesh.position.set(p.x, isl.y, p.z);
    mesh.scale.set(p.r * 1.15, p.h, p.r * 1.15);
    mesh.rotation.y = rnd() * 6;
    mesh.castShadow = true; mesh.receiveShadow = true;
    scene.add(mesh);
    const cap = new THREE.Mesh(new THREE.DodecahedronGeometry(p.r * 1.1, 0), rockMat);
    cap.position.set(p.x, isl.y + p.h, p.z);
    cap.scale.y = 0.5;
    cap.castShadow = true;
    scene.add(cap);
  }

  // Water pools: animated ripples, clearly blue so players learn "pools soak enemies".
  const waterMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.08, metalness: 0.1, transparent: true });
  const ripple = sin(positionWorld.x.mul(2.2).add(time.mul(1.7))).mul(sin(positionWorld.z.mul(2.0).sub(time.mul(1.3)))).mul(0.5).add(0.5);
  waterMat.colorNode = mix(color(0x1e7fc4), color(0x7fe0ff), ripple.mul(0.6));
  waterMat.emissiveNode = vec3(0.05, 0.25, 0.45).mul(ripple);
  waterMat.opacity = 0.88;
  for (const p of POOLS) {
    const isl = ISLANDS[p.island];
    const w = new THREE.Mesh(new THREE.CircleGeometry(p.r, 40), waterMat);
    w.rotation.x = -Math.PI / 2;
    w.position.set(p.x, isl.y + 0.03, p.z);
    w.receiveShadow = true;
    scene.add(w);
  }

  // Bridges: stone slabs. Gated bridges stay hidden until the island before them is won.
  const slabMat = new THREE.MeshStandardNodeMaterial({ color: 0xb59b7c, roughness: 0.9, flatShading: true });
  const slabGeo = new THREE.BoxGeometry(1, 0.5, 1.1);
  const bridgeGroups: THREE.Group[] = [];
  for (const b of BRIDGES) {
    const g = new THREE.Group();
    const len = Math.hypot(b.bx - b.ax, b.bz - b.az);
    const slabs = Math.ceil(len / 1.25);
    for (let i = 0; i < slabs; i++) {
      const t = (i + 0.5) / slabs;
      const slab = new THREE.Mesh(slabGeo, slabMat);
      slab.scale.x = b.w;
      slab.position.set(b.ax + (b.bx - b.ax) * t, b.ay + (b.by - b.ay) * t - 0.25 + (rnd() - 0.5) * 0.05, b.az + (b.bz - b.az) * t);
      slab.rotation.y = Math.atan2(b.bx - b.ax, b.bz - b.az) + (rnd() - 0.5) * 0.04;
      slab.castShadow = true; slab.receiveShadow = true;
      g.add(slab);
    }
    g.visible = b.gate < 0;
    scene.add(g);
    bridgeGroups.push(g);
  }

  // Launch pads: glowing rune rings, dim until their island is won.
  const padMats: THREE.MeshBasicNodeMaterial[] = [];
  for (const p of PADS) {
    const isl = ISLANDS[p.island];
    const mat = new THREE.MeshBasicNodeMaterial();
    mat.colorNode = vec3(0.15, 0.2, 0.25);
    padMats.push(mat);
    const disc = new THREE.Mesh(new THREE.TorusGeometry(1.3, 0.12, 6, 32), mat);
    disc.rotation.x = Math.PI / 2;
    disc.position.set(p.x, isl.y + 0.1, p.z);
    const base = new THREE.Mesh(new THREE.CylinderGeometry(1.5, 1.7, 0.25, 24), slabMat);
    base.position.set(p.x, isl.y + 0.02, p.z);
    scene.add(disc, base);
  }

  // Arena barriers: shimmering walls around an island while its fight is on.
  const barrierMat = new THREE.MeshBasicNodeMaterial({ transparent: true, side: THREE.DoubleSide, depthWrite: false, blending: THREE.AdditiveBlending });
  barrierMat.colorNode = vec3(1.6, 0.3, 1.2);
  barrierMat.opacityNode = sin(positionWorld.y.mul(4).sub(time.mul(3))).mul(0.08).add(0.14).mul(smoothstep(1.75, -1.75, positionLocal.y));
  const barriers = ISLANDS.map((isl) => {
    const m = new THREE.Mesh(new THREE.CylinderGeometry(isl.r + 0.4, isl.r + 0.4, 3.5, 64, 1, true), barrierMat);
    m.position.set(isl.x, isl.y + 1.75, isl.z);
    m.visible = false;
    scene.add(m);
    return m;
  });

  // The Stormheart spire: a giant crystal under a slowly turning storm, visible from the start.
  const crystalMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.15, metalness: 0.2, flatShading: true });
  crystalMat.colorNode = color(0x3b2155);
  crystalMat.emissiveNode = vec3(1.6, 0.25, 1.2).mul(sin(time.mul(1.3).add(positionWorld.y.mul(0.2))).mul(0.4).add(0.8));
  const spire = new THREE.Group();
  const big = new THREE.Mesh(new THREE.OctahedronGeometry(1, 0), crystalMat);
  big.scale.set(4, 18, 4);
  big.position.y = 16;
  spire.add(big);
  for (let i = 0; i < 6; i++) {
    const c = new THREE.Mesh(new THREE.OctahedronGeometry(1, 0), crystalMat);
    const a = (i / 6) * Math.PI * 2;
    c.scale.set(1.6, 6 + rnd() * 5, 1.6);
    c.position.set(Math.cos(a) * 5, 5, Math.sin(a) * 5);
    c.rotation.set(Math.cos(a) * 0.35, 0, -Math.sin(a) * 0.35);
    spire.add(c);
  }
  spire.position.set(BOSS_SPIRE.x, BOSS_SPIRE.y, BOSS_SPIRE.z);
  spire.traverse((o) => { o.castShadow = true; });
  scene.add(spire);
  const stormMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const sn = mx_fractal_noise_float(vec3(positionLocal.x.mul(0.06), positionLocal.y.mul(0.06), time.mul(0.08)), 3, 2.0, 0.5, 1.0).mul(0.5).add(0.5);
  stormMat.colorNode = mix(color(0x2b2040), color(0x8a5fb0), sn);
  stormMat.opacityNode = smoothstep(0.35, 0.7, sn).mul(smoothstep(70.0, 20.0, positionLocal.xy.length())).mul(0.85);
  const storm = new THREE.Mesh(new THREE.CircleGeometry(70, 48), stormMat);
  storm.rotation.x = -Math.PI / 2;
  storm.position.set(BOSS_SPIRE.x, BOSS_SPIRE.y + 42, BOSS_SPIRE.z);
  scene.add(storm);

  // Distant floating rocks for depth.
  const farGeo = new THREE.ConeGeometry(1, 2.4, 7, 2);
  jitter(farGeo, 0.12, rnd);
  farGeo.rotateX(Math.PI);
  const far = new THREE.InstancedMesh(farGeo, rockMat, 40);
  const fm = new THREE.Matrix4();
  for (let i = 0; i < far.count; i++) {
    const a = rnd() * Math.PI * 2, d = 220 + rnd() * 300, s = 3 + rnd() * 9;
    fm.compose(new THREE.Vector3(Math.cos(a) * d, -25 + rnd() * 45, -100 + Math.sin(a) * d), new THREE.Quaternion().setFromEuler(new THREE.Euler(0, rnd() * 6, 0)), new THREE.Vector3(s, s, s));
    far.setMatrixAt(i, fm);
  }
  scene.add(far);

  // Floating motes of light drifting around the islands.
  const MOTES = 500;
  const pos = new Float32Array(MOTES * 3);
  for (let i = 0; i < MOTES; i++) {
    const isl = ISLANDS[Math.floor(rnd() * ISLANDS.length)];
    const a = rnd() * Math.PI * 2, d = rnd() * (isl.r + 8);
    pos.set([isl.x + Math.cos(a) * d, isl.y + rnd() * 10 - 3, isl.z + Math.sin(a) * d], i * 3);
  }
  const moteGeo = new THREE.BufferGeometry();
  moteGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const moteMat = new THREE.PointsNodeMaterial({ size: 2.5, sizeAttenuation: false, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
  moteMat.positionNode = positionLocal.add(vec3(sin(time.mul(0.5).add(positionLocal.z)).mul(0.6), sin(time.mul(0.3).add(positionLocal.x)).mul(1.2), 0));
  moteMat.colorNode = vec3(2.2, 1.8, 1.1).mul(sin(time.mul(2).add(positionLocal.x.mul(3))).mul(0.4).add(0.6));
  scene.add(new THREE.Points(moteGeo, moteMat));

  const sunOffset = new THREE.Vector3(30, 60, 25);
  return {
    update(dt, focus) {
      sun.position.copy(focus).add(sunOffset);
      sun.target.position.copy(focus);
      storm.rotation.z += dt * 0.05;
      big.rotation.y += dt * 0.15;
    },
    setGate(gate, open) {
      BRIDGES.forEach((b, i) => { if (b.gate === gate) bridgeGroups[i].visible = open; });
      PADS.forEach((p, i) => { if (p.gate === gate) padMats[i].colorNode = open ? vec3(0.6, 2.4, 3.2).mul(sin(time.mul(5)).mul(0.3).add(1)) : vec3(0.15, 0.2, 0.25); padMats[i].needsUpdate = true; });
    },
    setBarrier(island, on) { barriers[island].visible = on; },
  };
}

function scatterGrass(scene: THREE.Scene, rnd: () => number): void {
  const blade = new THREE.ConeGeometry(0.06, 0.55, 3);
  blade.translate(0, 0.27, 0);
  const COUNT = 9000;
  const mat = new THREE.MeshStandardNodeMaterial({ roughness: 0.9 });
  const sway = sin(time.mul(1.8).add(positionWorld.x.mul(0.6)).add(positionWorld.z.mul(0.4))).mul(positionLocal.y).mul(0.25);
  mat.positionNode = positionLocal.add(vec3(sway, 0, sway.mul(0.5)));
  const im = new THREE.InstancedMesh(blade, mat, COUNT);
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), c = new THREE.Color();
  let i = 0;
  while (i < COUNT) {
    const isl = ISLANDS[Math.floor(rnd() * ISLANDS.length)];
    const a = rnd() * Math.PI * 2, d = Math.sqrt(rnd()) * (isl.r - 0.5);
    const x = isl.x + Math.cos(a) * d, z = isl.z + Math.sin(a) * d;
    if (POOLS.some((p) => (x - p.x) ** 2 + (z - p.z) ** 2 < (p.r + 0.3) ** 2)) continue;
    const s = 0.45 + rnd() * 0.45;
    q.setFromEuler(new THREE.Euler((rnd() - 0.5) * 0.4, rnd() * 6, (rnd() - 0.5) * 0.4));
    m.compose(new THREE.Vector3(x, isl.y, z), q, new THREE.Vector3(s, s * (0.7 + rnd() * 0.8), s));
    im.setMatrixAt(i, m);
    const flower = rnd() < 0.03;
    im.setColorAt(i, flower ? c.setHSL(rnd(), 0.8, 0.65) : c.setHex(GRASS[Math.floor(rnd() * GRASS.length)]).multiplyScalar(0.8 + rnd() * 0.4));
    i++;
  }
  im.receiveShadow = true;
  scene.add(im);
}

function jitter(g: THREE.BufferGeometry, amt: number, rnd: () => number): void {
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
