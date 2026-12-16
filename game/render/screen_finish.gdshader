shader_type canvas_item;
// Final film pass: vignette, fine grain, optional edge chromatic aberration. Runs on the finished (tonemapped) image, so
// the values are in display space. One fullscreen read of the screen texture.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float grain : hint_range(0.0, 0.1) = 0.025;
uniform float vignette : hint_range(0.0, 1.0) = 0.15;
uniform float aberration : hint_range(0.0, 0.01) = 0.0015;
uniform float alarm : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - vec2(0.5);
	float r2 = dot(d * vec2(1.0, 0.8), d * vec2(1.0, 0.8));
	vec2 off = d * r2 * aberration * 6.0;
	vec3 c;
	c.r = texture(screen_tex, uv + off).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - off).b;
	float v = smoothstep(0.10, 0.62, r2 * 2.2);
	c *= 1.0 - v * (vignette + 0.10 * alarm);
	c = mix(c, c * vec3(1.0, 0.62, 0.62), v * alarm * 0.5);
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	float n = hash(FRAGCOORD.xy + fract(TIME * 7.13) * 311.0) - 0.5;
	c += n * grain * (1.0 - 0.6 * luma);
	COLOR = vec4(c, 1.0);
}
