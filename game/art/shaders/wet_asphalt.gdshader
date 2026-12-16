shader_type spatial;
// Wet street: asphalt PBR set (world-space XZ projection, the street is flat) plus a procedural puddle mask. Puddles are
// near-mirror (roughness ~0.03, flattened normal) so SSR and the street reflection probe show the lamps and neon in them;
// the rest is damp (darker, lower roughness, clearcoat sheen). With rain > 0 the puddles carry expanding ripple rings.
// No extra draw call: this replaces the old StandardMaterial3D on the same surface.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float meters = 6.0;
uniform float normal_scale : hint_range(0.0, 2.0) = 1.0;
uniform float rain : hint_range(0.0, 1.0) = 1.0; // 0 = still puddles, 1 = ripples
uniform float puddle_cover : hint_range(0.0, 1.0) = 0.5;
uniform float damp_rough : hint_range(0.0, 1.0) = 0.62;
uniform vec3 tint = vec3(1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.5 + vnoise(p * 2.03 + 11.7) * 0.3 + vnoise(p * 4.1 + 3.1) * 0.2;
}

// Ring ripples: one drop per grid cell, each on its own phase. Returns the horizontal normal offset.
vec2 ripples(vec2 p, float t) {
	vec2 acc = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float sc = layer == 0 ? 2.4 : 3.7;
		vec2 q = p * sc + float(layer) * 17.0;
		vec2 cell = floor(q);
		vec2 f = fract(q) - 0.5;
		float h = hash12(cell);
		float ph = fract(t * (0.55 + 0.25 * h) + h * 7.0);
		vec2 c = (vec2(hash12(cell + 7.3), hash12(cell + 13.1)) - 0.5) * 0.5;
		vec2 d = f - c;
		float r = length(d);
		float front = ph * 0.55;
		float w = (r - front) * 38.0;
		float env = exp(-w * w * 0.06) * (1.0 - ph) * step(h, 0.72);
		acc += normalize(d + 1e-4) * cos(w) * env * 0.5;
	}
	return acc;
}

void fragment() {
	vec2 uv = wpos.xz / meters;
	vec3 alb = texture(albedo_tex, uv).rgb * tint;
	float rough = texture(rough_tex, uv).r;
	vec3 nm = texture(normal_tex, uv).xyz;

	float m = fbm(wpos.xz * 0.32);
	float puddle = smoothstep(1.0 - puddle_cover - 0.05, 1.0 - puddle_cover + 0.07, m);
	float damp = mix(damp_rough, 0.05, puddle);

	ALBEDO = alb * mix(0.78, 0.48, puddle);
	ROUGHNESS = clamp(rough * damp + 0.02, 0.02, 1.0);
	SPECULAR = mix(0.5, 0.62, puddle);
	CLEARCOAT = mix(0.45, 0.0, puddle);
	CLEARCOAT_ROUGHNESS = 0.12;

	NORMAL_MAP = mix(nm, vec3(0.5, 0.5, 1.0), puddle * 0.92);
	NORMAL_MAP_DEPTH = normal_scale;
	// ripples perturb the view-space normal on top of the map (small angle, so a direct add is fine)
	vec2 rp = ripples(wpos.xz, TIME) * puddle * rain;
	vec3 vn = normalize(NORMAL + (VIEW_MATRIX * vec4(rp.x, 0.0, rp.y, 0.0)).xyz * 0.55);
	NORMAL = vn;
}
