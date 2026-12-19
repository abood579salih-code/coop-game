import * as THREE from 'three/webgpu';
import { abs, clamp, color, dot, float, mix, mx_noise_float, mx_worley_noise_float, normalView, positionView, positionWorld, pow, smoothstep, time, uv, vec3 } from 'three/tsl';

/**
 * Stylized water: teal shallows to deep blue, drifting caustic web, sky-tinted fresnel, soft foam
 * edge. `disc` uses the circle UV for shore depth (pools), otherwise depth grows with `deepAt`.
 */
const fresnel = (p: number) => pow(float(1).sub(abs(dot(normalView, positionView.normalize().negate()))), p);

export function poolWater(opts: { disc?: boolean; scale?: number; opacity?: number } = {}): THREE.MeshStandardNodeMaterial {
  const { disc = true, scale = 1, opacity = 0.9 } = opts;
  const m = new THREE.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, roughness: 0.08, metalness: 0 });
  const wp = positionWorld.mul(scale);
  const t = time;
  const d = disc ? uv().sub(0.5).length().mul(2) : float(0.5);
  const wob = mx_noise_float(vec3(wp.x.mul(1.4), t.mul(0.4), wp.z.mul(1.4)));
  const depth = disc ? smoothstep(1.0, 0.25, d.add(wob.mul(0.05))) : float(1);
  const body = mix(color(0x6fe0d2), color(0x0f6aa6), depth);
  const w1 = mx_worley_noise_float(vec3(wp.x.mul(1.3).add(t.mul(0.12)), wp.z.mul(1.3), t.mul(0.25)));
  const w2 = mx_worley_noise_float(vec3(wp.x.mul(2.1).sub(t.mul(0.1)), wp.z.mul(2.1).add(t.mul(0.07)), t.mul(0.3).add(3.0)));
  const caust = smoothstep(0.55, 0.85, w1).mul(0.55).add(smoothstep(0.6, 0.9, w2).mul(0.35));
  const fr = fresnel(3.0);
  let c = body.add(vec3(0.75, 0.95, 1.0).mul(caust).mul(depth.mul(0.6).add(0.4)).mul(0.5));
  c = mix(c, color(0xcfeaff), fr.mul(0.6));
  let op = mix(float(opacity * 0.55), float(opacity), depth).add(fr.mul(0.2));
  if (disc) {
    const foam = smoothstep(0.8, 0.93, d.add(wob.mul(0.07))).mul(smoothstep(1.0, 0.96, d));
    c = mix(c, vec3(1, 1, 1), foam.mul(0.85));
    op = op.mul(smoothstep(1.0, 0.95, d)).add(foam.mul(0.3));
  }
  m.colorNode = c;
  m.emissiveNode = c.mul(0.18);
  m.opacityNode = clamp(op, 0.0, 1.0);
  return m;
}

/** Open sea: turquoise near the beach, deep blue far out, flowing foam streaks. */
export function seaWater(shoreZ: number): THREE.MeshStandardNodeMaterial {
  const m = new THREE.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, roughness: 0.1, metalness: 0 });
  const wp = positionWorld;
  const far = smoothstep(shoreZ, shoreZ + 90, wp.z);
  const body = mix(color(0x4fd0c8), color(0x0c4f99), far);
  const w = mx_worley_noise_float(vec3(wp.x.mul(0.35).add(time.mul(0.05)), wp.z.mul(0.35), time.mul(0.15)));
  const streak = smoothstep(0.62, 0.8, mx_noise_float(vec3(wp.x.mul(0.08), wp.z.mul(0.3).sub(time.mul(0.12)), time.mul(0.05))).mul(0.5).add(0.5));
  const fr = fresnel(4.0);
  let c = body.add(vec3(0.6, 0.85, 0.9).mul(smoothstep(0.6, 0.85, w)).mul(float(1).sub(far).mul(0.35).add(0.08)));
  c = mix(c, vec3(0.95, 1, 1), streak.mul(0.35).mul(float(1).sub(far.mul(0.6))));
  c = mix(c, color(0xd4e8f5), fr.mul(0.55));
  m.colorNode = c;
  m.emissiveNode = c.mul(0.12);
  m.opacityNode = clamp(mix(float(0.55), float(0.96), smoothstep(shoreZ - 4, shoreZ + 25, wp.z)).add(fr.mul(0.2)), 0.0, 1.0);
  return m;
}

/** Falling water ribbon: UV v runs top (0) to bottom (1). */
export function fallsWater(speed = 1.6): THREE.MeshBasicNodeMaterial {
  const m = new THREE.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide });
  const u = uv();
  const flow = u.y.mul(5.0).sub(time.mul(speed));
  const s1 = mx_noise_float(vec3(u.x.mul(10.0), flow, 0.0)).mul(0.5).add(0.5);
  const s2 = mx_noise_float(vec3(u.x.mul(23.0), flow.mul(1.7), 4.0)).mul(0.5).add(0.5);
  const streak = smoothstep(0.45, 0.75, s1.mul(0.65).add(s2.mul(0.35)));
  const base = mix(color(0x2a9fd0), color(0x7fe3f0), s1);
  let c = mix(base, vec3(1.0, 1.0, 1.0), streak.mul(0.8));
  c = mix(c, vec3(1, 1, 1), smoothstep(0.8, 1.0, u.y).mul(0.7).add(smoothstep(0.06, 0.0, u.y).mul(0.6)));
  m.colorNode = c.mul(1.15);
  const edge = smoothstep(0.0, 0.14, u.x).mul(smoothstep(1.0, 0.86, u.x));
  m.opacityNode = clamp(edge.mul(s1.mul(0.35).add(0.6)).add(streak.mul(0.2)), 0.0, 0.95);
  return m;
}
