extends SceneTree
## Rauchtest: spielt Kampagnenrennen mit Autopilot (über Liga-Grenzen hinweg, wechselnde Chassis)
## und danach ein Splitscreen-Rennen mit zwei Autopilot-Spielern. Gibt Ergebnisse aus.
## Aufruf:  godot --headless --path . --fixed-fps 60 --script res://tools/smoke_test.gd [-- RENNEN]
var main
var game
var frame := 0
var race
var races_done := 0
var campaign_races := 6
var split_done := false
const CHASSIS := ["rostlaube", "buggy", "pickup", "hearse", "truck"]


func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			campaign_races = int(a)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d):
	frame += 1
	if game == null:
		game = root.get_node("Game")
		game.save_path = "user://test_save.json"
		game.new_game()
		game.message = ""
		main.show_garage()
		return false
	if race == null or not is_instance_valid(race):
		race = null
		if frame % 30 != 0:
			return false
		if races_done < campaign_races:
			if not main.current.has_signal("start_race"):
				return false
			# Etwas Ausrüstung kaufen, damit es vorangeht
			game.money += 1500
			game.chassis = CHASSIS[races_done % CHASSIS.size()]
			print("== Kampagne: ", game.next_race_title(), " (", game.chassis, ")")
			main.current._on_go()
		elif not split_done:
			split_done = true
			print("== Splitscreen")
			main.show_split_lobby()
			main.current._go()
		else:
			print("inventory=", game.inventory.size(), " money=", game.money, " liga=", game.league, " finale=", game.final_stage)
			print("OK")
			quit()
			return false
		race = main.current
		assert(race.name == "Race")
		for c in race.local_cars:
			c.autopilot = true
		print("   Strecke ", race.track.track_name, ", ", race.cars.size(), " Wagen, ", race.views.size(), " Ansicht(en)")
		return false
	if frame % 1800 == 0:
		var s = ""
		for c in race.cars: s += "%s L%d hp%d%s | " % [c.driver_name, c.lap, c.hp, " TOT" if c.dead else ""]
		print("   t=%.0f " % race.race_time, s)
	if race.ended and race.views[0]["hud"].results_panel != null:
		print("   Ergebnis: ", race.views[0]["hud"].results_panel.get_child(0).get_child(0).text)
		if race.mode == "campaign":
			races_done += 1
			print("   Tabelle: ", game.points)
		race.leave()
		race = null
	if frame > 60 * 60 * 25:
		print("TIMEOUT")
		quit()
	return false
