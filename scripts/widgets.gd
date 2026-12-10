extends RefCounted
## Gemeinsame UI-Bausteine für Menü, Lobbys und Werkstatt: Warnband, Logo-Banner,
## Wagen- und Streckenvorschau sowie Hilfsfunktionen zum Bauen von Oberflächen.

const CarArt = preload("res://scripts/car_art.gd")
const TrackScript = preload("res://scripts/track.gd")


## Spalte als Panel mit Überschrift; `ratio` steuert die relative Breite. Gibt die innere VBox zurück.
static func column(parent: Node, title: String, ratio: float = 1.0) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_stretch_ratio = ratio
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	if title != "":
		v.add_child(heading(title, 22))
	return v


## Überschrift in Titelschrift und Orange.
static func heading(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Game.title_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 0.6, 0.2))
	return l


## Knopf, der sich ausdehnt und `cb` beim Drücken aufruft.
static func button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Auswahlliste mit Einträgen; `cb` bekommt den gewählten Index.
static func options(parent: Node, items: Array, selected: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.select(selected)
	o.item_selected.connect(cb)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(o)
	return o


## Dunkler Hintergrund mit Warnband oben, füllt das ganze Fenster.
static func backdrop(parent: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.08, 0.06)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)
	var stripe := HazardStripe.new()
	stripe.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stripe.custom_minimum_size = Vector2(0, 10)
	parent.add_child(stripe)


## Zeichnet das Logo-Banner (gehörnter Wagen, Titel, Slogan) in ein Rechteck der Größe `sz`.
static func draw_banner(ci: CanvasItem, font: Font, sz: Vector2, background: bool) -> void:
	var w := sz.x
	var h := sz.y
	var k := h / 360.0
	if background:
		ci.draw_rect(Rect2(0, 0, w, h), Color(0.11, 0.08, 0.06))
		CarArt.hazard_stripes(ci, 0, w, 14 * k)
		CarArt.hazard_stripes(ci, h - 14 * k, w, 14 * k)
	var car_pos := Vector2(minf(w * 0.22, 270 * k), h * 0.53)
	for r in range(200, 0, -10):
		ci.draw_circle(car_pos, r * k, Color(1, 0.45, 0.1, 0.012))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 40:
		ci.draw_circle(car_pos + Vector2(rng.randf_range(-250, -70), rng.randf_range(-40, 110)) * k, rng.randf_range(6, 22) * k, Color(0.55, 0.42, 0.3, rng.randf_range(0.08, 0.25)))
	ci.draw_set_transform(car_pos, -0.42, Vector2(4.2, 4.2) * k)
	CarArt.draw(ci, {"color": Color(0.86, 0.45, 0.12), "size": Vector2(44, 22), "kind": "rostlaube",
		"weapon": "cannon", "ram": 30.0, "nitro": true})
	CarArt.horns(ci, 22.0, 11.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var title := "TEUFELSWAGEN"
	var pos := Vector2(car_pos.x + 200 * k, h * 0.57)
	var fs := int(110 * k)
	while fs > 20 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - pos.x - 30.0:
		fs -= 2
	var ol := int(14 * k)
	ci.draw_string_outline(font, pos + Vector2(6, 6) * k, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, Color(0, 0, 0, 0.6))
	ci.draw_string_outline(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, Color(0.2, 0.06, 0.02))
	ci.draw_string(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.55, 0.15))
	ci.draw_string(font, pos + Vector2(4, 62) * k, "ROST  ·  BLEI  ·  BEUTE", HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * k), Color(0.93, 0.85, 0.7))


## Gelb-schwarzes Warnband (z. B. oben am Bildschirmrand).
class HazardStripe extends Control:
	## Schräge gelb-schwarze Streifen über die ganze Breite.
	func _draw() -> void:
		var w := size.x
		var x := -20.0
		var i := 0
		while x < w:
			var col := Color(0.9, 0.65, 0.1) if i % 2 == 0 else Color(0.08, 0.07, 0.06)
			draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 20, 0), Vector2(x + 30, size.y), Vector2(x + 10, size.y)]), col)
			x += 20.0
			i += 1


## Wagenvorschau (vergrößert, leicht schräg).
class CarPreview extends Control:
	var opts := {}

	## Vergrößerter Wagen in der Mitte.
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.07, 0.05))
		if opts.is_empty():
			return
		draw_set_transform(size * 0.5, -0.35, Vector2(2.0, 2.0))
		CarArt.draw(self, opts)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Streckenvorschau: Mittellinie in den Farben der Umgebung.
class TrackPreview extends Control:
	var idx := -1
	var pts := PackedVector2Array()

	## Wechselt die angezeigte Strecke.
	func set_track(i: int) -> void:
		if i == idx:
			return
		idx = i
		pts = TrackScript.preview_path(i)
		queue_redraw()

	## Skaliert die Mittellinie in das Feld und zeichnet sie in den Farben der Umgebung.
	func _draw() -> void:
		if idx < 0:
			return
		var th: Dictionary = TrackScript.THEMES[TrackScript.TRACKS[idx].get("theme", "sand")]
		draw_rect(Rect2(Vector2.ZERO, size), th["ground"].darkened(0.2))
		var b := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			b = b.expand(p)
		var sc := minf((size.x - 20) / b.size.x, (size.y - 20) / b.size.y)
		var off := (size - b.size * sc) * 0.5 - b.position * sc
		var line := PackedVector2Array()
		for p in pts:
			line.append(p * sc + off)
		line.append(line[0])
		draw_polyline(line, th["shoulder"].darkened(0.3), 9.0)
		draw_polyline(line, th["asphalt"], 5.0)
		draw_circle(line[0], 4.0, Color(1, 1, 1))


## Logo-Banner als Control (passt sich der Größe an).
class Banner extends Control:
	## Mit eigenem dunklen Hintergrund und Warnbändern zeichnen.
	var background := false

	## Zeichnet das Banner in die aktuelle Größe.
	func _draw() -> void:
		load("res://scripts/widgets.gd").draw_banner(self, Game.title_font(), size, background)
