extends Node2D
## Brennende Pfütze aus der legendären Feuerspur.

var race: Node
var owner_car
var life := 2.5
var dps := 30.0
## Nur Anzeige (Netzwerk-Client).
var visual_only := false


## Setzt Rennen, Verursacher (bleibt selbst unverletzt) und Position.
func setup(p_race: Node, p_owner, pos: Vector2) -> void:
	race = p_race
	owner_car = p_owner
	position = pos


## Brennt `life` Sekunden und zieht jedem anderen Wagen in 26 px Umkreis `dps` pro Sekunde ab.
func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	queue_redraw()
	if visual_only:
		return
	for c in race.cars:
		if c.dead or c == owner_car:
			continue
		if c.global_position.distance_to(global_position) < 26.0:
			c.take_damage(dps * delta, owner_car, false)


## Flackernde Flammen, die mit der Restlebensdauer verblassen.
func _draw() -> void:
	var a := clampf(life / 2.5, 0.0, 1.0)
	draw_circle(Vector2.ZERO, 16, Color(0.1, 0.05, 0.02, 0.4 * a))
	for i in 3:
		var o := Vector2(randf_range(-8, 8), randf_range(-8, 8))
		draw_circle(o, randf_range(5, 11) * a, Color(1, randf_range(0.3, 0.7), 0.05, 0.8 * a))
