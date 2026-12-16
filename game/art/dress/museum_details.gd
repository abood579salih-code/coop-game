extends RefCounted
## Decorative only. Build once per level, one surface per finish, no extra lights.
const ORIGIN := Vector3(65, 6, 17)

static func _finish(parent: Node3D, kit: MeshKit, label: String, pos: Vector3, yaw := 0.0) -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("ffce80")
	glow.emission_enabled = true
	glow.emission = Color("ffb654")
	glow.emission_energy_multiplier = 2.0
	var unit := MeshInstance3D.new()
	unit.name = label
	unit.mesh = kit.build([ArtMats.get_mat("steel_dark"), ArtMats.get_mat("brass"), glow, ArtMats.get_mat("light_strip_cool")])
	unit.position = pos
	unit.rotation.y = yaw
	unit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unit.visibility_range_end = 48
	parent.add_child(unit)


static func entrance(parent: Node3D) -> void:
	# Velvet exhibition standards, repeated gilded chevrons and crown relief.
	var cloth := MeshKit.new(1)
	var mounts := MeshKit.new(4)
	for x: float in [60.4,73.6]:
		cloth.box(0,Vector3(x,4.5,40.13),Vector3(1.94,5.4,0.075))
		mounts.box(1,Vector3(x,7.18,40.18),Vector3(2.24,0.094,0.16),0.026)
		for s: float in [-1.0,1.0]:
			mounts.box(1,Vector3(x+0.884*s,4.5,40.18),Vector3(0.034,5.25,0.024))
			for y: float in [2.48,2.65,6.5]:
				_bar(mounts,1,Vector3(x,y,40.19),Vector3(x+0.88*s,y+0.49,40.19),0.042)
		_crown(mounts,Vector3(x,4.77,40.203),0.84)
		for i: int in 13:
			var ray := Vector3(sin(i*PI/12),cos(i*PI/12),0)
			var center := Vector3(x,4.77,40.186)
			for sign_x: float in [-1.0,1.0]:
				var dir := Vector3(sign_x*ray.x,ray.y,0)
				if sign_x < 0 and i%12==0:
					continue
				_bar(mounts,1,center+dir*0.61,center+dir*(0.79 if i%2==0 else 0.7),0.021)
	var banners := MeshInstance3D.new()
	banners.mesh = cloth.build([ArtMats.get_mat("velvet")])
	banners.name = "ExhibitionStandards"
	parent.add_child(banners)
	_finish(parent,mounts,"GildedCrests",Vector3.ZERO)

	var k := MeshKit.new(4)
	k.box(0, Vector3.ZERO, Vector3(6.1, 0.72, 0.14), 0.04)
	for s: float in [-1.0, 1.0]:
		k.box(1, Vector3(0, 0.327*s, 0.078), Vector3(6.04, 0.035, 0.04))
		k.box(1, Vector3(2.99*s, 0, 0.078), Vector3(0.035, 0.66, 0.04))
		k.box(2, Vector3.ZERO, Vector3(0.15,0.15,0.03), 0.0, Color.WHITE,
			Transform3D(Basis(Vector3.BACK, PI/4), Vector3(2.68*s,0,0.083)))
	_finish(parent, k, "MuseumMarquee", Vector3(67,5.91,43.10))


static func _ring(k: MeshKit, slot: int, radius: float, section: float, y: float) -> void:
	k.torus(slot, radius, section, 96, 6, Color.WHITE,
		Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3.UP*y))


static func vault(parent: Node3D) -> void:
	# A dial inset around the prize mirrors the suspended lock mechanism above it.
	var k := MeshKit.new(4)
	for radius: float in [2.16, 2.30, 3.42, 3.58, 4.36]:
		_ring(k, 1, radius, 0.019, 0.012)
	_ring(k, 2, 2.25, 0.012, 0.017)
	for i: int in 96:
		var xf := Transform3D(Basis(Vector3.UP, TAU*i/96.0), Vector3.ZERO)
		var size := 0.58 if i%8==0 else (0.32 if i%2==0 else 0.16)
		k.box(2 if i%8==0 else 1, Vector3(0,0.014,3.69+size/2), Vector3(0.046,0.012,size),0,Color.WHITE,xf)
		if i%4 == 0:
			k.box(1,Vector3(0,0.016,2.85),Vector3(0.026,0.012,1.04),0,Color.WHITE,xf)
	# Twelve hanging escapement housings with recessed amber light and steel ribs.
	for r: float in [2.62,3.12]:
		_ring(k,0,r,0.082,4.48)
		_ring(k,1,r,0.032,4.38)
	_ring(k,2,2.83,0.025,4.38)
	for i: int in 36:
		var xf := Transform3D(Basis(Vector3.UP,TAU*i/36.0),Vector3.ZERO)
		k.box(0,Vector3(0,4.55,2.86),Vector3(0.21,0.22,0.69),0.025,Color.WHITE,xf)
		k.box(1,Vector3(0,4.44,2.86),Vector3(0.10,0.025,0.65),0,Color.WHITE,xf)
		if i%3==0:
			k.box(0,Vector3(0,5.08,2.86),Vector3(0.12,0.96,0.12),0,Color.WHITE,xf)
			k.box(2,Vector3(0,4.52,3.21),Vector3(0.12,0.07,0.02),0,Color.WHITE,xf)
	_finish(parent,k,"VaultDial",ORIGIN)
	# Shallow deposit drawers hug the three uninterrupted walls, away from the west door.
	for wall: int in 3:
		var bank := MeshKit.new(4)
		for bay: int in 8:
			var x := -10.5+3.0*bay
			for side: float in [-1.0,1.0]:
				bank.box(1,Vector3(x+side*1.44,2.78,0.047),Vector3(0.026,4.98,0.024))
			bank.box(3,Vector3(x,4.95,0.062),Vector3(2.12,0.026,0.018))
			for row: int in 7:
				for col: int in 3:
					var p := Vector3(x+(col-1)*0.92,0.66+row*0.59,0.025)
					bank.box(0,p,Vector3(0.889,0.553,0.045),0.0)
					bank.box(1,p+Vector3(0,0.046,0.033),Vector3(0.237,0.063,0.026))
					bank.box(0,p+Vector3(0,0.046,0.05),Vector3(0.16,0.029,0.012))
					if (bay*7+row*3+col)%11==0:
						bank.box(2,p+Vector3(0.344,0.18,0.029),Vector3(0.058,0.025,0.016))
		var anchor: Vector3 = [Vector3(66,6,2),Vector3(78,6,14),Vector3(66,6,26)][wall]
		_finish(parent,bank,"DepositBank%d"%wall,anchor, -PI*wall/2)

static func _bar(kit: MeshKit, slot: int, a: Vector3, b: Vector3, width: float) -> void:
	var axis := b-a
	var frame := Transform3D(Basis(Vector3.BACK,atan2(axis.y,axis.x)),(a+b)*0.5)
	kit.box(slot,Vector3.ZERO,Vector3(axis.length(),width,0.016),0,Color.WHITE,frame)


static func _crown(kit: MeshKit, p: Vector3, scale: float) -> void:
	var points := [Vector2(-0.35,-0.16),Vector2(-0.51,0.24),Vector2(-0.19,0.04),
		Vector2(0,0.37),Vector2(0.19,0.04),Vector2(0.51,0.24),Vector2(0.35,-0.16),Vector2(-0.35,-0.16)]
	for i: int in range(1,points.size()):
		var a: Vector2 = points[i-1]
		var b: Vector2 = points[i]
		_bar(kit,1,p+Vector3(a.x,a.y,0)*scale,p+Vector3(b.x,b.y,0)*scale,0.067*scale)
	_bar(kit,2,p+Vector3(-0.32,-0.27,0)*scale,p+Vector3(0.32,-0.27,0)*scale,0.04*scale)


static func lobby(parent: Node3D) -> void:
	# Partition spans x54–64 and x66–78. Keep the existing turnstile gap clear.
	var k := MeshKit.new(4)
	for x: float in [55,57,59,61,63,67,69,71,73,75,77]:
		for y: float in [0.14,0.32,1.94,2.12]:
			k.box(1,Vector3(x,y,0),Vector3(2.0,0.035,0.044))
		for side: float in [-1,1]:
			k.box(1,Vector3(x+side*0.925,1.13,0),Vector3(0.022,1.6,0.038))
			_bar(k,1,Vector3(x+side*0.925,1.60,0),Vector3(x+side*0.58,1.94,0),0.028)
			_bar(k,1,Vector3(x+side*0.925,0.66,0),Vector3(x+side*0.58,0.32,0),0.028)
		if int(x)%4==3:
			for offset: float in [-0.22,0,0.22]:
				var xf := Transform3D(Basis(Vector3.BACK, PI/4),Vector3(x+offset,1.13,0.008))
				k.box(1,Vector3.ZERO,Vector3(0.105,0.105,0.018),0,Color.WHITE,xf)
		else:
			k.box(0,Vector3(x,1.13,0),Vector3(1.0,1.0,0.04),0,Color.WHITE,Transform3D.IDENTITY)
			_crown(k,Vector3(x,1.13,0.034),0.78)
	for x: float in [63.91,66.09]:
		k.box(1,Vector3(x,1.1,0.012),Vector3(0.125,2.2,0.04))
		k.box(2,Vector3(x,1.1,0.041),Vector3(0.037,2.0,0.018))
	_finish(parent,k,"AdmissionsBrass",Vector3(0,0,27.128))
	var sign_text := Label3D.new()
	sign_text.text = "STAFF  ONLY"
	sign_text.font_size = 84
	sign_text.pixel_size = 0.0028
	sign_text.modulate = Color("ffdb91")
	sign_text.position = Vector3(63,1.58,27.165)
	sign_text.visibility_range_end = 19.0
	parent.add_child(sign_text)
