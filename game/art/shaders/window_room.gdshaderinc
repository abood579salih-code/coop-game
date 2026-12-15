// Fake lit interior behind a window pane (interior mapping): a box room, one lamp, curtains or blinds, sometimes a
// silhouette. Used by window_pane.gdshader (street facades, shopfronts) and city_building.gdshader (skyline).
// All outputs stay below about 0.9 so the night glow does not clip to white.

float wr_hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

float wr_hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 wr_palette(float r) {
	// wall tints: cream, sage, rose, teal, ochre, lilac
	if (r < 0.2) return vec3(0.95, 0.80, 0.58);
	if (r < 0.4) return vec3(0.66, 0.78, 0.60);
	if (r < 0.58) return vec3(0.90, 0.58, 0.55);
	if (r < 0.74) return vec3(0.45, 0.74, 0.78);
	if (r < 0.88) return vec3(0.92, 0.68, 0.30);
	return vec3(0.70, 0.58, 0.86);
}

// uv: metres from the pane's bottom-left corner, size: pane size in metres, dir: view ray in pane space (x right,
// y up, z into the room), seed: per-window random number. Returns the emission colour, w_aa: filter width of uv.
vec3 window_room(vec2 uv, vec2 size, vec3 dir, float seed, float aa) {
	float r0 = wr_hash(seed);
	float r1 = wr_hash(seed + 1.7);
	float r2 = wr_hash(seed + 3.3);
	float r3 = wr_hash(seed + 5.9);
	float r4 = wr_hash(seed + 8.1);
	vec3 wall = wr_palette(r1);
	vec3 lamp_col = mix(vec3(1.0, 0.72, 0.42), vec3(1.0, 0.86, 0.66), r2);
	// a television room now and then: cool flickering light instead of a warm lamp
	bool tv = r3 > 0.9;
	if (tv) {
		lamp_col = vec3(0.45, 0.65, 1.0);
		wall = mix(wall, vec3(0.5, 0.6, 0.8), 0.6);
	}
	float depth = 2.6 + 1.6 * r2;
	vec3 lo = vec3(-0.55, -0.85, 0.0);
	vec3 hi = vec3(size.x + 0.55, size.y + 0.75, depth);
	dir.z = max(dir.z, 0.04);
	vec3 p = vec3(uv, 0.0);
	vec3 inv = 1.0 / dir;
	vec3 tmax = mix((lo - p) * inv, (hi - p) * inv, step(0.0, dir));
	float t = min(tmax.x, min(tmax.y, tmax.z));
	vec3 hit = p + dir * t;
	bool shop = size.x > 2.5;
	vec3 lamp = vec3(size.x * (0.3 + 0.4 * r4), hi.y - 0.12, depth * 0.5);
	if (shop) lamp.x = (floor(hit.x / 1.7) + 0.5) * 1.7;
	vec3 col;
	vec3 base;
	if (t == tmax.z) {
		// back wall: wallpaper tint, a picture and a doorway
		base = wall;
		vec2 q = hit.xy;
		float pic = step(abs(q.x - size.x * (0.25 + 0.5 * r4)) , 0.34) * step(abs(q.y - (size.y * 0.55 + 0.1)), 0.24);
		base = mix(base, base * vec3(0.45, 0.55, 0.7), pic * 0.8);
		float door = step(abs(q.x - size.x * (1.2 - r4)), 0.45) * step(q.y, 1.15);
		base = mix(base, vec3(0.30, 0.18, 0.1), door * step(0.55, r0));
		if (shop) {
			// shelves with goods: a dark shelf band and coloured boxes
			float shelf = step(0.25, q.y) * step(q.y, 1.45);
			vec2 cellq = vec2(floor(q.x / 0.32), floor((q.y - 0.25) / 0.38));
			float hg = wr_hash2(cellq + seed);
			vec3 goods = wr_palette(hg) * (0.5 + 0.5 * wr_hash2(cellq * 1.7));
			float box = step(0.2, hg) * step(fract(q.x / 0.32), 0.82) * step(fract((q.y - 0.25) / 0.38), 0.7);
			base = mix(base, mix(vec3(0.14, 0.09, 0.06), goods, box), shelf);
		}
	} else if (t == tmax.y) {
		base = dir.y > 0.0 ? wall * 1.1 : vec3(0.34, 0.20, 0.11) * (0.8 + 0.4 * step(0.5, fract(hit.x * 5.0)));
	} else {
		base = wall * 0.8;
	}
	float d2 = dot(hit - lamp, hit - lamp);
	float lit = 0.14 + 1.5 / (1.0 + 0.55 * d2);
	if (tv) lit = 0.2 + 0.35 * (0.7 + 0.3 * sin(seed * 9.0)) / (1.0 + 0.2 * d2);
	col = base * lamp_col * lit * 0.32;
	// the lamp itself on the ceiling
	if (t == tmax.y && dir.y > 0.0) {
		float lp = 1.0 - smoothstep(0.1, 0.5, length(hit.xz - lamp.xz));
		col += lamp_col * lp * 0.5;
	}
	// a person standing in the room
	float who = step(0.62, r0) * (1.0 - float(tv) * 0.5);
	if (who > 0.0) {
		float zp = depth * 0.62;
		float tz = zp / dir.z;
		if (tz < t) {
			vec3 pt = p + dir * tz;
			float fx = size.x * (0.2 + 0.6 * r3);
			vec2 d = vec2((pt.x - fx) / 0.2, (pt.y - (lo.y + 0.9)) / 0.78);
			float body = 1.0 - smoothstep(0.85, 1.0, length(d));
			vec2 hd = vec2((pt.x - fx) / 0.12, (pt.y - (lo.y + 1.72)) / 0.13);
			float head = 1.0 - smoothstep(0.85, 1.0, length(hd));
			float s = max(body, head);
			col = mix(col, col * 0.06 + lamp_col * 0.02, s * who);
		}
	}
	// curtains
	float cur = step(0.55, r1 + 0.3 * r4);
	if (cur > 0.0) {
		float cw = size.x * (0.14 + 0.18 * r2);
		float edge = min(uv.x, size.x - uv.x);
		float m = 1.0 - smoothstep(cw - 0.02, cw + 0.02, edge + 0.07 * sin(uv.y * 5.0 + seed));
		vec3 cc = mix(vec3(0.55, 0.12, 0.14), vec3(0.85, 0.74, 0.55), step(0.5, r0));
		if (r4 > 0.7) cc = vec3(0.18, 0.28, 0.5);
		float folds = 0.65 + 0.35 * sin(uv.x * 38.0 + seed);
		col = mix(col, cc * lamp_col * folds * 0.3, m);
	}
	// blinds
	if (r2 < 0.3) {
		float cover = 0.25 + 0.6 * r4;
		float edge = size.y * (1.0 - cover);
		float slat = 0.5 + 0.5 * sin(uv.y * 80.0);
		float fade = clamp(1.0 - aa * 80.0 * 0.5, 0.0, 1.0);
		slat = mix(0.7, slat, fade);
		vec3 bc = wall * lamp_col * 0.5 * (0.45 + 0.55 * slat);
		col = mix(col, bc, step(edge, uv.y));
	}
	return min(col, vec3(0.9));
}

// Flat average of a lit window for sub-pixel distances.
vec3 window_flat(float seed) {
	vec3 wall = wr_palette(wr_hash(seed + 1.7));
	vec3 lamp_col = mix(vec3(1.0, 0.72, 0.42), vec3(1.0, 0.86, 0.66), wr_hash(seed + 3.3));
	if (wr_hash(seed + 5.9) > 0.9) lamp_col = vec3(0.45, 0.65, 1.0);
	return wall * lamp_col * 0.3;
}

float window_on(float seed, float lit_ratio) {
	return step(wr_hash(seed + 0.77), lit_ratio);
}
