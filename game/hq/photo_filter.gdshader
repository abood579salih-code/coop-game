shader_type canvas_item;
// Photo mode filters: 0 None, 1 Newsprint (halftone b/w), 2 Mugshot (height chart), 3 Instant (warm, white border),
// 4 Night Edition (blue). Applied as a full-screen ColorRect so the saved PNG carries the look.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform int mode = 0;
uniform vec2 res = vec2(1280.0, 720.0);

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec2 px = SCREEN_UV * res;
	if (mode == 1) {
		float l = luma(c);
		float cell = 7.0;
		mat2 rot = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071));
		vec2 g = rot * px / cell;
		vec2 f = fract(g) - 0.5;
		float r = sqrt(clamp(1.0 - l, 0.0, 1.0)) * 0.72;
		float dotv = smoothstep(r + 0.08, r - 0.08, length(f));
		vec3 paper = vec3(0.949, 0.902, 0.816);
		vec3 ink = vec3(0.11, 0.106, 0.102);
		c = mix(paper, ink, dotv);
	} else if (mode == 2) {
		float l = clamp((luma(c) - 0.5) * 1.5 + 0.55, 0.0, 1.0);
		c = vec3(l);
		// height chart: ticks every 10 cm on the right edge, bold every 50 cm, plus a dark band behind it
		float x = SCREEN_UV.x;
		if (x > 0.86) {
			c *= 0.55;
			float y = (1.0 - SCREEN_UV.y) * 24.0;
			float tick = abs(fract(y) - 0.5);
			float len = (mod(floor(y), 5.0) == 0.0) ? 0.10 : 0.05;
			if (x > 0.86 && x < 0.86 + len && tick > 0.47) c = vec3(0.95);
			if (x > 0.857 && x < 0.862) c = vec3(0.95);
		}
	} else if (mode == 3) {
		c = pow(c, vec3(0.92)) * vec3(1.08, 1.0, 0.86) + vec3(0.03, 0.015, 0.0);
		c = mix(vec3(luma(c)), c, 1.12);
		vec2 d = SCREEN_UV - 0.5;
		c *= 1.0 - dot(d, d) * 0.7;
		// Polaroid frame: 4 percent border, 14 percent chin
		if (SCREEN_UV.x < 0.04 || SCREEN_UV.x > 0.96 || SCREEN_UV.y < 0.04 || SCREEN_UV.y > 0.86) c = vec3(0.96, 0.95, 0.91);
	} else if (mode == 4) {
		float l = luma(c);
		c = mix(vec3(l), c, 0.55) * vec3(0.55, 0.72, 1.25) * 0.85;
		float n = fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453);
		c += (n - 0.5) * 0.035;
	}
	COLOR = vec4(c, 1.0);
}
