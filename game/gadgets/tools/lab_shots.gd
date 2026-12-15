extends Node
## Renders the README screenshots of the gadget lab. Installed by GadgetLab when `--lab-shot=DIR` is given (needs a
## window, so run under xvfb with opengl3; see README.md). Puts every gadget in its "juicy" state, takes the shots, quits.

var out_dir: String = ""
var _cam: Camera3D


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.fov = 60.0
	get_parent().add_child.call_deferred(_cam)
	_run.call_deferred()


func _shot(file: String, pos: Vector3, target: Vector3, frames: int = 4) -> void:
	_cam.global_position = pos
	_cam.look_at(target)
	_cam.make_current()
	for i: int in frames:
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("shot ", file)


func _run() -> void:
	var lab: Node = get_parent()
	for i: int in 20:
		await get_tree().process_frame
	await _shot("overview.png", Vector3(0, 22, 40), Vector3(0, 0, 2))
	var mon: CodeMonitor = lab.get_node("Monitors") as CodeMonitor
	mon.set_physics_process(false)
	mon._showing = true
	mon.refresh(false)
	await _shot("monitors.png", Vector3(-10, 2.2, -8.0), Vector3(-10, 1.4, -11.2))
	var keypad: CodeKeypad = lab.get_node("VaultKeypad") as CodeKeypad
	await _shot("keypad.png", Vector3(10.6, 1.8, -9.4), Vector3(10, 1.3, -11.2))
	var case_a: DisplayCase = lab.get_node("CaseA") as DisplayCase
	await _shot("case_before.png", Vector3(8.5, 2.2, 10), Vector3(8, 0.9, 6))
	case_a._smash(3)
	await _shot("case_smash.png", Vector3(8.5, 2.2, 10), Vector3(8, 0.9, 6), 6)
	var card: Keycard = lab.get_node("StaffCard") as Keycard
	await _shot("keycard.png", Vector3(-8.5, 1.8, 7.5), Vector3(-10, 1.1, 5))
	Game.phase = Game.Phase.GETAWAY
	var car: GetawayCar = lab.get_node("GetawayCar") as GetawayCar
	car._update_visible()
	await _shot("truck.png", Vector3(26, 4, 6), Vector3(20, 1.2, 0))
	car._go([0, 0, 0, 0])
	for i: int in 70:
		await get_tree().physics_frame
	await _shot("truck_driving.png", Vector3(27, 4, 16), car._body.global_position + Vector3(0, 1, 0), 2)
	var zip: ZiplineRide = lab.get_node("Zipline") as ZiplineRide
	await _shot("zipline.png", Vector3(-8, 6, 4), Vector3(-20, 3, 16))
	keypad._unlock(1)
	await _shot("vault_open.png", Vector3(10.6, 1.8, -9.4), Vector3(10, 1.3, -11.2), 3)
	get_tree().quit()
