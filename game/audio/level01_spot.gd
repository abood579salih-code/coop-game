class_name Level01Spot
extends Node3D
## Spawns the Level 1 spot emitters (HVAC vents, wall clocks, neon buzz, display cases, freezer, rain and drips, dock
## machinery, wind) listed in levels/level_01/audio_emitters.json. Each is a Node3D at the listed world position with a
## looping AudioStreamPlayer3D made by AudioDirector.emitter() (so it uses the event's file, bus and dB), then given the
## spot's own max_distance / unit_size when the json has them. Child of AudioRooms; freed with it.

const DATA_PATH: String = "res://levels/level_01/audio_emitters.json"

var spots: Array[Node3D] = []


## The emitter rows of the json ([] when missing).
static func load_rows(path: String = DATA_PATH) -> Array:
	return AudioRooms.load_json(path).get("emitters", [])


func _ready() -> void:
	name = "Level01Spots"
	spawn(load_rows())


## Creates one node per row. Returns how many emitters started (0 when audio is off, as in a plain headless run).
func spawn(rows: Array) -> int:
	var d: AudioDirector = AudioDirector.get_instance()
	var made: int = 0
	for row: Dictionary in rows:
		var node: Node3D = Node3D.new()
		node.name = String(row["id"])
		var pos: Array = row["pos"]
		node.position = Vector3(pos[0], pos[1], pos[2])
		node.set_meta(&"room", StringName(row.get("room", "")))
		add_child(node)
		spots.append(node)
		if d == null:
			continue
		var p: AudioStreamPlayer3D = d.emitter(node, StringName(row["event"]), float(row.get("db", 0.0)))
		if p == null:
			continue
		if row.has("max_distance"):
			p.max_distance = float(row["max_distance"])
			p.unit_size = float(row.get("unit_size", p.max_distance / 16.0))
		elif row.has("unit_size"):
			p.unit_size = float(row["unit_size"])
		p.play(randf() * 3.0) # stagger identical loops so two vents never phase together
		made += 1
	return made
