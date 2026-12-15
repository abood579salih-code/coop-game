shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Tree foliage cards: alpha-cut leaf sprig texture tinted by vertex colour, smoothed (spherical) vertex normals so a
// clump of cards shades like one soft volume, gentle wind sway weighted by COLOR.a (0 at the trunk, 1 at the tips).
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind : hint_range(0.0, 0.3) = 0.07;
uniform float cutoff : hint_range(0.0, 1.0) = 0.45;

varying vec3 wcol;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a;
	float ph = w.x * 0.45 + w.z * 0.37;
	VERTEX.x += (sin(TIME * 1.25 + ph) + 0.4 * sin(TIME * 2.9 + ph * 2.3)) * wind * k;
	VERTEX.z += (cos(TIME * 1.05 + ph * 1.1) + 0.4 * sin(TIME * 2.3 + ph * 1.9)) * wind * 0.8 * k;
	VERTEX.y += sin(TIME * 1.7 + ph * 1.4) * wind * 0.3 * k;
	wcol = COLOR.rgb;
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALPHA = t.a;
	ALBEDO = wcol * (0.35 + 0.95 * t.r);
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL; // keep the smoothed normal on the back of a card too
	BACKLIGHT = wcol * 0.25;
}
