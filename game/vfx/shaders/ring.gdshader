// Flat ground shockwave ring. Drive `progress` 0..1 from script; mesh is a PlaneMesh.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float thickness = 0.12;
uniform float segments = 0.0; // >0 gives a dashed, cartoon ring
uniform float fade_start : hint_range(0.0, 1.0) = 0.0; // progress at which the ring starts to fade (0 = fades from the start)
uniform float gain = 2.0; // brightness

void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p) * 2.0;
	float r = progress;
	float band = smoothstep(r - thickness, r, d) * (1.0 - smoothstep(r, r + thickness * 0.4, d));
	if (segments > 0.0) {
		float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
		band *= step(0.35, fract(ang * segments));
	}
	float fade = 1.0 - smoothstep(fade_start, 1.0, progress);
	ALBEDO = tint.rgb * band * fade * gain;
	ALPHA = 1.0;
}
