import type { Aim, Combat, Input, MoveBody } from '../combat';
import { El, St } from '../elements';
import { type Kit, type KitRes, slamDmg, slamSize } from './kit';
import { ComboCds } from './combos';
import { WaterFx } from './water-fx';
import { cue } from './sfx';
import * as THREE from 'three/webgpu';

/**
 * WATER, "The Tide": flow and momentum. Keep moving, keep the rhythm, and the water keeps up.
 *  LMB       Water Whip: a thin fast bolt along your crosshair (60 m/s, no pierce). A 3-hit chain: hits 2 and 3 only pay
 *            if clicked 0.28-0.55 s after the last (hands glow). Hit 1 weak (12), hit 2 20, on-beat hit 3 is a heavy lash
 *            (48, soaks, knocks up). Early or late clicks restart at hit 1. Heads crit. Holding does nothing.
 *  RMB hold  Current: a water orb you steer with your aim; let go to crash it down. Direct contact crits on the head.
 *  Shift     Surf (hold): a wave rises under you. Speed carries over, carving costs a little, downhill and
 *            puddles add. Space hops off the crest (higher when faster); keep Shift held and the wave catches
 *            you again on the way down, a bit faster each time (surf chain). Surfing into enemies at speed hits them.
 *  C         Breaker: land as a wave; puddle and knockback.
 *  TIDE      The water you carry (0-100). Whips and the Current spend it; it refills fast standing in pools and
 *            puddles, slowly while surfing or on dry ground, and splashes back a little when whips hit (more if soaked).
 *            High tide (80+) whips hit 15% harder; dry whips (no tide) are thin and weak (60%).
 *  Q         Riptide: ride a huge fast wave for a few seconds, ploughing enemies ahead of you, then crash.
 * Evolutions: evo1 stream crash throws 3 bolts; evo2 surf leaves puddles; evo3 hopping off splashes a burst.
 *
 * Combos (combos.ts): Whirlpool (swing the held Current a full circle: it coils round you, drags, heals, bursts),
 * Tidal Surge (pause, exactly three whips in rhythm, wait for the swell, RMB: a riderless wave ploughs enemies),
 * Crashing Wave (hop off the surf, then the hop's first LMB while over water: dive down as a breaking wave).
 * SOAK (on-hit) is the host's soak status (slow, reactions); status.ts draws it dripping.
 * Transformers (mods.ts): water.spring_tide (the Current's crash leaves a healing spring),
 * water.undercurrent (sliding cuts a trench of water that soaks and shoves enemies),
 * water.undertow (the wide third whip drags enemies in), water.geyser (the Current's crash is a launching geyser),
 * water.maelstrom (Riptide ends in a whirlpool that drags enemies in), water.surf_volley (the wave throws bolts).
 * More tags: gey (geyser), mae (maelstrom).
 *
 * Visuals live in water-fx.ts. Network tags (c.send): cur (stream head ~15 Hz), cux (stream crash), wh (whip lash),
 * sf (surfer or riderless wave ~15 Hz), spl (splash), hit (small hit splash), crt (crashing wave trail), spr (spring).
 */
const TAU = Math.PI * 2;
/** Click rate multiplier (the click gap floor is below the beat window, so mashing falls out of rhythm); beat window in s. */
const CLICK_RATE = 1.25, BEAT_MIN = 0.28, BEAT_MAX = 0.55;
/**
 * Combos. Whirlpool: swing the held Current a full circle around you (WHIRL_TURN radians of sweep, within WHIRL_R).
 * Tidal Surge: after a pause, exactly three whips in rhythm (the third lashes wide), wait for the swell
 * (SURGE_OPEN after it), RMB before SURGE_CLOSE; any whip in between spoils it. A pause is PAUSE without whipping.
 * Crashing Wave: hop off the surf, then the first LMB of the hop while over water (pool or puddle), CRASH_H up.
 */
const CRASH_WINDOW = 1.2, CRASH_H = 1.2, SURGE_OPEN = 0.3, SURGE_CLOSE = 1.0, PAUSE = 0.8, WHIRL_TURN = Math.PI * 1.7, WHIRL_R = 11;
const WHIRL_T = 1.4, SURGE_SPEED = 17, SURGE_LEN = 18;
/** Tide: cost per whip, Current start / drain per second, refill per second in water / surfing / dry, refund per soaked hit. */
const TIDE_WHIP = 0.07, TIDE_CUR_MIN = 0.12, TIDE_CUR = 0.2, TIDE_WET = 0.45, TIDE_SURF = 0.12, TIDE_DRY = 0.05, TIDE_HIT = 0.012, TIDE_HIT_MAX = 0.03;
interface Surge { on: boolean; dmg: number; id: number; x: number; y: number; z: number; dx: number; dz: number; d: number; len: number; hit: Set<number>; sendT: number }
interface Spring { on: boolean; x: number; y: number; z: number; t: number; tick: number; mine: boolean }
export function waterKit(c: Combat, remote: boolean): Kit {
  let chain = 0, lastWhip = -9, clock = 0, beatCue = false;
  // ---- TIDE
  let tide = 1, drawT = 0, inWater = false;
  const res: KitRes = { v: 1, label: 'TIDE', state: 0, hand: 0 };
  const cds = new ComboCds();
  let stream: { id: number; x: number; y: number; z: number; vx: number; vy: number; vz: number; t: number; hitT: Map<number, number>; sendT: number } | null = null;
  let ultT = 0, ultTick = 0;
  const rideHit = new Map<number, number>();
  const fx = new WaterFx(c.scene, (x, z) => c.groundY(x, z));
  { const spl = fx.splash.bind(fx); fx.splash = (x, y, z, r, big = false) => { spl(x, y, z, r, big); c.vfx.juice.hit(El.Water, x, y, z, r * (big ? 1 : 0.75)); }; } // juice.ts
  // who I am on the wire, so teammates' copies can tell two water players apart
  const sid = 1 + Math.floor(Math.random() * 998);
  let whipSide = 1, surfSendT = 0;
  // the shared surf column and water orb projectiles are replaced by water-fx; hide those shared meshes
  // (TODO for vfx.ts owner: drop vfx.column/orb/water projMesh drawing and remove this)
  const hidden = new THREE.MeshBasicNodeMaterial({ visible: false });
  fx.hideColumns = () => {
    const cols = (c.vfx as unknown as { columns?: Map<string, { mesh: THREE.Mesh; foam: THREE.Mesh }> }).columns;
    if (cols) for (const col of cols.values()) if (col.mesh.material !== hidden) { col.mesh.material = hidden; col.foam.material = hidden; }
    // water bolts are drawn as slugs by water-fx; hide the shared orb mesh for water projectiles
    const pm = (c.vfx as unknown as { projMesh?: Record<number, THREE.Object3D> }).projMesh;
    if (pm?.[El.Water]) pm[El.Water].visible = false;
  };
  fx.projs = () => c.vfx.projs;
  const rnd = Math.random;
  const splash = (x: number, y: number, z: number, r: number, big = false) => { fx.splash(x, y, z, r, big); c.send('spl', [x, y, z, r, big ? 1 : 0]); };

  const handPoints = (aim: Aim, out: number[][]) => {
    // both palms, in world space, from where you stand and look
    const fx = aim.ax - aim.px, fz = aim.az - aim.pz, l = Math.hypot(fx, fz) || 1;
    const dx = fx / l, dz = fz / l, rx = -dz, rz = dx;
    out[0] = [aim.px + dx * 0.55 + rx * 0.4, aim.py + 1.15, aim.pz + dz * 0.55 + rz * 0.4, dx, dz];
    out[1] = [aim.px + dx * 0.55 - rx * 0.4, aim.py + 1.15, aim.pz + dz * 0.55 - rz * 0.4, dx, dz];
    return out;
  };
  const hands: number[][] = [[], []];

  /** Geyser: a column of water bursting straight up out of the ground. */
  const geyserFx = (x: number, y: number, z: number, r: number) => {
    fx.splash(x, y + 0.1, z, r, true);
    for (let i = 0; i < 46; i++) { const a = rnd() * TAU, d = rnd() * r * 0.45; fx.drops.add(x + Math.cos(a) * d, y + 0.2, z + Math.sin(a) * d, Math.cos(a) * 1.5, 11 + rnd() * 9, Math.sin(a) * 1.5, 1.1, 0.05 + rnd() * 0.06, 16); }
    for (let i = 0; i < 10; i++) fx.spray.add(x + (rnd() - 0.5) * r * 0.6, y + 0.3 + i * 0.7, z + (rnd() - 0.5) * r * 0.6, (rnd() - 0.5) * 1.2, 6 + rnd() * 4, (rnd() - 0.5) * 1.2, 0.8, 0.35 + rnd() * 0.25, 6, 1.5, 1.3);
  };
  /** Maelstrom: a whirlpool left where Riptide crashes; it drags enemies into its eye. */
  const maels = [0, 1].map(() => ({ on: false, mine: false, x: 0, y: 0, z: 0, t: 0, tick: 0 }));
  const startMael = (x: number, y: number, z: number, mine: boolean) => {
    const m = maels.find((q) => !q.on) ?? maels[0];
    m.on = true; m.mine = mine; m.x = x; m.y = y; m.z = z; m.t = 4; m.tick = 0;
    fx.splash(x, y + 0.1, z, 4, true);
  };
  const tickMaels = (dt: number) => {
    for (const m of maels) {
      if (!m.on) continue;
      m.t -= dt;
      if (m.t <= 0) { m.on = false; fx.splash(m.x, m.y + 0.1, m.z, 3); continue; }
      // spray spiralling inward, foam rings turning
      for (let i = 0; i < 3; i++) { const a = rnd() * TAU, d = 1.5 + rnd() * 5.5; fx.spray.add(m.x + Math.cos(a) * d, m.y + 0.15, m.z + Math.sin(a) * d, -Math.sin(a) * 6 - Math.cos(a) * 2, 0.5, Math.cos(a) * 6 - Math.sin(a) * 2, 0.6, 0.25 + rnd() * 0.15, 1, 1.5, 1.2); }
      if (rnd() < dt * 5) fx.decals.add(m.x, m.y, m.z, 3 + rnd() * 4, 1.2, 0, rnd() * 6, 1);
      if (!m.mine || (m.tick -= dt) > 0) continue;
      m.tick = 0.3;
      for (const o of c.foes.targets()) {
        const dx = o.x - m.x, dz = o.z - m.z, d = Math.hypot(dx, dz) || 1;
        if (d > 8 || Math.abs(o.y - m.y) > 3) continue;
        c.dealt(o.id, 6, d > 1.5 ? 6 : 0, o.x + (dx / d) * 2, o.z + (dz / d) * 2, o.x, o.y + o.h, o.z);
      }
    }
  };
  /** Surf Volley: aim of the bolt the wave throws. */
  const volleyAim: Aim = { hx: 0, hy: 0, hz: 0, ax: 0, ay: 0, az: 0, px: 0, py: 0, pz: 0 };
  let volleyT = 0;

  const crash = () => {
    const s = stream;
    if (!s) return;
    stream = null;
    c.techCd = c.techCooldown();
    const power = 0.7 + Math.min(1, s.t / 1.5) * 0.6;
    const r = c.info.tech.radius * power * c.stats.size;
    fx.streamEnd(s.id, power);
    c.send('cux', [s.id, s.x, s.y, s.z, power]);
    c.area(s.x, s.z, r, c.info.tech.dmg * power, 8, s.y, 4 * power);
    c.zone('water', s.x, s.z, 1 + power * 0.5, 3.5);
    c.vfx.shake = Math.max(c.vfx.shake, 0.1 * power);
    if (c.hasMod('water.spring_tide')) {
      const g = c.groundY(s.x, s.z);
      if (g > -50) { startSpring(s.x, g, s.z, true); c.send('spr', [s.x, g, s.z]); c.zone('water', s.x, s.z, 3.2 * c.stats.size, 5, g); }
    }
    if (c.hasMod('water.geyser')) {
      const g = c.groundY(s.x, s.z);
      if (g > -50) {
        geyserFx(s.x, g, s.z, r);
        c.send('gey', [s.x, g, s.z, r]);
        c.area(s.x, s.z, r * 1.1, 16, 0, g, 12);
        c.zone('water', s.x, s.z, r, 4, g);
      }
    }
    if (c.stats.evo1) {
      for (let i = 0; i < 3; i++) {
        const a = (i / 3) * Math.PI * 2 + Math.random();
        c.vfx.addProj({ el: El.Water, x: s.x, y: s.y + 0.3, z: s.z, vx: Math.cos(a) * 16, vy: 3, vz: Math.sin(a) * 16, life: 0.8, dmg: 14, r: 0.3, splash: 1.6, pierce: false, mine: true, scale: 1, grav: 8, knock: 3, up: 0 });
      }
    }
  };

  /** Water Whip: a precise aimed lash. Chain of three; hits 2 and 3 only pay when clicked inside the beat window. */
  const whip = (aim: Aim) => {
    const gap = clock - lastWhip;
    lastWhip = clock;
    const onBeat = chain > 0 && gap >= BEAT_MIN && gap <= BEAT_MAX;
    const wasPause = gap >= PAUSE;
    chain = onBeat ? chain + 1 : 1;
    if (chain > 3) chain = 1;
    // Tidal Surge needs a pause, then exactly three on-beat lashes
    rhythmN = wasPause ? 1 : onBeat && rhythmN > 0 ? rhythmN + 1 : 0;
    const heavy = chain === 3;
    if (heavy && rhythmN === 3) { wideAt = clock; surgeCue = false; } else wideAt = -9;
    // tide: a lash spends some; with none left it is a thin, weak trickle
    const dry = tide < TIDE_WHIP;
    if (!dry) tide -= TIDE_WHIP;
    const base = c.info.basic.dmg * (dry ? 0.6 : tide >= 0.8 ? 1.15 : 1);
    const dmg = base * (chain === 1 ? 0.8 : chain === 2 ? 1.35 : 3.2);
    whipSide = -whipSide;
    fx.whip(aim.hx, aim.hy, aim.hz, aim.ax, aim.ay, aim.az, whipSide, false);
    c.send('wh', [aim.hx, aim.hy, aim.hz, aim.ax, aim.ay, aim.az, whipSide, 0]);
    if (heavy && c.hasMod('water.undertow')) {
      // Undertow: the heavy lash hooks everyone in front of you (14 m, a wide cone) and hauls them in
      let fx0 = aim.ax - aim.px, fz0 = aim.az - aim.pz; const fl = Math.hypot(fx0, fz0) || 1; fx0 /= fl; fz0 /= fl;
      for (const o of c.foes.targets()) {
        const dx = o.x - aim.px, dz = o.z - aim.pz, d = Math.hypot(dx, dz) || 1;
        if (d > 14 || d < 1.8 || (dx * fx0 + dz * fz0) / d < 0.75 || Math.abs(o.y - aim.py) > 4) continue;
        c.dealt(o.id, dmg * 0.5, 10, o.x + (dx / d) * 2, o.z + (dz / d) * 2, o.x, o.y + o.h, o.z);
        for (let i = 0; i < 6; i++) { const k = i / 6; fx.drops.add(o.x - dx * k, o.y + 1, o.z - dz * k, -dx / d * 6, 1, -dz / d * 6, 0.4, 0.05, 8); }
      }
      c.vfx.shake = Math.max(c.vfx.shake, 0.1);
    }
    // one thin fast bolt along the crosshair: no spread, no pierce
    c.shoot(aim, { scale: heavy ? 1.5 : dry ? 0.7 : 1, radius: heavy ? 0.28 : 0.18, dmg, pierce: false, knock: dry ? 1 : heavy ? 9 : 2, up: heavy ? 5 : 0, crit: chain === 1 ? 0.6 : chain === 2 ? 1 : 1.6 });
    if (heavy) {
      c.vfx.shake = Math.max(c.vfx.shake, 0.12);
      for (let i = 0; i < 12; i++) fx.drops.add(aim.hx, aim.hy, aim.hz, (aim.ax - aim.hx) * 0.5 + (rnd() - 0.5) * 4, 1 + rnd() * 2.5, (aim.az - aim.hz) * 0.5 + (rnd() - 0.5) * 4, 0.45, 0.04 + rnd() * 0.04, 12);
    } else if (onBeat) for (let i = 0; i < 6; i++) fx.drops.add(aim.hx, aim.hy, aim.hz, (rnd() - 0.5) * 3, 1 + rnd() * 2, (rnd() - 0.5) * 3, 0.4, 0.03 + rnd() * 0.03, 12);
  };

  const tickStream = (dt: number, aim: Aim, held: boolean) => {
    const s = stream;
    if (!s) return;
    s.t += dt;
    // Whirlpool: the head of the stream circles you instead of following the crosshair
    if (whirlT > 0) { tickWhirl(dt, s, aim); return; }
    // a soft spring toward the crosshair: it bends and swings instead of snapping
    const kx = aim.ax - s.x, ky = aim.ay + 0.3 - s.y, kz = aim.az - s.z;
    s.vx += (kx * 55 - s.vx * 11) * dt; s.vy += (ky * 55 - s.vy * 11) * dt; s.vz += (kz * 55 - s.vz * 11) * dt;
    const sp = Math.hypot(s.vx, s.vy, s.vz), max = 26;
    if (sp > max) { s.vx *= max / sp; s.vy *= max / sp; s.vz *= max / sp; }
    const px0 = s.x, py0 = s.y, pz0 = s.z;
    s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt;
    const r = 0.42 + Math.min(0.3, s.t * 0.15);
    const gy = c.groundY(s.x, s.z);
    if (s.y < gy + r) s.y = gy + r;
    for (const e of c.foes.targets()) {
      if ((e.x - s.x) ** 2 + (e.z - s.z) ** 2 < (e.r + r + 0.2) ** 2 && s.y > e.y - 0.4 && s.y < e.y + e.h + 0.6) {
        const last = s.hitT.get(e.id) ?? -1;
        if (s.t - last > 0.35) { s.hitT.set(e.id, s.t); const ht = c.sweepHit(e, px0, py0, pz0, s.x, s.y, s.z, r, r, r * 0.5); c.dealt(e.id, ht?.crit ? 14 : 10, 4, s.x - s.vx * 0.1, s.z - s.vz * 0.1, e.x, e.y + e.h, e.z, 0, c.critFrom(e, ht, 1.5)); }
      }
    }
    // a twisting rope of water from your palm to the head of the stream
    fx.stream(s.id, aim.hx, aim.hy, aim.hz, s.x, s.y, s.z, r, true);
    c.charge = Math.min(1, s.t / 1.5);
    s.sendT -= dt;
    if (s.sendT <= 0) { s.sendT = 0.066; c.send('cur', [s.id, aim.hx, aim.hy, aim.hz, s.x, s.y, s.z, r]); }
    // the stream runs on your tide: when it runs dry it crashes
    tide = Math.max(0, tide - dt * TIDE_CUR);
    if (!held || s.t > 3.5 || tide <= 0) crash();
  };

  // water pouring from your palms down into the wave while you surf
  const surfFx = (aim: Aim) => {
    const b = c.body;
    handPoints(aim, hands);
    for (const h of hands) {
      if (Math.random() < 0.5) fx.drops.add(h[0], h[1] - 0.15, h[2], b.vel.x * 0.85 + (Math.random() - 0.5) * 1.2, -3 - Math.random() * 3, b.vel.z * 0.85 + (Math.random() - 0.5) * 1.2, 0.3, 0.035 + Math.random() * 0.04, 10);
    }
  };

  // surfing into enemies at speed slams them aside
  const rideHits = (r: number, minSpd: number, dmg: number, up: number) => {
    const b = c.body;
    if (b.surfSpd < minSpd) return;
    for (const e of c.foes.targets()) {
      if ((e.x - b.pos.x) ** 2 + (e.z - b.pos.z) ** 2 > (e.r + r) ** 2 || Math.abs(e.y - (b.pos.y - 1.2)) > 2.5) continue;
      const last = rideHit.get(e.id) ?? -9;
      if (clock - last < 0.5) continue;
      rideHit.set(e.id, clock);
      c.dealt(e.id, dmg, 10, b.pos.x - b.vel.x * 0.2, b.pos.z - b.vel.z * 0.2, e.x, e.y + e.h, e.z, up);
    }
  };

  // ---------------------------------------------------------------- Combos
  const pl = c.body as MoveBody & { sliding?: number };
  let beatGlow = false, rhythmN = 0, surgeCue = false, whirlSweep = 0, whirlLast = 0, whirlHalf = false, hopPresses = 0, crashCue = false, cueGlow = 0;
  /** A combo window opened: water gathers and swirls in both palms, and a ping. */
  const handCue = (aim: Aim) => {
    handPoints(aim, hands);
    for (const h of hands) for (let i = 0; i < 7; i++) { const a = rnd() * TAU; fx.drops.add(h[0] + Math.cos(a) * 0.25, h[1], h[2] + Math.sin(a) * 0.25, -Math.sin(a) * 2.5, 1.5 + rnd(), Math.cos(a) * 2.5, 0.35, 0.04 + rnd() * 0.03, 6); }
    cue(990);
    cueGlow = 0.35;
  };
  let hopAt = -9, wideAt = -9, crashing = false, crashT = 0, crashSend = 0, whirlT = 0, whirlA = 0, whirlTick = 0, ucT = 0;
  const ucHit = new Map<number, number>();

  /** Crashing Wave: water gathers around you as you dive, then you hit the ground as a breaking wave. */
  const crashTrail = (x: number, y: number, z: number) => {
    for (let i = 0; i < 3; i++) { const a = rnd() * TAU; fx.drops.add(x + Math.cos(a) * 0.7, y + 0.6 + rnd() * 1.2, z + Math.sin(a) * 0.7, -Math.sin(a) * 4, 6 + rnd() * 4, Math.cos(a) * 4, 0.35, 0.05 + rnd() * 0.04, 8); }
    if (rnd() < 0.5) fx.spray.add(x, y + 1.2, z, 0, 4, 0, 0.35, 0.3, 0, 3, 1.4);
  };
  const startCrash = () => {
    const b = c.body;
    crashing = true; crashT = 0; crashSend = 0;
    cds.start('water.crashing_wave');
    b.impulse(b.vel.x * 0.5, -26, b.vel.z * 0.5, true);
    c.io.cast('ult');
  };
  const tickCrash = (dt: number) => {
    if (!crashing) return;
    const b = c.body;
    crashT += dt;
    if (b.vel.y > -26) b.vel.y = -26;
    crashTrail(b.pos.x, b.pos.y, b.pos.z);
    if ((crashSend -= dt) <= 0) { crashSend = 0.05; c.send('crt', [b.pos.x, b.pos.y, b.pos.z]); }
    if (!(b.grounded || b.riding || crashT > 1.5)) return;
    crashing = false;
    const g = c.groundY(b.pos.x, b.pos.z), y = g > -50 ? g : b.pos.y, r = 6 * c.stats.size;
    splash(b.pos.x, y + 0.2, b.pos.z, r, true);
    splash(b.pos.x, y + 0.2, b.pos.z, r * 0.5, true);
    // the wave you came down on rolls on ahead of you
    const look = b.look(v3), hl = Math.hypot(look.x, look.z) || 1;
    startSurge(b.pos.x + (look.x / hl) * 1.5, y, b.pos.z + (look.z / hl) * 1.5, look.x / hl, look.z / hl, 10, 28);
    c.area(b.pos.x, b.pos.z, r, 45, 12, y, 7);
    c.zone('water', b.pos.x, b.pos.z, r * 0.65, 5, y);
    c.vfx.shake = Math.max(c.vfx.shake, 0.45);
    c.combo('water.crashing_wave');
  };

  /** Tidal Surge: a wave with nobody on it rolls out along the ground and ploughs what it meets. */
  const surges: Surge[] = [0, 1].map(() => ({ on: false, dmg: 44, id: 0, x: 0, y: 0, z: 0, dx: 0, dz: 1, d: 0, len: 0, hit: new Set<number>(), sendT: 0 }));
  const v3 = new THREE.Vector3();
  function startSurge(x: number, y: number, z: number, dx: number, dz: number, len: number, dmg = 44): void {
    const w = surges.find((q) => !q.on) ?? surges[0];
    w.on = true; w.dmg = dmg; w.id = 1000 + ((Math.random() * 8000) | 0); w.x = x; w.y = y; w.z = z; w.dx = dx; w.dz = dz; w.d = 0; w.len = len; w.hit.clear(); w.sendT = 0;
  }
  const tickSurges = (dt: number) => {
    for (const w of surges) {
      if (!w.on) continue;
      const prev = w.d;
      w.d = Math.min(w.len, w.d + SURGE_SPEED * dt);
      const px = w.x + w.dx * w.d, pz = w.z + w.dz * w.d, g = c.groundY(px, pz);
      if (g < -50 || w.d >= w.len) {
        w.on = false;
        const ex = w.x + w.dx * prev, ez = w.z + w.dz * prev, eg = c.groundY(ex, ez);
        splash(ex, (eg > -50 ? eg : w.y) + 0.2, ez, 3.6, true);
        c.zone('water', ex, ez, 2.6, 4, eg > -50 ? eg : w.y);
        continue;
      }
      w.y += (g - w.y) * Math.min(1, dt * 10);
      const h = 2.1 * Math.min(1, w.d / 2.5 + 0.4);
      fx.ride(w.id, px, w.y + h, pz, w.dx, w.dz, SURGE_SPEED, true, 0, true);
      surgeFront(px, w.y, pz, w.dx, w.dz, h, dt);
      if ((w.sendT -= dt) <= 0) { w.sendT = 0.066; c.send('sf', [w.id, px, w.y + h, pz, w.dx * SURGE_SPEED, w.dz * SURGE_SPEED, SURGE_SPEED, 1, 0]); }
      for (const o of c.inLine(w.x + w.dx * Math.max(0, prev - 1), w.z + w.dz * Math.max(0, prev - 1), px + w.dx, pz + w.dz, 5 * c.stats.size)) {
        if (w.hit.has(o.id) || Math.abs(o.y - w.y) > 3) continue;
        w.hit.add(o.id);
        c.dealt(o.id, w.dmg, 14, o.x - w.dx * 3, o.z - w.dz * 3, o.x, o.y + o.h, o.z, 5);
        fx.hit(o.x, o.y + o.h * 0.6, o.z, w.dx, w.dz, 1.4);
      }
    }
  };
  /** The breaking front of a riderless wave: spray thrown off the lip all along its width, foam left behind. */
  const surgeFront = (x: number, y: number, z: number, dx: number, dz: number, h: number, dt: number) => {
    const n = Math.round(dt * 160 + rnd());
    for (let i = 0; i < n; i++) {
      const sd = (rnd() - 0.5) * 5;
      fx.drops.add(x - dz * sd + dx * 0.6, y + h * (0.7 + rnd() * 0.4), z + dx * sd + dz * 0.6, dx * (SURGE_SPEED + 3) + (rnd() - 0.5) * 3, 2 + rnd() * 4, dz * (SURGE_SPEED + 3) + (rnd() - 0.5) * 3, 0.45, 0.05 + rnd() * 0.05, 12);
    }
    if (rnd() < dt * 30) { const sd = (rnd() - 0.5) * 5; fx.spray.add(x - dz * sd + dx * 0.5, y + h * 0.9, z + dx * sd + dz * 0.5, dx * SURGE_SPEED, 1 + rnd(), dz * SURGE_SPEED, 0.4, 0.35 + rnd() * 0.2, 0, 2.5, 1.6); }
    if (rnd() < dt * 14) fx.decals.add(x - dx * 1.5, y, z - dz * 1.5, 1.6, 2.2, 0, Math.atan2(dx, dz), 2.2);
  };
  const tidalSurge = (aim: Aim) => {
    const b = c.body, dx = aim.ax - aim.px, dz = aim.az - aim.pz, l = Math.hypot(dx, dz) || 1;
    const g = c.groundY(b.pos.x, b.pos.z);
    startSurge(b.pos.x + (dx / l) * 1.2, g > -50 ? g : b.pos.y, b.pos.z + (dz / l) * 1.2, dx / l, dz / l, SURGE_LEN * c.stats.size);
    splash(b.pos.x + (dx / l) * 1.5, (g > -50 ? g : b.pos.y) + 0.2, b.pos.z + (dz / l) * 1.5, 2.2, true);
    c.io.cast('ult');
    c.vfx.shake = Math.max(c.vfx.shake, 0.2);
    cds.start('water.tidal_surge');
    c.combo('water.tidal_surge');
  };

  /** Whirlpool: the stream wraps around you; foes near it are dragged in, soaked, and feed you; then it bursts. */
  const startWhirl = () => {
    whirlT = WHIRL_T; whirlTick = 0;
    const b = c.body;
    whirlA = stream ? Math.atan2(stream.z - b.pos.z, stream.x - b.pos.x) : 0;
    c.io.cast('ult');
    cds.start('water.whirlpool');
    c.combo('water.whirlpool');
  };
  function tickWhirl(dt: number, s: NonNullable<typeof stream>, aim: Aim): void {
    const b = c.body, px = b.pos.x, pz = b.pos.z, g = c.groundY(px, pz), gy = g > -50 ? g : b.pos.y;
    whirlT -= dt;
    whirlA += dt * 8.5;
    const R = 3 * c.stats.size;
    s.x = px + Math.cos(whirlA) * R; s.z = pz + Math.sin(whirlA) * R; s.y = gy + 1 + Math.sin(whirlA * 2) * 0.25;
    fx.stream(s.id, aim.hx, aim.hy, aim.hz, s.x, s.y, s.z, 0.6, true);
    s.sendT -= dt;
    if (s.sendT <= 0) { s.sendT = 0.066; c.send('cur', [s.id, aim.hx, aim.hy, aim.hz, s.x, s.y, s.z, 0.6]); }
    // water flung off the spinning head, and a foam ring on the ground
    const tx = -Math.sin(whirlA), tz = Math.cos(whirlA);
    for (let i = 0; i < 3; i++) fx.drops.add(s.x, s.y, s.z, tx * 9 + (rnd() - 0.5) * 2, 1 + rnd() * 2, tz * 9 + (rnd() - 0.5) * 2, 0.5, 0.04 + rnd() * 0.04, 12);
    if (rnd() < dt * 25) fx.spray.add(s.x, gy + 0.2, s.z, tx * 4, 0.6, tz * 4, 0.5, 0.3, 0, 2.5, 1.4);
    if (rnd() < dt * 6) fx.decals.add(px, gy, pz, R * 1.2, 0.8, 1);
    c.charge = whirlT / WHIRL_T;
    if ((whirlTick -= dt) <= 0) {
      whirlTick = 0.25;
      let n = 0;
      for (const o of c.foes.targets()) {
        const dx = o.x - px, dz = o.z - pz, d = Math.hypot(dx, dz) || 1;
        if (d > 6 * c.stats.size || Math.abs(o.y - gy) > 3) continue;
        // pull: knock away from a point on the far side of the foe
        c.dealt(o.id, 6, d > 2.5 ? 5 : 0, o.x + (dx / d) * 2, o.z + (dz / d) * 2, o.x, o.y + o.h, o.z);
        n++;
      }
      if (n) c.io.heal(px, pz, 1.5, 1.5 * n);
    }
    if (whirlT > 0) return;
    // the whirl bursts outward
    whirlT = 0;
    stream = null;
    c.techCd = c.techCooldown();
    fx.streamEnd(s.id, 1.2);
    c.send('cux', [s.id, s.x, s.y, s.z, 1.2]);
    splash(px, gy + 0.2, pz, 4.5 * c.stats.size, true);
    c.area(px, pz, 5 * c.stats.size, 35, 12, gy, 6);
    c.zone('water', px, pz, 3, 4, gy);
    c.vfx.shake = Math.max(c.vfx.shake, 0.3);
  }

  /** Spring Tide: a spring wells up where the Current crashed and heals whoever stands in it. */
  const springs: Spring[] = [0, 1].map(() => ({ on: false, x: 0, y: 0, z: 0, t: 0, tick: 0, mine: false }));
  function startSpring(x: number, y: number, z: number, mine: boolean): void {
    const sp = springs.find((q) => !q.on) ?? springs[0];
    sp.on = true; sp.x = x; sp.y = y; sp.z = z; sp.t = 5; sp.tick = 0; sp.mine = mine;
    fx.splash(x, y + 0.1, z, 2.4, true);
  }
  const tickSprings = (dt: number) => {
    for (const sp of springs) {
      if (!sp.on) continue;
      sp.t -= dt;
      if (sp.t <= 0) { sp.on = false; continue; }
      // a fountain bubbling up, rings of foam spreading
      const n = Math.round(dt * 70 + rnd());
      for (let i = 0; i < n; i++) fx.drops.add(sp.x + (rnd() - 0.5) * 0.5, sp.y + 0.2, sp.z + (rnd() - 0.5) * 0.5, (rnd() - 0.5) * 3, 6 + rnd() * 4, (rnd() - 0.5) * 3, 0.8, 0.05 + rnd() * 0.05, 12);
      if (rnd() < dt * 12) fx.spray.add(sp.x, sp.y + 0.3, sp.z, (rnd() - 0.5), 4 + rnd() * 2, (rnd() - 0.5), 0.6, 0.35 + rnd() * 0.2, 2, 2, 1.5);
      if (rnd() < dt * 2.5) { fx.decals.add(sp.x, sp.y, sp.z, 3.2, 1.2, 1); fx.crowns.add(sp.x, sp.y, sp.z, 0.5, 1.1, 0.6); }
      if (sp.mine && (sp.tick -= dt) <= 0) { sp.tick = 0.5; c.io.heal(sp.x, sp.z, 3.2 * c.stats.size, 2); }
    }
  };

  /** Undercurrent: the slide cuts a trench of water; enemies it passes are knocked aside and soaked. */
  const tickUndercurrent = (dt: number) => {
    const b = c.body;
    if ((ucT -= dt) > 0) return;
    ucT = 0.12;
    c.zone('water', b.pos.x, b.pos.z, 1.3, 4);
    const sp = Math.hypot(b.vel.x, b.vel.z) || 1, ux = b.vel.x / sp, uz = b.vel.z / sp;
    for (const sd of [-1, 1]) for (let i = 0; i < 4; i++) fx.drops.add(b.pos.x - uz * sd * 0.5, b.pos.y + 0.15, b.pos.z + ux * sd * 0.5, -uz * sd * (3 + rnd() * 3) - ux * 2, 2 + rnd() * 3, ux * sd * (3 + rnd() * 3) - uz * 2, 0.5, 0.04 + rnd() * 0.04, 12);
    fx.decals.add(b.pos.x, b.pos.y, b.pos.z, 0.9, 2.5, 0, Math.atan2(ux, uz), 1.8);
    c.send('hit', [b.pos.x, b.pos.y + 0.2, b.pos.z, -uz, ux, 1]);
    for (const o of c.foes.targets()) {
      if ((o.x - b.pos.x) ** 2 + (o.z - b.pos.z) ** 2 > (1.8 + o.r) ** 2 || Math.abs(o.y - b.pos.y) > 2) continue;
      if (clock - (ucHit.get(o.id) ?? -9) < 0.8) continue;
      ucHit.set(o.id, clock);
      c.dealt(o.id, 14, 7, b.pos.x, b.pos.z, o.x, o.y + o.h, o.z, 2);
    }
  };

  /** Standing in water with room for more: it climbs your legs and gathers in your palms. */
  const drawUp = (dt: number, aim: Aim) => {
    if ((drawT -= dt) > 0) return;
    drawT = 0.05;
    const b = c.body;
    handPoints(aim, hands);
    for (const h of hands) {
      const a = rnd() * TAU, d = 0.5 + rnd() * 0.4, sx = b.pos.x + Math.cos(a) * d, sz = b.pos.z + Math.sin(a) * d;
      const k = 1 / 0.45; // reach the palm in ~0.45 s (gravity 6 below keeps it arcing)
      fx.drops.add(sx, b.pos.y + 0.05, sz, (h[0] - sx) * k, (h[1] - b.pos.y) * k + 1.35, (h[2] - sz) * k, 0.45, 0.06 + rnd() * 0.05, 6);
    }
    if (rnd() < 0.3) fx.decals.add(b.pos.x, b.pos.y, b.pos.z, 1.1, 0.6, 1);
  };

  return {
    resource() {
      res.v = tide; res.label = inWater && tide < 1 ? 'TIDE +' : 'TIDE';
      res.state = tide < TIDE_WHIP ? 2 : tide >= 0.8 ? 1 : 0;
      res.hand = cueGlow > 0 || beatGlow ? 1 : 0;
      return res;
    },
    regenMul: () => (c.wet(c.body.pos.x, c.body.pos.z) ? 2 : 1),
    meterBusy: () => c.body.riding,

    update(dt, inp: Input) {
      if (remote) return;
      clock += dt;
      cds.tick(dt);
      const aim = inp.aim, b = c.body;
      // tide refills: fast standing in water (pools, puddles), slower surfing, slowest on dry ground
      const gNow = c.groundY(b.pos.x, b.pos.z);
      inWater = (b.pos.y - gNow < 1.6 || b.riding) && (c.wet(b.pos.x, b.pos.z) || c.zoneAt(b.pos.x, b.pos.z, ['water']) !== null);
      tide = Math.min(1, tide + dt * (inWater ? TIDE_WET : b.riding ? TIDE_SURF : TIDE_DRY));
      if (inWater && tide < 1) drawUp(dt, aim);
      // combo: hop off the surf, then LMB over water = Crashing Wave. Only the first LMB of the hop counts.
      if (b.hopped && hopAt !== clock) { hopAt = clock; hopPresses = 0; crashCue = false; }
      const inHop = !b.grounded && !b.riding && clock - hopAt < CRASH_WINDOW;
      const gHop = c.groundY(b.pos.x, b.pos.z);
      const overWater = inHop && gHop > -50 && b.pos.y - gHop >= CRASH_H && (c.wet(b.pos.x, b.pos.z) || c.zoneAt(b.pos.x, b.pos.z, ['water']) !== null);
      if (overWater && hopPresses === 0 && !crashCue && !crashing && cds.ok(c, 'water.crashing_wave')) { crashCue = true; handCue(aim); }
      // LMB: Water Whip (click only: holding does nothing, the rhythm is the skill)
      if (inp.fireDown && inHop) hopPresses++;
      if (inp.fireDown && overWater && hopPresses === 1 && !crashing && cds.ok(c, 'water.crashing_wave')) { startCrash(); c.verb('basic'); }
      else if (inp.fireDown && !crashing && c.useFire(CLICK_RATE)) { whip(aim); c.verb('basic'); }
      // beat window cue: the hands glow while the next lash would be on beat
      const sinceW = clock - lastWhip, inBeat = chain > 0 && chain < 3 && sinceW >= BEAT_MIN && sinceW <= BEAT_MAX;
      if (inBeat && !beatCue) { beatCue = true; handPoints(aim, hands); for (const h of hands) for (let i = 0; i < 4; i++) { const a = rnd() * TAU; fx.drops.add(h[0] + Math.cos(a) * 0.2, h[1], h[2] + Math.sin(a) * 0.2, -Math.sin(a) * 2, 1.2 + rnd(), Math.cos(a) * 2, 0.3, 0.03 + rnd() * 0.02, 6); } }
      if (!inBeat) beatCue = false;
      beatGlow = inBeat;
      tickCrash(dt);
      // combo: three whips in rhythm, wait for the swell, RMB = Tidal Surge (instead of the Current)
      if (inp.fireDown && wideAt !== clock) wideAt = -9; // another press spoils the swell
      const swell = clock - wideAt >= SURGE_OPEN && clock - wideAt <= SURGE_CLOSE && cds.ok(c, 'water.tidal_surge');
      if (swell && !surgeCue) { surgeCue = true; handCue(aim); }
      cueGlow = Math.max(0, cueGlow - dt);
      if (inp.techDown && !stream && c.techCd <= 0 && swell && c.useTech()) { wideAt = -9; tidalSurge(aim); c.verb('tech'); }
      // RMB: Current (hold to steer); it needs some tide to start
      else if (inp.techDown && !stream && c.techCd <= 0 && tide < TIDE_CUR_MIN) { splash(aim.hx, aim.hy - 0.2, aim.hz, 0.5); }
      else if (inp.techDown && !stream && c.techCd <= 0) {
        c.verb('tech');
        stream = { id: 1 + ((Math.random() * 9998) | 0), x: aim.hx, y: aim.hy, z: aim.hz, vx: 0, vy: 0, vz: 0, t: 0, hitT: new Map(), sendT: 0 };
        const dx = aim.ax - aim.hx, dy = aim.ay - aim.hy, dz = aim.az - aim.hz, l = Math.hypot(dx, dy, dz) || 1;
        stream.vx = (dx / l) * 18; stream.vy = (dy / l) * 18; stream.vz = (dz / l) * 18;
        c.io.cast('tech');
      }
      // combo: swing the held Current a full circle around you = Whirlpool
      if (stream && whirlT <= 0) {
        const a = Math.atan2(stream.z - b.pos.z, stream.x - b.pos.x), near = (stream.x - b.pos.x) ** 2 + (stream.z - b.pos.z) ** 2 < WHIRL_R * WHIRL_R;
        if (stream.t < dt * 1.5) { whirlSweep = 0; whirlHalf = false; }
        else if (near) { let da = a - whirlLast; da = Math.atan2(Math.sin(da), Math.cos(da)); whirlSweep += da; }
        whirlLast = a;
        if (!whirlHalf && Math.abs(whirlSweep) > Math.PI && cds.ok(c, 'water.whirlpool')) { whirlHalf = true; handCue(aim); }
        if (Math.abs(whirlSweep) >= WHIRL_TURN && cds.ok(c, 'water.whirlpool')) { whirlSweep = 0; startWhirl(); c.verb('move'); }
      }
      tickStream(dt, aim, inp.tech);
      if (!stream) c.charge = 0;
      tickSurges(dt);
      tickSprings(dt);
      tickMaels(dt);
      if (c.hasMod('water.undercurrent') && (pl.sliding ?? 0) > 0 && b.grounded) tickUndercurrent(dt);

      // Shift: Surf. Riptide (ultimate) rides for you.
      const wantRide = ultT > 0 || (inp.move && whirlT <= 0 && !crashing && c.charges > (b.riding ? 0 : 0.35));
      if (wantRide && b.ride(ultT > 0 ? 1 : 0)) {
        if (!b.riding) { c.io.cast('move'); splash(b.pos.x, b.pos.y - 0.3, b.pos.z, 1.3); if (ultT <= 0) c.verb('move'); }
        const wet = c.wet(b.pos.x, b.pos.z);
        if (ultT <= 0) c.charges = wet ? Math.min(c.maxCharges, c.charges + dt * 0.5) : Math.max(0, c.charges - dt * 0.85);
        if (wet) b.surfSpd = Math.min(25, b.surfSpd + dt * 9);
        fx.ride(sid, b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.z, b.surfSpd, ultT > 0, b.carve, true);
        surfSendT -= dt;
        if (surfSendT <= 0) { surfSendT = 0.066; c.send('sf', [sid, b.pos.x, b.pos.y, b.pos.z, b.vel.x, b.vel.z, b.surfSpd, ultT > 0 ? 1 : 0, b.carve]); }
        surfFx(aim);
        rideHits(ultT > 0 ? 3.2 : 1.4, ultT > 0 ? 0 : 14, ultT > 0 ? c.info.ult.dmg * 0.12 : 6 + b.surfSpd * 0.6, ultT > 0 ? 6 : 3);
        if (c.stats.evo2 && Math.random() < dt * 5) c.zone('water', b.pos.x, b.pos.z, 1.1, 4);
        if (c.hasMod('water.surf_volley') && (volleyT -= dt) <= 0) {
          volleyT = 0.45;
          let best: { x: number; y: number; z: number; h: number } | null = null, bd = 15 * 15;
          for (const o of c.foes.targets()) { const d2 = (o.x - b.pos.x) ** 2 + (o.z - b.pos.z) ** 2; if (d2 < bd && Math.abs(o.y - b.pos.y) < 5) { bd = d2; best = o; } }
          if (best) {
            const va = volleyAim;
            va.hx = b.pos.x; va.hy = b.pos.y + 0.6; va.hz = b.pos.z; va.ax = best.x; va.ay = best.y + best.h * 0.5; va.az = best.z;
            c.shoot(va, { scale: 1.2, dmg: 10, knock: 2 });
          }
        }
      }
      if (b.hopped) {
        // hop off the crest: a splash under your feet
        splash(b.pos.x, b.pos.y - 0.8, b.pos.z, 1.2);
        hopAt = clock;
        c.verb('water.hop');
        if (c.stats.evo3) c.area(b.pos.x, b.pos.z, 3.2, 18, 9, b.pos.y - 1.5, 2);
      }
      if (b.riding && b.chain >= 2 && b.surfSpd > 15 && Math.random() < dt * 0.5) c.vfx.number(b.pos.x, b.pos.y + 1.2, b.pos.z, `FLOW x${b.chain}`, '#9fe3ff');

      // Riptide timer
      if (ultT > 0) {
        ultT -= dt; ultTick -= dt;
        if (ultTick <= 0) { ultTick = 0.5; c.io.heal(b.pos.x, b.pos.z, 6, 2.5); }
        if (ultT <= 0) {
          const r = 6 * c.stats.size;
          splash(b.pos.x, b.pos.y - 1, b.pos.z, r);
          c.area(b.pos.x, b.pos.z, r, c.info.ult.dmg * 0.6, 12, b.pos.y - 2, 6);
          c.zone('water', b.pos.x, b.pos.z, 3.5, 4, b.pos.y - 2);
          c.vfx.shake = Math.max(c.vfx.shake, 0.35);
          if (c.hasMod('water.maelstrom')) {
            const g = c.groundY(b.pos.x, b.pos.z), gy = g > -50 ? g : b.pos.y - 1;
            startMael(b.pos.x, gy, b.pos.z, true);
            c.send('mae', [b.pos.x, gy, b.pos.z]);
            c.zone('water', b.pos.x, b.pos.z, 6, 4, gy);
          }
        }
      }
      fx.update(dt);
    },

    ultimate() {
      ultT = 4; ultTick = 0;
      c.verb('ult');
      const b = c.body;
      splash(b.pos.x, b.pos.y, b.pos.z, 3);
      c.vfx.shake = Math.max(c.vfx.shake, 0.2);
    },

    projectileLanded(p, ground) {
      // whips splash back: every enemy hit returns a little tide, twice as much if it was already soaked
      if (p.mine && p.hit.size) {
        let back = 0;
        for (const id of p.hit) { const f = c.foes.foes.get(id); back += f && f.status & St.Soak ? TIDE_HIT * 2 : TIDE_HIT; }
        tide = Math.min(1, tide + Math.min(TIDE_HIT_MAX, back));
      }
      const l = Math.hypot(p.vx, p.vz) || 1;
      const y = ground ? Math.max(p.y, c.groundY(p.x, p.z)) : p.y;
      fx.hit(p.x, y, p.z, p.vx / l, p.vz / l, p.scale > 1.2 ? 1.4 : 1);
      c.send('hit', [p.x, y, p.z, p.vx / l, p.vz / l, p.scale]);
    },

    remote(t, d) {
      if (t === 'cur') fx.stream(d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], false);
      else if (t === 'cux') { fx.stream(d[0], d[1], d[2], d[3], d[1], d[2], d[3], 0.5, false); fx.streamEnd(d[0], d[4]); }
      else if (t === 'wh') fx.whip(d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7] > 0);
      else if (t === 'sf') fx.ride(d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7] > 0, d[8], false);
      else if (t === 'spl') fx.splash(d[0], d[1], d[2], d[3], d[4] > 0);
      else if (t === 'hit') fx.hit(d[0], d[1], d[2], d[3], d[4], d[5] > 1.2 ? 1.4 : 1);
      else if (t === 'crt') crashTrail(d[0], d[1], d[2]);
      else if (t === 'spr') startSpring(d[0], d[1], d[2], false);
      else if (t === 'gey') geyserFx(d[0], d[1], d[2], d[3]);
      else if (t === 'mae') startMael(d[0], d[1], d[2], false);
    },

    tickRemote(dt) { tickSprings(dt); tickMaels(dt); fx.update(dt); },

    slam(x, y, z, fall) {
      const r = 5.5 * slamSize(fall) * c.stats.size;
      splash(x, y + 0.2, z, r, true);
      c.zone('water', x, z, r * 0.6, 4, y);
      c.area(x, z, r, 62 * slamDmg(fall), 10, y, 6);
    },
  };
}
