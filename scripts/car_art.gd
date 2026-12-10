extends RefCounted
## Zeichnet einen Wagen (Fahrtrichtung +X) auf ein beliebiges CanvasItem.
## Wird vom Auto im Rennen und von der Vorschau in der Werkstatt benutzt.

const STEEL := Color(0.2, 0.2, 0.22)
const TYRE := Color(0.07, 0.07, 0.07)
const GLASS := Color(0.45, 0.6, 0.65)
const CHROME := Color(0.75, 0.75, 0.72)


## opts: color, size (Vector2), kind, weapon, ram, nitro, muzzle, dead, player
static func draw(ci: CanvasItem, o: Dictionary) -> void:
	var sz: Vector2 = o.get("size", Vector2(44, 22))
	var kind: String = o.get("kind", "rostlaube")
	var dead: bool = o.get("dead", false)
	var body: Color = o.get("color", Color.WHITE)
	if dead:
		body = Color(0.16, 0.12, 0.1)
	var dark := body.darkened(0.45)
	var hl := sz.x * 0.5
	var hw := sz.y * 0.5

	ci.draw_rect(Rect2(-hl + 3, -hw + 3, sz.x + 2, sz.y + 2), Color(0, 0, 0, 0.3))

	# Räder
	var wl := 12.0
	var wt := 7.0
	var wy := hw + 1.0
	if kind == "truck":
		wl = 18.0
		wt = 11.0
		wy = hw + 4.0
	elif kind == "buggy":
		wy = hw + 3.0
	for x in [-hl * 0.6, hl * 0.6]:
		for y in [-wy, wy]:
			var t := wt + (4.0 if kind == "buggy" and x < 0.0 else 0.0)
			ci.draw_rect(Rect2(x - wl * 0.5, y - t * 0.5, wl, t), TYRE)
			if kind == "truck":
				for k in 4:
					ci.draw_line(Vector2(x - wl * 0.5 + 2 + k * 4.5, y - t * 0.5), Vector2(x - wl * 0.5 + 2 + k * 4.5, y + t * 0.5), Color(0.2, 0.2, 0.2), 1.5)

	# Nitroflamme
	if o.get("nitro", false):
		var fl := randf_range(14, 26)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-hl, -6), Vector2(-hl - fl, 0), Vector2(-hl, 6)]), Color(1, 0.55, 0.1, 0.9))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-hl, -3), Vector2(-hl - fl * 0.6, 0), Vector2(-hl, 3)]), Color(1, 0.95, 0.6))

	var mount_x := -3.0
	match kind:
		"buggy":
			ci.draw_rect(Rect2(-hl, -hw * 0.6, sz.x, sz.y * 0.6), dark)
			ci.draw_rect(Rect2(-hl + 2, -hw * 0.6 + 2, sz.x - 4, sz.y * 0.6 - 4), body)
			ci.draw_rect(Rect2(-hl - 2, -5, 9, 10), Color(0.35, 0.33, 0.3))  # Heckmotor
			ci.draw_rect(Rect2(-8, -hw + 1, 14, sz.y - 2), STEEL, false, 2.0)  # Überrollkäfig
			ci.draw_line(Vector2(-8, -hw + 1), Vector2(6, hw - 1), STEEL, 2.0)
			ci.draw_rect(Rect2(hl - 6, -hw * 0.6, 6, sz.y * 0.6), body.lightened(0.15))
			mount_x = -4.0
		"pickup":
			ci.draw_rect(Rect2(-hl, -hw, sz.x, sz.y), dark)
			ci.draw_rect(Rect2(-hl + 2, -hw + 2, sz.x - 4, sz.y - 4), body)
			ci.draw_rect(Rect2(-hl + 3, -hw + 4, sz.x * 0.45, sz.y - 8), Color(0.15, 0.12, 0.1))  # Ladefläche
			ci.draw_rect(Rect2(-hl + 6, -hw + 6, 8, 8), Color(0.5, 0.32, 0.15))  # Kiste
			ci.draw_circle(Vector2(-hl + 10, hw - 8), 3.5, Color(0.55, 0.25, 0.12))  # Fass
			ci.draw_rect(Rect2(-2, -hw + 3, 12, sz.y - 6), Color(0.13, 0.12, 0.12))  # Kabine
			ci.draw_rect(Rect2(8, -hw + 4, 3, sz.y - 8), GLASS if not dead else TYRE)
			mount_x = -hl * 0.5
		"hearse":
			ci.draw_rect(Rect2(-hl, -hw, sz.x, sz.y), dark)
			ci.draw_rect(Rect2(-hl + 2, -hw + 2, sz.x - 4, sz.y - 4), body)
			ci.draw_rect(Rect2(-hl + 4, -hw + 3, sz.x * 0.62, sz.y - 6), Color(0.08, 0.08, 0.09))  # langes Dach
			ci.draw_line(Vector2(-hl + 4, -hw + 2), Vector2(hl - 4, -hw + 2), CHROME, 1.5)
			ci.draw_line(Vector2(-hl + 4, hw - 2), Vector2(hl - 4, hw - 2), CHROME, 1.5)
			ci.draw_rect(Rect2(hl * 0.25, -hw + 4, 3, sz.y - 8), GLASS if not dead else TYRE)
			ci.draw_rect(Rect2(hl - 4, -hw + 3, 3, sz.y - 6), CHROME)  # Kühlergrill
		"truck":
			ci.draw_rect(Rect2(-hl + 2, -hw + 4, sz.x - 4, sz.y - 8), dark)
			ci.draw_rect(Rect2(-hl + 4, -hw + 6, sz.x - 8, sz.y - 12), body)
			ci.draw_rect(Rect2(-6, -hw + 7, 14, sz.y - 14), Color(0.13, 0.12, 0.12))
			ci.draw_rect(Rect2(6, -hw + 8, 3, sz.y - 16), GLASS if not dead else TYRE)
			ci.draw_rect(Rect2(hl - 2, -hw + 2, 5, sz.y - 4), STEEL)  # Rammbügel
			ci.draw_circle(Vector2(-6, -hw + 2), 2.5, Color(0.5, 0.48, 0.45))  # Auspufftürme
			ci.draw_circle(Vector2(-6, hw - 2), 2.5, Color(0.5, 0.48, 0.45))
			mount_x = -hl * 0.45
		_:
			ci.draw_rect(Rect2(-hl, -hw, sz.x, sz.y), dark)
			ci.draw_rect(Rect2(-hl + 2, -hw + 2, sz.x - 4, sz.y - 4), body)
			ci.draw_rect(Rect2(hl * 0.27, -hw + 2, 3, sz.y - 4), body.darkened(0.25))
			ci.draw_rect(Rect2(hl * 0.55, -6, 8, 3), body.lightened(0.15))
			if not dead:
				ci.draw_circle(Vector2(-hl * 0.55, 5), 3, body.darkened(0.35))
				ci.draw_circle(Vector2(hl * 0.68, -5), 2, body.darkened(0.3))
			ci.draw_rect(Rect2(-10, -hw + 4, 14, sz.y - 8), Color(0.13, 0.12, 0.12))
			ci.draw_rect(Rect2(2, -hw + 5, 3, sz.y - 10), GLASS if not dead else TYRE)
			ci.draw_rect(Rect2(-hl - 4, -hw + 2, 5, 3), Color(0.5, 0.48, 0.45))
			ci.draw_rect(Rect2(-hl - 4, hw - 5, 5, 3), Color(0.5, 0.48, 0.45))

	# Rammstacheln
	if float(o.get("ram", 0.0)) > 20.0 and kind != "truck":
		for y in [-hw * 0.7, 0.0, hw * 0.7]:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(hl, y - 3), Vector2(hl + 9, y), Vector2(hl, y + 3)]), CHROME)

	# Waffe
	match o.get("weapon", ""):
		"mg":
			ci.draw_rect(Rect2(mount_x, -2, 20, 4), STEEL)
		"shotgun":
			ci.draw_rect(Rect2(mount_x, -4, 17, 3), Color(0.25, 0.22, 0.2))
			ci.draw_rect(Rect2(mount_x, 1, 17, 3), Color(0.25, 0.22, 0.2))
		"cannon":
			ci.draw_circle(Vector2(mount_x, 0), 5, STEEL)
			ci.draw_rect(Rect2(mount_x, -3, 24, 6), STEEL)
	if o.get("muzzle", false):
		ci.draw_circle(Vector2(hl + 8, 0), 6, Color(1, 0.9, 0.5, 0.9))
	if o.get("player", false) and not dead:
		ci.draw_arc(Vector2.ZERO, hl + 8, 0, TAU, 32, Color(1, 0.8, 0.2, 0.35), 2.0)


## Teufelshörner an der Wagenfront (nur fürs Logo) (lokale Koordinaten, Fahrtrichtung +X).
static func horns(ci: CanvasItem, hl: float, hw: float) -> void:
	for side in [-1.0, 1.0]:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for k in 9:
			var t := k / 8.0
			var c := Vector2(hl - 8.0 + t * 16.0, side * (hw - 2.0 + t * 9.0 + t * t * 5.0))
			var dir := Vector2(16.0, side * (9.0 + 10.0 * t)).normalized()
			var n := Vector2(-dir.y, dir.x)
			var w := 4.5 * (1.0 - t) + 0.3
			left.append(c + n * w)
			right.append(c - n * w)
		right.reverse()
		ci.draw_colored_polygon(left + right, Color(0.62, 0.08, 0.05))
		ci.draw_polyline(left, Color(0.9, 0.3, 0.15), 1.0)


## Gelb-schwarzes Warnband ab Höhe y.
static func hazard_stripes(ci: CanvasItem, y: float, w: float, h: float) -> void:
	var x := -20.0
	var i := 0
	while x < w:
		var col := Color(0.9, 0.65, 0.1) if i % 2 == 0 else Color(0.08, 0.07, 0.06)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 24, y), Vector2(x + 36, y + h), Vector2(x + 12, y + h)]), col)
		x += 24.0
		i += 1
