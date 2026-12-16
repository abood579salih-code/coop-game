shader_type canvas_item;
#include "res://screens/shaders/noise_common.gdshaderinc"
// Grimy station wall: vertical gradient, soft spotlight cone and blotches. Behind the mugshots.
uniform vec4 top_color : source_color = vec4(0.14, 0.20, 0.30, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.05, 0.08, 0.15, 1.0);
uniform float spot = 0.5;
uniform float flash = 0.0;

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top_color.rgb, bottom_color.rgb, uv.y);
	float cone = smoothstep(0.55, 0.0, abs(uv.x - 0.5)) * smoothstep(1.05, 0.0, uv.y);
	col += vec3(0.30, 0.34, 0.40) * cone * spot * 0.35;
	float b = cs_fbm(uv * vec2(9.0, 5.0));
	col *= 0.86 + 0.25 * b;
	// brick courses
	float row = floor(uv.y * 22.0);
	float line = smoothstep(0.03, 0.0, abs(fract(uv.y * 22.0) - 0.0));
	float off = mod(row, 2.0) * 0.5;
	float col_line = smoothstep(0.02, 0.0, abs(fract(uv.x * 18.0 + off) - 0.0));
	col *= 1.0 - 0.18 * max(line, col_line * step(0.0, 1.0));
	col *= 1.0 - 0.5 * smoothstep(0.5, 1.0, length((uv - 0.5) * vec2(1.1, 1.0)));
	col = mix(col, vec3(1.0), flash);
	COLOR = vec4(col, 1.0);
}
