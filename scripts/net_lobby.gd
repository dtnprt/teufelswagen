extends Control
## Netzwerk-Lobby. Ohne Verbindung: Name und Adresse eingeben, hosten oder beitreten.
## Verbunden: Spielerliste, eigener Wagen und Waffe; der Host wählt Strecke, Runden, KI und startet.

signal back

const Items = preload("res://scripts/items.gd")
const TrackScript = preload("res://scripts/track.gd")
const W = preload("res://scripts/widgets.gd")
const WEAPONS := ["MG", "Schrotspritze", "Nietkanone"]

## Gemerkte Eingaben und Host-Einstellungen.
static var address := "127.0.0.1"
static var track := 0
static var laps := 3
static var ai := 1

var body: VBoxContainer
var status_l: Label
var roster_rt: RichTextLabel
var preview
var track_preview


## Baut das Grundgerüst und verbindet die Signale von Net.
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Game.make_theme()
	W.backdrop(self)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 24)
	add_child(m)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	m.add_child(root)
	root.add_child(W.heading("NETZWERKSPIEL", 40))
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	status_l = Label.new()
	status_l.add_theme_color_override("font_color", Color(1, 0.7, 0.4))
	root.add_child(status_l)
	Net.roster_changed.connect(_rebuild)
	Net.joined.connect(_rebuild)
	Net.connection_failed.connect(func(): _status("Verbindung fehlgeschlagen."))
	_rebuild()


## Statuszeile setzen.
func _status(t: String) -> void:
	status_l.text = t


## Baut je nach Zustand die Verbindungsmaske oder die Lobby neu auf.
func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in body.get_children():
		c.queue_free()
	if Net.active() and (Net.is_host() or Net.players.size() > 0):
		_build_lobby()
	else:
		_build_connect()


## Maske ohne Verbindung: Name, Adresse, Hosten/Beitreten.
func _build_connect() -> void:
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	body.add_child(cols)
	var c := W.column(cols, "VERBINDEN")
	c.add_child(_caption("Dein Name"))
	var name_e := LineEdit.new()
	name_e.text = Net.my_name
	name_e.max_length = 16
	name_e.text_changed.connect(func(t): Net.my_name = t if t != "" else "Fahrer")
	c.add_child(name_e)
	c.add_child(_caption("Adresse des Hosts (zum Beitreten)"))
	var addr_e := LineEdit.new()
	addr_e.text = address
	addr_e.text_changed.connect(func(t): address = t)
	c.add_child(addr_e)
	var hb := HBoxContainer.new()
	c.add_child(hb)
	W.button(hb, "Spiel hosten", _on_host)
	W.button(hb, "Beitreten", _on_join)
	var tip := Label.new()
	tip.text = "Port %d (UDP). Im Heimnetz die lokale Adresse des Hosts eintragen; über das Internet muss der Host den Port im Router freigeben." % Net.PORT
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 14)
	tip.add_theme_color_override("font_color", Color(0.7, 0.64, 0.55))
	c.add_child(tip)
	var f := HBoxContainer.new()
	body.add_child(f)
	W.button(f, "Zurück", func(): back.emit())


## Lobby mit Verbindung: Spielerliste, eigene Wahl, Host-Einstellungen, Start.
func _build_lobby() -> void:
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	body.add_child(cols)
	var c1 := W.column(cols, "FAHRER")
	roster_rt = RichTextLabel.new()
	roster_rt.bbcode_enabled = true
	roster_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c1.add_child(roster_rt)
	if Net.is_host():
		var ips := []
		for a in IP.get_local_addresses():
			if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
				ips.append(a)
		var l := _caption("Du hostest. Mitspieler verbinden sich mit: %s" % (", ".join(ips) if ips.size() > 0 else "deiner IP-Adresse"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c1.add_child(l)
	var c2 := W.column(cols, "DEIN WAGEN")
	preview = W.CarPreview.new()
	preview.custom_minimum_size = Vector2(0, 130)
	c2.add_child(preview)
	var ch_idx := 0
	for i in Items.CHASSIS.size():
		if Items.CHASSIS[i]["id"] == Net.my_chassis:
			ch_idx = i
	W.options(c2, Items.CHASSIS.map(func(c): return c["name"]), ch_idx, _set_chassis)
	W.options(c2, WEAPONS, maxi(0, WEAPONS.find(Net.my_weapon)), _set_weapon)
	var c3 := W.column(cols, "RENNEN")
	track_preview = W.TrackPreview.new()
	track_preview.custom_minimum_size = Vector2(0, 130)
	c3.add_child(track_preview)
	if Net.is_host():
		W.options(c3, TrackScript.TRACKS.map(func(t): return "Strecke: " + t["name"]), track, _set_track)
		W.options(c3, ["1 Runde", "2 Runden", "3 Runden", "4 Runden", "5 Runden"], laps - 1, _set_laps)
		W.options(c3, ["Keine KI-Gegner", "1 KI-Gegner", "2 KI-Gegner", "3 KI-Gegner"], ai, _set_ai)
	else:
		c3.add_child(_caption("Der Host wählt Strecke und Einstellungen und startet das Rennen."))
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 12)
	body.add_child(f)
	W.button(f, "Verlassen", func(): back.emit())
	if Net.is_host():
		var go := W.button(f, "RENNEN STARTEN", func(): Net.start_race(track, laps, ai))
		go.add_theme_font_override("font", Game.title_font())
		go.add_theme_font_size_override("font_size", 24)
	_refresh()


## Aktualisiert Spielerliste und Vorschauen.
func _refresh() -> void:
	if roster_rt == null or not is_instance_valid(roster_rt):
		return
	var t := ""
	var ids := Net.players.keys()
	ids.sort()
	var i := 0
	for id in ids:
		var p: Dictionary = Net.players[id]
		var col: Color = Net.COLORS[i % Net.COLORS.size()]
		var who := " (Host)" if id == 1 else ""
		if id == multiplayer.get_unique_id():
			who += " – du"
		t += "[color=#%s]■[/color] %s%s\n   [color=#a89880]%s · %s[/color]\n" % [col.to_html(false), p["name"], who,
			Items.find_chassis(p["chassis"])["name"], p["weapon"]]
		i += 1
	roster_rt.text = t
	var ch := Items.find_chassis(Net.my_chassis)
	preview.opts = {"color": Color(0.86, 0.45, 0.12), "size": ch["size"], "kind": ch["id"],
		"weapon": Items.find_base("Waffe", Net.my_weapon)["weapon"]}
	preview.queue_redraw()
	track_preview.set_track(track)


## Kleine graue Beschriftung.
func _caption(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.7, 0.64, 0.55))
	return l


## Server starten.
func _on_host() -> void:
	var err := Net.host()
	if err != OK:
		_status("Hosten fehlgeschlagen (Fehler %d) – ist der Port %d schon belegt?" % [err, Net.PORT])
		return
	_status("Lobby offen.")
	_rebuild()


## Mit Host verbinden.
func _on_join() -> void:
	var err := Net.join(address.strip_edges())
	if err != OK:
		_status("Beitreten fehlgeschlagen (Fehler %d)." % err)
		return
	_status("Verbinde mit %s …" % address)


## Eigenen Wagen gewählt.
func _set_chassis(i: int) -> void:
	Net.my_chassis = Items.CHASSIS[i]["id"]
	Net.update_me()
	_refresh()


## Eigene Waffe gewählt.
func _set_weapon(i: int) -> void:
	Net.my_weapon = WEAPONS[i]
	Net.update_me()
	_refresh()


## Host: Strecke gewählt.
func _set_track(i: int) -> void:
	track = i
	_refresh()


## Host: Rundenzahl gewählt.
func _set_laps(i: int) -> void:
	laps = i + 1


## Host: Anzahl KI-Gegner gewählt.
func _set_ai(i: int) -> void:
	ai = i
