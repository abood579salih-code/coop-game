extends Node3D
## Each hero has a signature silhouette. The two inlaid colors follow the slots.
const Gauntlet = preload("res://player/power_gauntlet.gd")
const GOLD := Color("ffbd41")
const INK := Color("171833")
const HEIGHTS := [1.39,1.51,1.28,1.46]
var crest: Node3D
var halo: Node3D
var _inks: Array[StandardMaterial3D] = []
var _fusion_mat: StandardMaterial3D
var _tween: Tween
var _pulse: MeshInstance3D
var _wave: Tween
var _mask: Node3D
var _time := 0.0
var _full := false
var _previous: Array[StringName] = [&"", &""]


func _mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.33
	mat.roughness = 0.31
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	return mat


func _mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = material
	obj.position = pos
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj


func _plate(parent: Node3D, p: Vector3, size: Vector3, angle: float, mat: Material) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = size
	var obj := _mesh(parent,block,mat,p)
	obj.rotation.z = angle
	return obj


# Paired edges form a pleated cloth panel or a swept metal fin.
func _strip(parent: Node3D, points: Array[Vector3], mat: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,points.size()-2,2):
		for j: int in [0,1,2,1,3,2]:
			surface.add_vertex(points[i+j])
	surface.generate_normals()
	_mesh(parent,surface.commit(),mat,Vector3.ZERO)


func setup(index: int, head: Node3D, chest: Node3D) -> void:
	var h: float = HEIGHTS[index]
	var gold := _mat(GOLD,0.14)
	var dark := _mat(INK)
	for i in 2:
		_inks.append(_mat(GOLD,0.85))
	crest = Node3D.new()
	chest.add_child(crest)
	crest.position = Vector3(0,h,0)
	_pulse = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .455
	ring.outer_radius = .475
	ring.ring_segments = 8
	ring.rings = 40
	_pulse.mesh = ring
	_pulse.visible = false
	_pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pulse)
	var depth: float = [0.17,0.235,0.171,0.154][index]
	# Two halves of a split diamond on the back.
	_plate(crest,Vector3(0,-0.075,depth),Vector3(.154,.154,.047),PI/4,dark)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		_strip(crest,[Vector3(s*.007,.016,depth+.026),Vector3(s*.085,-.074,depth+.026),
			Vector3(s*.007,-.075,depth+.048),Vector3(s*.007,-.166,depth+.026)],_inks[i])
	match index:
		0:
			_visor(head)
			_mask = Node3D.new()
			head.add_child(_mask)
			for i in 2:
				var s := 1.0 if i==0 else -1.0
				_strip(_mask,[Vector3(0,1.653,-.108),Vector3(0,1.552,-.068),
					Vector3(s*.048,1.641,-.085),Vector3(s*.046,1.567,-.062),
					Vector3(s*.082,1.656,.007),Vector3(s*.073,1.585,.013)],dark)
				_strip(_mask,[Vector3(0,1.59,-.094),Vector3(0,1.582,-.091),
					Vector3(s*.048,1.602,-.083),Vector3(s*.048,1.595,-.08),
					Vector3(s*.078,1.632,-.012),Vector3(s*.079,1.629,-.012)],_inks[i])
			# Twin racing pennants sweep over opposite shoulders.
			for i in 2:
				var s := 1.0 if i==0 else -1.0
				_strip(crest,[Vector3(s*.04,.054,.084),Vector3(s*.13,.04,.06),
					Vector3(s*.14,.056,.214),Vector3(s*.225,.02,.201),
					Vector3(s*.27,-.01,.33),Vector3(s*.35,-.083,.31),
					Vector3(s*.43,-.045,.51),Vector3(s*.49,-.079,.50)],_mat(Color("da2139")))
				_strip(crest,[Vector3(s*.136,.062,.21),Vector3(s*.159,.054,.224),
					Vector3(s*.27,-.005,.33),Vector3(s*.29,-.019,.33),
					Vector3(s*.43,-.042,.51),Vector3(s*.431,-.044,.51)],_inks[i])
		1:
			for i in 2:
				var s := 1.0 if i==0 else -1.0
				var pad := Node3D.new()
				crest.add_child(pad)
				pad.position = Vector3(s*.295,.022,0)
				pad.rotation.z = -s*.32
				for j in 3:
					var shell := CylinderMesh.new()
					shell.radial_segments = 8
					shell.rings = 1
					shell.top_radius = .103+j*.022
					shell.bottom_radius = shell.top_radius+.024
					shell.height = .049
					var item := _mesh(pad,shell,[dark,_inks[i],dark][j],Vector3(0,.094-.042*j,0))
					item.scale.z = 1.28
				_plate(pad,Vector3(0,.125,0),Vector3(.129,.019,.129),PI/4,gold)
				_plate(pad,Vector3(0,.036,-.212),Vector3(.074,.074,.019),PI/4,gold)
		2:
			# Punk crown and glowing monster eyes above the hood.
			for i in 2:
				var s := 1.0 if i==0 else -1.0
				_plate(crest,Vector3(s*.096,.017,.147),Vector3(.115,.029,.046),s*.32,_inks[i])
				for j in 3:
					var spike := CylinderMesh.new()
					spike.radial_segments = 6
					spike.rings = 1
					spike.bottom_radius = .041
					spike.top_radius = .002
					spike.height = .19-.036*j
					var cone := _mesh(crest,spike,_inks[i] if j!=1 else dark,Vector3(s*(.152+.044*j),.087-.036*j,.086))
					cone.rotation.z = -s*(.39+j*.31)
		3:
			var velvet := _mat(Color("103442"))
			var silk := _mat(Color("159b99"))
			# A permanent half cape flares into a second mantle on power pickup.
			for i in 2:
				var s := -1.0 if i==0 else 1.0
				var cape := Node3D.new()
				if i==0:
					chest.add_child(cape)
					cape.position.y = h
				else:
					crest.add_child(cape)
				var panel: Array[Vector3] = []
				for j in 13:
					var t := j/12.0
					var fold := .037*sin(t*PI*5)
					panel.append(Vector3(s*(.02+.191*t),.055-.04*t,.089))
					panel.append(Vector3(s*(.003+.424*t),-.92-.20*t,.36+fold))
				_strip(cape,panel,velvet if i==0 else silk)
				_strip(cape,[panel[22]+Vector3.FORWARD*.005,panel[24]+Vector3.FORWARD*.005,panel[23]+Vector3.FORWARD*.005,panel[25]+Vector3.FORWARD*.005],gold if i==0 else _inks[1])
				_plate(cape,Vector3(s*.125,.018,-.087),Vector3(.057,.057,.023),PI/4,gold)
	halo = Node3D.new()
	chest.add_child(halo)
	halo.position = Vector3(0,h+.026,.26)
	_fusion_mat = _mat(Color("ffdf73"),1.3)
	for i in 8:
		var theta := TAU*i/8
		var radial := Vector3(cos(theta),sin(theta),0)
		_plate(halo,radial*.417,Vector3(.155,.024,.026),theta+PI/2,_fusion_mat)
		if i%2==0:
			_plate(halo,radial*.49,Vector3(.065,.065,.036),theta+PI/4,gold)
	fuse(&"")


func _visor(head: Node3D) -> void:
	var lens := _mat(Color("f9a408"),.19)
	lens.metallic = .55
	var trim := _mat(INK)
	var gleam := _mat(Color("fff2b3"),.64)
	for layer in 3:
		var points: Array[Vector3] = []
		for i in range(-12,13):
			var u := i/12.0
			var edge := absf(u)
			var z := -.104+.084*pow(edge,2.3)-layer*.003
			var x := u*(.088-.003*layer)
			var top := 1.705+.008*edge-.004*layer-.012*pow(edge,8)
			var bottom := 1.646+.022*maxf(0,1-edge*3)+.012*edge+.004*layer+.013*pow(edge,8)
			points.append(Vector3(x,top,z))
			points.append(Vector3(x,top-.004 if layer==2 else bottom,z))
		_strip(head,points,[trim,lens,gleam][layer])


func equip(slots: Array[StringName], instant: bool) -> void:
	var count := 0
	var picked := -1
	for i in 2:
		var color := Gauntlet.tint(slots[i]) if slots[i]!=&"" else GOLD
		_inks[i].albedo_color = color
		_inks[i].emission = color
		if slots[i]!=&"":
			count+=1
			if slots[i] != _previous[i]:
				picked = i
		_previous[i] = slots[i]
	_full = count==2
	if _mask:
		_mask.visible = count>0
	if _wave:
		_wave.kill()
	_pulse.visible = false
	if picked >= 0 and not instant:
		_pulse.material_override = _inks[picked]
		_pulse.visible = true
		_pulse.position.y = .08
		_pulse.scale = Vector3.ONE*.48
		_wave = create_tween().set_parallel()
		_wave.tween_property(_pulse,"position:y",1.96,.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_wave.tween_property(_pulse,"scale",Vector3.ONE*1.22,.26)
		_wave.tween_property(_pulse,"scale",Vector3.ONE*.01,.2).set_delay(.26)
		_wave.chain().tween_property(_pulse,"visible",false,0)
	var target := Vector3.ONE if count else Vector3.ONE*.001
	if _tween:
		_tween.kill()
	if instant:
		crest.visible = count>0
		crest.scale = target
	else:
		crest.visible = true
		_tween = create_tween()
		_tween.tween_property(crest,"scale",target,.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(crest,"visible",count>0,0)


func fuse(id: StringName) -> void:
	halo.visible = id != &""
	var hue: Color = {&"big_door": Color("ffe340"), &"elevator": Color("5efbf1"), &"pocket_rocket": Color("ff5268")}.get(id,GOLD)
	_fusion_mat.albedo_color = hue
	_fusion_mat.emission = hue


func _process(delta: float) -> void:
	_time += delta
	if halo.visible:
		halo.rotation.z += delta*1.8
		halo.scale = Vector3.ONE*(1+.04*sin(_time*7))
	if crest.visible:
		for ink in _inks:
			ink.emission_energy_multiplier = 1.12+.35*sin(_time*5) if _full else .64
