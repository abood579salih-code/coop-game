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


const WINDUP: float = 0.12 ## anticipation flash before a cosmetic impact (nothing in gameplay waits for it)
const GROW_SHAKE: float = 0.55
const UNGROW_SHAKE: float = 0.2
const STOMP_SHAKE: float = 0.14 ## own peer only
const STOMP_INTERVAL: float = 0.45
const STRETCH_TIME: float = 0.65 ## how long the rubber arm stays out before it retracts

static var shake_enabled: bool = true ## tests turn it off to keep CameraShake.trauma untouched


static func _shake(p: Node, pos: Vector3, amount: float, full: float = 6.0, zero: float = 20.0) -> void:
	if shake_enabled and p != null and p.is_inside_tree():
		CameraShake.add_near(p.get_tree(), pos, amount, full, zero)


## Shrink/unshrink burst, Grow shockwave (also on the way back to normal size).
static func scale_changed(p: Player, old_scale: float, new_scale: float) -> void:
	if not active() or not p.is_inside_tree() or is_equal_approx(old_scale, new_scale):
		return
	var color: Color = color_of(p.color_index)
	var small: bool = new_scale < 1.0 or old_scale < 1.0
	if small:
		_oneshot(&"shrink", p.get_parent(), p.global_position, color)
		_shrink_trail(p, new_scale < 1.0, color)
		return
	if new_scale > old_scale:
		# Grow: quick wind-up flash, then shockwave + first stomp + shake that fades with distance.
		var parent: Node = p.get_parent()
		PowerVFX.windup(parent, p.global_position, color, 1.2, WINDUP, 0.9) # dimmer and smaller so it does not blow out under the shockwave
		p.get_tree().create_timer(WINDUP).timeout.connect(func() -> void:
			if not is_instance_valid(p) or not p.is_inside_tree():
				return
			var g: PowerVFX = _oneshot(&"grow", p.get_parent(), p.global_position, color)
			(g as GrowVFX).stomp()
			_shake(p, p.global_position, GROW_SHAKE))
		_grow_stomps(p, true, color)
	else:
		_oneshot(&"grow", p.get_parent(), p.global_position, color)
		_shake(p, p.global_position, UNGROW_SHAKE, 4.0, 14.0)
		_grow_stomps(p, false, color)


## Sparkle trail child while a player is shrunk.
static func _shrink_trail(p: Player, on: bool, color: Color) -> void:
	var fx: ShrinkVFX = p.get_node_or_null("ShrinkTrail") as ShrinkVFX
	if on and fx == null:
		fx = _scene(&"shrink").instantiate() as ShrinkVFX
		fx.name = "ShrinkTrail"
		fx.tint = color
		p.add_child(fx)
	if fx != null:
		fx.tint = color
		fx.set_active(on)
		if not on:
			fx.name = "ShrinkTrailEnding"
			p.get_tree().create_timer(1.0).timeout.connect(func() -> void:
				if is_instance_valid(fx):
					fx.queue_free())


## While giant: a footstep stomp (dust ring) every STOMP_INTERVAL when the giant is moving, on every peer;
## camera shake only for the giant's own peer. Pure cosmetics on a Timer child, no gameplay state.
static func _grow_stomps(p: Player, on: bool, color: Color) -> void:
	var t: Timer = p.get_node_or_null("GrowStomp") as Timer
	if not on:
		if t != null:
			t.name = "GrowStompEnding"
			t.queue_free()
		return
	if t != null:
		return
	var fx: GrowVFX = _scene(&"grow").instantiate() as GrowVFX
	t = Timer.new()
	t.name = "GrowStomp"
	t.wait_time = STOMP_INTERVAL
	p.add_child(t)
	p.add_child(fx)
	var last: Array = [p.global_position]
	t.timeout.connect(func() -> void:
		if not is_instance_valid(p) or not p.is_inside_tree():
			return
		var moved: float = (p.global_position - (last[0] as Vector3)).length()
		last[0] = p.global_position
		if moved < 0.4 or p.body_scale < 1.2:
			return
		fx.tint = color_of(p.color_index)
		fx.stomp()
		if p.is_multiplayer_authority():
			_shake(p, p.global_position, STOMP_SHAKE * minf(p.body_scale, 2.0)))
	t.start()
	# the stomp node is only used for its dust and ring helpers: it must not play the one-shot, so tidy it with the timer
	t.tree_exiting.connect(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free())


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
		# 0.12 s wind-up ring on enter, then the whoosh (the ghost shell itself shows at once; gameplay is untouched)
		var pc: Color = color_of(p.color_index)
		# strong gold ring, thick and wide so it reads at 9 m
		PowerVFX.windup(p.get_parent(), p.global_position, pc.lerp(Color(1.0, 0.82, 0.2), 0.7), 2.6, WINDUP, 3.6, 0.34)
		p.get_tree().create_timer(WINDUP).timeout.connect(func() -> void:
			if is_instance_valid(fx) and fx.is_inside_tree() and fx.is_active():
				fx.play(pc))
	elif fx != null:
		fx.play(color_of(p.color_index)) # exit whoosh
		fx.set_active(false)
		fx.name = "PhaseFxEnding"
		p.get_tree().create_timer(0.9).timeout.connect(func() -> void:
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
			# 0.12 s wind-up flash + ring at BOTH ends, then poofs and arc (visual only: the teleport already happened)
			PowerVFX.windup(parent, a, color, 1.5, WINDUP)
			PowerVFX.windup(parent, b, color, 1.5, WINDUP)
			p.get_tree().create_timer(WINDUP).timeout.connect(func() -> void:
				if is_instance_valid(parent) and parent.is_inside_tree():
					SwapVFX.play_swap(parent, a, b, color))
			# the two swapped players stand at a and b: a light shake for whoever is near them
			_shake(p, a, 0.18, 3.0, 9.0)
			_shake(p, b, 0.18, 3.0, 9.0)
		&"stretch_vfx":
			_stretch(p, parent, a, b, color)
		&"doodle_vfx":
			PowerVFX.windup(parent, a, color, 0.9, WINDUP)
			_oneshot(&"doodle", parent, a, color)
			Sfx.play(&"power_doodle")
		&"fusion_vfx":
			# anticipation ring/flash at the midpoint, then the POW and a punch, identical on every peer
			PowerVFX.windup(parent, a, color_of(int(b.x)), 2.0, WINDUP * 1.25)
			p.get_tree().create_timer(WINDUP * 1.25).timeout.connect(func() -> void:
				if not is_instance_valid(p) or not p.is_inside_tree():
					return
				FusionBurstVFX.play_fusion(p.get_parent(), a, color_of(int(b.x)), color_of(int(b.y)))
				_shake(p, a, 0.5, 8.0, 24.0))
			Sfx.play_at(&"high_five", a)
			Sfx.play_at(&"fusion", a)
		&"fusion_fail_vfx":
			FusionBurstVFX.play_fail(parent, a)
			_shake(p, a, 0.15, 6.0, 16.0)
			Sfx.play_at(&"high_five", a)
			Sfx.play(&"fusion_fail")
		_:
			Sfx.power(kind, p)


## Rubber arm that stays out for STRETCH_TIME, following the caster and the grabbed target every frame, then retracts.
## The target is found cosmetically: the nearest other player (or `stretchable` node) to the end point at fire time.
static func _stretch(p: Player, parent: Node, a: Vector3, b: Vector3, color: Color) -> void:
	var tree: SceneTree = p.get_tree()
	var target: Node3D = null
	var best: float = 1.6
	for g: StringName in [&"players", &"stretchable"]:
		for n: Node in tree.get_nodes_in_group(g):
			var q: Node3D = n as Node3D
			if q == null or q == p:
				continue
			var d: float = q.global_position.distance_to(b - Vector3.UP * 0.9)
			if d < best:
				best = d
				target = q
	var fx: StretchVFX = _scene(&"stretch").instantiate() as StretchVFX
	parent.add_child(fx)
	fx.global_position = a
	fx.set_active(true)
	fx.set_endpoints(a, b)
	fx.play(color) # snap wobble + boing ring at the hand
	_shake(p, a, 0.12, 5.0, 14.0)
	var hand_off: Vector3 = Vector3.UP * 0.9
	var tw: Tween = fx.create_tween()
	# 0.12 s wind-up: the hand shoots out from the shoulder; then it follows the target while it is yanked in
	tw.tween_method(func(t: float) -> void:
		var from: Vector3 = (p.global_position + Vector3.UP * 1.2) if is_instance_valid(p) and p.is_inside_tree() else a
		var hand: Vector3 = (target.global_position + hand_off) if is_instance_valid(target) and target.is_inside_tree() else b
		var reach: float = clampf(t / WINDUP, 0.0, 1.0)
		fx.set_endpoints(from, from.lerp(hand, reach))
	, 0.0, STRETCH_TIME, STRETCH_TIME)
	tw.tween_callback(func() -> void:
		fx.set_active(false)
		tree.create_timer(0.4).timeout.connect(func() -> void:
			if is_instance_valid(fx):
				fx.queue_free()))
