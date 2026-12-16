class_name Onboarding
extends RefCounted
## First-launch bookkeeping (docs/UX_DIRECTION.md section 4, "First 3 minutes"). One tiny file in user://: has this
## install been through the name-your-hero choice, and has the cold open been shown. Tests and --host/--join runs never
## see the first-launch card (only the menu does) and never the cold open (Log.enabled).

const PATH: String = "user://onboarding.cfg"


static func _load() -> ConfigFile:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(PATH)
	return cf


static func is_first_launch() -> bool:
	return not bool(_load().get_value("onboarding", "chosen", false))


static func mark_chosen() -> void:
	var cf: ConfigFile = _load()
	cf.set_value("onboarding", "chosen", true)
	cf.save(PATH)


static func cold_open_wanted() -> bool:
	return not Log.enabled and not Cli.has("no-cold-open") and not bool(_load().get_value("onboarding", "cold_open_seen", false))


static func mark_cold_open_seen() -> void:
	var cf: ConfigFile = _load()
	cf.set_value("onboarding", "cold_open_seen", true)
	cf.save(PATH)
