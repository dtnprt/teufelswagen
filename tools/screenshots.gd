extends SceneTree
## Erzeugt Werbe-Screenshots aus dem echten Spiel nach docs/screenshots/.
## Aufruf (mit Fenster, nicht headless):  godot --path . --fixed-fps 60 --script res://tools/screenshots.gd

const Items = preload("res://scripts/items.gd")
const OUT := "res://docs/screenshots/"

## [Dateiname, Streckenindex, Chassis, Sekunden nach Start, Extra-Aktion]
const SHOTS := [
	["rennen_staubschuessel", 0, "rostlaube", 9.0, ""],
	["rennen_rote_schlucht", 4, "buggy", 14.0, "explosion"],
	["rennen_oelfeld", 6, "truck", 11.0, "loot"],
	["rennen_salzpfanne", 3, "hearse", 7.0, ""],
	["rennen_schrottplatz", 5, "pickup", 12.0, "explosion"],
]

var main
var game
var frame := 0
var idx := -2
var race
var t0 := 0
var did_extra := false


## Lädt das Hauptmenü und setzt einen festen Seed. Gespeichert wird in eine Testdatei,
## damit der echte Spielstand unangetastet bleibt.
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	game = root.get_node("Game")
	game.save_path = "user://test_save.json"
	seed(7)


## Speichert das aktuelle Bild auf 1280×720 skaliert.
func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	if img.get_width() != 1280:
		img.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("Screenshot: ", name)


## Ablauf: Hauptmenü, Werkstatt mit Beispielbeute und Ligatabelle, dann je Eintrag in SHOTS ein
## Kampagnenrennen mit Autopilot, optionaler Explosion oder Beute und Aufnahme; danach der
## Ergebnisbildschirm und ein Splitscreen-Rennen.
func _process(_d: float) -> bool:
	frame += 1
	if idx == -2:
		if frame == 10:
			_shot("hauptmenue")
			idx = -1
			frame = 0
		return false
	if idx == -1:
		if frame == 2:
			# Werkstatt mitten in der Blechliga, mit etwas Beute im Kofferraum
			game.new_game()
			game.message = ""
			game.league = 1
			game.league_race = 2
			game.points = {"Du": 13, "Witwe Krähe": 16, "Brandstifter Bruno": 10, "Asche-Anni": 7, "Mama Benzin": 3, "Kettenhund": 1}
			game.money = 1840
			game.owned_chassis = ["rostlaube", "buggy", "pickup"]
			for i in 7:
				game.inventory.append(Items.roll_item(5, 150.0))
			game.inventory.append(Items.make_unique(Items.UNIQUES[0], 5))
			main.show_garage()
		if frame == 12:
			main.current._on_inv_sel(game.inventory.size() - 1)
		if frame == 22:
			_shot("werkstatt")
			game.league = 0
			game.league_race = 0
			idx = 0
			frame = 0
		return false
	if idx == SHOTS.size():
		# Splitscreen
		if race == null:
			if frame < 5:
				return false
			main.show_split_lobby()
			main.current._go()
			race = main.current
			for c in race.local_cars:
				c.autopilot = true
				c.max_hp = 1000.0
				c.hp = 1000.0
			t0 = frame
			return false
		if float(frame - t0) / 60.0 >= 10.0:
			_shot("splitscreen")
			quit()
		return false
	var s: Array = SHOTS[idx]
	if race == null:
		if frame < 5:
			return false
		game.chassis = s[2]
		var cfg: Dictionary = game.campaign_race_cfg()
		cfg["track"] = s[1]
		main._start_race(cfg)
		race = main.current
		race.player.autopilot = true
		# Für die Aufnahmen soll der Spieler nicht vorher ausscheiden
		race.player.max_hp = 1000.0
		race.player.hp = 1000.0
		t0 = frame
		did_extra = false
		return false
	var t := float(frame - t0) / 60.0
	var p = race.player
	if not did_extra and t > s[3] - 0.35:
		did_extra = true
		var fwd := Vector2.RIGHT.rotated(p.rotation)
		match s[4]:
			"explosion":
				race.explosion(p.global_position + fwd * 260.0 + Vector2(0, 40), 95.0, 0.0, null, false, null)
			"loot":
				race._add_pickup("loot", p.global_position + fwd * 520.0, Items.make_unique(Items.UNIQUES[3], 5))
				race._add_pickup("loot", p.global_position + fwd * 600.0 + Vector2(0, 50), Items.roll_item(5, 0.0, 2))
				race._add_pickup("loot", p.global_position + fwd * 470.0 - Vector2(0, 55), Items.roll_item(5, 0.0, 1))
	if t >= s[3] and race.get_meta("shot", false) == false:
		race.set_meta("shot", true)
		_shot(s[0])
		if idx == SHOTS.size() - 1:
			# Für das Ergebnisbild: Spieler als Sieger mit etwas Kopfgeld und Beute im Ziel
			p.finished = true
			race.finish_order.push_front(p)
			p.kills = 2
			race.earnings = 260
			race.loot_got.append(Items.make_unique(Items.UNIQUES[1], 5))
			race.loot_got.append(Items.roll_item(5, 0.0, 2))
			race.loot_got.append(Items.roll_item(5, 0.0, 1))
			race._end_race()
		else:
			race.leave()
			race = null
			idx += 1
			frame = 0
			return false
	if race.ended and race.views[0]["hud"].results_panel != null and t > s[3] + 0.3:
		if idx == SHOTS.size() - 1:
			_shot("ergebnis")
		race = null
		idx += 1
		frame = 0
	return false
