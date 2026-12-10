extends Node2D
## Strecke: Mittellinie als geschlossene Catmull-Rom-Kurve, Asphalt, Reifenstapel,
## Kollisionswände und Wüsten-Deko. Alles wird per Code gezeichnet.

const ROAD_W := 230.0
const SPACING := 40.0

## Streckenliste. "pts": geschlossene Kontrollpunkte (Start bei Punkt 0 Richtung Punkt 1),
## "theme": Schlüssel aus THEMES, "desc": Kurzbeschreibung für die Werkstatt.
const TRACKS := [
	{"name": "Staubschüssel", "theme": "sand", "desc": "Gemütliche Runde durch die Dünen. Ideal zum Einrosten.", "pts": [
		Vector2(0, 0), Vector2(800, 0), Vector2(1600, 0), Vector2(2200, 200), Vector2(2400, 800),
		Vector2(2000, 1300), Vector2(1400, 1200), Vector2(900, 1500), Vector2(300, 1600),
		Vector2(-300, 1300), Vector2(-500, 700), Vector2(-400, 200)]},
	{"name": "Knochenpass", "theme": "sand", "desc": "Kurvig und gemein, vorbei an den Gerippen der Verlierer.", "pts": [
		Vector2(0, 0), Vector2(900, 0), Vector2(1500, -300), Vector2(2100, 0), Vector2(2300, 600),
		Vector2(2000, 1080), Vector2(2200, 1550), Vector2(1900, 2050), Vector2(1200, 1950),
		Vector2(800, 1600), Vector2(300, 1750), Vector2(-300, 1550), Vector2(-350, 950),
		Vector2(-450, 450), Vector2(-300, 100)]},
	{"name": "Rostkessel", "theme": "junk", "desc": "Lange Runde mit zwei Haarnadeln, mitten durch den Schrott.", "pts": [
		Vector2(0, 0), Vector2(1000, 0), Vector2(1700, 200), Vector2(1900, 800), Vector2(1500, 1250),
		Vector2(900, 1050), Vector2(450, 1200), Vector2(550, 1700), Vector2(1300, 1850),
		Vector2(2000, 1700), Vector2(2650, 1950), Vector2(2750, 2550), Vector2(2100, 2850),
		Vector2(1000, 2750), Vector2(0, 2650), Vector2(-600, 2200), Vector2(-700, 1400),
		Vector2(-400, 700), Vector2(-380, 250)]},
	{"name": "Salzpfanne", "theme": "salt", "desc": "Endlose Geraden auf gleißendem Salz. Vollgas und Nitro.", "pts": [
		Vector2(0, 0), Vector2(1200, 0), Vector2(2400, 0), Vector2(3200, 300), Vector2(3400, 1000),
		Vector2(3000, 1600), Vector2(2000, 1700), Vector2(1200, 1500), Vector2(400, 1800),
		Vector2(-400, 1600), Vector2(-700, 900), Vector2(-500, 250)]},
	{"name": "Rote Schlucht", "theme": "canyon", "desc": "S-Kurven zwischen roten Felsen. Wer driftet, gewinnt.", "pts": [
		Vector2(0, 0), Vector2(700, 0), Vector2(1300, 250), Vector2(1500, 800), Vector2(1150, 1300),
		Vector2(1300, 1850), Vector2(1900, 1950), Vector2(2400, 1550), Vector2(2950, 1700),
		Vector2(3050, 2400), Vector2(2450, 2800), Vector2(1600, 2700), Vector2(900, 2900),
		Vector2(200, 2700), Vector2(-200, 2100), Vector2(50, 1500), Vector2(-250, 900), Vector2(-350, 350)]},
	{"name": "Schrottplatz", "theme": "junk", "desc": "Kurz, eng, brutal. Hier wird mehr geschossen als gefahren.", "pts": [
		Vector2(0, 0), Vector2(900, 0), Vector2(1400, 300), Vector2(1900, 50), Vector2(2450, 150),
		Vector2(2550, 750), Vector2(2250, 1100), Vector2(2300, 1550), Vector2(1800, 1950),
		Vector2(1000, 1750), Vector2(400, 1950), Vector2(-200, 1650), Vector2(-350, 1000),
		Vector2(-450, 450), Vector2(-300, 100)]},
	{"name": "Ölfeld", "theme": "oil", "desc": "Schwarzer Boden, rutschige Pfützen, Pumpen soweit das Auge reicht.", "pts": [
		Vector2(0, 0), Vector2(1000, 0), Vector2(1800, -100), Vector2(2400, 300), Vector2(2300, 900),
		Vector2(1600, 1000), Vector2(1000, 900), Vector2(550, 1250), Vector2(900, 1750),
		Vector2(1700, 1700), Vector2(2500, 1800), Vector2(2900, 2400), Vector2(2400, 2900),
		Vector2(1400, 2800), Vector2(400, 2900), Vector2(-400, 2600), Vector2(-700, 1900),
		Vector2(-500, 1200), Vector2(-600, 500), Vector2(-400, 100)]},
]

## Umgebungen: Bodenfarben, Deko-Auswahl und -Menge, Ölflecken auf der Fahrbahn.
const THEMES := {
	"sand": {"ground": Color(0.79, 0.58, 0.36), "shoulder": Color(0.55, 0.4, 0.27), "asphalt": Color(0.24, 0.21, 0.19),
		"decor": ["rock", "rock", "cactus", "cactus", "skull", "barrel", "wreck", "tires"], "count": 170, "stains": 30},
	"salt": {"ground": Color(0.86, 0.84, 0.78), "shoulder": Color(0.72, 0.68, 0.6), "asphalt": Color(0.3, 0.28, 0.27),
		"decor": ["rock", "skull", "skull", "wreck"], "count": 70, "stains": 15},
	"canyon": {"ground": Color(0.66, 0.33, 0.21), "shoulder": Color(0.5, 0.25, 0.16), "asphalt": Color(0.26, 0.2, 0.18),
		"decor": ["boulder", "boulder", "rock", "rock", "skull", "cactus"], "count": 220, "stains": 25},
	"junk": {"ground": Color(0.5, 0.45, 0.38), "shoulder": Color(0.38, 0.34, 0.29), "asphalt": Color(0.22, 0.2, 0.19),
		"decor": ["wreck", "wreck", "tires", "tires", "barrel", "barrel", "rock"], "count": 230, "stains": 40},
	"oil": {"ground": Color(0.33, 0.28, 0.23), "shoulder": Color(0.25, 0.21, 0.17), "asphalt": Color(0.2, 0.18, 0.17),
		"decor": ["pump", "pump", "barrel", "barrel", "wreck", "rock"], "count": 140, "stains": 90},
}

var ground := Color(0.79, 0.58, 0.36)
var shoulder := Color(0.55, 0.4, 0.27)
var asphalt := Color(0.24, 0.21, 0.19)
var theme_id := "sand"
var path := PackedVector2Array()
var normals := PackedVector2Array()
var track_name := ""
var bounds := Rect2()
var hw := ROAD_W * 0.5
var specks: Array = []
var decos: Array = []
var stains: Array = []


## Berechnet Mittellinie, Normalen, Umgebungsfarben und Begrenzungsrechteck der Strecke `idx`.
## Baut keine Nodes, kann daher auch in Tests verwendet werden.
func compute(idx: int) -> void:
	var def: Dictionary = TRACKS[idx % TRACKS.size()]
	track_name = def["name"]
	theme_id = def.get("theme", "sand")
	var th: Dictionary = THEMES[theme_id]
	ground = th["ground"]
	shoulder = th["shoulder"]
	asphalt = th["asphalt"]
	path = _resample(_spline(def["pts"]), SPACING)
	var n := path.size()
	normals.resize(n)
	for i in n:
		var t := (path[(i + 1) % n] - path[(i - 1 + n) % n]).normalized()
		normals[i] = Vector2(-t.y, t.x)
	bounds = Rect2(path[0], Vector2.ZERO)
	for p in path:
		bounds = bounds.expand(p)


## Baut die Strecke vollständig auf: Geometrie, Kollisionswände, Deko, Zeichnung.
func build(idx: int) -> void:
	compute(idx)
	_make_walls()
	_make_decor(idx)
	queue_redraw()


## Startaufstellung: [Position, Winkel, Pfadindex] für Startplatz `slot`.
func grid(slot: int) -> Array:
	var n := path.size()
	var row := slot / 2
	var col := slot % 2
	var idx := posmod(-3 - row * 3, n)
	var pos := path[idx] + normals[idx] * (-50.0 if col == 0 else 50.0)
	var ang := (path[(idx + 1) % n] - path[idx]).angle()
	return [pos, ang, idx]


## Kleinster Abstand eines Punkts zur Mittellinie (genähert über die Stützpunkte).
func dist_to_path(p: Vector2) -> float:
	var best := INF
	for q in path:
		best = minf(best, p.distance_squared_to(q))
	return sqrt(best)


## Mittellinie einer Strecke berechnen, ohne sie aufzubauen (für die Vorschau in der Werkstatt).
static func preview_path(idx: int) -> PackedVector2Array:
	return _resample(_spline(TRACKS[idx]["pts"]), 80.0)


## Catmull-Rom-Spline: Punkt bei Parameter t (0..1) zwischen p1 und p2.
static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)


## Tastet die geschlossene Kontrollpunktliste mit 16 Punkten pro Abschnitt ab.
static func _spline(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var p0: Vector2 = pts[(i - 1 + n) % n]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n]
		for k in 16:
			out.append(_catmull(p0, p1, p2, p3, k / 16.0))
	return out


## Verteilt Punkte einer geschlossenen Linie neu mit gleichmäßigem Abstand `spacing`.
static func _resample(dense: PackedVector2Array, spacing: float) -> PackedVector2Array:
	var pts := dense.duplicate()
	pts.append(dense[0])
	var cum := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := cum[cum.size() - 1]
	var m := int(total / spacing)
	var out := PackedVector2Array()
	var seg := 1
	for j in m:
		var d := j * total / m
		while cum[seg] < d:
			seg += 1
		var t := (d - cum[seg - 1]) / maxf(0.0001, cum[seg] - cum[seg - 1])
		out.append(pts[seg - 1].lerp(pts[seg], t))
	return out


## Erzeugt die unsichtbaren Kollisionswände links und rechts als Segment-Kette (ConcavePolygonShape2D).
func _make_walls() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var segs := PackedVector2Array()
	var n := path.size()
	for side in [-1.0, 1.0]:
		for i in n:
			var j := (i + 1) % n
			segs.append(path[i] + normals[i] * side * (hw + 8.0))
			segs.append(path[j] + normals[j] * side * (hw + 8.0))
	var shape := ConcavePolygonShape2D.new()
	shape.segments = segs
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## Würfelt (mit festem Seed pro Strecke) Sandkörner, Deko neben der Strecke und Ölflecken.
func _make_decor(idx: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337 + idx * 101
	var area := bounds.grow(1300)
	for i in 2600:
		var p := Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		var shade := rng.randf_range(-0.08, 0.06)
		specks.append([p, rng.randf_range(2.0, 9.0), ground.lightened(shade) if shade > 0 else ground.darkened(-shade)])
	var th: Dictionary = THEMES[theme_id]
	var kinds: Array = th["decor"]
	var tries := 0
	while decos.size() < int(th["count"]) and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(area.position.x + 500, area.end.x - 500), rng.randf_range(area.position.y + 500, area.end.y - 500))
		if dist_to_path(p) < hw + 70.0:
			continue
		decos.append({"p": p, "kind": kinds[rng.randi() % kinds.size()], "rot": rng.randf_range(-PI, PI), "s": rng.randf_range(0.8, 1.5)})
	for i in int(th["stains"]):
		var k := rng.randi() % path.size()
		stains.append([path[k] + normals[k] * rng.randf_range(-hw * 0.7, hw * 0.7), rng.randf_range(10, 28)])


## Zeichnet ein Fahrbahnviereck zwischen Stützpunkt i und j mit halber Breite w.
func _quad(i: int, j: int, w: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		path[i] + normals[i] * w, path[j] + normals[j] * w,
		path[j] - normals[j] * w, path[i] - normals[i] * w]), col)


## Zeichnet Boden, Deko, Bankett, Asphalt, Flecken, Mittelstreifen, Randsteine, Startlinie und Reifenstapel.
func _draw() -> void:
	var n := path.size()
	draw_rect(bounds.grow(1300), ground)
	for s in specks:
		draw_circle(s[0], s[1], s[2])
	for d in decos:
		_draw_deco(d)
	for i in n:
		_quad(i, (i + 1) % n, hw + 34.0, shoulder)
	for i in n:
		_quad(i, (i + 1) % n, hw, asphalt)
	for s in stains:
		draw_circle(s[0], s[1], Color(0.08, 0.07, 0.06, 0.45))
		draw_circle(s[0] + Vector2(s[1] * 0.5, 3), s[1] * 0.5, Color(0.08, 0.07, 0.06, 0.35))
	# Mittelstreifen
	for i in range(0, n, 3):
		draw_line(path[i], path[(i + 1) % n], Color(0.85, 0.75, 0.45, 0.55), 4.0)
	# Randsteine
	for i in n:
		var j := (i + 1) % n
		var col := Color(0.75, 0.15, 0.1) if (i / 2) % 2 == 0 else Color(0.9, 0.86, 0.78)
		for side in [-1.0, 1.0]:
			draw_line(path[i] + normals[i] * side * (hw - 5.0), path[j] + normals[j] * side * (hw - 5.0), col, 10.0)
	# Startlinie
	var t0 := (path[1] - path[0]).angle()
	draw_set_transform(path[0], t0)
	var sq := ROAD_W / 10.0
	for row in 2:
		for k in 10:
			draw_rect(Rect2(-sq + row * sq, -hw + k * sq, sq, sq), Color(0.95, 0.92, 0.85) if (row + k) % 2 == 0 else Color(0.08, 0.08, 0.08))
	draw_set_transform(Vector2.ZERO, 0.0)
	# Reifenstapel als Begrenzung
	for i in range(0, n, 1):
		for side in [-1.0, 1.0]:
			var p: Vector2 = path[i] + normals[i] * side * (hw + 18.0)
			draw_circle(p + Vector2(3, 3), 12.0, Color(0, 0, 0, 0.25))
			draw_circle(p, 12.0, Color(0.09, 0.08, 0.08))
			draw_circle(p, 5.0, Color(0.3, 0.27, 0.25))


## Zeichnet ein Deko-Objekt (Fels, Kaktus, Schädel, Fass, Wrack, Reifen, Brocken, Ölpumpe).
func _draw_deco(d: Dictionary) -> void:
	draw_set_transform(d["p"], d["rot"], Vector2.ONE * d["s"])
	var shadow := Color(0, 0, 0, 0.22)
	match d["kind"]:
		"rock":
			draw_circle(Vector2(5, 6), 20, shadow)
			draw_circle(Vector2.ZERO, 18, Color(0.45, 0.36, 0.28))
			draw_circle(Vector2(-6, -5), 10, Color(0.56, 0.46, 0.36))
			draw_circle(Vector2(11, 6), 9, Color(0.38, 0.3, 0.23))
		"cactus":
			draw_circle(Vector2(6, 6), 12, shadow)
			draw_circle(Vector2.ZERO, 11, Color(0.3, 0.45, 0.2))
			draw_circle(Vector2(-14, 2), 6, Color(0.27, 0.42, 0.18))
			draw_circle(Vector2(13, -4), 6, Color(0.27, 0.42, 0.18))
			draw_circle(Vector2(-2, -2), 4, Color(0.42, 0.58, 0.28))
		"skull":
			draw_line(Vector2(-6, 0), Vector2(-22, -10), Color(0.88, 0.84, 0.74), 4)
			draw_line(Vector2(6, 0), Vector2(22, -10), Color(0.88, 0.84, 0.74), 4)
			draw_circle(Vector2.ZERO, 9, Color(0.92, 0.88, 0.78))
			draw_rect(Rect2(-5, 4, 10, 9), Color(0.92, 0.88, 0.78))
			draw_circle(Vector2(-3.5, -1), 2.6, Color(0.1, 0.08, 0.07))
			draw_circle(Vector2(3.5, -1), 2.6, Color(0.1, 0.08, 0.07))
		"barrel":
			draw_circle(Vector2(4, 5), 14, shadow)
			draw_circle(Vector2.ZERO, 13, Color(0.55, 0.25, 0.12))
			draw_arc(Vector2.ZERO, 9, 0, TAU, 20, Color(0.35, 0.16, 0.08), 2)
			draw_circle(Vector2(-3, -3), 3, Color(0.2, 0.1, 0.05))
		"wreck":
			draw_rect(Rect2(-24, -10, 54, 30), shadow)
			draw_rect(Rect2(-27, -14, 54, 28), Color(0.32, 0.2, 0.14))
			draw_rect(Rect2(-8, -10, 16, 20), Color(0.12, 0.1, 0.09))
			draw_circle(Vector2(14, 4), 5, Color(0.6, 0.3, 0.12))
			draw_circle(Vector2(-18, -6), 4, Color(0.55, 0.28, 0.1))
		"boulder":
			draw_circle(Vector2(8, 9), 34, shadow)
			draw_circle(Vector2.ZERO, 32, Color(0.55, 0.27, 0.17))
			draw_circle(Vector2(-10, -9), 18, Color(0.66, 0.35, 0.22))
			draw_circle(Vector2(14, 10), 14, Color(0.45, 0.22, 0.14))
		"pump":
			draw_rect(Rect2(-24, -10, 52, 24), shadow)
			draw_rect(Rect2(-26, -12, 50, 22), Color(0.2, 0.18, 0.17))
			draw_rect(Rect2(-30, -4, 48, 8), Color(0.62, 0.48, 0.12))
			draw_circle(Vector2(-30, 0), 7, Color(0.62, 0.48, 0.12))
			draw_circle(Vector2(10, 0), 5, Color(0.3, 0.28, 0.27))
			draw_circle(Vector2(22, 12), 9, Color(0.05, 0.04, 0.04, 0.6))
		"tires":
			for o in [Vector2(-10, 0), Vector2(10, 0), Vector2(0, -15)]:
				draw_circle(o, 11, Color(0.08, 0.08, 0.08))
				draw_circle(o, 4, Color(0.3, 0.27, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0)
