shader_type canvas_item;
// Rotating gold sunburst for the victory screen.
uniform vec2 center = vec2(0.5, 0.28);
uniform float aspect = 1.7778;
uniform float rays = 16.0;
uniform float speed = 0.02;
uniform vec4 base_color : source_color = vec4(0.059, 0.102, 0.227, 1.0);
uniform vec4 ray_color : source_color = vec4(0.96, 0.72, 0.0, 1.0);
uniform float intensity = 0.55;

void fragment() {
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float a = atan(p.y, p.x) / 6.2831853 + TIME * speed;
	float w = fract(a * rays);
	float ray = smoothstep(0.0, 0.012, w) * (1.0 - smoothstep(0.488, 0.5, w));
	float d = length(p);
	float fall = smoothstep(1.35, 0.05, d);
	float glow = smoothstep(0.75, 0.0, d);
	vec3 col = base_color.rgb;
	col = mix(col, ray_color.rgb, ray * fall * intensity);
	col = mix(col, vec3(1.0, 0.86, 0.35), glow * glow * 0.55);
	// vignette
	col *= 1.0 - 0.45 * smoothstep(0.55, 1.1, length((UV - 0.5) * vec2(1.2, 1.0)));
	COLOR = vec4(col, 1.0);
}
