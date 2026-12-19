class_name World
extends Node3D
## Base for every level scene. Owns the player MultiplayerSpawner: the host spawns one Player per registered
## peer (node name = peer id); the spawner replicates it to clients. Level scripts override _build().

@export var player_scene: PackedScene = preload("res://player/player.tscn")

@onready var _players: Node3D = $Players
@onready var _spawner: MultiplayerSpawner = $Spawner
@onready var _spawn_points: Node3D = $SpawnPoints


func _ready() -> void:
	_spawner.spawn_function = _spawn_player
	_build()
	# Visual passes: materials and set dressing first, then lights/sky/post (see docs/GRAPHICS.md).
	LevelDressing.apply(self, Game.level_name)
	LevelLighting.apply(self, Game.level_name)
	ShaderWarmup.run(self) # loading-time shader compile (skipped headless)
	Net.player_joined.connect(_on_player_joined)
	Net.player_left.connect(_on_player_left)
	if Net.is_host():
		for id: int in Net.players:
			_on_player_joined(id, Net.players[id])


## Override in levels: add geometry, interactables, guards.
func _build() -> void:
	pass


func _on_player_joined(peer_id: int, info: Dictionary) -> void:
	if not Net.is_host() or _players.has_node(str(peer_id)):
		return
	var idx: int = info["color_index"]
	_spawner.spawn({"peer": peer_id, "color_index": idx, "name": info["name"], "pos": spawn_pos_for(idx, Net.players.size())})


## Where the host puts the player with `color_index` when `player_count` players are registered. Default: the SpawnPoints child with
## that index (wrapping). Levels override this for per-slot spawn sides (Level 1: Level01Stealth.SPAWN_SLOTS).
func spawn_pos_for(color_index: int, _player_count: int) -> Vector3:
	var spawn: Node3D = _spawn_points.get_child(color_index % _spawn_points.get_child_count())
	return spawn.global_position


func _on_player_left(peer_id: int) -> void:
	if not Net.is_host():
		return
	var p: Node = _players.get_node_or_null(str(peer_id))
	if p != null:
		p.queue_free()


func _spawn_player(data: Dictionary) -> Node:
	var p: Player = player_scene.instantiate() as Player
	p.name = str(data["peer"])
	p.color_index = data["color_index"]
	p.display_name = data["name"]
	p.position = data["pos"]
	return p
