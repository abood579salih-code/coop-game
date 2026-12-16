class_name FusionBookBoard
extends Node3D
## The Fusion Book wall in the Morgue (HQ): one card per fusion recipe in game/fusions/defs. A fusion this profile has found shows
## its name, the two powers, "Discovered by A & B", the date it was first seen and how often it has been used; the rest are
## "???" silhouettes. Data is the Meta profile key `fusion_book` (game/moments/fusion_book.gd). Local view of this peer's own save.
## `entries()` is pure (unit tested); the board draws a Control tree into a SubViewport, redrawn only when the profile changes.

const SIZE: Vector2i = Vector2i(1280, 720)
const PLANE: Vector2 = Vector2(3.4, 1.9125)
const CARD_COLS: int = 4
const CREAM: Color = Color("F2E6D0")
const INK: Color = Color("1C1B1A")
const RED: Color = Color("D8322A")
const GREEN: Color = Color("2F5D50")
const GOLD: Color = Color("F5B800")
const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var entries_shown: Array[Dictionary] = []
var found: int = 0

var _vp: SubViewport
var _panel: MeshInstance3D


## One row per recipe (order: power_a, then power_b), discovered or not. `defs` = Array of FusionDef (or anything with the same
## properties). Pure: reads the profile through FusionBook, never writes to it.
static func entries(profile: Dictionary, defs: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var book: Dictionary = FusionBook.book(profile)
	for d: Variant in defs:
		var id: String = String(d.id)
		var e: Variant = book.get(id)
		var row: Dictionary = {"id": id, "found": e is Dictionary, "name": "???", "powers": "", "caption": "", "date": "", "count": 0}
		if e is Dictionary:
			var ed: Dictionary = e
			row["name"] = String(d.display_name)
			row["powers"] = "%s + %s" % [String(d.power_a).capitalize(), String(d.power_b).capitalize()]
			row["caption"] = FusionBook.caption(profile, id)
			row["date"] = date_text(int(ed.get("first_unix", 0)))
			row["count"] = int(ed.get("count", 1))
		out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["found"] != b["found"]:
			return bool(a["found"]) # found ones first
		return String(a["id"]) < String(b["id"]))
	return out


## Every FusionDef. Loaded at runtime: fusion_system.gd references the Log autoload, which -s test scripts cannot compile against.
static func recipe_defs() -> Array:
	return (load("res://fusions/fusion_system.gd") as GDScript).call("defs")


## "16 Dec 2026" (UTC).
static func date_text(unix: int) -> String:
	if unix <= 0:
		return "a long time ago"
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%d %s %d" % [int(dt["day"]), MONTHS[int(dt["month"]) - 1], int(dt["year"])]


func _ready() -> void:
	_build()
	set_profile({})


func _build() -> void:
	_vp = SubViewport.new()
	_vp.name = "FusionBookView"
	_vp.size = SIZE
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	# oak frame (4 bars) and the page, facing +Z in local space
	var k: MeshKit = MeshKit.new(1)
	var w: float = PLANE.x
	var h: float = PLANE.y
	k.box(0, Vector3(0, h * 0.5 + 0.04, -0.02), Vector3(w + 0.16, 0.09, 0.06), 0.01)
	k.box(0, Vector3(0, -h * 0.5 - 0.04, -0.02), Vector3(w + 0.16, 0.09, 0.06), 0.01)
	k.box(0, Vector3(-w * 0.5 - 0.04, 0, -0.02), Vector3(0.09, h + 0.18, 0.06), 0.01)
	k.box(0, Vector3(w * 0.5 + 0.04, 0, -0.02), Vector3(0.09, h + 0.18, 0.06), 0.01)
	var frame: MeshInstance3D = MeshInstance3D.new()
	frame.name = "Frame"
	frame.mesh = k.build([HqMats.get_mat("oak")])
	add_child(frame)
	var pm: QuadMesh = QuadMesh.new()
	pm.size = PLANE
	_panel = MeshInstance3D.new()
	_panel.name = "Page"
	_panel.mesh = pm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _vp.get_texture()
	mat.roughness = 0.9
	mat.emission_enabled = true # a little self-light so the wall reads from across the room
	mat.emission_texture = _vp.get_texture()
	mat.emission_energy_multiplier = 0.25
	_panel.material_override = mat
	_panel.position = Vector3(0, 0, 0.011)
	add_child(_panel)


## Rebuild the page from this peer's profile (Meta.profile()) and the recipe defs.
func set_profile(profile: Dictionary, defs: Array = []) -> void:
	if defs.is_empty():
		defs = recipe_defs()
	entries_shown = entries(profile, defs)
	found = 0
	for e: Dictionary in entries_shown:
		if bool(e["found"]):
			found += 1
	for c: Node in _vp.get_children():
		c.queue_free()
	_vp.add_child(_page(entries_shown, found))
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


static func _label(parent: Control, text: String, pos: Vector2, sz: Vector2, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	parent.add_child(l)
	return l


## A question-mark silhouette: two dark head-and-shoulders shapes overlapping, as if two heroes were high-fiving in the dark.
class Silhouette extends Control:
	func _draw() -> void:
		var c: Color = Color(0.1, 0.09, 0.09, 0.9)
		for s: float in [-1.0, 1.0]:
			var cx: float = size.x * 0.5 + s * size.x * 0.17
			draw_circle(Vector2(cx, size.y * 0.3), size.y * 0.16, c)
			draw_rect(Rect2(cx - size.x * 0.13, size.y * 0.5, size.x * 0.26, size.y * 0.5), c)
		var f: Font = ThemeDB.fallback_font
		draw_string(f, Vector2(size.x * 0.5 - 30, size.y * 0.72), "?", HORIZONTAL_ALIGNMENT_CENTER, 60, 120, Color(0.98, 0.93, 0.78, 1.0))


static func _page(rows: Array[Dictionary], found_n: int) -> Control:
	var root: Control = Control.new()
	root.size = Vector2(SIZE)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("2b2a26")
	bg.size = Vector2(SIZE)
	root.add_child(bg)
	var inner: ColorRect = ColorRect.new()
	inner.color = CREAM
	inner.position = Vector2(20, 20)
	inner.size = Vector2(SIZE) - Vector2(40, 40)
	root.add_child(inner)
	_label(root, "THE FUSION BOOK", Vector2(40, 30), Vector2(760, 90), 64, RED, HORIZONTAL_ALIGNMENT_LEFT)
	_label(root, "%d of %d fusions found. Two heroes, one high five." % [found_n, rows.size()], Vector2(44, 112), Vector2(900, 40), 26, INK, HORIZONTAL_ALIGNMENT_LEFT)
	var rule: ColorRect = ColorRect.new()
	rule.color = INK
	rule.position = Vector2(40, 158)
	rule.size = Vector2(SIZE.x - 80, 4)
	root.add_child(rule)
	var n: int = rows.size()
	var cols: int = mini(CARD_COLS, maxi(n, 1))
	var nrows: int = int(ceil(float(maxi(n, 1)) / float(cols)))
	var gap: float = 16.0
	var area: Rect2 = Rect2(40.0, 176.0, SIZE.x - 80.0, SIZE.y - 176.0 - 40.0)
	var cw: float = (area.size.x - gap * (cols - 1)) / cols
	var ch: float = minf((area.size.y - gap * (nrows - 1)) / nrows, 440.0)
	for i: int in n:
		var r: Dictionary = rows[i]
		var pos: Vector2 = area.position + Vector2((i % cols) * (cw + gap), (i / cols) * (ch + gap))
		var card: ColorRect = ColorRect.new()
		card.position = pos
		card.size = Vector2(cw, ch)
		card.color = Color("fffaf0") if bool(r["found"]) else Color("c9bda4")
		root.add_child(card)
		var edge: ColorRect = ColorRect.new()
		edge.position = pos
		edge.size = Vector2(cw, 8)
		edge.color = GREEN if bool(r["found"]) else Color("6b6252")
		root.add_child(edge)
		if bool(r["found"]):
			_label(root, String(r["name"]).to_upper(), pos + Vector2(8, 22), Vector2(cw - 16, 66), 40, RED)
			_label(root, String(r["powers"]), pos + Vector2(8, 96), Vector2(cw - 16, 48), 28, GREEN)
			var seal: ColorRect = ColorRect.new()
			seal.color = GOLD
			seal.position = pos + Vector2(cw * 0.5 - 45, 166)
			seal.size = Vector2(90, 90)
			root.add_child(seal)
			_label(root, "x%d" % int(r["count"]), pos + Vector2(cw * 0.5 - 45, 166), Vector2(90, 90), 34, INK)
			_label(root, String(r["caption"]), pos + Vector2(8, 280), Vector2(cw - 16, 70), 24, INK)
			_label(root, String(r["date"]), pos + Vector2(8, ch - 64), Vector2(cw - 16, 48), 22, Color("6b6252"))
		else:
			var sil: Silhouette = Silhouette.new()
			sil.position = pos + Vector2(10, 14)
			sil.size = Vector2(cw - 20, ch * 0.62)
			root.add_child(sil)
			_label(root, "???", pos + Vector2(8, ch * 0.62), Vector2(cw - 16, 76), 48, Color("3a352c"))
			_label(root, "Not discovered yet", pos + Vector2(8, ch - 64), Vector2(cw - 16, 48), 22, Color("5a5242"))
	return root
