shader_type canvas_item;
// Clockwise progress ring (hold-to-interact, ping life, collapse watch). progress 0..1 starts at 12 o'clock.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fill_color : source_color = vec4(0.96, 0.72, 0.0, 1.0);
uniform vec4 back_color : source_color = vec4(0.04, 0.06, 0.14, 0.9);
uniform float inner : hint_range(0.0, 1.0) = 0.74;
uniform bool drain = false;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0;
	float a = atan(p.x, -p.y);
	if (a < 0.0) a += 6.28318530718;
	float t = a / 6.28318530718;
	float edge = 0.015;
	float ring = smoothstep(inner - edge, inner, r) * (1.0 - smoothstep(1.0 - edge, 1.0, r));
	float on = drain ? step(t, progress) : step(t, progress);
	COLOR = vec4(mix(back_color.rgb, fill_color.rgb, on), mix(back_color.a, fill_color.a, on)) * vec4(1.0, 1.0, 1.0, ring);
}
