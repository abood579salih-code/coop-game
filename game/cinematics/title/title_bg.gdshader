shader_type canvas_item;
// CAPERS title backdrop: night-sky gradient, rotating comic speed rays behind the logo, drifting halftone, vignette.
uniform vec4 sky_top : source_color = vec4(0.035, 0.055, 0.15, 1.0);
uniform vec4 sky_mid : source_color = vec4(0.10, 0.12, 0.30, 1.0);
uniform vec4 sky_low : source_color = vec4(0.42, 0.17, 0.38, 1.0);
uniform vec4 ray_color : source_color = vec4(0.96, 0.72, 0.0, 1.0);
uniform vec2 burst_center = vec2(0.5, 0.42);
uniform float burst : hint_range(0.0, 1.0) = 0.0;
uniform float ray_count = 22.0;
uniform float px_scale = 1.0;
uniform float aspect = 1.7778;
uniform float pulse = 0.0;

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(sky_top.rgb, sky_mid.rgb, smoothstep(0.0, 0.55, uv.y));
	col = mix(col, sky_low.rgb, smoothstep(0.55, 1.0, uv.y));
	vec2 p = (uv - burst_center) * vec2(aspect, 1.0);
	float r = length(p);
	float ang = atan(p.y, p.x) / 6.2831853;
	// speed rays, alternating wedges, slowly turning; fade with distance
	float w = fract(ang * ray_count + TIME * 0.015);
	float ray = smoothstep(0.0, 0.04, w) * (1.0 - smoothstep(0.46, 0.5, w));
	float ray_mask = ray * (1.0 - smoothstep(0.15, 1.1, r)) * (0.10 + 0.9 * burst);
	col = mix(col, ray_color.rgb * 0.62, ray_mask * (0.20 + 0.10 * pulse));
	// warm glow behind the logo
	col += vec3(0.55, 0.28, 0.05) * exp(-r * 3.2) * (0.25 + 0.45 * burst + 0.15 * pulse);
	// halftone dots: rotated grid, bigger toward the screen edges and bottom
	float cell = 22.0 * px_scale;
	vec2 fc = FRAGCOORD.xy + vec2(TIME * 5.0 * px_scale, TIME * -2.0 * px_scale);
	float c = 0.7071;
	vec2 rr = vec2(fc.x * c - fc.y * c, fc.x * c + fc.y * c);
	vec2 g = mod(rr, cell) - cell * 0.5;
	float t = clamp(0.05 + smoothstep(0.25, 1.15, r) * 0.7 + uv.y * 0.15, 0.0, 1.0);
	float d = 1.0 - smoothstep(cell * 0.42 * t - 1.0, cell * 0.42 * t, length(g));
	col = mix(col, col + vec3(0.07, 0.09, 0.22), d * 0.9);
	// vignette
	float vg = smoothstep(0.35, 1.25, length((uv - 0.5) * vec2(aspect * 0.8, 1.0)));
	col *= 1.0 - vg * 0.55;
	COLOR = vec4(col, 1.0);
}
