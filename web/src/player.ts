import * as THREE from 'three/webgpu';
import type { AvatarState } from './net';

export const PLAYER_COLORS = [0xffb347, 0x5ec8ff, 0x9dff6a, 0xff6ad5];

/** A simple stand-in body: capsule with a glowing visor, tinted per player. */
export function makeAvatar(tint: number): THREE.Group {
  const g = new THREE.Group();
  const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.35, 0.9, 6, 12), new THREE.MeshStandardNodeMaterial({ color: tint, roughness: 0.55, metalness: 0.1 }));
  body.position.y = 0.8;
  body.castShadow = true;
  const visorMat = new THREE.MeshBasicNodeMaterial({ color: new THREE.Color(tint).multiplyScalar(3) });
  const visor = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.1, 0.12), visorMat);
  visor.position.set(0, 1.25, -0.3);
  g.add(body, visor);
  return g;
}

const keys = new Set<string>();
addEventListener('keydown', (e) => keys.add(e.code));
addEventListener('keyup', (e) => keys.delete(e.code));
addEventListener('blur', () => keys.clear());

/** Third-person controller: WASD relative to the camera, Shift sprint, Space jump, mouse orbits. */
export class LocalPlayer {
  readonly pos = new THREE.Vector3(0, 0, 4);
  readonly vel = new THREE.Vector3();
  yaw = 0; // facing
  camYaw = 0;
  camPitch = 0.35;
  private grounded = true;
  private camPos = new THREE.Vector3();
  private tmp = new THREE.Vector3();

  constructor(public avatar: THREE.Group, private camera: THREE.PerspectiveCamera, canvas: HTMLCanvasElement) {
    canvas.addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== canvas) return;
      this.camYaw -= e.movementX * 0.0024;
      this.camPitch = THREE.MathUtils.clamp(this.camPitch + e.movementY * 0.002, -0.2, 1.2);
    });
  }

  update(dt: number): void {
    const fwd = (keys.has('KeyW') ? 1 : 0) - (keys.has('KeyS') ? 1 : 0);
    const side = (keys.has('KeyD') ? 1 : 0) - (keys.has('KeyA') ? 1 : 0);
    const speed = keys.has('ShiftLeft') || keys.has('ShiftRight') ? 8.5 : 5;
    const want = this.tmp.set(side, 0, -fwd);
    if (want.lengthSq() > 0) {
      want.normalize().applyAxisAngle(THREE.Object3D.DEFAULT_UP, this.camYaw).multiplyScalar(speed);
      const targetYaw = Math.atan2(-want.x, -want.z);
      let d = targetYaw - this.yaw;
      d = Math.atan2(Math.sin(d), Math.cos(d));
      this.yaw += d * Math.min(1, dt * 14);
    }
    const accel = this.grounded ? 14 : 4;
    this.vel.x += (want.x - this.vel.x) * Math.min(1, dt * accel);
    this.vel.z += (want.z - this.vel.z) * Math.min(1, dt * accel);
    if (this.grounded && keys.has('Space')) { this.vel.y = 7; this.grounded = false; }
    this.vel.y -= 22 * dt;
    this.pos.addScaledVector(this.vel, dt);
    if (this.pos.y <= 0) { this.pos.y = 0; this.vel.y = 0; this.grounded = true; }
    this.pos.x = THREE.MathUtils.clamp(this.pos.x, -100, 100);
    this.pos.z = THREE.MathUtils.clamp(this.pos.z, -100, 100);

    this.avatar.position.copy(this.pos);
    this.avatar.rotation.y = this.yaw;

    // Camera trails behind and above, smoothed so it never snaps.
    const dist = 6.5;
    const target = this.tmp.set(
      this.pos.x + Math.sin(this.camYaw) * Math.cos(this.camPitch) * dist,
      this.pos.y + 1.4 + Math.sin(this.camPitch) * dist,
      this.pos.z + Math.cos(this.camYaw) * Math.cos(this.camPitch) * dist,
    );
    this.camPos.lerp(target, Math.min(1, dt * 18));
    if (this.camPos.lengthSq() === 0) this.camPos.copy(target);
    this.camera.position.copy(this.camPos);
    this.camera.lookAt(this.pos.x, this.pos.y + 1.3, this.pos.z);
  }

  state(): AvatarState {
    const r = (v: number) => Math.round(v * 100) / 100;
    return { p: [r(this.pos.x), r(this.pos.y), r(this.pos.z)], yaw: r(this.yaw), anim: this.grounded ? 0 : 1, t: performance.now() };
  }
}

/** Moves a remote avatar smoothly toward the latest position it was sent. */
export function smoothRemote(obj: THREE.Object3D, s: AvatarState, dt: number): void {
  const k = Math.min(1, dt * 12);
  obj.position.x += (s.p[0] - obj.position.x) * k;
  obj.position.y += (s.p[1] - obj.position.y) * k;
  obj.position.z += (s.p[2] - obj.position.z) * k;
  let d = s.yaw - obj.rotation.y;
  d = Math.atan2(Math.sin(d), Math.cos(d));
  obj.rotation.y += d * k;
}
