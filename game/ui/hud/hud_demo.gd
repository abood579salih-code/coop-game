class_name HudDemo
extends Node
## Screenshot aid (`--hud-demo=<state>` on the command line, for tools/shots.sh): pushes fake state into the HUD pieces so every
## acceptance criterion can be photographed without playing to that moment. Never active in a normal run.
## States: plates (HUD_STYLE_V2 plate preview), tracker, getaway, alarm, prompt, hold, blocked, slots, fusion, ko, caption, pings, chat, crew (comma-separated allowed).

var hud: Hud
var prompts: PromptHud
var states: PackedStringArray = []


func _ready() -> void:
	states = Cli.get_value("hud-demo", "tracker").split(",")
	await get_tree().create_timer(0.3).timeout
	apply()


func has(s: String) -> bool:
	return states.has(s) or states.has("all")


func apply() -> void:
	var me: Player = PromptHud.find_local_player(get_tree())
	if has("plates"):
		get_tree().root.add_child(PlateDemo.new())
	if hud == null:
		return
	if has("tracker") or has("getaway"):
		var t: Node3D = Node3D.new()
		t.name = "DemoTarget"
		get_tree().current_scene.add_child(t)
		if me != null:
			var fwd: Vector3 = -me.global_basis.z
			t.global_position = me.global_position + fwd * 24.0
		if states.has("behind") and me != null:
			t.global_position = me.global_position + me.global_basis.z * 24.0
		hud.waypoint.demo_target = t
		hud.tracker.demo = {
			"primary": "Take back a power", "target": t,
			"optional": {"all": {"text": "Take back all six (1/6)", "done": false}, "cases": {"text": "Open case 14", "done": false}},
			"hint_action": &"sprint", "hint_words": "HOLD SPRINT",
		}
	prompts = get_tree().root.find_child("Prompts", true, false) as PromptHud
	if prompts != null:
		var pd: Dictionary = {}
		if has("prompt"):
			pd["interact"] = {"action": &"interact", "text": "Take Stretch", "ok": true}
		if has("hold"):
			pd["interact"] = {"action": &"interact", "text": "Revive Brenda", "ok": true}
			pd["hold"] = 0.62
			pd["hold_text"] = "Revive Brenda"
		if has("blocked"):
			pd["interact"] = {"action": &"drop_power", "text": "Hands full: drop a power to take Grow", "ok": false}
			pd["toast"] = "Slot 1 is empty: grab a power canister"
		if has("slots"):
			pd["slots"] = [{"id": &"shrink", "name": "Shrink", "cd": 6.2, "cd_total": 12.0}, {"id": &"stretch", "name": "Stretch", "active": true, "active_left": 4.0}]
			pd["aim"] = {"text": "STRETCH CREW2", "ok": true}
		if has("empty"):
			pd["slots"] = [{"id": &""}, {"id": &""}]
		if has("fusion"):
			pd["slots"] = [{"id": &"", "fusion_name": "Pocket Rocket", "name": "Pocket Rocket", "cd": 0.0, "active": true}, {"id": &"", "fusion_name": "Pocket Rocket", "name": "Pocket Rocket", "cd": 0.0}]
			pd["banner"] = "FUSION  POCKET ROCKET  with CREW2   12"
		prompts.demo = pd
	if has("ko"):
		hud.knock.demo_down = true
		hud.waypoint.demo_target = null
	if has("cell"):
		hud.knock.demo_caged = true
	if has("guard"):
		_spawn_guard(me, 0.7, 8.0, 3.0)
		_spawn_guard(me, 0.9, -14.0, -9.0 if false else 20.0)
	if has("caption"):
		var cb: CaptionBox = CaptionBox.new()
		cb.name = "DemoCaption"
		hud.add_child(cb)
		await get_tree().process_frame
		cb.show_line("Auntie Static", "Morning, capes. Well. Ex-capes. Sit down, the dryers are warm, and for the love of snacks stay out of the vault.")
	if has("pings") or has("chat"):
		var chat: PingChat = get_tree().root.find_child("PingChat", true, false) as PingChat
		if chat != null and me != null:
			var fwd2: Vector3 = -me.global_basis.z
			if has("pings"):
				chat._ping(me.peer_id, me.global_position + fwd2 * 9.0 + me.global_basis.x * 4.0, "GUARD", &"guard", NodePath())
				chat._markers[me.peer_id]["left"] = 5.2
				chat._ping(me.peer_id + 1, me.global_position + fwd2 * 14.0 - me.global_basis.x * 3.0, "PRIZE", &"item", NodePath())
				chat._ping(me.peer_id + 2, me.global_position - fwd2 * 12.0, "HERE", &"spot", NodePath())
				chat._ping(me.peer_id + 3, me.global_position + fwd2 * 6.0 - me.global_basis.x * 2.0, "Pip", &"mate", NodePath())
			if has("chat"):
				for i: int in 3:
					chat._chat(me.peer_id, i + 1)
				if states.has("wheel"):
					chat.open_chat()
					chat._overlay.wheel.cursor = Vector2(70, -60)
					chat._overlay.wheel.selected = 1
	if has("pause"):
		var ctl: ControlsLayer = get_tree().root.find_child("Controls", true, false) as ControlsLayer
		if ctl != null:
			var pm: PauseMenu = ctl.open_pause()
			if states.has("controls"):
				pm._toggle_controls()
	if has("alarm"):
		hud.alarm.demo_level = 3 if states.has("alarm3") else 2
	if has("getaway"):
		hud.watch.demo = {"left": 17.0 if states.has("late") else 74.0, "total": 90.0, "exit": "zipline"}
	if has("crew"):
		hud.crew.demo = [
			{"name": "Brenda", "color": Comic.GOLD, "powers": [&"grow", &"phase"], "state": ""},
			{"name": "Marigold-Longname", "color": Color("4cc9f0"), "powers": [&"stretch", &""], "state": "ko"},
			{"name": "Pip", "color": Comic.GREEN, "powers": [&"", &""], "state": "carry"},
		]


## Foreign overlays (briefing journal, net stats) are hidden every frame so the screenshot shows only the HUD under test.
## The shot tour re-shows every CanvasLayer right before the capture; running each frame wins that race.
func _process(_delta: float) -> void:
	if not Cli.has("hud-clean"):
		return
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var keep: bool = n is ScaledLayer or n is PromptHud or n is PingChat
		if not keep and (n as CanvasLayer).visible:
			(n as CanvasLayer).visible = false


func _spawn_guard(me: Player, suspicion: float, side: float, ahead: float) -> void:
	if me == null:
		return
	var g: Node3D = Node3D.new()
	g.add_to_group(&"guard_agents")
	g.set_script(load("res://ui/hud/demo_guard.gd"))
	get_tree().current_scene.add_child(g)
	g.global_position = me.global_position + (-me.global_basis.z) * ahead + me.global_basis.x * side
	g.set("suspicion_view", suspicion)
