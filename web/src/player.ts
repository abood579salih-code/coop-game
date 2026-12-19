import * as THREE from 'three/webgpu';
import { vec3 } from 'three/tsl';
import type { AvatarState } from './net';
import { El, INFO } from './game/elements';
import { ISLANDS, PADS, islandAt, pushOutOfPillars } from './game/level';
import { attachHero, type HeroRig } from './game/heroes';

/** Stand-in hero: rounded body, element-coloured cloak band and a glowing orb at the hand. */
export function makeAvatar(el: El): THREE.Group {
  const info = INFO[el];
  const g = new THREE.Group();
  const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.34, 0.85, 6, 12), new THREE.MeshStandardNodeMaterial({ color: 0xe9e1d3, roughness: 0.6 }));
  body.position.y = 0.8;
  const band = new THREE.Mesh(new THREE.CylinderGeometry(0.37, 0.4, 0.42, 16), new THREE.MeshStandardNodeMaterial({ color: info.color, roughness: 0.5 }));
  band.position.y = 0.7;
  const head = new THREE.Mesh(new THREE.SphereGeometry(0.26, 16, 12), new THREE.MeshStandardNodeMaterial({ color: 0xf1d6b8, roughness: 0.7 }));
  head.position.y = 1.55;
  const hair = new THREE.Mesh(new THREE.SphereGeometry(0.28, 12, 8, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshStandardNodeMaterial({ color: info.color, roughness: 0.8 }));
  hair.position.y = 1.58;
  hair.rotation.x = -0.25;
  const orbMat = new THREE.MeshBasicNodeMaterial();
  orbMat.colorNode = vec3(...info.glow);
  const orb = new THREE.Mesh(new THREE.IcosahedronGeometry(0.13, 1), orbMat);
  orb.position.set(0.42, 1.05, -0.35);
  orb.name = 'orb';
  for (const m of [body, band, head, hair]) m.castShadow = true;
  g.add(body, band, head, hair, orb);
  void attachHero(g, el, [body, band, head, hair]).then((rig) => { if (rig) g.userData.rig = rig; });
  return g;
}

const handPos = new THREE.Vector3();
/** Animate a hero and keep its element orb in its right hand. */
export function animateAvatar(g: THREE.Group, dt: number, speed: number, grounded: boolean, down: boolean): void {
  const rig = g.userData.rig as HeroRig | undefined;
  if (!rig) { g.rotation.z = down ? Math.PI / 2 : 0; return; }
  g.rotation.z = 0;
  rig.update(dt, speed, grounded, down);
  const orb = g.getObjectByName('orb');
  if (orb && rig.hand) {
    g.updateMatrixWorld();
    rig.hand.getWorldPosition(handPos);
    orb.position.copy(g.worldToLocal(handPos));
    orb.position.z -= 0.08;
  }
}

export function castAvatar(g: THREE.Group): void { (g.userData.rig as HeroRig | undefined)?.cast();
}

const keys = new Set<string>();
addEventListener('keydown', (e) => { keys.add(e.code); if (e.code === 'Space' || e.code === 'Tab') e.preventDefault(); });
addEventListener('keyup', (e) => keys.delete(e.code));
addEventListener('blur', () => keys.clear());
export const isDown = (code: string) => keys.has(code);

/** Over-the-shoulder controller: you always face where you aim. Shift dashes, Space jumps. */
export class LocalPlayer {
  readonly pos = new THREE.Vector3(0, 0, 4);
  readonly vel = new THREE.Vector3();
  camYaw = 0;
  camPitch = 0.3;
  hp = 100;
  down = false;
  dashCd = 0;
  dashT = 0;
  grounded = true;
  private airJumps = 1;
  private jumpHeld = false;
  private dashDir = new THREE.Vector3();
  private camPos = new THREE.Vector3();
  private tmp = new THREE.Vector3();
  private padT = 0;
  lastSafe = new THREE.Vector3(0, 0, 4);
  onFall: () => void = () => {};
  onPad: () => void = () => {};
  speedMul = 1;
  shake = 0;

  constructor(public avatar: THREE.Group, private camera: THREE.PerspectiveCamera, canvas: HTMLCanvasElement, private ground: (x: number, z: number) => number | null, private padOpen: (gate: number) => boolean) {
    canvas.addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== canvas) return;
      this.camYaw -= e.movementX * 0.0022;
      this.camPitch = THREE.MathUtils.clamp(this.camPitch + e.movementY * 0.0018, -0.6, 1.0);
    });
  }

  setAvatar(a: THREE.Group): void { this.avatar = a; }

  teleport(x: number, y: number, z: number): void {
    this.pos.set(x, y, z); this.vel.set(0, 0, 0); this.lastSafe.copy(this.pos); this.camPos.set(0, 0, 0);
  }

  update(dt: number, locked: boolean): void {
    const fwd = this.down || !locked ? 0 : (isDown('KeyW') ? 1 : 0) - (isDown('KeyS') ? 1 : 0);
    const side = this.down || !locked ? 0 : (isDown('KeyD') ? 1 : 0) - (isDown('KeyA') ? 1 : 0);
    const speed = 7.2 * this.speedMul;
    const want = this.tmp.set(side, 0, -fwd);
    if (want.lengthSq() > 0) want.normalize().applyAxisAngle(THREE.Object3D.DEFAULT_UP, this.camYaw).multiplyScalar(speed);

    this.dashCd -= dt;
    if (!this.down && locked && (isDown('ShiftLeft') || isDown('ShiftRight')) && this.dashCd <= 0) {
      this.dashCd = 1.1 / this.speedMul; this.dashT = 0.17;
      this.dashDir.copy(want.lengthSq() > 0 ? want : this.tmp.set(-Math.sin(this.camYaw), 0, -Math.cos(this.camYaw))).normalize();
    }
    if (this.dashT > 0) {
      this.dashT -= dt;
      this.vel.x = this.dashDir.x * 26; this.vel.z = this.dashDir.z * 26;
      if (this.vel.y < 0) this.vel.y = 0;
    } else {
      const accel = this.grounded ? 16 : 5;
      this.vel.x += (want.x - this.vel.x) * Math.min(1, dt * accel);
      this.vel.z += (want.z - this.vel.z) * Math.min(1, dt * accel);
    }
    const jump = !this.down && locked && isDown('Space');
    if (jump && !this.jumpHeld) {
      if (this.grounded) { this.vel.y = 8.5; this.grounded = false; }
      else if (this.airJumps > 0) { this.vel.y = 7.5; this.airJumps--; }
    }
    this.jumpHeld = jump;
    this.vel.y -= 24 * dt;

    const nx = this.pos.x + this.vel.x * dt, nz = this.pos.z + this.vel.z * dt;
    this.pos.x = nx; this.pos.z = nz;
    pushOutOfPillars(this.pos, 0.4);
    this.pos.y += this.vel.y * dt;
    const g = this.ground(this.pos.x, this.pos.z);
    if (g !== null && this.pos.y <= g && this.pos.y > g - 1.2) {
      this.pos.y = g; this.vel.y = 0; this.grounded = true; this.airJumps = 1;
      if (islandAt(this.pos.x, this.pos.z) >= 0) this.lastSafe.copy(this.pos);
    } else if (g === null || this.pos.y > g + 0.05) this.grounded = false;
    if (this.pos.y < -30) { this.teleport(this.lastSafe.x, this.lastSafe.y + 0.5, this.lastSafe.z); this.onFall(); }

    // launch pads: a big arcing jump to the next island
    this.padT -= dt;
    for (const p of PADS) {
      if (this.padT > 0 || !this.padOpen(p.gate)) continue;
      const isl = ISLANDS[p.island];
      if ((this.pos.x - p.x) ** 2 + (this.pos.z - p.z) ** 2 < 1.6 * 1.6 && Math.abs(this.pos.y - isl.y) < 0.5) {
        const T = 1.6, gy = 24;
        const target = ISLANDS[islandAt(p.tx, p.tz)] ?? isl;
        this.vel.set((p.tx - this.pos.x) / T, ((target.y - isl.y) + 0.5 * gy * T * T) / T, (p.tz - this.pos.z) / T);
        this.grounded = false; this.padT = 2; this.dashT = 0;
        this.onPad();
      }
    }

    this.avatar.position.copy(this.pos);
    this.avatar.rotation.y = this.camYaw;
    if (this.down && !this.avatar.userData.rig) this.avatar.position.y += 0.3;

    // Over-the-shoulder camera, smoothed; pulls in if close to a pillar would hide you (cheap: fixed).
    const dist = 5.2, shoulder = 0.85;
    const cy = Math.cos(this.camYaw), sy = Math.sin(this.camYaw);
    const target = this.tmp.set(
      this.pos.x + sy * Math.cos(this.camPitch) * dist + cy * shoulder,
      this.pos.y + 1.7 + Math.sin(this.camPitch) * dist,
      this.pos.z + cy * Math.cos(this.camPitch) * dist - sy * shoulder,
    );
    if (this.camPos.lengthSq() === 0) this.camPos.copy(target);
    this.camPos.lerp(target, Math.min(1, dt * 22));
    this.camera.position.copy(this.camPos);
    if (this.shake > 0) this.camera.position.add(this.tmp.set((Math.random() - 0.5) * this.shake, (Math.random() - 0.5) * this.shake, (Math.random() - 0.5) * this.shake));
    this.camera.lookAt(
      this.pos.x - sy * 20 + cy * shoulder,
      this.pos.y + 1.6 - Math.sin(this.camPitch - 0.12) * 20 * 0.9,
      this.pos.z - cy * 20 - sy * shoulder,
    );
  }

  state(): AvatarState {
    const r = (v: number) => Math.round(v * 100) / 100;
    return { p: [r(this.pos.x), r(this.pos.y), r(this.pos.z)], yaw: r(this.camYaw), anim: this.down ? 2 : this.grounded ? 0 : 1, t: performance.now(), hp: Math.round(this.hp) };
  }
}

/** Moves a remote avatar smoothly toward the latest position it was sent. */
export function smoothRemote(obj: THREE.Object3D, s: AvatarState, dt: number): void {
  const k = Math.min(1, dt * 12);
  obj.position.x += (s.p[0] - obj.position.x) * k;
  obj.position.y += (s.p[1] + (s.anim === 2 && !obj.userData.rig ? 0.3 : 0) - obj.position.y) * k;
  obj.position.z += (s.p[2] - obj.position.z) * k;
  let d = s.yaw - obj.rotation.y;
  d = Math.atan2(Math.sin(d), Math.cos(d));
  obj.rotation.y += d * k;
}
