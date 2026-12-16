shader_type canvas_item;
render_mode unshaded, blend_disabled;
// CAPERS signature look: ink edges, split-tone, vignette, edge aberration, grain. One full-screen pass, 9 taps (Sobel) + 2 aberration taps.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;

uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.22;
uniform float ink_threshold : hint_range(0.0, 0.5) = 0.13;
uniform float ink_width : hint_range(0.5, 3.0) = 1.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.22;
uniform float vignette_softness : hint_range(0.1, 1.5) = 0.75;
uniform float aberration : hint_range(0.0, 0.01) = 0.0010;
uniform float grain : hint_range(0.0, 0.2) = 0.018;
uniform vec3 shadow_tint : source_color = vec3(0.50, 0.62, 0.95);
uniform vec3 highlight_tint : source_color = vec3(1.0, 0.82, 0.58);
uniform float split_tone : hint_range(0.0, 1.0) = 0.22;
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform float contrast : hint_range(0.5, 1.5) = 1.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.1, 0.08);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float slowmo : hint_range(0.0, 1.0) = 0.0;
uniform float kick : hint_range(0.0, 1.0) = 0.0;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 c = uv - 0.5;
	float r2 = dot(c * vec2(1.0, 0.7), c * vec2(1.0, 0.7)) * 4.0; // 0 centre, ~1 corner
	float ab = (aberration + kick * 0.006) * r2;
	vec3 col;
	col.r = texture(screen_tex, uv + c * ab * 2.0).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - c * ab * 2.0).b;
	vec3 base = col;

	// Ink edges: Sobel on luma, thin, only where contrast is real. Darkens, never outlines in black.
	if (ink_strength > 0.001) {
		vec2 o = px * ink_width;
		float tl = luma(textureLod(screen_tex, uv + vec2(-o.x, -o.y), 0.0).rgb);
		float t  = luma(textureLod(screen_tex, uv + vec2(0.0, -o.y), 0.0).rgb);
		float tr = luma(textureLod(screen_tex, uv + vec2(o.x, -o.y), 0.0).rgb);
		float l  = luma(textureLod(screen_tex, uv + vec2(-o.x, 0.0), 0.0).rgb);
		float rr = luma(textureLod(screen_tex, uv + vec2(o.x, 0.0), 0.0).rgb);
		float bl = luma(textureLod(screen_tex, uv + vec2(-o.x, o.y), 0.0).rgb);
		float b  = luma(textureLod(screen_tex, uv + vec2(0.0, o.y), 0.0).rgb);
		float br = luma(textureLod(screen_tex, uv + vec2(o.x, o.y), 0.0).rgb);
		float gx = (tr + 2.0 * rr + br) - (tl + 2.0 * l + bl);
		float gy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr);
		float e = sqrt(gx * gx + gy * gy);
		// log-ish response so dark edges (night) still register but bright blooms do not explode
		float m = smoothstep(ink_threshold, ink_threshold + 0.30, e / (0.35 + luma(base)));
		col *= 1.0 - m * ink_strength;
	}

	// Slow-mo: desaturate, cool, heavier vignette (applied through the shared terms below).
	float g = luma(col);
	float sat = mix(saturation, 0.35, slowmo);
	col = mix(vec3(g), col, sat);

	// Contrast around mid grey (display space, after tonemap).
	col = (col - 0.5) * contrast + 0.5;

	// Split toning: cool shadows, warm highlights. Tints are luma-normalised so toning shifts hue, not brightness.
	float l2 = clamp(luma(col), 0.0, 1.0);
	vec3 sh = shadow_tint / max(luma(shadow_tint), 0.05);
	vec3 hi = highlight_tint / max(luma(highlight_tint), 0.05);
	vec3 tone = mix(sh, hi, smoothstep(0.15, 0.75, l2));
	col = mix(col, col * tone, split_tone);

	// Vignette
	float v = smoothstep(0.15, 0.15 + vignette_softness, r2);
	float vg = vignette + slowmo * 0.28 + flash * 0.1;
	col *= 1.0 - v * vg;

	// Alarm flash grade: red wash, strongest at edges.
	col = mix(col, col * (vec3(0.55) + flash_color * 0.9) + flash_color * 0.04 * flash, flash * (0.45 + 0.4 * v));

	// Grain (luma-weighted: mostly in midtones/shadows, animated by TIME)
	float n = hash12(FRAGCOORD.xy + fract(TIME * 7.13) * 311.0) - 0.5;
	col += n * grain * (1.0 - 0.6 * clamp(luma(col), 0.0, 1.0));

	COLOR = vec4(mix(base, col, intensity), 1.0);
}
