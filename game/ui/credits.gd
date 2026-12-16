class_name Credits
extends Control
## Credits screen (reached from the main menu). The attribution text below is REQUIRED by the licenses:
## the Oculus line by CC BY 4.0, the font notices by the SIL OFL. Keep it in sync with assets/audio/CREDITS.md and
## ui_theme/CREDITS.md and assets/anims/CREDITS.md (tests/test_credits.gd checks the Oculus line against the file).

signal closed

const OCULUS_LINE: String = "\"Oculus Audio Pack 01\" by Oculus VR, LLC (https://developers.meta.com/vr/downloads/package/oculus-audio-pack-1/), licensed under CC BY 4.0. Some sounds were renamed, trimmed, layered, filtered, or pitch-shifted."
const KENNEY_LINE: String = "Sound effects by Kenney (www.kenney.nl), CC0."
const OWN_AUDIO_LINE: String = "CAPERS music loops and alarm siren: original, synthesized for this game, CC0."
const MUSIC_LINE: String = "Music: original CAPERS soundtrack, CC0, rendered with the FluidR3_GM soundfont by Frank Wen."
const FONT_LINES: Array[String] = [
	"Bangers by Vernon Adams, SIL Open Font License 1.1.",
	"Nunito by Vernon Adams, Cyreal and Jacques Le Bailly, SIL Open Font License 1.1.",
	"Barlow Condensed by The Barlow Project Authors, SIL Open Font License 1.1.",
]
const ANIM_LINE: String = "Hero locomotion animations: Universal Animation Library 1 and 2 by Quaternius (quaternius.com), CC0."
const ENGINE_LINE: String = "Made with Godot Engine (MIT license), godotengine.org."


## The whole credits text, one paragraph per entry (also what the test checks).
static func lines() -> Array[String]:
	var out: Array[String] = ["SOUND", OCULUS_LINE, KENNEY_LINE, MUSIC_LINE, OWN_AUDIO_LINE, "FONTS"]
	out.append_array(FONT_LINES)
	out.append_array(["ANIMATION", ANIM_LINE])
	out.append_array(["ENGINE", ENGINE_LINE])
	return out


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.06, 0.1, 0.23, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "CREDITS"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for line: String in lines():
		var l: Label = Label.new()
		l.text = line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(720, 0)
		if line == line.to_upper():
			l.theme_type_variation = &"SubHeaderLabel"
		box.add_child(l)
	var back: Button = Button.new()
	back.text = "Back"
	back.theme_type_variation = &"GhostButton"
	back.pressed.connect(func() -> void:
		Sfx.play(&"ui_back")
		closed.emit()
		queue_free())
	box.add_child(back)
	back.grab_focus()
