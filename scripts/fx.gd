extends RefCounted
## Effekte: Explosionen, Funken, schwebende Zahlen.

static var _soft: Texture2D


## Weiche, runde Partikeltextur (radialer Verlauf), wird einmal erzeugt und dann wiederverwendet.
static func soft_tex() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_soft = t
	return _soft


## Erzeugt einen Farbverlauf mit gleichmäßig verteilten Stützstellen aus einer Farbliste.
static func ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	for i in cols.size():
		offs.append(float(i) / (cols.size() - 1))
	g.offsets = offs
	g.colors = PackedColorArray(cols)
	return g


## Einmaliger Partikelausstoß in alle Richtungen. Der Emitter löscht sich nach dem Ende selbst.
## vmin/vmax: Startgeschwindigkeit, smin/smax: Skalierung, colors: Verlauf über die Lebensdauer.
static func burst(parent: Node, pos: Vector2, amount: int, lifetime: float, vmin: float, vmax: float, smin: float, smax: float, colors: Array, z: int = 5) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = soft_tex()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = lifetime
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.damping_min = vmax * 0.8
	p.damping_max = vmax * 1.3
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.color_ramp = ramp(colors)
	p.position = pos
	p.z_index = z
	p.emitting = true
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	return p


## Explosion aus Rauch, Feuerball und Funken. `size` skaliert Menge, Tempo und Größe.
static func explosion(parent: Node, pos: Vector2, size: float = 1.0) -> void:
	burst(parent, pos, int(24 * size), 1.4, 20, 90 * size, 1.2 * size, 2.6 * size,
		[Color(0.25, 0.22, 0.2, 0.8), Color(0.15, 0.13, 0.12, 0.5), Color(0.1, 0.1, 0.1, 0)], 4)
	burst(parent, pos, int(30 * size), 0.6, 60, 260 * size, 0.8 * size, 2.0 * size,
		[Color(1, 1, 0.8, 1), Color(1, 0.6, 0.1, 0.9), Color(0.8, 0.15, 0.05, 0.5), Color(0.3, 0.05, 0, 0)], 6)
	burst(parent, pos, int(16 * size), 0.5, 200, 520 * size, 0.15, 0.3,
		[Color(1, 0.9, 0.5, 1), Color(1, 0.5, 0.1, 0)], 7)


## Kleiner Funkenregen, etwa bei Treffern an Wänden oder beim Rammen.
static func sparks(parent: Node, pos: Vector2, col: Color = Color(1, 0.85, 0.4)) -> void:
	burst(parent, pos, 7, 0.25, 80, 260, 0.12, 0.25, [col, Color(col.r, col.g * 0.5, 0, 0)], 7)


## Aufsteigender, verblassender Text in der Spielwelt (Schadenszahlen, Beute, Kopfgeld).
static func float_text(parent: Node, pos: Vector2, text: String, col: Color, size: int = 16) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.z_index = 30
	l.size = Vector2(320, size + 8)
	l.position = pos - Vector2(160, size * 0.5) + Vector2(randf_range(-8, 8), 0)
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 45.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.45)
	tw.tween_callback(l.queue_free)
