extends Node
## Navigation zwischen Hauptmenü, Werkstatt (Kampagne), Splitscreen-Lobby, Netzwerk-Lobby und Rennen.
## Das Rennen heißt immer „Race“ und hängt direkt unter /root/Main, damit die RPC-Pfade auf allen
## Rechnern übereinstimmen.

const MenuScript = preload("res://scripts/menu.gd")
const GarageScript = preload("res://scripts/garage.gd")
const SplitLobbyScript = preload("res://scripts/split_lobby.gd")
const NetLobbyScript = preload("res://scripts/net_lobby.gd")
const RaceScript = preload("res://scripts/race.gd")

## Aktueller Bildschirm (Menü, Werkstatt, Lobby oder Rennen).
var current: Node
## Beim Splitscreen: der Container mit den beiden Viewports.
var split_box: Control


## Startet im Hauptmenü und hört auf Netzwerkereignisse.
func _ready() -> void:
	Net.race_requested.connect(_start_race)
	Net.connection_lost.connect(_on_connection_lost)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	show_menu()


## Entfernt den aktuellen Bildschirm samt Splitscreen-Viewports.
func _clear() -> void:
	get_tree().paused = false
	if current != null:
		remove_child(current)
		current.queue_free()
		current = null
	if split_box != null:
		split_box.queue_free()
		split_box = null


## Ersetzt den aktuellen Bildschirm durch `n` (Rennen heißen „Race“).
func _swap(n: Node) -> void:
	_clear()
	current = n
	add_child(n)


## Hauptmenü; `info` erscheint als Hinweis (z. B. nach Verbindungsabbruch).
func show_menu(info: String = "") -> void:
	var m := MenuScript.new()
	m.info = info
	m.chosen.connect(_on_menu)
	_swap(m)


## Auswahl im Hauptmenü.
func _on_menu(what: String) -> void:
	match what:
		"continue":
			if Game.load_game():
				show_garage()
			else:
				show_menu("Spielstand konnte nicht geladen werden.")
		"new":
			Game.new_game()
			Game.save_game()
			show_garage()
		"split":
			show_split_lobby()
		"net":
			show_net_lobby()
		"quit":
			get_tree().quit()


## Werkstatt der Kampagne.
func show_garage() -> void:
	var g := GarageScript.new()
	g.start_race.connect(func(): _start_race(Game.campaign_race_cfg()))
	g.back.connect(func(): show_menu())
	_swap(g)


## Splitscreen-Lobby.
func show_split_lobby() -> void:
	var l := SplitLobbyScript.new()
	l.start.connect(_start_race)
	l.back.connect(func(): show_menu())
	_swap(l)


## Netzwerk-Lobby (verlassen trennt die Verbindung).
func show_net_lobby() -> void:
	var l := NetLobbyScript.new()
	l.back.connect(func():
		Net.leave()
		show_menu())
	_swap(l)


## Baut ein Rennen aus einer Konfiguration. Bei zwei lokalen Spielern entstehen zwei
## nebeneinanderliegende SubViewports, die sich die Spielwelt des Hauptfensters teilen.
func _start_race(cfg: Dictionary) -> void:
	var r := RaceScript.new()
	r.name = "Race"
	r.cfg = cfg
	var locals := 0
	for e in cfg["entrants"]:
		if e.get("kind", "ai") == "human" and e.get("input", "") != "":
			locals += 1
	var ports: Array = []
	var box: HBoxContainer = null
	if cfg["mode"] == "split" and locals > 1:
		box = HBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.add_theme_constant_override("separation", 4)
		for i in locals:
			var svc := SubViewportContainer.new()
			svc.stretch = true
			svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(svc)
			var sv := SubViewport.new()
			sv.world_2d = get_viewport().world_2d
			sv.audio_listener_enable_2d = i == 0
			svc.add_child(sv)
			ports.append(sv)
	r.view_ports = ports
	r.race_over.connect(_on_race_over.bind(cfg["mode"]))
	_clear()
	if box != null:
		# Die Viewports müssen im Baum sein, bevor das Rennen seine Kameras anlegt.
		var holder := Control.new()
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.add_child(bg)
		holder.add_child(box)
		add_child(holder)
		split_box = holder
	current = r
	add_child(r)
	if split_box != null:
		move_child(split_box, -1)


## Nach dem Rennen zurück zum passenden Bildschirm.
func _on_race_over(mode: String) -> void:
	match mode:
		"campaign":
			show_garage()
		"split":
			show_split_lobby()
		_:
			if Net.active():
				show_net_lobby()
			else:
				show_menu()


## Verbindung zum Host verloren.
func _on_connection_lost() -> void:
	show_menu("Verbindung zum Host verloren.")


## Ein Mitspieler ist weg: im laufenden Rennen scheidet sein Wagen aus.
func _on_peer_disconnected(id: int) -> void:
	if current != null and current.name == "Race" and current.net_role == "host":
		current.on_peer_left(id)
