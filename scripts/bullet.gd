extends Node2D
## Geschoss mit Raycast pro Frame (kein Durchtunneln dünner Wände).

const FX = preload("res://scripts/fx.gd")

var race: Node
var shooter
var vel := Vector2.ZERO
var damage := 5.0
var crit := false
var life := 0.5
var explosive := false
var size := 1.0
var exclude: Array[RID] = []
## Nur Anzeige (Netzwerk-Client): kein Schaden, keine Explosion.
var visual_only := false


## Initialisiert das Geschoss vor add_child: Schütze, Startposition, Geschwindigkeitsvektor, Schaden,
## Krit-Markierung, Lebensdauer (s), Explosivität (legendärer Effekt) und Zeichengröße.
func setup(p_race: Node, p_shooter, pos: Vector2, p_vel: Vector2, p_dmg: float, p_crit: bool, p_life: float, p_explosive: bool, p_size: float) -> void:
	race = p_race
	shooter = p_shooter
	position = pos
	vel = p_vel
	damage = p_dmg
	crit = p_crit
	life = p_life
	explosive = p_explosive
	size = p_size
	exclude = [shooter.get_rid()]
	rotation = vel.angle()
	z_index = 8


## Bewegt das Geschoss per Raycast von der alten zur neuen Position. Trifft der Strahl einen Wagen,
## gibt es Schaden (und ggf. eine Explosion); an Wänden prallt es mit Funken ab. Danach wird es entfernt.
func _physics_process(delta: float) -> void:
	var from := global_position
	var to := from + vel * delta
	var q := PhysicsRayQueryParameters2D.create(from, to, 3, exclude)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var col = hit["collider"]
		var pos: Vector2 = hit["position"]
		if col != null and col.has_method("take_damage"):
			if not visual_only:
				col.take_damage(damage, shooter, crit)
			Sfx.play("hit", pos)
		elif not explosive:
			Sfx.play("ric", pos)
		if explosive and not visual_only:
			race.explosion(pos, 75.0, damage * 0.7, shooter, false, col)
		else:
			FX.sparks(get_parent(), pos)
		queue_free()
		return
	global_position = to
	life -= delta
	if life <= 0.0:
		if explosive and not visual_only:
			race.explosion(global_position, 75.0, damage * 0.7, shooter, false, null)
		queue_free()


## Leuchtspur: kurzer Strich mit hellem Kopf, Krits sind gelb.
func _draw() -> void:
	var c := Color(1, 0.85, 0.3) if crit else Color(1, 0.95, 0.7)
	draw_line(Vector2(-14 * size, 0), Vector2.ZERO, Color(c.r, c.g, c.b, 0.5), 2.0 * size)
	draw_circle(Vector2.ZERO, 2.2 * size, c)
