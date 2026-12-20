import * as THREE from 'three/webgpu';
import { cubeTexture, positionLocal } from 'three/tsl';

/**
 * The painted skies are drawn by a heavy shader (several layers of cloud noise for every sky pixel, every frame).
 * On weaker graphics presets the sky is rendered once into a cube texture and the sky dome then just looks it up:
 * the same picture for a fraction of the cost, only the clouds stop drifting.
 *
 * Any mesh with `userData.sky = true` in the scene is the sky; when a level change swaps it, the new one is baked.
 */
export class SkyBaker {
  private rt = new THREE.CubeRenderTarget(512, { type: THREE.HalfFloatType });
  private cam = new THREE.CubeCamera(1, 2000, this.rt);
  private bakeScene = new THREE.Scene();
  private baked = new THREE.MeshBasicNodeMaterial({ side: THREE.BackSide, depthWrite: false, fog: false });
  private sky: THREE.Mesh | null = null;
  private live: THREE.Material | null = null;
  private bakedFor: THREE.Material | null = null;
  private n = 0;
  enabled = false;

  constructor(private renderer: THREE.WebGPURenderer, private scene: THREE.Scene) {
    this.baked.colorNode = cubeTexture(this.rt.texture, positionLocal.normalize());
    this.baked.name = 'skyBaked';
    this.bakeScene.add(this.cam);
  }

  /** Call every frame (cheap): finds the sky, bakes it when needed, and swaps the material. */
  update(): void {
    if (!this.sky || !this.sky.parent || (++this.n % 30 === 0 && this.sky.parent !== this.scene)) this.find();
    const sky = this.sky;
    if (!sky) return;
    if (!this.enabled) {
      if (sky.material === this.baked && this.live) sky.material = this.live;
      return;
    }
    if (this.bakedFor !== this.live) this.bake();
    if (sky.material !== this.baked) sky.material = this.baked;
  }

  private find(): void {
    const prev = this.sky;
    if (prev && this.live && prev.material === this.baked) prev.material = this.live;
    this.sky = (this.scene.children.find((o) => o.userData.sky) as THREE.Mesh | undefined) ?? null;
    this.live = this.sky ? (this.sky.material as THREE.Material) : null;
  }

  private bake(): void {
    const sky = this.sky!;
    const tmp = new THREE.Mesh(sky.geometry, this.live!);
    tmp.frustumCulled = false;
    this.bakeScene.add(tmp);
    const target = this.renderer.getRenderTarget();
    this.cam.position.set(0, 0, 0);
    this.cam.update(this.renderer, this.bakeScene);
    this.renderer.setRenderTarget(target);
    this.bakeScene.remove(tmp);
    this.bakedFor = this.live;
  }
}
