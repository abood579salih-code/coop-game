shader_type spatial;
// Street-facade windows and shop displays. Quads from MeshKit.pane(): UV = metres from the corner, vertex colour =
// (seed, w/4, h/4). A frame, a mullion, then either a dark pane that reflects the sky or a fake lit room behind glass.
#include "res://art/shaders/window_room.gdshaderinc"

uniform float lit_ratio : hint_range(0.0, 1.0) = 0.62;
uniform float exposure = 0.85;
uniform vec3 frame_color : source_color = vec3(0.04, 0.045, 0.07);

varying vec3 wpos;
varying vec3 wn;
varying flat vec4 vcol;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}

void fragment() {
	vec2 size = vec2(vcol.g, vcol.b) * 4.0;
	float seed = floor(vcol.r * 255.0 + 0.5) * 0.731 + 0.5;
	vec2 uv = UV;
	vec2 aa = fwidth(uv);
	// frame and mullions
	float fm = 0.07;
	float mull = 0.0;
	if (wr_hash(seed + 2.0) > 0.35) {
		mull += 1.0 - smoothstep(0.02, 0.02 + aa.x, abs(uv.x - size.x * 0.5));
	}
	if (wr_hash(seed + 4.0) > 0.5) {
		mull += 1.0 - smoothstep(0.02, 0.02 + aa.y, abs(uv.y - size.y * 0.72));
	}
	float inner = smoothstep(fm, fm + aa.x, uv.x) * smoothstep(fm, fm + aa.y, uv.y)
		* smoothstep(fm, fm + aa.x, size.x - uv.x) * smoothstep(fm, fm + aa.y, size.y - uv.y);
	inner *= 1.0 - clamp(mull, 0.0, 1.0);
	vec3 n = normalize(wn);
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 b = cross(n, t);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 dir = vec3(dot(v, t), dot(v, b), -dot(v, n));
	float on = window_on(seed, lit_ratio);
	vec3 room = window_room(uv, size, dir, seed, max(aa.x, aa.y)) * on * exposure;
	ALBEDO = mix(frame_color, vec3(0.02, 0.03, 0.05), inner);
	EMISSION = room * inner;
	ROUGHNESS = mix(0.55, 0.32, inner);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
