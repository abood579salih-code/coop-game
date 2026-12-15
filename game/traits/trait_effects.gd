class_name TraitEffects
extends RefCounted
## Read-only lookup of what a rolled trait set does to the run. Other systems read this; nothing here changes them.
## Usage: `var fx := TraitEffects.for_traits(traits)`; `guard.detect_range *= fx.detect_mult`; `if fx.monologue_immune: ...`
##
## Combine rule per key: names ending _mult multiply, bools OR, "darkness" takes the max, everything else adds.

const DEFAULTS: Dictionary = {
	"detect_mult": 1.0, ## guard vision range/speed multiplier (Night Owl night vision, Paranoid alertness)
	"patrol_gap_mult": 1.0, ## 0.0 = guards never leave gaps (Insomniac)
	"guard_react_mult": 1.0, ## reaction time multiplier, >1 = slower (Insomniac: tired)
	"monologue_immune": false, ## true = Monologue.start() is refused (Insomniac)
	"monologue_bonus_s": 0.0, ## extra seconds from flattery (Vain)
	"loot_in_view": false, ## best loot sits in plain sight in the middle of a room (Show-off)
	"alarm_fanfare": false, ## alarm sounds a fanfare (Show-off)
	"vault_extra_guard_per_alarm": 0,
	"extra_cameras": 0, ## Paranoid
	"door_recheck_s": 0.0, ## 0 = guards do not recheck doors
	"lockdown_noise_threshold": 0.0, ## 0 = no noise lockdown
	"darkness": 0.0, ## 0..1 lair darkness (Night Owl)
	"guard_night_vision": false,
	"eta_bonus_s": 0.0, ## added to the villain's ETA clock (negative = he is home sooner)
	"pet_count": 0, ## Pet Lover
	"pet_sniff_radius_m": 0.0,
	"treat_bribe_s": 0.0,
	"mirror_count": 0, ## Vain
	"guard_hair_stall_s": 0.0,
}


## Combined effects for a trait list (Array of StringName/String). Always contains every key in DEFAULTS.
static func for_traits(traits: Array) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	for t: Variant in traits:
		var fx: Dictionary = TraitClues.get_trait(StringName(t)).get("effects", {})
		for k: String in fx:
			out[k] = _combine(k, out.get(k), fx[k])
	for k: String in DEFAULTS: ## JSON numbers are floats; keep int-typed keys int
		if DEFAULTS[k] is int:
			out[k] = int(out[k])
	return out


static func _combine(key: String, cur: Variant, add: Variant) -> Variant:
	if cur == null:
		return add
	if add is bool:
		return bool(cur) or bool(add)
	if key.ends_with("_mult"):
		return float(cur) * float(add)
	if key == "darkness":
		return maxf(float(cur), float(add))
	if cur is int and add is int:
		return int(cur) + int(add)
	return float(cur) + float(add)
