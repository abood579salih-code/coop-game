class_name HudDemo
extends Node
## Screenshot aid (`--hud-demo=<state>` on the command line, for tools/shots.sh): pushes fake state into the HUD pieces so every
## acceptance criterion can be photographed without playing to that moment. Never active in a normal run.
## States: tracker, getaway, alarm, prompt, hold, blocked, slots, fusion, ko, caption, pings, chat, crew (comma-separated allowed).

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
	hud.demo = {"alarm": 2 if has("alarm") else 0, "getaway": 54.0 if has("getaway") else -1.0, "exit": "zipline" if has("getaway") else ""}


## Foreign overlays (briefing journal, net stats) are hidden every frame so the screenshot shows only the HUD under test.
## The shot tour re-shows every CanvasLayer right before the capture; running each frame wins that race.
func _process(_delta: float) -> void:
	if not Cli.has("hud-clean"):
		return
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var keep: bool = n is ScaledLayer or n is PromptHud or n is PingChat
		if not keep and (n as CanvasLayer).visible:
			(n as CanvasLayer).visible = false
