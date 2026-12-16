shader_type canvas_item;
// HUD_STYLE_V2 7.4: damage, alarm and KO vignette (replaces vignette.gdshader). Outer 10% of each side only.
uniform vec4 tint : source_color = vec4(0.90, 0.22, 0.27, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec2 px_size = vec2(1920.0, 1080.0);
uniform float cell = 14.0;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float v = smoothstep(0.80, 1.0, max(q.x, q.y)) * amount;
	mat2 rot = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071));
	vec2 g = fract(rot * (UV * px_size) / cell) - 0.5;
	float d = 1.0 - smoothstep(v * 0.75 - 0.06, v * 0.75, length(g));
	COLOR = vec4(tint.rgb, d * step(0.01, v) * 0.9);
}
