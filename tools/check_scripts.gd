extends SceneTree
## Kompiliert alle Skripte in scripts/ und tools/ (nach dem Laden der Autoloads) und meldet Fehler.
## Aufruf:  godot --headless --path . --script res://tools/check_scripts.gd
var done := false
func _process(_d):
	if done:
		return true
	done = true
	for dir in ["res://scripts", "res://tools"]:
		var d := DirAccess.open(dir)
		for f in d.get_files():
			if f.ends_with(".gd"):
				var s = load(dir + "/" + f)
				if s == null or not s.can_instantiate():
					print("FEHLER ", f)
	print("FERTIG")
	return true
