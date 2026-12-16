class_name Hq
extends World
## "The Daily Caper": the walkable 4-player home base. Extends World (player spawner, spawn points) and turns the
## generated shell (HqBuilder) into a place: stations with local panels, the Trophy Vault and its crate reveal, the
## Morgue ledger, photo mode, the five delighters. The HOST owns display state (HqState) and syncs it; panels are
## local UI per peer. Nothing here needs a network to run (offline, `--level=hq` with no host/join also works).
## See README.md in this folder for the main.gd hook-up.

signal job_selected(player: Node3D) ## host: someone used the van ("E: Pick a job"); main opens the job board
signal panel_opened(station_id: String)
signal state_applied(state: Dictionary)

var refs: Dictionary = {}
var state: Dictionary = {}
var panels: HqPanels
var photo: PhotoMode
var trophy_room: TrophyRoom
var scrapbook: Scrapbook
var delight: Delighters

var _reading: bool = false
var _read_cam: Camera3D
var _prev_cam: Camera3D
var _queue: Array = [] ## new trophy ids waiting for their crate (rarest first)


func _build() -> void:
	refs = HqBuilder.build(self)
	trophy_room = refs["trophy_room"] as TrophyRoom
	scrapbook = refs["scrapbook"] as Scrapbook
	delight = refs["delight"] as Delighters
	for id: String in refs["stations"]:
		(refs["stations"][id] as HqStation).used.connect(_on_station_used)
	panels = HqPanels.new()
	panels.name = "HqPanels"
	add_child(panels)
	panels.purchased.connect(func(_id: String) -> void: _after_local_change())
	panels.equipped.connect(func(_id: String) -> void: _after_local_change())
	photo = PhotoMode.new()
	photo.name = "PhotoMode"
	photo.player_getter = _local_player
	photo.photo_saved.connect(func(_p: String) -> void: _refresh_corkboard())
	add_child(photo)
	trophy_room.populate(Meta.trophy_room(), Meta.profile())
	trophy_room.reveal_finished.connect(_on_reveal_finished)
	trophy_room.bell_rang.connect(func() -> void: pass) # TODO asset: audio/press_bell.ogg (Sfx.play(&"press_bell"))
	refresh_local()
	apply_state(HqState.from_profile(Meta.profile(), int(Time.get_unix_time_from_system())))
	_tune_lighting.call_deferred()


## Interior rooms must not be flooded by the outdoor night ambient the shared lighting rig adds.
func _tune_lighting() -> void:
	for we: Node in find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (we as WorldEnvironment).environment
		if env != null:
			env.ambient_light_energy = minf(env.ambient_light_energy, 0.35)


func _local_player() -> Node3D:
	for p: Node in $Players.get_children():
		if p is Node3D and (not multiplayer.has_multiplayer_peer() or p.is_multiplayer_authority()):
			return p as Node3D
	return null


# --- stations ------------------------------------------------------------------------------------------------------

## Host side of an interact. The van is a game event; everything else opens a panel on the pressing peer only.
func _on_station_used(station: HqStation, player: Node3D) -> void:
	var sid: String = station.station_id
	if sid == "van":
		job_selected.emit(player)
		return
	if sid == "crate":
		var id: String = trophy_room.pending_crate()
		if id != "":
			_play_reveal(id)
			if multiplayer.has_multiplayer_peer():
				_play_reveal_remote.rpc(id)
		return
	var peer: int = int(player.get("peer_id")) if player.get("peer_id") != null else 1
	if not multiplayer.has_multiplayer_peer() or peer == multiplayer.get_unique_id():
		open_station_local(sid)
	else:
		_open_station_remote.rpc_id(peer, sid)


@rpc("authority", "call_remote", "reliable")
func _open_station_remote(sid: String) -> void:
	open_station_local(sid)


## Opens the local panel or reading mode for a station id. Public so tests, bots and the main thread can drive it.
func open_station_local(sid: String) -> void:
	panel_opened.emit(sid)
	match sid:
		"editor_desk", "wardrobe", "chalkboard":
			panels.open(sid)
		"lectern":
			_enter_reading()


func _after_local_change() -> void:
	refresh_local()
	var st: Dictionary = HqState.from_profile(Meta.profile(), int(Time.get_unix_time_from_system()))
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		sync_state(st)
	else:
		apply_state(st)


# --- display state (host -> everyone) ----------------------------------------------------------------------------------

## Host: apply and broadcast the state dictionary. Safe to call without a network.
func sync_state(st: Dictionary) -> void:
	apply_state(st)
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_receive_state.rpc(st)


@rpc("authority", "call_remote", "reliable")
func _receive_state(st: Dictionary) -> void:
	apply_state(st)


func apply_state(st: Dictionary) -> void:
	state = st
	var tubes: Dictionary = refs.get("tubes", {})
	var br: Dictionary = st.get("branches", {})
	for b: String in tubes:
		(tubes[b] as MeshInstance3D).material_override = HqMats.get_mat("tube_green" if bool(br.get(b, false)) else "tube_off")
	(refs["drying_line"] as DryingLine).set_page(st.get("newest_page", {}))
	var hat: String = String(st.get("newest_hat", ""))
	delight.set_pigeon_hat(hat, Color("f5b800"))
	delight.pigeon.position = Vector3(2.2, 5.25, 5.12)
	delight.set_mugs(st.get("crew", {}))
	delight.set_anniversary(bool(st.get("anniversary", false)))
	state_applied.emit(st)


## Local (per peer) views of this peer's own save: chalkboard, ledger, corkboard, wardrobe hat, trophy room.
func refresh_local() -> void:
	var prof: Dictionary = Meta.profile()
	scrapbook.set_pages(Meta.scrapbook())
	(refs["fusion_board"] as FusionBookBoard).set_profile(prof)
	var rows: Array = Meta.record_board()
	var lines: PackedStringArray = PackedStringArray(["CREW RECORDS", ""])
	for r: Dictionary in rows.slice(0, 5):
		lines.append("%s: %s" % [String(r["title"]), String(r["text"])])
	(refs["chalk_label"] as Label3D).text = "\n".join(lines)
	(refs["chalk_label"] as Label3D).font_size = 26
	_refresh_corkboard()
	_refresh_wardrobe_hat(prof)


func _refresh_wardrobe_hat(prof: Dictionary) -> void:
	var anchor: Node3D = refs["wardrobe_hat_anchor"] as Node3D
	for c: Node in anchor.get_children():
		c.queue_free()
	var hat_id: String = String(Cosmetics.equipped(prof).get("hat", ""))
	var it: Dictionary = Cosmetics.item(hat_id)
	if not it.is_empty():
		anchor.add_child(PartsModel.build(it.get("parts", [])))


func _refresh_corkboard() -> void:
	var slots: Array = refs.get("cork_slots", [])
	for i: int in slots.size():
		var mi: MeshInstance3D = slots[i] as MeshInstance3D
		var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
		if i < photo.recent.size() and FileAccess.file_exists(String(photo.recent[i])):
			var img: Image = Image.load_from_file(String(photo.recent[i]))
			if img != null:
				mat.albedo_texture = ImageTexture.create_from_image(img)
				mat.albedo_color = Color.WHITE
				continue
		mat.albedo_texture = null
		mat.albedo_color = Color(0.9, 0.86, 0.76)


# --- heist return -------------------------------------------------------------------------------------------------------

## Call after Meta.submit_run(report) with its result dictionary: runs the press (10 s), the radio sting, refreshes the
## state and parks a crate at the vault door for the rarest new trophy. Host and clients each call it with the same results.
func on_heist_returned(results: Dictionary) -> void:
	var outcome: String = String(results.get("outcome", ""))
	var fresh: Array = results.get("new_trophies", [])
	_queue = fresh.duplicate()
	trophy_room.populate(Meta.trophy_room(), Meta.profile(), fresh)
	refresh_local()
	apply_state(HqState.from_profile(Meta.profile(), int(Time.get_unix_time_from_system())))
	delight.press_run(Delighters.PRESS_SECONDS)
	delight.radio_sting(outcome)
	_next_crate()


func _next_crate() -> void:
	if _queue.is_empty():
		return
	var id: String = String(_queue.pop_front())
	trophy_room.show_crate(id)
	for st: Node in trophy_room.crate.get_children():
		if st is HqStation:
			(st as HqStation).used.connect(_on_station_used)


func _on_reveal_finished(_id: String) -> void:
	_next_crate()


func _play_reveal(id: String) -> void:
	trophy_room.reveal(id)


@rpc("authority", "call_remote", "reliable")
func _play_reveal_remote(id: String) -> void:
	_play_reveal(id)


# --- ledger reading mode ---------------------------------------------------------------------------------------------------

func _enter_reading() -> void:
	if _reading:
		return
	_reading = true
	InputGate.hold(&"hq_read")
	_prev_cam = get_viewport().get_camera_3d()
	_read_cam = Camera3D.new()
	_read_cam.name = "LedgerCamera"
	_read_cam.fov = 42.0
	add_child(_read_cam)
	_read_cam.global_transform = scrapbook.reading_camera()
	_read_cam.make_current()


func _exit_reading() -> void:
	_reading = false
	InputGate.release(&"hq_read")
	if _read_cam != null:
		_read_cam.queue_free()
		_read_cam = null
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if _reading and event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k == KEY_E or k == KEY_ESCAPE:
			_exit_reading()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _reading:
		var dir: int = 0
		if Input.is_physical_key_pressed(KEY_A):
			dir -= 1
		if Input.is_physical_key_pressed(KEY_D):
			dir += 1
		scrapbook.tick_keys(dir, delta)
