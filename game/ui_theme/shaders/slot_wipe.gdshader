shader_type canvas_item;
// HUD_STYLE_V2 7.3: ColorRect over a power tile, clipped to the tile. Darkens the uncharged sector.
uniform float charge : hint_range(0.0, 1.0) = 1.0; // 0 just used, 1 ready
uniform float sheen : hint_range(0.0, 1.0) = 0.0;  // tween 0 to 1 over 240 ms on ready
uniform vec4 shade : source_color = vec4(0.04, 0.06, 0.14, 0.82);
void fragment() {
	vec2 p = UV - 0.5;
	float t = fract(atan(p.x, -p.y) / TAU);
	float busy = step(0.001, charge) * step(charge, 0.999);
	float dark = step(charge, t) * step(charge, 0.999);
	float hand = (1.0 - smoothstep(0.0, 0.012, abs(t - charge))) * busy;
	float band = 1.0 - smoothstep(0.0, 0.12, abs((UV.x + UV.y) * 0.5 - sheen));
	band *= step(0.001, sheen) * step(sheen, 0.999);
	vec4 c = vec4(shade.rgb, shade.a * dark);
	c = mix(c, vec4(0.96, 0.72, 0.0, 1.0), hand);    // gold sweep hand
	COLOR = mix(c, vec4(1.0, 0.96, 0.84, 0.85), band);
}
