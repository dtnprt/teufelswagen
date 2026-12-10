extends CharacterBody2D
## Ein Rennwagen: Arcade-Driftphysik, Waffen, Minen, Nitro, KI-Fahrer.

const Items = preload("res://scripts/items.gd")
const BulletScript = preload("res://scripts/bullet.gd")
const FX = preload("res://scripts/fx.gd")
const CarArt = preload("res://scripts/car_art.gd")

## Das laufende Rennen (race.gd).
var race: Node
## Die Strecke des Rennens (track.gd).
var track: Node
## true für den Wagen des Spielers.
var is_player := false
## Wird auf diesem Rechner gesteuert (eigene Kamera und HUD).
var is_local := false
## Index in race.cars (Startreihenfolge).
var idx := 0
## Netzwerk-Peer, der diesen Wagen steuert (1 = Host, 0 = KI).
var peer := 0
## Präfix der Eingabeaktionen: "" (Solo), "p1_" oder "p2_".
var input_prefix := ""
## Abschüsse in diesem Rennen.
var kills := 0
## Host: letzte Netzwerkeingabe des Clients [Gas, Lenkung, Feuer, Mine, Nitro].
var net_in: Array = [0.0, 0.0, false, false, false]
var _net_prev_mine := false
## Client: Platz laut Host.
var net_place := 0
var _net_pos := Vector2.ZERO
var _net_rot := 0.0
var _net_have := false
## Angezeigter Fahrername.
var driver_name := ""
## Lackfarbe.
var color := Color.WHITE
## Ausrüstung: Slot → Item-Dictionary oder null.
var equip: Dictionary = {}
## Berechnete Endwerte (siehe Items.compute_stats).
var stats: Dictionary = {}
## ID des Wagentyps (siehe Items.CHASSIS).
var chassis_id := "rostlaube"
## Größe der Karosserie in Pixeln (Länge × Breite).
var csize := Vector2(44, 22)
## Tonhöhenfaktor des Motors je Chassis.
var engine_pitch := 1.0

## Aktuelle Panzerung (Lebenspunkte).
var hp := 100.0
## Maximale Panzerung.
var max_hp := 100.0
## Verbleibende Minen.
var mines_left := 1
## Verbleibendes Nitro in Sekunden.
var nitro_left := 1.5
## Nitro brennt gerade.
var nitro_on := false
## Wagen ist ein Wrack.
var dead := false
## Wagen hat das Ziel erreicht.
var finished := false
## Legendäre Wiederbelebung bereits verbraucht.
var phoenix_used := false
## Runde (0 = vor der Startlinie, 1 = erste Runde).
var lap := 0
## Nächster Stützpunkt auf der Mittellinie.
var path_idx := 0
## Letzter Angreifer, bekommt das Kopfgeld auch bei Wandtod.
var last_hitter = null
## Test/Screenshots: Spielerwagen fährt per KI.
var autopilot := false

var fire_cd := 0.0
var mine_cd := 0.0
var ram_cd := 0.0
var wall_cd := 0.0
var trail_cd := 0.0
var muzzle_t := 0.0

# Eingabe (Spieler oder KI)
## Gas (+1) bis Rückwärts/Bremse (-1).
var in_throttle := 0.0
## Lenkung von -1 (links) bis +1 (rechts).
var in_steer := 0.0
var in_fire := false
var in_mine := false
var in_nitro := false

# KI
## Gasfaktor der KI (0,92–1,0).
var ai_skill := 1.0
## Seitlicher Versatz der KI-Ideallinie.
var lane_offset := 0.0
var lane_t := 0.0
var stuck_t := 0.0
var reverse_t := 0.0
var ai_nitro_t := 0.0
var ai_burst_t := 0.0
var ai_pause_t := 0.0

var smoke: CPUParticles2D
var tag: Node2D
var prev_wheels: Array = []
var was_skidding := false
var was_nitro := false
var raw_throttle := 0.0
var engine: AudioStreamPlayer2D
var skid_snd: AudioStreamPlayer2D


## Vor add_child aufrufen: setzt Fahrer, Farbe, Ausrüstung und Chassis und berechnet die Werte.
func setup(p_race: Node, p_player: bool, p_name: String, p_color: Color, p_equip: Dictionary, p_chassis: String = "rostlaube") -> void:
	race = p_race
	track = p_race.track
	is_player = p_player
	driver_name = p_name
	color = p_color
	equip = p_equip
	chassis_id = p_chassis
	var ch := Items.find_chassis(chassis_id)
	csize = ch["size"]
	engine_pitch = ch["pitch"]
	stats = Items.compute_stats(equip, chassis_id)
	max_hp = stats["armor"]
	hp = max_hp
	mines_left = int(stats["mines"])
	nitro_left = stats["nitro"]


## Richtet den Wagen aus einem Teilnehmer-Eintrag der Rennkonfiguration ein (siehe race.gd).
func setup_entrant(p_race: Node, e: Dictionary, p_idx: int) -> void:
	setup(p_race, e.get("kind", "ai") == "human", e["name"], e["color"], e["equip"], e.get("chassis", "rostlaube"))
	idx = p_idx
	peer = int(e.get("peer", 0))
	input_prefix = e.get("input", "")
	if is_player:
		if p_race.mode == "net":
			is_local = peer == p_race.multiplayer.get_unique_id()
		else:
			is_local = true
	else:
		var diff: float = e.get("diff", 1.0)
		stats["max_speed"] *= diff
		stats["damage"] *= diff
		ai_skill = e.get("ai_skill", 1.0)
	var hm: float = e.get("hp_mult", 1.0)
	max_hp *= hm
	hp = max_hp


## Legt Kollisionsform (Chassisgröße), Rauch, Namensschild sowie Motor- und Reifengeräusch an.
func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = csize
	cs.shape = rs
	add_child(cs)

	smoke = CPUParticles2D.new()
	smoke.texture = FX.soft_tex()
	smoke.local_coords = false
	smoke.emitting = false
	smoke.amount = 40
	smoke.lifetime = 1.2
	smoke.position = Vector2(8, 0)
	smoke.direction = Vector2(-1, 0)
	smoke.spread = 40.0
	smoke.gravity = Vector2.ZERO
	smoke.initial_velocity_min = 15.0
	smoke.initial_velocity_max = 45.0
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.4
	smoke.color_ramp = FX.ramp([Color(0.25, 0.22, 0.2, 0.7), Color(0.4, 0.38, 0.35, 0.3), Color(0.5, 0.5, 0.5, 0)])
	smoke.z_index = 3
	add_child(smoke)

	tag = Tag.new()
	tag.car = self
	tag.top_level = true
	tag.z_index = 20
	add_child(tag)
	lane_offset = randf_range(-50.0, 50.0)

	engine = AudioStreamPlayer2D.new()
	engine.stream = Sfx.engine_stream
	engine.volume_db = -9.0 if is_local else -18.0
	engine.max_distance = 1400.0
	engine.pitch_scale = 0.7 * engine_pitch
	engine.autoplay = true
	add_child(engine)
	if is_local:
		skid_snd = AudioStreamPlayer2D.new()
		skid_snd.stream = Sfx.skid_stream
		skid_snd.volume_db = -60.0
		skid_snd.autoplay = true
		add_child(skid_snd)
	prev_wheels = [global_position, global_position]


## Rennfortschritt für die Platzierung: Runde × Stützpunktzahl + aktueller Stützpunkt.
func progress() -> float:
	return lap * track.path.size() + path_idx


## Pro Physikschritt: Eingabe holen (Spieler oder KI), fahren, schießen, Minen legen,
## Feuerspur, Reparatur, Rauch und Fortschritt aktualisieren. Wracks rollen nur noch aus.
func _physics_process(delta: float) -> void:
	if race.net_role == "client":
		_puppet(delta)
		return
	if dead:
		if engine.playing:
			engine.stop()
		if skid_snd != null and skid_snd.playing:
			skid_snd.stop()
		velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		move_and_slide()
		return
	fire_cd -= delta
	mine_cd -= delta
	ram_cd -= delta
	wall_cd -= delta
	muzzle_t -= delta

	if is_player and not finished and not autopilot and is_local:
		_player_input()
	elif is_player and not finished and not autopilot:
		_remote_input()
	else:
		_ai_input(delta)
		if is_player and finished:
			in_fire = false
			in_mine = false
	raw_throttle = in_throttle
	if not race.running:
		in_throttle = 0.0
		in_fire = false
		in_mine = false
		in_nitro = false

	_drive(delta)

	if in_fire and fire_cd <= 0.0 and stats["weapon"] != "":
		_shoot()
	if in_mine and mines_left > 0 and mine_cd <= 0.0:
		_drop_mine()
	if nitro_on and "flametrail" in stats["specials"]:
		trail_cd -= delta
		if trail_cd <= 0.0:
			trail_cd = 0.05
			race.add_fire(self, global_position - Vector2.RIGHT.rotated(rotation) * (csize.x * 0.5 + 4.0))
	if stats["regen"] > 0.0:
		hp = minf(max_hp, hp + stats["regen"] * delta)
	smoke.emitting = hp < max_hp * 0.35
	_update_progress()
	queue_redraw()


## Liest Tastatur bzw. Gamepad (Aktionen mit `input_prefix`) in die Eingabevariablen ein.
func _player_input() -> void:
	var p := input_prefix
	in_throttle = Input.get_action_strength(p + "gas") - Input.get_action_strength(p + "brake")
	in_steer = Input.get_action_strength(p + "right") - Input.get_action_strength(p + "left")
	in_fire = Input.is_action_pressed(p + "fire")
	in_mine = Input.is_action_just_pressed(p + "mine")
	in_nitro = Input.is_action_pressed(p + "nitro")


## Host: übernimmt die zuletzt vom Client gesendete Eingabe. Minen zünden bei der Flanke.
func _remote_input() -> void:
	in_throttle = net_in[0]
	in_steer = net_in[1]
	in_fire = net_in[2]
	in_mine = net_in[3] and not _net_prev_mine
	_net_prev_mine = net_in[3]
	in_nitro = net_in[4]


## Client: Wagen wird nicht simuliert, sondern gleitet zum Zustand des Hosts. Der eigene Wagen
## schickt außerdem jeden Physikschritt seine Eingabe an den Host.
func _puppet(delta: float) -> void:
	if is_local and not dead and race.running:
		if autopilot:
			_ai_input(delta)
		else:
			_player_input()
			in_mine = Input.is_action_pressed(input_prefix + "mine")
		race.net_input.rpc_id(1, in_throttle, in_steer, in_fire, in_mine, in_nitro)
	muzzle_t -= delta
	if not _net_have:
		return
	var target := _net_pos + velocity * 0.03
	position = position.lerp(target, 1.0 - exp(-18.0 * delta))
	if position.distance_to(target) > 300.0:
		position = target
	rotation = lerp_angle(rotation, _net_rot, 1.0 - exp(-18.0 * delta))
	if dead:
		if engine.playing:
			engine.stop()
		if skid_snd != null and skid_snd.playing:
			skid_snd.stop()
		return
	var fwd := Vector2.RIGHT.rotated(rotation)
	var fs := velocity.dot(fwd)
	var ls := velocity.dot(Vector2(-fwd.y, fwd.x))
	var rev := absf(fs) / float(stats["max_speed"])
	engine.pitch_scale = lerpf(engine.pitch_scale, maxf((0.7 + rev * 1.3 + (0.25 if nitro_on else 0.0)) * engine_pitch, 0.4), 0.15)
	var skidding := absf(ls) > 110.0
	var wheels := [to_global(Vector2(-csize.x * 0.3, -csize.y * 0.5)), to_global(Vector2(-csize.x * 0.3, csize.y * 0.5))]
	if skidding and was_skidding:
		for i in 2:
			race.skids.add(prev_wheels[i], wheels[i])
	prev_wheels = wheels
	was_skidding = skidding
	if skid_snd != null:
		skid_snd.volume_db = lerpf(skid_snd.volume_db, -16.0 if skidding else -60.0, 0.2)
	smoke.emitting = hp < max_hp * 0.35
	queue_redraw()


## Client: übernimmt ein Zustandspaket des Hosts (Reihenfolge siehe race._send_snapshot).
func apply_snapshot(d: PackedFloat32Array) -> void:
	_net_pos = Vector2(d[0], d[1])
	_net_rot = d[2]
	if not _net_have:
		position = _net_pos
		rotation = _net_rot
		_net_have = true
	velocity = Vector2(d[3], d[4])
	hp = d[5]
	max_hp = d[6]
	nitro_left = d[7]
	mines_left = int(d[8])
	lap = int(d[9])
	path_idx = int(d[10])
	var flags := int(d[11])
	finished = flags & 2 != 0
	var was_nitro_on := nitro_on
	nitro_on = flags & 4 != 0
	if nitro_on and not was_nitro_on:
		Sfx.play("nitro", global_position, 0.0 if is_local else -6.0)
	if flags & 8 != 0:
		muzzle_t = 0.05
	net_place = int(d[12])
	kills = int(d[13])
	if flags & 1 != 0 and not dead:
		become_wreck()


## Arcade-Driftphysik: Geschwindigkeit wird in Längs- und Queranteil zerlegt. Gas/Bremse wirken längs,
## Grip dämpft den Queranteil (weniger Grip = mehr Drift). Lenkung wirkt erst ab etwas Tempo.
## Außerdem Motorgeräusch, Nitro und Bremsspuren.
func _drive(delta: float) -> void:
	var fwd := Vector2.RIGHT.rotated(rotation)
	var side := Vector2(-fwd.y, fwd.x)
	var fs := velocity.dot(fwd)
	var ls := velocity.dot(side)
	var max_sp: float = stats["max_speed"]
	var acc: float = stats["accel"]
	nitro_on = in_nitro and nitro_left > 0.0 and in_throttle > 0.0
	if nitro_on:
		nitro_left -= delta
		max_sp *= 1.45
		acc *= 2.0
	if in_throttle > 0.0:
		if fs < max_sp:
			var boost := 1.6 if fs < 0.0 else 1.0
			fs = minf(fs + acc * in_throttle * boost * delta, max_sp)
	elif in_throttle < 0.0:
		if fs > 20.0:
			fs -= 1300.0 * -in_throttle * delta
		else:
			fs = maxf(fs - acc * 0.6 * -in_throttle * delta, -max_sp * 0.4)
	else:
		fs = move_toward(fs, 0.0, 220.0 * delta)
	if fs > max_sp:
		fs = move_toward(fs, max_sp, 500.0 * delta)
	ls = lerpf(ls, 0.0, 1.0 - exp(-float(stats["grip"]) * delta))
	var steer_amt := clampf(absf(fs) / 160.0, 0.0, 1.0) * signf(fs)
	rotation += in_steer * float(stats["handling"]) * steer_amt * delta
	velocity = fwd * fs + side * ls

	# Motorgeräusch: Tonhöhe folgt der Geschwindigkeit, im Countdown kann man hochdrehen
	var rev := absf(fs) / float(stats["max_speed"])
	if not race.running:
		rev = maxf(rev, raw_throttle * 0.7)
	var target_pitch := (0.7 + rev * 1.3 + (0.25 if nitro_on else 0.0)) * engine_pitch
	engine.pitch_scale = lerpf(engine.pitch_scale, maxf(target_pitch, 0.4), 0.15)
	if nitro_on and not was_nitro:
		race.ev("sfx", ["nitro", global_position, 0.0, 1.0])
	was_nitro = nitro_on

	# Bremsspuren
	var skidding := absf(ls) > 110.0 or (in_throttle < 0.0 and fs > 150.0)
	var wheels := [to_global(Vector2(-csize.x * 0.3, -csize.y * 0.5)), to_global(Vector2(-csize.x * 0.3, csize.y * 0.5))]
	if skidding and was_skidding:
		for i in 2:
			race.skids.add(prev_wheels[i], wheels[i])
	prev_wheels = wheels
	was_skidding = skidding
	if skid_snd != null:
		skid_snd.volume_db = lerpf(skid_snd.volume_db, -16.0 if skidding else -60.0, 0.2)

	var pre := velocity
	move_and_slide()
	_handle_collisions(pre)


## Wertet Kollisionen nach move_and_slide aus: Rammen schadet und schubst den Gegner,
## harte Wandtreffer schaden ein wenig und federn zurück.
func _handle_collisions(pre: Vector2) -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other = col.get_collider()
		var nrm := col.get_normal()
		var impact := -pre.dot(nrm)
		if other != null and other.has_method("take_damage"):
			if impact > 80.0 and ram_cd <= 0.0 and not other.dead:
				ram_cd = 0.35
				other.take_damage(stats["ram"] * impact / 250.0, self, false)
				other.velocity += -nrm * impact * 0.6
				other.rotation += randf_range(-0.3, 0.3) * impact / 400.0
				velocity += nrm * impact * 0.25
				race.ev("sparks", [col.get_position()], null, false)
				race.ev("sfx", ["crash", col.get_position(), 0.0, 1.0], null, false)
				race.shake(impact / 60.0, self)
				race.shake(impact / 60.0, other)
		elif impact > 200.0 and wall_cd <= 0.0:
			wall_cd = 0.3
			velocity += nrm * impact * 0.35
			take_damage(impact * 0.012, null, false)
			race.ev("sparks", [col.get_position()], null, false)
			race.ev("sfx", ["wall", col.get_position(), 0.0 if is_player else -6.0, 1.0], null, false)
			race.shake(impact / 80.0, self)


## KI-Fahrer: zielt auf einen Punkt einige Stützpunkte voraus (mit eigener Spur), bremst vor Kurven,
## setzt bei Festfahren zurück, zündet Nitro auf Geraden, schießt in Salven auf Wagen vor sich
## und legt Minen, wenn jemand dicht folgt.
func _ai_input(delta: float) -> void:
	var path: PackedVector2Array = track.path
	var n := path.size()
	var fwd := Vector2.RIGHT.rotated(rotation)
	var spd := velocity.dot(fwd)
	lane_t -= delta
	if lane_t <= 0.0:
		lane_t = randf_range(2.0, 5.0)
		lane_offset = randf_range(-55.0, 55.0)
	var look := 4 + int(absf(spd) / 70.0)
	var ti := (path_idx + look) % n
	var target: Vector2 = path[ti] + track.normals[ti] * lane_offset
	var ang := wrapf((target - global_position).angle() - rotation, -PI, PI)
	in_steer = clampf(ang * 2.4, -1.0, 1.0)
	in_throttle = ai_skill
	var a1 := (path[(ti + 4) % n] - path[ti]).angle()
	var a2 := (path[(ti + 12) % n] - path[(ti + 4) % n]).angle()
	var bend := absf(wrapf(a2 - a1, -PI, PI))
	if bend > 0.45 and spd > float(stats["max_speed"]) * 0.72:
		in_throttle = -0.3
	if absf(ang) > 1.2 and spd > 200.0:
		in_throttle = -0.5

	# Festgefahren? Kurz zurücksetzen.
	if race.running and absf(spd) < 50.0 and reverse_t <= 0.0:
		stuck_t += delta
	else:
		stuck_t = 0.0
	if stuck_t > 1.0:
		reverse_t = 0.9
		stuck_t = 0.0
	if reverse_t > 0.0:
		reverse_t -= delta
		in_throttle = -1.0
		in_steer = -in_steer

	# Nitro auf Geraden
	ai_nitro_t -= delta
	if ai_nitro_t <= 0.0 and bend < 0.2 and absf(ang) < 0.15 and nitro_left > 0.3 and randf() < 0.01:
		ai_nitro_t = 0.9
	in_nitro = ai_nitro_t > 0.0

	# Waffen
	in_mine = false
	ai_pause_t -= delta
	if ai_burst_t > 0.0:
		ai_burst_t -= delta
		if ai_burst_t <= 0.0:
			ai_pause_t = randf_range(0.6, 1.4)
	in_fire = ai_burst_t > 0.0
	var w: String = stats["weapon"]
	var reach: float = {"mg": 600.0, "shotgun": 300.0, "cannon": 800.0}.get(w, 0.0)
	for c in race.cars:
		if c == self or c.dead:
			continue
		var d: Vector2 = c.global_position - global_position
		var dl := d.length()
		var rel := absf(wrapf(d.angle() - rotation, -PI, PI))
		if dl < reach and rel < 0.22 and ai_pause_t <= 0.0 and ai_burst_t <= 0.0:
			ai_burst_t = randf_range(0.4, 0.9)
		if dl < 260.0 and rel > PI - 0.5 and mines_left > 0 and randf() < 0.015:
			in_mine = true


## Feuert die ausgerüstete Waffe: MG (schnell), Schrot (6 Kugeln, kurz) oder Kanone (langsam, schwer).
## Berücksichtigt Feuerrate, Krit-Chance, Doppellauf und explosive Geschosse.
func _shoot() -> void:
	var w: String = stats["weapon"]
	var fr: float = stats["fire_rate"]
	var dmg: float = stats["damage"]
	var fwd := Vector2.RIGHT.rotated(rotation)
	var side := Vector2(-fwd.y, fwd.x)
	var count := 1
	var spread := 0.05
	var speed := 1150.0
	var life := 0.55
	var size := 1.0
	match w:
		"mg":
			fire_cd = 1.0 / fr
		"shotgun":
			fire_cd = 1.0 / (fr * 0.22)
			count = 6
			spread = 0.3
			speed = 950.0
			life = 0.32
			dmg *= 0.9
		"cannon":
			fire_cd = 1.0 / (fr * 0.28)
			spread = 0.01
			speed = 1400.0
			life = 0.65
			dmg *= 3.2
			size = 2.0
	var lanes := [-7.0, 7.0] if "doublebarrel" in stats["specials"] else [0.0]
	var explosive: bool = "explosive" in stats["specials"]
	for lane in lanes:
		for k in count:
			var a := rotation + randf_range(-spread, spread)
			var crit := randf() < float(stats["crit"]) / 100.0
			var b := BulletScript.new()
			b.setup(race, self, global_position + fwd * (csize.x * 0.5 + 6.0) + side * lane,
				Vector2.RIGHT.rotated(a) * speed + fwd * maxf(velocity.dot(fwd), 0.0),
				dmg * (2.0 if crit else 1.0), crit, life, explosive, size)
			race.fx_layer.add_child(b)
			race.ev("shot", [idx, b.position, b.vel, life, crit, size], null, false)
	muzzle_t = 0.05
	race.ev("sfx", [w, global_position, 0.0 if is_player else -4.0, 1.0], null, false)
	if is_player and w == "cannon":
		race.shake(3.0, self)


## Legt eine Mine hinter dem Wagen ab.
func _drop_mine() -> void:
	mines_left -= 1
	mine_cd = 0.6
	race.add_mine(self, global_position - Vector2.RIGHT.rotated(rotation) * (csize.x * 0.5 + 12.0), stats["mine_damage"])
	race.ev("sfx", ["mine_drop", global_position, 0.0 if is_player else -5.0, 1.0])


## Repariert um `amount`, höchstens bis zur maximalen Panzerung.
func heal(amount: float) -> void:
	if not dead:
		hp = minf(max_hp, hp + amount)


## Zieht Schaden ab, zeigt Schadenszahlen, wendet Lebensraub des Schützen an
## und löst Phönix (einmalige Wiederbelebung) oder die Zerstörung aus.
func take_damage(amount: float, source, crit: bool = false) -> void:
	if dead or amount <= 0.0:
		return
	hp -= amount
	if source != null and source != self:
		last_hitter = source
		if source.stats["lifesteal"] > 0.0:
			source.heal(amount * source.stats["lifesteal"] / 100.0)
	var tp := global_position + Vector2(0, -20)
	if is_player:
		race.ev("float", [tp, str(int(ceil(amount))), Color(1, 0.35, 0.3), 15], self, false)
	if source != null and source != self and source.is_player:
		if crit:
			race.ev("float", [tp, "%d!" % int(ceil(amount)), Color(1, 0.85, 0.2), 22], source, false)
		else:
			race.ev("float", [tp, str(int(ceil(amount))), Color(1, 1, 1), 15], source, false)
	if hp <= 0.0:
		if "phoenix" in stats["specials"] and not phoenix_used:
			phoenix_used = true
			hp = max_hp * 0.5
			race.ev("explosion", [global_position, 0.8])
			race.ev("float", [global_position + Vector2(0, -40), "PHÖNIX!", Color(1, 0.55, 0.1), 26])
			race.ev("sfx", ["legendary", global_position, 0.0, 1.0])
			return
		_die(source if source != null else last_hitter)


## Wagen wird zum Wrack: Explosion, keine Kollision mehr mit Autos, Meldung an das Rennen.
func _die(killer) -> void:
	become_wreck()
	race.ev("explosion", [global_position, 1.6])
	race.on_car_destroyed(self, killer)


## Wagen wird zum Wrack (auch beim Client): keine Kollision mehr mit Autos, Rauch, Motor aus.
func become_wreck() -> void:
	dead = true
	nitro_on = false
	collision_layer = 0
	collision_mask = 1
	smoke.emitting = true
	queue_redraw()


## Sucht den nächsten Stützpunkt in einem Fenster um den letzten. Ein Sprung über das Ende
## der Liste zählt als neue Runde (rückwärts als verlorene). Nach `race.laps` Runden: Ziel.
func _update_progress() -> void:
	var path: PackedVector2Array = track.path
	var n := path.size()
	var best_k := 0
	var best_d := global_position.distance_squared_to(path[path_idx])
	for k in range(-4, 14):
		var d := global_position.distance_squared_to(path[posmod(path_idx + k, n)])
		if d < best_d:
			best_d = d
			best_k = k
	var raw := path_idx + best_k
	if raw >= n:
		lap += 1
	elif raw < 0:
		lap -= 1
	path_idx = posmod(raw, n)
	if not finished and lap > race.laps:
		finished = true
		race.on_car_finished(self)


## Zeichnet den Wagen über CarArt.
func _draw() -> void:
	CarArt.draw(self, {
		"color": color, "size": csize, "kind": chassis_id, "weapon": stats["weapon"],
		"ram": stats["ram"], "nitro": nitro_on, "muzzle": muzzle_t > 0.0, "dead": dead,
		"player": is_local,
	})


## Name und Lebensbalken über dem Auto (dreht sich nicht mit).
class Tag extends Node2D:
	var car

	## Folgt dem Wagen, ohne mitzurotieren.
	func _process(_d: float) -> void:
		global_position = car.global_position + Vector2(0, -38)
		queue_redraw()

	## Namensschild und Lebensbalken.
	func _draw() -> void:
		if car.dead:
			return
		var font := ThemeDB.fallback_font
		var label: String = car.driver_name
		if car.is_local and car.race.local_cars.size() == 1:
			label = "DU"
		var col := Color(1, 0.85, 0.3) if car.is_local else (Color(0.6, 0.85, 1.0) if car.is_player else Color(0.95, 0.9, 0.85))
		draw_string_outline(font, Vector2(-80, -6), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(-80, -6), label, HORIZONTAL_ALIGNMENT_CENTER, 160, 13, col)
		var f := clampf(car.hp / car.max_hp, 0.0, 1.0)
		draw_rect(Rect2(-21, -1, 42, 7), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-20, 0, 40 * f, 5), Color(0.9, 0.2, 0.15).lerp(Color(0.4, 0.85, 0.3), f))
