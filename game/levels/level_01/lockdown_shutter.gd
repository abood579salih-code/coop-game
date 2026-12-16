class_name LockdownShutter
extends DoodleWall
## Level 01 lockdown (alarm 2, docs/levels/level_01_opening_night.md): a shutter drops across the atrium's two doors (`d_gal_atr`,
## `d_atr_lob`). Phase walks through it (group `phaseable`), a Doodle (or the Big Door fusion) opens a hole like in any DoodleWall,
## and a Grown hero can heave it up for a few seconds. Every peer sets the state from the replicated alarm level, so late joiners
## see the right thing (Level01._refresh_lockdown); nothing else needs an RPC except the heave.

const HEAVE_SECONDS: float = 6.0

var door_id: String = ""
var down: bool = false

var _heaved_until_msec: int = 0


static func make(id: String, at: Vector3, yaw: float) -> LockdownShutter:
	var s: LockdownShutter = LockdownShutter.new()
	s.name = "Shutter_%s" % id
	s.door_id = id
	s.cols = 2
	s.rows = 3
	s.thickness = 0.3
	s.color_name = "red"
	s.position = at
	s.rotation.y = yaw
	return s


func _ready() -> void:
	super()
	add_to_group(&"phaseable")
	var heave: Heave = Heave.new()
	heave.name = "Heave"
	heave.shutter = self
	heave.position = Vector3(0.0, 1.0, 0.0)
	add_child(heave)
	_apply(false)


## Raise or drop it (local; every peer calls this from the alarm level).
func set_down(v: bool) -> void:
	if v == down:
		return
	down = v
	if v and Time.get_ticks_msec() < _heaved_until_msec:
		_apply(false)
	else:
		_apply(v)
	Log.event("lockdown_shutter", {"door": door_id, "down": v})


func _apply(v: bool) -> void:
	visible = v
	collision_layer = 1 if v else 0


@rpc("authority", "call_local", "reliable")
func _heave() -> void:
	_heaved_until_msec = Time.get_ticks_msec() + int(HEAVE_SECONDS * 1000.0)
	_apply(false)
	Log.event("shutter_heaved", {"door": door_id})
	get_tree().create_timer(HEAVE_SECONDS).timeout.connect(func() -> void:
		if down and is_instance_valid(self):
			_apply(true))


## A Grown hero lifts the shutter out of the way for a few seconds.
class Heave extends Interactable:
	var shutter: LockdownShutter

	func _ready() -> void:
		super()
		prompt = "Heave the shutter up"
		interact_range = 3.0

	func can_interact(player: Node3D) -> bool:
		var p: Player = player as Player
		return p != null and shutter != null and shutter.down and p.body_scale > 1.5 \
			and Time.get_ticks_msec() >= shutter._heaved_until_msec

	func interact(_player: Node3D) -> void:
		shutter._heave.rpc()
