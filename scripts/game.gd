extends Node
## Autoload "Game": Kampagnen-Spielstand (Geld, Inventar, Ausrüstung, Liga), Speichern/Laden,
## Eingabebelegung für Solo, Spieler 1/2 und Gamepads sowie das gemeinsame UI-Theme.

const Items = preload("res://scripts/items.gd")
const Campaign = preload("res://scripts/campaign.gd")
## Speicherort des Kampagnenstands (Testwerkzeuge leiten ihn um).
var save_path := "user://teufelswagen_save.json"

## Geld des Spielers.
var money := 0
## Anzahl gefahrener Kampagnenrennen (nur Statistik).
var race_count := 0
## Kofferraum: Liste von Item-Dictionaries.
var inventory: Array = []
## Ausrüstung: Slot → Item oder null.
var equipped: Dictionary = {}
## Angebot des Schwarzmarkts (Items mit zusätzlichem "price").
var shop: Array = []
## Aktuell gefahrener Wagentyp.
var chassis := "rostlaube"
## Gekaufte Wagentypen.
var owned_chassis: Array = ["rostlaube"]
## Zusammenfassung des letzten Rennens für die Werkstatt.
var last_result_text := ""
## Aktuelle Liga (Index in Campaign.LEAGUES).
var league := 0
## Nächstes Rennen innerhalb der Liga (0-basiert).
var league_race := 0
## Ligatabelle: Fahrername → Punkte.
var points: Dictionary = {}
## Das Finale gegen den Gehörnten steht an.
var final_stage := false
## Kampagne gewonnen.
var campaign_won := false
## Nachricht, die die Werkstatt beim nächsten Öffnen einmal anzeigt (Liga-Intro, Aufstieg …).
var message := ""


## Initialisiert Zufall, Tastenbelegung und einen neuen Spielstand.
func _ready() -> void:
	randomize()
	_setup_input()
	new_game()


## Setzt alles auf den Anfang: $250, Grundausrüstung (MG, V6, Pneus, Blechplatten), Rostlaube, Schrottliga.
func new_game() -> void:
	money = 250
	race_count = 0
	inventory = []
	equipped = {}
	last_result_text = ""
	chassis = "rostlaube"
	owned_chassis = ["rostlaube"]
	league = 0
	league_race = 0
	points = Campaign.fresh_points(0)
	final_stage = false
	campaign_won = false
	message = Campaign.LEAGUES[0]["intro"]
	for s in Items.SLOTS:
		equipped[s] = null
	equipped["Waffe"] = Items.make_item("Waffe", Items.find_base("Waffe", "MG"), 0, 1)
	equipped["Motor"] = Items.make_item("Motor", Items.find_base("Motor", "V6"), 0, 1)
	equipped["Reifen"] = Items.make_item("Reifen", Items.find_base("Reifen", "Pneus"), 0, 1)
	equipped["Panzerung"] = Items.make_item("Panzerung", Items.find_base("Panzerung", "Blechplatten"), 0, 1)
	inventory.append(Items.roll_item(1, 0.0, 1, "Heck"))
	refresh_shop()


## Aktuelle Gegner- und Beutestufe: Grundstufe der Liga plus Rennnummer (im Finale fest).
func level() -> int:
	if final_stage:
		return Campaign.FINAL["level"]
	return int(Campaign.LEAGUES[league]["level"]) + league_race


## Berechnete Werte des Spielerwagens (Chassis + Ausrüstung).
func player_stats() -> Dictionary:
	return Items.compute_stats(equipped, chassis)


## Füllt den Schwarzmarkt neu: 4 mindestens magische Teile, Preis = dreifacher Schrottwert.
func refresh_shop() -> void:
	shop = []
	for i in 4:
		var it := Items.roll_item(level() + 1, 0.0, 1)
		it["price"] = it["value"] * 3
		shop.append(it)


# --- Kampagne ---

## Strecke des nächsten Kampagnenrennens.
func next_track() -> int:
	if final_stage:
		return Campaign.FINAL["track"]
	return Campaign.LEAGUES[league]["tracks"][league_race]


## Titel des nächsten Rennens für die Anzeige.
func next_race_title() -> String:
	if final_stage:
		return Campaign.FINAL["name"]
	var lg: Dictionary = Campaign.LEAGUES[league]
	return "%s · Rennen %d/%d" % [lg["name"], league_race + 1, lg["tracks"].size()]


## Rennkonfiguration für das nächste Kampagnenrennen: drei Ligagegner (im letzten Ligarennen
## mit Boss) bzw. im Finale nur der Gehörnte, dazu der Spieler.
func campaign_race_cfg() -> Dictionary:
	var lv := level()
	var entrants := []
	if final_stage:
		entrants.append(Campaign.ai_entrant(Campaign.FINAL["boss"], lv, Campaign.FINAL["diff"], true))
	else:
		var lg: Dictionary = Campaign.LEAGUES[league]
		var pool: Array = lg["rivals"].duplicate()
		pool.shuffle()
		var names := pool.slice(0, 3)
		if league_race == lg["tracks"].size() - 1 or randf() < 0.35:
			names[0] = lg["boss"]
		for n in names:
			entrants.append(Campaign.ai_entrant(n, lv, lg["diff"], n == lg["boss"]))
	entrants.append({"name": "Du", "color": Color(0.86, 0.45, 0.12), "chassis": chassis, "kind": "human",
		"equip": equipped, "input": "", "peer": 1})
	return {"mode": "campaign", "track": next_track(), "laps": 3, "level": lv, "entrants": entrants}


## Bucht ein Kampagnenrennen: Punkte, Liga-Fortschritt, Aufstieg oder Wiederholung, Finale.
## `order`: Fahrernamen in Zielreihenfolge. Gibt eine kurze Zusammenfassung zurück.
func apply_campaign_result(order: Array, player_finished: bool) -> String:
	race_count += 1
	var place := order.find(Campaign.PLAYER) + 1
	if final_stage:
		if place == 1 and player_finished:
			campaign_won = true
			final_stage = false
			league = Campaign.LEAGUES.size() - 1
			league_race = 0
			points = Campaign.fresh_points(league)
			message = Campaign.WIN_TEXT
			return "Der Gehörnte ist besiegt!"
		message = Campaign.FINAL_LOSS_TEXT
		return "Der Gehörnte war schneller."
	for i in order.size():
		if i < Campaign.POINTS.size() and points.has(order[i]):
			points[order[i]] = int(points[order[i]]) + Campaign.POINTS[i]
	league_race += 1
	var lg: Dictionary = Campaign.LEAGUES[league]
	if league_race < lg["tracks"].size():
		return ""
	var rank := 1
	for row in Campaign.table(points):
		if row[0] == Campaign.PLAYER:
			break
		rank += 1
	league_race = 0
	if rank <= Campaign.PROMOTE:
		if league == Campaign.LEAGUES.size() - 1:
			if campaign_won:
				points = Campaign.fresh_points(league)
				message = "Wieder Meister der Höllenliga. Die Wüste gehört dir."
				return "Liga gewonnen."
			final_stage = true
			message = Campaign.FINAL["intro"]
			return "Höllenliga gemeistert – das Finale wartet!"
		league += 1
		points = Campaign.fresh_points(league)
		message = Campaign.LEAGUES[league]["intro"]
		return "Aufstieg in die %s!" % Campaign.LEAGUES[league]["name"]
	points = Campaign.fresh_points(league)
	message = "Platz %d in der %s – das reicht nicht. Die Saison beginnt von vorn." % [rank, lg["name"]]
	return "Kein Aufstieg."


# --- Speichern / Laden ---

## Gibt es einen gespeicherten Kampagnenstand?
func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Speichert den Kampagnenstand als JSON nach user://.
func save_game() -> void:
	var data := {
		"version": 1, "money": money, "race_count": race_count, "inventory": inventory,
		"equipped": equipped, "shop": shop, "chassis": chassis, "owned_chassis": owned_chassis,
		"last_result_text": last_result_text, "league": league, "league_race": league_race,
		"points": points, "final_stage": final_stage, "campaign_won": campaign_won, "message": message,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))


## Lädt den Kampagnenstand. Gibt false zurück, wenn nichts Lesbares gespeichert ist.
func load_game() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	money = int(data.get("money", 250))
	race_count = int(data.get("race_count", 0))
	inventory = data.get("inventory", []).map(_fix_item)
	equipped = {}
	var eq: Dictionary = data.get("equipped", {})
	for s in Items.SLOTS:
		equipped[s] = _fix_item(eq[s]) if eq.get(s) != null else null
	shop = data.get("shop", []).map(_fix_item)
	chassis = data.get("chassis", "rostlaube")
	owned_chassis = data.get("owned_chassis", ["rostlaube"])
	last_result_text = data.get("last_result_text", "")
	league = int(data.get("league", 0))
	league_race = int(data.get("league_race", 0))
	points = {}
	for k in data.get("points", {}):
		points[k] = int(data["points"][k])
	if points.is_empty():
		points = Campaign.fresh_points(league)
	final_stage = bool(data.get("final_stage", false))
	campaign_won = bool(data.get("campaign_won", false))
	message = data.get("message", "")
	return true


## JSON kennt nur Gleitkommazahlen: ganzzahlige Item-Felder zurückwandeln.
func _fix_item(it) -> Dictionary:
	var d: Dictionary = it
	for k in ["rarity", "level", "value", "price"]:
		if d.has(k):
			d[k] = int(d[k])
	return d


## Standard-Ausrüstung für Splitscreen und Netzwerk: gleiche Chancen, nur die Waffe ist frei wählbar.
func arena_loadout(weapon_base: String) -> Dictionary:
	var e := {}
	for s in Items.SLOTS:
		e[s] = null
	e["Waffe"] = Items.make_item("Waffe", Items.find_base("Waffe", weapon_base), 0, 3)
	e["Motor"] = Items.make_item("Motor", Items.find_base("Motor", "V8-Brüllblock"), 0, 3)
	e["Reifen"] = Items.make_item("Reifen", Items.find_base("Reifen", "Stollenreifen"), 0, 3)
	e["Panzerung"] = Items.make_item("Panzerung", Items.find_base("Panzerung", "Blechplatten"), 0, 3)
	e["Heck"] = Items.make_item("Heck", Items.find_base("Heck", "Minenwerfer"), 0, 3)
	return e


# --- Eingabe ---

## Aktionsnamen: Solo ohne Präfix ("gas" …), Splitscreen mit "p1_" und "p2_".
const ACTIONS := ["gas", "brake", "left", "right", "fire", "mine", "nitro"]


## Legt die Eingabeaktionen an. Solo: WASD und Pfeile; Spieler 1: WASD; Spieler 2: Pfeile.
## Gamepads: Solo jedes Gerät, Spieler 1 Gerät 0, Spieler 2 Gerät 1.
func _setup_input() -> void:
	_keys("gas", [KEY_W, KEY_UP])
	_keys("brake", [KEY_S, KEY_DOWN])
	_keys("left", [KEY_A, KEY_LEFT])
	_keys("right", [KEY_D, KEY_RIGHT])
	_keys("fire", [KEY_SPACE])
	_keys("mine", [KEY_E, KEY_CTRL])
	_keys("nitro", [KEY_SHIFT])
	_keys("pause", [KEY_ESCAPE])
	_pad("", -1)
	_keys("p1_gas", [KEY_W])
	_keys("p1_brake", [KEY_S])
	_keys("p1_left", [KEY_A])
	_keys("p1_right", [KEY_D])
	_keys("p1_fire", [KEY_SPACE])
	_keys("p1_mine", [KEY_E])
	_keys("p1_nitro", [KEY_SHIFT], KEY_LOCATION_LEFT)
	_pad("p1_", 0)
	_keys("p2_gas", [KEY_UP])
	_keys("p2_brake", [KEY_DOWN])
	_keys("p2_left", [KEY_LEFT])
	_keys("p2_right", [KEY_RIGHT])
	_keys("p2_fire", [KEY_CTRL], KEY_LOCATION_RIGHT)
	_keys("p2_mine", [KEY_SHIFT], KEY_LOCATION_RIGHT)
	_keys("p2_nitro", [KEY_ENTER, KEY_KP_0])
	_pad("p2_", 1)


## Fügt einer Aktion Tasten hinzu (optional nur linke/rechte Variante) und legt sie bei Bedarf an.
func _keys(action: String, keys: Array, location: int = KEY_LOCATION_UNSPECIFIED) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.location = location
		InputMap.action_add_event(action, ev)


## Gamepad-Belegung: rechter Trigger Gas, linker Trigger Bremse, linker Stick/Steuerkreuz lenken,
## A schießen, B Mine, X oder rechte Schultertaste Nitro.
func _pad(prefix: String, device: int) -> void:
	var motions := [["gas", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["brake", JOY_AXIS_TRIGGER_LEFT, 1.0],
		["left", JOY_AXIS_LEFT_X, -1.0], ["right", JOY_AXIS_LEFT_X, 1.0]]
	for m in motions:
		var ev := InputEventJoypadMotion.new()
		ev.device = device
		ev.axis = m[1]
		ev.axis_value = m[2]
		InputMap.action_add_event(prefix + m[0], ev)
	var buttons := [["fire", JOY_BUTTON_A], ["mine", JOY_BUTTON_B], ["nitro", JOY_BUTTON_X],
		["nitro", JOY_BUTTON_RIGHT_SHOULDER], ["left", JOY_BUTTON_DPAD_LEFT], ["right", JOY_BUTTON_DPAD_RIGHT]]
	for b in buttons:
		var ev := InputEventJoypadButton.new()
		ev.device = device
		ev.button_index = b[1]
		InputMap.action_add_event(prefix + b[0], ev)
	if prefix == "":
		var ev := InputEventJoypadButton.new()
		ev.device = -1
		ev.button_index = JOY_BUTTON_START
		InputMap.action_add_event("pause", ev)


# --- UI-Look: Rost, Blech und Staub ---

var _title_font: Font


## Kräftige Titelschrift: nimmt die erste installierte aus einer Liste fetter Schriften.
func title_font() -> Font:
	if _title_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Impact", "Anton", "Bebas Neue", "Oswald", "DejaVu Sans Condensed", "Liberation Sans Narrow", "sans-serif"])
		f.font_weight = 800
		_title_font = f
	return _title_font


## Hilfsfunktion: flache StyleBox mit Hintergrund, Rahmen und Innenabstand.
func _box(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(8)
	return sb


## Gemeinsames UI-Theme in Rost-, Blech- und Staubfarben für Werkstatt und HUD.
func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 16
	var txt := Color(0.94, 0.85, 0.7)
	th.set_stylebox("panel", "PanelContainer", _box(Color(0.16, 0.11, 0.08, 0.92), Color(0.45, 0.25, 0.1)))
	th.set_stylebox("normal", "Button", _box(Color(0.27, 0.16, 0.09), Color(0.6, 0.32, 0.12)))
	th.set_stylebox("hover", "Button", _box(Color(0.38, 0.22, 0.1), Color(0.95, 0.55, 0.15)))
	th.set_stylebox("pressed", "Button", _box(Color(0.5, 0.26, 0.08), Color(1.0, 0.65, 0.2)))
	th.set_stylebox("disabled", "Button", _box(Color(0.18, 0.14, 0.12), Color(0.3, 0.24, 0.2)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", txt)
	th.set_color("font_hover_color", "Button", Color(1, 0.95, 0.85))
	th.set_color("font_pressed_color", "Button", Color(1, 0.95, 0.85))
	th.set_color("font_disabled_color", "Button", Color(0.5, 0.45, 0.4))
	th.set_color("font_color", "Label", txt)
	th.set_stylebox("panel", "ItemList", _box(Color(0.1, 0.07, 0.05), Color(0.35, 0.2, 0.1)))
	th.set_stylebox("selected", "ItemList", _box(Color(0.4, 0.22, 0.08), Color(0.9, 0.5, 0.15), 1))
	th.set_stylebox("selected_focus", "ItemList", _box(Color(0.4, 0.22, 0.08), Color(0.9, 0.5, 0.15), 1))
	th.set_stylebox("hovered", "ItemList", _box(Color(0.22, 0.14, 0.08), Color(0.4, 0.25, 0.12), 1))
	th.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	th.set_color("font_color", "ItemList", txt)
	th.set_constant("v_separation", "ItemList", 6)
	th.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	th.set_color("default_color", "RichTextLabel", txt)
	th.set_stylebox("background", "ProgressBar", _box(Color(0.08, 0.06, 0.05), Color(0.3, 0.2, 0.12), 1))
	th.set_stylebox("fill", "ProgressBar", _box(Color(0.8, 0.3, 0.1), Color(0, 0, 0, 0), 0))
	th.set_color("font_color", "ProgressBar", Color(1, 1, 1, 0))
	return th
