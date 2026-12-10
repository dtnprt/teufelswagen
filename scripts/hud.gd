extends CanvasLayer
## Renn-HUD: Runde, Platz, Panzerung, Nitro, Minen, Minikarte, Beute-Log, Pause, Ergebnis.

const Items = preload("res://scripts/items.gd")

var race: Node
## Wagen, dem diese Anzeige folgt.
var car
## Nur ein HUD je Rechner reagiert auf die Pausetaste.
var controls_pause := true
var root: Control
var lap_l: Label
var pos_l: Label
var time_l: Label
var cash_l: Label
var mines_l: Label
var hp_bar: ProgressBar
var nitro_bar: ProgressBar
var center_l: Label
var center_t := 0.0
var log_box: VBoxContainer
var pause_panel: PanelContainer
var results_panel: PanelContainer


## Baut alle HUD-Elemente: Runde/Platz/Zeit, Panzerung/Nitro/Minen/Beute, Minikarte, Log, Großtext, Pause.
func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Game.make_theme()
	add_child(root)

	var tl := PanelContainer.new()
	_anchor(tl, 0.0, 0.0, 14.0)
	var v := VBoxContainer.new()
	tl.add_child(v)
	lap_l = _label(v, 28, true)
	pos_l = _label(v, 22, true)
	time_l = _label(v, 15)
	root.add_child(tl)

	var bl := PanelContainer.new()
	_anchor(bl, 0.0, 1.0, 14.0)
	var g := GridContainer.new()
	g.columns = 2
	bl.add_child(g)
	_label(g, 15).text = "Panzerung"
	hp_bar = _bar(g, Color(0.75, 0.2, 0.12))
	_label(g, 15).text = "Nitro"
	nitro_bar = _bar(g, Color(0.25, 0.5, 0.95))
	_label(g, 15).text = "Minen"
	mines_l = _label(g, 15)
	_label(g, 15).text = "Beute" if race.mode == "campaign" else "Bilanz"
	cash_l = _label(g, 15)
	root.add_child(bl)

	var mm := Minimap.new()
	mm.race = race
	mm.custom_minimum_size = Vector2(220, 170)
	_anchor(mm, 1.0, 0.0, 14.0)
	root.add_child(mm)

	log_box = VBoxContainer.new()
	log_box.alignment = BoxContainer.ALIGNMENT_END
	log_box.custom_minimum_size = Vector2(420, 0)
	_anchor(log_box, 1.0, 1.0, 14.0)
	root.add_child(log_box)

	center_l = Label.new()
	center_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_l.add_theme_font_override("font", Game.title_font())
	center_l.add_theme_font_size_override("font_size", 72)
	center_l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	center_l.add_theme_constant_override("outline_size", 12)
	_anchor(center_l, 0.5, 0.3, 0.0)
	root.add_child(center_l)

	pause_panel = _make_pause()
	root.add_child(pause_panel)


## Verankert ein Control an einem Bildschirmpunkt (0/0,5/1 je Achse) mit Randabstand und
## lässt es von dort nach innen wachsen.
func _anchor(c: Control, ax: float, ay: float, margin: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	var ox := margin if ax == 0.0 else (-margin if ax == 1.0 else 0.0)
	var oy := margin if ay == 0.0 else (-margin if ay == 1.0 else 0.0)
	c.offset_left = ox
	c.offset_right = ox
	c.offset_top = oy
	c.offset_bottom = oy
	c.grow_horizontal = Control.GROW_DIRECTION_END if ax == 0.0 else (Control.GROW_DIRECTION_BEGIN if ax == 1.0 else Control.GROW_DIRECTION_BOTH)
	c.grow_vertical = Control.GROW_DIRECTION_END if ay == 0.0 else (Control.GROW_DIRECTION_BEGIN if ay == 1.0 else Control.GROW_DIRECTION_BOTH)


## Erzeugt ein Label in `parent`; `title` nutzt die Titelschrift in Orange.
func _label(parent: Node, size: int, title := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	if title:
		l.add_theme_font_override("font", Game.title_font())
		l.add_theme_color_override("font_color", Color(1, 0.62, 0.2))
	parent.add_child(l)
	return l


## Erzeugt einen Balken mit eigener Füllfarbe.
func _bar(parent: Node, col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(180, 16)
	b.show_percentage = false
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	b.add_theme_stylebox_override("fill", sb)
	parent.add_child(b)
	return b


## Aktualisiert Anzeigen, Countdown, eingeblendeten Großtext und lässt Log-Zeilen verblassen.
func _process(delta: float) -> void:
	var p = car
	var shown_lap := clampi(p.lap, 1, race.laps)
	lap_l.text = "RUNDE %d/%d" % [shown_lap, race.laps]
	pos_l.text = "PLATZ %d/%d" % [race.place_of(p), race.cars.size()]
	time_l.text = "%d:%05.2f" % [int(race.race_time) / 60, fmod(race.race_time, 60.0)]
	hp_bar.max_value = p.max_hp
	hp_bar.value = maxf(p.hp, 0.0)
	nitro_bar.max_value = maxf(p.stats["nitro"], 0.01)
	nitro_bar.value = p.nitro_left
	mines_l.text = str(p.mines_left)
	if race.mode == "campaign":
		cash_l.text = "$%d   ·   %d Teile" % [race.earnings, race.loot_got.size()]
	else:
		cash_l.text = race.kills_text(p.kills)

	if not race.running and not race.ended:
		var c := int(ceil(race.countdown - 0.9))
		center_l.text = str(c) if c > 0 else "LOS!"
		center_l.add_theme_color_override("font_color", Color(1, 0.7, 0.2))
		center_l.modulate.a = 1.0
	elif center_t > 0.0:
		center_t -= delta
		center_l.modulate.a = clampf(center_t * 2.0, 0.0, 1.0)
	elif race.running and race.race_time < 1.0:
		center_l.text = "LOS!"
		center_l.modulate.a = 1.0 - race.race_time
	else:
		center_l.modulate.a = 0.0

	for l in log_box.get_children():
		var tl: float = l.get_meta("t") - delta
		l.set_meta("t", tl)
		l.modulate.a = clampf(tl, 0.0, 1.0)
		if tl <= 0.0:
			l.queue_free()


## Zeigt großen Text in der Bildmitte für `dur` Sekunden.
func big(text: String, col: Color, dur: float) -> void:
	center_l.text = text
	center_l.add_theme_color_override("font_color", col)
	center_t = dur


## Neue Zeile im Ereignis-Log unten rechts (höchstens 7, verblassen nach 6 s).
func log_line(text: String, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	l.set_meta("t", 6.0)
	log_box.add_child(l)
	while log_box.get_child_count() > 7:
		var first := log_box.get_child(0)
		log_box.remove_child(first)
		first.queue_free()


## Esc öffnet bzw. schließt das Pausemenü.
func _unhandled_input(event: InputEvent) -> void:
	if controls_pause and event.is_action_pressed("pause") and not race.ended:
		_set_paused(not pause_panel.visible)


## Pausiert den SceneTree und blendet das Pausemenü ein oder aus.
## Im Netzwerkspiel läuft das Rennen weiter, nur das Menü erscheint.
func _set_paused(on: bool) -> void:
	if race.mode != "net":
		get_tree().paused = on
	pause_panel.visible = on


## Pausemenü mit „Weiterfahren“ und „Rennen aufgeben“.
func _make_pause() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.visible = false
	pc.custom_minimum_size = Vector2(340, 0)
	_anchor(pc, 0.5, 0.5, 0.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	var t := _label(v, 40, true)
	t.text = "PAUSE"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var b1 := Button.new()
	b1.text = "Weiterfahren"
	b1.pressed.connect(func(): _set_paused(false))
	v.add_child(b1)
	var b2 := Button.new()
	match race.mode:
		"campaign":
			b2.text = "Rennen aufgeben (kein Preisgeld, Beute bleibt)"
		"split":
			b2.text = "Rennen abbrechen"
		_:
			b2.text = "Rennen beenden (für alle)" if race.net_role == "host" else "Rennen verlassen"
	b2.pressed.connect(func():
		_set_paused(false)
		race.give_up())
	v.add_child(b2)
	return pc


## Ergebnisfenster: Titel, BBCode-Text und ein Knopf (Werte vom Rennen, siehe race._end_race).
func show_results(res: Dictionary) -> void:
	get_tree().paused = false
	pause_panel.visible = false
	if results_panel != null:
		return
	results_panel = PanelContainer.new()
	results_panel.custom_minimum_size = Vector2(minf(560.0, root.size.x - 40.0), 0)
	_anchor(results_panel, 0.5, 0.5, 0.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	results_panel.add_child(v)
	var t := _label(v, 40, true)
	t.text = res["title"]
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.custom_minimum_size = Vector2(results_panel.custom_minimum_size.x - 40.0, 0)
	rt.text = res["text"]
	v.add_child(rt)
	var b := Button.new()
	b.text = res["button"]
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func(): race.leave())
	v.add_child(b)
	root.add_child(results_panel)
	if controls_pause:
		b.grab_focus()


## Minikarte oben rechts.
class Minimap extends Control:
	var race
	var pts := PackedVector2Array()
	var sc := 1.0
	var off := Vector2.ZERO

	## Berechnet Maßstab und Versatz, damit die ganze Strecke in die Karte passt.
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b: Rect2 = race.track.bounds
		var inner := custom_minimum_size - Vector2(24, 24)
		sc = minf(inner.x / b.size.x, inner.y / b.size.y)
		off = (custom_minimum_size - b.size * sc) * 0.5 - b.position * sc
		for p in race.track.path:
			pts.append(p * sc + off)
		pts.append(pts[0])

	## Minikarte jeden Frame neu zeichnen.
	func _process(_d: float) -> void:
		queue_redraw()

	## Strecke, Startpunkt und Wagen als Punkte (Spieler gelb, Wracks grau).
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.07, 0.05, 0.92))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.25, 0.1), false, 2.0)
		draw_polyline(pts, Color(0.55, 0.5, 0.45), 5.0)
		draw_circle(pts[0], 4, Color(1, 1, 1))
		for c in race.cars:
			var p: Vector2 = c.global_position * sc + off
			if c.dead:
				draw_circle(p, 3, Color(0.2, 0.2, 0.2))
			elif c.is_local:
				draw_circle(p, 6, Color(0, 0, 0))
				draw_circle(p, 4.5, Color(1, 0.8, 0.2))
			elif c.is_player:
				draw_circle(p, 5.5, Color(0, 0, 0))
				draw_circle(p, 4, Color(0.6, 0.85, 1.0))
			else:
				draw_circle(p, 4, c.color.lightened(0.2))
