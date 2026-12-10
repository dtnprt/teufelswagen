extends RefCounted
## Beute im Diablo-Stil: Seltenheitsstufen, zufällige Affixe, Präfix/Suffix-Namen, Legendäre.

const SLOTS := ["Waffe", "Motor", "Reifen", "Panzerung", "Heck", "Talisman"]
const RARITY_NAMES := ["Schrott", "Magisch", "Selten", "Legendär"]
const RARITY_COLORS := [Color(0.78, 0.74, 0.68), Color(0.45, 0.62, 1.0), Color(1.0, 0.86, 0.3), Color(1.0, 0.5, 0.1)]

const BASE_STATS := {
	"max_speed": 520.0, "accel": 620.0, "handling": 3.0, "grip": 6.0,
	"armor": 120.0, "damage": 3.0, "fire_rate": 7.0, "fire_rate_pct": 0.0,
	"crit": 5.0, "lifesteal": 0.0, "mines": 1.0, "mine_damage": 40.0,
	"nitro": 1.5, "ram": 8.0, "regen": 0.0, "luck": 0.0,
}

# stat: [Bezeichnung, Einheit, min, max (auf Stufe 1), Präfix, Suffix, Nachkommastellen]
const STAT_INFO := {
	"damage": ["Schaden", "", 0.4, 1.2, "Höllen", "der Verdammnis", 1],
	"fire_rate_pct": ["Feuerrate", "%", 5.0, 15.0, "Hagel", "des Kugelhagels", 0],
	"crit": ["Krit-Chance", "%", 2.0, 6.0, "Schädel", "des Henkers", 0],
	"lifesteal": ["Lebensraub", "%", 1.0, 4.0, "Blut", "des Vampirs", 0],
	"max_speed": ["Topspeed", "", 15.0, 40.0, "Donner", "der Wüstenwinde", 0],
	"accel": ["Beschleunigung", "", 40.0, 120.0, "Turbo", "des Ungeduldigen", 0],
	"nitro": ["Nitro", "s", 0.3, 1.0, "Lachgas", "der Raketen", 1],
	"handling": ["Lenkung", "", 0.15, 0.45, "Schlangen", "der Kurvenhexe", 2],
	"grip": ["Grip", "", 0.5, 2.0, "Kleber", "des Klammeraffen", 1],
	"armor": ["Panzerung", "", 10.0, 30.0, "Bunker", "des Bollwerks", 0],
	"regen": ["Reparatur/s", "", 0.5, 2.0, "Flicken", "des Schweißers", 1],
	"ram": ["Rammschaden", "", 5.0, 15.0, "Stachel", "des Rammbocks", 0],
	"mines": ["Minen", "", 1.0, 2.0, "Zünder", "des Sprengmeisters", 0],
	"mine_damage": ["Minenschaden", "", 10.0, 25.0, "Dynamit", "der Detonation", 0],
	"luck": ["Plünderglück", "%", 10.0, 35.0, "Glücks", "des Plünderers", 0],
}

const SLOT_AFFIXES := {
	"Waffe": ["damage", "fire_rate_pct", "crit", "lifesteal"],
	"Motor": ["max_speed", "accel", "nitro", "regen"],
	"Reifen": ["handling", "grip", "max_speed", "accel"],
	"Panzerung": ["armor", "regen", "ram", "lifesteal"],
	"Heck": ["mines", "mine_damage", "nitro", "ram"],
	"Talisman": ["luck", "crit", "lifesteal", "regen", "damage", "max_speed"],
}

const BASES := {
	"Waffe": [
		{"name": "MG", "weapon": "mg", "implicit": {}},
		{"name": "Schrotspritze", "weapon": "shotgun", "implicit": {}},
		{"name": "Nietkanone", "weapon": "cannon", "implicit": {}},
	],
	"Motor": [
		{"name": "V6", "implicit": {"max_speed": 10.0}},
		{"name": "V8-Brüllblock", "implicit": {"max_speed": 35.0, "accel": -40.0}},
		{"name": "Kompressor", "implicit": {"accel": 90.0}},
	],
	"Reifen": [
		{"name": "Pneus", "implicit": {"handling": 0.1}},
		{"name": "Stollenreifen", "implicit": {"grip": 1.5}},
		{"name": "Rennslicks", "implicit": {"max_speed": 15.0, "handling": 0.25, "grip": -0.8}},
	],
	"Panzerung": [
		{"name": "Blechplatten", "implicit": {"armor": 15.0}},
		{"name": "Stahlkäfig", "implicit": {"armor": 35.0, "max_speed": -15.0}},
		{"name": "Bunkerschrott", "implicit": {"armor": 60.0, "max_speed": -35.0, "accel": -60.0}},
	],
	"Heck": [
		{"name": "Minenwerfer", "implicit": {"mines": 2.0}},
		{"name": "Nitrotank", "implicit": {"nitro": 1.5}},
		{"name": "Stachelheck", "implicit": {"ram": 20.0}},
	],
	"Talisman": [
		{"name": "Wackeldackel", "implicit": {"luck": 10.0}},
		{"name": "Schädelfigur", "implicit": {"crit": 3.0}},
		{"name": "Kronkorkenkette", "implicit": {"lifesteal": 2.0}},
		{"name": "Plüschwürfel", "implicit": {"regen": 0.5}},
	],
}

const UNIQUES := [
	{"name": "Gnade der Witwe", "slot": "Waffe", "base": "Nietkanone", "special": "explosive", "affixes": {"damage": 1.5, "crit": 8.0}},
	{"name": "Zwillingsprediger", "slot": "Waffe", "base": "MG", "special": "doublebarrel", "affixes": {"fire_rate_pct": 15.0, "lifesteal": 3.0}},
	{"name": "Herz des Teufels", "slot": "Motor", "base": "V8-Brüllblock", "special": "flametrail", "affixes": {"max_speed": 40.0, "nitro": 1.5}},
	{"name": "Haut des Phönix", "slot": "Panzerung", "base": "Stahlkäfig", "special": "phoenix", "affixes": {"armor": 30.0, "regen": 1.5}},
	{"name": "Goldzahn des Schrotthändlers", "slot": "Talisman", "base": "Schädelfigur", "special": "goldrush", "affixes": {"luck": 60.0, "crit": 5.0}},
	{"name": "Sohlen des Sandwurms", "slot": "Reifen", "base": "Rennslicks", "special": "", "affixes": {"handling": 0.8, "grip": 3.0, "max_speed": 30.0}},
	{"name": "Letzter Gruß", "slot": "Heck", "base": "Minenwerfer", "special": "", "affixes": {"mines": 4.0, "mine_damage": 40.0}},
]

const SPECIALS := {
	"explosive": "Geschosse explodieren beim Aufprall",
	"doublebarrel": "Feuert aus zwei Läufen",
	"phoenix": "Steht einmal pro Rennen aus der Asche auf",
	"flametrail": "Nitro hinterlässt eine Feuerspur",
	"goldrush": "Doppeltes Kopfgeld",
}

const WEAPON_INFO := {
	"mg": "Maschinengewehr – schnelle Salven",
	"shotgun": "Schrot – 6 Kugeln, kurze Reichweite",
	"cannon": "Kanone – langsam, schwerer Treffer",
}

# Wagentypen (Chassis): Grundwerte-Änderungen, Größe, Preis.
const CHASSIS := [
	{"id": "rostlaube", "name": "Rostlaube", "price": 0, "size": Vector2(44, 22), "pitch": 1.0,
		"desc": "Ein ehrlicher Haufen Blech. Kann alles ein bisschen, nichts richtig.", "mods": {}},
	{"id": "buggy", "name": "Sandfloh", "price": 500, "size": Vector2(38, 20), "pitch": 1.3,
		"desc": "Leichter Wüstenbuggy mit Überrollkäfig. Schnell und wendig, aber aus Pappe.",
		"mods": {"max_speed": 45.0, "accel": 150.0, "handling": 0.4, "armor": -30.0}},
	{"id": "pickup", "name": "Ackergaul", "price": 600, "size": Vector2(50, 24), "pitch": 0.9,
		"desc": "Pickup mit einer Ladefläche voller Ärger. Robust, griffig, schiebt gut.",
		"mods": {"armor": 40.0, "ram": 10.0, "max_speed": -20.0, "grip": 1.0, "mines": 1.0}},
	{"id": "hearse", "name": "Leichenwagen", "price": 900, "size": Vector2(54, 22), "pitch": 0.95,
		"desc": "Lang, schwarz, schnell auf der Geraden. Lenkt wie ein Sarg.",
		"mods": {"max_speed": 60.0, "armor": 15.0, "handling": -0.35, "accel": -40.0, "crit": 5.0}},
	{"id": "truck", "name": "Monstertruck", "price": 1400, "size": Vector2(56, 30), "pitch": 0.75,
		"desc": "Panzer auf Riesenrädern. Langsam – aber wer im Weg steht, ist Geschichte.",
		"mods": {"armor": 90.0, "ram": 30.0, "max_speed": -45.0, "accel": -100.0, "handling": -0.2, "grip": 2.0}},
]


## Chassis-Daten zu einer ID, sonst die Rostlaube.
static func find_chassis(id: String) -> Dictionary:
	for c in CHASSIS:
		if c["id"] == id:
			return c
	return CHASSIS[0]


const RARE_A := ["Teufels", "Rost", "Aschen", "Diesel", "Geier", "Knochen", "Sand", "Blech", "Zorn", "Staub", "Chrom", "Krähen"]
const RARE_B := ["schrei", "zahn", "biss", "fluch", "kuss", "gebet", "hunger", "sturm", "faust", "heuler", "kralle", "atem"]


## Basistyp eines Slots nach Namen, sonst der erste Basistyp des Slots.
static func find_base(slot: String, base_name: String) -> Dictionary:
	for b in BASES[slot]:
		if b["name"] == base_name:
			return b
	return BASES[slot][0]


## Wertefaktor für Affixe auf einer Stufe: +12 % pro Stufe.
static func level_scale(level: int) -> float:
	return 1.0 + (level - 1) * 0.12


## Rundet auf `dec` Nachkommastellen.
static func round_to(v: float, dec: int) -> float:
	var f := pow(10.0, dec)
	return round(v * f) / f


## Würfelt den Wert eines Affixes auf einer Stufe (Minen: ganze Zahlen).
static func roll_value(stat: String, level: int) -> float:
	var info: Array = STAT_INFO[stat]
	if stat == "mines":
		return float(randi_range(1, 2) + level / 4)
	return round_to(randf_range(info[2], info[3]) * level_scale(level), info[6])


## Würfelt die Seltenheit. Plünderglück (luck, %) und Stufe verschieben den Wurf nach oben.
## Schwellen: >0,5 magisch, >0,85 selten, >0,975 legendär.
static func roll_rarity(luck: float, level: int, min_r: int = 0) -> int:
	var r := randf() * (1.0 + luck / 100.0) + level * 0.01
	var res := 0
	if r > 0.975:
		res = 3
	elif r > 0.85:
		res = 2
	elif r > 0.5:
		res = 1
	return maxi(res, min_r)


## Würfelt ein komplettes Teil. Optional mit Mindestseltenheit und festem Slot.
## Bei legendärem Wurf wird ein passendes Unikat gewählt.
static func roll_item(level: int, luck: float = 0.0, min_r: int = 0, slot: String = "") -> Dictionary:
	var rarity := roll_rarity(luck, level, min_r)
	if rarity == 3:
		var pool := []
		for u in UNIQUES:
			if slot == "" or u["slot"] == slot:
				pool.append(u)
		if pool.size() > 0:
			return make_unique(pool.pick_random(), level)
		rarity = 2
	if slot == "":
		slot = SLOTS.pick_random()
	return make_item(slot, BASES[slot].pick_random(), rarity, level)


## Erzeugt ein Teil aus Basistyp, Seltenheit und Stufe: 0 / 1–2 / 3–4 zufällige Affixe.
static func make_item(slot: String, base: Dictionary, rarity: int, level: int) -> Dictionary:
	var item := {
		"slot": slot, "base": base["name"], "rarity": rarity, "level": level,
		"weapon": base.get("weapon", ""), "implicit": base["implicit"].duplicate(),
		"affixes": [], "special": "",
	}
	var n_aff: int = [0, randi_range(1, 2), randi_range(3, 4)][rarity]
	var pool: Array = SLOT_AFFIXES[slot].duplicate()
	pool.shuffle()
	for i in mini(n_aff, pool.size()):
		item["affixes"].append({"stat": pool[i], "value": roll_value(pool[i], level)})
	item["name"] = make_name(item)
	item["value"] = item_value(item)
	return item


## Erzeugt ein legendäres Unikat; seine festen Affixe skalieren mit der Stufe (±10 % Streuung).
static func make_unique(u: Dictionary, level: int) -> Dictionary:
	var base := find_base(u["slot"], u["base"])
	var item := {
		"slot": u["slot"], "base": u["base"], "rarity": 3, "level": level,
		"weapon": base.get("weapon", ""), "implicit": base["implicit"].duplicate(),
		"affixes": [], "special": u["special"], "name": u["name"],
	}
	for k in u["affixes"]:
		var info: Array = STAT_INFO[k]
		var v: float = u["affixes"][k]
		if k != "mines":
			v = round_to(v * (1.0 + (level - 1) * 0.1) * randf_range(0.9, 1.1), info[6])
		item["affixes"].append({"stat": k, "value": v})
	item["value"] = item_value(item)
	return item


## Name nach Seltenheit: Basisname, „Präfix-Basis Suffix“ (magisch) oder Fantasiename (selten).
static func make_name(item: Dictionary) -> String:
	var base: String = item["base"]
	var aff: Array = item["affixes"]
	match item["rarity"]:
		0:
			return base
		1:
			var i0: Array = STAT_INFO[aff[0]["stat"]]
			if aff.size() == 1:
				if randf() < 0.5:
					return "%s-%s" % [i0[4], base]
				return "%s %s" % [base, i0[5]]
			var i1: Array = STAT_INFO[aff[1]["stat"]]
			return "%s-%s %s" % [i0[4], base, i1[5]]
	return RARE_A.pick_random() + RARE_B.pick_random()


## Schrottwert in $: wächst quadratisch mit der Seltenheit und linear mit der Stufe.
static func item_value(item: Dictionary) -> int:
	var r: int = item["rarity"]
	return int(12.0 * pow(r + 1, 2) * (1.0 + item["level"] * 0.25)) + item["affixes"].size() * 6


## Formatiert einen Wert lesbar, z. B. „+12% Feuerrate“ oder „-15 Topspeed“.
static func fmt_stat(stat: String, v: float) -> String:
	var info: Array = STAT_INFO[stat]
	var num := ("%." + str(info[6]) + "f") % absf(v)
	return "%s%s%s %s" % ["+" if v >= 0.0 else "-", num, info[1], info[0]]


## Berechnet die Endwerte eines Wagens: Grundwerte + Chassis + Implizite + Affixe.
## Fügt "weapon", "specials" und "chassis" hinzu und hält Mindestwerte ein.
static func compute_stats(equip: Dictionary, chassis_id: String = "rostlaube") -> Dictionary:
	var s := BASE_STATS.duplicate()
	var ch := find_chassis(chassis_id)
	for k in ch["mods"]:
		s[k] += ch["mods"][k]
	var weapon := ""
	var specials := []
	for slot in equip:
		var it = equip[slot]
		if it == null:
			continue
		if slot == "Waffe":
			weapon = it["weapon"]
		for k in it["implicit"]:
			s[k] += it["implicit"][k]
		for a in it["affixes"]:
			s[a["stat"]] += a["value"]
		if it["special"] != "":
			specials.append(it["special"])
	s["fire_rate"] = s["fire_rate"] * (1.0 + s["fire_rate_pct"] / 100.0)
	s["max_speed"] = maxf(s["max_speed"], 260.0)
	s["accel"] = maxf(s["accel"], 250.0)
	s["armor"] = maxf(s["armor"], 30.0)
	s["grip"] = maxf(s["grip"], 2.0)
	s["weapon"] = weapon
	s["specials"] = specials
	s["chassis"] = ch["id"]
	return s


## Diablo-artiger Tooltip als BBCode: Name, Typzeile, Grundwerte, Affixe (blau), Spezialeffekt.
static func tooltip(item: Dictionary) -> String:
	var r: int = item["rarity"]
	var col: Color = RARITY_COLORS[r]
	var t := "[font_size=22][color=#%s]%s[/color][/font_size]\n" % [col.to_html(false), item["name"]]
	t += "[color=#a89880]%s · %s · %s · Stufe %d[/color]\n" % [RARITY_NAMES[r], item["base"], item["slot"], item["level"]]
	if item["weapon"] != "":
		t += "[color=#d8c8b0]%s[/color]\n" % WEAPON_INFO[item["weapon"]]
	for k in item["implicit"]:
		t += "[color=#d8c8b0]%s[/color]\n" % fmt_stat(k, item["implicit"][k])
	if item["affixes"].size() > 0:
		t += "\n"
		for a in item["affixes"]:
			t += "[color=#7fa0ff]%s[/color]\n" % fmt_stat(a["stat"], a["value"])
	if item["special"] != "":
		t += "\n[color=#ff8a20]✦ %s[/color]\n" % SPECIALS[item["special"]]
	t += "\n[color=#d4af37]Schrottwert: $%d[/color]" % item["value"]
	return t


const SUMMARY_KEYS := ["max_speed", "accel", "handling", "grip", "armor", "regen", "damage", "fire_rate", "crit", "lifesteal", "mines", "mine_damage", "nitro", "ram", "luck"]
const SUMMARY_LABELS := {
	"max_speed": "Topspeed", "accel": "Beschleun.", "handling": "Lenkung", "grip": "Grip",
	"armor": "Panzerung", "regen": "Reparatur/s", "damage": "Schaden", "fire_rate": "Schuss/s",
	"crit": "Krit %", "lifesteal": "Lebensraub %", "mines": "Minen", "mine_damage": "Minenschaden",
	"nitro": "Nitro (s)", "ram": "Rammschaden", "luck": "Plünderglück %",
}


## Zahl kompakt formatieren: ganze Zahlen ohne Nachkommastellen.
static func _num(v: float) -> String:
	if absf(v - round(v)) < 0.001:
		return str(int(round(v)))
	return "%.1f" % v if absf(v) >= 10.0 else "%.2f" % v


## Werteübersicht eines Wagens als zweispaltige BBCode-Tabelle.
static func stats_bbcode(s: Dictionary) -> String:
	var t := ""
	var w: String = s["weapon"]
	t += "[color=#a89880]Waffe:[/color] %s\n" % (WEAPON_INFO[w] if w != "" else "[color=#ff5040]keine![/color]")
	t += "[table=2]"
	for k in SUMMARY_KEYS:
		t += "[cell][color=#a89880]%s:[/color] %s     [/cell]" % [SUMMARY_LABELS[k], _num(s[k])]
	t += "[/table]\n"
	for sp in s["specials"]:
		t += "[color=#ff8a20]✦ %s[/color]\n" % SPECIALS[sp]
	return t


## Vergleich: was ändert sich, wenn `item` statt des aktuellen Teils ausgerüstet wird?
static func compare_bbcode(equip: Dictionary, item: Dictionary, chassis_id: String = "rostlaube") -> String:
	var e2 := equip.duplicate()
	e2[item["slot"]] = item
	return diff_bbcode(compute_stats(equip, chassis_id), compute_stats(e2, chassis_id))


## Unterschiede zwischen zwei Wertesätzen als farbige Liste (grün besser, rot schlechter).
static func diff_bbcode(a: Dictionary, b: Dictionary) -> String:
	var t := ""
	for k in SUMMARY_KEYS:
		var d: float = b[k] - a[k]
		if absf(d) > 0.001:
			t += "[color=%s]%s%s %s[/color]\n" % ["#60e060" if d > 0 else "#ff5040", "+" if d > 0 else "", _num(d), SUMMARY_LABELS[k]]
	if a["weapon"] != b["weapon"]:
		t += "[color=#d8c8b0]Waffe → %s[/color]\n" % (WEAPON_INFO[b["weapon"]] if b["weapon"] != "" else "keine")
	if t == "":
		t = "[color=#a89880]keine Änderung[/color]\n"
	return t
