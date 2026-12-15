extends SceneTree
## Headless smoke test for every power VFX scene.
## Run: godot --headless --path game -s vfx/test_vfx.gd   (exit 0 = pass)

const SCENES: Array[String] = [
	"res://vfx/shrink_vfx.tscn", "res://vfx/grow_vfx.tscn", "res://vfx/stretch_vfx.tscn",
	"res://vfx/phase_vfx.tscn", "res://vfx/swap_vfx.tscn", "res://vfx/doodle_vfx.tscn",
	"res://vfx/fusion_burst_vfx.tscn",
]

var _fail: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_fail += 1


func _run() -> void:
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	for path: String in SCENES:
		var ps: PackedScene = load(path) as PackedScene
		_check(ps != null, "load " + path)
		if ps == null:
			continue
		var fx: PowerVFX = ps.instantiate() as PowerVFX
		_check(fx != null, "instantiate as PowerVFX " + path)
		if fx:
			stage.add_child(fx)
	await process_frame
	# Exercise every public entry point.
	var shrink: ShrinkVFX = stage.get_node("ShrinkVFX")
	shrink.play(Color.RED)
	shrink.set_active(true)
	var grow: GrowVFX = stage.get_node("GrowVFX")
	grow.set_active(true)
	grow.stomp()
	var stretch: StretchVFX = stage.get_node("StretchVFX")
	stretch.set_active(true)
	stretch.set_endpoints(Vector3(0, 1, 0), Vector3(0, 1, -5))
	stretch.play(Color.GOLD)
	var phase: PhaseVFX = stage.get_node("PhaseVFX")
	phase.set_active(true)
	phase.play(Color.PURPLE)
	var swap: SwapVFX = SwapVFX.play_swap(stage, Vector3(-3, 0, 0), Vector3(3, 0, 2), Color.BLUE)
	_check(swap != null, "SwapVFX.play_swap")
	var doodle: DoodleVFX = stage.get_node("DoodleVFX")
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	stage.add_child(box)
	doodle.draw_in(box)
	_check(box.material_override is ShaderMaterial, "doodle draw_in sets crayon material")
	var fu: FusionBurstVFX = FusionBurstVFX.play_fusion(stage, Vector3(0, 0, 3), Color.RED, Color.GOLD)
	_check(fu != null, "FusionBurstVFX.play_fusion")
	FusionBurstVFX.play_fail(stage, Vector3(2, 0, 3))
	for i: int in 30:
		await process_frame
	doodle.erase(box)
	phase.set_active(false)
	grow.set_active(false)
	stretch.set_active(false)
	# one-shots must free themselves
	await create_timer(1.6).timeout
	_check(not is_instance_valid(swap), "swap frees itself")
	_check(not is_instance_valid(fu), "fusion burst frees itself")
	_check(not is_instance_valid(shrink), "shrink one-shot frees itself")
	_check(is_instance_valid(phase) and is_instance_valid(stretch), "sustained effects stay alive")
	print("VFX TEST: %s" % ("ALL PASSED" if _fail == 0 else "%d FAILED" % _fail))
	quit(0 if _fail == 0 else 1)
