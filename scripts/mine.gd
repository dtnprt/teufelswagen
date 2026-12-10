extends Node2D
## Mine: scharf nach kurzer Zeit, trifft jeden – auch den Leger, wenn er zu lange trödelt.

var race: Node
var owner_car
var damage := 40.0
var arm_t := 0.5
var owner_safe := 1.5
var t := 0.0
## Netzwerk-ID (siehe race.net_objects).
var net_id := 0
## Nur Anzeige (Netzwerk-Client).
var visual_only := false


## Setzt Rennen, Leger, Position und Explosionsschaden.
func setup(p_race: Node, p_owner, pos: Vector2, dmg: float) -> void:
	race = p_race
	owner_car = p_owner
	position = pos
	damage = dmg


## Nach `arm_t` scharf. Fährt ein Wagen näher als 28 px heran, explodiert die Mine.
## Der Leger ist nur während `owner_safe` Sekunden immun.
func _physics_process(delta: float) -> void:
	t += delta
	arm_t -= delta
	owner_safe -= delta
	queue_redraw()
	if arm_t > 0.0 or visual_only:
		return
	for c in race.cars:
		if c.dead or (c == owner_car and owner_safe > 0.0):
			continue
		if c.global_position.distance_to(global_position) < 28.0:
			race.explosion(global_position, 95.0, damage, owner_car, true, null)
			race.remove_obj(self)
			queue_free()
			return


## Dunkle Scheibe mit Zündern und blinkendem Licht, sobald die Mine scharf ist.
func _draw() -> void:
	draw_circle(Vector2(2, 2), 11, Color(0, 0, 0, 0.3))
	draw_circle(Vector2.ZERO, 11, Color(0.18, 0.18, 0.17))
	draw_arc(Vector2.ZERO, 11, 0, TAU, 16, Color(0.45, 0.42, 0.38), 2.0)
	for i in 4:
		var a := i * PI / 2.0 + PI / 4.0
		draw_circle(Vector2.RIGHT.rotated(a) * 11.0, 2.5, Color(0.4, 0.38, 0.35))
	var on := arm_t <= 0.0 and fmod(t, 0.6) < 0.3
	draw_circle(Vector2.ZERO, 3.5, Color(1, 0.15, 0.1) if on else Color(0.35, 0.08, 0.05))
