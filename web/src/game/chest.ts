import type * as THREE from 'three/webgpu';
import { ChestMesh } from '../env/chest';

/** Shards given for leaving a chest closed. */
export const CHEST_SHARDS = 15;
/** How close you must be to open it, and how far the nearest enemy must be. */
export const CHEST_REACH = 3.2;
export const CHEST_CLEAR = 12;
/** Past this distance the chest is left behind (you walked on) and pays Shards instead. */
export const CHEST_LEAVE = 70;

/**
 * Your own treasure chest (reward for a won island). Local: friends never see it, nobody's game pauses.
 * `spawn` places it, `update` returns true on the frame it should open (E pressed, near, no enemy within CHEST_CLEAR).
 */
export class Chest {
  private mesh = new ChestMesh();
  active = false;
  x = 0; y = 0; z = 0;
  /** What the prompt should say this frame ('' = nothing). */
  prompt = '';

  constructor(private scene: THREE.Scene) {}

  spawn(x: number, y: number, z: number, yaw: number): void {
    this.x = x; this.y = y; this.z = z; this.active = true;
    this.mesh.show(this.scene, x, y, z, yaw);
  }
  clear(): void { this.active = false; this.prompt = ''; this.mesh.hide(); }

  dist(px: number, pz: number): number { return Math.hypot(px - this.x, pz - this.z); }

  /** `enemyDist`: distance to the nearest living enemy (Infinity when none). */
  update(dt: number, px: number, py: number, pz: number, enemyDist: number, pressed: boolean): 'open' | 'leave' | null {
    if (!this.active) return null;
    const d = this.dist(px, pz), near = d < CHEST_REACH && Math.abs(py - this.y) < 3;
    this.mesh.update(dt, near);
    if (d > CHEST_LEAVE) return 'leave';
    if (!near) { this.prompt = ''; return null; }
    if (enemyDist < CHEST_CLEAR) { this.prompt = '<p>Defeat nearby enemies to open the chest</p>'; return null; }
    this.prompt = '<p>Press <b>E</b> to open the chest</p>';
    return pressed ? 'open' : null;
  }
}
