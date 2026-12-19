import * as THREE from 'three/webgpu';
import { color, float, mix, mx_noise_float, positionLocal, positionWorld, sin, smoothstep, time, uv, vec3 } from 'three/tsl';
import { DYN_PILLARS } from './level';
import { nearFade, waterMaterial } from './materials';

/**
 * Things elements leave in the world: puddles, fire trails, charged ground, steam, tornadoes and stone pillars.
 * Every player keeps the same list (zones are sent as small messages); the host applies their effects to enemies.
 * Zones react with each other, which is where co-op combos come from:
 *   lightning on a puddle  -> charged water (shocks everything standing in it)
 *   fire on a puddle       -> steam (burns, hides)
 *   a tornado over a zone  -> carries that element (fire tornado, water spout, storm)
 */
export type ZoneKind = 'fire' | 'water' | 'shock' | 'charged' | 'steam' | 'wind' | 'pillar' | 'rubble' | 'mud';
export interface ZoneMsg { k: ZoneKind; x: number; y: number; z: number; r: number; life: number; vx?: number; vz?: number }
export interface Zone extends ZoneMsg { id: number; max: number; carry: ZoneKind | null; mesh: THREE.Object3D; vx: number; vz: number }

const CAP = 70;

function discMat(a: [number, number, number], b: [number, number, number], speed: number, scale: number, alpha: number): THREE.MeshBasicNodeMaterial {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
  const n = mx_noise_float(vec3(positionWorld.x.mul(scale), positionWorld.z.mul(scale), time.mul(speed))).mul(0.5).add(0.5);
  const edge = smoothstep(1.0, 0.75, uv().sub(0.5).length().mul(2));
  m.colorNode = mix(vec3(...a), vec3(...b), n);
  m.opacityNode = edge.mul(n.mul(0.6).add(0.4)).mul(alpha).mul(nearFade);
  return m;
}

/** Opaque-ish ground patch (rubble, mud): broken stone or wet earth with a soft edge. */
function groundMat(a: number, b: number, alpha: number): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, roughness: 0.85 });
  const n = mx_noise_float(vec3(positionWorld.x.mul(2.2), positionWorld.z.mul(2.2), 0)).mul(0.5).add(0.5);
  const chunks = smoothstep(0.45, 0.55, n);
  m.colorNode = mix(color(a), color(b), chunks);
  m.opacityNode = smoothstep(1.0, 0.75, uv().sub(0.5).length().mul(2).add(n.mul(0.15))).mul(alpha);
  return m;
}

export class Zones {
  list: Zone[] = [];
  private nextId = 1;
  private mats: Record<string, THREE.Material>;
  private disc = new THREE.CircleGeometry(1, 40).rotateX(-Math.PI / 2);
  private tornadoGeo: THREE.BufferGeometry;
  private pillarGeo: THREE.BufferGeometry;
  onSteam: (x: number, y: number, z: number, r: number) => void = () => {};
  onCharge: (x: number, y: number, z: number, r: number) => void = () => {};

  constructor(private scene: THREE.Scene) {
    this.mats = {
      fire: discMat([1.6, 0.35, 0.05], [2.4, 0.9, 0.15], 1.6, 1.3, 0.6),
      water: waterMaterial({ opacity: 0.78, flow: 0.9, scale: 0.8, foam: 0.8, disc: true }),
      shock: discMat([1.5, 1.2, 4], [3, 2.6, 5], 6, 2.5, 0.35),
      charged: discMat([0.6, 1.4, 4.5], [3.2, 2.8, 6], 7, 2.2, 0.4),
      rubble: groundMat(0x6b5440, 0xa88a66, 0.9),
      mud: groundMat(0x3d2c1e, 0x6a4b30, 0.92),
      steam: discMat([1.8, 1.8, 2.0], [3.0, 3.0, 3.2], 0.8, 0.7, 0.5),
    };
    // Tornado: a tapered open cone with spiralling stripes.
    const tg = new THREE.CylinderGeometry(1.1, 0.35, 1, 24, 8, true);
    tg.translate(0, 0.5, 0);
    this.tornadoGeo = tg;
    const windMat = (c: [number, number, number]) => {
      const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
      const stripe = sin(uv().x.mul(30).add(uv().y.mul(14)).sub(time.mul(14))).mul(0.5).add(0.5);
      m.colorNode = vec3(...c).mul(0.55);
      m.opacityNode = stripe.pow(3).mul(smoothstep(0.0, 0.15, uv().y)).mul(smoothstep(1.0, 0.8, uv().y)).mul(0.6).mul(nearFade);
      return m;
    };
    this.mats.wind = windMat([1.4, 2.6, 2.2]);
    this.mats['wind-fire'] = windMat([4, 1.2, 0.2]);
    this.mats['wind-water'] = windMat([0.5, 1.6, 4]);
    this.mats['wind-shock'] = windMat([2.4, 2, 5]);
    const pg = new THREE.CylinderGeometry(0.85, 1, 1, 7, 2);
    pg.translate(0, 0.5, 0);
    this.pillarGeo = pg;
    const pm = new THREE.MeshStandardNodeMaterial({ roughness: 0.95, flatShading: true });
    pm.colorNode = mix(vec3(0.42, 0.33, 0.24), vec3(0.62, 0.5, 0.36), sin(positionLocal.y.mul(9)).mul(0.5).add(0.5));
    pm.emissiveNode = vec3(0.6, 0.35, 0.1).mul(smoothstep(0.97, 1.0, positionLocal.y)).mul(float(1));
    this.mats.pillar = pm;
  }

  add(m: ZoneMsg): Zone | null {
    if (this.list.length >= CAP) {
      const old = this.list.findIndex((q) => q.k !== 'pillar');
      if (old >= 0) this.remove(this.list[old]);
    }
    // reactions with what is already there
    if (m.k === 'shock') {
      let charged = false;
      for (const w of this.list) if ((w.k === 'water' || w.k === 'charged') && this.touch(w, m)) {
        if (w.k === 'water') this.onCharge(w.x, w.y, w.z, w.r);
        this.retype(w, 'charged'); w.life = Math.max(w.life, 5); charged = true;
      }
      if (charged && m.life < 1.5) return null;
    }
    if (m.k === 'fire') {
      let steamed = false;
      for (const w of this.list) if ((w.k === 'water' || w.k === 'charged') && this.touch(w, m)) {
        this.retype(w, 'steam'); w.life = 3.5; w.max = 3.5; w.r *= 1.3; this.scaleMesh(w); steamed = true;
        this.onSteam(w.x, w.y, w.z, w.r);
      }
      if (steamed) return null;
    }
    if (m.k === 'water') {
      for (const f of this.list) if (f.k === 'rubble' && this.touch(f, m)) { this.retype(f, 'mud'); f.life = Math.max(f.life, 6); }
      for (const f of this.list) if (f.k === 'fire' && this.touch(f, m)) { this.retype(f, 'steam'); f.life = 3; f.max = 3; this.onSteam(f.x, f.y, f.z, f.r); }
    }
    if (m.k === 'rubble') {
      let mud = false;
      for (const w of this.list) if (w.k === 'water' && this.touch(w, m)) { this.retype(w, 'mud'); w.life = Math.max(w.life, 6); mud = true; }
      if (mud) return null;
    }
    let mesh: THREE.Object3D;
    if (m.k === 'pillar') {
      mesh = new THREE.Mesh(this.pillarGeo, this.mats.pillar);
      (mesh as THREE.Mesh).castShadow = true; (mesh as THREE.Mesh).receiveShadow = true;
    } else if (m.k === 'wind') {
      mesh = new THREE.Mesh(this.tornadoGeo, this.mats.wind);
    } else {
      mesh = new THREE.Mesh(this.disc, this.mats[m.k]);
      mesh.renderOrder = 2;
    }
    mesh.frustumCulled = false;
    this.scene.add(mesh);
    const z: Zone = { ...m, id: this.nextId++, max: m.life, carry: null, mesh, vx: m.vx ?? 0, vz: m.vz ?? 0 };
    if (m.k === 'pillar') DYN_PILLARS.push({ id: z.id, x: m.x, z: m.z, r: m.r, top: m.y });
    this.scaleMesh(z);
    this.list.push(z);
    return z;
  }

  private touch(a: { x: number; z: number; r: number }, b: { x: number; z: number; r: number }): boolean {
    return (a.x - b.x) ** 2 + (a.z - b.z) ** 2 < (a.r + b.r * 0.6) ** 2;
  }

  private retype(z: Zone, k: ZoneKind): void {
    z.k = k;
    (z.mesh as THREE.Mesh).material = this.mats[k];
  }

  private scaleMesh(z: Zone, grow = 1): void {
    if (z.k === 'pillar') {
      const base = z.y - 4.2; // pillars are 4.2 m tall; y is the top
      z.mesh.position.set(z.x, base, z.z);
      z.mesh.scale.set(z.r, 4.2 * grow, z.r);
    } else if (z.k === 'wind') {
      z.mesh.position.set(z.x, z.y, z.z);
      z.mesh.scale.set(z.r, 7 * grow, z.r);
    } else {
      z.mesh.position.set(z.x, z.y + 0.05 + (z.k === 'steam' ? 0.6 : 0), z.z);
      z.mesh.scale.setScalar(z.r * grow);
    }
  }

  private remove(z: Zone): void {
    this.scene.remove(z.mesh);
    if (z.k === 'pillar') { const i = DYN_PILLARS.findIndex((p) => p.id === z.id); if (i >= 0) DYN_PILLARS.splice(i, 1); }
    this.list.splice(this.list.indexOf(z), 1);
  }

  /** Is (x, z) inside a zone of this kind? */
  at(x: number, z: number, kinds: ZoneKind[]): Zone | null {
    for (const q of this.list) if (kinds.includes(q.k) && (q.x - x) ** 2 + (q.z - z) ** 2 < q.r * q.r) return q;
    return null;
  }

  update(dt: number): void {
    for (const z of [...this.list]) {
      z.life -= dt;
      if (z.k === 'wind') {
        z.x += z.vx * dt; z.z += z.vz * dt;
        z.mesh.rotation.y += dt * 9;
        // a tornado drinks up whatever it passes over
        if (!z.carry) for (const o of this.list) {
          if (o === z || !['fire', 'water', 'charged', 'shock'].includes(o.k)) continue;
          if (this.touch(o, z)) {
            z.carry = o.k === 'fire' ? 'fire' : o.k === 'water' ? 'water' : 'shock';
            (z.mesh as THREE.Mesh).material = this.mats[`wind-${z.carry}`];
            z.life = Math.max(z.life, 3);
            break;
          }
        }
      }
      const appear = z.k === 'pillar' ? Math.min(1, (z.max - z.life) / 0.15) : 1;
      const fade = z.life < 0.5 ? Math.max(0.01, z.life / 0.5) : 1;
      this.scaleMesh(z, z.k === 'pillar' ? appear * (z.life < 0.5 ? fade : 1) : fade);
      if (z.k === 'pillar') { const p = DYN_PILLARS.find((q) => q.id === z.id); if (p) p.top = z.y - 4.2 + 4.2 * fade; }
      if (z.life <= 0) this.remove(z);
    }
  }

  clear(): void { for (const z of [...this.list]) this.remove(z); }
}
