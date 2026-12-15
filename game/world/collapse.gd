class_name Collapse
extends Node
## Getaway countdown (host) plus the scripted order in which lair floor sections fall.
## Starts when Game.phase becomes GETAWAY. Duration: 90 s, or `--collapse-seconds=N` (tests). Timer 0 first -> LOST.
## Sections are {name: String, nodes: Array[Node3D], at: float (fraction of the total time)}, identical on every peer.

signal section_fell(section_name: String)

const DEFAULT_SECONDS: float = 90.0
const WARN_TIME: float = 1.2 ## the section shakes before it drops
const FALL_TIME: float = 1.6
const FALL_DEPTH: float = 20.0
const SYNC_INTERVAL: float = 0.2

var total: float = DEFAULT_SECONDS
var sections: Array[Dictionary] = []

var _running: bool = false
var _elapsed: float = 0.0
var _next: int = 0
var _sync_accum: float = 0.0


func _ready() -> void:
	total = float(Cli.get_value("collapse-seconds", str(DEFAULT_SECONDS)))
	if total <= 0.0:
		total = DEFAULT_SECONDS
	Game.phase_changed.connect(_on_phase)


func setup(new_sections: Array[Dictionary]) -> void:
	sections = new_sections
	sections.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))


func _is_host() -> bool:
	return not Net.is_online or multiplayer.is_server()


func _on_phase(p: Game.Phase) -> void:
	if p == Game.Phase.GETAWAY and _is_host() and not _running:
		_running = true
		_elapsed = 0.0
		_next = 0
		_sync_accum = 0.0
		Game.set_collapse_time_left(total)
		Log.event("collapse_started", {"seconds": total})


func _physics_process(delta: float) -> void:
	if not _running:
		return
	if Game.phase != Game.Phase.GETAWAY:
		_running = false
		return
	_elapsed += delta
	_sync_accum += delta
	if _sync_accum >= SYNC_INTERVAL:
		_sync_accum = 0.0
		Game.set_collapse_time_left(maxf(total - _elapsed, 0.0))
	while _next < sections.size() and _elapsed >= float(sections[_next]["at"]) * total:
		_fall.rpc(_next)
		_next += 1
	if _elapsed >= total:
		_running = false
		Game.set_collapse_time_left(0.0)
		Log.event("collapse_expired")
		Game.set_phase(Game.Phase.LOST)


@rpc("authority", "call_local", "reliable")
func _fall(idx: int) -> void:
	if idx < 0 or idx >= sections.size():
		return
	var sec: Dictionary = sections[idx]
	Log.event("collapse_section", {"name": String(sec["name"]), "index": idx})
	Sfx.play_at(&"collapse", (sec["nodes"][0] as Node3D).global_position if not (sec["nodes"] as Array).is_empty() and is_instance_valid(sec["nodes"][0]) else Vector3.ZERO)
	for n: Node3D in sec["nodes"]:
		if is_instance_valid(n):
			var base_x: float = n.position.x
			var tw: Tween = n.create_tween()
			tw.tween_method(func(v: float) -> void:
				if is_instance_valid(n):
					n.position.x = base_x + sin(v * 70.0) * 0.05, 0.0, WARN_TIME, WARN_TIME)
	get_tree().create_timer(WARN_TIME).timeout.connect(_drop.bind(idx))


func _drop(idx: int) -> void:
	var sec: Dictionary = sections[idx]
	for n: Node3D in sec["nodes"]:
		if not is_instance_valid(n):
			continue
		var body: CollisionObject3D = n as CollisionObject3D
		if body != null:
			body.set_deferred("collision_layer", 0)
			body.set_deferred("collision_mask", 0)
		var tw: Tween = n.create_tween()
		tw.tween_property(n, "position:y", n.position.y - FALL_DEPTH, FALL_TIME).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(n):
				n.visible = false)
	section_fell.emit(String(sec["name"]))
