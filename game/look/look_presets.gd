class_name LookPresets
extends RefCounted
## Look presets as plain data: LookPass shader uniforms + Environment tweaks. Colours are display-space tints (post-tonemap).
## PRESETS[name] = {shader uniforms...}; ENV[name] = {tonemap_exposure_mul, tonemap_white, saturation, contrast, glow_intensity,
## glow_bloom, fog_color (Color, blended), fog_mix}. The Env values are MULTIPLIERS/OFFSETS on whatever LevelLighting set.

const NAMES: Array[StringName] = [&"neutral", &"street_night", &"museum_gold", &"clockwork_amber", &"abyss_green", &"getaway_red"]

const PRESETS: Dictionary = {
	&"neutral": {
		"intensity": 1.0, "ink_strength": 0.14, "ink_threshold": 0.13, "ink_width": 1.0, "vignette": 0.16, "vignette_softness": 0.8,
		"aberration": 0.0008, "grain": 0.012, "shadow_tint": Color(0.82, 0.86, 0.95), "highlight_tint": Color(1.0, 0.96, 0.90),
		"split_tone": 0.15, "saturation": 1.0, "contrast": 1.0,
	},
	&"street_night": { # cool blue shadows, sodium warm highlights
		"intensity": 1.0, "ink_strength": 0.20, "ink_threshold": 0.13, "ink_width": 1.0, "vignette": 0.22, "vignette_softness": 0.75,
		"aberration": 0.0010, "grain": 0.016, "shadow_tint": Color(0.42, 0.56, 1.0), "highlight_tint": Color(1.0, 0.76, 0.46),
		"split_tone": 0.38, "saturation": 1.05, "contrast": 1.05,
	},
	&"museum_gold": { # L1 The Collector: warm gold, rich
		"intensity": 1.0, "ink_strength": 0.18, "ink_threshold": 0.13, "ink_width": 1.0, "vignette": 0.24, "vignette_softness": 0.8,
		"aberration": 0.0009, "grain": 0.012, "shadow_tint": Color(0.60, 0.46, 0.55), "highlight_tint": Color(1.0, 0.82, 0.42),
		"split_tone": 0.45, "saturation": 1.10, "contrast": 1.06,
	},
	&"clockwork_amber": { # L2 Madame Minute: amber/brass, teal shadows
		"intensity": 1.0, "ink_strength": 0.20, "ink_threshold": 0.13, "ink_width": 1.0, "vignette": 0.26, "vignette_softness": 0.75,
		"aberration": 0.0011, "grain": 0.016, "shadow_tint": Color(0.18, 0.52, 0.70), "highlight_tint": Color(1.0, 0.68, 0.26),
		"split_tone": 0.45, "saturation": 1.08, "contrast": 1.08,
	},
	&"abyss_green": { # L3 Leviathan: deep green-blue murk, acid accents
		"intensity": 1.0, "ink_strength": 0.22, "ink_threshold": 0.13, "ink_width": 1.0, "vignette": 0.34, "vignette_softness": 0.7,
		"aberration": 0.0016, "grain": 0.022, "shadow_tint": Color(0.10, 0.50, 0.50), "highlight_tint": Color(0.72, 1.0, 0.38),
		"split_tone": 0.55, "saturation": 1.05, "contrast": 1.10,
	},
	&"getaway_red": {
		"intensity": 1.0, "ink_strength": 0.24, "ink_threshold": 0.13, "ink_width": 1.0, "vignette": 0.34, "vignette_softness": 0.65,
		"aberration": 0.0018, "grain": 0.020, "shadow_tint": Color(0.55, 0.22, 0.40), "highlight_tint": Color(1.0, 0.55, 0.36),
		"split_tone": 0.45, "saturation": 1.10, "contrast": 1.10,
	},
}

const ENV: Dictionary = {
	&"neutral": {"exposure_mul": 1.0, "white": 7.0, "saturation": 1.0, "contrast": 1.0, "glow_intensity": 1.0, "glow_bloom": 0.08, "fog_color": Color(0.5, 0.55, 0.65), "fog_mix": 0.0},
	&"street_night": {"exposure_mul": 1.0, "white": 7.0, "saturation": 1.06, "contrast": 1.04, "glow_intensity": 0.9, "glow_bloom": 0.10, "fog_color": Color(0.10, 0.15, 0.30), "fog_mix": 0.25},
	&"museum_gold": {"exposure_mul": 1.04, "white": 6.5, "saturation": 1.08, "contrast": 1.04, "glow_intensity": 1.0, "glow_bloom": 0.12, "fog_color": Color(0.28, 0.20, 0.14), "fog_mix": 0.25},
	&"clockwork_amber": {"exposure_mul": 1.0, "white": 6.5, "saturation": 1.08, "contrast": 1.06, "glow_intensity": 1.1, "glow_bloom": 0.12, "fog_color": Color(0.20, 0.17, 0.10), "fog_mix": 0.35},
	&"abyss_green": {"exposure_mul": 0.95, "white": 6.0, "saturation": 1.05, "contrast": 1.08, "glow_intensity": 1.2, "glow_bloom": 0.14, "fog_color": Color(0.03, 0.15, 0.14), "fog_mix": 0.5},
	&"getaway_red": {"exposure_mul": 1.0, "white": 6.5, "saturation": 1.10, "contrast": 1.08, "glow_intensity": 1.1, "glow_bloom": 0.12, "fog_color": Color(0.22, 0.05, 0.08), "fog_mix": 0.35},
}


static func get_preset(name: StringName) -> Dictionary:
	return PRESETS.get(name, PRESETS[&"neutral"])


## Environment adjustments as DATA (see ENV doc above).
static func environment_tweaks(name: StringName) -> Dictionary:
	return ENV.get(name, ENV[&"neutral"])


## Call AFTER LevelLighting.apply. strength 0..1 blends toward the preset; multiplies existing exposure/saturation/contrast
## rather than replacing them, and nudges fog colour. Safe to call once per level (it does not stack: keeps originals in meta).
static func apply_environment(env: Environment, name: StringName, strength: float = 1.0) -> void:
	if env == null:
		return
	if not env.has_meta(&"look_base"):
		env.set_meta(&"look_base", {
			"exposure": env.tonemap_exposure, "white": env.tonemap_white, "sat": env.adjustment_saturation,
			"con": env.adjustment_contrast, "glow": env.glow_intensity, "bloom": env.glow_bloom, "fog": env.fog_light_color,
		})
	var b: Dictionary = env.get_meta(&"look_base")
	var t: Dictionary = environment_tweaks(name)
	var s: float = clampf(strength, 0.0, 1.0)
	env.tonemap_exposure = lerpf(b.exposure, b.exposure * t.exposure_mul, s)
	env.tonemap_white = lerpf(b.white, t.white, s)
	env.adjustment_enabled = true
	env.adjustment_saturation = lerpf(b.sat, b.sat * t.saturation, s)
	env.adjustment_contrast = lerpf(b.con, b.con * t.contrast, s)
	env.glow_intensity = lerpf(b.glow, b.glow * t.glow_intensity, s)
	env.glow_bloom = lerpf(b.bloom, maxf(b.bloom, t.glow_bloom), s)
	env.fog_light_color = (b.fog as Color).lerp(t.fog_color, s * t.fog_mix)
