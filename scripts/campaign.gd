extends RefCounted
## Kampagne „Höllenmeisterschaft“: vier Ligen mit je vier Rennen, Punktewertung, Aufstieg
## und ein Finale gegen den Gehörnten. Nur Daten und reine Funktionen; der Zustand liegt in Game.

const Items = preload("res://scripts/items.gd")

## Punkte für Platz 1 bis 4.
const POINTS := [10, 6, 3, 1]
## Preisgeld für Platz 1 bis 4 (wird mit dem Liga-Faktor multipliziert).
const PRIZES := [700, 400, 200, 50]
## So viele Plätze in der Ligatabelle steigen auf.
const PROMOTE := 2

## Alle Fahrer der Kampagne mit Lackfarbe und Lieblingswagen.
const DRIVERS := {
	"Rostzahn": {"color": Color(0.62, 0.22, 0.13), "chassis": "rostlaube"},
	"Sandgeier": {"color": Color(0.76, 0.62, 0.28), "chassis": "buggy"},
	"Dieselhexe": {"color": Color(0.36, 0.5, 0.26), "chassis": "pickup"},
	"Knochenkarl": {"color": Color(0.9, 0.9, 0.85), "chassis": "truck"},
	"Mama Benzin": {"color": Color(0.56, 0.18, 0.45), "chassis": "pickup"},
	"Witwe Krähe": {"color": Color(0.24, 0.24, 0.3), "chassis": "hearse"},
	"Brandstifter Bruno": {"color": Color(0.9, 0.35, 0.1), "chassis": "buggy"},
	"Asche-Anni": {"color": Color(0.55, 0.55, 0.55), "chassis": "buggy"},
	"Kettenhund": {"color": Color(0.4, 0.4, 0.44), "chassis": "truck"},
	"Der Kaplan": {"color": Color(0.86, 0.79, 0.58), "chassis": "hearse"},
	"Schwester Schrapnell": {"color": Color(0.7, 0.72, 0.55), "chassis": "rostlaube"},
	"Der Ölbaron": {"color": Color(0.16, 0.13, 0.11), "chassis": "hearse"},
	"Der Gehörnte": {"color": Color(0.6, 0.04, 0.04), "chassis": "truck"},
}

## Ligen von unten nach oben. "boss" fährt immer im letzten Rennen mit und ist stärker.
const LEAGUES := [
	{"name": "Schrottliga", "level": 1, "prize": 1.0, "diff": 0.88, "tracks": [0, 1, 3, 2],
		"boss": "Rostzahn", "rivals": ["Sandgeier", "Dieselhexe", "Knochenkarl", "Mama Benzin"],
		"intro": "Willkommen in der Schrottliga, Frischfleisch. Hier fährt, wer nichts mehr zu verlieren hat. Rostzahn hält sich für den König dieses Haufens – zeig ihm, dass Könige auch rosten."},
	{"name": "Blechliga", "level": 4, "prize": 1.8, "diff": 0.95, "tracks": [4, 5, 0, 6],
		"boss": "Witwe Krähe", "rivals": ["Brandstifter Bruno", "Asche-Anni", "Mama Benzin", "Kettenhund"],
		"intro": "Aufgestiegen! Die Blechliga zahlt besser und schießt genauer. Witwe Krähe hat schon drei Ehemänner im Rückspiegel gelassen. Du wärst der vierte."},
	{"name": "Stahlliga", "level": 7, "prize": 3.0, "diff": 1.0, "tracks": [6, 2, 4, 1],
		"boss": "Der Kaplan", "rivals": ["Kettenhund", "Schwester Schrapnell", "Brandstifter Bruno", "Witwe Krähe"],
		"intro": "Stahlliga. Ab hier fahren nur noch Profis mit legendärem Werkzeug. Der Kaplan segnet jeden, den er überfährt. Lass dich nicht segnen."},
	{"name": "Höllenliga", "level": 10, "prize": 5.0, "diff": 1.05, "tracks": [5, 4, 6, 3],
		"boss": "Der Ölbaron", "rivals": ["Der Kaplan", "Schwester Schrapnell", "Kettenhund", "Asche-Anni"],
		"intro": "Die Höllenliga. Der Ölbaron besitzt jede Pumpe von hier bis zum Horizont – und die Rennleitung gleich mit. Gewinn die Liga, und der Gehörnte lädt dich persönlich ein."},
]

## Finale: Eins gegen Eins gegen den Gehörnten.
const FINAL := {"name": "Das Teufelsrennen", "track": 6, "boss": "Der Gehörnte", "level": 14, "diff": 1.12,
	"intro": "Du hast die Höllenliga gewonnen. Am Horizont glühen zwei rote Scheinwerfer: Der Gehörnte will wissen, wer hier der Teufelswagen ist. Ein Rennen. Nur ihr zwei."}

const WIN_TEXT := "Der Gehörnte liegt qualmend im Sand. Die Wüste hat einen neuen Teufel – dich. Die Höllenliga bleibt offen für Ehrenrunden und Beutezüge."
const FINAL_LOSS_TEXT := "Der Gehörnte rollt lachend davon. Rüste nach und fordere ihn erneut heraus."


## Name des Teilnehmers „Spieler“ in der Ligatabelle.
const PLAYER := "Du"


## Leere Ligatabelle: Spieler, Boss und Rivalen mit 0 Punkten.
static func fresh_points(league: int) -> Dictionary:
	var lg: Dictionary = LEAGUES[league]
	var p := {PLAYER: 0, lg["boss"]: 0}
	for r in lg["rivals"]:
		p[r] = 0
	return p


## Tabelle sortiert nach Punkten (absteigend): Liste von [Name, Punkte].
static func table(points: Dictionary) -> Array:
	var rows := []
	for k in points:
		rows.append([k, int(points[k])])
	rows.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[0] == PLAYER))
	return rows


## Würfelt die Ausrüstung eines Kampagnengegners auf Stufe `level`. Bosse bekommen bessere Teile.
static func ai_loadout(level: int, boss: bool) -> Dictionary:
	var e := {}
	var luck := 15.0 * level + (120.0 if boss else 0.0)
	for slot in Items.SLOTS:
		if slot in ["Heck", "Talisman"] and not boss and randf() > 0.2 + level * 0.07:
			e[slot] = null
			continue
		e[slot] = Items.roll_item(level, luck, 1 if boss else 0, slot)
	return e


## Teilnehmer-Eintrag für einen KI-Fahrer der Kampagne.
static func ai_entrant(name: String, level: int, diff: float, boss: bool) -> Dictionary:
	var d: Dictionary = DRIVERS[name]
	return {"name": name, "color": d["color"], "chassis": d["chassis"], "kind": "ai",
		"equip": ai_loadout(level, boss), "diff": diff * (1.05 if boss else 1.0),
		"hp_mult": 1.6 if name == FINAL["boss"] else (1.2 if boss else 1.0),
		"ai_skill": 1.0 if boss else randf_range(0.92, 1.0)}
