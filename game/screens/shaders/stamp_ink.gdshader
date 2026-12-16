shader_type canvas_item;
#include "res://screens/shaders/noise_common.gdshaderinc"
// Rubber-stamp ink: worn, uneven coverage. Noise is in local space so it stays glued to the stamp while it rotates and scales.
uniform float wear = 0.30;
uniform float noise_scale = 0.05;
varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float n = cs_fbm(lp * noise_scale);
	float fine = cs_hash(floor(lp * 0.7));
	float cover = n * 0.85 + fine * 0.25;
	float keep = smoothstep(wear - 0.06, wear + 0.10, cover);
	vec4 c = COLOR;
	c.rgb *= 0.82 + 0.3 * cs_fbm(lp * noise_scale * 2.0 + 7.0);
	c.a *= keep;
	COLOR = c;
}
