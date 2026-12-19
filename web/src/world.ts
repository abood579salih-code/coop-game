import * as THREE from 'three/webgpu';
import { attribute, clamp, color, float, mix, mx_fractal_noise_float, normalWorld, positionLocal, positionWorld, sin, smoothstep, time, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { BOSS_SPIRE, BRIDGES, ISLANDS, PILLARS, POOLS, gateSpot, groundAt, noise2, regionAt, segT } from './game/level';
import { stoneMaterial, waterMaterial } from './game/materials';
import { mulberry32 } from './util';

/**
 * Level 1 visuals: a sunny coastal valley in a bright, hand-painted hero-shooter style.
 * Saturated and clean so the element effects read clearly against it.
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
  skyMat.colorNode = mix(color(0xfbe3c4), color(0x2f8be0), smoothstep(-0.05, 0.55, h)).add(vec3(1.4, 0.9, 0.5).mul(sunAmt));
  const sky = new THREE.Mesh(new THREE.SphereGeometry(900, 32, 16), skyMat);
  sky.renderOrder = -1;
  scene.add(sky);
  scene.fog = new THREE.Fog(0xcfe3ef, 120, 620);

  scene.add(new THREE.HemisphereLight(0xcfe6ff, 0x8a6a4a, 1.25));
  const sun = new THREE.DirectionalLight(0xfff0d6, 2.9);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  const sc = sun.shadow.camera;
  sc.left = sc.bottom = -38; sc.right = sc.top = 38; sc.near = 1; sc.far = 200;
  sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.04;
  scene.add(sun, sun.target);

  // ---- Terrain: one connected valley. Walkable ground is flat per area; outside it rise canyon walls
  // (and on the beach side the sand runs down into the sea). Heights come from the same regionAt()
  // that walking uses, so what you see is what you stand on.
  const allOpen = () => true;
  const X0 = -80, X1 = 100, Z0 = -262, Z1 = 60, STEP = 1.25;
  const nx = Math.round((X1 - X0) / STEP), nz = Math.round((Z1 - Z0) / STEP);
  const tGeo = new THREE.PlaneGeometry(X1 - X0, Z1 - Z0, nx, nz);
  tGeo.rotateX(-Math.PI / 2);
  tGeo.translate((X0 + X1) / 2, 0, (Z0 + Z1) / 2);
  const tp = tGeo.attributes.position;
  const beachSide = (x: number, z: number) => smoothstep01((z - 2) / 10) * smoothstep01(1 - Math.abs(x) / 70);
  const heightAt = (x: number, z: number): number => {
    const r = regionAt(x, z, allOpen);
    if (r.d <= 0) return r.y;
    const cliffT = smoothstep01(r.d / 6);
    const ridge = 9 + noise2(x * 0.035, z * 0.035) * 6 + noise2(x * 0.12, z * 0.12) * 2.2;
    const cliff = r.y + cliffT * ridge + Math.max(0, r.d - 6) * 0.35 + smoothstep01((r.d - 14) / 30) * 14;
    const beach = r.y - smoothstep01(r.d / 9) * 3.2;
    const b = beachSide(x, z);
    return cliff * (1 - b) + beach * b;
  };
  const tCol = new Float32Array(tp.count * 3);
  for (let i = 0; i < tp.count; i++) tp.setY(i, heightAt(tp.getX(i), tp.getZ(i)));
  tGeo.computeVertexNormals();
  const tn = tGeo.attributes.normal;
  const cGrass = new THREE.Color(0x6fb34a), cGrass2 = new THREE.Color(0x9ccc58), cSand = new THREE.Color(0xf0d9a4), cPath = new THREE.Color(0xd2b48a);
  const cRock = new THREE.Color(0xc28f62), cRock2 = new THREE.Color(0xe3b98a), cTopGrass = new THREE.Color(0x7fb850), tmpC = new THREE.Color();
  for (let i = 0; i < tp.count; i++) {
    const x = tp.getX(i), y = tp.getY(i), z = tp.getZ(i), ny = tn.getY(i);
    const r = regionAt(x, z, allOpen);
    const n = noise2(x * 0.15, z * 0.15) * 0.5 + 0.5;
    if (r.d <= 0.3) {
      tmpC.copy(cGrass).lerp(cGrass2, n);
      // worn dirt down the middle of each path
      let onPath = 1e9;
      for (const b of BRIDGES) {
        const t = segT(x, z, b.ax, b.az, b.bx, b.bz);
        onPath = Math.min(onPath, Math.hypot(x - (b.ax + (b.bx - b.ax) * t), z - (b.az + (b.bz - b.az) * t)) - b.w * 0.28);
      }
      tmpC.lerp(cPath, smoothstep01(-onPath / 1.5) * 0.85);
      tmpC.lerp(cSand, beachSide(x, z) * smoothstep01((z + 4) / 6));
    } else if (ny > 0.82 && r.d > 6) {
      tmpC.copy(cTopGrass).lerp(cGrass2, n * 0.6);
    } else {
      // warm sandstone with horizontal strata, like sunlit canyon walls
      const strata = Math.sin(y * 1.1 + noise2(x * 0.05, z * 0.05) * 3) * 0.5 + 0.5;
      tmpC.copy(cRock).lerp(cRock2, strata * 0.7 + n * 0.3);
    }
    const b = beachSide(x, z);
    if (r.d > 0.3 && b > 0.3 && y < 1.2) tmpC.lerp(cSand, Math.min(1, b * 1.4));
    tCol.set([tmpC.r, tmpC.g, tmpC.b], i * 3);
  }
  tGeo.setAttribute('color', new THREE.BufferAttribute(tCol, 3));
  const terrainMat = new THREE.MeshStandardNodeMaterial({ vertexColors: true, roughness: 0.92 });
  const pn = mx_fractal_noise_float(positionWorld.mul(0.22), 2, 2.0, 0.5, 1.0).mul(0.5).add(0.5);
  terrainMat.colorNode = attribute('color', 'vec3').mul(mix(float(0.86), float(1.1), pn));
  const terrain = new THREE.Mesh(tGeo, terrainMat);
  terrain.receiveShadow = true; terrain.castShadow = true;
  scene.add(terrain);

  // Sea beyond the beach.
  const sea = new THREE.Mesh(new THREE.PlaneGeometry(900, 500, 1, 1), waterMaterial({ opacity: 0.9, flow: 0.35, foam: 0.6, scale: 0.08 }));
  sea.rotation.x = -Math.PI / 2;
  sea.position.set(0, -0.7, 255);
  scene.add(sea);

  const rockMat = stoneMaterial(0x9a7656, 0xd9b48a);

  // Boulders along the foot of the walls: breaks up the edge and sells the scale.
  const bGeo = new THREE.DodecahedronGeometry(1, 0);
  jitter(bGeo, 0.35, rnd);
  const boulders = new THREE.InstancedMesh(bGeo, rockMat, 260);
  {
    const m = new THREE.Matrix4(), q = new THREE.Quaternion(), sv = new THREE.Vector3();
    let i = 0, tries = 0;
    while (i < boulders.count && tries++ < 20000) {
      const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
      const r = regionAt(x, z, allOpen);
      if (r.d < 0.6 || r.d > 4 || beachSide(x, z) > 0.4) continue;
      const s = 0.7 + rnd() * 1.8;
      q.setFromEuler(new THREE.Euler(rnd() * 3, rnd() * 3, rnd() * 3));
      m.compose(new THREE.Vector3(x, heightAt(x, z) - s * 0.3, z), q, sv.set(s * (1 + rnd() * 0.5), s * 0.8, s));
      boulders.setMatrixAt(i++, m);
    }
    boulders.count = i;
  }
  boulders.castShadow = true; boulders.receiveShadow = true;
  scene.add(boulders);

  // Stylized trees: rounded canopies on the cliff tops and in the hollows next to the paths.
  {
    const trunkGeo = new THREE.CylinderGeometry(0.22, 0.38, 3, 6); trunkGeo.translate(0, 1.5, 0);
    const blob = (x: number, y: number, z: number, s: number) => { const g = new THREE.IcosahedronGeometry(s, 1); g.translate(x, y, z); return g; };
    const canopyGeo = mergeGeometries([blob(0, 3.6, 0, 1.7), blob(0.9, 3.1, 0.3, 1.2), blob(-0.8, 3.2, -0.4, 1.25), blob(0.1, 4.6, 0.2, 1.1)]);
    jitter(canopyGeo, 0.15, rnd);
    const leafMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.85, flatShading: true });
    const ln = mx_fractal_noise_float(positionWorld.mul(0.5), 2, 2.0, 0.5, 1.0).mul(0.5).add(0.5);
    leafMat.colorNode = mix(color(0x3f8a3a), color(0x9fd45a), clamp(ln.mul(0.6).add(normalWorld.y.mul(0.5)), 0, 1));
    const barkMat = new THREE.MeshStandardNodeMaterial({ color: 0x7a5236, roughness: 0.9 });
    const N = 170;
    const trunks = new THREE.InstancedMesh(trunkGeo, barkMat, N), canopies = new THREE.InstancedMesh(canopyGeo, leafMat, N);
    const m = new THREE.Matrix4(), q = new THREE.Quaternion(), sv = new THREE.Vector3();
    let i = 0, tries = 0;
    while (i < N && tries++ < 30000) {
      const x = X0 + rnd() * (X1 - X0), z = Z0 + rnd() * (Z1 - Z0);
      const r = regionAt(x, z, allOpen);
      if (r.d < 2.5 || r.d > 40 || beachSide(x, z) > 0.2) continue;
      const y = heightAt(x, z);
      const s = 0.8 + rnd() * 0.9;
      q.setFromEuler(new THREE.Euler(0, rnd() * 6, 0));
      m.compose(new THREE.Vector3(x, y - 0.2, z), q, sv.set(s, s * (0.9 + rnd() * 0.4), s));
      trunks.setMatrixAt(i, m); canopies.setMatrixAt(i, m);
      i++;
    }
    trunks.count = canopies.count = i;
    trunks.castShadow = canopies.castShadow = true;
    canopies.receiveShadow = true;
    scene.add(trunks, canopies);
  }

  // Grass tufts and flowers on the walkable ground.
  scatterGrass(scene, rnd);

  // Ruins: fluted columns with capitals (cover in Pillar Court and on the terrace).
  const marble = stoneMaterial(0xd8cbb4, 0xf6efe2, false);
  const colGeo = new THREE.CylinderGeometry(0.85, 0.95, 1, 12, 1); colGeo.translate(0, 0.5, 0);
  const capGeo = new THREE.BoxGeometry(2.4, 0.45, 2.4);
  const baseGeo = new THREE.BoxGeometry(2.3, 0.4, 2.3);
  for (const p of PILLARS) {
    const isl = ISLANDS[p.island];
    const broken = rnd() < 0.35;
    const h = broken ? p.h * (0.45 + rnd() * 0.3) : p.h;
    const col = new THREE.Mesh(colGeo, marble);
    col.position.set(p.x, isl.y + 0.35, p.z);
    col.scale.set(p.r * 0.95, h, p.r * 0.95);
    const base = new THREE.Mesh(baseGeo, marble);
    base.position.set(p.x, isl.y + 0.2, p.z); base.scale.setScalar(p.r * 0.95);
    scene.add(col, base);
    for (const o of [col, base]) { o.castShadow = true; o.receiveShadow = true; }
    if (!broken) {
      const cap = new THREE.Mesh(capGeo, marble);
      cap.position.set(p.x, isl.y + 0.35 + h + 0.2, p.z); cap.scale.setScalar(p.r * 0.95);
      cap.castShadow = true; scene.add(cap);
    } else {
      // fallen drum lying next to it
      const drum = new THREE.Mesh(colGeo, marble);
      drum.scale.set(p.r * 0.9, 1.6, p.r * 0.9);
      drum.rotation.set(Math.PI / 2, 0, rnd() * 6);
      drum.position.set(p.x + 2.2, isl.y + p.r * 0.85, p.z + 1);
      drum.castShadow = true; scene.add(drum);
    }
  }

  // Water pools: stylized living water.
  const poolMat = waterMaterial({ opacity: 0.88, flow: 0.6, scale: 0.5, disc: true });
  for (const p of POOLS) {
    const isl = ISLANDS[p.island];
    const w = new THREE.Mesh(new THREE.CircleGeometry(p.r, 40), poolMat);
    w.rotation.x = -Math.PI / 2;
    w.position.set(p.x, isl.y + 0.04, p.z);
    scene.add(w);
    const rim = new THREE.Mesh(new THREE.TorusGeometry(p.r, 0.22, 6, 40), rockMat);
    rim.rotation.x = Math.PI / 2; rim.position.set(p.x, isl.y + 0.02, p.z); rim.scale.z = 0.5;
    scene.add(rim);
  }

  // Rock gates: a wall of stacked boulders across each gated path; it sinks into the ground when opened.
  const gates: { gate: number; group: THREE.Group; open: boolean; t: number }[] = [];
  for (const b of BRIDGES) {
    if (b.gate < 0) continue;
    const s = gateSpot(b);
    const g = new THREE.Group();
    const across = b.w + 5;
    for (let k = 0; k < 16; k++) {
      const r = 1.4 + rnd() * 1.3;
      const mesh = new THREE.Mesh(bGeo, rockMat);
      mesh.position.set(-across / 2 + (k % 8) * (across / 7) + (rnd() - 0.5), r * 0.6 + Math.floor(k / 8) * 2.4, (rnd() - 0.5) * 1.5);
      mesh.scale.set(r * 1.2, r, r);
      mesh.rotation.set(rnd() * 3, rnd() * 3, rnd() * 3);
      mesh.castShadow = true; mesh.receiveShadow = true;
      g.add(mesh);
    }
    // glowing seal so players know it will open
    const seal = new THREE.Mesh(new THREE.TorusGeometry(1.6, 0.16, 6, 32), new THREE.MeshBasicNodeMaterial({ color: new THREE.Color(1.6, 0.5, 2.4) }));
    seal.position.set(0, 3.2, 1.6);
    g.add(seal);
    g.position.set(s.x, s.y, s.z);
    g.rotation.y = s.yaw;
    scene.add(g);
    gates.push({ gate: b.gate, group: g, open: false, t: 0 });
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

  // Distant mountains: big soft cones fading into the haze.
  const farGeo = new THREE.ConeGeometry(1, 1, 9, 3);
  jitter(farGeo, 0.08, rnd);
  const farMat = new THREE.MeshStandardNodeMaterial({ roughness: 1, flatShading: true });
  farMat.colorNode = mix(color(0x8f7a8a), color(0xd9c3b0), smoothstep(0.0, 80.0, positionWorld.y));
  const far = new THREE.InstancedMesh(farGeo, farMat, 36);
  const fm = new THREE.Matrix4();
  for (let i = 0; i < far.count; i++) {
    const a = Math.PI * (1.05 + rnd() * 0.9), d = 300 + rnd() * 250, s = 60 + rnd() * 90;
    fm.compose(new THREE.Vector3(Math.cos(a) * d, s * 0.35 - 10, -100 + Math.sin(a) * d), new THREE.Quaternion().setFromEuler(new THREE.Euler(0, rnd() * 6, 0)), new THREE.Vector3(s * 1.4, s, s * 1.4));
    far.setMatrixAt(i, fm);
  }
  scene.add(far);

  // Pollen and sparkles drifting through the valley.
  const MOTES = 400;
  const pos = new Float32Array(MOTES * 3);
  for (let i = 0; i < MOTES; i++) {
    const isl = ISLANDS[Math.floor(rnd() * ISLANDS.length)];
    const a = rnd() * Math.PI * 2, d = rnd() * (isl.r + 8);
    pos.set([isl.x + Math.cos(a) * d, isl.y + rnd() * 8 + 0.5, isl.z + Math.sin(a) * d], i * 3);
  }
  const moteGeo = new THREE.BufferGeometry();
  moteGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const moteMat = new THREE.PointsNodeMaterial({ size: 2, sizeAttenuation: false, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
  moteMat.positionNode = positionLocal.add(vec3(sin(time.mul(0.5).add(positionLocal.z)).mul(0.6), sin(time.mul(0.3).add(positionLocal.x)).mul(1.2), 0));
  moteMat.colorNode = vec3(1.6, 1.5, 1.0).mul(sin(time.mul(2).add(positionLocal.x.mul(3))).mul(0.4).add(0.6));
  scene.add(new THREE.Points(moteGeo, moteMat));
  function gateBaseY(g: { group: THREE.Group }): number { return g.group.userData.y as number; }
  for (const g of gates) { g.group.userData.y = g.group.position.y; g.group.userData.x = g.group.position.x; }

  const sunOffset = new THREE.Vector3(30, 60, 25);
  return {
    update(dt, focus) {
      sun.position.copy(focus).add(sunOffset);
      sun.target.position.copy(focus);
      storm.rotation.z += dt * 0.05;
      big.rotation.y += dt * 0.15;
      for (const g of gates) {
        if (!g.open || g.t >= 1) continue;
        g.t = Math.min(1, g.t + dt / 1.6);
        g.group.position.y = gateBaseY(g) - g.t * g.t * 9;
        g.group.position.x = g.group.userData.x + (g.t < 1 ? (Math.random() - 0.5) * 0.25 : 0);
        if (g.t >= 1) g.group.visible = false;
      }
    },
    setGate(gate, open) {
      for (const g of gates) if (g.gate === gate && g.open !== open) { g.open = open; g.t = open ? 0 : 1; if (!open) { g.group.visible = true; g.group.position.y = gateBaseY(g); } }
    },
    setBarrier(island, on) { barriers[island].visible = on; },
  };
}

function scatterGrass(scene: THREE.Scene, rnd: () => number): void {
  const blade = new THREE.ConeGeometry(0.11, 0.6, 3);
  blade.translate(0, 0.27, 0);
  const COUNT = 16000;
  const mat = new THREE.MeshStandardNodeMaterial({ roughness: 0.9 });
  const sway = sin(time.mul(1.8).add(positionWorld.x.mul(0.6)).add(positionWorld.z.mul(0.4))).mul(positionLocal.y).mul(0.25);
  mat.positionNode = positionLocal.add(vec3(sway, 0, sway.mul(0.5)));
  const im = new THREE.InstancedMesh(blade, mat, COUNT);
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), c = new THREE.Color();
  let i = 0;
  while (i < COUNT) {
    const isl = ISLANDS[Math.floor(rnd() * ISLANDS.length)];
    const a = rnd() * Math.PI * 2, d = Math.sqrt(rnd()) * (isl.r + 6);
    const x = isl.x + Math.cos(a) * d, z = isl.z + Math.sin(a) * d;
    const gy = groundAt(x, z, () => true);
    if (gy === null || (z > 2 && Math.abs(x) < 40)) continue;
    if (POOLS.some((p) => (x - p.x) ** 2 + (z - p.z) ** 2 < (p.r + 0.3) ** 2)) continue;
    const s = 0.45 + rnd() * 0.45;
    q.setFromEuler(new THREE.Euler((rnd() - 0.5) * 0.4, rnd() * 6, (rnd() - 0.5) * 0.4));
    m.compose(new THREE.Vector3(x, gy, z), q, new THREE.Vector3(s, s * (0.7 + rnd() * 0.8), s));
    im.setMatrixAt(i, m);
    const flower = rnd() < 0.03;
    im.setColorAt(i, flower ? c.setHSL(rnd(), 0.8, 0.65) : c.setHex(GRASS[Math.floor(rnd() * GRASS.length)]).multiplyScalar(0.8 + rnd() * 0.4));
    i++;
  }
  im.receiveShadow = true;
  scene.add(im);
}

function smoothstep01(t: number): number { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); }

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
