import * as THREE from 'three/webgpu';
import { GLTFLoader, type GLTF } from 'three/addons/loaders/GLTFLoader.js';
import { clone as cloneSkinned } from 'three/addons/utils/SkeletonUtils.js';
import { El } from './elements';

/**
 * Animated heroes, borrowed from the CAPERS crew for now (one per element).
 * Each model comes with idle, run, jump and power_up; hero_anims.glb adds fall, land and victory.
 */
const MODEL: Record<El, { file: string; style: string }> = {
  [El.Fire]: { file: 'showoff', style: 'showoff' },
  [El.Water]: { file: 'professional', style: 'professional' },
  [El.Earth]: { file: 'heavy', style: 'heavy' },
  [El.Lightning]: { file: 'menace', style: 'menace' },
  [El.Air]: { file: 'professional', style: 'professional' },
};

const loader = new GLTFLoader();
const cache = new Map<string, Promise<GLTF>>();
function load(name: string): Promise<GLTF> {
  let p = cache.get(name);
  if (!p) { p = loader.loadAsync(`./models/${name}.glb`); cache.set(name, p); }
  return p;
}
export function preloadHeroes(): void { for (const m of Object.values(MODEL)) void load(m.file); void load('hero_anims'); }

export interface HeroRig {
  update: (dt: number, speed: number, grounded: boolean, down: boolean) => void;
  cast: () => void;
  hand: THREE.Object3D | null;
}

/** Puts the animated model into `holder` when loaded; until then the holder shows its placeholder. */
export async function attachHero(holder: THREE.Group, el: El, placeholder: THREE.Object3D[]): Promise<HeroRig | null> {
  const def = MODEL[el];
  let gltf: GLTF, extra: GLTF;
  try { [gltf, extra] = await Promise.all([load(def.file), load('hero_anims')]); } catch { return null; }
  const model = cloneSkinned(gltf.scene) as THREE.Group;
  model.traverse((o) => {
    const m = o as THREE.Mesh;
    if (m.isMesh) { m.castShadow = true; m.frustumCulled = false; }
  });
  // Normalise height to about 1.75 m with feet on the ground.
  const box = new THREE.Box3().setFromObject(model);
  const h = box.max.y - box.min.y || 1;
  const s = 1.75 / h;
  model.scale.setScalar(s);
  model.position.y = -box.min.y * s;
  for (const p of placeholder) p.visible = false;
  holder.add(model);

  const mixer = new THREE.AnimationMixer(model);
  const clips = [...gltf.animations, ...extra.animations];
  const get = (...names: string[]) => {
    for (const n of names) { const c = clips.find((q) => q.name === n); if (c) return mixer.clipAction(c); }
    return null;
  };
  const idle = get(`idle_${def.style}`, 'idle');
  const run = get(`run_${def.style}`, 'run');
  const jump = get('fall', 'jump');
  const cast = get('power_up');
  const knocked = get('caught', 'busted');
  const loops = [idle, run, jump].filter(Boolean) as THREE.AnimationAction[];
  for (const a of loops) { a.play(); a.setEffectiveWeight(0); }
  idle?.setEffectiveWeight(1);
  if (cast) { cast.setLoop(THREE.LoopOnce, 1); cast.clampWhenFinished = false; }
  if (knocked) { knocked.setLoop(THREE.LoopOnce, 1); knocked.clampWhenFinished = true; }
  let w = { idle: 1, run: 0, jump: 0 };
  let wasDown = false;
  let castT = 0;
  const hand = model.getObjectByName('RightHand') ?? null;

  return {
    hand,
    update(dt, speed, grounded, down) {
      if (down !== wasDown) {
        wasDown = down;
        if (down && knocked) { knocked.reset().setEffectiveWeight(1).play(); }
        else knocked?.stop();
      }
      const target = down ? { idle: 0, run: 0, jump: 0 } : !grounded ? { idle: 0, run: 0, jump: 1 } : speed > 0.6 ? { idle: 0, run: 1, jump: 0 } : { idle: 1, run: 0, jump: 0 };
      const k = Math.min(1, dt * 10);
      w = { idle: w.idle + (target.idle - w.idle) * k, run: w.run + (target.run - w.run) * k, jump: w.jump + (target.jump - w.jump) * k };
      idle?.setEffectiveWeight(w.idle);
      run?.setEffectiveWeight(w.run);
      jump?.setEffectiveWeight(w.jump);
      if (run) run.timeScale = Math.max(0.6, speed / 6);
      if (castT > 0) castT -= dt;
      mixer.update(dt);
    },
    cast() {
      if (!cast || castT > 0) return;
      castT = 0.5;
      cast.reset().setEffectiveWeight(0.85).fadeOut(0.5).play();
    },
  };
}
