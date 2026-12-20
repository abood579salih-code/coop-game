import * as THREE from 'three/webgpu';
import { float, mix, sin, smoothstep, time, uniform, uv, vec3 } from 'three/tsl';
import { El, ELEMENTS, INFO } from '../game/elements';
import { createHero, type Hero } from '../game/heroes';
import type { Drive } from '../game/animator';
import { groundAt } from '../game/level';
import { yieldMain } from '../perf';

/**
 * The lobby stage: your hero (and your friends' heroes) standing in the valley at the spawn point,
 * idling with small flourishes, each on a softly glowing element circle with motes rising around them.
 * The camera frames them on the right of the screen, leaving the left side to the menu.
 */

const STILL: Drive = { vx: 0, vy: 0, vz: 0, grounded: true, down: false, riding: false, carve: 0, sliding: false, gliding: false, aimYaw: 0, aimPitch: 0, holding: false };
const MOTES = 16;
/** Where each party member stands, relative to the stage centre (x right, z toward the camera). */
const SPOTS = [[0, 0], [-1.45, -1.1], [1.45, -1.1], [-2.7, -2.3]] as const;

interface Stand {
  el: El | null;
  hero: Hero | null;
  loading: number; // bumps on each element change, so a slow load for an old element is dropped
  g: THREE.Group; // circle + motes
  ring: THREE.Mesh;
  glow: { value: THREE.Vector3 };
  pop: { value: number };
  motes: THREE.InstancedMesh;
  seed: number[];
  flourish: number;
  burst: number;
  drive: Drive;
}

export class Showcase {
  readonly group = new THREE.Group();
  private stands: Stand[] = [];
  private base = new THREE.Vector3();
  private t = 0;
  private m = new THREE.Matrix4();
  private q = new THREE.Quaternion();
  private s = new THREE.Vector3();
  private p = new THREE.Vector3();
  private tmp = new THREE.Vector3();
  /** Built heroes not standing on stage, by element: switching reuses them instead of building new ones. */
  private spare = new Map<El, Hero[]>();
  /** Frames left of the warm-up where every element's hero (and every stand's circle) is drawn once. */
  private warm = 0;
  private warmList: Hero[] = [];

  constructor(private scene: THREE.Scene, private camera: THREE.PerspectiveCamera) {
    const x = 0, z = 1.5;
    this.base.set(x, groundAt(x, z, () => true) ?? 0, z);
    this.group.position.copy(this.base);
    scene.add(this.group);
    for (let i = 0; i < SPOTS.length; i++) this.stands.push(this.makeStand(i));
  }

  private makeStand(i: number): Stand {
    const g = new THREE.Group();
    g.position.set(SPOTS[i][0], 0, SPOTS[i][1]);
    g.visible = false;
    this.group.add(g);
    const glow = uniform(new THREE.Vector3(1, 1, 1));
    const pop = uniform(0);
    // Ground circle: a bright rim, a soft inner wash and a slow pulse; `pop` flashes it outward on a change.
    const ringMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    const d = uv().sub(0.5).length().mul(2);
    const rim = smoothstep(0.72, 0.9, d).mul(smoothstep(1.0, 0.9, d));
    const wash = float(1).sub(d).max(0).pow(1.6).mul(0.32);
    const pulse = sin(time.mul(1.6).add(i)).mul(0.15).add(0.85);
    const shock = smoothstep(0.12, 0.0, d.sub(float(1).sub(pop).mul(0.9)).abs()).mul(pop);
    ringMat.colorNode = vec3(glow).mul(rim.mul(0.9).add(wash).mul(pulse).add(shock.mul(2.5)));
    ringMat.opacityNode = float(1);
    const ring = new THREE.Mesh(new THREE.CircleGeometry(0.85, 48), ringMat);
    ring.rotation.x = -Math.PI / 2; ring.position.y = 0.03;
    ring.renderOrder = 2;
    g.add(ring);
    // Rising motes: small bright beads spiralling up around the hero.
    const moteMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    moteMat.colorNode = mix(vec3(glow), vec3(glow).mul(0.4).add(1.2), 0.25);
    const motes = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(0.022, 0), moteMat, MOTES);
    motes.frustumCulled = false;
    g.add(motes);
    const seed = Array.from({ length: MOTES }, () => Math.random());
    return { el: null, hero: null, loading: 0, g, ring, glow: glow as unknown as Stand['glow'], pop: pop as unknown as Stand['pop'], motes, seed, flourish: 3 + Math.random() * 4, burst: 0, drive: { ...STILL, aimYaw: Math.atan2(SPOTS[i][0] + 1.25, SPOTS[i][1] - 3.9) - 0.25, aimPitch: -0.05 } };
  }

  /** Who stands on stage, in order (you first). `null` leaves that spot empty. */
  setParty(els: (El | null)[]): void {
    for (let i = 0; i < this.stands.length; i++) this.setStand(i, els[i] ?? null);
  }

  private setStand(i: number, el: El | null): void {
    const st = this.stands[i];
    if (st.el === el) return;
    const changed = st.el !== null && el !== null;
    st.el = el;
    const ticket = ++st.loading;
    if (el === null) { this.dropHero(st); st.g.visible = false; return; }
    const gl = INFO[el].glow;
    st.glow.value.set(gl[0] * 0.55, gl[1] * 0.55, gl[2] * 0.55);
    st.g.visible = true;
    if (changed) st.burst = 1;
    const place = (h: Hero) => {
      this.dropHero(st);
      st.hero = h;
      h.root.position.set(SPOTS[i][0], 0, SPOTS[i][1]);
      // face the camera, a little turned toward the screen centre (a 3/4 stance reads better than flat-on)
      h.anim.snapFacing(st.drive.aimYaw);
      this.group.add(h.root);
      h.update(0.016, st.drive);
      // greet with a flourish when chosen
      if (changed || i === 0) h.cast('tech');
    };
    // a built hero of this element is waiting: swap in the same frame (no load, no shader build)
    const ready = this.spare.get(el)?.pop();
    if (ready) { place(ready); return; }
    void createHero(el).then((h) => { if (h && ticket === st.loading) place(h); });
  }

  /**
   * Build one hero per element up front (during the loading screen) and draw them all once, so the GPU
   * compiles every element's look before the menu shows. Without this, the first switch to an element froze
   * for a moment while its shaders were built.
   */
  async prepare(): Promise<void> {
    // one hero per slice, the main thread yielded between them (the loading screen keeps animating)
    const made: (Hero | null)[] = [];
    for (const el of ELEMENTS) { made.push(await createHero(el)); await yieldMain(); }
    made.forEach((h, k) => {
      if (!h) return;
      const el = ELEMENTS[k];
      (this.spare.get(el) ?? this.spare.set(el, []).get(el)!).push(h);
      // stand it just behind the stage for the warm-up frames (hidden by the loading screen)
      h.root.position.set(-4 + k * 2, 0, -6);
      this.group.add(h.root);
      this.warmList.push(h);
    });
    for (const st of this.stands) if (st.el === null) { st.g.visible = true; st.g.userData.warm = true; }
    this.warm = 3;
  }

  private dropHero(st: Stand, dispose = false): void {
    if (!st.hero) return;
    this.group.remove(st.hero.root);
    if (dispose) {
      st.hero.root.traverse((o) => { const m = o as THREE.Mesh; if (m.isMesh && !(m as THREE.SkinnedMesh).isSkinnedMesh) m.geometry?.dispose(); });
    }
    // keep it for the next switch back to this element
    else { const el = st.hero.anim.el; (this.spare.get(el) ?? this.spare.set(el, []).get(el)!).push(st.hero); }
    st.hero = null;
  }

  /** Screen position (pixels) just above a stand's head, or null if that spot is empty. */
  labelAt(i: number): { x: number; y: number } | null {
    const st = this.stands[i];
    if (!st || st.el === null) return null;
    this.tmp.set(SPOTS[i][0], 2.15, SPOTS[i][1]).add(this.base).project(this.camera);
    return { x: (this.tmp.x * 0.5 + 0.5) * innerWidth, y: (-this.tmp.y * 0.5 + 0.5) * innerHeight };
  }

  /** Point the camera at the stage: hero right of centre, a slow breathing drift. */
  frame(): void {
    const b = this.base, t = this.t;
    const wide = innerWidth / innerHeight;
    // on narrow screens pull back so the hero still fits beside the menu
    const back = wide < 1.4 ? 1.3 : 0;
    this.camera.position.set(b.x - 1.25 + Math.sin(t * 0.21) * 0.08, b.y + 1.75 + Math.sin(t * 0.33) * 0.03, b.z + 3.9 + back);
    this.camera.lookAt(b.x - 0.95 + Math.sin(t * 0.17) * 0.04, b.y + 1.0, b.z - 0.2);
  }

  update(dt: number): void {
    this.t += dt;
    if (this.warm > 0 && --this.warm === 0) {
      for (const h of this.warmList) if (!this.stands.some((st) => st.hero === h)) this.group.remove(h.root);
      this.warmList = [];
      for (const st of this.stands) if (st.g.userData.warm) { st.g.userData.warm = false; if (st.el === null) st.g.visible = false; }
    }
    for (const h of this.warmList) if (!this.stands.some((st) => st.hero === h)) h.update(dt, STILL);
    const t = this.t;
    for (let i = 0; i < this.stands.length; i++) {
      const st = this.stands[i];
      if (st.el === null) continue;
      if (st.hero) {
        st.hero.update(dt, st.drive);
        // small life: now and then a flourish (a basic cast) so they don't stand like statues
        if ((st.flourish -= dt) <= 0) { st.flourish = 6 + Math.random() * 6; st.hero.cast(Math.random() < 0.7 ? 'basic' : 'tech'); }
      }
      st.burst = Math.max(0, st.burst - dt * 1.6);
      st.pop.value = st.burst;
      // motes: each climbs a slow helix from the circle to above the head, then starts again
      for (let k = 0; k < MOTES; k++) {
        const sd = st.seed[k];
        const u = (t * (0.16 + sd * 0.1) + sd * 7.3) % 1;
        const a = sd * 40 + t * (0.5 + sd * 0.6) + u * 2.2;
        const r = 0.55 + 0.25 * Math.sin(sd * 20) + st.burst * 0.6;
        this.p.set(Math.cos(a) * r, 0.08 + u * 2.3, Math.sin(a) * r);
        const sz = Math.sin(u * Math.PI) * (0.6 + sd * 0.8) * (1 + st.burst * 1.5);
        this.s.setScalar(Math.max(0.001, sz));
        this.m.compose(this.p, this.q, this.s);
        st.motes.setMatrixAt(k, this.m);
      }
      st.motes.instanceMatrix.needsUpdate = true;
    }
    this.frame();
  }

  dispose(): void {
    for (const st of this.stands) this.dropHero(st, true);
    this.scene.remove(this.group);
  }
}
