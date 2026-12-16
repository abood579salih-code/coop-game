// Rubbery stretched limb: a cylinder whose middle wobbles like a plucked rubber band.
// The mesh runs along local -Z from 0 to 1 (script scales it to the reach length).
// `wobble` 0..1 is set from script; it decays after a snap.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.9, 0.22, 0.27, 1.0);
uniform float wobble = 0.0;
uniform float limb = 1.0; // 1 = arm (wobbles, thins mid-way), 0 = the hand blob (plain sphere)

void vertex() {
	float t = clamp(-VERTEX.z, 0.0, 1.0);
	float env = sin(t * 3.14159);
	VERTEX.x += limb * sin(TIME * 30.0 + t * 9.0) * 0.2 * wobble * env;
	VERTEX.y += limb * cos(TIME * 23.0 + t * 7.0) * 0.1 * wobble * env;
	// a little thinner in the middle, like stretched rubber (still fat enough to read from 8-10 m)
	VERTEX.xy *= 1.0 - limb * 0.3 * env;
}

void fragment() {
	// cartoon stripes along the length + dark outline toward the silhouette
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = tint.rgb * (0.85 + 0.15 * step(0.5, fract(UV.y * 10.0)));
	// bright, hot rim (a light tint of the player colour) instead of a dark outline, so the arm pops off any wall
	vec3 hot = mix(tint.rgb, vec3(1.0), 0.7) * 1.25;
	col = mix(col * 1.1, hot, smoothstep(0.35, 0.65, rim));
	ALBEDO = col;
}
