import * as THREE from 'three/webgpu';
import { attribute, texture, vec4, abs, clamp, color, dot, float, mix, mx_fractal_noise_float, mx_noise_float, normalView, normalWorld, positionLocal, positionView, positionWorld, pow, smoothstep, time, uniform, uv, vec3, vec2, bool, interleavedGradientNoise, screenCoordinate, screenUV } from 'three/tsl';

/**
 * Shared stylized materials (hand-painted hero-shooter look): clean saturated colours,
 * soft gradients, bold readable shapes. Used by the level and by element effects so they match.
 */

/**
 * How close to the camera effects start fading, as a factor of the first-person distances.
 * First person = 1 (your own blasts never white out the screen). Third person shrinks it, because the
 * camera sits a few metres behind your hero and your own effects around the body must stay visible.
 */
export const nearScale = uniform(1);
/** smoothstep(a, b) on view depth, with a and b scaled by the view mode's nearScale. */
export const nearAt = (a: number, b: number) => smoothstep(nearScale.mul(a), nearScale.mul(b), positionView.z.negate());
/**
 * Third person: solid scenery (rocks, ruins, trees) that comes right up to the camera, or that stands between
 * the camera and your hero, is dithered away so the view is never a wall and you always see your hero.
 * The game sets these every frame (on = 0 in first person: nothing changes there).
 */
export const occluder = {
  on: uniform(0),
  /** Hero's chest on screen (0..1, top-left origin), its view depth, the hole radius (screen heights) and aspect. */
  center: uniform(new THREE.Vector2(0.5, 0.55)),
  depth: uniform(4),
  radius: uniform(0.12),
  aspect: uniform(16 / 9),
};
/** Apply the third-person see-through dither to a scenery material (shadows are not affected). */
export function seeThrough<M extends THREE.NodeMaterial>(m: M): M {
  const depth = positionView.z.negate();
  const near = smoothstep(0.3, 1.5, depth);
  const d = screenUV.sub(occluder.center).mul(vec2(occluder.aspect, 1)).length();
  const hole = smoothstep(occluder.radius, occluder.radius.mul(0.55), d).mul(smoothstep(occluder.depth.sub(0.4), occluder.depth.sub(1.2), depth));
  const keep = near.mul(float(1).sub(hole.mul(0.8)));
  m.maskNode = interleavedGradientNoise(screenCoordinate.xy).lessThan(mix(float(1.01), keep, occluder.on));
  m.maskShadowNode = bool(true);
  return m;
}

/** Fades effects that are right in front of the camera, so your own blasts never white out the screen. */
export const nearFade = nearAt(0.7, 3.2);

const viewFresnel = (p = 2.5) => pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), p);

/** Living water: teal body, bright rim, white foam streaks that flow. `flow` scales the foam speed. */
export function waterMaterial(opts: { opacity?: number; flow?: number; foam?: number; scale?: number; lit?: boolean; disc?: boolean } = {}): THREE.Material {
  const { opacity = 0.86, flow = 1, foam = 1, scale = 0.6, lit = true, disc = false } = opts;
  const m = lit
    ? new THREE.MeshStandardNodeMaterial({ transparent: opacity < 1, roughness: 0.12, metalness: 0.0, depthWrite: opacity >= 1 })
    : new THREE.MeshBasicNodeMaterial({ transparent: opacity < 1, depthWrite: opacity >= 1 });
  const p = positionWorld.mul(scale);
  const t = time.mul(flow);
  const n1 = mx_fractal_noise_float(vec3(p.x.add(t.mul(0.6)), p.y.mul(0.5).sub(t), p.z.sub(t.mul(0.4))), 3, 2.0, 0.5, 1.0);
  const n2 = mx_noise_float(vec3(p.x.mul(2.3).sub(t.mul(1.3)), p.y.mul(2.3), p.z.mul(2.3).add(t)));
  const fres = viewFresnel(2.2);
  const deep = color(0x0569a6), bright = color(0x2fd3f0);
  const body = mix(deep, bright, clamp(n1.mul(0.5).add(0.5).add(fres.mul(0.6)), 0, 1));
  const foamMask = smoothstep(0.62, 0.7, n2.mul(0.5).add(0.5).add(n1.mul(0.2))).mul(foam);
  const col = mix(body, vec3(0.92, 0.98, 1.0), clamp(foamMask.add(fres.mul(0.3)), 0, 1));
  m.colorNode = col;
  if (m instanceof THREE.MeshStandardNodeMaterial) m.emissiveNode = col.mul(0.12);
  let op = clamp(float(opacity).add(foamMask.mul(0.2)).add(fres.mul(0.15)), 0, 1);
  if (disc) {
    // soft puddle edge with a foamy rim
    const d = uv().sub(0.5).length().mul(2);
    op = op.mul(smoothstep(1.0, 0.82, d.add(n1.mul(0.08))));
    m.colorNode = mix(col, vec3(0.95, 1, 1), smoothstep(0.7, 0.9, d.add(n2.mul(0.1))).mul(0.7));
  }
  m.opacityNode = op;
  return m;
}

/** Toon flame for teardrop meshes (base at y=-1, tip at y=+1): yellow core to orange to deep red, eroded by noise. */
export function flameMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const h = positionLocal.y.mul(0.5).add(0.5); // 0 base .. 1 tip
  const n = mx_noise_float(vec3(positionWorld.x.mul(2.2), positionWorld.y.mul(2.2).sub(time.mul(6)), positionWorld.z.mul(2.2))).mul(0.5).add(0.5);
  const fres = viewFresnel(1.6);
  const core = color(0xfff2a8), mid = color(0xffa21f), edge = color(0xe2380f);
  const c = mix(mix(core, mid, smoothstep(0.0, 0.45, fres.add(h.mul(0.4)))), edge, smoothstep(0.45, 0.9, fres.add(h.mul(0.5))));
  m.colorNode = c.mul(1.5);
  m.opacityNode = smoothstep(0.15, 0.35, n.sub(h.mul(0.55)).add(0.4)).mul(nearFade);
  return m;
}

/** Soft toon smoke / dust puff (sphere). Tint via the colour given. */
export function puffMaterial(hex: number, opacity = 0.75): THREE.Material {
  const m = new THREE.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, roughness: 1 });
  const lightish = normalWorld.y.mul(0.5).add(0.5);
  m.colorNode = mix(color(hex).mul(0.75), color(hex).mul(1.15), lightish);
  m.opacityNode = float(opacity).mul(float(1).sub(viewFresnel(3))).mul(nearFade);
  return m;
}

/** Chunky stylized stone: two warm tones, lighter on top faces, painterly noise. */
export function stoneMaterial(a = 0x8a7258, b = 0xc4a882, flat = true): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ roughness: 0.9, flatShading: flat });
  const n = mx_fractal_noise_float(positionWorld.mul(0.35), 2, 2.0, 0.5, 1.0).mul(0.5).add(0.5);
  const top = smoothstep(0.3, 0.9, normalWorld.y);
  m.colorNode = mix(color(a), color(b), clamp(n.mul(0.7).add(top.mul(0.45)), 0, 1));
  return m;
}

/** Electric white-blue core with a hot rim, for bolts and sparks. */
export function electricMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial();
  const flick = mx_noise_float(vec3(positionWorld.x.mul(3), positionWorld.y.mul(3), time.mul(25))).mul(0.5).add(0.5);
  m.colorNode = mix(vec3(0.5, 0.75, 3.2), vec3(2.6, 2.8, 3.4), flick);
  return m;
}

/** Translucent wind streak: white with a soft cyan-mint edge, fading at the ends of a ribbon/torus. */
export function windMaterial(): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const fres = viewFresnel(1.5);
  m.colorNode = mix(vec3(1.2, 1.35, 1.3), vec3(0.55, 1.2, 1.0), fres);
  const n = mx_noise_float(vec3(positionWorld.x.mul(1.5).add(time.mul(4)), positionWorld.y.mul(1.5), positionWorld.z.mul(1.5))).mul(0.5).add(0.5);
  m.opacityNode = smoothstep(0.25, 0.6, n).mul(0.55).mul(nearFade);
  return m;
}

/**
 * Puff shapes: four hand-drawn smoke masks packed in the R, G, B, A channels of one small texture
 * (from Kenney's Particle Pack, CC0, see CREDITS.md). Loaded once, shared by every puff.
 */
let puffTex: THREE.Texture | null = null;
/** The game camera, for camera-facing sprites drawn outside vfx.ts (set by Vfx). */
export const fxCamera: { cam: THREE.Camera | null } = { cam: null };
function puffAtlas(): THREE.Texture {
  if (!puffTex) {
    puffTex = new THREE.TextureLoader().load('./fx/puffs.png');
    puffTex.colorSpace = THREE.NoColorSpace;
    puffTex.generateMipmaps = true;
  }
  return puffTex;
}

/**
 * Stylized smoke / dust / steam puff on a camera-facing quad (vfx.ts Particles 'sprite' mode).
 * Per instance `iData` = (age 0..1, seed). The seed picks one of four shapes. Toon-lit from above
 * (light top, shaded underside), and with age the thin parts are eaten away first, so a puff breaks up
 * into clumps and vanishes with crisp edges instead of turning into a see-through ball.
 */
export function puffSpriteMaterial(light: number, shade: number, opacity = 0.7, data4 = false): THREE.Material {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false });
  const d = data4 ? attribute('iData', 'vec4').xy : attribute('iData', 'vec2');
  const age = d.x, seed = d.y;
  const t = texture(puffAtlas(), uv());
  const ch = seed.mul(4).floor();
  const w = vec4(float(1).sub(clamp(abs(ch), 0, 1)), float(1).sub(clamp(abs(ch.sub(1)), 0, 1)), float(1).sub(clamp(abs(ch.sub(2)), 0, 1)), float(1).sub(clamp(abs(ch.sub(3)), 0, 1)));
  const mask = dot(t, w);
  // erode: the cut-off rises with age, edges stay fairly sharp (painted look)
  const cut = age.mul(age).mul(0.62).add(0.05);
  const a = smoothstep(cut, cut.add(0.22), mask);
  // light from above in screen space plus denser middles brighter: reads as a lit volume
  const lit = clamp(uv().y.mul(0.85).add(mask.mul(0.55)).sub(0.25), 0, 1);
  m.colorNode = mix(color(shade), color(light), smoothstep(0.25, 0.75, lit));
  m.opacityNode = a.mul(opacity).mul(nearFade);
  return m;
}
