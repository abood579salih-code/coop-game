extends SceneTree
## Headless test for PowerFx (the glue that plays every power effect on every peer).
## Run: godot --headless --path game -s res://vfx/test_power_fx.gd   (prints "POWER FX TEST: ALL PASSED")
## Uses a real Player node as the parent/caster (never added to a multiplayer game) with PowerFx.force_active on.

const KINDS: Array[StringName] = [
	&"swap_vfx", &"stretch_vfx", &"doodle_vfx", &"fusion_vfx", &"fusion_fail_vfx",
	&"shrink", &"grow", &"stretch", &"swap", &"phase", &"doodle",
]

var _fail: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_fail += 1


func _count_particles(n: Node) -> int:
	var c: int = 0
	if n is GPUParticles3D:
		c += (n as GPUParticles3D).amount
	for ch: Node in n.get_children():
		c += _count_particles(ch)
	return c


func _run() -> void:
	var PFx: GDScript = load("res://vfx/power_fx.gd") as GDScript
	PFx.force_active = true
	PFx.shake_enabled = false
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	var scene: PackedScene = load("res://player/player.tscn") as PackedScene
	var p: Node3D = scene.instantiate() as Node3D
	p.add_to_group(&"players")
	stage.add_child(p)
	var other: Node3D = scene.instantiate() as Node3D
	other.add_to_group(&"players")
	stage.add_child(other)
	other.global_position = Vector3(0, 0, -6)
	await process_frame
	_check(p.is_inside_tree(), "dummy player in tree")

	for k: StringName in KINDS:
		PFx.play(p, k, Vector3(0, 1.2, 0), Vector3(0, 0.9, -6))
	_check(true, "PowerFx.play survives every kind")
	PFx.play(p, &"fusion_vfx", Vector3(0, 1, 0), Vector3(0, 1, 0))

	# scale changes: grow, back, shrink, back
	p.body_scale = 2.2
	await create_timer(0.3).timeout
	_check(p.get_node_or_null("GrowStomp") != null, "giant gets the stomp timer")
	p.body_scale = 1.0
	await process_frame
	_check(p.get_node_or_null("GrowStomp") == null, "stomp timer removed on return to normal")
	p.body_scale = 0.4
	await process_frame
	_check(p.get_node_or_null("ShrinkTrail") != null, "shrunk player gets a sparkle trail")
	p.body_scale = 1.0
	await process_frame
	_check(p.get_node_or_null("ShrinkTrail") == null, "trail renamed away on unshrink")

	# phase on/off
	p.phasing = true
	await process_frame
	_check(p.get_node_or_null("PhaseFx") != null, "phase shell on")
	p.phasing = false
	await process_frame
	_check(p.get_node_or_null("PhaseFx") == null, "phase shell off")

	# stretch arm persists, then retracts and frees
	PFx.play(p, &"stretch_vfx", Vector3(0, 1.2, 0), Vector3(0, 0.9, -6))
	await create_timer(0.3).timeout
	var arms: int = stage.find_children("*", "StretchVFX", false, false).size()
	_check(arms >= 1, "stretch arm still out after 0.3 s")
	await create_timer(1.6).timeout
	_check(stage.find_children("*", "StretchVFX", false, false).is_empty(), "stretch arm freed after retract")

	# doodle group helpers (used by DoodleWall's cosmetic hooks)
	var dfx: DoodleVFX = (load("res://vfx/doodle_vfx.tscn") as PackedScene).instantiate() as DoodleVFX
	stage.add_child(dfx)
	var cell: MeshInstance3D = MeshInstance3D.new()
	cell.mesh = BoxMesh.new()
	stage.add_child(cell)
	var done: Array = [false]
	dfx.erase_group([cell], 0.1, func() -> void: done[0] = true)
	await create_timer(0.3).timeout
	_check(done[0], "doodle erase_group calls back")
	# swap: wind-up (2 x 6 particles) now, poofs + arc after 0.12 s; peak stays inside the budget
	var swap_before: int = _count_particles(stage)
	PFx.play(p, &"swap_vfx", Vector3(0, 1.2, 0), Vector3(0, 1.2, -4))
	var windups: int = _count_particles(stage) - swap_before
	_check(windups == 12, "swap wind-up spawns 2 x 6 particles before the poof (%d)" % windups)
	await create_timer(0.2).timeout
	_check(_count_particles(stage) - swap_before <= 12 + 24 + 12, "swap peak particles within budget")
	# helper sanity
	var w: PowerVFX = PowerVFX.windup(stage, Vector3.ZERO, Color.RED)
	_check(w != null and _count_particles(w) <= 8, "windup stays inside the particle budget")
	var before: float = CameraShake.trauma
	CameraShake.add_near(self, Vector3.ZERO, 0.5, 6.0, 20.0)
	_check(CameraShake.trauma >= before, "CameraShake.add_near does not crash")
	CameraShake.reset()

	await create_timer(1.8).timeout
	_check(not is_instance_valid(w), "windup frees itself")
	var live: int = _count_particles(stage)
	_check(live < 400, "live particles after settling stay under budget (%d)" % live)
	print("POWER FX TEST: %s" % ("ALL PASSED" if _fail == 0 else "%d FAILED" % _fail))
	quit(0 if _fail == 0 else 1)
