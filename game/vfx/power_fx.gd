class_name PowerFx
extends RefCounted
## Glue between the game and the cosmetic effects in this folder (see README.md). Static, no state in the scene.
## Every peer calls these when it SEES something happen:
##   - Player.body_scale / Player.phasing setters (replicated state) -> scale_changed / phase_changed. Shrink, Grow, Phase.
##   - PowerController.rpc_fx (host -> everyone, reliable) -> play(): Swap, Stretch, Doodle, high-five fusion and fail,
##     plus the power's activation sound.
## All of it is skipped in a headless run (Sfx.available() is the same check), so tests pay nothing.

const SCENES: Dictionary = {
	&"shrink": "res://vfx/shrink_vfx.tscn", &"grow": "res://vfx/grow_vfx.tscn", &"phase": "res://vfx/phase_vfx.tscn",
	&"stretch": "res://vfx/stretch_vfx.tscn", &"doodle": "res://vfx/doodle_vfx.tscn",
}

static var _scenes: Dictionary = {}
static var force_active: bool = false ## tests: run the effect code paths even without a display


static func active() -> bool:
	return force_active or DisplayServer.get_name() != "headless"


static func color_of(color_index: int) -> Color:
	return Mats.PALETTE[Mats.PLAYER_COLORS[posmod(color_index, Mats.PLAYER_COLORS.size())]]


static func _scene(id: StringName) -> PackedScene:
	if not _scenes.has(id):
		_scenes[id] = load(SCENES[id]) as PackedScene
	return _scenes[id]


## One-shot at a world position under `parent` (frees itself). Returns null when effects are off.
static func _oneshot(id: StringName, parent: Node, pos: Vector3, color: Color) -> PowerVFX:
	var fx: PowerVFX = PowerVFX.spawn(_scene(id), parent, pos)
	fx.play(color)
	return fx


## Shrink/unshrink burst, Grow shockwave (also on the way back to normal size).
static func scale_changed(p: Player, old_scale: float, new_scale: float) -> void:
	if not active() or not p.is_inside_tree() or is_equal_approx(old_scale, new_scale):
		return
	var small: bool = new_scale < 1.0 or old_scale < 1.0
	_oneshot(&"shrink" if small else &"grow", p.get_parent(), p.global_position, color_of(p.color_index))


## Ghost shell and wisps for as long as the player phases.
static func phase_changed(p: Player, on: bool) -> void:
	if not active() or not p.is_inside_tree():
		return
	var fx: PowerVFX = p.get_node_or_null("PhaseFx") as PowerVFX
	if on:
		if fx == null:
			fx = _scene(&"phase").instantiate() as PowerVFX
			fx.name = "PhaseFx"
			p.add_child(fx)
		fx.set_active(true)
		fx.play(color_of(p.color_index))
	elif fx != null:
		fx.set_active(false)
		fx.name = "PhaseFxEnding"
		p.get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_instance_valid(fx):
				fx.queue_free())


## Host-triggered effect. `kind` is a power id (activation sound only) or "<name>_vfx" with positions a and b.
static func play(p: Player, kind: StringName, a: Vector3, b: Vector3) -> void:
	if not active():
		return
	var parent: Node = p.get_parent()
	var color: Color = color_of(p.color_index)
	match kind:
		&"swap_vfx":
			SwapVFX.play_swap(parent, a, b, color)
		&"stretch_vfx":
			var fx: StretchVFX = _scene(&"stretch").instantiate() as StretchVFX
			parent.add_child(fx)
			fx.global_position = a
			fx.set_active(true)
			fx.set_endpoints(a, b)
			fx.play(color)
			p.get_tree().create_timer(0.5).timeout.connect(func() -> void:
				if is_instance_valid(fx):
					fx.set_active(false)
					fx.queue_free())
		&"doodle_vfx":
			_oneshot(&"doodle", parent, a, color)
			Sfx.play(&"power_doodle")
		&"fusion_vfx":
			FusionBurstVFX.play_fusion(parent, a, color_of(int(b.x)), color_of(int(b.y)))
			Sfx.play_at(&"high_five", a)
			Sfx.play_at(&"fusion", a)
		&"fusion_fail_vfx":
			FusionBurstVFX.play_fail(parent, a)
			Sfx.play_at(&"high_five", a)
			Sfx.play(&"fusion_fail")
		_:
			Sfx.power(kind, p)
