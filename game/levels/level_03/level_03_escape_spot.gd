class_name Level03EscapeSpot
extends EscapeSpot
## Level 03's two plant spots. Tug Mildred (kind "car"): RIDE_IN only, and her shanty horn gives Gerald +10 noise.
## The crane (kind "zipline"): planted from the deck, so it also works after entry (CAPER). One plant per run.

var start_noise: float = 0.0


func can_interact(_player: Node3D) -> bool:
	if Game.planted_escape != "":
		return false
	return Game.phase == Game.Phase.RIDE_IN or (kind == "zipline" and Game.phase == Game.Phase.CAPER)


func interact(player: Node3D) -> void:
	super(player)
	var level: Level03 = get_parent() as Level03
	if level != null and start_noise > 0.0:
		level.gerald.add_noise(start_noise, global_position, "tug_start")


func _refresh(planted: String) -> void:
	super(planted)
	_label.text = _label.text.replace("GETAWAY CAR", "TUG MILDRED").replace("ZIPLINE ANCHOR", "CRANE NET")
