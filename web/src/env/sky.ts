import * as THREE from 'three/webgpu';
import { cameraPosition, clamp, color, dot, exp, float, fog, max, mix, mx_fractal_noise_float, positionLocal, positionWorld, pow, smoothstep, time, vec2, vec3 } from 'three/tsl';
import { SUN_DIR, sunDirNode } from './shared';

/**
 * Painted sky: deep azure zenith, warm cream horizon, a soft sun with halo, and two layers of
 * stylized cel-shaded clouds. The distance haze uses the same horizon colours (warmer toward
 * the sun) so far cliffs and mountains melt into the sky.
 */
const HORIZON = 0xf3dcc2, HAZE = 0xc9dcea, MID = 0x86c0ec, ZENITH = 0x2f7fd6;

export function buildSky(scene: THREE.Scene): { mesh: THREE.Mesh } {
  const mat = new THREE.MeshBasicNodeMaterial({ side: THREE.BackSide, depthWrite: false, fog: false });
  const dir = positionLocal.normalize();
  const h = dir.y;
  const sd = max(dot(dir, sunDirNode), 0.0);
  let sky = mix(color(HORIZON), color(HAZE), smoothstep(-0.02, 0.07, h));
  sky = mix(sky, color(MID), smoothstep(0.04, 0.3, h));
  sky = mix(sky, color(ZENITH), smoothstep(0.25, 0.95, h));
  // warm glow around the sun, strongest at the horizon
  sky = sky.add(vec3(1.0, 0.72, 0.42).mul(pow(sd, 6.0).mul(0.45).mul(float(1).sub(h.max(0).mul(0.6)))));
  sky = sky.add(vec3(1.0, 0.85, 0.6).mul(pow(sd, 48.0).mul(0.9)));

  // Clouds: noise on a virtual plane above the valley, two-tone cel shading lit from the sun side.
  const hy = h.max(0.0).add(0.09);
  const cuv = dir.xz.div(hy).mul(0.55);
  const drift = vec2(time.mul(0.006), time.mul(0.0025));
  const p = cuv.add(drift);
  const n = mx_fractal_noise_float(vec3(p.x, p.y, 0.0), 4, 2.0, 0.5).mul(0.5).add(0.5);
  const toSun = vec2(SUN_DIR.x, SUN_DIR.z).normalize().mul(0.06);
  const n2 = mx_fractal_noise_float(vec3(p.x.add(toSun.x), p.y.add(toSun.y), 0.0), 4, 2.0, 0.5).mul(0.5).add(0.5);
  const big = mx_fractal_noise_float(vec3(p.x.mul(0.25), p.y.mul(0.25), 7.0), 2, 2.0, 0.5).mul(0.5).add(0.5);
  const dens = n.add(big.sub(0.5).mul(0.7));
  const cloudMask = smoothstep(0.5, 0.56, dens).mul(smoothstep(0.0, 0.12, h));
  const lit = smoothstep(-0.02, 0.03, n2.sub(n).negate()); // edges facing the sun
  const cShadow = mix(color(0xa9a7cf), color(0xc6b6c8), smoothstep(0.0, 0.3, h).oneMinus());
  const cLit = vec3(1.08, 1.02, 0.94);
  let cloud = mix(cShadow, cLit, lit.mul(0.75).add(smoothstep(0.62, 0.75, dens).oneMinus().mul(0.25)));
  cloud = cloud.add(vec3(1.0, 0.8, 0.55).mul(pow(sd, 10.0).mul(0.6))); // silver lining near the sun
  sky = mix(sky, cloud, cloudMask.mul(0.95));

  // low cloud banks along the horizon
  const bank = mx_fractal_noise_float(vec3(dir.x.mul(3.0), dir.z.mul(3.0), 2.0), 3, 2.0, 0.5).mul(0.5).add(0.5);
  const bandTop = bank.mul(0.09).add(0.01);
  const bankMask = smoothstep(bandTop, bandTop.sub(0.012), h).mul(smoothstep(-0.03, 0.0, h));
  sky = mix(sky, mix(color(0xe9d6d6), vec3(1.05, 0.98, 0.9), smoothstep(0.0, 0.08, h)), bankMask.mul(0.8));

  // sun disc (HDR so bloom catches it)
  sky = sky.add(vec3(6.0, 5.0, 3.6).mul(smoothstep(0.9993, 0.9996, sd)));
  mat.colorNode = sky;
  const mesh = new THREE.Mesh(new THREE.SphereGeometry(950, 48, 24), mat);
  mesh.renderOrder = -1;
  mesh.frustumCulled = false;
  mesh.userData.sky = true; // baked into a texture on lower graphics presets (src/render/skybake.ts)
  scene.add(mesh);

  // Aerial perspective: distance and height haze, tinted warm toward the sun.
  const toFrag = positionWorld.sub(cameraPosition);
  const dist = toFrag.length();
  const vdir = toFrag.div(dist.max(0.001));
  const fogCol = mix(color(HAZE), color(0xf6dcbc), pow(max(dot(vdir, sunDirNode), 0.0), 3.0).mul(0.8));
  const heightFall = exp(positionWorld.y.max(0.0).mul(-0.018));
  const f = float(1).sub(exp(dist.sub(40.0).max(0.0).mul(-0.0042))).mul(heightFall.mul(0.45).add(0.55));
  scene.fogNode = fog(fogCol, clamp(f, 0.0, 0.92));
  return { mesh };
}

/** Warm key sun with a camera-following tight shadow frustum, sky/bounce fill, and a cool rim. */
export function buildLights(scene: THREE.Scene): { update: (focus: THREE.Vector3) => void; setShadowSize: (n: number) => void } {
  const hemi = new THREE.HemisphereLight(0xb4cdff, 0xa88a62, 1.9);
  scene.add(hemi);
  const sun = new THREE.DirectionalLight(0xffe2b6, 3.1);
  sun.name = 'sun';
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  const R = 38;
  const sc = sun.shadow.camera;
  sc.left = sc.bottom = -R; sc.right = sc.top = R; sc.near = 1; sc.far = 260;
  sun.shadow.bias = -0.0005; sun.shadow.normalBias = 0.05; sun.shadow.radius = 2.5;
  scene.add(sun, sun.target);
  // cool back/rim light from the opposite side: picks out silhouettes, never casts
  const rim = new THREE.DirectionalLight(0x9cc8ff, 0.75);
  rim.position.set(-SUN_DIR.x, 0.35, -SUN_DIR.z).multiplyScalar(100);
  rim.userData.noShadow = true;
  scene.add(rim);

  // Shadow camera follows the focus, snapped to whole shadow texels so edges don't crawl.
  let texel = (2 * R) / 2048;
  const lz = SUN_DIR.clone(), lx = new THREE.Vector3().crossVectors(new THREE.Vector3(0, 1, 0), lz).normalize(), ly = new THREE.Vector3().crossVectors(lz, lx);
  const c = new THREE.Vector3();
  return {
    update(focus) {
      const u = focus.dot(lx), v = focus.dot(ly);
      const du = Math.round(u / texel) * texel - u, dv = Math.round(v / texel) * texel - v;
      c.copy(focus).addScaledVector(lx, du).addScaledVector(ly, dv);
      sun.target.position.copy(c);
      sun.position.copy(c).addScaledVector(lz, 120);
    },
    /** Shadow map resolution (the Detail setting). Three resizes the map on the next frame. */
    setShadowSize(n) {
      if (sun.shadow.mapSize.x === n) return;
      sun.shadow.mapSize.set(n, n);
      texel = (2 * R) / n;
    },
  };
}
