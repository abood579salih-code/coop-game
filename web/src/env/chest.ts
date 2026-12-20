import * as THREE from 'three/webgpu';
import { float, positionLocal, smoothstep, time, sin, vec3 } from 'three/tsl';

/**
 * The reward chest: wood body, curved lid, iron bands and a gold lock, with a soft light beam, a glow ring on the
 * ground and a few sparkles so it can be found from across the island. One mesh group, built once and reused:
 * `show()` places it, `hide()` removes it. It is local to this player (nobody else sees your chest).
 */
export class ChestMesh {
  readonly group = new THREE.Group();
  private lid = new THREE.Group();
  private sparks: THREE.Mesh[] = [];
  private beam: THREE.Mesh;
  private ring: THREE.Mesh;
  private t = 0;
  private open = 0;

  constructor() {
    const wood = new THREE.MeshStandardNodeMaterial({ color: 0x8a5a2b, roughness: 0.85 });
    const iron = new THREE.MeshStandardNodeMaterial({ color: 0x2f3440, roughness: 0.45, metalness: 0.8 });
    const gold = new THREE.MeshStandardNodeMaterial({ color: 0xffc94a, roughness: 0.3, metalness: 0.9, emissive: 0x7a4a00 });
    const add = (m: THREE.Mesh, to: THREE.Object3D, x = 0, y = 0, z = 0) => { m.position.set(x, y, z); to.add(m); return m; };
    // body
    add(new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.8, 0.95), wood), this.group, 0, 0.4);
    for (const x of [-0.5, 0.5]) add(new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.84, 1.0), iron), this.group, x, 0.4);
    add(new THREE.Mesh(new THREE.BoxGeometry(1.56, 0.1, 1.0), iron), this.group, 0, 0.05);
    // lid: half cylinder lying along x, hinged at the back edge
    const lidGeo = new THREE.CylinderGeometry(0.5, 0.5, 1.5, 14, 1, false, 0, Math.PI);
    lidGeo.rotateZ(Math.PI / 2); lidGeo.rotateY(Math.PI / 2);
    add(new THREE.Mesh(lidGeo, wood), this.lid, 0, 0, 0.0);
    for (const x of [-0.5, 0.5]) { const b = new THREE.Mesh(new THREE.CylinderGeometry(0.53, 0.53, 0.14, 14, 1, true, 0, Math.PI), iron); b.rotation.z = Math.PI / 2; b.rotation.y = Math.PI / 2; add(b, this.lid, x, 0, 0); }
    this.lid.position.set(0, 0.8, -0.47);
    this.lid.children.forEach((c) => c.position.z += 0.47);
    this.group.add(this.lid);
    add(new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.26, 0.1), gold), this.group, 0, 0.72, 0.52);
    // glow: additive beam (fades upward), ground ring, sparkles
    const glow = (op: number) => { const m = new THREE.MeshBasicNodeMaterial({ color: 0xffffff, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
      m.colorNode = vec3(1.0, 0.72, 0.25).mul(1.4);
      m.opacityNode = float(op).mul(float(1).sub(smoothstep(float(0), float(1), positionLocal.y.add(0.5)))).mul(sin(time.mul(2)).mul(0.15).add(0.85));
      return m; };
    this.beam = new THREE.Mesh(new THREE.CylinderGeometry(0.25, 0.45, 6, 16, 1, true), glow(0.2));
    this.beam.position.y = 3.6; this.group.add(this.beam);
    const ringMat = new THREE.MeshBasicNodeMaterial({ color: 0xffc860, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, opacity: 0.8, side: THREE.DoubleSide });
    this.ring = new THREE.Mesh(new THREE.RingGeometry(1.4, 1.9, 32), ringMat);
    this.ring.rotation.x = -Math.PI / 2; this.ring.position.y = 0.05; this.group.add(this.ring);
    const sg = new THREE.OctahedronGeometry(0.07, 0);
    const sm = new THREE.MeshBasicNodeMaterial({ color: 0xfff0b0 });
    for (let i = 0; i < 8; i++) { const s = new THREE.Mesh(sg, sm); this.group.add(s); this.sparks.push(s); }
    this.group.traverse((o) => { o.frustumCulled = false; });
    this.group.visible = false;
  }

  show(scene: THREE.Scene, x: number, y: number, z: number, yaw: number): void {
    if (!this.group.parent) scene.add(this.group);
    this.group.position.set(x, y, z); this.group.rotation.y = yaw;
    this.group.visible = true; this.t = 0; this.open = 0;
  }
  hide(): void { this.group.visible = false; }
  get visible(): boolean { return this.group.visible; }

  /** `near`: the player is close enough to open it (the lid lifts a crack). */
  update(dt: number, near: boolean): void {
    if (!this.group.visible) return;
    this.t += dt;
    this.open += ((near ? 0.35 : 0) - this.open) * Math.min(1, dt * 6);
    this.lid.rotation.x = -this.open;
    this.ring.scale.setScalar(1 + Math.sin(this.t * 2) * 0.06);
    for (let i = 0; i < this.sparks.length; i++) {
      const s = this.sparks[i], k = (this.t * 0.35 + i / this.sparks.length) % 1, a = i * 2.4 + this.t * 0.8;
      s.position.set(Math.cos(a) * (0.5 + k * 0.5), 0.9 + k * 3, Math.sin(a) * (0.5 + k * 0.5));
      s.scale.setScalar(Math.sin(k * Math.PI) * 1.4 + 0.01);
      s.rotation.y = this.t * 3;
    }
  }
}
