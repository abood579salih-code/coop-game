shader_type canvas_item;
// Newsprint halftone: samples the photo at each dot centre and prints a dot sized by darkness.
// Works on any texture (the code-drawn scene or a real screenshot).
uniform vec2 rect_px = vec2(420.0, 270.0);
uniform float cell = 5.0;
uniform vec4 ink : source_color = vec4(0.10, 0.08, 0.13, 1.0);
uniform vec4 paper : source_color = vec4(0.96, 0.92, 0.80, 1.0);
uniform float sepia = 0.0;
uniform float tint_amount = 0.75;
uniform float contrast = 1.15;

void fragment() {
	float ang = 0.7853982;
	mat2 R = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
	vec2 p = UV * rect_px;
	vec2 g = (R * p) / cell;
	vec2 f = fract(g) - 0.5;
	vec2 id = floor(g) + 0.5;
	vec2 cp = transpose(R) * (id * cell);
	vec3 s = texture(TEXTURE, clamp(cp / rect_px, vec2(0.0), vec2(1.0))).rgb;
	float l = dot(s, vec3(0.299, 0.587, 0.114));
	l = clamp((l - 0.5) * contrast + 0.5, 0.0, 1.0);
	l = pow(l, 0.8);
	float r = sqrt(1.0 - l) * 0.62;
	float d = 1.0 - smoothstep(r - 0.07, r + 0.07, length(f));
	vec3 sep = vec3(0.34, 0.22, 0.12);
	vec3 dot_col = mix(ink.rgb, s * 0.5, tint_amount);
	dot_col = mix(dot_col, sep, sepia);
	vec3 base = mix(paper.rgb, paper.rgb * vec3(1.0, 0.93, 0.80), sepia);
	// faint wash of the original colour under the dots keeps the photo readable
	base = mix(base, mix(base, s, 0.9), 0.55 * (1.0 - sepia));
	COLOR = vec4(mix(base, dot_col, d), 1.0);
}
