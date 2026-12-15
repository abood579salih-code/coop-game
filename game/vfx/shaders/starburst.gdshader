// Comic "POW" starburst for the high-five fusion. Billboarded quad. Two colours (both players),
// spiky rim, halftone dots inside. Drive `progress` 0..1 from script.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color_a : source_color = vec4(0.9, 0.22, 0.27, 1.0);
uniform vec4 color_b : source_color = vec4(0.96, 0.72, 0.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float spikes = 12.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float ang = atan(p.y, p.x);
	float r = length(p);
	float grow = 1.0 - pow(1.0 - min(progress * 3.0, 1.0), 3.0); // pops out fast
	float spike = 0.62 + 0.3 * abs(fract(ang / 6.2831853 * spikes) * 2.0 - 1.0);
	float outer = spike * grow;
	float inner = outer * 0.78;
	if (r > outer) { discard; }
	// halftone dots
	vec2 cell = fract(UV * 18.0) - 0.5;
	float dot_r = 0.15 + 0.3 * r;
	float dots = step(length(cell), dot_r);
	vec3 col = r > inner ? vec3(0.08, 0.08, 0.12) : mix(color_b.rgb, color_a.rgb, dots * 0.6 + step(0.0, p.x) * 0.0);
	if (r < inner && r > inner * 0.86) { col = color_a.rgb; }
	float fade = 1.0 - smoothstep(0.7, 1.0, progress);
	ALBEDO = col;
	ALPHA = fade;
}
