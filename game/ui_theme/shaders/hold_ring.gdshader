shader_type canvas_item;
// HUD_STYLE_V2 7.2: hold ring, ping life, timer ring. Fills clockwise from 12 o'clock.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fill_color : source_color = vec4(0.96, 0.72, 0.0, 1.0);
uniform vec4 track_color : source_color = vec4(0.04, 0.06, 0.14, 0.96);
uniform float inner = 0.76;
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float t = fract(atan(p.x, -p.y) / TAU);          // 0 at 12 o'clock, clockwise
	float aa = fwidth(r) * 1.5;
	float body = smoothstep(inner - aa, inner, r) * (1.0 - smoothstep(1.0 - aa, 1.0, r));
	float core = smoothstep(inner + 0.05 - aa, inner + 0.05, r) * (1.0 - smoothstep(0.95 - aa, 0.95, r));
	float on = step(t, progress) * core;
	vec3 lit = mix(fill_color.rgb, vec3(1.0, 0.96, 0.84), flash);
	COLOR = vec4(mix(track_color.rgb, lit, on), body * mix(track_color.a, 1.0, on));
}
