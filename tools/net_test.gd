extends SceneTree
## Netzwerktest mit zwei Instanzen auf diesem Rechner. Beide Wagen fahren per Autopilot.
## Aufruf (zwei Terminals):
##   godot --headless --path . --max-fps 60 --script res://tools/net_test.gd -- host
##   godot --headless --path . --max-fps 60 --script res://tools/net_test.gd -- client
var main
var net
var role := "host"
var frame := 0
var started := false
var race
var done_at := 0


func _initialize():
	for a in OS.get_cmdline_user_args():
		role = a
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d):
	frame += 1
	if frame == 5:
		net = root.get_node("Net")
		net.my_name = role.capitalize()
		net.my_chassis = "buggy" if role == "host" else "truck"
		print(role, ": ", "host()=" if role == "host" else "join()=", net.host() if role == "host" else net.join("127.0.0.1"))
		main.show_net_lobby()
	if frame > 5 and role == "host" and not started and net.players.size() >= 2:
		started = true
		print("host: Spieler ", net.players.values().map(func(p): return p["name"]), " – starte")
		net.start_race(2, 2, 1)
	if race == null and done_at == 0 and main.current != null and main.current.name == "Race":
		race = main.current
		for c in race.local_cars:
			c.autopilot = true
		print(role, ": Rennen gebaut, ", race.cars.size(), " Wagen, lokal: ", race.local_cars.map(func(c): return c.driver_name))
	if race != null and is_instance_valid(race) and done_at == 0:
		if frame % 600 == 0:
			var s := ""
			for c in race.cars:
				s += "%s L%d hp%d (%d,%d)%s | " % [c.driver_name, c.lap, c.hp, c.position.x, c.position.y, " TOT" if c.dead else ""]
			print(role, " t=%.1f " % race.race_time, s, " objs=", race.net_objects.size())
		if race.ended and race.views[0]["hud"].results_panel != null and frame % 60 == 0:
			print(role, ": ERGEBNIS ", race.views[0]["hud"].results_panel.get_child(0).get_child(0).text)
			print(role, ": OK")
			race = null
			done_at = Time.get_ticks_msec()
	if done_at > 0 and Time.get_ticks_msec() - done_at > 4000:
		quit()
	if Time.get_ticks_msec() > 200000:
		print(role, ": TIMEOUT")
		quit()
	return false
