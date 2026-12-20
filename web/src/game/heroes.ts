import * as THREE from 'three/webgpu';
import { GLTFLoader, type GLTF } from 'three/addons/loaders/GLTFLoader.js';
import { clone as cloneSkinned } from 'three/addons/utils/SkeletonUtils.js';
import { abs, color, dot, float, mix, mx_noise_float, normalView, normalWorld, positionGeometry, positionView, pow, sin, smoothstep, uniform, uv, vec3 } from 'three/tsl';
import { El, INFO } from './elements';
import { HeroAnimator, type CastKind, type Drive } from './animator';

/**
 * The hero: one rigged body for every element (Quaternius "Universal Animation Library", CC0), dressed
 * per element with a painted look and a few pieces attached to the bones (bracers, belt and sash, headband,
 * shoulder guard or scarf), and a glowing bending orb in each palm. Animation lives in animator.ts.
 */

interface Look { main: number; dark: number; pants: number; boots: number; accent: number; skin: number; hair: number; trim: number }
const LOOK: Record<El, Look> = {
  [El.Fire]: { main: 0xd8452a, dark: 0x7a1d14, pants: 0x3b2420, boots: 0x2a1a16, accent: 0xffb347, skin: 0xe9b48f, hair: 0x2b1a14, trim: 0xffd27a },
  [El.Water]: { main: 0x2c86d8, dark: 0x163f78, pants: 0x1d2c45, boots: 0x1a2232, accent: 0x9fe8ff, skin: 0xf0c9a6, hair: 0x1d2433, trim: 0xd8f6ff },
  [El.Earth]: { main: 0x5f8a43, dark: 0x3c5a2b, pants: 0x8a6a45, boots: 0x4a3424, accent: 0xc9a46a, skin: 0xc98d62, hair: 0x2e2018, trim: 0xe0c48e },
  [El.Lightning]: { main: 0x7b4fe0, dark: 0x35206e, pants: 0x221a3a, boots: 0x18142a, accent: 0xd9ccff, skin: 0xf2cfb4, hair: 0xe9e4ff, trim: 0xf4eeff },
  [El.Air]: { main: 0xe9f6ef, dark: 0x8fd9c0, pants: 0xf4efe2, boots: 0x7c6a56, accent: 0x5fcfaa, skin: 0xe7b791, hair: 0x2f2a28, trim: 0xffb35c },
};

const loader = new GLTFLoader();
let gltfP: Promise<GLTF> | null = null;
function loadHero(): Promise<GLTF> { return (gltfP ??= loader.loadAsync('./models/hero.glb')); }
export function preloadHeroes(): Promise<unknown> { return loadHero().catch(() => null); }

const fresnel = (p: number) => pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), p);

/** Painted body: regions picked from the bind (T-) pose, so clothes follow the body exactly. */
function bodyMaterial(L: Look, glow: [number, number, number], joints: boolean): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.72, metalness: 0 });
  const p = positionGeometry;
  const ax = abs(p.x);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const s = (a: number, b: number, v: any) => smoothstep(a, b, v);
  const n = mx_noise_float(p.mul(9)).mul(0.5).add(0.5);
  const skin = color(L.skin), main = color(L.main), dark = color(L.dark), pants = color(L.pants), boots = color(L.boots), hair = color(L.hair), trim = color(L.trim);
  // legs: trousers, boots from mid-shin down
  let c = mix(boots, pants, s(0.34, 0.37, p.y));
  // tunic: chest and hips, a darker lower hem, and a trim line at the collar
  const tunic = mix(dark, main, s(0.9, 0.96, p.y));
  c = mix(c, tunic, s(0.86, 0.9, p.y));
  // sleeves to just past the elbow, then bare forearms and hands
  const arm = s(0.2, 0.23, ax).mul(s(1.25, 1.3, p.y));
  const sleeve = mix(main, dark, s(0.36, 0.44, ax).mul(0.5));
  c = mix(c, mix(sleeve, skin, s(0.5, 0.53, ax)), arm);
  // neck and head: skin, hair on top and at the back
  const headY = s(1.47, 1.5, p.y).mul(float(1).sub(arm));
  c = mix(c, skin, headY);
  const hairMask = s(1.69, 1.72, p.y.add(p.z.mul(-0.6))).max(s(1.6, 1.64, p.y).mul(s(0.0, -0.05, p.z)));
  c = mix(c, hair, hairMask.mul(headY));
  // collar trim
  c = mix(c, trim, s(1.43, 1.45, p.y).mul(s(1.48, 1.46, p.y)).mul(float(1).sub(arm)));
  // joints: a touch darker so they read as seams, never as purple balls
  if (joints) c = c.mul(0.85);
  // soft painterly variation and a lighter top (hand-painted look)
  const top = normalWorld.y.mul(0.5).add(0.5);
  c = c.mul(n.mul(0.08).add(0.94)).mul(top.mul(0.22).add(0.86));
  m.colorNode = c;
  // element rim light: the bender glows faintly with their element at the silhouette
  m.emissiveNode = vec3(glow[0], glow[1], glow[2]).mul(fresnel(3.2).mul(0.12));
  return m;
}

function solid(hex: number, rough = 0.6, metal = 0): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: rough, metalness: metal });
  m.colorNode = color(hex).mul(normalWorld.y.mul(0.12).add(0.94));
  return m;
}

export interface Hero {
  root: THREE.Group;
  anim: HeroAnimator;
  update(dt: number, d: Drive): void;
  cast(kind: CastKind, charged?: boolean): void;
}

/** Builds the dressed, animated hero for an element. */
export async function createHero(el: El): Promise<Hero | null> {
  let gltf: GLTF;
  try { gltf = await loadHero(); } catch (e) { console.error(e); return null; }
  const L = LOOK[el], info = INFO[el];
  const model = cloneSkinned(gltf.scene) as THREE.Group;
  const bodyMat = bodyMaterial(L, info.glow, false), jointMat = bodyMaterial(L, info.glow, true);
  model.traverse((o) => {
    const m = o as THREE.Mesh;
    if (m.isMesh) {
      m.castShadow = true; m.frustumCulled = false;
      m.material = (m.material as THREE.Material).name === 'M_Joints' ? jointMat : bodyMat;
    }
  });
  model.updateMatrixWorld(true);
  const bone = (n: string) => model.getObjectByName(n) as THREE.Object3D;
  // Pieces are placed in bind-pose world space (T-pose, facing +z, metres) and then attached to their bone.
  const put = (mesh: THREE.Object3D, boneName: string) => { mesh.traverse((o) => { o.castShadow = true; }); model.add(mesh); mesh.updateMatrixWorld(true); bone(boneName).attach(mesh); };
  const accent = solid(L.accent, 0.45, 0.25), dark = solid(L.dark, 0.7), trim = solid(L.trim, 0.4, 0.3);

  // bracers on both forearms, with a trim ring at the wrist
  for (const sd of [1, -1]) {
    const g = new THREE.Group();
    const br = new THREE.Mesh(new THREE.CylinderGeometry(0.058, 0.066, 0.17, 14, 1), accent);
    br.rotation.z = Math.PI / 2; g.add(br);
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.06, 0.012, 6, 16), trim);
    ring.rotation.y = Math.PI / 2; ring.position.x = -sd * 0.085; g.add(ring);
    g.position.set(-sd * 0.62, 1.441, -0.07);
    put(g, sd > 0 ? 'DEF-forearmR' : 'DEF-forearmL');
  }
  // belt with a buckle and a sash tail on the left hip
  {
    const g = new THREE.Group();
    const belt = new THREE.Mesh(new THREE.TorusGeometry(0.158, 0.026, 8, 28), dark);
    belt.rotation.x = Math.PI / 2; belt.scale.set(1, 0.8, 1); g.add(belt);
    const buckle = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.055, 0.02), trim);
    buckle.position.set(0, 0, 0.128); g.add(buckle);
    const sash = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.32, 0.012), accent);
    sash.position.set(0.13, -0.15, 0.06); sash.rotation.set(0.08, 0.5, 0.12); g.add(sash);
    const sash2 = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.24, 0.012), accent);
    sash2.position.set(0.155, -0.11, 0.0); sash2.rotation.set(-0.05, 1.2, 0.18); g.add(sash2);
    g.position.set(0, 0.985, -0.004);
    put(g, 'DEF-hips');
  }
  // headband with two tails at the back
  {
    const g = new THREE.Group();
    const band = new THREE.Mesh(new THREE.TorusGeometry(0.098, 0.016, 6, 24), accent);
    band.rotation.x = Math.PI / 2; band.scale.set(1, 1.15, 1); g.add(band);
    for (const sd of [1, -1]) {
      const tail = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.16, 0.006), accent);
      tail.position.set(sd * 0.025, -0.07, -0.12); tail.rotation.set(0.35, 0, sd * 0.25); g.add(tail);
    }
    g.position.set(0, 1.705, 0.008); g.rotation.x = -0.12;
    put(g, 'DEF-head');
  }
  // element piece: Earth wears a stone shoulder guard, Air a scarf, the others shoulder trims
  if (el === El.Earth) {
    const pad = new THREE.Mesh(new THREE.SphereGeometry(0.11, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2), solid(0x9b8a74, 0.95));
    pad.scale.set(1.15, 0.75, 1.05); pad.position.set(0.2, 1.46, -0.065); pad.rotation.z = -0.35;
    put(pad, 'DEF-upper_armL');
  } else if (el === El.Air) {
    const g = new THREE.Group();
    const sc = new THREE.Mesh(new THREE.TorusGeometry(0.105, 0.035, 8, 20), solid(L.accent, 0.8));
    sc.rotation.x = Math.PI / 2; sc.scale.set(1, 1.2, 1); g.add(sc);
    const tail = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.3, 0.015), solid(L.accent, 0.8));
    tail.position.set(0.05, -0.12, -0.13); tail.rotation.set(0.3, 0, 0.15); g.add(tail);
    g.position.set(0, 1.48, -0.02);
    put(g, 'DEF-spine003');
  } else {
    for (const sd of [1, -1]) {
      const pad = new THREE.Mesh(new THREE.SphereGeometry(0.085, 10, 5, 0, Math.PI * 2, 0, Math.PI / 2.4), el === El.Lightning ? trim : dark);
      pad.scale.set(1.1, 0.55, 1); pad.position.set(sd * 0.2, 1.475, -0.065);
      put(pad, sd > 0 ? 'DEF-upper_armL' : 'DEF-upper_armR');
    }
  }
  // palm orbs: the element, held in each hand; brighter when casting or holding
  const glowU = uniform(0.35);
  // resource glow (Fire heat): the palms grow and burn from orange to white-hot
  const handU = uniform(0);
  const orbMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  orbMat.colorNode = mix(vec3(info.glow[0], info.glow[1], info.glow[2]), vec3(5, 4.2, 3.2), handU.mul(handU)).mul(glowU.mul(0.9).add(0.25).add(handU.mul(0.9)));
  orbMat.opacityNode = pow(abs(dot(normalView, positionView.normalize().negate())), 1.5).mul(glowU.mul(0.6).add(0.4));
  const orbs: THREE.Mesh[] = [];
  for (const sd of [1, -1]) {
    const orb = new THREE.Mesh(new THREE.IcosahedronGeometry(0.055, 1), orbMat);
    orbs.push(orb);
    orb.position.set(-sd * 0.8, 1.43, -0.04);
    model.add(orb); orb.updateMatrixWorld(true); bone(sd > 0 ? 'DEF-handR' : 'DEF-handL').attach(orb);
  }

  const orbBase = orbs.map((o) => o.scale.clone());
  const anim = new HeroAnimator(model, gltf.animations, el);
  const wind = el === El.Air ? windUnderFeet(anim.yawG) : null;
  let glow = 0.35, flash = 0;
  return {
    root: anim.yawG, anim,
    update(dt, d) {
      anim.update(dt, d);
      flash = Math.max(0, flash - dt * 3);
      const target = Math.min(1, 0.3 + (d.holding ? 0.6 : 0) + flash);
      glow += (target - glow) * Math.min(1, dt * 12);
      glowU.value = glow;
      const h = d.hand ?? 0;
      handU.value += (h - handU.value) * Math.min(1, dt * 10);
      const sc = 1 + handU.value * 1.3;
      for (let i = 0; i < orbs.length; i++) orbs[i].scale.copy(orbBase[i]).multiplyScalar(sc);
      wind?.(dt, anim.floatAmt, Math.hypot(d.vx, d.vz), d.grounded);
    },
    cast(kind, charged) { anim.cast(kind, charged); flash = 0.8; },
  };
}

/**
 * Air's float: a soft swirl of wind under the feet holding the hero up. Thin curved streaks (two pale ones close
 * under the soles, two wider dusty ones skimming the ground) that whip round at different speeds and fade at
 * both ends, so it reads as moving air, never as a glowing disc. Returns the per-frame update.
 */
function windUnderFeet(parent: THREE.Object3D): (dt: number, amt: number, speed: number, grounded: boolean) => void {
  const strength = uniform(1);
  const mk = (rgb: [number, number, number], alpha: number, additive: boolean) => {
    const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
    if (additive) m.blending = THREE.AdditiveBlending;
    m.colorNode = vec3(rgb[0], rgb[1], rgb[2]);
    // fade in and out along the streak, with a little flicker of gusts along it
    const along = uv().x;
    m.opacityNode = pow(sin(along.mul(Math.PI)), float(1.6)).mul(sin(along.mul(23).add(uv().y.mul(3))).mul(0.25).add(0.75)).mul(strength).mul(alpha);
    return m;
  };
  const pale = mk([0.85, 0.97, 0.93], 0.5, true), dust = mk([0.62, 0.6, 0.52], 0.32, false);
  // [radius, height, arc, spin rad/s, tilt, material]
  const spec: [number, number, number, number, number, THREE.Material][] = [
    [0.2, 0.2, 2.4, 8.5, 0.18, pale],
    [0.27, 0.12, 2.0, -6.5, -0.12, pale],
    [0.42, 0.04, 1.6, 5.5, 0.06, dust],
    [0.5, 0.06, 1.3, -4.2, -0.05, dust],
  ];
  const g = new THREE.Group();
  const rings = spec.map(([r, y, arc, , tilt, mat], i) => {
    const m = new THREE.Mesh(new THREE.TorusGeometry(r, 0.006 + r * 0.012, 3, 36, arc), mat);
    const holder = new THREE.Group();
    holder.position.y = y; holder.rotation.x = -Math.PI / 2 + tilt; holder.rotation.y = tilt * 0.5;
    m.rotation.z = i * 1.7;
    m.frustumCulled = false; m.renderOrder = 3;
    holder.add(m); g.add(holder);
    return m;
  });
  parent.add(g);
  let gust = 0;
  return (dt, amt, speed, grounded) => {
    g.visible = amt > 0.05;
    if (!g.visible) return;
    gust += (Math.min(1, speed / 9) - gust) * Math.min(1, dt * 4);
    // a touch stronger on the move; thinner off the ground (no ground to kick dust from)
    strength.value = amt * (0.8 + gust * 0.5) * (grounded ? 1 : 0.6);
    for (let i = 0; i < rings.length; i++) rings[i].rotation.z += spec[i][3] * (1 + gust * 0.6) * dt;
  };
}
