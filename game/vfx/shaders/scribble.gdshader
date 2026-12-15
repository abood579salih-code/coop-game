// Crayon-doodle look for Doodle objects. Put on the drawn object's mesh (via material_overlay
// or as its material). Boiling outline: UVs jitter 8 times a second like hand-drawn animation.
// `reveal` 0..1 draws it in (bottom to top), `dissolve` 0..1 erases it.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

uniform vec4 ink : source_color = vec4(0.1, 0.1, 0.18, 1.0);
uniform vec4 fill : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float line_width = 0.06;
// BoxMesh packs its 6 faces into a 3x2 UV atlas; set to (3,2) for boxes, (1,1) for quads/planes.
uniform vec2 atlas = vec2(3.0, 2.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	float frame = floor(TIME * 8.0);
	vec2 j = vec2(hash(vec2(frame, 1.0)), hash(vec2(frame, 7.0))) - 0.5;
	vec2 face = fract(UV * atlas);
	vec2 uv = face + j * 0.012;
	// wobbly edge distance
	float wob = sin(uv.y * 23.0 + frame) * 0.012 + sin(uv.x * 19.0 - frame * 1.3) * 0.012;
	float e = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)) + wob;
	float outline = 1.0 - smoothstep(line_width * 0.6, line_width, e);
	// diagonal crayon hatching
	float hatch = step(0.55, fract((uv.x + uv.y) * 14.0 + hash(vec2(floor((uv.x - uv.y) * 6.0), frame)) * 0.3));
	vec3 col = mix(fill.rgb * (0.92 + 0.08 * hatch), ink.rgb, outline);
	// draw-in and erase
	float n = hash(floor(uv * 24.0) + frame * 0.0);
	if (1.0 - (UV.y * atlas.y - floor(UV.y * atlas.y)) > reveal + 0.02 || n < dissolve) {
		discard;
	}
	ALBEDO = col;
}
