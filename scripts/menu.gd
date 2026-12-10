extends Control
## Hauptmenü: Kampagne fortsetzen oder neu beginnen, Splitscreen, Netzwerkspiel, Beenden.

signal chosen(what: String)

const W = preload("res://scripts/widgets.gd")

## Hinweis unter den Knöpfen (z. B. „Verbindung verloren“).
var info := ""


## Baut Logo, Knöpfe und Steuerungshinweise.
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Game.make_theme()
	W.backdrop(self)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var banner := W.Banner.new()
	banner.custom_minimum_size = Vector2(0, 300)
	v.add_child(banner)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)
	var has_save := Game.has_save()
	var cont := _big(box, "Kampagne fortsetzen", "continue")
	cont.disabled = not has_save
	_big(box, "Neue Kampagne" + ("  (überschreibt Spielstand)" if has_save else ""), "new")
	_big(box, "Splitscreen – 2 Spieler", "split")
	_big(box, "Netzwerkspiel", "net")
	_big(box, "Beenden", "quit")
	if info != "":
		var il := Label.new()
		il.text = info
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		il.add_theme_color_override("font_color", Color(1, 0.45, 0.35))
		box.add_child(il)
	var help := Label.new()
	help.text = "Solo: WASD/Pfeile · Leertaste schießen · E Mine · Shift Nitro · Esc Pause · M Ton · Gamepad: RT/LT, Stick, A/B/X"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(0.6, 0.55, 0.48))
	v.add_child(help)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	v.add_child(spacer)
	(cont if has_save else box.get_child(1)).grab_focus()


## Großer Menüknopf, der `chosen(what)` sendet.
func _big(parent: Node, text: String, what: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(0, 48)
	b.pressed.connect(func():
		Sfx.play("equip")
		chosen.emit(what))
	parent.add_child(b)
	return b
