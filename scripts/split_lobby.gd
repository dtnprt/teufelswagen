extends Control
## Splitscreen-Lobby: Wagen und Waffe für Spieler 1 und 2, Strecke, Runden und KI-Gegner.

signal start(cfg: Dictionary)
signal back

const Items = preload("res://scripts/items.gd")
const TrackScript = preload("res://scripts/track.gd")
const W = preload("res://scripts/widgets.gd")
const WEAPONS := ["MG", "Schrotspritze", "Nietkanone"]
const COLORS := [Color(0.86, 0.45, 0.12), Color(0.2, 0.55, 0.85)]

## Gemerkte Auswahl über mehrere Runden: je Spieler [Chassis-Index, Waffen-Index].
static var picks := [[0, 0], [1, 1]]
static var track := 0
static var laps := 3
static var ai := 2

var previews: Array = []
var track_preview


## Baut zwei Spielerspalten und die Renneinstellungen.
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
	root.add_theme_constant_override("separation", 14)
	m.add_child(root)
	root.add_child(W.heading("SPLITSCREEN – ZWEI SPIELER", 40))
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root.add_child(cols)
	var controls := ["Tastatur: WASD · Leertaste schießen · E Mine · linke Shift Nitro\nGamepad 1: RT/LT, Stick, A/B/X",
		"Tastatur: Pfeile · rechte Strg schießen · rechte Shift Mine · Enter Nitro\nGamepad 2: RT/LT, Stick, A/B/X"]
	var names: Array = Items.CHASSIS.map(func(c): return c["name"])
	for pl in 2:
		var c := W.column(cols, "SPIELER %d" % (pl + 1))
		var pv = W.CarPreview.new()
		pv.custom_minimum_size = Vector2(0, 130)
		c.add_child(pv)
		previews.append(pv)
		W.options(c, names, picks[pl][0], _pick.bind(pl, 0))
		W.options(c, WEAPONS, picks[pl][1], _pick.bind(pl, 1))
		var l := Label.new()
		l.text = controls[pl]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color(0.7, 0.64, 0.55))
		c.add_child(l)
	var c3 := W.column(cols, "RENNEN", 1.1)
	track_preview = W.TrackPreview.new()
	track_preview.custom_minimum_size = Vector2(0, 130)
	c3.add_child(track_preview)
	W.options(c3, TrackScript.TRACKS.map(func(t): return "Strecke: " + t["name"]), track, _set_track)
	W.options(c3, ["1 Runde", "2 Runden", "3 Runden", "4 Runden", "5 Runden"], laps - 1, _set_laps)
	W.options(c3, ["Keine KI-Gegner", "1 KI-Gegner", "2 KI-Gegner"], ai, _set_ai)
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 12)
	root.add_child(f)
	W.button(f, "Zurück", func(): back.emit())
	var go := W.button(f, "LOS!", _go)
	go.add_theme_font_override("font", Game.title_font())
	go.add_theme_font_size_override("font_size", 26)
	_update()
	go.grab_focus()


## Auswahl Wagen (what = 0) oder Waffe (what = 1) für Spieler `pl`. bind() hängt pl und what hinten an.
func _pick(i: int, pl: int, what: int) -> void:
	picks[pl][what] = i
	_update()


## Strecke gewählt.
func _set_track(i: int) -> void:
	track = i
	_update()


## Rundenzahl gewählt.
func _set_laps(i: int) -> void:
	laps = i + 1


## Anzahl KI-Gegner gewählt.
func _set_ai(i: int) -> void:
	ai = i


## Aktualisiert die Vorschauen.
func _update() -> void:
	for pl in 2:
		var ch: Dictionary = Items.CHASSIS[picks[pl][0]]
		var wb: Dictionary = Items.find_base("Waffe", WEAPONS[picks[pl][1]])
		previews[pl].opts = {"color": COLORS[pl], "size": ch["size"], "kind": ch["id"], "weapon": wb["weapon"]}
		previews[pl].queue_redraw()
	track_preview.set_track(track)


## Baut die Rennkonfiguration (KI vorne, Spieler hinten) und startet.
func _go() -> void:
	var entrants: Array = Net.arena_ai(ai)
	for pl in 2:
		entrants.append({"name": "Spieler %d" % (pl + 1), "color": COLORS[pl], "chassis": Items.CHASSIS[picks[pl][0]]["id"],
			"kind": "human", "input": "p%d_" % (pl + 1), "peer": 0, "equip": Game.arena_loadout(WEAPONS[picks[pl][1]])})
	start.emit({"mode": "split", "track": track, "laps": laps, "level": 3, "entrants": entrants})
