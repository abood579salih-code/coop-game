shader_type canvas_item;
// HUD_STYLE_V2 7.1: dots bleed in from the trailing edge of a plate face; never a uniform fill.
uniform vec4 dot_color : source_color = vec4(0.96, 0.72, 0.0, 0.22);
uniform vec2 px_size = vec2(220.0, 64.0); // this rect's size in px
uniform float cell = 8.0;
uniform float slant = 0.14;               // same value as the plate skew
void fragment() {
	vec2 p = UV * px_size;
	p.x += (p.y - px_size.y * 0.5) * slant;          // lean with the plate
	mat2 rot = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071));
	vec2 g = fract(rot * p / cell) - 0.5;
	float grow = smoothstep(0.0, 1.0, UV.x);         // no dots at the left, big at the right
	float d = 1.0 - smoothstep(grow * 0.5 - 0.08, grow * 0.5, length(g));
	float inside = step(p.x, px_size.x - px_size.y * slant * 0.5); // stop at the slanted end
	COLOR = vec4(dot_color.rgb, dot_color.a * d * inside * step(0.02, grow));
}
