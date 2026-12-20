import * as THREE from 'three/webgpu';
import { audio } from '../audio';
import { attribute, color, float, instancedDynamicBufferAttribute, mix, positionLocal, sin, smoothstep, time, uniform, vec3 } from 'three/tsl';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { El, INFO, St, affinity } from './elements';
import { Foe, ISLANDS, LEVEL, bossIsland } from './level';
import { BFL, BOSS_STATES, CHAMP_SCALE, ELITE_SHIFT, FL, FOES, HZ, HZ_ROW, ORB_ROW, ROW } from './enemies';

/** What every player sees of the enemies. Fed by host snapshots; smooths movement between them. */
export interface SeenFoe {
  id: number; type: Foe; x: number; y: number; z: number; tx: number; tz: number; ty: number;
  hp: number; status: number; state: number; phase: number; spawning: boolean; yaw: number; tyaw: number; flash: number; prevState: number;
  /** Element it carries (-1 none), snapshot flags (FL) and the move a mirror is turned against. */
  attune: number; flags: number; mirror: number; aux: number;
  /** Visual-only: roll angle, shield size (grows back), flip blend. */
  spin: number; shield: number; flip: number;
}

/** Instanced foe kinds and how many of each can be on screen. */
const KINDS = [Foe.Grunt, Foe.Spitter, Foe.Brute, Foe.Bulwark, Foe.Shellback, Foe.Skywing, Foe.Prism, Foe.Pylon] as const;
const MAX: Record<number, number> = { [Foe.Grunt]: 96, [Foe.Spitter]: 48, [Foe.Brute]: 16, [Foe.Bulwark]: 24, [Foe.Shellback]: 24, [Foe.Skywing]: 32, [Foe.Prism]: 24, [Foe.Pylon]: 6 };
/** Crack glow when not attuned (magenta), and the gold that means "weak spot open: hit it now". */
const GLOW_BASE = new THREE.Color(3.2, 0.4, 1.8);
const GLOW_EXPOSED = new THREE.Color(5, 3.4, 0.9);
const ATTUNE_GLOW: Record<number, THREE.Color> = Object.fromEntries(
  [El.Fire, El.Water, El.Earth, El.Lightning, El.Air].map((el) => [el, new THREE.Color(...INFO[el].glow).multiplyScalar(1.1)]),
);
const MOVE_NAME = ['BASIC', 'TECH', 'MOVE', 'ULT', 'SLAM', 'COMBO'];
/** Things the game turns into effects and labels. */
export type FoeEvent = 'shatter' | 'shieldBack' | 'flip' | 'downed' | 'mirror';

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

/** Shield bearer: a squat stone knight, crystal visor and a glowing core on the chest. */
function bulwarkGeo(): THREE.BufferGeometry {
  return mergeGeometries([
    part(at(new THREE.DodecahedronGeometry(0.85, 0), 0, 1.35, 0, 1.05, 1.0, 0.85), 0),
    part(at(new THREE.DodecahedronGeometry(0.42, 0), 0, 2.15, 0.08), 0),
    part(at(new THREE.BoxGeometry(0.46, 0.08, 0.1), 0, 2.18, 0.44), 1),
    part(at(new THREE.OctahedronGeometry(0.22, 0), 0, 1.45, 0.7), 1),
    part(at(new THREE.BoxGeometry(0.5, 0.36, 0.5), -0.85, 1.85, 0, 1, 1, 1, 0, 0.2), 0), // pauldrons
    part(at(new THREE.BoxGeometry(0.5, 0.36, 0.5), 0.85, 1.85, 0, 1, 1, 1, 0, -0.2), 0),
    part(at(new THREE.BoxGeometry(0.34, 0.95, 0.34), -0.85, 1.25, 0.35), 0), // shield arm
    part(at(new THREE.BoxGeometry(0.34, 0.95, 0.34), 0.85, 1.2, 0), 0),
    part(at(new THREE.BoxGeometry(0.38, 0.75, 0.42), -0.38, 0.38, 0), 0),
    part(at(new THREE.BoxGeometry(0.38, 0.75, 0.42), 0.38, 0.38, 0), 0),
    part(at(new THREE.ConeGeometry(0.1, 0.4, 4), -0.85, 2.15, 0, 1, 1, 1, 0, 0.6), 1),
    part(at(new THREE.ConeGeometry(0.1, 0.4, 4), 0.85, 2.15, 0, 1, 1, 1, 0, 0.6), 1),
  ])!;
}

/** The shield: a tall, faceted crystal slab with a bright rim. Origin = centre of the bearer. */
function shieldGeo(): THREE.BufferGeometry {
  const slab = new THREE.CylinderGeometry(1.0, 1.0, 0.16, 6, 1);
  slab.rotateX(Math.PI / 2); slab.rotateZ(Math.PI / 6); slab.scale(0.95, 1.25, 1);
  return mergeGeometries([
    part(at(slab, 0, 1.35, 1.15), 0),
    part(at(new THREE.OctahedronGeometry(0.28, 0), 0, 1.4, 1.27, 1, 1, 0.5), 1),
  ])!;
}

/** Armoured roller: a domed shell of overlapping plates over a soft, glowing belly. */
function shellbackGeo(): THREE.BufferGeometry {
  const dome = new THREE.SphereGeometry(1.0, 9, 5, 0, Math.PI * 2, 0, Math.PI / 2);
  const parts = [
    part(at(dome, 0, 0.35, 0, 1.0, 0.8, 1.15), 0),
    part(at(new THREE.CylinderGeometry(0.95, 0.75, 0.3, 9), 0, 0.22, 0, 1, 1, 1.15), 1), // belly band
    part(at(new THREE.DodecahedronGeometry(0.36, 0), 0, 0.45, 1.05, 1, 0.8, 1), 0), // head
    part(at(new THREE.BoxGeometry(0.3, 0.06, 0.08), 0, 0.55, 1.35), 1),
    // glowing seams between the shell plates
    part(at(new THREE.TorusGeometry(0.83, 0.035, 3, 18), 0, 0.72, 0, 1, 1.15, 1, Math.PI / 2), 1),
    part(at(new THREE.TorusGeometry(0.5, 0.035, 3, 14), 0, 1.0, 0, 1, 1.15, 1, Math.PI / 2), 1),
    part(at(new THREE.DodecahedronGeometry(0.5, 0), 0, 1.02, 0, 1, 0.45, 1.1), 0), // crown plate
  ];
  // ridge plates down the back
  for (let i = 0; i < 4; i++) parts.push(part(at(new THREE.ConeGeometry(0.2, 0.45, 4), 0, 1.15 - Math.abs(i - 1.5) * 0.12, -0.6 + i * 0.4, 1, 1, 1, -0.3), 0));
  // stubby legs
  for (const sx of [-1, 1]) for (const z of [-0.5, 0.4]) parts.push(part(at(new THREE.BoxGeometry(0.22, 0.35, 0.22), sx * 0.8, 0.12, z, 1, 1, 1, 0, 0), 0));
  return mergeGeometries(parts)!;
}

/** Flier: a dart-shaped crystal body with a long glowing tail. Wings are a separate mesh so they can flap. */
function skywingGeo(): THREE.BufferGeometry {
  return mergeGeometries([
    part(at(new THREE.OctahedronGeometry(0.45, 0), 0, 0, 0, 0.7, 0.55, 1.5), 0),
    part(at(new THREE.ConeGeometry(0.12, 1.1, 4), 0, 0, -1.1, 1, 1, 1, -Math.PI / 2), 1),
    part(at(new THREE.SphereGeometry(0.11, 6, 4), -0.15, 0.12, 0.5), 1),
    part(at(new THREE.SphereGeometry(0.11, 6, 4), 0.15, 0.12, 0.5), 1),
    part(at(new THREE.ConeGeometry(0.08, 0.5, 4), 0, 0.28, 0.2, 1, 1, 1, -0.9), 0),
  ])!;
}

/** One wing: a swept, layered blade (right wing; mirror with scale.x = -1). Origin = shoulder. */
function wingGeo(): THREE.BufferGeometry {
  const shape = new THREE.Shape();
  shape.moveTo(0, 0.25); shape.lineTo(1.7, 0.05); shape.lineTo(1.25, -0.25); shape.lineTo(0.7, -0.15); shape.lineTo(0, -0.3);
  const g = new THREE.ShapeGeometry(shape); g.rotateX(-Math.PI / 2);
  const edge = new THREE.BoxGeometry(1.75, 0.05, 0.07); edge.rotateY(0.1);
  return mergeGeometries([part(g, 0.12), part(at(edge, 0.85, 0.01, -0.15), 1)])!;
}

/** Mirror caster: a floating crystal spindle with a halo; the mirror is a separate mesh. */
function prismGeo(): THREE.BufferGeometry {
  return mergeGeometries([
    part(at(new THREE.OctahedronGeometry(0.55, 0), 0, 1.6, 0, 0.75, 1.7, 0.75), 0),
    part(at(new THREE.OctahedronGeometry(0.2, 0), 0, 1.75, 0.38), 1),
    part(at(new THREE.TorusGeometry(0.65, 0.04, 4, 6), 0, 1.6, 0, 1, 1, 1, Math.PI / 2), 1),
    part(at(new THREE.OctahedronGeometry(0.16, 0), 0.75, 2.3, 0, 1, 2, 1), 1),
    part(at(new THREE.OctahedronGeometry(0.16, 0), -0.75, 2.3, 0, 1, 2, 1), 1),
  ])!;
}

/** The mirror: a hexagonal pane in front of the caster. */
function mirrorGeo(): THREE.BufferGeometry {
  const g = new THREE.CylinderGeometry(1.05, 1.05, 0.06, 6, 1);
  g.rotateX(Math.PI / 2); g.translate(0, 1.6, 1.3);
  return g;
}

/** Boss pylon: a tall crystal obelisk on a stone foot, a glowing band and a floating tip. */
function pylonGeo(): THREE.BufferGeometry {
  return mergeGeometries([
    part(at(new THREE.CylinderGeometry(0.9, 1.1, 0.6, 6), 0, 0.3, 0), 0),
    part(at(new THREE.CylinderGeometry(0.35, 0.55, 3.0, 5), 0, 2.0, 0), 0),
    part(at(new THREE.TorusGeometry(0.62, 0.07, 4, 10), 0, 2.4, 0, 1, 1, 1, Math.PI / 2), 1),
    part(at(new THREE.TorusGeometry(0.5, 0.06, 4, 10), 0, 1.4, 0, 1, 1, 1, Math.PI / 2), 1),
    part(at(new THREE.OctahedronGeometry(0.45, 0), 0, 4.0, 0, 1, 1.6, 1), 1),
  ])!;
}

/** Rime Colossus (level 2 boss): a hunched ice-stone giant with crystal shoulders and a crown of icicles. */
function colossusGeo(): THREE.BufferGeometry {
  const parts = [
    part(at(new THREE.DodecahedronGeometry(2.5, 0), 0, 4.8, -0.2, 1.25, 1.0, 1.0), 0),
    part(at(new THREE.DodecahedronGeometry(1.0, 0), 0, 7.0, 0.9, 1.1, 0.9, 1.0), 0),
    part(at(new THREE.BoxGeometry(1.0, 0.14, 0.2), 0, 7.1, 1.85), 1),
    part(at(new THREE.DodecahedronGeometry(1.25, 0), -3.4, 5.6, 0.2), 0),
    part(at(new THREE.DodecahedronGeometry(1.25, 0), 3.4, 5.6, 0.2), 0),
    part(at(new THREE.BoxGeometry(1.4, 3.6, 1.4), -3.6, 3.2, 0.8, 1, 1, 1, 0.25), 0),
    part(at(new THREE.BoxGeometry(1.4, 3.6, 1.4), 3.6, 3.2, 0.8, 1, 1, 1, 0.25), 0),
    part(at(new THREE.DodecahedronGeometry(1.3, 0), -3.7, 1.3, 1.4), 0),
    part(at(new THREE.DodecahedronGeometry(1.3, 0), 3.7, 1.3, 1.4), 0),
    part(at(new THREE.BoxGeometry(1.4, 2.4, 1.4), -1.3, 1.2, 0), 0),
    part(at(new THREE.BoxGeometry(1.4, 2.4, 1.4), 1.3, 1.2, 0), 0),
  ];
  // crystal clusters bursting from the shoulders and back, a crown of icicles
  const spikes: [number, number, number, number, number, number][] = [
    [-3.6, 6.8, 0, 0.45, 2.6, -0.5], [-3.0, 7.0, -0.6, 0.35, 2.0, -0.2], [3.6, 6.8, 0, 0.45, 2.6, 0.5], [3.0, 7.0, -0.6, 0.35, 2.0, 0.2],
    [-1.2, 6.4, -1.6, 0.5, 3.0, -0.3], [1.2, 6.4, -1.6, 0.5, 3.0, 0.3], [0, 6.8, -1.9, 0.55, 3.6, 0],
    [-0.6, 8.2, 0.7, 0.18, 1.1, -0.3], [0, 8.4, 0.8, 0.2, 1.4, 0], [0.6, 8.2, 0.7, 0.18, 1.1, 0.3],
  ];
  for (const [x, y, z, r, h, rz] of spikes) { const c = new THREE.ConeGeometry(r, h, 5); c.rotateZ(rz); c.rotateX(z < 0 ? -0.35 : 0); c.translate(x, y, z); parts.push(part(c, 1)); }
  return mergeGeometries(parts)!;
}

/** Non-instanced foe stone with its own glow colour (the bosses). */
function bossMaterial(base: number, glow: [number, number, number]): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.75, metalness: 0.05, flatShading: true });
  const g = attribute('glow', 'float');
  const pulse = sin(time.mul(4).add(positionLocal.y.mul(3))).mul(0.25).add(0.75);
  m.colorNode = mix(color(base), vec3(...glow).mul(0.3).min(1), g);
  m.emissiveNode = vec3(...glow).mul(g).mul(pulse);
  return m;
}

/**
 * Stylized glass for shields and mirrors: a tinted pane, a bright rim towards the edge and two diagonal
 * sheen streaks that slide across it (the hand-painted look of crystal, not a real reflection).
 * `cx, cy` and `r` = centre and radius of the pane in its local space (it faces +z).
 */
function glassMaterial(rim: [number, number, number], body: [number, number, number], opacity: number, cx: number, cy: number, r: number): THREE.MeshBasicNodeMaterial {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const raw = attribute('position', 'vec3'); // the pane's own space (positionLocal already includes the instance matrix)
  const lx = raw.x.sub(cx), ly = raw.y.sub(cy);
  const edge = smoothstep(r * 0.72, r * 0.98, lx.mul(lx).add(ly.mul(ly)).sqrt());
  const band = lx.add(ly).mul(0.55 / r).add(time.mul(0.12)).fract();
  const streak = smoothstep(0.0, 0.03, band).mul(float(1).sub(smoothstep(0.07, 0.11, band)))
    .add(smoothstep(0.16, 0.18, band).mul(float(1).sub(smoothstep(0.2, 0.22, band))).mul(0.6));
  m.colorNode = mix(vec3(...body), vec3(...rim), edge.add(streak.mul(0.55)).min(1));
  m.opacityNode = float(opacity).add(edge.mul(0.45)).add(streak.mul(0.3));
  return m;
}

/**
 * Dark faceted stone with glowing cracks. `aglow` (per instance) colours the cracks: magenta normally,
 * the element's colour on attuned foes, gold while a weak spot is open.
 */
function foeMaterial(aglow?: THREE.InstancedBufferAttribute): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.75, metalness: 0.05, flatShading: true });
  const glow = attribute('glow', 'float');
  const pulse = sin(time.mul(4).add(positionLocal.y.mul(3))).mul(0.25).add(0.75);
  const g = aglow ? (instancedDynamicBufferAttribute(aglow, 'vec3') as unknown as ReturnType<typeof vec3>) : vec3(3.2, 0.4, 1.8);
  m.colorNode = mix(color(0x2a2233), g.mul(0.3).min(1), glow);
  m.emissiveNode = g.mul(glow).mul(pulse);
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
  private glows: Record<number, THREE.InstancedBufferAttribute> = {};
  private shields: THREE.InstancedMesh;
  private wings: THREE.InstancedMesh;
  private mirrors: THREE.InstancedMesh;
  private labels: THREE.Sprite[] = [];
  /** Elite markers (no words): a glyph over the head in the twist's colour. */
  private eliteIcons: THREE.Sprite[] = [];
  private eliteMats: THREE.SpriteMaterial[] = [];
  private labelMats: THREE.SpriteMaterial[] = [];
  private e = new THREE.Euler();
  private q2 = new THREE.Quaternion();
  private m2 = new THREE.Matrix4();
  /** Shield shattered, shield back, flipped, flier downed, mirror raised. */
  onEvent: (k: FoeEvent, f: SeenFoe) => void = () => {};
  /** A telegraphed hazard just erupted (the game adds bolts, icicles and shake). */
  onHazard: (k: number, x: number, y: number, z: number, x2: number, z2: number) => void = () => {};
  private stormBody!: THREE.Mesh;
  private frostBody!: THREE.Mesh;
  private plates: THREE.Mesh[] = [];
  private coreTint = uniform(new THREE.Vector3(6, 1.2, 4));
  private plateTint = uniform(new THREE.Vector3(1.6, 0.6, 2.2));
  private hzTint = uniform(new THREE.Vector3(3.2, 0.45, 2.2));
  private tethers!: THREE.InstancedMesh;
  private closing!: THREE.Mesh;
  private hzLines!: THREE.InstancedMesh;
  private hzRings!: THREE.InstancedMesh;
  private hzFills!: THREE.InstancedMesh;
  private spikeMesh!: THREE.InstancedMesh;
  private hz: { k: number; x: number; y: number; z: number; dx: number; dz: number; len: number; w: number; t: number; max: number }[] = [];
  private spikes: { x: number; y: number; z: number; s: number; age: number; yaw: number }[] = [];

  /** Telegraphs sent by the host (HZ_ROW floats each). */
  addHazards(d: ArrayLike<number>): void {
    for (let i = 0; i + HZ_ROW - 1 < d.length; i += HZ_ROW) {
      if (this.hz.length > 80) this.hz.shift();
      audio.hazard(d[i], d[i + 1], d[i + 2], d[i + 3]);
      this.hz.push({ k: d[i], x: d[i + 1], y: d[i + 2], z: d[i + 3], dx: d[i + 4], dz: d[i + 5], len: d[i + 6], w: d[i + 7], t: d[i + 8], max: d[i + 8] });
    }
  }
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
    const geos: Record<number, THREE.BufferGeometry> = {
      [Foe.Grunt]: gruntGeo(), [Foe.Spitter]: spitterGeo(), [Foe.Brute]: bruteGeo(),
      [Foe.Bulwark]: bulwarkGeo(), [Foe.Shellback]: shellbackGeo(), [Foe.Skywing]: skywingGeo(), [Foe.Prism]: prismGeo(), [Foe.Pylon]: pylonGeo(),
    };
    for (const t of KINDS) {
      const glow = new THREE.InstancedBufferAttribute(new Float32Array(MAX[t] * 3), 3);
      glow.setUsage(THREE.DynamicDrawUsage);
      const im = new THREE.InstancedMesh(geos[t], foeMaterial(glow), MAX[t]);
      im.count = 0; im.castShadow = true; im.frustumCulled = false;
      im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      im.setColorAt(0, new THREE.Color(1, 1, 1));
      scene.add(im);
      this.meshes[t] = im; this.glows[t] = glow;
    }
    const part2 = (geo: THREE.BufferGeometry, mat: THREE.Material, n: number, shadow: boolean) => {
      const im = new THREE.InstancedMesh(geo, mat, n);
      im.count = 0; im.frustumCulled = false; im.castShadow = shadow; im.renderOrder = 2;
      im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      scene.add(im);
      return im;
    };
    this.shields = part2(shieldGeo(), glassMaterial([2.4, 1.7, 3.4], [0.3, 0.2, 0.55], 0.4, 0, 1.35, 1.2), MAX[Foe.Bulwark], false);
    this.wings = part2(wingGeo(), foeMaterial(), MAX[Foe.Skywing] * 2, true);
    (this.wings.material as THREE.Material).side = THREE.DoubleSide;
    this.mirrors = part2(mirrorGeo(), glassMaterial([2.6, 3.0, 3.6], [0.22, 0.34, 0.55], 0.3, 0, 1.6, 1.05), MAX[Foe.Prism], false);
    // floating word over a mirror: which move it throws back
    for (const name of MOVE_NAME) {
      const cv = document.createElement('canvas'); cv.width = 256; cv.height = 64;
      const g = cv.getContext('2d')!;
      g.font = '700 40px "Barlow Condensed", Arial, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle';
      g.lineWidth = 8; g.strokeStyle = 'rgba(20,10,40,0.85)'; g.strokeText('\u25C6 ' + name, 128, 34);
      g.fillStyle = '#eef4ff'; g.fillText('\u25C6 ' + name, 128, 34);
      const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace;
      this.labelMats.push(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false, fog: false }));
    }
    for (let i = 0; i < 8; i++) {
      const sp = new THREE.Sprite(this.labelMats[0]);
      sp.scale.set(2.4, 0.6, 1); sp.visible = false; sp.renderOrder = 5;
      scene.add(sp); this.labels.push(sp);
    }
    // elite glyphs: Swift = twin chevrons (amber), Warded = shield (ice blue), Volatile = burst (red)
    const glyph = (kind: number, col: string) => {
      const cv = document.createElement('canvas'); cv.width = cv.height = 96;
      const g = cv.getContext('2d')!;
      g.translate(48, 48); g.lineJoin = 'round'; g.lineCap = 'round';
      g.beginPath();
      if (kind === 1) { for (const o of [-14, 8]) { g.moveTo(-18, o + 12); g.lineTo(0, o - 4); g.lineTo(18, o + 12); } }
      else if (kind === 2) { g.moveTo(0, -30); g.lineTo(26, -20); g.lineTo(22, 10); g.lineTo(0, 32); g.lineTo(-22, 10); g.lineTo(-26, -20); g.closePath(); }
      else { for (let k = 0; k < 16; k++) { const a = (k / 16) * Math.PI * 2, r = k % 2 ? 13 : 32; g.lineTo(Math.cos(a) * r, Math.sin(a) * r); } g.closePath(); }
      g.lineWidth = 14; g.strokeStyle = 'rgba(15,8,25,0.85)'; g.stroke();
      if (kind === 1) { g.lineWidth = 7; g.strokeStyle = col; g.stroke(); } else { g.fillStyle = col; g.fill(); }
      const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace;
      return new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false, fog: false });
    };
    this.eliteMats = [glyph(1, '#ffc23a'), glyph(1, '#ffc23a'), glyph(2, '#8fe3ff'), glyph(3, '#ff5a3a')];
    for (let i = 0; i < 16; i++) {
      const sp = new THREE.Sprite(this.eliteMats[1]);
      sp.scale.setScalar(0.85); sp.visible = false; sp.renderOrder = 5;
      scene.add(sp); this.eliteIcons.push(sp);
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
    this.stormBody = torso;
    this.frostBody = new THREE.Mesh(colossusGeo(), bossMaterial(0x6d7ea6, [0.6, 2.4, 4.2]));
    this.frostBody.castShadow = true;
    const coreMat = new THREE.MeshBasicNodeMaterial();
    coreMat.colorNode = this.coreTint.mul(sin(time.mul(6)).mul(0.3).add(1));
    this.bossCore = new THREE.Mesh(new THREE.OctahedronGeometry(0.8, 0), coreMat);
    this.bossCore.position.set(0, 5.2, 1.9);
    // crystal plates over the heart: heavy hits crack them off one by one
    const plateMat = new THREE.MeshStandardNodeMaterial({ roughness: 0.2, flatShading: true });
    plateMat.colorNode = color(0x8a7fb8);
    plateMat.emissiveNode = this.plateTint.mul(sin(time.mul(3)).mul(0.15).add(0.85));
    const plateGeo = new THREE.OctahedronGeometry(0.75, 0); plateGeo.scale(1, 1.35, 0.35);
    for (let k = 0; k < 4; k++) {
      const pl = new THREE.Mesh(plateGeo, plateMat);
      const a = (k / 4) * Math.PI * 2 + Math.PI / 4;
      pl.position.set(Math.cos(a) * 0.72, 5.2 + Math.sin(a) * 0.72, 2.35);
      pl.rotation.set(0.15, 0, a + Math.PI / 2);
      this.plates.push(pl); this.boss.add(pl);
    }
    this.boss.add(torso, this.frostBody, this.bossCore);
    this.boss.visible = false;
    scene.add(this.boss);

    // energy tethers from pylons to the boss while it is shielded
    const tetherMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending });
    tetherMat.colorNode = this.hzTint.mul(sin(positionLocal.y.mul(30).sub(time.mul(25))).mul(0.4).add(0.8));
    const tg = new THREE.CylinderGeometry(0.07, 0.07, 1, 5, 1, true); tg.translate(0, 0.5, 0); tg.rotateX(Math.PI / 2);
    this.tethers = new THREE.InstancedMesh(tg, tetherMat, 6);
    this.tethers.count = 0; this.tethers.frustumCulled = false; scene.add(this.tethers);
    // the closing arena edge (enraged boss)
    const wallMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, fog: false });
    const hh = positionLocal.y.add(2);
    wallMat.colorNode = this.hzTint.mul(smoothstep(4, 0, hh).mul(0.6).add(smoothstep(0.9, 1, sin(hh.mul(4).sub(time.mul(6))).mul(0.5).add(0.5)).mul(0.5)));
    wallMat.opacityNode = smoothstep(4, 0, hh).mul(0.5);
    this.closing = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 4, 96, 1, true), wallMat);
    this.closing.visible = false; scene.add(this.closing);
    // hazard telegraphs: lines and circles on the ground that brighten until they erupt, then spikes
    const hzMat = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide });
    hzMat.colorNode = this.hzTint;
    const lg = new THREE.PlaneGeometry(1, 1); lg.rotateX(-Math.PI / 2); lg.translate(0, 0, 0.5);
    this.hzLines = new THREE.InstancedMesh(lg, hzMat, 64);
    const rg = new THREE.RingGeometry(0.88, 1, 40); rg.rotateX(-Math.PI / 2);
    this.hzRings = new THREE.InstancedMesh(rg, hzMat, 48);
    const fg = new THREE.CircleGeometry(1, 32); fg.rotateX(-Math.PI / 2);
    this.hzFills = new THREE.InstancedMesh(fg, hzMat, 48);
    const spikeMat = bossMaterial(0x4a3d5c, [3.2, 0.5, 2.0]);
    const sg = mergeGeometries([part(new THREE.ConeGeometry(0.42, 1.8, 5).translate(0, 0.9, 0), 0.5)])!;
    this.spikeMesh = new THREE.InstancedMesh(sg, spikeMat, 240);
    for (const im of [this.hzLines, this.hzRings, this.hzFills, this.spikeMesh]) {
      im.count = 0; im.frustumCulled = false; im.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      if (im !== this.spikeMesh) { im.setColorAt(0, new THREE.Color(1, 1, 1)); im.renderOrder = 3; }
      scene.add(im);
    }
    this.spikeMesh.castShadow = true;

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
        f = { id, type: foes[i + 1] as Foe, x: foes[i + 2], z: foes[i + 3], y: foes[i + 4], tx: 0, tz: 0, ty: 0, hp: 1, status: 0, state: 0, phase: 0, spawning: true, yaw: foes[i + 8], tyaw: 0, flash: 0, prevState: 0,
          attune: foes[i + 9] - 1, flags: foes[i + 10], mirror: -1, aux: 0, spin: 0, shield: foes[i + 10] & FL.Shield ? 1 : 0, flip: 0 };
        this.foes.set(id, f);
      }
      const fl = foes[i + 10], was = f.flags;
      f.attune = foes[i + 9] - 1; f.flags = fl; f.aux = foes[i + 11]; f.mirror = fl & (FL.Mirror | FL.MirrorArm) ? (fl >> 5) & 7 : -1;
      if (!f.spawning) {
        if (f.type === Foe.Bulwark && was & FL.Shield && !(fl & FL.Shield)) this.onEvent('shatter', f);
        if (f.type === Foe.Bulwark && !(was & FL.Shield) && fl & FL.Shield) this.onEvent('shieldBack', f);
        if (f.type === Foe.Shellback && !(was & FL.Exposed) && fl & FL.Exposed) this.onEvent('flip', f);
        if (f.type === Foe.Skywing && !(was & FL.Exposed) && fl & FL.Exposed) this.onEvent('downed', f);
        if (f.type === Foe.Prism && !(was & FL.MirrorArm) && fl & FL.MirrorArm) this.onEvent('mirror', f);
      }
      f.tx = foes[i + 2]; f.tz = foes[i + 3]; f.ty = foes[i + 4];
      if (foes[i + 5] < f.hp) f.flash = 0.12;
      f.hp = foes[i + 5]; f.status = foes[i + 6]; f.tyaw = foes[i + 8];
      const state = packed & 15;
      if (state === BOSS_STATES.SLAM && f.state !== BOSS_STATES.SLAM) this.onSlam(f);
      if (state !== f.state && !f.spawning) audio.foeState(f.type, state, f.x, f.y, f.z);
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

  /** The level boss, or the side map's champion when `champion` (both can be up at once in co-op). */
  bossFoe(champion = false): SeenFoe | null {
    for (const f of this.foes.values()) if (champion ? f.flags & FL.Champion : f.type === Foe.Boss) return f;
    return null;
  }

  update(dt: number): void {
    const k = Math.min(1, dt * 14);
    const counts: Record<number, number> = {};
    for (const t of KINDS) counts[t] = 0;
    let rings = 0, nShield = 0, nWing = 0, nMirror = 0, nLabel = 0, nElite = 0;
    this.boss.visible = false;
    this.closing.visible = false;
    let bossSeen: SeenFoe | null = null;
    const t = performance.now() / 1000;
    const frostLvl = LEVEL.index === 1;
    if (frostLvl) { this.hzTint.value.set(0.8, 2.6, 4.2); this.plateTint.value.set(0.5, 1.6, 2.6); } else { this.hzTint.value.set(3.2, 0.45, 2.2); this.plateTint.value.set(1.6, 0.6, 2.2); }
    for (const f of this.foes.values()) {
      f.x += (f.tx - f.x) * k; f.z += (f.tz - f.z) * k; f.y += (f.ty - f.y) * k;
      let dy = f.tyaw - f.yaw; dy = Math.atan2(Math.sin(dy), Math.cos(dy)); f.yaw += dy * k;
      f.flash = Math.max(0, f.flash - dt);
      const spawnS = f.spawning ? 0.3 : 1;
      const pop = 1 + f.flash * 1.2;
      const windup = f.state === BOSS_STATES.WINDUP;
      if (f.type === Foe.Boss) {
        this.boss.visible = true;
        bossSeen = f;
        const frost = LEVEL.index === 1;
        this.stormBody.visible = !frost; this.frostBody.visible = frost;
        const stunned = (f.flags & BFL.Stunned) !== 0, roar = (f.flags & BFL.Roar) !== 0, open = (f.flags & FL.Exposed) !== 0;
        const lift = windup ? 0.6 : stunned ? -1.1 : 0; // rises before the slam, sags when stunned
        this.boss.position.set(f.x + (roar ? (Math.random() - 0.5) * 0.25 : 0), f.y + lift, f.z);
        this.boss.rotation.set(stunned ? 0.32 : 0, f.yaw, stunned ? Math.sin(t * 2) * 0.05 : 0);
        this.boss.scale.setScalar(pop * (f.phase ? 1.08 : 1) * (roar ? 1.05 + Math.sin(t * 40) * 0.02 : 1));
        const plates = (f.flags >> 8) & 7;
        this.plates.forEach((pl, k) => { pl.visible = k < plates; });
        // the heart: its element's colour behind plates, gold and bigger when open
        const charged = (f.flags & BFL.Charged) !== 0;
        if (open) this.coreTint.value.set(9, 6.5, 1.6); else if (frost) this.coreTint.value.set(1.2, 4.5, 7); else this.coreTint.value.set(6, 1.2, 4);
        this.bossCore.scale.setScalar(open ? 1.7 + Math.sin(t * 12) * 0.15 : charged ? 0.8 : 1);
        if (f.aux > 0) {
          const isl = ISLANDS[bossIsland()];
          this.closing.visible = true; this.closing.position.set(isl.x, isl.y + 1.6, isl.z); this.closing.scale.set(f.aux, 1, f.aux);
        }
        if (windup && rings < 24) this.ring(rings++, f.x, f.y, f.z, 4.5);
        continue;
      }
      const im = this.meshes[f.type];
      if (!im) continue;
      const i = counts[f.type]++;
      if (i >= im.instanceMatrix.count) continue;
      const exposed = (f.flags & FL.Exposed) !== 0;
      const slam = f.state === BOSS_STATES.SLAM;
      let bob = f.type === Foe.Spitter ? Math.sin(t * 3 + f.id) * 0.2 : f.type === Foe.Prism ? Math.sin(t * 2.2 + f.id) * 0.15 + 0.25 : 0;
      const squash = windup ? 1 + Math.sin(t * 30) * 0.06 : slam && f.type !== Foe.Shellback && f.type !== Foe.Skywing ? 0.85 : 1;
      // per-kind pose: rolling shell, flipped shell, banking flier
      let pitch = 0, roll = 0;
      if (f.type === Foe.Shellback) {
        f.flip += ((exposed ? 1 : 0) - f.flip) * Math.min(1, dt * 9);
        if (slam) f.spin += dt * 14; else if (windup) f.spin += dt * 4; else f.spin *= Math.exp(-dt * 8);
        pitch = f.spin; roll = f.flip * Math.PI;
        if (f.flip > 0.5) { bob += 0.75 + Math.sin(t * 9 + f.id) * 0.04; roll += Math.sin(t * 7 + f.id) * 0.12; } // legs-up wobble
        if (slam) bob += 0.55; // curled ball rolls on its rim
      } else if (f.type === Foe.Skywing) {
        bob += exposed ? 0.35 : Math.sin(t * 2.5 + f.id) * 0.25;
        pitch = slam ? 0.55 : windup ? -0.45 : exposed ? 0 : 0.08;
        roll = exposed ? 0.5 : Math.sin(t * 1.3 + f.id) * 0.25;
      } else if (f.type === Foe.Bulwark && slam) pitch = 0.25;
      this.e.set(pitch, f.yaw, roll, 'YXZ');
      this.q.setFromEuler(this.e);
      const elite = (f.flags >> ELITE_SHIFT) & 3;
      const big = (f.flags & FL.Champion ? CHAMP_SCALE : 1) * (elite ? 1.12 : 1);
      if (elite && nElite < this.eliteIcons.length) {
        const sp = this.eliteIcons[nElite++];
        sp.material = this.eliteMats[elite]; sp.visible = true;
        sp.position.set(f.x, f.y + FOES[f.type].height * big + 0.75 + bob * big, f.z);
      }
      this.s.set(pop * spawnS * big, pop * spawnS * squash * big, pop * spawnS * big);
      this.m.compose(this.p.set(f.x, f.y + bob * big, f.z), this.q, this.s);
      im.setMatrixAt(i, this.m);
      this.c.setRGB(1, 1, 1);
      for (const [bit, col] of TINT) if (f.status & bit) { this.c.copy(col); break; }
      if (f.flash > 0) this.c.setRGB(3, 3, 3);
      im.setColorAt(i, this.c);
      // crack colour: element, or gold while open
      const gc = exposed ? GLOW_EXPOSED : f.attune >= 0 ? ATTUNE_GLOW[f.attune] : GLOW_BASE;
      const k2 = exposed ? 0.8 + Math.sin(t * 14) * 0.35 : 1;
      this.glows[f.type].setXYZ(i, gc.r * k2, gc.g * k2, gc.b * k2);

      if (f.type === Foe.Bulwark && nShield < this.shields.instanceMatrix.count) {
        const want = f.flags & FL.Shield ? 1 : 0;
        f.shield = want ? Math.min(1, f.shield + dt * 2.5) : 0;
        if (f.shield > 0.01) {
          const brace = windup ? 0.15 : slam ? -0.5 : 0; // pulls the shield back, then shoves
          this.m2.compose(this.p.set(f.x, f.y, f.z), this.q2.setFromAxisAngle(THREE.Object3D.DEFAULT_UP, f.yaw), this.s.setScalar(f.shield * spawnS));
          this.m.makeTranslation(0, 0, -brace);
          this.m2.multiply(this.m);
          this.shields.setMatrixAt(nShield++, this.m2);
        }
      } else if (f.type === Foe.Skywing && nWing + 1 < this.wings.instanceMatrix.count) {
        const flap = exposed ? -0.6 + Math.sin(t * 5 + f.id) * 0.15 : slam ? 0.15 : Math.sin(t * (windup ? 22 : 11) + f.id) * 0.55;
        for (const side of [1, -1]) {
          this.e.set(0, 0, side * (flap + 0.3));
          this.q2.setFromEuler(this.e);
          this.m2.compose(this.p.set(side * 0.22, 0.05, 0.05), this.q2, this.s.set(side * pop * spawnS, pop * spawnS, pop * spawnS));
          this.m.compose(this.p.set(f.x, f.y + bob, f.z), this.q, this.s.setScalar(1)).multiply(this.m2);
          this.wings.setMatrixAt(nWing++, this.m);
        }
      } else if (f.type === Foe.Prism && f.mirror >= 0 && nMirror < this.mirrors.instanceMatrix.count) {
        const arming = (f.flags & FL.MirrorArm) !== 0;
        const sc = (arming ? 0.3 + Math.abs(Math.sin(t * 20)) * 0.5 : 1) * (f.flags & FL.Champion ? CHAMP_SCALE : 1);
        this.m.compose(this.p.set(f.x, f.y + bob, f.z), this.q2.setFromAxisAngle(THREE.Object3D.DEFAULT_UP, f.yaw), this.s.setScalar(sc * spawnS));
        this.mirrors.setMatrixAt(nMirror++, this.m);
        if (nLabel < this.labels.length) {
          const sp = this.labels[nLabel++];
          sp.material = this.labelMats[f.mirror] ?? this.labelMats[0];
          sp.position.set(f.x, f.y + 3.4 * (f.flags & FL.Champion ? CHAMP_SCALE : 1) + bob, f.z); sp.visible = true;
        }
      }
      if (windup && f.type === Foe.Brute && rings < 24) this.ring(rings++, f.x, f.y, f.z, FOES[Foe.Brute].range);
    }
    // tethers: pylon -> boss heart while shielded
    let nt = 0;
    if (bossSeen && bossSeen.flags & BFL.Charged) {
      const b = bossSeen;
      const hx = b.x + Math.sin(b.yaw) * 1.9, hz = b.z + Math.cos(b.yaw) * 1.9, hy = b.y + 5.2;
      for (const f of this.foes.values()) {
        if (f.type !== Foe.Pylon || nt >= 6) continue;
        const sx = f.x, sy = f.y + 4, sz = f.z;
        const len = Math.hypot(hx - sx, hy - sy, hz - sz);
        this.p.set(sx, sy, sz);
        this.m.lookAt(this.s.set(hx, hy, hz), this.p, THREE.Object3D.DEFAULT_UP); // z axis from pylon toward the heart
        this.q.setFromRotationMatrix(this.m);
        this.m.compose(this.p, this.q, this.s.set(1 + Math.sin(t * 30 + nt) * 0.4, 1, len));
        this.tethers.setMatrixAt(nt++, this.m);
      }
    }
    this.tethers.count = nt; this.tethers.instanceMatrix.needsUpdate = true;
    this.updateHazards(dt, t);

    for (const t2 of KINDS) {
      const im = this.meshes[t2];
      im.count = Math.min(counts[t2], im.instanceMatrix.count);
      im.instanceMatrix.needsUpdate = true;
      if (im.instanceColor) im.instanceColor.needsUpdate = true;
      this.glows[t2].needsUpdate = true;
    }
    for (const [im, n] of [[this.shields, nShield], [this.wings, nWing], [this.mirrors, nMirror]] as const) { im.count = n; im.instanceMatrix.needsUpdate = true; }
    for (let i = nLabel; i < this.labels.length; i++) this.labels[i].visible = false;
    for (let i = nElite; i < this.eliteIcons.length; i++) this.eliteIcons[i].visible = false;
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

  private updateHazards(dt: number, t: number): void {
    let nl = 0, nr = 0;
    for (const h of this.hz) {
      const was = h.t;
      h.t -= dt;
      if (was > 0 && h.t <= 0) this.erupt(h);
      if (h.t <= 0) continue;
      const k = 1 - h.t / h.max; // 0 -> 1 as it nears eruption
      const glow = 0.55 + k * k * 1.4 + (h.t < 0.2 ? Math.sin(t * 60) * 0.25 : 0);
      this.c.setRGB(glow, glow, glow);
      if (h.k === HZ.Tide) continue; // the flood level: drawn by the world, not as a telegraph
      if (h.k === HZ.Strike || h.k === HZ.Mortar) {
        if (nr >= 48) continue;
        this.m.compose(this.p.set(h.x, h.y + 0.07, h.z), this.q.identity(), this.s.set(h.w, 1, h.w));
        this.hzRings.setMatrixAt(nr, this.m); this.hzRings.setColorAt(nr, this.c);
        this.m.compose(this.p.set(h.x, h.y + 0.06, h.z), this.q.identity(), this.s.set(h.w * k, 1, h.w * k));
        this.c.multiplyScalar(0.35);
        this.hzFills.setMatrixAt(nr, this.m); this.hzFills.setColorAt(nr, this.c);
        nr++;
      } else {
        if (nl >= 64) continue;
        this.q.setFromAxisAngle(THREE.Object3D.DEFAULT_UP, Math.atan2(h.dx, h.dz));
        const w = h.k === HZ.Arc ? h.w * (0.4 + k * 0.6) : h.w * 2 * (0.5 + k * 0.5);
        this.m.compose(this.p.set(h.x, h.y + 0.08, h.z), this.q, this.s.set(w, 1, h.len));
        this.hzLines.setMatrixAt(nl, this.m); this.hzLines.setColorAt(nl, this.c);
        nl++;
      }
    }
    this.hz = this.hz.filter((h) => h.t > -0.1);
    for (const im of [this.hzLines, this.hzRings, this.hzFills]) { im.instanceMatrix.needsUpdate = true; if (im.instanceColor) im.instanceColor.needsUpdate = true; }
    this.hzLines.count = nl; this.hzRings.count = nr; this.hzFills.count = nr;
    // spikes: shoot up, hold, sink back
    let ns = 0;
    for (const sp of this.spikes) {
      sp.age += dt;
      if (ns >= 240) continue;
      const a = sp.age, up = a < 0.08 ? a / 0.08 : a < 0.5 ? 1 : Math.max(0, 1 - (a - 0.5) / 0.35);
      this.q.setFromEuler(new THREE.Euler(0.15, sp.yaw, 0.1));
      this.m.compose(this.p.set(sp.x, sp.y - (1 - up) * 1.8 * sp.s, sp.z), this.q, this.s.set(sp.s, sp.s * (0.6 + up * 0.4), sp.s));
      this.spikeMesh.setMatrixAt(ns++, this.m);
    }
    this.spikes = this.spikes.filter((sp) => sp.age < 0.9);
    this.spikeMesh.count = ns; this.spikeMesh.instanceMatrix.needsUpdate = true;
  }

  private erupt(h: { k: number; x: number; y: number; z: number; dx: number; dz: number; len: number; w: number }): void {
    if (h.k === HZ.Line) {
      for (let d = 0.5; d < h.len && this.spikes.length < 240; d += 1.1) {
        this.spikes.push({ x: h.x + h.dx * d + (Math.random() - 0.5) * 0.5, y: h.y, z: h.z + h.dz * d + (Math.random() - 0.5) * 0.5, s: 0.7 + Math.random() * 0.6, age: -d * 0.012, yaw: Math.random() * 6 });
      }
    }
    this.onHazard(h.k, h.x, h.y, h.z, h.x + h.dx * h.len, h.z + h.dz * h.len);
  }

  private ring(i: number, x: number, y: number, z: number, r: number): void {
    const pulse = 1 + Math.sin(performance.now() / 60) * 0.03;
    this.m.compose(this.p.set(x, y + 0.06, z), this.q.identity(), this.s.set(r * pulse, 1, r * pulse));
    this.rings.setMatrixAt(i, this.m);
  }

  /**
   * Hit targets for local attacks. `attune` = element it carries (-1 none); `exposed` = a weak spot is open
   * (broken shield, flipped shell, downed flier, mirror up against another move).
   */
  targets(): { id: number; type: Foe; x: number; y: number; z: number; r: number; h: number; attune: number; exposed: boolean; yaw: number; scale: number; critOpen: boolean }[] {
    const out = [];
    for (const f of this.foes.values()) {
      if (f.spawning) continue;
      const d = FOES[f.type], big = (f.flags & FL.Champion ? CHAMP_SCALE : 1) * ((f.flags >> ELITE_SHIFT) & 3 ? 1.12 : 1);
      const exposed = (f.flags & FL.Exposed) !== 0;
      // crit point open? Bulwark: its chest core only once the shield is broken. Shellback: its belly only on its back.
      // Prism: its gem is closed while the mirror is raised. Boss: its heart only once every plate is off.
      const critOpen = f.type === Foe.Bulwark || f.type === Foe.Shellback ? exposed
        : f.type === Foe.Prism ? (f.flags & (FL.MirrorArm | FL.Mirror)) === 0
          : f.type === Foe.Boss ? ((f.flags >> 8) & 7) === 0
            : f.type !== Foe.Pylon;
      out.push({ id: f.id, type: f.type, x: f.x, y: f.y, z: f.z, r: d.r * big, h: d.height * big, attune: f.attune, exposed, yaw: f.yaw, scale: big, critOpen });
    }
    return out;
  }

  /**
   * How a hit of element `el` from (fromX, fromZ) fares against foe `id`, as far as this player can tell:
   * weak = its element is beaten by yours, resist = same element, exposed = weak spot open,
   * blocked = a raised shield faces you and the hit is not heavy enough (see HEAVY).
   * For feedback only (skill meter, "WEAK" / "BLOCKED" labels); the host applies the real numbers.
   */
  advantage(id: number, el: El, fromX?: number, fromZ?: number): { weak: boolean; resist: boolean; exposed: boolean; shielded: boolean } {
    const f = this.foes.get(id);
    if (!f) return { weak: false, resist: false, exposed: false, shielded: false };
    const a = affinity(f.attune, el);
    let shielded = false;
    if (f.flags & FL.Shield && fromX !== undefined && fromZ !== undefined) {
      const dx = fromX - f.x, dz = fromZ - f.z, d = Math.hypot(dx, dz) || 1;
      shielded = (dx / d) * Math.sin(f.yaw) + (dz / d) * Math.cos(f.yaw) > 0.15;
    }
    return { weak: a.weak, resist: a.resist, exposed: (f.flags & FL.Exposed) !== 0, shielded };
  }
}
