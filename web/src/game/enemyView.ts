import * as THREE from 'three/webgpu';
import { attribute, color, float, mix, positionLocal, sin, time, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { St } from './elements';
import { Foe } from './level';
import { BOSS_STATES, FOES, ORB_ROW, ROW } from './enemies';

/** What every player sees of the enemies. Fed by host snapshots; smooths movement between them. */
export interface SeenFoe {
  id: number; type: Foe; x: number; y: number; z: number; tx: number; tz: number; ty: number;
  hp: number; status: number; state: number; phase: number; spawning: boolean; yaw: number; tyaw: number; flash: number; prevState: number;
}

const MAX = { [Foe.Grunt]: 96, [Foe.Spitter]: 48, [Foe.Brute]: 16 } as const;

/** Glow attribute: 0 for rock, 1 for the glowing cracks and eyes. */
function part(g: THREE.BufferGeometry, glow: number): THREE.BufferGeometry {
  const ng = g.index ? g.toNonIndexed() : g;
  ng.deleteAttribute('uv');
  ng.setAttribute('glow', new THREE.Float32BufferAttribute(new Array(ng.attributes.position.count).fill(glow), 1));
  return ng;
}

function at(g: THREE.BufferGeometry, x: number, y: number, z: number, sx = 1, sy = 1, sz = 1, rx = 0, ry = 0): THREE.BufferGeometry {
  g.scale(sx, sy, sz); g.rotateX(rx); g.rotateY(ry); g.translate(x, y, z); return g;
}

function gruntGeo(): THREE.BufferGeometry {
  return mergeGeometries([
    part(at(new THREE.DodecahedronGeometry(0.62, 0), 0, 0.75, 0, 1, 0.9, 1.1), 0),
    part(at(new THREE.BoxGeometry(0.42, 0.09, 0.1), 0, 0.95, 0.55), 1),
    part(at(new THREE.ConeGeometry(0.16, 0.55, 4), -0.32, 1.25, 0, 1, 1, 1, 0, 0.6), 1),
    part(at(new THREE.ConeGeometry(0.16, 0.55, 4), 0.32, 1.25, 0, 1, 1, 1, 0, 0.6), 1),
    part(at(new THREE.BoxGeometry(0.22, 0.4, 0.22), -0.3, 0.2, 0), 0),
    part(at(new THREE.BoxGeometry(0.22, 0.4, 0.22), 0.3, 0.2, 0), 0),
  ])!;
}

function spitterGeo(): THREE.BufferGeometry {
  return mergeGeometries([
    part(at(new THREE.OctahedronGeometry(0.6, 0), 0, 1.6, 0, 0.8, 1.3, 0.8), 0),
    part(at(new THREE.SphereGeometry(0.2, 10, 8), 0, 1.65, 0.42), 1),
    part(at(new THREE.TorusGeometry(0.75, 0.05, 4, 20), 0, 1.6, 0, 1, 1, 1, Math.PI / 2), 1),
    part(at(new THREE.ConeGeometry(0.25, 0.7, 5), 0, 0.75, 0, 1, 1, 1, Math.PI), 0),
  ])!;
}

function bruteGeo(): THREE.BufferGeometry {
  return mergeGeometries([
    part(at(new THREE.BoxGeometry(1.8, 1.5, 1.2), 0, 1.6, 0, 1, 1, 1, 0.1), 0),
    part(at(new THREE.DodecahedronGeometry(0.45, 0), 0, 2.6, 0.25), 0),
    part(at(new THREE.BoxGeometry(0.5, 0.08, 0.1), 0, 2.65, 0.66), 1),
    part(at(new THREE.BoxGeometry(0.7, 1.3, 0.7), -1.25, 1.2, 0.2), 0),
    part(at(new THREE.BoxGeometry(0.7, 1.3, 0.7), 1.25, 1.2, 0.2), 0),
    part(at(new THREE.BoxGeometry(0.55, 0.9, 0.6), -0.5, 0.45, 0), 0),
    part(at(new THREE.BoxGeometry(0.55, 0.9, 0.6), 0.5, 0.45, 0), 0),
    part(at(new THREE.OctahedronGeometry(0.35, 0), 0, 1.7, 0.62), 1),
  ])!;
}

function foeMaterial(): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.75, metalness: 0.05, flatShading: true });
  const glow = attribute('glow', 'float');
  const pulse = sin(time.mul(4).add(positionLocal.y.mul(3))).mul(0.25).add(0.75);
  m.colorNode = mix(color(0x2a2233), color(0xff3fa8), glow);
  m.emissiveNode = vec3(3.2, 0.4, 1.8).mul(glow).mul(pulse);
  return m;
}

const TINT: [number, THREE.Color][] = [
  [St.Shock, new THREE.Color(0.75, 0.6, 1.6)],
  [St.Burn, new THREE.Color(1.8, 0.7, 0.3)],
  [St.Soak, new THREE.Color(0.45, 0.85, 1.8)],
  [St.Stagger, new THREE.Color(1.2, 0.95, 0.6)],
];

export class EnemyView {
  readonly foes = new Map<number, SeenFoe>();
  private meshes: Record<number, THREE.InstancedMesh> = {};
  private boss: THREE.Group;
  private bossCore: THREE.Mesh;
  private orbMesh: THREE.InstancedMesh;
  private orbBig: THREE.InstancedMesh;
  private rings: THREE.InstancedMesh; // telegraph rings under winding-up foes
  private waves: { mesh: THREE.Mesh; r: number; speed: number; maxR: number }[] = [];
  private orbs: Float32Array = new Float32Array();
  private m = new THREE.Matrix4();
  private q = new THREE.Quaternion();
  private s = new THREE.Vector3();
  private p = new THREE.Vector3();
  private c = new THREE.Color();
  onDeath: (f: SeenFoe) => void = () => {};
  onSlam: (f: SeenFoe) => void = () => {};

  constructor(private scene: THREE.Scene) {
    const mat = foeMaterial();
    const geos = { [Foe.Grunt]: gruntGeo(), [Foe.Spitter]: spitterGeo(), [Foe.Brute]: bruteGeo() };
    for (const t of [Foe.Grunt, Foe.Spitter, Foe.Brute] as const) {
      const im = new THREE.InstancedMesh(geos[t], mat, MAX[t]);
      im.count = 0; im.castShadow = true; im.frustumCulled = false;
      im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      im.setColorAt(0, new THREE.Color(1, 1, 1));
      scene.add(im);
      this.meshes[t] = im;
    }
    // Boss: a towering crystal golem with a glowing heart.
    this.boss = new THREE.Group();
    const bossMat = foeMaterial();
    const torso = new THREE.Mesh(mergeGeometries([
      part(at(new THREE.DodecahedronGeometry(2.2, 0), 0, 5, 0, 1.2, 1.1, 0.9), 0),
      part(at(new THREE.DodecahedronGeometry(1.1, 0), 0, 7.6, 0.3), 0),
      part(at(new THREE.BoxGeometry(1.4, 0.15, 0.2), 0, 7.7, 1.25), 1),
      part(at(new THREE.BoxGeometry(1.3, 3.2, 1.3), -3.1, 4.4, 0.3, 1, 1, 1, 0.15), 0),
      part(at(new THREE.BoxGeometry(1.3, 3.2, 1.3), 3.1, 4.4, 0.3, 1, 1, 1, 0.15), 0),
      part(at(new THREE.DodecahedronGeometry(1.1, 0), -3.2, 2.4, 0.6), 0),
      part(at(new THREE.DodecahedronGeometry(1.1, 0), 3.2, 2.4, 0.6), 0),
      part(at(new THREE.BoxGeometry(1.2, 2.4, 1.2), -1.1, 1.3, 0), 0),
      part(at(new THREE.BoxGeometry(1.2, 2.4, 1.2), 1.1, 1.3, 0), 0),
      part(at(new THREE.ConeGeometry(0.5, 2.6, 4), -1.6, 7.3, -0.5, 1, 1, 1, -0.4), 1),
      part(at(new THREE.ConeGeometry(0.5, 2.6, 4), 1.6, 7.3, -0.5, 1, 1, 1, -0.4), 1),
      part(at(new THREE.ConeGeometry(0.6, 3.4, 4), 0, 6.6, -1.6, 1, 1, 1, -0.8), 1),
    ])!, bossMat);
    torso.castShadow = true;
    const coreMat = new THREE.MeshBasicNodeMaterial();
    coreMat.colorNode = vec3(6, 1.2, 4).mul(sin(time.mul(6)).mul(0.3).add(1));
    this.bossCore = new THREE.Mesh(new THREE.OctahedronGeometry(0.8, 0), coreMat);
    this.bossCore.position.set(0, 5.2, 1.9);
    this.boss.add(torso, this.bossCore);
    this.boss.visible = false;
    scene.add(this.boss);

    const orbMat = new THREE.MeshBasicNodeMaterial();
    orbMat.colorNode = vec3(5, 0.6, 3.2);
    this.orbMesh = new THREE.InstancedMesh(new THREE.IcosahedronGeometry(0.28, 1), orbMat, 128);
    this.orbBig = new THREE.InstancedMesh(new THREE.OctahedronGeometry(0.55, 0), orbMat, 128);
    for (const o of [this.orbMesh, this.orbBig]) { o.count = 0; o.frustumCulled = false; scene.add(o); }

    const ringMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
    ringMat.colorNode = vec3(3, 0.2, 0.4);
    ringMat.opacityNode = float(0.8);
    const ringGeo = new THREE.RingGeometry(0.85, 1, 48);
    ringGeo.rotateX(-Math.PI / 2);
    this.rings = new THREE.InstancedMesh(ringGeo, ringMat, 24);
    this.rings.count = 0; this.rings.frustumCulled = false;
    scene.add(this.rings);
  }

  /** Apply a host snapshot. */
  apply(foes: Float32Array, orbs: Float32Array): void {
    const seen = new Set<number>();
    for (let i = 0; i < foes.length; i += ROW) {
      const id = foes[i];
      seen.add(id);
      let f = this.foes.get(id);
      const packed = foes[i + 7];
      if (!f) {
        f = { id, type: foes[i + 1] as Foe, x: foes[i + 2], z: foes[i + 3], y: foes[i + 4], tx: 0, tz: 0, ty: 0, hp: 1, status: 0, state: 0, phase: 0, spawning: true, yaw: foes[i + 8], tyaw: 0, flash: 0, prevState: 0 };
        this.foes.set(id, f);
      }
      f.tx = foes[i + 2]; f.tz = foes[i + 3]; f.ty = foes[i + 4];
      if (foes[i + 5] < f.hp) f.flash = 0.12;
      f.hp = foes[i + 5]; f.status = foes[i + 6]; f.tyaw = foes[i + 8];
      const state = packed & 15;
      if (state === BOSS_STATES.SLAM && f.state !== BOSS_STATES.SLAM) this.onSlam(f);
      f.state = state; f.phase = (packed >> 4) & 1; f.spawning = (packed & 32) !== 0;
    }
    for (const [id, f] of this.foes) if (!seen.has(id)) { this.foes.delete(id); this.onDeath(f); }
    this.orbs = orbs;
  }

  addWave(x: number, y: number, z: number, speed: number, maxR: number): void {
    const mat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
    mat.colorNode = vec3(4, 0.5, 2.6);
    const geo = new THREE.CylinderGeometry(1, 1, 0.9, 64, 1, true);
    const mesh = new THREE.Mesh(geo, mat);
    mesh.position.set(x, y + 0.45, z);
    this.scene.add(mesh);
    this.waves.push({ mesh, r: 3, speed, maxR });
  }

  bossFoe(): SeenFoe | null {
    for (const f of this.foes.values()) if (f.type === Foe.Boss) return f;
    return null;
  }

  update(dt: number): void {
    const k = Math.min(1, dt * 14);
    const counts = { [Foe.Grunt]: 0, [Foe.Spitter]: 0, [Foe.Brute]: 0 } as Record<number, number>;
    let rings = 0;
    this.boss.visible = false;
    const t = performance.now() / 1000;
    for (const f of this.foes.values()) {
      f.x += (f.tx - f.x) * k; f.z += (f.tz - f.z) * k; f.y += (f.ty - f.y) * k;
      let dy = f.tyaw - f.yaw; dy = Math.atan2(Math.sin(dy), Math.cos(dy)); f.yaw += dy * k;
      f.flash = Math.max(0, f.flash - dt);
      const spawnS = f.spawning ? 0.3 : 1;
      const pop = 1 + f.flash * 1.2;
      const windup = f.state === BOSS_STATES.WINDUP;
      if (f.type === Foe.Boss) {
        this.boss.visible = true;
        const lift = windup ? 0.6 : 0; // rises before the slam
        this.boss.position.set(f.x, f.y + lift, f.z);
        this.boss.rotation.y = f.yaw;
        this.boss.scale.setScalar(pop * (f.phase ? 1.08 : 1));
        if (windup && rings < 24) this.ring(rings++, f.x, f.y, f.z, 4.5);
        continue;
      }
      const im = this.meshes[f.type];
      const i = counts[f.type]++;
      if (i >= im.instanceMatrix.count) continue;
      const bob = f.type === Foe.Spitter ? Math.sin(t * 3 + f.id) * 0.2 : 0;
      const squash = windup ? 1 + Math.sin(t * 30) * 0.06 : f.state === BOSS_STATES.SLAM ? 0.85 : 1;
      this.q.setFromAxisAngle(THREE.Object3D.DEFAULT_UP, f.yaw);
      this.s.set(pop * spawnS, pop * spawnS * squash, pop * spawnS);
      this.m.compose(this.p.set(f.x, f.y + bob, f.z), this.q, this.s);
      im.setMatrixAt(i, this.m);
      this.c.setRGB(1, 1, 1);
      for (const [bit, col] of TINT) if (f.status & bit) { this.c.copy(col); break; }
      if (f.flash > 0) this.c.setRGB(3, 3, 3);
      im.setColorAt(i, this.c);
      if (windup && f.type === Foe.Brute && rings < 24) this.ring(rings++, f.x, f.y, f.z, FOES[Foe.Brute].range);
    }
    for (const t2 of [Foe.Grunt, Foe.Spitter, Foe.Brute]) {
      const im = this.meshes[t2];
      im.count = Math.min(counts[t2], im.instanceMatrix.count);
      im.instanceMatrix.needsUpdate = true;
      if (im.instanceColor) im.instanceColor.needsUpdate = true;
    }
    this.rings.count = rings;
    this.rings.instanceMatrix.needsUpdate = true;

    // orbs
    let small = 0, big = 0;
    for (let i = 0; i < this.orbs.length; i += ORB_ROW) {
      const isBig = this.orbs[i + 3] > 0;
      const im = isBig ? this.orbBig : this.orbMesh;
      const n = isBig ? big++ : small++;
      if (n >= 128) continue;
      this.q.setFromAxisAngle(THREE.Object3D.DEFAULT_UP, t * 6 + this.orbs[i + 4]);
      this.m.compose(this.p.set(this.orbs[i], this.orbs[i + 1], this.orbs[i + 2]), this.q, this.s.set(1, 1, 1));
      im.setMatrixAt(n, this.m);
    }
    this.orbMesh.count = Math.min(small, 128); this.orbBig.count = Math.min(big, 128);
    this.orbMesh.instanceMatrix.needsUpdate = true; this.orbBig.instanceMatrix.needsUpdate = true;
    // orbs move between snapshots: nudge them forward is not needed at 20 Hz for readability

    for (const w of this.waves) {
      w.r += w.speed * dt;
      w.mesh.scale.set(w.r, 1, w.r);
    }
    this.waves = this.waves.filter((w) => {
      if (w.r < w.maxR) return true;
      this.scene.remove(w.mesh); w.mesh.geometry.dispose(); (w.mesh.material as THREE.Material).dispose(); return false;
    });
  }

  private ring(i: number, x: number, y: number, z: number, r: number): void {
    const pulse = 1 + Math.sin(performance.now() / 60) * 0.03;
    this.m.compose(this.p.set(x, y + 0.06, z), this.q.identity(), this.s.set(r * pulse, 1, r * pulse));
    this.rings.setMatrixAt(i, this.m);
  }

  /** Hit targets for local attacks. */
  targets(): { id: number; x: number; y: number; z: number; r: number; h: number }[] {
    const out = [];
    for (const f of this.foes.values()) {
      if (f.spawning) continue;
      const d = FOES[f.type];
      out.push({ id: f.id, x: f.x, y: f.y, z: f.z, r: d.r, h: d.height });
    }
    return out;
  }
}
