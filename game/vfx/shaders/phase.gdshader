// Ghostly phase shell: fresnel rim + scrolling scanlines + flicker. Put on a sphere/capsule
// slightly bigger than the player. `strength` 0..1 fades it in and out.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.6, 0.4, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lines = smoothstep(0.4, 0.5, fract(wpos.y * 9.0 - TIME * 2.5)) * 0.5;
	float flicker = 0.8 + 0.2 * sin(TIME * 37.0) * sin(TIME * 11.0);
	ALBEDO = tint.rgb * (fres * 1.6 + lines * fres + 0.05) * flicker * strength;
	ALPHA = 1.0;
}
