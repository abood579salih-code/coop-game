class_name Menu
extends Control

signal host_requested(player_name: String, port: int)
signal join_requested(player_name: String, ip: String, port: int)
signal launch_requested
signal leave_requested

const FONT = preload("res://ui_theme/fonts/Bangers-Regular.ttf")
const GOLD := Color("ffce42")
const CREAM := Color("fff6df")
const AQUA := Color("60e9ed")
const INK := Color("090e26")
const LEVELS := {"level_01":"Opening Night", "slice":"Short Heist", "power_lab":"Power Lab", "big_guy_lab":"Big Guy Lab"}
var stage := Control.new()
var panel := PanelContainer.new()
var box: VBoxContainer
var nickname: LineEdit
var port: LineEdit
var ip: LineEdit
var level: OptionButton
var roster: Array[Label] = []
var status: Label
var heading: Label
var joining := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(preload("res://ui/skyline.gd").new())
	add_child(stage)
	stage.size = Vector2(1280,720)
	resized.connect(_fit)
	_fit()
	var crew := preload("res://ui/lineup.gd").new()
	crew.position = Vector2(10,210)
	crew.size = Vector2(720,510)
	stage.add_child(crew)
	var logo := _label(stage,"CAPERS",182,GOLD,true)
	logo.position = Vector2(82,37)
	logo.rotation = -0.085
	logo.add_theme_color_override("font_outline_color",INK)
	logo.add_theme_constant_override("outline_size",24)
	logo.add_theme_color_override("font_shadow_color",Color("fa475e"))
	logo.add_theme_constant_override("shadow_offset_y",13)
	logo.add_theme_constant_override("shadow_outline_size",13)
	logo.pivot_offset = Vector2(240,100)
	logo.scale = Vector2.ONE * 0.6
	create_tween().tween_property(logo,"scale",Vector2.ONE,0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stage.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101a38")
	style.border_color = Color("516799")
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.shadow_color = INK
	style.shadow_offset = Vector2(8,10)
	style.shadow_size = 4
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 25
	style.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel",style)
	panel.custom_minimum_size.x = 460
	panel.resized.connect(func(): panel.position = Vector2(754,roundf((720-panel.size.y)/2)))
	_home()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _fit() -> void:
	stage.scale = Vector2.ONE * minf(size.x/1280,size.y/720)
	stage.position = (size-stage.size*stage.scale)*0.5

func _page(kicker: String, title: String) -> void:
	if box:
		panel.remove_child(box)
		box.queue_free()
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation",12)
	panel.add_child(box)
	_label(box,kicker,16,AQUA)
	heading = _label(box,title,56,CREAM,true)
	panel.reset_size.call_deferred()
	box.modulate.a = 0
	create_tween().tween_property(box,"modulate:a",1.0,0.22)

func _home() -> void:
	_page("1–4 PLAYERS    /    CO-OP HEIST","Plan the heist")
	_button("Host game",GOLD,func(): _setup(false)).grab_focus()
	_button("Join a crew",AQUA,func(): _setup(true))
	_button("Credits",CREAM,func(): add_child(Credits.new()),true)
	status = _label(box,"",16,GOLD)
	status.hide()

func error_message(message: String) -> void:
	status.text = message
	status.show()

func _setup(client: bool) -> void:
	joining = client
	_page("CREW SETUP    /    LAN","Join a crew" if client else "Host a heist")
	nickname = _field("Alias",Net.local_name)
	nickname.max_length = 16
	_label(box,"Mission   /   Match the host" if client else "Mission",16,AQUA)
	level = OptionButton.new()
	level.add_theme_font_size_override("font_size",24)
	for key: String in LEVELS:
		level.add_item(LEVELS[key])
		if key == Game.level_name:
			level.select(level.item_count-1)
	box.add_child(level)
	if client:
		ip = _field("Host IP","127.0.0.1")
	port = _field("Port",str(Net.DEFAULT_PORT))
	port.max_length = 5
	_button("Connect" if client else "Open lobby",GOLD,_submit)
	_button("Back",CREAM,_home,true)
	nickname.grab_focus()
	nickname.select_all()

func _submit() -> void:
	var number := port.text.to_int()
	if not port.text.is_valid_int() or number < 1 or number > 65535:
		port.clear()
		port.placeholder_text = "Use 1–65535"
		port.grab_focus()
		return
	Game.level_name = LEVELS.keys()[level.selected]
	var alias := nickname.text.strip_edges()
	if alias.is_empty():
		alias = "Player"
	if joining:
		join_requested.emit(alias,ip.text.strip_edges(),number)
	else:
		host_requested.emit(alias,number)

func lobby(number: int, host: bool) -> void:
	_page("PORT %d    /    %s" % [number,str(LEVELS.get(Game.level_name,"Heist")).to_upper()],"Crew lobby")
	roster.clear()
	for i in 4:
		var row := _label(box,"",23,CREAM)
		row.custom_minimum_size.y = 48
		row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.clip_text = true
		roster.append(row)
	if host:
		_button("Start heist",GOLD,func(): launch_requested.emit()).grab_focus()
	else:
		status = _label(box,"Connecting…",19,GOLD)
	_button("Leave lobby",CREAM,func(): leave_requested.emit(),true)
	Net.player_joined.connect(func(_id,_info): _refresh())
	Net.player_left.connect(func(_id): _refresh())
	_refresh()

func _refresh() -> void:
	heading.text = "Crew lobby   %d/4" % Net.players.size()
	for i in 4:
		roster[i].text = "0%d     +    Open slot" % (i+1)
		roster[i].add_theme_color_override("font_color",Color("8099c5"))
	for id: int in Net.players:
		var slot := Net.get_color_index(id)
		var tag := "    HOST" if id == 1 else ""
		roster[slot].text = "0%d     %s%s" % [slot+1,Net.get_player_name(id),tag]
		roster[slot].add_theme_color_override("font_color",GOLD if id == 1 else AQUA)
	if not Net.is_host() and not Net.players.is_empty():
		status.text = "Waiting for the host to start…"

func _label(parent: Control, caption: String, px: int, tint: Color, display := false) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",px)
	if display:
		l.add_theme_font_override("font",FONT)
	parent.add_child(l)
	return l

func _field(caption: String, value: String) -> LineEdit:
	var row := HBoxContainer.new()
	box.add_child(row)
	_label(row,caption,18,CREAM).custom_minimum_size.x = 94
	var field := LineEdit.new()
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.text = value
	row.add_child(field)
	return field

func _button(caption: String, tint: Color, action: Callable, ghost := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 42 if ghost else 64
	b.add_theme_font_size_override("font_size",23 if ghost else 32)
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.bg_color = Color.TRANSPARENT if ghost or state == "focus" else tint
		if state == "hover":
			style.bg_color = Color("26375a") if ghost else CREAM
		if state == "focus":
			style.set_border_width_all(2)
			style.border_color = CREAM
			style.set_expand_margin_all(3)
		b.add_theme_stylebox_override(state,style)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",CREAM if ghost else INK)
	b.pressed.connect(func(): Sfx.play(&"ui_click"); action.call())
	b.mouse_entered.connect(func(): Sfx.play(&"ui_hover",-10.0))
	box.add_child(b)
	return b
