extends SceneTree
## Rendert Logo-Banner (docs/logo.png) und App-Icon (icon.png) mit der Spielgrafik.
## Aufruf:  godot --path . --script res://tools/logo.gd

const CarArt = preload("res://scripts/car_art.gd")

var frame := 0
var vp_banner: SubViewport
var vp_icon: SubViewport


## Legt je einen SubViewport für Banner und Icon an.
func _initialize() -> void:
	vp_banner = _make_vp(Vector2i(1200, 360), Banner.new())
	vp_icon = _make_vp(Vector2i(256, 256), Icon.new())


## SubViewport mit transparentem Hintergrund und Zeichen-Node.
func _make_vp(sz: Vector2i, drawer: Node2D) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = sz
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	drawer.font = root.get_node("Game").title_font()
	vp.add_child(drawer)
	root.add_child(vp)
	return vp


## Speichert nach einigen Frames beide Bilder und beendet sich.
func _process(_d: float) -> bool:
	frame += 1
	if frame == 4:
		vp_banner.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/logo.png"))
		vp_icon.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://icon.png"))
		print("Logo und Icon geschrieben")
		quit()
	return false


class Banner extends Node2D:
	var font: Font

	## Banner: Warnbänder, Staubwolke, gehörnter Wagen, Titel und Slogan.
	func _draw() -> void:
		var w := 1200.0
		var h := 360.0
		draw_rect(Rect2(0, 0, w, h), Color(0.11, 0.08, 0.06))
		for r in range(200, 0, -10):
			draw_circle(Vector2(250, 190), r, Color(1, 0.45, 0.1, 0.012))
		CarArt.hazard_stripes(self, 0, w, 14)
		CarArt.hazard_stripes(self, h - 14, w, 14)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in 40:
			draw_circle(Vector2(rng.randf_range(20, 200), rng.randf_range(150, 300)), rng.randf_range(6, 22), Color(0.55, 0.42, 0.3, rng.randf_range(0.08, 0.25)))
		draw_set_transform(Vector2(270, 190), -0.42, Vector2(4.2, 4.2))
		CarArt.draw(self, {"color": Color(0.86, 0.45, 0.12), "size": Vector2(44, 22), "kind": "rostlaube",
			"weapon": "cannon", "ram": 30.0, "nitro": true})
		CarArt.horns(self, 22.0, 11.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var title := "TEUFELSWAGEN"
		var pos := Vector2(470, 205)
		# Schriftgröße so wählen, dass der Titel in die verbleibende Breite passt
		var fs := 110
		while fs > 40 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - pos.x - 40.0:
			fs -= 2
		draw_string_outline(font, pos + Vector2(6, 6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0, 0, 0, 0.6))
		draw_string_outline(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.2, 0.06, 0.02))
		draw_string(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.55, 0.15))
		draw_string(font, pos + Vector2(4, 62), "ROST  ·  BLEI  ·  BEUTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.93, 0.85, 0.7))


class Icon extends Node2D:
	var font: Font

	## Rundes Icon mit Warnring und gehörntem Wagen.
	func _draw() -> void:
		var c := Vector2(128, 128)
		draw_circle(c, 124, Color(0.11, 0.08, 0.06))
		draw_arc(c, 116, 0, TAU, 64, Color(0.9, 0.65, 0.1), 10)
		for k in 16:
			var a := k * TAU / 16.0
			draw_arc(c, 116, a, a + TAU / 32.0, 6, Color(0.08, 0.07, 0.06), 10.5)
		draw_set_transform(c + Vector2(0, 16), -PI / 2.0, Vector2(2.8, 2.8))
		CarArt.draw(self, {"color": Color(0.86, 0.45, 0.12), "size": Vector2(44, 22), "kind": "rostlaube",
			"weapon": "cannon", "ram": 30.0, "nitro": true})
		CarArt.horns(self, 22.0, 11.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
