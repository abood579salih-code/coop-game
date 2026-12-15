shader_type spatial;
// Fresnel rim for character readability. Used as material_overlay: additive, unshaded, no depth write.
render_mode blend_add, unshaded, depth_draw_never, cull_back, fog_disabled;

uniform vec4 rim_color : source_color = vec4(0.75, 0.88, 1.0, 1.0);
uniform float strength : hint_range(0.0, 3.0) = 1.0;
uniform float power : hint_range(0.5, 8.0) = 3.0;

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), power);
	ALBEDO = rim_color.rgb * f * strength * 0.5;
}
