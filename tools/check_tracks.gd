extends SceneTree
## Prüft alle Strecken: kleinster Kurvenradius (soll >= 150 px) und kleinster Abstand
## nicht benachbarter Streckenteile (soll >= 330 px). Gibt enge Stellen mit Koordinaten aus.
## Aufruf:  godot --headless --path . --script res://tools/check_tracks.gd

const MIN_RADIUS := 150.0
const MIN_GAP := 330.0


## Berechnet für jede Strecke Radius und Abstand und beendet sich mit Fehlercode, wenn eine Grenze verletzt ist.
func _init() -> void:
	var T = load("res://scripts/track.gd")
	var ok := true
	for idx in T.TRACKS.size():
		var t = T.new()
		t.compute(idx)
		var p: PackedVector2Array = t.path
		var n := p.size()
		var min_r := INF
		for i in n:
			var a := p[(i - 1 + n) % n]
			var b := p[i]
			var c := p[(i + 1) % n]
			var ang := absf(wrapf((c - b).angle() - (b - a).angle(), -PI, PI))
			if ang > 0.0001:
				var r: float = T.SPACING / ang
				if r < MIN_RADIUS:
					print("  eng bei ", b, " r=", int(r))
				min_r = minf(min_r, r)
		var min_d := INF
		for i in n:
			for j in n:
				var k := absi(i - j)
				k = mini(k, n - k)
				if k > 12:
					min_d = minf(min_d, p[i].distance_to(p[j]))
		var good := min_r >= MIN_RADIUS and min_d >= MIN_GAP
		ok = ok and good
		print("%-14s Punkte=%d  Radius=%d  Abstand=%d  %s" % [t.track_name, n, int(min_r), int(min_d), "OK" if good else "FEHLER"])
		t.free()
	quit(0 if ok else 1)
