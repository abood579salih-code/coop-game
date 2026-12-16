shader_type canvas_item;
// Radial cooldown wipe: dark sector covering the `remaining` fraction, shrinking clockwise from 12 o'clock.
uniform float remaining : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shade : source_color = vec4(0.04, 0.06, 0.14, 0.72);

void fragment() {
	vec2 p = UV - vec2(0.5);
	float a = atan(p.x, -p.y);
	if (a < 0.0) a += 6.28318530718;
	float t = a / 6.28318530718;
	COLOR = vec4(shade.rgb, shade.a * step(1.0 - remaining, t) * step(0.0001, remaining));
}
