import * as THREE from 'three/webgpu';
import { settings } from './settings';
import { vec3 } from 'three/tsl';
import type { AvatarState } from './net';
import { El, INFO } from './game/elements';
import { pushOutOfPillars } from './game/level';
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

/**
 * First-person controller built for skill, not raw speed. Walking is calm; you go fast by chaining:
 *  - momentum is kept in the air (strafe to steer), so jumping out of a slide or a power carries speed
 *  - C on the ground while moving = slide (speed boost, low friction); jump out of it to keep the speed
 *  - C in the air = slam down; jump right as you land to bounce extra high
 *  - Shift = your element's movement power (handled in combat.ts through impulse/dash)
 *  - Air players glide by holding Space while falling
 */
export class LocalPlayer {
  readonly pos = new THREE.Vector3(0, 0, 4);
  readonly vel = new THREE.Vector3();
  camYaw = 0;
  camPitch = 0.05;
  private flying = false; // forced flight (knockback): no steering loss until you land
  hp = 100;
  down = false;
  dashT = 0;
  grounded = true;
  canGlide = false;
  gliding = false;
  sliding = 0;
  slamming = false;
  riding = false;
  private rideOn = false;
  private rideH = 1;
  private slideCd = 0;
  private bounceT = 0;
  private airJumps = 1;
  private jumpHeld = false;
  /** Coyote time: you can still jump for a moment after running off an edge. */
  private sinceGround = 9;
  /** Jump buffer: a jump pressed just before landing still happens on landing. */
  private jumpBuf = 0;
  /** Camera dip when you land, and a smoothed eye height for stepping over bumps. */
  private landDip = 0;
  private camY = 0;
  private cHeld = false;
  private dashDir = new THREE.Vector3();
  private dashSpeed = 0;
  private tmp = new THREE.Vector3();
  private tmp2 = new THREE.Vector3();
  private tmp3 = new THREE.Vector3();
  private eye = 1.62;
  lastSafe = new THREE.Vector3(0, 0, 4);
  onFall: () => void = () => {};
  onSlam: (x: number, y: number, z: number, fall: number) => void = () => {};
  speedMul = 1;
  shake = 0;

  constructor(public avatar: THREE.Group, private camera: THREE.PerspectiveCamera, canvas: HTMLCanvasElement, private ground: (x: number, z: number, y: number) => number | null) {
    let lockedAt = 0;
    document.addEventListener('pointerlockchange', () => { lockedAt = performance.now(); });
    canvas.addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== canvas) return;
      // Browsers sometimes report a huge bogus jump (right after locking, or on some Windows mice when
      // clicking): ignore the first events after the lock and any single event that is far too large.
      if (performance.now() - lockedAt < 120) return;
      const mx = e.movementX, my = e.movementY;
      if (Math.abs(mx) > 400 || Math.abs(my) > 400) return;
      this.camYaw -= mx * 0.0022 * settings.sens;
      this.camPitch = THREE.MathUtils.clamp(this.camPitch + my * 0.0022 * settings.sens * (settings.invertY ? -1 : 1), -1.45, 1.45);
    });
  }

  setAvatar(a: THREE.Group): void { this.avatar = a; }

  teleport(x: number, y: number, z: number): void {
    this.pos.set(x, y, z); this.vel.set(0, 0, 0); this.lastSafe.copy(this.pos); this.flying = false; this.slamming = false; this.dashT = 0;
  }

  /** Look direction (unit vector). */
  look(out: THREE.Vector3): THREE.Vector3 {
    const cp = Math.cos(this.camPitch);
    return out.set(-Math.sin(this.camYaw) * cp, -Math.sin(this.camPitch), -Math.cos(this.camYaw) * cp);
  }

  /** Add (or set) velocity from a movement power. */
  impulse(x: number, y: number, z: number, set = false): void {
    if (set) this.vel.set(x, y, z); else this.vel.add(this.tmp.set(x, y, z));
    if (y > 0) { this.grounded = false; this.pos.y += 0.05; }
    this.slamming = false; this.flying = false; this.sliding = 0;
  }

  /** Water's surf speed (m/s) while riding, and how hard you are carving (-1..1). */
  surfSpd = 0;
  carve = 0;
  /** Surf chain: how many hop-and-catch links in a row (resets when you touch the ground). */
  chain = 0;
  /** Set for one frame when you hop off the wave with Space. */
  hopped = false;
  private hopT = 9;
  private surfBoost = 0;
  private surfDir = new THREE.Vector3(0, 0, -1);
  /**
   * Water's surf: call every frame while Shift is held. Returns false while the wave can't catch you
   * (just after a hop, still rising). `boost` > 0 = the ultimate's big wave (fast and high).
   */
  ride(boost = 0): boolean {
    if (!this.riding && !this.grounded && this.hopT < 0.6 && this.vel.y > 1.5) return false;
    this.rideOn = true; this.surfBoost = boost; return true;
  }

  /** A short powered burst in a direction (rocket dash). */
  dash(dir: THREE.Vector3, speed: number, time: number): void {
    this.dashDir.copy(dir).normalize(); this.dashSpeed = speed; this.dashT = time; this.slamming = false; this.sliding = 0;
  }

  update(dt: number, locked: boolean): void {
    const can = !this.down && locked;
    const fwd = can ? (isDown('KeyW') ? 1 : 0) - (isDown('KeyS') ? 1 : 0) : 0;
    const side = can ? (isDown('KeyD') ? 1 : 0) - (isDown('KeyA') ? 1 : 0) : 0;
    const run = 7.5 * this.speedMul;
    const want = this.tmp.set(side, 0, -fwd);
    if (want.lengthSq() > 0) want.normalize().applyAxisAngle(THREE.Object3D.DEFAULT_UP, this.camYaw).multiplyScalar(run);
    const hs = Math.hypot(this.vel.x, this.vel.z);

    // C: slide on the ground, slam in the air
    const c = can && isDown('KeyC');
    this.slideCd -= dt;
    if (c && !this.cHeld) {
      if (this.grounded && hs > 4 && this.slideCd <= 0) {
        const boost = Math.max(hs, 12.5 * this.speedMul) / (hs || 1);
        this.vel.x *= boost; this.vel.z *= boost;
        this.sliding = 0.85; this.slideCd = 0.9;
      } else if (!this.grounded && !this.slamming) {
        this.slamming = true; this.vel.y = -34; this.vel.x *= 0.35; this.vel.z *= 0.35; this.dashT = 0;
      }
    }
    this.cHeld = c;

    if (this.dashT > 0) {
      this.dashT -= dt;
      this.vel.x = this.dashDir.x * this.dashSpeed; this.vel.z = this.dashDir.z * this.dashSpeed;
      this.vel.y = Math.max(this.vel.y, this.dashDir.y * this.dashSpeed, 0);
    } else if (this.sliding > 0) {
      this.sliding -= dt;
      const f = Math.exp(-1.2 * dt);
      this.vel.x *= f; this.vel.z *= f;
      if (!this.grounded) this.sliding = 0;
    } else if (this.grounded) {
      // run speed with snappy accel; extra speed above it bleeds off (land and jump again quickly to keep it)
      if (hs > run + 0.5 && this.bounceT <= 0) { const f = Math.exp(-5 * dt); this.vel.x = want.x + (this.vel.x - want.x) * f; this.vel.z = want.z + (this.vel.z - want.z) * f; }
      else { const k = Math.min(1, dt * 14); this.vel.x += (want.x - this.vel.x) * k; this.vel.z += (want.z - this.vel.z) * k; }
    } else if (!this.flying && want.lengthSq() > 0) {
      // air strafe: steer freely, but never gain or lose speed above running pace
      const k = Math.min(1, dt * (this.gliding ? 4 : 3));
      const nx = this.vel.x + (want.x - this.vel.x) * k, nz = this.vel.z + (want.z - this.vel.z) * k;
      const nl = Math.hypot(nx, nz), keep = Math.max(hs, run);
      const sc = nl > keep ? keep / nl : 1;
      this.vel.x = nx * sc; this.vel.z = nz * sc;
    }

    const jump = can && isDown('Space');
    this.hopped = false;
    this.hopT += dt;
    if (this.rideOn) {
      // Surfing a wave you raise under your feet. Speed is momentum: it carries over from whatever you were
      // doing, carving sharp turns costs some, downhill and puddles add some. Space hops off; keep Shift
      // held and the wave catches you again as you come down (each quick catch adds speed: a surf chain).
      this.rideOn = false;
      const now = this.hopT;
      if (!this.riding) {
        const hs0 = Math.hypot(this.vel.x, this.vel.z);
        if (hs0 > 1) this.surfDir.set(this.vel.x / hs0, 0, this.vel.z / hs0);
        else { this.look(this.surfDir); this.surfDir.y = 0; this.surfDir.normalize(); }
        this.surfSpd = Math.max(hs0, 12 * this.speedMul);
        if (now < 1.6 && !this.grounded) { this.chain++; this.surfSpd = Math.min(24, this.surfSpd + 2.2); } else this.chain = 0;
        const below = this.ground(this.pos.x, this.pos.z, this.pos.y) ?? this.pos.y - 1;
        this.rideH = Math.min(4, Math.max(1.1, this.pos.y - below));
      }
      this.riding = true;
      const fwd2 = this.look(this.tmp2); fwd2.y = 0; fwd2.normalize();
      const target = want.lengthSq() > 0 ? this.tmp3.copy(want).normalize() : fwd2;
      // carve: turn toward where you want to go at a limited rate (tighter when slower)
      const cur = Math.atan2(this.surfDir.x, this.surfDir.z), tgt = Math.atan2(target.x, target.z);
      let d = tgt - cur; while (d > Math.PI) d -= Math.PI * 2; while (d < -Math.PI) d += Math.PI * 2;
      const maxTurn = (5.2 - this.surfSpd * 0.12) * dt;
      const turn = Math.max(-maxTurn, Math.min(maxTurn, d));
      const a = cur + turn;
      this.surfDir.set(Math.sin(a), 0, Math.cos(a));
      this.carve += ((dt > 0 ? turn / Math.max(1e-3, maxTurn) : 0) - this.carve) * Math.min(1, dt * 8);
      this.surfSpd -= Math.abs(turn) * 2.2;
      // slope: downhill speeds you up, uphill slows you
      const gNow = this.ground(this.pos.x, this.pos.z, this.pos.y - this.rideH) ?? this.pos.y - this.rideH;
      const ax = this.pos.x + this.surfDir.x * 1.5, az = this.pos.z + this.surfDir.z * 1.5;
      const gAhead = this.ground(ax, az, gNow + 2) ?? gNow;
      this.surfSpd -= ((gAhead - gNow) / 1.5) * 16 * dt;
      // settle toward cruising speed; the ultimate's wave pushes much faster
      const cruise = (this.surfBoost > 0 ? 21 : 12.5) * this.speedMul;
      this.surfSpd += (cruise - this.surfSpd) * (this.surfSpd < cruise ? 1.6 : 0.3) * dt;
      this.surfSpd = Math.max(8, Math.min(25, this.surfSpd));
      this.vel.x = this.surfDir.x * this.surfSpd; this.vel.z = this.surfDir.z * this.surfSpd;
      const hTarget = this.surfBoost > 0 ? 2.8 : 1.25;
      this.rideH += (hTarget - this.rideH) * Math.min(1, dt * 2.5);
      this.vel.y = (gNow + this.rideH - this.pos.y) * 9;
      this.grounded = false; this.slamming = false; this.sliding = 0; this.dashT = 0;
      if (jump && !this.jumpHeld) {
        // hop off the crest: the faster you surf, the higher you fly
        this.riding = false; this.hopped = true; this.hopT = 0;
        this.vel.y = 8.5 + this.surfSpd * 0.22; this.vel.x *= 1.08; this.vel.z *= 1.08;
        this.rideH = 1; this.airJumps = 1;
      }
      this.jumpHeld = jump;
    } else {
      if (this.riding) {
        // let go of Shift: you keep your speed and coast off the wave
        this.riding = false;
        this.vel.y = Math.max(this.vel.y, 2.5);
        this.rideH = 1; this.airJumps = 1;
      }
      if (this.grounded) this.chain = 0;
      if (jump && !this.jumpHeld) this.jumpBuf = 0.14;
      this.jumpBuf -= dt;
      this.sinceGround = this.grounded ? 0 : this.sinceGround + dt;
      if (this.jumpBuf > 0) {
        const canGround = this.grounded || (this.sinceGround < 0.12 && this.vel.y <= 0.5);
        if (!canGround && !(jump && !this.jumpHeld)) { /* buffered: wait for the ground */ } else if (canGround) {
          this.jumpBuf = 0; this.sinceGround = 9;
          const bounce = this.bounceT > 0;
          this.vel.y = bounce ? 13.5 : 8.5; this.grounded = false; this.sliding = 0;
          if (bounce) this.bounceT = 0;
        } else if (this.airJumps > 0) { this.jumpBuf = 0; this.vel.y = Math.max(this.vel.y, 7.5); this.airJumps--; }
      }
      this.jumpHeld = jump;
      this.gliding = this.canGlide && !this.grounded && jump && this.vel.y < 0 && !this.slamming;
      this.vel.y -= (this.slamming ? 40 : 24) * dt;
      if (this.gliding) this.vel.y = Math.max(this.vel.y, -2.6);
    }
    this.bounceT -= dt;

    const hcap = 26, h2 = Math.hypot(this.vel.x, this.vel.z);
    if (h2 > hcap) { this.vel.x *= hcap / h2; this.vel.z *= hcap / h2; }
    // canyon walls: you can't leave the walkable ground; slide along the edge instead
    const ox = this.pos.x, oz = this.pos.z;
    this.pos.x += this.vel.x * dt; this.pos.z += this.vel.z * dt;
    if (this.ground(this.pos.x, this.pos.z, this.pos.y) === null) {
      // blocked: try sliding along the wall at growing angles, keeping most of your speed
      const vx = this.vel.x, vz = this.vel.z, sp = Math.hypot(vx, vz);
      let ok = false;
      for (const ang of [0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.45, -1.45]) {
        const c = Math.cos(ang), sn = Math.sin(ang);
        const nx = (vx * c - vz * sn) * Math.cos(ang), nz = (vx * sn + vz * c) * Math.cos(ang);
        if (this.ground(ox + nx * dt, oz + nz * dt, this.pos.y) !== null) { this.pos.x = ox + nx * dt; this.pos.z = oz + nz * dt; this.vel.x = nx; this.vel.z = nz; ok = true; break; }
      }
      if (!ok || sp < 0.01) { this.pos.x = ox; this.pos.z = oz; this.vel.x *= 0.2; this.vel.z *= 0.2; }
    }
    pushOutOfPillars(this.pos, 0.4, this.pos.y);
    const fallSpeed = -this.vel.y;
    this.pos.y += this.vel.y * dt;
    const g = this.ground(this.pos.x, this.pos.z, this.pos.y);
    if (g !== null && this.pos.y <= g && this.pos.y > g - 1.2 - Math.max(0, fallSpeed * dt)) {
      if (this.slamming) { this.slamming = false; this.bounceT = 0.3; this.onSlam(this.pos.x, g, this.pos.z, fallSpeed); }
      if (!this.grounded && fallSpeed > 14) this.shake = Math.max(this.shake, 0.15);
      if (!this.grounded && fallSpeed > 6) this.landDip = Math.min(0.22, fallSpeed * 0.009);
      this.pos.y = g; this.vel.y = 0; this.grounded = true; this.airJumps = 1;
      this.flying = false;
      this.lastSafe.copy(this.pos);
    } else if (this.grounded && g !== null && this.vel.y <= 0 && this.pos.y - g < 0.45 && !this.riding) {
      // stay glued to the ground running downhill instead of hopping off every bump
      this.pos.y = g; this.vel.y = 0;
    } else if (g === null || this.pos.y > g + 0.05) this.grounded = false;
    if (this.pos.y < -30) { this.teleport(this.lastSafe.x, this.lastSafe.y + 0.5, this.lastSafe.z); this.onFall(); }

    this.avatar.position.copy(this.pos);
    this.avatar.rotation.y = this.camYaw;
    if (this.down && !this.avatar.userData.rig) this.avatar.position.y += 0.3;

    // First-person camera; lower while sliding or down, wider view at speed.
    this.avatar.visible = false;
    const eyeTarget = this.down ? 0.5 : this.sliding > 0 ? 0.95 : 1.62;
    this.eye += (eyeTarget - this.eye) * Math.min(1, dt * 14);
    this.camera.rotation.order = 'YXZ';
    this.camera.rotation.set(-this.camPitch, this.camYaw, this.sliding > 0 ? 0.04 : 0);
    // smooth out small steps in ground height and dip a little on landing
    this.landDip = Math.max(0, this.landDip - dt * 1.2);
    const dy = this.pos.y - this.camY;
    this.camY = Math.abs(dy) > 2 ? this.pos.y : this.camY + dy * Math.min(1, dt * (this.grounded ? 18 : 40));
    this.camera.position.set(this.pos.x, this.camY + this.eye - Math.sin(Math.min(1, this.landDip / 0.22) * Math.PI * 0.5) * this.landDip, this.pos.z);
    const fov = settings.fov + (settings.speedFov ? 1 : 0) * Math.min(14, Math.max(0, Math.hypot(this.vel.x, this.vel.z, Math.min(0, this.vel.y) * 0.5) - 8) * 0.9);
    if (Math.abs(this.camera.fov - fov) > 0.1) { this.camera.fov += (fov - this.camera.fov) * Math.min(1, dt * 6); this.camera.updateProjectionMatrix(); }
    if (this.shake > 0 && settings.shake > 0) this.camera.position.add(this.tmp.set((Math.random() - 0.5) * this.shake, (Math.random() - 0.5) * this.shake, (Math.random() - 0.5) * this.shake).multiplyScalar(0.4 * settings.shake));
  }

  state(): AvatarState {
    const r = (v: number) => Math.round(v * 100) / 100;
    return { p: [r(this.pos.x), r(this.pos.y), r(this.pos.z)], yaw: r(this.camYaw), anim: this.down ? 2 : this.riding ? 3 : this.grounded ? 0 : 1, t: performance.now(), hp: Math.round(this.hp) };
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
