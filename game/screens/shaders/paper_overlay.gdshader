shader_type canvas_item;
render_mode blend_mul;
#include "res://screens/shaders/noise_common.gdshaderinc"
// Printed-and-folded look multiplied over the whole page: fold creases, grain, vignette, a coffee ring.
uniform vec2 rect_px = vec2(1160.0, 640.0);
uniform float strength = 1.0;

void fragment() {
	vec2 uv = UV;
	vec2 px = uv * rect_px;
	float m = 1.0;
	// creases (one vertical, one horizontal), a dark line with a light edge
	float dv = abs(uv.x - 0.5) * rect_px.x;
	float dh = abs(uv.y - 0.5) * rect_px.y;
	float wobble = cs_vnoise(vec2(uv.y * 30.0, 1.0)) * 1.2;
	m -= 0.16 * smoothstep(2.2, 0.0, abs(dv - wobble * 0.0)) * (0.7 + 0.3 * cs_vnoise(vec2(uv.y * 40.0, 4.0)));
	m += 0.05 * smoothstep(5.0, 1.5, abs(dv - 3.5)) * step(uv.x, 0.5) ;
	m -= 0.12 * smoothstep(1.8, 0.0, dh) * (0.7 + 0.3 * cs_vnoise(vec2(uv.x * 40.0, 9.0)));
	m -= 0.06 * smoothstep(6.0, 0.0, dh) ;
	// grain
	float g = cs_hash(floor(px * 0.75) + 17.0);
	m -= (g - 0.5) * 0.07;
	// speckle stains
	float st = cs_fbm(uv * vec2(14.0, 9.0) + 11.0);
	m -= smoothstep(0.66, 0.80, st) * 0.06;
	// coffee ring, bottom-left
	vec2 rc = (uv - vec2(0.09, 0.9)) * vec2(rect_px.x / rect_px.y, 1.0);
	float rr = length(rc);
	m -= 0.10 * smoothstep(0.012, 0.0, abs(rr - 0.085)) * (0.5 + 0.5 * cs_vnoise(rc * 60.0));
	// vignette (warm brown)
	float v = smoothstep(0.35, 0.85, length((uv - 0.5) * vec2(1.0, 1.2)));
	vec3 tint = mix(vec3(1.0), vec3(0.78, 0.66, 0.50), v * 0.9);
	vec3 col = vec3(m) * tint;
	COLOR = vec4(mix(vec3(1.0), col, strength), 1.0);
}
