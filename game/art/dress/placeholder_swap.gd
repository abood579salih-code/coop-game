class_name PlaceholderSwap
extends RefCounted
## Replaces the gray-box primitives that were still showing in level_01 (flat zone quads, capsules, coloured cubes, boxy
## switches, the sphere prize, bare pedestals) with real dressing. Pure visuals: every gameplay node, its collision, groups
## and metadata stay exactly as the level made them; we only hide a placeholder mesh and add props / decals next to it.
## - exit zones and the fusion spot: worn road stencil / floor medallion decals plus a soft light shaft
## - guard start markers: proxy capsule hidden (the guards themselves are separate agents)
## - Level01Canister: glass vial with brass caps around the glowing core; GateSwitch: iron lever stand / keypad plate with the
##   original box kept as a small status lamp (still turns red -> green); VaultPrize: pedestal + glass dome + faceted gem
## - Pedestal_*, LobbyDesk, GiftShelf_*, FireEscape boxes: meshes hidden, proper props at the same footprint

static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func apply(world: Node3D, root: Node3D) -> void:
	if not DecorCollision.visuals:
		return
	_rng.seed = 77
	var shafts: MeshKit = MeshKit.new(1)
	for n: Node in world.get_tree().get_nodes_in_group(&"guard_start"):
		if world.is_ancestor_of(n):
			_hide_proxy(n)
	for n: Node in world.get_tree().get_nodes_in_group(&"fusion_spot"):
		if n is Node3D and world.is_ancestor_of(n):
			_hide_proxy(n)
			var p: Vector3 = (n as Node3D).global_position
			DecalKit.stain(DecalKit.Tile.MEDALLION, Vector3(p.x, p.y, p.z), Vector2(2.6, 2.6), _rng.randf() * TAU, Color(1, 1, 1, 0.95))
	for n: Node in world.get_tree().get_nodes_in_group(&"exit_zone"):
		if n is Area3D and world.is_ancestor_of(n):
			_exit_zone(n as Area3D, shafts)
	var sm: ArrayMesh = _shaft_mesh(shafts)
	if sm != null:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "ZoneLightShafts"
		mi.mesh = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 90.0
		root.add_child(mi)
	_walk(world, root)


static func _hide_proxy(n: Node) -> void:
	var proxy: Node = n.get_node_or_null("Proxy")
	if proxy is MeshInstance3D:
		(proxy as MeshInstance3D).visible = false


## Worn painted stencil on the floor of the zone and a faint warm shaft rising from its rim.
static func _exit_zone(a: Area3D, shafts: MeshKit) -> void:
	_hide_proxy(a)
	for c: Node in a.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var sz: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			var cp: Vector3 = (c as CollisionShape3D).global_position
			var floor_y: float = StreetDresser.ground_y(Vector3(cp.x, cp.y - sz.y * 0.5, cp.z))
			DecalKit.stain(DecalKit.Tile.ZONE, Vector3(cp.x, floor_y, cp.z), Vector2(sz.x, sz.z), 0.0, Color(0.55, 0.95, 0.7, 1.0), 0.02)
			var h: float = minf(sz.y, 1.8)
			var x0: float = cp.x - sz.x * 0.5
			var x1: float = cp.x + sz.x * 0.5
			var z0: float = cp.z - sz.z * 0.5
			var z1: float = cp.z + sz.z * 0.5
			var low: Color = Color(0.55, 1.0, 0.75, 0.014)
			var high: Color = Color(0.45, 1.0, 0.7, 0.0)
			for e: Array in [[Vector3(x0, 0, z0), Vector3(x1, 0, z0)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1)], [Vector3(x1, 0, z1), Vector3(x0, 0, z1)], [Vector3(x0, 0, z1), Vector3(x0, 0, z0)]]:
				var a0: Vector3 = (e[0] as Vector3) + Vector3(0, floor_y + 0.02, 0)
				var b0: Vector3 = (e[1] as Vector3) + Vector3(0, floor_y + 0.02, 0)
				shafts.tri_n(0, a0, b0, b0 + Vector3(0, h, 0), Vector3.UP, Vector3.UP, Vector3.UP, low, low, high)
				shafts.tri_n(0, a0, b0 + Vector3(0, h, 0), a0 + Vector3(0, h, 0), Vector3.UP, Vector3.UP, Vector3.UP, low, high, high)


static func _shaft_mesh(k: MeshKit) -> ArrayMesh:
	var m: ArrayMesh = k.build([ArtMats.get_mat("light_shaft")])
	return m if m.get_surface_count() > 0 else null


static func _walk(n: Node, root: Node3D) -> void:
	for c: Node in n.get_children():
		if c == root:
			continue
		# matched by script name, not class: referencing the classes would drag autoload-dependent scripts into the
		# compile chain of every headless test that loads this file
		var gname: String = ""
		var scr: Script = c.get_script() as Script
		if scr != null:
			gname = String(scr.get_global_name())
		if gname == "GateSwitch":
			_switch(c)
		elif gname == "Level01Canister":
			_canister(c)
		elif gname == "VaultPrize":
			_prize(c)
		elif c is StaticBody3D:
			_body(c as StaticBody3D)
		elif c is Node3D and not (c is CollisionObject3D):
			_walk(c, root)


static func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot_y: float = 0.0, shadows: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot_y
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## The lever's original box becomes a status lamp that still switches red to green; the housing is new.
static func _switch(sw: Node) -> void:
	for c: Node in sw.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			var lamp: MeshInstance3D = c as MeshInstance3D
			var sph: SphereMesh = SphereMesh.new()
			sph.radius = 0.055
			sph.height = 0.11
			sph.radial_segments = 10
			sph.rings = 5
			lamp.mesh = sph
			if sw.get("tall"):
				lamp.position = Vector3(0, 1.02, 0.17)
				_add_mesh(sw as Node3D, PropFactory.mesh("switch_stand", 0), Vector3.ZERO, 0.0, true)
			else:
				lamp.position = Vector3(0, 0.36, 0.0)
				_add_mesh(sw as Node3D, PropFactory.mesh("keypad_panel", 0), Vector3.ZERO)
			return


## Glass + brass vial around the canister's own glowing cylinder (kept as the power core, material and colour untouched).
static func _canister(ped: Node) -> void:
	for c: Node in ped.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
			var core: MeshInstance3D = c as MeshInstance3D
			(core.mesh as CylinderMesh).top_radius = 0.2
			(core.mesh as CylinderMesh).bottom_radius = 0.2
			_add_mesh(ped as Node3D, PropFactory.mesh("power_vial", 0), core.position)
			return


static func _prize(p: Node) -> void:
	var gem_holder: Node3D = null
	for c: Node in p.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			(c as MeshInstance3D).visible = false # the navy base box; its StaticBody3D collision stays
		elif c is Node3D and not (c is CollisionObject3D) and not (c is Label3D):
			for g: Node in c.get_children():
				if g is MeshInstance3D and (g as MeshInstance3D).mesh is SphereMesh:
					(g as MeshInstance3D).visible = false
					gem_holder = c as Node3D
	_add_mesh(p as Node3D, PropFactory.mesh("prize_pedestal", 0), Vector3.ZERO)
	if gem_holder != null:
		var gem: MeshInstance3D = _add_mesh(gem_holder, PropFactory.mesh("prize_gem", 0), Vector3.ZERO)
		gem.scale = Vector3.ONE * 0.85
		gem.position = Vector3(0, -0.12, 0)
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Props bodies whose box mesh is replaced by a real prop at the same footprint.
static func _body(b: StaticBody3D) -> void:
	var n: String = String(b.name)
	var mi: MeshInstance3D = null
	for c: Node in b.get_children():
		if c is MeshInstance3D:
			mi = c as MeshInstance3D
			break
	if mi == null or not mi.mesh is BoxMesh:
		return
	var size: Vector3 = (mi.mesh as BoxMesh).size
	var centre: Vector3 = b.global_position + mi.position
	var foot: Vector3 = centre - Vector3(0, size.y * 0.5, 0)
	var kind: String = ""
	var variant: int = 0
	if n.begins_with("Pedestal_"):
		kind = "plinth_step" if n == "Pedestal_centerpiece" else "pickup_pedestal"
	elif n == "LobbyDesk":
		kind = "reception_desk"
	elif n.begins_with("GiftShelf_"):
		kind = "shelf_unit"
	if kind == "":
		return
	mi.visible = false
	var parent: Node3D = b.get_parent() as Node3D
	var host: Node3D = parent if parent != null else b
	_add_mesh(host, PropFactory.mesh(kind, variant), foot - host.global_position, 0.0, true)
	if kind == "pickup_pedestal" or kind == "reception_desk" or kind == "shelf_unit":
		DecalKit.ao_blob(foot, Vector2(size.x + 0.9, size.z + 0.9), 0.0, 0.55)
