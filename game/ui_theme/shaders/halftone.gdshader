shader_type canvas_item;
// Print-style dot grid laid over a panel background (UX_DIRECTION 2: 12% alpha dot grid).
// Works on StyleBox draws (no texture): put it as the material of the panel, children are unaffected.
uniform vec4 dot_color : source_color = vec4(1.0, 1.0, 1.0, 0.12);
uniform float cell = 9.0;

void fragment() {
	vec2 g = mod(FRAGCOORD.xy, vec2(cell)) - vec2(cell * 0.5);
	float d = 1.0 - smoothstep(cell * 0.26 - 0.7, cell * 0.26, length(g));
	COLOR = vec4(mix(COLOR.rgb, dot_color.rgb, d * dot_color.a), COLOR.a);
}
