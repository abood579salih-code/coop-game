shader_type spatial;
// Wet street (asphalt, sidewalk, kerb): PBR set projected in world space on the dominant axis of the surface normal, plus a
// procedural puddle mask (two noise scales, biased toward the gutters). Puddles are near-mirror (roughness ~0.03, flattened
// normal, darker) so SSR and the street reflection probe show the sky; on top of that a few analytic lamp/neon reflection
// streaks are added as emission (no extra lights, no extra draws, no screen texture). Everything else is damp (darker, lower
// roughness, clearcoat sheen). With rain > 0 the puddles carry expanding ripple rings. Normals are perturbed in world space
// from the normal map, so the merged street meshes do not need tangents.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float meters = 6.0;
uniform float normal_scale : hint_range(0.0, 2.0) = 1.0;
uniform float rain : hint_range(0.0, 1.0) = 1.0; // 0 = still puddles, 1 = ripples
uniform float puddle_cover : hint_range(0.0, 1.0) = 0.5;
uniform float damp_rough : hint_range(0.0, 1.0) = 0.62;
uniform float wet_dark : hint_range(0.0, 1.0) = 0.78; // albedo multiplier outside puddles
uniform float gutter_bias : hint_range(0.0, 1.0) = 0.35; // puddles gather along the kerbs
uniform float reflect_gain = 0.85;
uniform vec3 tint = vec3(1.0);
// Street layout for the gutter bias: world xz of the centre line, its unit side axis, half road width.
uniform vec2 street_center = vec2(0.0, 48.5);
uniform vec2 street_side = vec2(0.0, 1.0);
uniform float road_half = 4.2;
// Reflected emitters (street lamps, neon signs): xyz world position, rgb energy.
uniform int emitter_count = 0;
uniform vec3 emitter_pos[24];
uniform vec3 emitter_col[24];

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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
	float up = smoothstep(0.8, 0.97, wn.y);
	// planar projection on the dominant axis; tx / by are the world axes the map's x / y follow
	vec2 pq;
	vec3 tx;
	vec3 by;
	if (wn.y > 0.7 || wn.y < -0.7) {
		pq = wpos.xz;
		tx = vec3(1, 0, 0);
		by = vec3(0, 0, 1);
	} else if (abs(wn.x) > abs(wn.z)) {
		pq = vec2(wpos.z, -wpos.y);
		tx = vec3(0, 0, 1);
		by = vec3(0, -1, 0);
	} else {
		pq = vec2(wpos.x, -wpos.y);
		tx = vec3(1, 0, 0);
		by = vec3(0, -1, 0);
	}
	vec2 uv = pq / meters;
	vec3 alb = texture(albedo_tex, uv).rgb * tint;
	float rough = texture(rough_tex, uv).r;
	vec3 nm = texture(normal_tex, uv).xyz * 2.0 - 1.0;

	// puddle mask: broad pools + small ones, pulled toward the gutters (the lowest part of the cambered road)
	vec2 rel = wpos.xz - street_center;
	float t = dot(rel, street_side);
	float gutter = exp(-abs(abs(t) - road_half) * 0.75);
	float m = fbm(wpos.xz * 0.30) * 0.78 + vnoise(wpos.xz * 1.35 + 5.0) * 0.22 + gutter * gutter_bias * 0.5;
	float puddle = smoothstep(1.0 - puddle_cover - 0.04, 1.0 - puddle_cover + 0.05, m) * up;
	float damp = mix(damp_rough, 0.05, puddle);

	ALBEDO = alb * mix(wet_dark, 0.36, puddle);
	ROUGHNESS = clamp(rough * damp + 0.02, 0.02, 1.0);
	SPECULAR = mix(0.5, 0.75, puddle);
	CLEARCOAT = mix(0.5, 0.0, puddle);
	CLEARCOAT_ROUGHNESS = 0.1;

	// world-space normal: texture bump (flattened in puddles) + ripples
	vec3 n = normalize(wn + (tx * nm.x + by * nm.y) * 0.5 * normal_scale * (1.0 - puddle * 0.93) * up
			+ (tx * nm.x + by * nm.y) * 0.5 * normal_scale * (1.0 - up));
	vec2 rp = ripples(wpos.xz, TIME) * puddle * rain;
	n = normalize(n + vec3(rp.x, 0.0, rp.y) * 0.55);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// analytic reflections of lamps and neon: only where the surface is wet enough to be a mirror
	vec3 em = vec3(0.0);
	float wet = puddle + (1.0 - puddle) * 0.12 * up;
	if (emitter_count > 0 && wet > 0.02) {
		vec3 pv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); // fragment -> camera
		vec3 r = reflect(-pv, n);
		float spread = mix(0.09, 0.0, puddle);
		for (int i = 0; i < 24; i++) {
			if (i >= emitter_count) {
				break;
			}
			vec3 v = emitter_pos[i] - wpos;
			float dist = length(v);
			vec3 d = v / dist - r;
			float sg = 0.3 / (dist + 2.0) + 0.012 + spread; // angular radius of the lamp + softening
			float e = length(vec2(length(d.xz), d.y * 0.22)) / sg; // vertical stretch = the streak
			em += emitter_col[i] * exp(-e * e) * (1.0 - clamp(dist * 0.02, 0.0, 0.7));
		}
		em *= wet * reflect_gain * (0.35 + 0.65 * pow(1.0 - clamp(dot(pv, n), 0.0, 1.0), 1.5));
	}
	EMISSION = em;
}
