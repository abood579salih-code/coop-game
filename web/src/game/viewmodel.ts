import * as THREE from 'three/webgpu';
import { vec3 } from 'three/tsl';
import { El, INFO } from './elements';

/**
 * First-person hands. Procedural motion sells each move: a snap for basic attacks,
 * a two-handed thrust for techniques, both arms raised for the ultimate.
 */
export class ViewModel {
  readonly group = new THREE.Group();
  private left = new THREE.Group();
  private right = new THREE.Group();
  private orb: THREE.Mesh;
  private orbL: THREE.Mesh;
  private t = 0;
  private recoil = 0;
  private thrust = 0;
  private raise = 0;
  private side = 1;
  private bob = 0;
  private out = new THREE.Vector3();

  constructor(camera: THREE.Camera, el: El) {
    const info = INFO[el];
    const skin = new THREE.MeshStandardNodeMaterial({ color: 0xe0b896, roughness: 0.6 });
    const sleeve = new THREE.MeshStandardNodeMaterial({ color: info.color, roughness: 0.55 });
    const wrap = new THREE.MeshStandardNodeMaterial({ color: 0x2a2530, roughness: 0.8 });
    const glow = new THREE.MeshBasicNodeMaterial();
    glow.colorNode = vec3(...info.glow).mul(1.3);
    const makeArm = (g: THREE.Group) => {
      const fore = new THREE.Mesh(new THREE.CapsuleGeometry(0.055, 0.34, 4, 10), sleeve);
      fore.rotation.x = Math.PI / 2;
      fore.position.z = 0.2;
      const band = new THREE.Mesh(new THREE.CylinderGeometry(0.062, 0.062, 0.06, 12), wrap);
      band.rotation.x = Math.PI / 2;
      band.position.z = 0.02;
      const fist = new THREE.Mesh(new THREE.BoxGeometry(0.11, 0.09, 0.12), skin);
      fist.position.z = -0.06;
      const thumb = new THREE.Mesh(new THREE.CapsuleGeometry(0.02, 0.05, 3, 6), skin);
      thumb.position.set(0.05, 0.02, -0.06);
      thumb.rotation.z = 0.6;
      g.add(fore, band, fist, thumb);
    };
    makeArm(this.left); makeArm(this.right);
    this.right.scale.setScalar(0.62);
    this.left.scale.set(-0.62, 0.62, 0.62);
    this.orb = new THREE.Mesh(new THREE.IcosahedronGeometry(0.05, 2), glow);
    this.orb.position.set(0, 0.02, -0.16);
    this.right.add(this.orb);
    this.orbL = new THREE.Mesh(new THREE.IcosahedronGeometry(0.035, 2), glow);
    this.orbL.position.set(0, 0.02, -0.15);
    this.left.add(this.orbL);
    this.group.add(this.left, this.right);
    this.group.traverse((o) => { (o as THREE.Mesh).castShadow = false; o.frustumCulled = false; });
    camera.add(this.group);
  }

  setVisible(v: boolean): void { this.group.visible = v; }

  /** Basic attack: alternate hands for rapid elements, right hand for heavy ones. */
  fire(alternate: boolean): void {
    if (alternate) this.side = -this.side; else this.side = 1;
    this.recoil = 1;
  }
  tech(): void { this.thrust = 1; }
  private chargeLvl = 0;
  /** Earth: the boulder in your hand grows while you hold the button. */
  setCharge(c: number): void { this.chargeLvl = c; }
  ult(): void { this.raise = 1; }

  update(dt: number, speed: number, grounded: boolean): void {
    this.t += dt;
    const moving = grounded ? Math.min(1, speed / 7) : 0;
    this.bob += dt * (6 + speed * 0.9);
    const by = Math.abs(Math.sin(this.bob)) * 0.025 * moving + Math.sin(this.t * 1.6) * 0.006;
    const bx = Math.cos(this.bob) * 0.02 * moving;
    this.recoil = Math.max(0, this.recoil - dt * 9);
    this.thrust = Math.max(0, this.thrust - dt * 2.6);
    this.raise = Math.max(0, this.raise - dt * 1.4);
    const th = Math.sin(Math.min(1, this.thrust) * Math.PI);
    const ra = Math.sin(Math.min(1, this.raise) * Math.PI);
    const rR = this.side > 0 ? this.recoil : 0, rL = this.side < 0 ? this.recoil : 0;
    // rest pose: hands low at the sides of the view, slightly turned in
    this.right.position.set(0.24 + bx - th * 0.12, -0.24 + by + ra * 0.3 + th * 0.06, -0.42 + rR * 0.09 - th * 0.22);
    this.left.position.set(-0.24 + bx + th * 0.12, -0.25 + by + ra * 0.3 + th * 0.06, -0.44 + rL * 0.09 - th * 0.22);
    this.right.rotation.set(0.15 + rR * 0.35 - ra * 0.9, -0.12 + th * 0.2, -0.1);
    this.left.rotation.set(0.15 + rL * 0.35 - ra * 0.9, 0.12 - th * 0.2, 0.1);
    const pulse = 1 + Math.sin(this.t * 8) * 0.12 + this.recoil * 0.6 + th * 1.2;
    this.orb.scale.setScalar(pulse * (1 + this.chargeLvl * 1.2));
    this.orbL.scale.setScalar(pulse * 0.8);
  }

  /** World position of the hand that is attacking, so shots leave from it. */
  muzzle(): THREE.Vector3 {
    (this.side > 0 ? this.orb : this.orbL).getWorldPosition(this.out);
    return this.out;
  }
}
