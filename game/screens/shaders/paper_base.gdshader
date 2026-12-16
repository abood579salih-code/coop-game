shader_type canvas_item;
#include "res://screens/shaders/noise_common.gdshaderinc"
// Yellowed newsprint: fibres, blotchy ageing, darker toward the edges.
uniform vec4 paper : source_color = vec4(0.965, 0.93, 0.80, 1.0);
uniform vec4 aged : source_color = vec4(0.80, 0.64, 0.36, 1.0);
uniform float yellowing = 0.6;
uniform vec2 rect_px = vec2(1160.0, 640.0);

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	float edge = smoothstep(0.30, 0.78, length(c * vec2(1.0, 1.25)));
	float blotch = cs_fbm(uv * vec2(5.0, 3.5) + 3.0);
	float k = clamp(edge * yellowing + (blotch - 0.5) * 0.4, 0.0, 1.0);
	vec3 col = mix(paper.rgb, aged.rgb, k);
	vec2 px = uv * rect_px;
	float fib = cs_vnoise(vec2(px.x * 0.9, px.y * 0.04)) * 0.5 + cs_vnoise(vec2(px.x * 0.05, px.y * 0.8)) * 0.5;
	col *= 0.93 + 0.1 * fib;
	COLOR = vec4(col, 1.0);
}
