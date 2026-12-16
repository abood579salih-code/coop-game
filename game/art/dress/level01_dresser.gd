class_name Level01Dresser
extends RefCounted
## Set dressing for level_01 "Opening Night": Gala Street (z 40..56), museum facade, interior art and furniture,
## roof clutter, skyline. All positions derive from the level's own metadata (room zones, markers, gates).


const Details = preload("res://art/dress/museum_details.gd")

static var batch: PropBatcher ## shadow-casting decor (cars, statues)
static var batch_ns: PropBatcher ## small decor without shadows


static func begin_batch() -> void:
	batch = PropBatcher.new()
	batch_ns = PropBatcher.new()


static func end_batch(root: Node3D) -> void:
	if not DecorCollision.visuals:
		batch = null
		batch_ns = null
		return
	batch.build(root, "DecorShadowed", true)
	batch_ns.build(root, "DecorSmall", false, 150.0)
	batch = null
	batch_ns = null


static func apply(world: Node3D) -> void:
	begin_batch()
	var root: Node3D = Node3D.new()
	root.name = "ArtDressing"
	world.add_child(root)
	Level01Boundary.apply(world)
	_street(world, root)
	if DecorCollision.visuals:
		_facade(world, root)
		_occluders(root)
	_museum(world, root)
	Level01StoryProps.apply_street(world, root, batch_ns)
	PlaceholderSwap.apply(world, root)
	StairKit.apply(world, root)
	FloorDecor.apply(world, root)
	if DecorCollision.visuals:
		_roof(root)
		# ring of facades closing the play area (street ends, back alley) in front of the far skyline, on continuous ground
		Backdrop.build_ground(root, -2.0, 82.0, -4.0, 56.0, 44.03, 52.87, -9.0, 89.0, -8.0, 58.0)
		Backdrop.build_skyline(root, Rect2(-30, -26, 142, 106), 190.0, 21)
		Backdrop.build_shop_row(root, Vector3(-10, 0, 58), Vector3.RIGHT, Vector3.BACK, 104.0, 5)
		Backdrop.build_shop_row(root, Vector3(-9, 0, -23), Vector3.BACK, Vector3.LEFT, 79.0, 15, false, 70.0)
		Backdrop.build_shop_row(root, Vector3(89, 0, -23), Vector3.BACK, Vector3.RIGHT, 79.0, 17, false, 70.0)
		Backdrop.build_shop_row(root, Vector3(-9, 0, -8), Vector3.RIGHT, Vector3.FORWARD, 98.0, 19, false, 70.0)
	StreetDresser.wet_reflectors(root, Vector3(0, 0, 48.5), Vector3.BACK, 4.2)
	end_batch(root)


static func collect_avoid(world: Node) -> Dictionary:
	var pts: Array[Vector4] = []
	var rects: Array[Rect2] = []
	for g: String in ["spawn_point", "escape_plant", "objective", "canister"]:
		for n: Node in world.get_tree().get_nodes_in_group(g):
			if n is Node3D and world.is_ancestor_of(n):
				var p: Vector3 = (n as Node3D).global_position
				pts.append(Vector4(p.x, p.y, p.z, 3.0))
	for n: Node in world.get_tree().get_nodes_in_group("exit_zone"):
		if n is Area3D and world.is_ancestor_of(n):
			for c: Node in n.get_children():
				if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
					var sz: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
					var cp: Vector3 = (c as CollisionShape3D).global_position
					rects.append(Rect2(cp.x - sz.x * 0.5, cp.z - sz.z * 0.5, sz.x, sz.z))
	return {"pts": pts, "rects": rects}


static func _street(world: Node3D, root: Node3D) -> void:
	var st: StreetDresser = StreetDresser.new()
	st.center = Vector3(0, 0, 48.5)
	st.d = Vector3.RIGHT
	st.side = Vector3.BACK
	st.length = 80.0
	st.cambered = true
	st.road_half = 4.2
	st.walk_a = 4.3
	st.walk_b = 3.3
	var av: Dictionary = collect_avoid(world)
	st.avoid = av["pts"]
	st.avoid_rects = av["rects"]
	# the van, news box and fire escape live in Props: keep clear of them too
	for pn: String in ["LaundryVan", "NewsBox"]:
		var n: Node = world.find_child(pn, true, false)
		if n is Node3D:
			var p: Vector3 = (n as Node3D).global_position
			st.avoid.append(Vector4(p.x, p.y, p.z, 4.5))
	st.avoid.append(Vector4(57.0, 0, 41.5, 3.5)) # fire escape landing
	st.avoid.append(Vector4(67.0, 0, 41.5, 4.0)) # museum front door
	st.batch = batch
	st.batch_ns = batch_ns
	st.build(root)
	# The laundry van is a gameplay box (collision stays); its mesh is hidden and a real van stands in its place.
	var van: Node = world.find_child("LaundryVan", true, false)
	if DecorCollision.visuals and van is Node3D:
		for vm: Node in van.get_children():
			if vm is MeshInstance3D:
				(vm as MeshInstance3D).visible = false
		var vp: Vector3 = (van as Node3D).global_position
		batch.add("laundry_van", 0, Transform3D(Basis.IDENTITY, Vector3(vp.x, 0.0, vp.z)))
	# the getaway truck's placeholder box (a marker's Proxy mesh, left in place) gets the ice-cream truck (4.5 x 2.2 m, true scale)
	if DecorCollision.visuals:
		for em: Node in world.get_tree().get_nodes_in_group("escape_plant"):
			if em is Marker3D and world.is_ancestor_of(em) and String(em.get_meta("escape", "")) == "getaway_car":
				var proxy: Node = em.get_node_or_null("Proxy")
				if proxy is MeshInstance3D:
					(proxy as MeshInstance3D).visible = false
				var ep: Vector3 = (em as Marker3D).global_position
				batch.add("laundry_van", 2, Transform3D(Basis.IDENTITY, Vector3(ep.x, ep.y, ep.z)))


## Culling aid only (no collision, never drawn): the museum's street wall hides the whole interior from anyone on Gala Street, so
## the small interior decor batches behind it are not drawn there. A gap is left at the front door (x 63.5..70.5) so the lobby
## stays visible through it; the occluders sit 0.2 m inside the wall plane.
static func _occluders(root: Node3D) -> void:
	for seg: Vector2 in [Vector2(0.0, 63.5), Vector2(70.5, 80.0)]:
		var oc: OccluderInstance3D = OccluderInstance3D.new()
		oc.name = "FacadeOccluder"
		var bx: BoxOccluder3D = BoxOccluder3D.new()
		bx.size = Vector3(seg.y - seg.x, 11.0, 0.3)
		oc.occluder = bx
		oc.position = Vector3((seg.x + seg.y) * 0.5, 5.5, 39.85)
		root.add_child(oc)


static func _facade(world: Node3D, root: Node3D) -> void:
	var k: MeshKit = MeshKit.new(4) # 0 painted frame / iron, 1 interior-mapped glass (window_pane shader), 2 unused, 3 limestone
	var z: float = 40.0
	var skip: Array[Vector2] = [Vector2(8, 26), Vector2(54, 60), Vector2(62, 73)]
	var rows: Array = [[1.3, 3.6, 28.0, 54.0], [7.4, 10.2, 3.0, 54.0]]
	for row: Array in rows:
		var x: float = row[2]
		var upper: bool = float(row[0]) > 5.0
		while x < row[3]:
			var skipped: bool = false
			for sk: Vector2 in skip:
				if x + 1.2 > sk.x and x - 1.2 < sk.y and row[0] < 5.0:
					skipped = true
			if not skipped:
				_window(k, x, float(row[0]), float(row[1]), z, upper, int(x * 10.0 + float(row[0]) * 3.0))
			x += 6.0 if row[0] < 5.0 else 5.0
	# corner quoins up both ends of the front, 4 drainpipes, a hopper head under the cornice
	for qx: float in [0.0, 80.0]:
		var sgn: float = 1.0 if qx < 40.0 else -1.0
		var y: float = 1.05
		var i: int = 0
		while y < 11.2:
			var qw: float = 0.62 if i % 2 == 0 else 0.42
			var proud: float = 0.07 if y < 3.0 else 0.11
			k.box(3, Vector3(qx + sgn * qw * 0.5, y + 0.2, z + proud * 0.5), Vector3(qw, 0.4, proud), 0.012)
			y += 0.44
			i += 1
	for px: float in [27.0, 56.0, 79.0]:
		k.cyl(0, 0.05, 11.3, 8, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(px, 0.25, z + 0.1)))
		k.box(0, Vector3(px, 0.3, z + 0.1), Vector3(0.16, 0.5, 0.16), 0.02)
		var by: float = 1.0
		while by < 11.0:
			k.box(0, Vector3(px, by, z + 0.075), Vector3(0.12, 0.04, 0.12), 0.0)
			by += 1.6
		k.box(0, Vector3(px, 11.45, z + 0.14), Vector3(0.28, 0.3, 0.2), 0.03)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "FacadeWindows"
	mi.mesh = k.build([ArtMats.get_mat("painted_dark"), ArtMats.get_mat("window_pane"), ArtMats.get_mat("window_dark"), ArtMats.get_mat("limestone")])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON # reveal, sill and hood shadows give the wall its depth
	mi.visibility_range_end = 140.0
	root.add_child(mi)
	# entrance
	var front := (load("res://assets/models/env/museum_portico/museum_portico.glb") as PackedScene).instantiate() as Node3D
	front.name = "MuseumFront"
	front.position = Vector3(67.0, 0, 40.0)
	root.add_child(front)
	Details.entrance(root)
	var title: Label3D = Label3D.new()
	title.text = "THE COLLECTOR"
	title.font_size = 160
	title.pixel_size = 0.0037
	title.modulate = Color("f5b800")
	title.outline_modulate = Color("5a3a00")
	title.outline_size = 8
	title.shaded = false
	title.position = Vector3(67.0, 5.91, 43.22)
	title.visibility_range_end = 120.0
	root.add_child(title)
	var sub: Label3D = Label3D.new()
	sub.text = "MUSEUM OF BORROWED GLORY"
	sub.font_size = 72
	sub.pixel_size = 0.0026
	sub.modulate = Color("f4e9c9")
	sub.outline_size = 12
	sub.outline_modulate = Color("1a1008")
	sub.shaded = false
	sub.position = Vector3(67.0, 4.55, 40.48)
	sub.visibility_range_end = 70.0
	root.add_child(sub)


## One facade window: glass 2 cm in front of the wall, painted frame with mullion and transom, limestone jambs, head with a
## keystone (upper floor: hood moulding, corbelled sill, and on a third of the bays a wrought-iron juliet balcony). Below 3 m
## nothing is more than 9 cm proud of the wall; above it may project up to 25 cm.
static func _window(k: MeshKit, x: float, y0: float, y1: float, z: float, upper: bool, salt: int, xf: Transform3D = Transform3D.IDENTITY, with_pane: bool = true) -> void:
	var bx: Callable = func(slot: int, c: Vector3, sz: Vector3, bev: float) -> void: k.box(slot, c, sz, bev, Color.WHITE, xf)
	var mid: float = (y0 + y1) * 0.5
	var h: float = y1 - y0
	var jp: float = 0.15 if upper else 0.085 # jamb and head projection
	var sp: float = 0.26 if upper else 0.09 # sill projection
	var jw: float = 0.26
	if with_pane:
		k.pane(1, Vector3(x, mid, z + 0.02), Vector3.RIGHT, Vector3.BACK, 1.8, h, float(salt % 997) * 0.01 + 0.003)
	# painted frame sits behind the surround: this is what makes the glass read as recessed
	bx.call(0, Vector3(x - 0.9, mid, z + 0.04), Vector3(0.1, h, 0.06), 0.01)
	bx.call(0, Vector3(x + 0.9, mid, z + 0.04), Vector3(0.1, h, 0.06), 0.01)
	bx.call(0, Vector3(x, mid, z + 0.04), Vector3(0.06, h, 0.06), 0.008)
	bx.call(0, Vector3(x, mid + 0.2, z + 0.04), Vector3(1.8, 0.06, 0.06), 0.008)
	# limestone surround
	bx.call(3, Vector3(x - 0.9 - jw * 0.5, mid + 0.1, z + jp * 0.5), Vector3(jw, h + 0.36, jp), 0.02)
	bx.call(3, Vector3(x + 0.9 + jw * 0.5, mid + 0.1, z + jp * 0.5), Vector3(jw, h + 0.36, jp), 0.02)
	bx.call(3, Vector3(x, y1 + 0.2, z + (jp + 0.03) * 0.5), Vector3(1.8 + jw * 2.0 + 0.1, 0.32, jp + 0.03), 0.025)
	bx.call(3, Vector3(x, y0 - 0.08, z + sp * 0.5), Vector3(1.8 + jw * 2.0 + 0.2, 0.16, sp), 0.03)
	if upper:
		bx.call(3, Vector3(x, y1 + 0.2, z + jp + 0.08), Vector3(0.3, 0.4, 0.1), 0.02) # keystone
		bx.call(3, Vector3(x, y1 + 0.42, z + (jp + 0.16) * 0.5), Vector3(1.8 + jw * 2.0 + 0.4, 0.07, jp + 0.16), 0.02) # hood
		for cbx: float in [-0.95, 0.95]:
			bx.call(3, Vector3(x + cbx, y0 - 0.24, z + 0.07), Vector3(0.14, 0.16, 0.14), 0.02) # corbels under the sill
		if salt % 3 == 0: # juliet balcony: floor plate, corner posts, top rail, balusters
			var bz: float = z + 0.36
			bx.call(0, Vector3(x, y0 + 0.0, z + 0.2), Vector3(2.3, 0.06, 0.4), 0.01)
			bx.call(0, Vector3(x, y0 + 1.0, bz), Vector3(2.3, 0.05, 0.05), 0.01)
			bx.call(0, Vector3(x - 1.15, y0 + 0.5, z + 0.2), Vector3(0.05, 1.0, 0.4), 0.01)
			bx.call(0, Vector3(x + 1.15, y0 + 0.5, z + 0.2), Vector3(0.05, 1.0, 0.4), 0.01)
			var nb: int = 20
			for b: int in nb + 1:
				bx.call(0, Vector3(x - 1.12 + 2.24 * float(b) / nb, y0 + 0.5, bz), Vector3(0.016, 0.96, 0.016), 0.0)


static func _room_box(world: Node, id: String) -> AABB:
	var zr: Node = world.find_child("Rooms", true, false)
	if zr != null:
		var a: Node = zr.get_node_or_null("Room_" + id)
		if a != null:
			var cs: CollisionShape3D = a.get_node_or_null("Shape") as CollisionShape3D
			if cs != null and cs.shape is BoxShape3D:
				var sz: Vector3 = (cs.shape as BoxShape3D).size
				return AABB(cs.global_position - sz * 0.5, sz)
	return AABB()


## Bakes a prop into the static batch. Statues cast shadows, everything small does not.
static func _place(_parent: Node3D, kind: String, variant: int, pos: Vector3, yaw: float, _vis_end: float = 60.0, scale: float = 1.0, _shadows: bool = true) -> void:
	if kind == "statue" and variant == 0:
		scale *= 0.26 # the decorative statues are the 10.5 m colossus shrunk to about 2.8 m with its plinth
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos)
	(batch if kind in ["statue", "car", "display_case"] else batch_ns).add(kind, variant, xf)


## Hangs a framed picture of scale `sc` on a wall: bottom edge 1.35 m above the floor (clear of the chair rail), top below
## the picture rail at 3.14 m. `pos.y` is the floor height. Odd variants are portrait (1.2 m tall at scale 1).
static func _hang(_parent: Node3D, variant: int, pos: Vector3, yaw: float, sc: float) -> void:
	var base_h: float = 1.0 if variant % 2 == 0 else 1.2
	sc = minf(sc, 1.6 / base_h)
	var y: float = 1.35 + base_h * sc * 0.5 + 0.13 * sc
	_place(_parent, "frame", variant, Vector3(pos.x, pos.y + y, pos.z), yaw, 50.0, sc)


static func _light_hint(parent: Node3D, kind: String, pos: Vector3, color: Color, energy: float, rng: float) -> void:
	var h: Marker3D = Marker3D.new()
	h.name = "LightHint_" + kind
	h.position = pos
	h.set_meta("kind", kind)
	h.set_meta("color", color)
	h.set_meta("energy", energy)
	h.set_meta("range", rng)
	parent.add_child(h)


## The Phone Booth: the prop, its collision box (decor layer) and a cool light hint stand where the level's `phone_booth`
## marker is (the marker's yaw faces the door). The greybox Proxy box is hidden when the real prop is drawn.
static func _phone_booth(world: Node3D, parent: Node3D) -> void:
	for n: Node in world.get_tree().get_nodes_in_group("phone_booth"):
		if not (n is Marker3D and world.is_ancestor_of(n)):
			continue
		var mk: Marker3D = n as Marker3D
		var pos: Vector3 = mk.global_position
		var fwd: Vector3 = mk.global_transform.basis.z # the door side (yaw of local +Z, robust at 180 degrees)
		_place(parent, "phone_booth", 0, pos, atan2(fwd.x, fwd.z))
		if DecorCollision.visuals:
			_light_hint(parent, "phone_booth", pos + Vector3(0, 1.45, 0), Color(0.62, 0.84, 1.0), 1.0, 5.0)
			var proxy: Node = mk.get_node_or_null("Proxy")
			if proxy is MeshInstance3D:
				(proxy as MeshInstance3D).visible = false


static func _chandelier(parent: Node3D, pos: Vector3, scale: float, hint_energy: float) -> void:
	if not DecorCollision.visuals:
		return
	var holder: Node3D = Node3D.new()
	holder.name = "Chandelier"
	holder.position = pos
	parent.add_child(holder)
	batch_ns.add("chandelier", 0, Transform3D(Basis.from_scale(Vector3.ONE * scale), pos))
	_light_hint(holder, "chandelier", Vector3(0, -1.2 * scale, 0), Color(1.0, 0.82, 0.55), hint_energy, 16.0)


static func _museum(world: Node3D, root: Node3D) -> void:
	var m: Node3D = Node3D.new()
	m.name = "MuseumProps"
	root.add_child(m)
	_phone_booth(world, m)
	var up: float = PI * 0.5
	# --- Hall of Borrowed Glory (gallery, x 2..26, z 2..24): paintings, statues in the corners, benches by the wall
	# Salon hangs: one picture per 4 m pilaster bay (bay centres at 4k + 2), three sizes, hung clear of the 1.2 m dado
	var pv: int = 0
	var hang: Array[float] = [1.3, 1.9, 1.0, 1.6, 1.2]
	for x: float in [6.0, 10.0, 14.0, 18.0, 22.0]:
		_hang(m, pv, Vector3(x, 0, 2.07), 0.0, hang[pv % 5])
		pv += 1
	for z: float in [6.0, 10.0, 14.0, 18.0, 22.0]:
		_hang(m, pv, Vector3(2.07, 0, z), up, hang[(pv + 2) % 5])
		pv += 1
	for x: float in [10.0, 18.0]:
		_hang(m, pv, Vector3(x, 0, 23.93), PI, hang[pv % 5])
		pv += 1
	_place(m, "statue", 0, Vector3(3.6, 0, 22.4), PI * 0.25, 60.0)
	_place(m, "statue", 0, Vector3(24.4, 0, 22.4), -PI * 0.25, 60.0)
	_place(m, "museum_bench", 0, Vector3(24.7, 0, 16.5), -up, 45.0)
	_place(m, "museum_bench", 0, Vector3(3.3, 0, 16.5), up, 45.0)
	_place(m, "potted_plant", 0, Vector3(3.2, 0, 3.2), 0.0, 50.0)
	_place(m, "potted_plant", 1, Vector3(24.8, 0, 3.2), 0.0, 50.0)
	_chandelier(m, Vector3(14.0, 5.5, 13.0), 1.2, 4.0)
	# --- Atrium (x 28..52, z 2..38): rope ring round the statue, plants, paintings, chandeliers high up
	var sc: Vector3 = Vector3(40.0, 0, 24.0)
	# The Collector's colossus (variant 1 = full size) replaces the gameplay statue's boxes visually: the six bodies keep
	# their collision and group, only their meshes are hidden. Nothing in the game shows or hides them.
	if DecorCollision.visuals:
		var colossus := (load("res://assets/models/env/collector_statue/collector_statue.glb") as PackedScene).instantiate() as Node3D
		colossus.position = sc
		m.add_child(colossus)
		Details.vault(m)
		Details.lobby(m)
	for sb: Node in world.get_tree().get_nodes_in_group("statue") if DecorCollision.visuals else []:
		if sb is StaticBody3D and world.is_ancestor_of(sb):
			for sm: Node in sb.get_children():
				if sm is MeshInstance3D:
					(sm as MeshInstance3D).visible = false
	var half: float = 4.0
	var ring: Array[Vector3] = []
	for i: int in 8:
		var a: float = float(i) / 8.0 * TAU
		var r: float = half / maxf(absf(cos(a)), absf(sin(a))) # square ring
		ring.append(sc + Vector3(cos(a) * r, 0, sin(a) * r))
	for i: int in ring.size():
		_place(m, "stanchion", 0, ring[i], 0.0, 50.0)
		var a1: Vector3 = ring[i]
		var b1: Vector3 = ring[(i + 1) % ring.size()]
		var dv: Vector3 = b1 - a1
		batch_ns.add("rope", int(dv.length() * 10.0), Transform3D(Basis(Vector3.UP, atan2(-dv.z, dv.x)), a1 + Vector3(0, 0.95, 0)))
	for pos: Vector3 in [Vector3(28.8, 0, 2.8), Vector3(51.2, 0, 2.8), Vector3(28.8, 0, 37.2), Vector3(51.2, 0, 37.2)]:
		_place(m, "potted_plant", int(pos.x) % 2, pos, 0.0, 60.0, 1.3)
	for z: float in [6.0, 10.0, 30.0, 34.0]:
		_hang(m, int(z), Vector3(28.07, 0, z), up, hang[int(z) % 5] + 0.4)
	for z: float in [10.0, 30.0]:
		_hang(m, int(z) + 1, Vector3(51.93, 0, z), -up, hang[int(z) % 5] + 0.4)
	for x: float in [34.0, 46.0]:
		_hang(m, int(x), Vector3(x, 0, 2.07), 0.0, hang[int(x) % 5] + 0.4)
	for pos: Vector3 in [Vector3(31.0, 11.7, 22.0), Vector3(49.0, 11.7, 22.0), Vector3(40.0, 11.7, 8.0), Vector3(40.0, 11.7, 34.0)]:
		_chandelier(m, pos, 1.9, 6.0)
	# --- Lobby (x 54..78, z 12..38): benches and plants flanking the entrance, chandelier over the visitor side
	_place(m, "museum_bench", 0, Vector3(58.5, 0, 36.9), PI, 45.0)
	_place(m, "museum_bench", 0, Vector3(75.0, 0, 36.9), PI, 45.0)
	_place(m, "potted_plant", 0, Vector3(63.0, 0, 37.0), 0.0, 50.0, 1.2)
	_place(m, "potted_plant", 1, Vector3(71.0, 0, 37.0), 0.0, 50.0, 1.2)
	for z: float in [18.0, 30.0]:
		_hang(m, int(z), Vector3(54.07, 0, z), up, hang[int(z) % 5])
	_chandelier(m, Vector3(66.0, 5.5, 32.0), 1.3, 4.0)
	StairKit.columns(Rect2(32, 16, 16, 18), batch)
	_place(m, "display_case", 0, Vector3(76.2, 0, 33.0), 0.0, 40.0)
	# --- Gift shop and security: a painting each
	_hang(m, 2, Vector3(60.0, 0, 2.07), 0.0, 1.3)
	# --- Vault door wheel
	for g: Node in world.get_tree().get_nodes_in_group("gate"):
		if g is Node3D and world.is_ancestor_of(g) and String(g.get_meta("gate_id", "")) == "vault_door":
			var gp: Vector3 = (g as Node3D).global_position
			if DecorCollision.visuals:
				batch_ns.add("vault_ring", 0, Transform3D(Basis(Vector3.UP, -up).scaled(Vector3.ONE * 0.62), Vector3(gp.x - 0.32, gp.y, gp.z)))
	DoorKit.apply(world)
	_wear(m)
	if DecorCollision.visuals:
		_ceilings(m)
	Level01StoryProps.apply_interior(world, m, batch_ns)
	# --- Upper floor plants (mezzanine corners). Keep a pot at least 1.2 m off the south wall (z 38): at z 36.8 the 0.84 m pot
	# left a 0.78 m gap, narrower than the 0.8 m player capsule, which wedged players and lifted them onto the rim (soft-lock).
	for pos: Vector3 in [Vector3(30.0, 6.0, 36.2), Vector3(47.2, 6.0, 36.2)]:
		_place(m, "potted_plant", 1, pos, 0.0, 50.0, 1.2)


## Floor wear along the main traffic paths: long, soft scuff decals (baked into the decal batch, no extra draws).
static func _wear(_m: Node3D) -> void:
	var paths: Array = [
		[Vector3(67, 0, 38), Vector3(65, 0, 27), 3.2], # front door to the turnstile
		[Vector3(65, 0, 24), Vector3(54, 0, 20), 2.6], # lobby to the atrium door
		[Vector3(54, 0, 20), Vector3(40, 0, 33), 3.0], # atrium approach
		[Vector3(40, 0, 33), Vector3(28, 0, 12), 3.0],
		[Vector3(27, 0, 12), Vector3(14, 0, 8), 2.6], # atrium to the gallery
		[Vector3(14, 0, 8), Vector3(8, 0, 20), 2.6],
	]
	var yaw_off: float = 0.0
	for p: Array in paths:
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		var d: Vector3 = b - a
		var steps: int = maxi(int(d.length() / 3.0), 1)
		for i: int in steps:
			var c: Vector3 = a + d * ((float(i) + 0.5) / float(steps))
			DecalKit.stain(DecalKit.Tile.SCUFFS, c, Vector2(float(p[2]), d.length() / float(steps) + 1.0), atan2(d.z, d.x) + PI * 0.5 + yaw_off, Color(1, 1, 1, 0.5), 0.013)
		yaw_off += 0.7


## Coffered ceilings, cove light strips and the skylight frame. Heights: ground ceilings at 5.5, upper floor at 11.7.
static func _ceilings(m: Node3D) -> void:
	var warm: Array = [ArtMats.get_mat("plaster"), ArtMats.get_mat("brass"), ArtMats.get_mat("light_strip"), ArtMats.get_mat("plaster_dark")]
	var steel: Array = [ArtMats.get_mat("steel_dark"), ArtMats.get_mat("brass"), ArtMats.get_mat("light_strip_cool"), ArtMats.get_mat("concrete_dark")]
	var hole: Rect2 = Rect2(32, 16, 16, 18)
	CeilingDresser.coffers(m, "CeilGallery", [{"rect": Rect2(2, 2, 24, 22), "y": 5.5, "cornice": false}], 3.0, warm, 60.0)
	CeilingDresser.coffers(m, "CeilLobby", [{"rect": Rect2(54, 12, 24, 26), "y": 5.5, "cornice": false}], 3.2, warm, 60.0)
	CeilingDresser.coffers(m, "CeilAtrium", [
		{"rect": Rect2(28, 2, 24, 14), "y": 5.5, "cornice": false},
		{"rect": Rect2(28, 16, 4, 18), "y": 5.5, "cornice": false},
		{"rect": Rect2(48, 16, 4, 18), "y": 5.5, "cornice": false},
		{"rect": Rect2(28, 34, 24, 4), "y": 5.5, "cornice": false},
		{"rect": Rect2(28, 12, 24, 26), "y": 11.7, "hole": hole}], 3.0, warm, 80.0)
	CeilingDresser.strips(m, "CeilLaserHall", Rect2(28, 2, 24, 8), 11.7, true, 2, steel, 60.0)
	CeilingDresser.strips(m, "CeilVault", Rect2(54, 2, 24, 24), 11.7, false, 4, steel, 60.0)
	CeilingDresser.strips(m, "CeilSecurity", Rect2(2, 2, 24, 16), 11.7, true, 3, steel, 50.0)
	CeilingDresser.skylight_frame(m, "SkylightFrame", hole, 11.95, [ArtMats.get_mat("painted_dark"), ArtMats.get_mat("brass"), ArtMats.get_mat("light_strip"), ArtMats.get_mat("plaster_dark")])


static func _roof(root: Node3D) -> void:
	var r: Node3D = Node3D.new()
	r.name = "RoofProps"
	root.add_child(r)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	for x: float in [8.0, 18.0, 30.0, 44.0, 70.0]:
		batch_ns.add("rooftop_unit", int(x) % 2, Transform3D(Basis.IDENTITY, Vector3(x, 12.0, 3.4)))
