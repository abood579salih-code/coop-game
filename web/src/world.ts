import * as THREE from 'three/webgpu';
import { abs, dot, float, fract, mix, normalView, positionLocal, positionView, positionWorld, pow, sin, smoothstep, time, vec3 } from 'three/tsl';
import { ISLANDS, LEVEL, POOLS } from './game/level';
import { loadLevel } from './levels';
import { buildFrost } from './env2/frost';
import { buildCover, type CoverView } from './env/cover';
import { buildPlatforms } from './env/platforms';
import { buildSide, type SideView } from './env/side';
import { mulberry32 } from './util';
import { buildSky, buildLights } from './env/sky';
import { buildTerrainSteps } from './env/terrain';
import { buildGateMeshes, buildRocks } from './env/rocks';
import { buildGrassSteps, buildTrees } from './env/foliage';
import { buildRuins } from './env/ruins';
import { buildLandmarks } from './env/landmarks';
import { buildAtmosphere } from './env/atmos';
import { poolWater, seaWater } from './env/water';
import { yieldMain } from './perf';

/**
 * Level 1 visuals: Sunreach Valley, a sunlit coastal canyon in a hand-painted hero-shooter style.
 * Warm sandstone strata, soft meadow greens and teal water read clearly against a painted sky,
 * so the element effects pop. Pieces live in ./env; this file wires them together.
 */
export interface World {
  update: (dt: number, focus: THREE.Vector3) => void;
  /** Switch to level `i` (0 = Sunreach Valley, 1 = Rimefall Pass): loads its data and rebuilds the visuals. */
  setLevel: (i: number) => void;
  /** Side map: flood height (Rising Tide) and which portals glow (usable). */
  setTide: (y: number) => void;
  setPortals: (door: boolean, exit: boolean) => void;
  setGate: (gate: number, open: boolean) => void;
  setBarrier: (island: number, on: boolean) => void;
  /** Graphics detail: grass density 0..1 and shadow map size. */
  setDetail: (grass: number, shadowSize: number) => void;
}

/** One level's visuals. */
export type LevelWorld = Omit<World, 'setLevel' | 'setTide' | 'setPortals'>;

/**
 * The world: builds the current level's visuals and swaps them when the run moves on to the next level.
 * Everything a level adds to the scene is tracked so it can be taken out again.
 */
export function buildWorld(scene: THREE.Scene): World {
  const g = worldSteps(scene);
  let r = g.next();
  while (!r.done) r = g.next();
  return r.value;
}

/** Same world, built a piece at a time with the main thread yielded in between (the loading screen keeps animating). */
export async function buildWorldAsync(scene: THREE.Scene): Promise<World> {
  const g = worldSteps(scene);
  let r = g.next();
  while (!r.done) { await yieldMain(); r = g.next(); }
  return r.value;
}

/** The world's build as steps: every `yield` is a safe place to give the main thread back. */
function* worldSteps(scene: THREE.Scene): Generator<void, World, void> {
  let cur: LevelWorld;
  let cover: CoverView;
  let side: SideView;
  let owned: THREE.Object3D[] = [];
  let detail: [number, number] | null = null;
  const finish = (before: Set<THREE.Object3D>) => {
    cover = buildCover(scene);
    buildPlatforms(scene);
    side = buildSide(scene);
    if (detail) cur.setDetail(detail[0], detail[1]);
    owned = scene.children.filter((o) => !before.has(o));
  };
  const build = (i: number) => {
    const before = new Set(scene.children);
    cur = i === 1 ? buildFrost(scene) : drain(buildValley(scene));
    finish(before);
  };
  {
    const before = new Set(scene.children);
    cur = LEVEL.index === 1 ? buildFrost(scene) : yield* buildValley(scene);
    finish(before);
  }
  return {
    update: (dt, focus) => { cur.update(dt, focus); cover.update(dt); side.update(dt); },
    setTide: (y) => side.setTide(y),
    setPortals: (d, x) => side.setPortals(d, x),
    setGate: (g, open) => cur.setGate(g, open),
    setBarrier: (i, on) => cur.setBarrier(i, on),
    setDetail(g, shadowSize) { detail = [g, shadowSize]; cur.setDetail(g, shadowSize); },
    setLevel(i) {
      if (i === LEVEL.index) return;
      loadLevel(i);
      for (const o of owned) {
        scene.remove(o);
        o.traverse((c) => { (c as THREE.Mesh).geometry?.dispose(); });
      }
      build(LEVEL.index);
    },
  };
}

/** Run a stepwise build to the end in one go. */
function drain<T>(g: Generator<void, T, void>): T {
  let r = g.next();
  while (!r.done) r = g.next();
  return r.value;
}

/** Level 1: Sunreach Valley (stepwise: see worldSteps). */
function* buildValley(scene: THREE.Scene): Generator<void, LevelWorld, void> {
  const rnd = mulberry32(11);

  const sky = buildSky(scene);
  const lights = buildLights(scene);
  yield;
  yield* buildTerrainSteps(scene);
  yield;

  // Sea beyond the beach.
  const sea = new THREE.Mesh(new THREE.PlaneGeometry(1200, 600, 1, 1), seaWater(14));
  sea.rotation.x = -Math.PI / 2;
  sea.position.set(0, -0.7, 300);
  scene.add(sea);

  yield;
  const rocks = buildRocks(scene, rnd);
  yield;
  const tree = buildTrees(scene, rnd);
  yield;
  const grass = yield* buildGrassSteps(scene, rnd);
  yield;
  buildRuins(scene, rnd);
  yield;
  const marks = buildLandmarks(scene, rnd, tree);
  yield;

  // Pools: clear tide water with caustics and a foamy edge.
  const poolMat = poolWater({ disc: true });
  for (const p of POOLS) {
    const isl = ISLANDS[p.island];
    const w = new THREE.Mesh(new THREE.CircleGeometry(p.r, 48), poolMat);
    w.rotation.x = -Math.PI / 2;
    w.position.set(p.x, isl.y + 0.05, p.z);
    w.renderOrder = 1;
    scene.add(w);
  }

  yield;
  // Rock gates: a stacked stone wall across each gated path; it sinks into the ground when opened.
  const gates = buildGateMeshes(rnd, rocks.geos, rocks.stone).map(({ group, gate }) => {
    scene.add(group);
    group.userData.y = group.position.y; group.userData.x = group.position.x;
    return { gate, group, open: false, t: 0 };
  });

  // Arena barriers: a shimmering curtain of rising light around an area while its fight is on.
  const barrierMat = new THREE.MeshBasicNodeMaterial({ transparent: true, side: THREE.DoubleSide, depthWrite: false, blending: THREE.AdditiveBlending, fog: false });
  const hgt = positionLocal.y.add(1.75).div(3.5); // 0 bottom .. 1 top
  const fres = pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), 1.5);
  const ribs = smoothstep(0.85, 1.0, sin(positionWorld.x.add(positionWorld.z).mul(1.3)).mul(0.5).add(0.5));
  const rise = smoothstep(0.75, 1.0, fract(hgt.mul(2.0).sub(time.mul(0.6))));
  barrierMat.colorNode = mix(vec3(1.3, 0.35, 1.5), vec3(2.0, 0.9, 2.2), rise);
  barrierMat.opacityNode = smoothstep(1.0, 0.0, hgt).mul(fres.mul(0.1).add(0.025).add(ribs.mul(0.04)).add(rise.mul(0.08)));
  const barriers = ISLANDS.map((isl) => {
    const m = new THREE.Mesh(new THREE.CylinderGeometry(isl.r + 0.4, isl.r + 0.4, 3.5, 72, 1, true), barrierMat);
    m.position.set(isl.x, isl.y + 1.75, isl.z);
    m.visible = false;
    scene.add(m);
    return m;
  });

  yield;
  const atmos = buildAtmosphere(scene, rnd);

  return {
    update(dt, focus) {
      lights.update(focus);
      sky.mesh.position.set(focus.x, 0, focus.z);
      atmos.update(focus);
      marks.update(dt);
      for (const g of gates) {
        if (!g.open || g.t >= 1) continue;
        g.t = Math.min(1, g.t + dt / 1.6);
        g.group.position.y = (g.group.userData.y as number) - g.t * g.t * 9;
        g.group.position.x = (g.group.userData.x as number) + (g.t < 1 ? (Math.random() - 0.5) * 0.25 : 0);
        if (g.t >= 1) g.group.visible = false;
      }
    },
    setGate(gate, open) {
      for (const g of gates) if (g.gate === gate && g.open !== open) { g.open = open; g.t = open ? 0 : 1; if (!open) { g.group.visible = true; g.group.position.y = g.group.userData.y as number; } }
    },
    setBarrier(island, on) { barriers[island].visible = on; },
    setDetail(g, shadowSize) { grass.setDensity(g); lights.setShadowSize(shadowSize); },
  };
}
