import { clamp, float, luminance, mix, saturation, screenUV, smoothstep, vec2, vec3, vec4 } from 'three/tsl';
import type { N } from './shared';

/**
 * Light painterly grade applied to the linear HDR image before tone mapping:
 * a little extra saturation, cool lilac shadows and warm highlights, and a soft vignette.
 */
export function grade(input: N): N {
  const c = input.rgb;
  const sat = saturation(c, float(1.14));
  const l = luminance(sat);
  const shadows = vec3(0.92, 0.96, 1.08), highs = vec3(1.05, 1.0, 0.93);
  const split = mix(shadows, highs, smoothstep(0.04, 0.7, l));
  const lift = vec3(0.004, 0.006, 0.012); // faint cool lift in the darkest parts
  const toned = sat.mul(split).add(lift);
  const d = screenUV.sub(0.5).mul(vec2(1.25, 1.0)).length();
  const vig = mix(float(1.0), float(0.8), smoothstep(0.38, 0.85, d));
  return vec4(clamp(toned.mul(vig), 0.0, 64.0), input.a);
}
