extends Node2D
## Aufsammelbares: Geld, Reparatur, Minen, Nitro, Beutekiste oder fallengelassene Beute.

const Items = preload("res://scripts/items.gd")

var race: Node
var kind := "money"
var item = null
var t := 0.0
## Netzwerk-ID (siehe race.net_objects).
var net_id := 0
## Nur Anzeige (Netzwerk-Client).
var visual_only := false


## Setzt Rennen, Art (money, repair, mines, nitro, crate, loot), Position und bei "loot" das Item.
func setup(p_race: Node, p_kind: String, pos: Vector2, p_item = null) -> void:
	race = p_race
	kind = p_kind
	position = pos
	item = p_item
	t = randf() * 3.0
	z_index = 2 if kind != "loot" else 9


## Prüft jeden Frame, ob ein Wagen das Pickup berührt. Geld, Kisten und Beute sammelt nur
## der Spieler ein; Reparatur, Minen und Nitro nimmt auch die KI.
func _physics_process(delta: float) -> void:
	t += delta
	queue_redraw()
	if visual_only:
		return
	for c in race.cars:
		if c.dead:
			continue
		if (kind == "crate" or kind == "loot" or kind == "money") and not c.is_player:
			continue
		if c.global_position.distance_to(global_position) < 34.0:
			race.on_pickup(self, c)
			race.remove_obj(self)
			queue_free()
			return


## Zeichnet das Symbol der Art. Beute zeigt zusätzlich ihren Namen in Seltenheitsfarbe,
## legendäre Beute einen Lichtstrahl (wie in Diablo).
func _draw() -> void:
	var font := ThemeDB.fallback_font
	var bob := sin(t * 4.0) * 2.0
	draw_circle(Vector2(3, 5), 14, Color(0, 0, 0, 0.25))
	match kind:
		"money":
			draw_circle(Vector2(0, bob), 13, Color(0.85, 0.65, 0.15))
			draw_circle(Vector2(0, bob), 10, Color(1, 0.82, 0.3))
			draw_string(font, Vector2(-10, bob + 6), "$", HORIZONTAL_ALIGNMENT_CENTER, 20, 17, Color(0.5, 0.33, 0.05))
		"repair":
			draw_rect(Rect2(-13, -13 + bob, 26, 26), Color(0.2, 0.45, 0.2))
			draw_rect(Rect2(-4, -9 + bob, 8, 18), Color(0.92, 0.92, 0.85))
			draw_rect(Rect2(-9, -4 + bob, 18, 8), Color(0.92, 0.92, 0.85))
		"mines":
			draw_rect(Rect2(-13, -13 + bob, 26, 26), Color(0.25, 0.24, 0.22))
			draw_circle(Vector2(0, bob), 7, Color(0.12, 0.12, 0.11))
			draw_circle(Vector2(0, bob), 2.5, Color(1, 0.2, 0.1))
		"nitro":
			draw_rect(Rect2(-8, -14 + bob, 16, 28), Color(0.2, 0.45, 0.85))
			draw_rect(Rect2(-4, -18 + bob, 8, 5), Color(0.7, 0.7, 0.72))
			draw_string(font, Vector2(-10, bob + 6), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 15, Color(1, 1, 1))
		"crate":
			var glow := 0.5 + 0.5 * sin(t * 5.0)
			draw_circle(Vector2(0, bob), 22, Color(1, 0.8, 0.3, 0.15 + 0.15 * glow))
			draw_rect(Rect2(-14, -14 + bob, 28, 28), Color(0.5, 0.32, 0.15))
			draw_rect(Rect2(-14, -14 + bob, 28, 28), Color(0.3, 0.18, 0.08), false, 3.0)
			draw_line(Vector2(-12, -12 + bob), Vector2(12, 12 + bob), Color(0.3, 0.18, 0.08), 3.0)
			draw_line(Vector2(12, -12 + bob), Vector2(-12, 12 + bob), Color(0.3, 0.18, 0.08), 3.0)
			draw_string(font, Vector2(-10, bob + 6), "?", HORIZONTAL_ALIGNMENT_CENTER, 20, 16, Color(1, 0.9, 0.5))
		"loot":
			var r: int = item["rarity"]
			var col: Color = Items.RARITY_COLORS[r]
			if r == 3:
				# legendärer Lichtstrahl
				draw_rect(Rect2(-6, -140, 12, 140), Color(1, 0.55, 0.1, 0.18 + 0.1 * sin(t * 6.0)))
				draw_rect(Rect2(-2, -140, 4, 140), Color(1, 0.8, 0.4, 0.35))
			draw_circle(Vector2(0, bob), 16, Color(col.r, col.g, col.b, 0.25))
			draw_rect(Rect2(-9, -9 + bob, 18, 18), col.darkened(0.3))
			draw_rect(Rect2(-6, -6 + bob, 12, 12), col)
			var txt: String = item["name"]
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_rect(Rect2(-w * 0.5 - 5, -42, w + 10, 19), Color(0, 0, 0, 0.75))
			draw_string(font, Vector2(-w * 0.5, -28), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
