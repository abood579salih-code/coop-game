import { held } from './input/bindings';
import * as THREE from 'three/webgpu';
import { settings } from './settings';
import type { AvatarState } from './net';
import { El, INFO } from './game/elements';
import { createHero, type Hero } from './game/heroes';
import { DYN_PILLARS, ISLANDS, MANTLE, PILLARS, PLATFORMS, ledgeAt, onPlatform, platformTop, pushOutOfPillars } from './game/level';
import { heightAt } from './env/shared';

/**
 * A hero in the world: a simple stand-in until the animated body has loaded, then the dressed hero
 * (heroes.ts) driven by animator.ts. The group sits at the feet; the hero turns inside it.
 */
export function makeAvatar(el: El): THREE.Group {
  const info = INFO[el];
  const g = new THREE.Group();
  const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.3, 0.95, 6, 12), new THREE.MeshStandardNodeMaterial({ color: info.color, roughness: 0.6 }));
  body.position.y = 0.8;
  body.castShadow = true;
  g.add(body);
  void createHero(el).then((h) => {
    if (!h) return;
    body.visible = false;
    g.add(h.root);
    g.userData.hero = h;
  });
  return g;
}

/** The animated hero inside an avatar group (null until loaded). */
export const heroOf = (g: THREE.Object3D): Hero | null => (g.userData.hero as Hero | undefined) ?? null;

/**
 * Movement tuning. The game is fast and skill-based: a snappy base run, a faster stride if you keep running,
 * and slides, bounces and powers that carry more speed than that.
 */
const RUN = 9.2;          // m/s base run (was 7.5)
const STRIDE_BONUS = 1.4; // extra m/s after STRIDE_TIME of running forward
const STRIDE_TIME = 0.7;
const ACCEL = 18;         // ground acceleration rate (was 14)
const AIR_CONTROL = 4.2;  // air steering rate (was 3)
const SLIDE = 15;         // slide burst speed (was 12.5)
const JUMP = 9;           // jump velocity (was 8.5)
const GRAVITY = 26;       // (was 24) a touch heavier so the faster run doesn't feel floaty
/**
 * Slide-hop (momentum tech): slide within HOP_WINDOW of landing and the new slide adds HOP_BONUS * HOP_DECAY^chain
 * on top of the speed you landed with; jumping out of a slide keeps the slide's speed. Each link adds less, so a
 * clean chain levels off near 19-20 m/s (a plain run is 9.2-10.6) instead of running away.
 */
const HOP_WINDOW = 0.18, HOP_BONUS = 2.5, HOP_DECAY = 0.6;
/** Ledges under this (above your feet) are vaulted: quicker, and you keep your speed. */
const VAULT_UP = 1.35;
/** Water: the tallest face a surf wave can pile up and carry you over (m above the ground under the wave). */
const SURF_CLIMB = 5.2;
/** Slam (C in the air): cooldown, and the least height above the ground it needs (lower = a normal landing). */
export const SLAM_CD = 3.5, SLAM_MIN_H = 2.5;

/** Look up/down limit (85 degrees), enough to shoot fliers overhead. */
const PITCH_MAX = 1.4835;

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
  /** Seconds until the next slam (C in the air) is ready. */
  slamCd = 0;
  /** Set by a kit while one of its slam combos is ready (Thunderfall, Pressure Drop, Quake): C in the air then
   *  goes off from 1 m up and ignores the slam cooldown (the combo has its own). */
  slamCombo = false;
  /** Highest point of this airtime (the slam hits harder the further you came down). */
  private airTop = 0;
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
  /** Run speed and speed cap bonus from Flow tiers (set by the game every frame). */
  flowSpeed = 1;
  /** Reports slide / jump for the Flow meter (slam is reported where it lands, in game.ts). */
  onVerb: (tag: string) => void = () => {};
  shake = 0;
  /** Camera position offset from shake this frame (set by the game from vfx.juice). Never a rotation. */
  readonly shakeOff = new THREE.Vector3();
  /** 0..1: how far into the long-run stride you are (builds while running forward on the ground). */
  stride = 0;

  // ---- Climbing (universal mantle + element hooks)
  /** The mantle in progress: from (sx, sy, sz) up and over onto (ex, ey, ez), leaving at `out` m/s along (dx, dz). */
  private mt: { t: number; dur: number; sx: number; sy: number; sz: number; ex: number; ey: number; ez: number; dx: number; dz: number; out: number; vault: boolean } | null = null;
  /** Earth grips any rock: its mantle also takes the sheer (climb: false) faces. */
  climbAny = false;
  /** Top of the face right in front of where you are pushing (any platform side whose top is above your feet - 0.1, up to
   *  12 m), or null. Kits read it. */
  faceTop: number | null = null;
  /** Element hook for a jump pressed in the air against a face (Earth's stone steps). True = it used the press. */
  wallStep: ((faceTop: number) => boolean) | null = null;
  /** Slide-hop chain length, the speed the current slide started at, and time since landing. */
  hopChain = 0;
  private slideSpeed = 0;
  private sinceLand = 9;
  /** Pulling up onto a ledge right now. */
  get mantling(): boolean { return this.mt !== null; }
  /** 0..1 through the current mantle (or -1), and whether it is a quick vault (for the animation). */
  get mantleT(): number { return this.mt ? this.mt.t / this.mt.dur : -1; }
  get vaulting(): boolean { return !!this.mt?.vault; }

  constructor(public avatar: THREE.Group, private camera: THREE.PerspectiveCamera, canvas: HTMLCanvasElement, private ground: (x: number, z: number, y: number) => number | null) {
    let lockedAt = 0;
    // only a real capture (not locked -> locked) starts the short ignore window; a repeated lock request or a
    // lock-mode switch while already captured must not swallow mouse movement
    let wasLocked = false;
    document.addEventListener('pointerlockchange', () => {
      const now = document.pointerLockElement === canvas;
      if (now && !wasLocked) lockedAt = performance.now();
      wasLocked = now;
    });
    canvas.addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== canvas) return;
      // Chrome sometimes reports one bogus huge jump (right after locking, or on some frames): drop the first
      // events after a lock, anything absurd, and any single event many times larger than the last few.
      // A real flick ramps up over several events, so it passes.
      if (performance.now() - lockedAt < 100) return;
      const mx = e.movementX, my = e.movementY, m = Math.max(Math.abs(mx), Math.abs(my));
      const recent = Math.max(this.recent[0], this.recent[1], this.recent[2], this.recent[3]);
      this.recent[this.recentI++ & 3] = m;
      if (m > 1200 || (m > 160 && m > recent * 8 + 40)) { this.recent[(this.recentI - 1) & 3] = 0; return; }
      // collected here, applied once per frame at the top of update() so the camera and the aim ray use the same look
      this.dx += mx; this.dy += my;
    });
  }

  private dx = 0;
  private dy = 0;
  private recent = [0, 0, 0, 0];
  private recentI = 0;
  /** Turn the camera by the mouse movement collected since the last frame. 1:1, linear, no smoothing. */
  private applyLook(): void {
    if (this.dx === 0 && this.dy === 0) return;
    const k = 0.0022 * settings.sens;
    this.camYaw -= this.dx * k;
    this.camPitch = THREE.MathUtils.clamp(this.camPitch + this.dy * k * (settings.invertY ? -1 : 1), -PITCH_MAX, PITCH_MAX);
    this.dx = 0; this.dy = 0;
  }

  setAvatar(a: THREE.Group): void { this.avatar = a; }

  teleport(x: number, y: number, z: number): void {
    this.pos.set(x, y, z); this.vel.set(0, 0, 0); this.lastSafe.copy(this.pos); this.flying = false; this.slamming = false; this.dashT = 0; this.mt = null;
  }

  /**
   * Universal ledge grab. Looks `reach` along (dx, dz) for a ledge 0.4..MANTLE above the feet (any face for
   * climbAny, or with `any`); in the air it lets a jump that will clear the ledge anyway carry on by itself.
   * Starts the pull-up and returns true.
   */
  tryMantle(dx: number, dz: number, fromGround: boolean, any = this.climbAny, maxUp = MANTLE): boolean {
    const l = Math.hypot(dx, dz);
    if (l < 1e-3) return false;
    dx /= l; dz /= l;
    const L = ledgeAt(this.pos.x, this.pos.z, this.pos.y, dx, dz, 0.8, any, maxUp);
    if (!L) return false;
    const up = L.top - this.pos.y;
    if (!fromGround && this.vel.y > 0 && this.pos.y + (this.vel.y * this.vel.y) / (2 * GRAVITY) > L.top + 0.35) return false;
    // somewhere to stand up there
    const g = this.ground(L.x, L.z, L.top);
    if (g === null || Math.abs(g - L.top) > 0.3) return false;
    const hs = Math.hypot(this.vel.x, this.vel.z), vault = up < VAULT_UP;
    const run = RUN * this.speedMul;
    this.mt = {
      t: 0, dur: vault ? 0.17 + up * 0.05 : 0.22 + up * 0.055,
      sx: this.pos.x, sy: this.pos.y, sz: this.pos.z, ex: L.x, ey: L.top, ez: L.z, dx, dz,
      // a vault keeps your speed; a full pull-up keeps some of it
      out: vault ? Math.max(4, hs * 0.95) : Math.max(3.5, Math.min(hs, run) * 0.6), vault,
    };
    this.slamming = false; this.sliding = 0; this.dashT = 0; this.flying = false; this.gliding = false;
    heroOf(this.avatar)?.anim.mantle(vault, up);
    this.onVerb('mantle');
    return true;
  }

  /** Advance the mantle: hands on the edge, haul up (ease-out), then roll the hips over onto the top. */
  private tickMantle(dt: number): void {
    const m = this.mt!;
    m.t += dt;
    const u = Math.min(1, m.t / m.dur);
    const r = Math.min(1, u / 0.72), rise = 1 - (1 - r) ** 3;
    const f0 = m.vault ? 0.25 : 0.42, f = Math.max(0, Math.min(1, (u - f0) / (1 - f0))), fw = f * f * (3 - 2 * f);
    const ox = this.pos.x, oy = this.pos.y, oz = this.pos.z;
    this.pos.set(m.sx + (m.ex - m.sx) * fw, m.sy + (m.ey + 0.02 - m.sy) * rise, m.sz + (m.ez - m.sz) * fw);
    if (dt > 0) this.vel.set((this.pos.x - ox) / dt, (this.pos.y - oy) / dt, (this.pos.z - oz) / dt);
    this.grounded = false;
    if (u >= 1) {
      this.mt = null;
      this.pos.set(m.ex, m.ey, m.ez);
      this.vel.set(m.dx * m.out, 0, m.dz * m.out);
      this.grounded = true; this.airJumps = 1; this.sinceGround = 0; this.sinceLand = 0;
      this.lastSafe.copy(this.pos);
    }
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
    this.slamming = false; this.flying = false; this.sliding = 0; this.mt = null;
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
  /** Ground height under the wave last frame (-1e9 = not surfing), and whether the wave is climbing a face. */
  private rideG = -1e9;
  climbing = false;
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
    this.dashDir.copy(dir).normalize(); this.dashSpeed = speed; this.dashT = time; this.slamming = false; this.sliding = 0; this.mt = null;
  }

  update(dt: number, locked: boolean): void {
    this.applyLook();
    const can = !this.down && locked;
    const fwd = can ? (held('forward') ? 1 : 0) - (held('back') ? 1 : 0) : 0;
    const side = can ? (held('right') ? 1 : 0) - (held('left') ? 1 : 0) : 0;
    // Stride: keep running forward on the ground and you build up to a faster stride (lost when you stop).
    if (this.grounded && fwd > 0 && this.sliding <= 0) this.stride = Math.min(1, this.stride + dt / STRIDE_TIME);
    else if (this.grounded && fwd <= 0) this.stride = Math.max(0, this.stride - dt * 3);
    const run = (RUN + STRIDE_BONUS * this.stride) * this.speedMul * this.flowSpeed;
    const want = this.tmp.set(side, 0, -fwd);
    if (want.lengthSq() > 0) want.normalize().applyAxisAngle(THREE.Object3D.DEFAULT_UP, this.camYaw).multiplyScalar(run);
    const hs = Math.hypot(this.vel.x, this.vel.z);
    this.sinceLand = this.grounded ? this.sinceLand + dt : 0;
    // the face right where you push (Air's wall updraft and Earth's steps read it)
    this.faceTop = null;
    if (want.lengthSq() > 0 && !this.riding) { const L = ledgeAt(this.pos.x, this.pos.z, this.pos.y - 0.5, want.x, want.z, 0.7, true, 12); if (L) this.faceTop = L.top; }
    if (this.mt) {
      if (this.down) this.mt = null;
      else { this.tickMantle(dt); this.jumpHeld = can && held('jump'); this.cHeld = can && held('slide'); this.finishFrame(dt); return; }
    }

    // C: slide on the ground, slam in the air
    const c = can && held('slide');
    this.slideCd -= dt;
    // slide-hop chain: it lapses once you stand on the ground (not sliding) past the window
    if (this.grounded && this.sliding <= 0 && this.sinceLand > HOP_WINDOW) this.hopChain = 0;
    if (c && !this.cHeld) {
      // a clean slide: started right as you land, still carrying more than running speed
      const clean = this.grounded && this.sinceLand < HOP_WINDOW && hs > RUN * this.speedMul + 1;
      if (this.grounded && hs > 4 && (this.slideCd <= 0 || clean)) {
        const bonus = clean ? HOP_BONUS * HOP_DECAY ** this.hopChain : 0;
        this.hopChain = clean ? this.hopChain + 1 : 0;
        this.slideSpeed = Math.max(hs + bonus, SLIDE * this.speedMul);
        const boost = this.slideSpeed / (hs || 1);
        this.vel.x *= boost; this.vel.z *= boost;
        this.sliding = 0.8; this.slideCd = 0.6;
        this.onVerb(clean ? 'slidehop' : 'slide');
      } else if (!this.grounded && !this.slamming) {
        // a slam needs height (a hop just lands normally) and has a cooldown; a ready slam combo skips both
        const below = this.ground(this.pos.x, this.pos.z, this.pos.y);
        const h = below === null ? 99 : this.pos.y - below;
        if (this.slamCombo ? h >= 1 : this.slamCd <= 0 && h >= SLAM_MIN_H) {
          this.slamming = true; this.vel.y = -34; this.vel.x *= 0.35; this.vel.z *= 0.35; this.dashT = 0;
          if (!this.slamCombo) this.slamCd = SLAM_CD;
        }
      }
    }
    this.cHeld = c;
    this.slamCd = Math.max(0, this.slamCd - dt);

    if (this.dashT > 0) {
      this.dashT -= dt;
      this.vel.x = this.dashDir.x * this.dashSpeed; this.vel.z = this.dashDir.z * this.dashSpeed;
      this.vel.y = Math.max(this.vel.y, this.dashDir.y * this.dashSpeed, 0);
    } else if (this.sliding > 0) {
      this.sliding -= dt;
      const f = Math.exp(-1.0 * dt);
      this.vel.x *= f; this.vel.z *= f;
      if (!this.grounded) this.sliding = 0;
    } else if (this.grounded) {
      // run speed with snappy accel; extra speed above it bleeds off (land and jump again quickly to keep it)
      if (hs > run + 0.5 && this.sinceLand < HOP_WINDOW) { /* just landed: a moment to hop or slide before the extra speed bleeds */ }
      else if (hs > run + 0.5 && this.bounceT <= 0) { const f = Math.exp(-4 * dt); this.vel.x = want.x + (this.vel.x - want.x) * f; this.vel.z = want.z + (this.vel.z - want.z) * f; }
      else { const k = Math.min(1, dt * ACCEL); this.vel.x += (want.x - this.vel.x) * k; this.vel.z += (want.z - this.vel.z) * k; }
    } else if (!this.flying && want.lengthSq() > 0) {
      // air strafe: steer freely, but never gain or lose speed above running pace
      const k = Math.min(1, dt * (this.gliding ? 5.5 : AIR_CONTROL));
      const nx = this.vel.x + (want.x - this.vel.x) * k, nz = this.vel.z + (want.z - this.vel.z) * k;
      // (above running pace, steering forward or sideways only turns you: it used to pull you back to run speed
      // in about 0.3 s, so a slide-jump lost its speed before it landed; steering backward still brakes)
      const nl = Math.hypot(nx, nz), keep = Math.max(hs, run);
      const turnOnly = hs > run && want.x * this.vel.x + want.z * this.vel.z >= 0;
      const sc = turnOnly ? hs / (nl || 1) : nl > keep ? keep / nl : 1;
      this.vel.x = nx * sc; this.vel.z = nz * sc;
    }

    const jump = can && held('jump');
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
        this.surfSpd = Math.max(hs0, 13.5 * this.speedMul);
        if (now < 1.6 && !this.grounded) { this.chain++; this.surfSpd = Math.min(26, this.surfSpd + 2.2); } else this.chain = 0;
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
      // slope: downhill speeds you up, uphill slows you. The ground under the wave includes ledge tops you are
      // over; when it steps up or down the ride height takes the difference, so you glide instead of popping.
      const gNow = this.ground(this.pos.x, this.pos.z, this.pos.y) ?? this.pos.y - this.rideH;
      if (this.rideG > -1e8 && Math.abs(gNow - this.rideG) > 0.25) this.rideH = Math.max(0.9, Math.min(6, this.rideH + this.rideG - gNow));
      this.rideG = gNow;
      const ax = this.pos.x + this.surfDir.x * 1.5, az = this.pos.z + this.surfDir.z * 1.5;
      const gAhead = this.ground(ax, az, gNow + 2) ?? gNow;
      this.surfSpd -= ((gAhead - gNow) / 1.5) * 16 * dt;
      // settle toward cruising speed; the ultimate's wave pushes much faster
      const cruise = (this.surfBoost > 0 ? 23 : 14) * this.speedMul;
      this.surfSpd += (cruise - this.surfSpd) * (this.surfSpd < cruise ? 1.6 : 0.3) * dt;
      this.surfSpd = Math.max(9, Math.min(27, this.surfSpd));
      this.vel.x = this.surfDir.x * this.surfSpd; this.vel.z = this.surfDir.z * this.surfSpd;
      let hTarget = this.surfBoost > 0 ? 2.8 : 1.25;
      // climbing wave: surf into any face up to SURF_CLIMB above the water line and the wave piles up against it
      // and carries you over the top (it costs speed while it climbs)
      const L = ledgeAt(this.pos.x, this.pos.z, gNow, this.surfDir.x, this.surfDir.z, 0.9 + this.surfSpd * 0.05, true, SURF_CLIMB);
      let climbRate = 2.5;
      if (L) { hTarget = Math.max(hTarget, L.top - gNow + 0.7); climbRate = 5.5; this.surfSpd -= 5 * dt; this.climbing = true; } else this.climbing = false;
      this.rideH += (hTarget - this.rideH) * Math.min(1, dt * climbRate);
      this.vel.y = (gNow + this.rideH - this.pos.y) * 9;
      this.grounded = false; this.slamming = false; this.sliding = 0; this.dashT = 0;
      if (jump && !this.jumpHeld) {
        // hop off the crest: the faster you surf, the higher you fly
        this.riding = false; this.hopped = true; this.hopT = 0;
        this.vel.y = 8.5 + this.surfSpd * 0.22; this.vel.x *= 1.08; this.vel.z *= 1.08;
        this.onVerb('jump');
        this.rideH = 1; this.airJumps = 1;
      }
      this.jumpHeld = jump;
    } else {
      this.rideG = -1e9; this.climbing = false;
      if (this.riding) {
        // let go of Shift: you keep your speed and coast off the wave
        this.riding = false;
        this.vel.y = Math.max(this.vel.y, 2.5);
        this.rideH = 1; this.airJumps = 1;
      }
      if (this.grounded) this.chain = 0;
      // ledge grab: pushing into a ledge in the air (or pressing jump at its foot) pulls you up onto it
      if (can && !this.slamming && this.dashT <= 0 && !this.flying && want.lengthSq() > 0 && (!this.grounded || (jump && !this.jumpHeld))
        && this.tryMantle(want.x, want.z, this.grounded)) {
        this.jumpHeld = jump; this.jumpBuf = 0; this.bounceT = 0;
        this.finishFrame(dt);
        return;
      }
      if (jump && !this.jumpHeld) this.jumpBuf = 0.14;
      this.jumpBuf -= dt;
      this.sinceGround = this.grounded ? 0 : this.sinceGround + dt;
      if (this.jumpBuf > 0) {
        const canGround = this.grounded || (this.sinceGround < 0.12 && this.vel.y <= 0.5);
        if (!canGround && !(jump && !this.jumpHeld)) { /* buffered: wait for the ground */ } else if (canGround) {
          this.jumpBuf = 0; this.sinceGround = 9;
          const bounce = this.bounceT > 0;
          if (this.sliding > 0) {
            // slide-jump: you leave with the speed the slide started at (minus a sliver), not what friction left
            const k = Math.max(hs, this.slideSpeed * 0.98) / (hs || 1);
            this.vel.x *= k; this.vel.z *= k;
          }
          this.vel.y = bounce ? 14.5 : JUMP; this.grounded = false; this.sliding = 0;
          this.onVerb('jump');
          if (bounce) this.bounceT = 0;
        } else if (this.wallStep && this.faceTop !== null && this.faceTop > this.pos.y + 0.4 && this.wallStep(this.faceTop)) {
          // an element's own wall move (Earth: a stone step punches out under your feet) instead of the air jump
          this.jumpBuf = 0; this.vel.y = Math.max(this.vel.y, JUMP); this.onVerb('jump');
        } else if (this.airJumps > 0) { this.jumpBuf = 0; this.vel.y = Math.max(this.vel.y, 8.2); this.airJumps--; this.onVerb('jump'); }
      }
      this.jumpHeld = jump;
      this.gliding = this.canGlide && !this.grounded && jump && this.vel.y < 0 && !this.slamming;
      this.vel.y -= (this.slamming ? 42 : GRAVITY) * dt;
      if (this.gliding) this.vel.y = Math.max(this.vel.y, -2.6);
    }
    this.bounceT -= dt;

    const hcap = 30 * this.flowSpeed, h2 = Math.hypot(this.vel.x, this.vel.z);
    if (h2 > hcap) { this.vel.x *= hcap / h2; this.vel.z *= hcap / h2; }
    // canyon walls: you can't leave the walkable ground; slide along the edge instead.
    // Moved in steps of at most 0.3 m, so fast moves (surf, dash, launches, a long frame) can't skip
    // through a rock, a column or a wall between two frames.
    const steps = Math.min(12, Math.max(1, Math.ceil((Math.hypot(this.vel.x, this.vel.z) * dt) / 0.3)));
    const sdt = dt / steps;
    for (let st = 0; st < steps; st++) {
      const ox = this.pos.x, oz = this.pos.z;
      this.pos.x += this.vel.x * sdt; this.pos.z += this.vel.z * sdt;
      if (this.ground(this.pos.x, this.pos.z, this.pos.y) === null) {
        // blocked: try sliding along the wall at growing angles, keeping most of your speed
        const vx = this.vel.x, vz = this.vel.z, sp = Math.hypot(vx, vz);
        let ok = false;
        for (const ang of [0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.45, -1.45]) {
          const c = Math.cos(ang), sn = Math.sin(ang);
          const nx = (vx * c - vz * sn) * Math.cos(ang), nz = (vx * sn + vz * c) * Math.cos(ang);
          if (this.ground(ox + nx * sdt, oz + nz * sdt, this.pos.y) !== null) { this.pos.x = ox + nx * sdt; this.pos.z = oz + nz * sdt; this.vel.x = nx; this.vel.z = nz; ok = true; break; }
        }
        if (!ok || sp < 0.01) { this.pos.x = ox; this.pos.z = oz; this.vel.x *= 0.2; this.vel.z *= 0.2; break; }
      }
      pushOutOfPillars(this.pos, 0.4, this.pos.y);
    }
    const fallSpeed = -this.vel.y;
    this.pos.y += this.vel.y * dt;
    this.airTop = this.grounded ? this.pos.y : Math.max(this.airTop, this.pos.y);
    const g = this.ground(this.pos.x, this.pos.z, this.pos.y);
    if (g !== null && this.pos.y <= g && this.pos.y > g - 1.2 - Math.max(0, fallSpeed * dt)) {
      if (this.slamming) {
        // strength from the height you came down, as the speed a free fall from there would reach
        this.slamming = false; this.bounceT = 0.3;
        this.onSlam(this.pos.x, g, this.pos.z, Math.sqrt(2 * GRAVITY * Math.max(0, this.airTop - g)));
      }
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

    this.finishFrame(dt);
  }

  /** Avatar and camera, after the body moved this frame. */
  private finishFrame(dt: number): void {
    this.avatar.position.copy(this.pos);
    this.avatar.rotation.y = 0; // the hero turns itself (animator.ts)

    // Camera: lower while sliding or down, wider view at speed.
    const eyeTarget = this.down ? 0.5 : this.sliding > 0 ? 0.95 : 1.62;
    this.eye += (eyeTarget - this.eye) * Math.min(1, dt * 14);
    this.camera.rotation.order = 'YXZ';
    this.camera.rotation.set(-this.camPitch, this.camYaw, this.sliding > 0 && !this.third ? 0.04 : 0);
    // smooth out small steps in ground height and dip a little on landing
    this.landDip = Math.max(0, this.landDip - dt * 1.2);
    const dy = this.pos.y - this.camY;
    this.camY = Math.abs(dy) > 2 ? this.pos.y : this.camY + dy * Math.min(1, dt * (this.grounded ? 18 : 40));
    const dipY = Math.sin(Math.min(1, this.landDip / 0.22) * Math.PI * 0.5) * this.landDip;
    if (this.third) this.thirdPersonCamera(dt, dipY);
    else {
      this.avatar.visible = false;
      this.camera.position.set(this.pos.x, this.camY + this.eye - dipY, this.pos.z);
    }
    const fov = settings.fov + (settings.speedFov ? 1 : 0) * Math.min(14, Math.max(0, Math.hypot(this.vel.x, this.vel.z, Math.min(0, this.vel.y) * 0.5) - 10.5) * 0.9);
    if (Math.abs(this.camera.fov - fov) > 0.1) { this.camera.fov += (fov - this.camera.fov) * Math.min(1, dt * 6); this.camera.updateProjectionMatrix(); }
    // shake moves the camera only (never turns it); the game casts the aim ray from the unshaken spot
    this.camera.position.add(this.shakeOff);
  }

  /** Third person (default) or first person, from the settings. */
  get third(): boolean { return settings.view !== 'first'; }
  /** Distance from the camera to the hero's shoulders right now (after pulling in for walls). */
  camDist = 3.6;
  private camFrac = 1;
  private pivot = new THREE.Vector3();
  private pivotInit = false;

  /**
   * Over-the-shoulder camera. It orbits a pivot at the hero's upper chest, offset to the right shoulder, so
   * the crosshair (screen centre) looks past the hero. The pivot follows on a stiff spring (a little weight
   * when you start, stop or land, never floaty). The camera never goes inside the canyon walls, the ground or
   * pillars: it is pulled in toward the hero instead, instantly when blocked and smoothly back out.
   */
  private thirdPersonCamera(dt: number, dipY: number): void {
    this.avatar.visible = true;
    const head = this.down ? 0.8 : this.sliding > 0 ? 1.15 : 1.6;
    const tx = this.pos.x, ty = this.camY + head - dipY * 0.6, tz = this.pos.z;
    const pv = this.pivot;
    if (!this.pivotInit || pv.distanceToSquared(this.tmp.set(tx, ty, tz)) > 25) { pv.set(tx, ty, tz); this.pivotInit = true; }
    const k = 1 - Math.exp(-dt * 22), ky = 1 - Math.exp(-dt * 16);
    pv.x += (tx - pv.x) * k; pv.z += (tz - pv.z) * k; pv.y += (ty - pv.y) * ky;
    // never trail more than a metre behind
    const lx = tx - pv.x, lz = tz - pv.z, lag = Math.hypot(lx, lz);
    if (lag > 1) { pv.x = tx - (lx / lag); pv.z = tz - (lz / lag); }

    const look = this.look(this.tmp2);
    const rx = Math.cos(this.camYaw), rz = -Math.sin(this.camYaw);
    const dist = settings.camDist, shoulder = 0.62, lift = 0.12;
    // start of the probe: the hero's head (always clear); end: where the camera wants to be
    const ax = pv.x, ay = pv.y, az = pv.z;
    const bx = pv.x + rx * shoulder - look.x * dist, bz = pv.z + rz * shoulder - look.z * dist;
    // looking up swings the camera down: it slides along the ground instead of diving into it
    const by = Math.max(pv.y + lift - look.y * dist, heightAt(bx, bz) + 0.45);
    const free = this.probe(ax, ay, az, bx, by, bz);
    // pull in at once (never clip), ease back out
    this.camFrac = free < this.camFrac ? free : this.camFrac + (free - this.camFrac) * (1 - Math.exp(-dt * 4));
    const f = this.camFrac;
    this.camera.position.set(ax + (bx - ax) * f, ay + (by - ay) * f, az + (bz - az) * f);
    this.camDist = Math.hypot(bx - ax, by - ay, bz - az) * f;
    // too close (backed into a wall): hide the hero instead of filling the screen with it
    this.avatar.visible = this.camDist > 0.75;
  }

  /** Fraction (0..1) of the segment a->b the camera can use before hitting terrain, walls or pillars. */
  private probe(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number {
    const N = 14, pad = 0.35;
    for (let i = 1; i <= N; i++) {
      const t = i / N;
      const x = ax + (bx - ax) * t, y = ay + (by - ay) * t, z = az + (bz - az) * t;
      let hit = y < heightAt(x, z) + pad;
      if (!hit) for (const c of PILLARS) if ((x - c.x) ** 2 + (z - c.z) ** 2 < (c.r + pad) ** 2 && y < this.pillarTop(c)) { hit = true; break; }
      if (!hit) for (const c of DYN_PILLARS) if ((x - c.x) ** 2 + (z - c.z) ** 2 < (c.r + pad) ** 2 && y < c.top + pad) { hit = true; break; }
      // raised ledges and rock stacks too (so a mantle or a wall climb never puts the camera inside the rock)
      if (!hit) for (const q of PLATFORMS) if (y < platformTop(q) + pad && y > ISLANDS[q.island].y - 1 && onPlatform(q, x, z, pad)) { hit = true; break; }
      if (hit) return Math.max(0.05, (i - 1) / N - 0.02);
    }
    return 1;
  }
  private pillarTop(c: { h: number; island: number }): number { return (ISLANDS[c.island]?.y ?? 0) + c.h + 0.4; }

  /** Set by the game each frame: a held ability is active (for animation). */
  holding = false;
  /** Power effects hanging on me (kits/powers.ts AURA bits), sent to teammates in the state. */
  aura = 0;
  /** Casts so far and the last one (sent so friends see the animation). */
  castSeq = 0;
  castKind = 0;
  castCharged = 0;

  state(): AvatarState {
    const r = (v: number) => Math.round(v * 100) / 100;
    const m = (this.sliding > 0 ? 1 : 0) | (this.gliding ? 2 : 0) | (this.slamming ? 4 : 0) | (this.holding ? 8 : 0) | (this.aura << 4);
    return { p: [r(this.pos.x), r(this.pos.y), r(this.pos.z)], yaw: r(this.camYaw), pi: r(this.camPitch), anim: this.down ? 2 : this.riding ? 3 : this.mt ? 4 : this.grounded ? 0 : 1, t: performance.now(), hp: Math.round(this.hp), m, c: [this.castSeq, this.castKind, this.castCharged] };
  }
}

/** Moves a remote avatar smoothly toward the latest position it was sent. */
export function smoothRemote(obj: THREE.Object3D, s: AvatarState, dt: number): void {
  const k = Math.min(1, dt * 12);
  obj.position.x += (s.p[0] - obj.position.x) * k;
  obj.position.y += (s.p[1] - obj.position.y) * k;
  obj.position.z += (s.p[2] - obj.position.z) * k;
}
