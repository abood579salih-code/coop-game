shader_type canvas_item;
// Comic-book halftone backdrop for menus. Dots grow toward the bottom-left corner.
uniform vec4 base_color : source_color = vec4(0.059, 0.102, 0.227, 1.0);
uniform vec4 dot_color : source_color = vec4(0.110, 0.173, 0.369, 1.0);
uniform float cell = 20.0;
uniform float drift_speed = 6.0;

void fragment() {
	vec2 p = FRAGCOORD.xy + vec2(TIME * drift_speed, 0.0);
	float c = 0.7071;
	vec2 r = vec2(p.x * c - p.y * c, p.x * c + p.y * c);
	vec2 g = mod(r, cell) - cell * 0.5;
	float t = clamp(0.15 + SCREEN_UV.y * 0.75 - SCREEN_UV.x * 0.35, 0.0, 1.0);
	float d = 1.0 - smoothstep(cell * 0.45 * t - 1.0, cell * 0.45 * t, length(g));
	COLOR = mix(base_color, dot_color, d);
}
