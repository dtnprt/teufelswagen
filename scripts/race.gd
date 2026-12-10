extends Node2D
## Ein Rennen in einem von drei Modi:
## - "campaign": ein Spieler gegen Ligagegner, mit Beute, Geld und Punkten,
## - "split": zwei Spieler an einem Rechner (geteilter Bildschirm), optional KI,
## - "net": Netzwerkspiel; der Host rechnet alles, Clients zeigen Zustände an und senden Eingaben.
##
## Konfiguration `cfg` (vor add_child setzen):
## {"mode", "track", "laps", "level", "entrants": [Teilnehmer …]}
## Teilnehmer: {"name", "color", "chassis", "equip", "kind": "human"|"ai", "peer", "input",
##              "diff", "hp_mult", "ai_skill"}
## Für Splitscreen setzt main.gd zusätzlich `view_ports` (ein Viewport je lokalem Spieler).

signal race_over

const Items = preload("res://scripts/items.gd")
const Campaign = preload("res://scripts/campaign.gd")
const TrackScript = preload("res://scripts/track.gd")
const CarScript = preload("res://scripts/car.gd")
const PickupScript = preload("res://scripts/pickup.gd")
const MineScript = preload("res://scripts/mine.gd")
const FireScript = preload("res://scripts/firepatch.gd")
const BulletScript = preload("res://scripts/bullet.gd")
const HudScript = preload("res://scripts/hud.gd")
const FX = preload("res://scripts/fx.gd")

## Rennkonfiguration (siehe Skriptbeschreibung).
var cfg: Dictionary = {}
## "campaign", "split" oder "net".
var mode := "campaign"
## "none" (offline), "host" oder "client".
var net_role := "none"
## Index der Strecke in TrackScript.TRACKS.
var track_idx := 0
## Rundenzahl.
var laps := 3
## Gegner- und Beutestufe dieses Rennens.
var level := 1
var track
var skids
## Ebene für Pickups, Minen und Feuer (unter den Autos).
var ground: Node2D
## Ebene für die Wagen.
var car_layer: Node2D
## Ebene für Geschosse, Partikel und Texte (über den Autos).
var fx_layer: Node2D
## Alle Wagen in Startreihenfolge.
var cars: Array = []
## Wagen, die auf diesem Rechner gesteuert werden (je einer pro Ansicht).
var local_cars: Array = []
## Erster lokaler Wagen (in der Kampagne der Spieler).
var player
## Optional: Viewports für den geteilten Bildschirm, einer je lokalem Spieler.
var view_ports: Array = []
## Ansichten: {"car", "camera", "hud", "shake"}.
var views: Array = []

## Countdown vorbei, Rennen läuft.
var running := false
## Rennen ausgewertet.
var ended := false
## Spieler hat aufgegeben.
var gave_up := false
var countdown := 3.9
var race_time := 0.0
var end_timer := -1.0
var pickup_t := 3.0

## Wagen in der Reihenfolge ihrer Zielankunft.
var finish_order: Array = []
## Wagen in der Reihenfolge ihrer Zerstörung.
var death_order: Array = []
## Kopf- und Fundgeld des Spielers in diesem Rennen (Kampagne).
var earnings := 0
## In diesem Rennen eingesammelte Teile (Kampagne).
var loot_got: Array = []

# Netzwerk
## Host: Peers, deren Rennen aufgebaut ist und die Daten empfangen.
var ready_peers: Dictionary = {}
## Host: wartet noch auf Clients, bevor der Countdown startet.
var waiting := false
var wait_t := 0.0
var _next_id := 1
## Netzwerk-Objekte (Pickups, Minen) nach ID, auf Host und Clients.
var net_objects: Dictionary = {}
var _snap_frame := 0


## Baut das Rennen auf: Strecke, Ebenen, Teilnehmer auf der Startaufstellung, je lokalem
## Spieler eine Kamera mit HUD, erste Pickups. Im Netz meldet sich der Client beim Host.
func _ready() -> void:
	mode = cfg.get("mode", "campaign")
	track_idx = cfg.get("track", 0)
	laps = cfg.get("laps", 3)
	level = cfg.get("level", 1)
	if mode == "net":
		net_role = "host" if multiplayer.is_server() else "client"
	track = TrackScript.new()
	add_child(track)
	track.build(track_idx)
	skids = Skids.new()
	add_child(skids)
	ground = Node2D.new()
	add_child(ground)
	car_layer = Node2D.new()
	add_child(car_layer)
	fx_layer = Node2D.new()
	add_child(fx_layer)

	var entrants: Array = cfg.get("entrants", [])
	for i in entrants.size():
		var c := CarScript.new()
		c.setup_entrant(self, entrants[i], i)
		var g: Array = track.grid(i)
		c.position = g[0]
		c.rotation = g[1]
		c.path_idx = g[2]
		car_layer.add_child(c)
		cars.append(c)
		if c.is_local:
			local_cars.append(c)
	player = local_cars[0] if local_cars.size() > 0 else cars[cars.size() - 1]
	_make_views()

	if net_role != "client":
		for i in 7:
			_spawn_pickup()
	if net_role == "host":
		waiting = true
		for v in views:
			v["hud"].big("Warte auf Mitspieler …", Color(1, 0.8, 0.4), 30.0)
	else:
		Sfx.play("beep")
	if net_role == "client":
		net_ready.rpc_id(1)


## Legt für jeden lokalen Wagen Kamera und HUD an (beim Splitscreen in dessen Viewport).
func _make_views() -> void:
	var split := local_cars.size() > 1
	for i in local_cars.size():
		var host_node: Node = self if view_ports.is_empty() else view_ports[i]
		var cam := Camera2D.new()
		cam.zoom = Vector2(0.62, 0.62) if split else Vector2(0.85, 0.85)
		host_node.add_child(cam)
		cam.global_position = local_cars[i].global_position
		cam.make_current()
		var hud := HudScript.new()
		hud.race = self
		hud.car = local_cars[i]
		hud.controls_pause = i == 0
		host_node.add_child(hud)
		views.append({"car": local_cars[i], "camera": cam, "hud": hud, "shake": 0.0})


## Entfernt Kameras und HUDs, die in fremden Viewports hängen.
func _exit_tree() -> void:
	for v in views:
		for k in ["camera", "hud"]:
			var n: Node = v[k]
			if is_instance_valid(n) and not is_ancestor_of(n):
				n.queue_free()


## Countdown, Rennzeit, Pickups, Rennende; als Host zusätzlich Warten auf Clients und Zustandsversand.
func _physics_process(delta: float) -> void:
	if net_role == "client":
		return
	if waiting:
		wait_t += delta
		if ready_peers.size() >= _human_peers().size() - 1 or wait_t > 12.0:
			waiting = false
			for v in views:
				v["hud"].big("", Color.WHITE, 0.0)
			ev("sfx", ["beep", null, 0.0, 1.0])
		else:
			return
	if not running and not ended:
		var before := int(ceil(countdown - 0.9))
		countdown -= delta
		var after := int(ceil(countdown - 0.9))
		if after != before:
			ev("sfx", ["beep" if after > 0 else "go", null, 0.0, 1.0])
		if countdown <= 0.0:
			running = true
	if running and not ended:
		race_time += delta
	pickup_t -= delta
	if pickup_t <= 0.0:
		pickup_t = 3.5
		var count := 0
		for p in ground.get_children():
			if p.get("kind") != null and p.kind != "loot":
				count += 1
		if count < 8:
			_spawn_pickup()
	if end_timer > 0.0:
		end_timer -= delta
		if end_timer <= 0.0:
			_end_race()
	if net_role == "host":
		_snap_frame += 1
		if _snap_frame % 2 == 0:
			_send_snapshot()


## Kameras folgen ihren Wagen mit Vorlauf in Fahrtrichtung; Bildschirmwackeln klingt ab.
func _process(delta: float) -> void:
	for v in views:
		var car = v["car"]
		var cam: Camera2D = v["camera"]
		var target: Vector2 = car.global_position + car.velocity * 0.35
		cam.global_position = cam.global_position.lerp(target, 1.0 - exp(-5.0 * delta))
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * v["shake"]
		v["shake"] = move_toward(v["shake"], 0.0, 40.0 * delta)


## Bildschirmwackeln der Stärke `a` für die Ansicht von `car` (null = alle Ansichten).
func shake(a: float, car = null) -> void:
	ev("shake", [a, car.idx if car != null else -1], car)


## Peer-IDs aller menschlichen Teilnehmer.
func _human_peers() -> Array:
	var out := []
	for c in cars:
		if c.is_player and not out.has(c.peer):
			out.append(c.peer)
	return out


## Aktuelle Wertung: erst Zielankünfte, dann Fahrende nach Fortschritt, dann Wracks (zuletzt zerstörte zuerst).
func standings() -> Array:
	var alive := []
	for c in cars:
		if not c.finished and not c.dead:
			alive.append(c)
	alive.sort_custom(func(a, b): return a.progress() > b.progress())
	var dead := death_order.duplicate()
	dead.reverse()
	return finish_order + alive + dead


## „1 Abschuss“ bzw. „n Abschüsse“.
static func kills_text(n: int) -> String:
	return "1 Abschuss" if n == 1 else "%d Abschüsse" % n


## Platz eines Wagens (beim Client aus dem letzten Zustandspaket des Hosts).
func place_of(car) -> int:
	if net_role == "client":
		return car.net_place
	return standings().find(car) + 1


# ------------------------------------------------------------------ Pickups

## Setzt ein zufälliges Pickup auf die Strecke, nicht in der Nähe eines Wagens.
## Außerhalb der Kampagne gibt es keine Beutekisten und kein Geld.
func _spawn_pickup() -> void:
	var n: int = track.path.size()
	for attempt in 10:
		var i := randi() % n
		var pos: Vector2 = track.path[i] + track.normals[i] * randf_range(-track.hw * 0.55, track.hw * 0.55)
		var near := false
		for c in cars:
			if c.global_position.distance_to(pos) < 450.0:
				near = true
		if near:
			continue
		var r := randf()
		var kind := "money"
		if r > 0.85:
			kind = "crate"
		elif r > 0.7:
			kind = "nitro"
		elif r > 0.55:
			kind = "mines"
		elif r > 0.35:
			kind = "repair"
		if mode != "campaign" and kind in ["money", "crate"]:
			kind = ["repair", "nitro", "mines"].pick_random()
		_add_pickup(kind, pos)
		return


## Erzeugt ein Pickup der Art `kind` an `pos` (bei Beute mit Item) und meldet es den Clients.
func _add_pickup(kind: String, pos: Vector2, item = null) -> void:
	var p := PickupScript.new()
	p.setup(self, kind, pos, item)
	_register_obj(p)
	ground.add_child(p)
	ev("pickup_add", _pickup_args(p))


## Daten, mit denen ein Client ein Pickup nachbaut.
func _pickup_args(p) -> Array:
	var nm: String = p.item["name"] if p.item != null else ""
	var rar: int = p.item["rarity"] if p.item != null else 0
	return [p.net_id, p.kind, p.position, nm, rar]


## Vergibt eine Netzwerk-ID an ein Objekt (Pickup, Mine).
func _register_obj(o) -> void:
	o.net_id = _next_id
	net_objects[_next_id] = o
	_next_id += 1


## Ein Netzwerk-Objekt ist verschwunden (eingesammelt, explodiert).
func remove_obj(o) -> void:
	net_objects.erase(o.net_id)
	ev("obj_del", [o.net_id])


## Legt eine Mine (vom Wagen aufgerufen).
func add_mine(owner_car, pos: Vector2, dmg: float) -> void:
	var m := MineScript.new()
	m.setup(self, owner_car, pos, dmg)
	_register_obj(m)
	ground.add_child(m)
	ev("mine_add", [m.net_id, pos])


## Legt ein Stück Feuerspur (vom Wagen mit legendärem Motor aufgerufen).
func add_fire(owner_car, pos: Vector2) -> void:
	var f := FireScript.new()
	f.setup(self, owner_car, pos)
	ground.add_child(f)
	ev("fire_add", [pos], null, false)


## Explosion mit Flächenschaden und Rückstoß. `hurt_source`: trifft auch den Verursacher,
## `skip`: dieser Wagen wurde schon direkt getroffen.
func explosion(pos: Vector2, radius: float, dmg: float, source, hurt_source: bool, skip) -> void:
	ev("explosion", [pos, radius / 70.0])
	for c in cars:
		if c.dead or c == skip or (c == source and not hurt_source):
			continue
		var d: float = c.global_position.distance_to(pos)
		if d < radius:
			var f := 1.0 - d / radius * 0.6
			c.take_damage(dmg * f, source, false)
			c.velocity += (c.global_position - pos).normalized() * 380.0 * f
			c.rotation += randf_range(-0.6, 0.6) * f


## Wirkung eines eingesammelten Pickups auf den Wagen `car`.
func on_pickup(p, car) -> void:
	var pos: Vector2 = p.global_position
	match p.kind:
		"money":
			var amt := randi_range(15, 35) + level * 8
			earnings += amt
			ev("float", [pos, "+$%d" % amt, Color(1, 0.85, 0.3), 18], car)
			ev("sfx", ["coin", null, 0.0, 1.0], car)
		"repair":
			car.heal(car.max_hp * 0.35)
			if car.is_player:
				ev("float", [pos, "Reparatur", Color(0.5, 1, 0.5), 18], car)
				ev("sfx", ["repair", null, 0.0, 1.0], car)
		"mines":
			car.mines_left += 2
			if car.is_player:
				ev("float", [pos, "+2 Minen", Color(1, 0.5, 0.4), 18], car)
				ev("sfx", ["pickup", null, 0.0, 1.0], car)
		"nitro":
			car.nitro_left = maxf(car.nitro_left, car.stats["nitro"])
			if car.is_player:
				ev("float", [pos, "Nitro voll", Color(0.5, 0.7, 1), 18], car)
				ev("sfx", ["pickup", null, 0.0, 1.0], car)
		"crate":
			_give_item(Items.roll_item(level, car.stats["luck"]), pos, car)
		"loot":
			_give_item(p.item, pos, car)


## Legt ein Teil in den Kofferraum (nur Kampagne) und meldet es mit Text, Log und Klang.
func _give_item(it: Dictionary, pos: Vector2, car) -> void:
	if mode != "campaign":
		return
	Game.inventory.append(it)
	loot_got.append(it)
	var r: int = it["rarity"]
	var col: Color = Items.RARITY_COLORS[r]
	ev("float", [pos + Vector2(0, -20), it["name"], col, 18 if r < 3 else 26], car)
	ev("log", ["Beute: %s (%s)" % [it["name"], Items.RARITY_NAMES[r]], col, car.idx], car)
	ev("sfx", ["loot", null, 0.0, 1.0 + 0.12 * r], car)
	if r == 3:
		ev("sfx", ["legendary", null, 0.0, 1.0], car)
		ev("big", ["LEGENDÄR!", col, 1.5, car.idx], car)
		shake(8.0, car)


# ------------------------------------------------------------------ Wertung

## Ein Wagen hat das Ziel erreicht. Sind alle Menschen fertig, endet das Rennen kurz danach.
func on_car_finished(car) -> void:
	finish_order.append(car)
	if car.is_player:
		ev("big", ["ZIEL! Platz %d" % finish_order.size(), Color(1, 0.8, 0.3), 3.0, car.idx], car)
		ev("sfx", ["finish", null, 0.0, 1.0], car)
		ev("log", ["%s ist im Ziel (Platz %d)" % [car.driver_name, finish_order.size()], Color(1, 0.8, 0.3), -1])
	else:
		ev("log", ["%s ist im Ziel (Platz %d)" % [car.driver_name, finish_order.size()], Color(0.85, 0.8, 0.7), -1])
	_check_end()


## Ein Wagen wurde zerstört: Abschuss zählen, in der Kampagne Kopfgeld und Beute aus dem Wrack.
func on_car_destroyed(car, killer) -> void:
	if not car.finished:
		death_order.append(car)
	ev("destroyed", [car.idx])
	if killer != null and killer != car:
		killer.kills += 1
	if car.is_player:
		ev("big", ["ZERLEGT!", Color(1, 0.3, 0.2), 3.0, car.idx], car)
	if killer != null and killer.is_player and killer != car:
		var text := "%s zerlegt %s!" % [killer.driver_name, car.driver_name]
		if mode == "campaign":
			var bounty := 60 + 20 * level
			if "goldrush" in killer.stats["specials"]:
				bounty *= 2
			earnings += bounty
			text = "%s zerlegt! Kopfgeld $%d" % [car.driver_name, bounty]
			ev("float", [car.global_position + Vector2(0, -50), "KOPFGELD +$%d" % bounty, Color(1, 0.8, 0.2), 22], killer)
			ev("sfx", ["coin", null, 2.0, 0.8], killer)
		ev("log", [text, Color(1, 0.8, 0.2), -1])
	else:
		ev("log", ["%s wurde zerlegt." % car.driver_name, Color(0.85, 0.8, 0.7), -1])
	if mode == "campaign" and not car.is_player:
		# Beute fällt: ein Teil aus dem Wrack, manchmal noch etwas Zufälliges
		var luck: float = player.stats["luck"]
		var drops := []
		var eqs: Array = car.equip.values().filter(func(x): return x != null)
		if eqs.size() > 0 and randf() < 0.75:
			drops.append(eqs.pick_random().duplicate(true))
		if randf() < 0.5 + luck / 200.0:
			drops.append(Items.roll_item(level, luck))
		for it in drops:
			_add_pickup("loot", car.global_position + Vector2(randf_range(-35, 35), randf_range(-35, 35)), it)
		_add_pickup("money", car.global_position + Vector2(randf_range(-30, 30), randf_range(-30, 30)))
	elif mode != "campaign":
		_add_pickup("repair", car.global_position)
	_check_end()


## Endet das Rennen? Ja, wenn kein Mensch mehr fährt (alle im Ziel oder zerstört).
func _check_end() -> void:
	if ended or end_timer > 0.0:
		return
	for c in cars:
		if c.is_player and not c.finished and not c.dead:
			return
	end_timer = 2.5


## Rennen aufgeben (aus dem Pausemenü). Kampagne: kein Preisgeld, gefundene Beute bleibt.
## Netzwerk-Client: verlässt das Rennen, sein Wagen scheidet beim Host aus.
func give_up() -> void:
	if net_role == "client":
		net_quit.rpc_id(1)
		leave()
		return
	gave_up = true
	_end_race()


## Host: ein Client hat das Rennen verlassen.
@rpc("any_peer", "call_remote", "reliable")
func net_quit() -> void:
	if net_role == "host":
		on_peer_left(multiplayer.get_remote_sender_id())


## Wertet das Rennen aus. Kampagne: Preis-, Kopf- und Fundgeld, Ligapunkte, Speichern.
## Andere Modi: Wertung mit Abschüssen. Das Ergebnis geht an alle Ansichten und Clients.
func _end_race() -> void:
	if ended:
		return
	ended = true
	var st := standings()
	var lines := "[b]Wertung[/b]\n"
	for i in st.size():
		var c = st[i]
		var tagline := ""
		if c.dead and not c.finished:
			tagline = "  [color=#a89880](Wrack)[/color]"
		lines += "  %d. %s%s   [color=#a89880]%s[/color]\n" % [i + 1, c.driver_name, tagline, kills_text(c.kills)]
	var res := {"title": "", "text": lines, "button": "Weiter"}
	if mode == "campaign":
		res = _campaign_result(st, lines)
	else:
		var winner = st[0]
		res["title"] = "%s GEWINNT" % winner.driver_name.to_upper()
		res["button"] = "Zurück zur Lobby" if mode == "net" else "Zurück"
	ev("results", [res])


## Kampagnenauswertung: Geld buchen, Punkte vergeben, Liga weiterschalten, speichern.
func _campaign_result(st: Array, lines: String) -> Dictionary:
	var place: int = st.find(player) + 1
	var prize := 0
	var mult := 1.0
	if not Game.final_stage:
		mult = Campaign.LEAGUES[Game.league]["prize"]
	if player.finished and not gave_up:
		prize = int(Campaign.PRIZES[place - 1] * mult) if not Game.final_stage else 5000 * int(place == 1)
	Game.money += prize + earnings
	var order := []
	for c in st:
		order.append(Campaign.PLAYER if c == player else c.driver_name)
	var news: String = Game.apply_campaign_result(order, player.finished and not gave_up)
	Game.refresh_shop()
	var status := "Platz %d" % place
	if gave_up:
		status = "Aufgegeben"
	elif player.dead:
		status = "Zerlegt"
	elif not player.finished:
		status = "Nicht im Ziel"
	Game.last_result_text = "Letztes Rennen (%s): %s · Preisgeld $%d · Beute & Kopfgeld $%d · %d Teile gefunden" % [track.track_name, status, prize, earnings, loot_got.size()]
	Game.save_game()
	var s := lines
	s += "\n[color=#d4af37]Preisgeld: $%d[/color]\n" % prize
	s += "[color=#d4af37]Kopfgeld & Fundgeld: $%d[/color]  (%s)\n" % [earnings, kills_text(player.kills)]
	if loot_got.size() > 0:
		s += "\n[b]Beute[/b]\n"
		for it in loot_got:
			s += "  [color=#%s]%s[/color]  [color=#a89880]%s[/color]\n" % [Items.RARITY_COLORS[it["rarity"]].to_html(false), it["name"], it["slot"]]
	else:
		s += "\n[color=#a89880]Keine Beute. Fahr mehr Leute kaputt.[/color]\n"
	if news != "":
		s += "\n[color=#ff9933][b]%s[/b][/color]\n" % news
	return {"title": status.to_upper(), "text": s, "button": "Zurück in die Werkstatt"}


## Verlässt das Rennen (Werkstatt, Lobby oder Menü – entscheidet main.gd).
func leave() -> void:
	get_tree().paused = false
	race_over.emit()


# ------------------------------------------------------------------ Ereignisse

## Löst ein sichtbares/hörbares Ereignis aus. Offline und beim Host wird es lokal angezeigt,
## sofern es für diese Maschine bestimmt ist; der Host schickt es außerdem an die Clients.
## `for_car`: null = alle, sonst nur die Maschine, die diesen Wagen steuert.
## Clients lösen keine Ereignisse aus, sie empfangen sie nur.
func ev(kind: String, args: Array, for_car = null, reliable: bool = true) -> void:
	if net_role == "client":
		return
	if for_car == null or for_car.is_local:
		_apply_ev(kind, args)
	if net_role != "host":
		return
	for p in ready_peers:
		if for_car != null and for_car.peer != p:
			continue
		if reliable:
			net_event.rpc_id(p, kind, args)
		else:
			net_event_u.rpc_id(p, kind, args)


## Zeigt ein Ereignis auf diesem Rechner an. Einige Arten betreffen nur Clients, weil der Host
## das Objekt (Kugel, Pickup, Mine …) bereits selbst simuliert.
func _apply_ev(kind: String, a: Array) -> void:
	var client := net_role == "client"
	match kind:
		"explosion":
			FX.explosion(fx_layer, a[0], a[1])
			Sfx.play("explosion", a[0])
			for v in views:
				var d: float = v["car"].global_position.distance_to(a[0])
				if d < 700.0:
					v["shake"] = clampf(maxf(v["shake"], 10.0 * (1.0 - d / 700.0) * a[1] * 70.0 / 80.0), 0.0, 18.0)
		"sparks":
			FX.sparks(fx_layer, a[0])
		"float":
			FX.float_text(fx_layer, a[0], a[1], a[2], a[3])
		"sfx":
			Sfx.play(a[0], a[1], a[2], a[3])
		"shake":
			for v in views:
				if a[1] == -1 or v["car"].idx == a[1]:
					v["shake"] = clampf(maxf(v["shake"], a[0]), 0.0, 18.0)
		"log":
			for v in views:
				if a[2] == -1 or v["car"].idx == a[2]:
					v["hud"].log_line(a[0], a[1])
		"big":
			for v in views:
				if a[3] == -1 or v["car"].idx == a[3]:
					v["hud"].big(a[0], a[1], a[2])
		"results":
			ended = true
			running = false
			for v in views:
				v["hud"].show_results(a[0])
		"shot":
			if client:
				var b := BulletScript.new()
				b.setup(self, cars[a[0]], a[1], a[2], 0.0, a[4], a[3], false, a[5])
				b.visual_only = true
				fx_layer.add_child(b)
		"pickup_add":
			if client:
				var p := PickupScript.new()
				p.setup(self, a[1], a[2], {"name": a[3], "rarity": a[4]} if a[1] == "loot" else null)
				p.visual_only = true
				p.net_id = a[0]
				net_objects[a[0]] = p
				ground.add_child(p)
		"mine_add":
			if client:
				var m := MineScript.new()
				m.setup(self, null, a[1], 0.0)
				m.visual_only = true
				m.net_id = a[0]
				net_objects[a[0]] = m
				ground.add_child(m)
		"fire_add":
			if client:
				var f := FireScript.new()
				f.setup(self, null, a[0])
				f.visual_only = true
				ground.add_child(f)
		"obj_del":
			if client and net_objects.has(a[0]):
				var o = net_objects[a[0]]
				net_objects.erase(a[0])
				if is_instance_valid(o):
					o.queue_free()
		"destroyed":
			if client:
				cars[a[0]].become_wreck()


## Client empfängt ein zuverlässiges Ereignis vom Host.
@rpc("authority", "call_remote", "reliable")
func net_event(kind: String, args: Array) -> void:
	_apply_ev(kind, args)


## Client empfängt ein unzuverlässiges Ereignis vom Host (häufige Effekte wie Schüsse).
@rpc("authority", "call_remote", "unreliable")
func net_event_u(kind: String, args: Array) -> void:
	_apply_ev(kind, args)


# ------------------------------------------------------------------ Netzwerk-Synchronisation

## Host: ein Client hat sein Rennen aufgebaut. Er bekommt alle vorhandenen Objekte nachgeliefert.
@rpc("any_peer", "call_remote", "reliable")
func net_ready() -> void:
	if net_role != "host":
		return
	var p := multiplayer.get_remote_sender_id()
	ready_peers[p] = true
	for id in net_objects:
		var o = net_objects[id]
		if not is_instance_valid(o):
			continue
		if o.get("kind") != null:
			net_event.rpc_id(p, "pickup_add", _pickup_args(o))
		else:
			net_event.rpc_id(p, "mine_add", [id, o.position])


## Host: Eingabe eines Clients für seinen Wagen.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_input(throttle: float, steer: float, fire: bool, mine: bool, nitro: bool) -> void:
	if net_role != "host":
		return
	var p := multiplayer.get_remote_sender_id()
	for c in cars:
		if c.peer == p and c.is_player:
			c.net_in = [throttle, steer, fire, mine, nitro]


## Host: ein Mitspieler hat das Spiel verlassen – sein Wagen scheidet aus.
func on_peer_left(p: int) -> void:
	ready_peers.erase(p)
	for c in cars:
		if c.peer == p and c.is_player and not c.dead:
			c.take_damage(99999.0, null, false)


## Werte pro Wagen im Zustandspaket.
const SNAP_STRIDE := 14


## Host: verschickt den Zustand aller Wagen (30-mal pro Sekunde, unzuverlässig, geordnet).
func _send_snapshot() -> void:
	if ready_peers.is_empty():
		return
	var st := standings()
	var d := PackedFloat32Array()
	for c in cars:
		var flags := int(c.dead) | (int(c.finished) << 1) | (int(c.nitro_on) << 2) | (int(c.muzzle_t > 0.0) << 3)
		d.append_array([c.position.x, c.position.y, c.rotation, c.velocity.x, c.velocity.y, c.hp, c.max_hp,
			c.nitro_left, c.mines_left, c.lap, c.path_idx, flags, st.find(c) + 1, c.kills])
	for p in ready_peers:
		net_snapshot.rpc_id(p, d, race_time, countdown, running)


## Client: übernimmt den Zustand vom Host. Die Wagen gleiten dann weich zu den neuen Werten.
@rpc("authority", "call_remote", "unreliable_ordered")
func net_snapshot(d: PackedFloat32Array, t: float, cd: float, run: bool) -> void:
	if net_role != "client":
		return
	countdown = cd
	running = run
	race_time = t
	for i in cars.size():
		var o := i * SNAP_STRIDE
		if o + SNAP_STRIDE > d.size():
			break
		cars[i].apply_snapshot(d.slice(o, o + SNAP_STRIDE))


## Bremsspuren – eine einzige Zeichenschicht für alle Autos.
class Skids extends Node2D:
	const MAX_PTS := 8000
	var pts := PackedVector2Array()
	var dirty := false

	## Fügt ein Bremsspur-Segment hinzu; alte Segmente fallen bei Überlauf weg.
	func add(a: Vector2, b: Vector2) -> void:
		pts.append(a)
		pts.append(b)
		if pts.size() > MAX_PTS:
			pts = pts.slice(pts.size() - MAX_PTS)
		dirty = true

	## Neu zeichnen nur, wenn Segmente dazugekommen sind.
	func _process(_d: float) -> void:
		if dirty:
			dirty = false
			queue_redraw()

	## Alle Spuren in einem einzigen draw_multiline-Aufruf.
	func _draw() -> void:
		if pts.size() >= 2:
			draw_multiline(pts, Color(0.06, 0.05, 0.04, 0.35), 4.0)
