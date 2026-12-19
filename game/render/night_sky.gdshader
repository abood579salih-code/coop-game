shader_type sky;
// Procedural night sky for CAPERS: deep blue gradient, city glow on the horizon, stars, a soft moon, drifting-looking clouds
// lit from behind by the moon. Static (no TIME) so the radiance map is rendered once.

uniform vec3 zenith_color : source_color = vec3(0.012, 0.025, 0.075);
uniform vec3 horizon_color : source_color = vec3(0.10, 0.15, 0.28);
uniform vec3 city_glow_color : source_color = vec3(0.55, 0.30, 0.12);
uniform float city_glow : hint_range(0.0, 2.0) = 0.45;
uniform vec3 moon_dir = vec3(0.35, 0.8, 0.5);
uniform vec3 moon_color : source_color = vec3(0.75, 0.85, 1.0);
uniform float moon_size : hint_range(0.01, 0.2) = 0.045;
uniform float moon_energy = 6.0;
uniform float star_density : hint_range(0.0, 1.0) = 0.55;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.65;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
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
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

float stars(vec3 dir) {
	// Grid of cells on a sphere; one star per cell with random brightness.
	vec3 p = dir * 90.0;
	vec3 id = floor(p);
	vec3 f = fract(p) - 0.5;
	float r = hash13(id);
	vec3 off = vec3(hash13(id + 3.1), hash13(id + 7.7), hash13(id + 11.3)) - 0.5;
	float d = length(f - off * 0.6);
	float present = step(1.0 - star_density * 0.12, r);
	float twinkle = 0.5 + 0.5 * hash13(id + 19.0);
	return present * twinkle * smoothstep(0.14, 0.0, d);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, -1.0, 1.0);
	float up = max(h, 0.0);
	vec3 col = mix(horizon_color, zenith_color, pow(up, 0.45));
	// Warm city glow hugging the horizon.
	col += city_glow_color * city_glow * pow(1.0 - up, 6.0) * 0.5;
	// Below the horizon: fade to a dark blue ground tone so reflections do not show a void.
	float below = smoothstep(0.0, -0.35, h);
	col = mix(col, horizon_color * 0.25, below);

	vec3 md = normalize(moon_dir);
	float md_dot = dot(dir, md);
	// Stars, hidden by horizon haze and near the moon.
	float st = stars(dir) * smoothstep(0.02, 0.35, h) * smoothstep(0.985, 0.93, md_dot);
	col += vec3(0.85, 0.9, 1.0) * st * 1.6;

	// Clouds on a plane above the viewer.
	if (h > 0.02) {
		vec2 uv = dir.xz / (h + 0.18) * 1.6;
		float n = fbm(uv + vec2(3.0, 1.0));
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n);
		c *= smoothstep(0.02, 0.25, h);
		// Moon behind clouds lights their edges.
		float lit = pow(max(md_dot, 0.0), 6.0);
		vec3 cloud_col = mix(vec3(0.02, 0.035, 0.07), moon_color * 0.45 + vec3(0.04, 0.05, 0.09), lit);
		cloud_col += city_glow_color * 0.05 * (1.0 - h);
		col = mix(col, cloud_col, c * 0.9);
		// Stars and moon are dimmed by clouds.
		st *= (1.0 - c);
	}

	// Moon disc plus glow halo.
	float ang = acos(clamp(md_dot, -1.0, 1.0));
	float disc = smoothstep(moon_size, moon_size * 0.9, ang);
	float halo = exp(-ang * 7.0) * 0.55 + exp(-ang * 22.0) * 0.9;
	// Faint maria shading on the disc.
	vec3 mp = dir - md;
	float shade = 0.82 + 0.18 * vnoise(mp.xy * 45.0 + mp.z * 30.0);
	col += moon_color * halo * 0.35;
	col = mix(col, moon_color * moon_energy * 0.18 * shade, disc * step(0.0, md_dot));

	COLOR = col;
}
