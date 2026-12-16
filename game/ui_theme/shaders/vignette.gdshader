shader_type canvas_item;
// Screen-edge tint (alarm: red; knockout: dark red). strength 0..1 darkens the corners, inner is where it starts.
uniform vec4 tint : source_color = vec4(0.9, 0.12, 0.17, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float inner : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(1.0, 0.85) * 2.0;
	float d = smoothstep(inner, 1.25, length(p));
	COLOR = vec4(tint.rgb, d * strength);
}
