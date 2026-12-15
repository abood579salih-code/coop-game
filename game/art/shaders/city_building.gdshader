shader_type spatial;
// Backdrop skyline building: dark facade with a procedural window grid, a share of windows lit (emissive).
// World-space grid so scaled MultiMesh boxes keep square windows. INSTANCE_CUSTOM.x = seed, .y = brightness.
uniform vec3 wall_color : source_color = vec3(0.06, 0.075, 0.13);
uniform vec3 warm : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 cool : source_color = vec3(0.6, 0.78, 1.0);
uniform float lit_ratio : hint_range(0.0, 1.0) = 0.26;
uniform float emission_strength = 1.25;
uniform vec2 cell = vec2(3.4, 3.8);
uniform float seed_default = 1.0;

varying vec3 wpos;
varying vec3 wnorm;
varying vec2 inst;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	inst = INSTANCE_CUSTOM.xy;
	if (inst.x == 0.0) inst = vec2(seed_default, 1.0);
}

void fragment() {
	vec3 n = wnorm;
	float side = step(abs(n.y), 0.5);
	bool xface = abs(n.x) > abs(n.z);
	float u = xface ? wpos.z : wpos.x;
	vec2 g = vec2(u, wpos.y) / cell;
	vec2 id = floor(g);
	vec2 f = fract(g);
	vec2 aa = fwidth(g) * 1.5;
	float win = smoothstep(0.18, 0.18 + aa.x, f.x) * (1.0 - smoothstep(0.78 - aa.x, 0.78, f.x));
	win *= smoothstep(0.22, 0.22 + aa.y, f.y) * (1.0 - smoothstep(0.8 - aa.y, 0.8, f.y));
	win *= side;
	float r = hash(id + vec2(inst.x * 17.0 + (xface ? 5.0 : 0.0), inst.x * 3.0));
	float lit = step(1.0 - lit_ratio, r) * win;
	vec3 lc = mix(warm, cool, step(0.86, hash(id * 1.7 + inst.x)));
	vec3 base = wall_color * (0.7 + 0.8 * inst.y);
	// vertical pilaster strips between window columns
	ALBEDO = mix(base, vec3(0.015, 0.025, 0.045), win);
	ROUGHNESS = mix(0.85, 0.15, win);
	METALLIC = win * 0.2;
	EMISSION = lc * lit * emission_strength * (0.55 + 0.9 * hash(id + 3.1));
}
