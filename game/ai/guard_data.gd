class_name GuardData
extends RefCounted
## Turns the level JSON (docs/levels/*.json, "guards" array) into guard defs for GuardBrain.configure().
##
## Per guard: id, name, floor, start [col,row], route [[col,row]...] (looped), wait_s {"col,row": seconds},
## speed_mps, look_sweep_deg, look_period_s. Optional extras this module understands:
## facing_deg (0 = -Z/north, 180 = south, default 180), sneeze_period_s + sneeze_s (blind window), likes ["snack"], show_cone (bool, default true; false hides the floor wedge, meter and marks stay).

static func load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}

static func cell_to_world(cell: Array, cell_m: float, y: float) -> Vector3:
	return Vector3((float(cell[0]) + 0.5) * cell_m, y, (float(cell[1]) + 0.5) * cell_m)

static func defs_from_level(level: Dictionary) -> Array:
	var units: Dictionary = level.get("units", {})
	var cell_m: float = float(units.get("cell_m", 2.0))
	var floors: Dictionary = units.get("floors", {"ground": 0.0})
	var defs: Array = []
	for g: Dictionary in level.get("guards", []):
		var y: float = float(floors.get(g.get("floor", "ground"), 0.0))
		var wait_s: Dictionary = g.get("wait_s", {})
		var route := PackedVector3Array()
		var waits := PackedFloat32Array()
		for cell: Array in g.get("route", []):
			route.append(cell_to_world(cell, cell_m, y))
			waits.append(float(wait_s.get("%d,%d" % [int(cell[0]), int(cell[1])], 0.0)))
		var likes: Array = []
		for k: Variant in g.get("likes", []):
			likes.append(StringName(str(k)))
		defs.append({
			"id": StringName(str(g.get("id", "g%d" % defs.size()))),
			"name": str(g.get("name", "Guard")),
			"pos": cell_to_world(g.get("start", [0, 0]), cell_m, y),
			"route": route,
			"waits": waits,
			"speed": float(g.get("speed_mps", 2.0)),
			"facing_deg": float(g.get("facing_deg", 180.0)),
			"sweep_deg": float(g.get("look_sweep_deg", 0.0)),
			"sweep_period": float(g.get("look_period_s", 6.0)),
			"blind_period": float(g.get("sneeze_period_s", 0.0)),
			"blind_time": float(g.get("sneeze_s", 0.0)),
			"likes": likes,
			"show_cone": bool(g.get("show_cone", true)),
		})
	return defs
