shader_type spatial;
// Backdrop skyline / shop-row building: dark facade with a world-space window grid; each window is a fake lit room
// (window_room.gdshaderinc) or a dark pane. World-space grid so scaled MultiMesh boxes keep square windows.
// INSTANCE_CUSTOM.x = seed, .y = brightness.
#include "res://art/shaders/window_room.gdshaderinc"

uniform vec3 wall_color : source_color = vec3(0.06, 0.075, 0.13);
uniform float lit_ratio : hint_range(0.0, 1.0) = 0.3;
uniform float emission_strength = 0.85;
uniform vec2 cell = vec2(3.4, 3.8);
uniform float seed_default = 1.0;

varying vec3 wpos;
varying vec3 wnorm;
varying flat vec2 inst;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	inst = INSTANCE_CUSTOM.xy;
	if (inst.x == 0.0) inst = vec2(seed_default, 1.0);
}

void fragment() {
	vec3 n = normalize(wnorm);
	float side = step(abs(n.y), 0.5);
	bool xface = abs(n.x) > abs(n.z);
	float u = xface ? wpos.z : wpos.x;
	vec2 g = vec2(u, wpos.y) / cell;
	vec2 id = floor(g);
	vec2 f = fract(g);
	vec2 aa = fwidth(g) * 1.5;
	vec2 lo = vec2(0.18, 0.22);
	vec2 hi = vec2(0.78, 0.80);
	float win = smoothstep(lo.x, lo.x + aa.x, f.x) * (1.0 - smoothstep(hi.x - aa.x, hi.x, f.x));
	win *= smoothstep(lo.y, lo.y + aa.y, f.y) * (1.0 - smoothstep(hi.y - aa.y, hi.y, f.y));
	win *= side;
	float seed = wr_hash2(id + vec2(inst.x * 17.0 + (xface ? 5.0 : 0.0), inst.x * 3.0)) * 100.0;
	float on = window_on(seed, lit_ratio);
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 b = cross(n, t);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 dir = vec3(dot(v, t), dot(v, b), -dot(v, n));
	vec2 wuv = (f - lo) * cell;
	vec2 wsize = (hi - lo) * cell;
	// beyond ~70 m the room detail is sub-pixel: flat gradient
	float far = smoothstep(0.07, 0.16, max(aa.x, aa.y)); // cells under about 8 px: no room detail, no shimmer
	vec3 room = mix(window_room(wuv, wsize, dir, seed, max(aa.x, aa.y) * cell.y), window_flat(seed), far) * on;
	room *= 0.55 + 0.6 * wr_hash2(id + 3.1);
	vec3 base = wall_color * (0.7 + 0.8 * inst.y);
	ALBEDO = mix(base, vec3(0.015, 0.025, 0.045), win);
	ROUGHNESS = mix(0.85, 0.4, win);
	METALLIC = 0.0;
	EMISSION = room * win * emission_strength;
}
