shader_type canvas_item;
// Gold-to-orange comic gradient for logo letters, with a hard highlight split and a sweeping shine.
uniform vec4 top_col : source_color = vec4(1.0, 0.93, 0.42, 1.0);
uniform vec4 mid_col : source_color = vec4(0.96, 0.72, 0.0, 1.0);
uniform vec4 low_col : source_color = vec4(1.0, 0.42, 0.10, 1.0);
uniform float y0 = 0.0;
uniform float height = 200.0;
uniform float letter_x = 0.0;
uniform float shine = -2000.0;
uniform float hit = 0.0;
varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float g = clamp((lp.y - y0) / height, 0.0, 1.0);
	vec3 col = mix(top_col.rgb, mid_col.rgb, smoothstep(0.15, 0.5, g));
	col = mix(col, low_col.rgb, smoothstep(0.52, 0.95, g));
	// comic hard-edge highlight on the upper-left, slanted
	float split = 0.36 - (lp.x * 0.0009);
	col += vec3(0.18, 0.16, 0.05) * (1.0 - smoothstep(split - 0.01, split + 0.01, g));
	// sweeping diagonal shine
	float sx = (lp.x + letter_x) + lp.y * 0.55 - shine;
	col += vec3(1.0, 0.95, 0.75) * (1.0 - smoothstep(0.0, 26.0, abs(sx))) * 0.55;
	col = mix(col, vec3(1.0), hit * 0.8);
	COLOR = vec4(col, COLOR.a);
}
