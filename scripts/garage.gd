extends Control
## Werkstatt der Kampagne zwischen den Rennen: Ausrüstung, Kofferraum (Inventar), Schwarzmarkt,
## Wagenkauf, Ligatabelle und das nächste Rennen. Speichert bei jeder Änderung.

signal start_race
signal back

const Items = preload("res://scripts/items.gd")
const TrackScript = preload("res://scripts/track.gd")
const CarArt = preload("res://scripts/car_art.gd")
const Campaign = preload("res://scripts/campaign.gd")
const W = preload("res://scripts/widgets.gd")

var money_l: Label
var info: RichTextLabel
var slot_btns := {}
var inv_list: ItemList
var shop_list: ItemList
var equip_btn: Button
var unequip_btn: Button
var scrap_btn: Button
var scrap_all_btn: Button
var buy_btn: Button
var table_rt: RichTextLabel
var car_opt: OptionButton
var buy_car_btn: Button
var car_preview
var track_preview
## Im Wagen-Menü angezeigtes Chassis (kann ein noch nicht gekauftes sein).
var view_chassis := ""

var sel_src := ""
var sel_key = null


## Baut die Werkstatt: Kopfzeile, vier Spalten (Ausrüstung, Kofferraum, Schwarzmarkt, Info mit Vorschau)
## und Fußzeile mit Wagen- und Streckenwahl.
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Game.make_theme()
	W.backdrop(self)

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	add_child(m)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	m.add_child(root)

	# Kopfzeile
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	root.add_child(h)
	var title := Label.new()
	title.text = "TEUFELSWAGEN"
	title.add_theme_font_override("font", Game.title_font())
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1, 0.55, 0.15))
	h.add_child(title)
	var sub := Label.new()
	sub.text = "Werkstatt · %s · Gegnerstufe %d" % [Game.next_race_title(), Game.level()]
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_theme_color_override("font_color", Color(0.66, 0.6, 0.5))
	h.add_child(sub)
	money_l = Label.new()
	money_l.add_theme_font_override("font", Game.title_font())
	money_l.add_theme_font_size_override("font_size", 34)
	money_l.add_theme_color_override("font_color", Color(1, 0.84, 0.3))
	h.add_child(money_l)
	if Game.last_result_text != "":
		var lr := Label.new()
		lr.text = Game.last_result_text
		lr.add_theme_color_override("font_color", Color(0.85, 0.75, 0.55))
		root.add_child(lr)

	# Spalten
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root.add_child(cols)

	var c1 := _column(cols, "AUSRÜSTUNG", 1.0)
	for slot in Items.SLOTS:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.pressed.connect(_on_slot.bind(slot))
		c1.add_child(b)
		slot_btns[slot] = b
	unequip_btn = _btn(c1, "Ablegen", _on_unequip)
	var show_car := _btn(c1, "Wagenwerte anzeigen", func():
		_clear_sel()
		refresh())
	show_car.size_flags_vertical = Control.SIZE_SHRINK_END

	var c2 := _column(cols, "KOFFERRAUM", 1.1)
	inv_list = ItemList.new()
	inv_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_list.item_selected.connect(_on_inv_sel)
	c2.add_child(inv_list)
	var hb := HBoxContainer.new()
	c2.add_child(hb)
	equip_btn = _btn(hb, "Ausrüsten", _on_equip)
	scrap_btn = _btn(hb, "Verschrotten", _on_scrap)
	scrap_all_btn = _btn(c2, "Allen grauen Schrott verkaufen", _on_scrap_all)

	var c3 := _column(cols, "SCHWARZMARKT", 1.0)
	shop_list = ItemList.new()
	shop_list.custom_minimum_size = Vector2(0, 130)
	shop_list.item_selected.connect(_on_shop_sel)
	c3.add_child(shop_list)
	buy_btn = _btn(c3, "Kaufen", _on_buy)
	c3.add_child(W.heading("LIGATABELLE", 22))
	table_rt = RichTextLabel.new()
	table_rt.bbcode_enabled = true
	table_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c3.add_child(table_rt)

	var c4 := _column(cols, "", 1.3)
	var previews := HBoxContainer.new()
	previews.custom_minimum_size = Vector2(0, 110)
	c4.add_child(previews)
	car_preview = W.CarPreview.new()
	car_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	previews.add_child(car_preview)
	track_preview = W.TrackPreview.new()
	track_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	previews.add_child(track_preview)
	buy_car_btn = _btn(c4, "Wagen kaufen", _on_buy_car)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c4.add_child(info)

	# Fußzeile
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 12)
	root.add_child(f)
	var help := Label.new()
	help.text = "WASD/Pfeile fahren · Leertaste schießen · E/Strg Mine · Shift Nitro · Esc Pause · M Ton"
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(0.6, 0.55, 0.48))
	f.add_child(help)
	var ng := Button.new()
	ng.text = "Hauptmenü"
	ng.pressed.connect(func():
		Game.save_game()
		back.emit())
	f.add_child(ng)
	car_opt = OptionButton.new()
	car_opt.item_selected.connect(_on_car_sel)
	f.add_child(car_opt)
	view_chassis = Game.chassis
	var next_l := Label.new()
	next_l.text = "Nächstes Rennen:\n%s" % TrackScript.TRACKS[Game.next_track()]["name"]
	next_l.add_theme_font_size_override("font_size", 14)
	f.add_child(next_l)
	var go := Button.new()
	go.text = "   LOS! INS RENNEN   "
	go.add_theme_font_override("font", Game.title_font())
	go.add_theme_font_size_override("font_size", 26)
	go.pressed.connect(_on_go)
	f.add_child(go)

	refresh()
	go.grab_focus()
	if Game.message != "":
		_show_message(Game.message)
		Game.message = ""
		Game.save_game()


## Nachricht der Rennleitung (Liga-Intro, Aufstieg, Finale) als Fenster über der Werkstatt.
func _show_message(text: String) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(620, 0)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	shade.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	v.add_child(W.heading("NACHRICHT DER RENNLEITUNG", 28))
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(580, 0)
	v.add_child(l)
	var b := W.button(v, "Verstanden", func(): shade.queue_free())
	b.grab_focus()


## Spalte als Panel mit Überschrift; `ratio` steuert die relative Breite.
func _column(parent: Node, title: String, ratio: float) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_stretch_ratio = ratio
	parent.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	if title != "":
		var l := Label.new()
		l.text = title
		l.add_theme_font_override("font", Game.title_font())
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override("font_color", Color(1, 0.6, 0.2))
		v.add_child(l)
	return v


## Knopf, der sich ausdehnt und `cb` beim Drücken aufruft.
func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Aktualisiert alle Listen, Knöpfe, Vorschauen und den Infotext aus dem Spielstand.
func refresh() -> void:
	money_l.text = "$%d" % Game.money
	car_opt.clear()
	for c in Items.CHASSIS:
		var owned: bool = c["id"] in Game.owned_chassis
		car_opt.add_item("Wagen: %s%s" % [c["name"], "" if owned else "  ($%d)" % c["price"]])
		if c["id"] == view_chassis:
			car_opt.select(car_opt.item_count - 1)
	var vch := Items.find_chassis(view_chassis)
	buy_car_btn.visible = not (view_chassis in Game.owned_chassis)
	buy_car_btn.text = "%s kaufen – $%d" % [vch["name"], vch["price"]]
	buy_car_btn.disabled = vch["price"] > Game.money
	car_preview.opts = {"color": Color(0.86, 0.45, 0.12), "size": vch["size"], "kind": vch["id"],
		"weapon": Game.player_stats()["weapon"], "ram": Items.compute_stats(Game.equipped, view_chassis)["ram"]}
	car_preview.queue_redraw()
	track_preview.set_track(Game.next_track())
	var tt := "[table=3]"
	var rank := 1
	for row in Campaign.table(Game.points):
		var col := "#ffd060" if row[0] == Campaign.PLAYER else "#eedbb3"
		var mark := " ▲" if rank <= Campaign.PROMOTE else ""
		tt += "[cell][color=%s]%d.%s  [/color][/cell][cell][color=%s]%s  [/color][/cell][cell][color=%s]%d[/color][/cell]" % [col, rank, mark, col, row[0], col, row[1]]
		rank += 1
	tt += "[/table]"
	if Game.final_stage:
		tt = "[color=#ff5040][b]Finale gegen den Gehörnten[/b][/color]\nEin Rennen, nur ihr zwei. Gewinne, und die Wüste gehört dir."
	table_rt.text = tt
	for slot in Items.SLOTS:
		var it = Game.equipped[slot]
		var b: Button = slot_btns[slot]
		if it == null:
			b.text = "%s: — leer —" % slot
			b.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
		else:
			b.text = "%s: %s" % [slot, it["name"]]
			b.add_theme_color_override("font_color", Items.RARITY_COLORS[it["rarity"]])
		b.add_theme_color_override("font_hover_color", b.get_theme_color("font_color"))

	inv_list.clear()
	for it in Game.inventory:
		var i := inv_list.add_item("%s   · %s" % [it["name"], it["slot"]])
		inv_list.set_item_custom_fg_color(i, Items.RARITY_COLORS[it["rarity"]])
	shop_list.clear()
	for it in Game.shop:
		var i := shop_list.add_item("%s   $%d" % [it["name"], it["price"]])
		shop_list.set_item_custom_fg_color(i, Items.RARITY_COLORS[it["rarity"]])

	equip_btn.disabled = sel_src != "inv"
	scrap_btn.disabled = sel_src != "inv"
	unequip_btn.disabled = sel_src != "eq"
	buy_btn.disabled = sel_src != "shop" or Game.shop[sel_key]["price"] > Game.money
	scrap_all_btn.disabled = not Game.inventory.any(func(x): return x["rarity"] == 0)
	Game.save_game()
	if sel_src == "inv":
		inv_list.select(sel_key)
	elif sel_src == "shop":
		shop_list.select(sel_key)
	_update_info()


## Infospalte: Tooltip mit Vergleich für das gewählte Teil, Kaufinfo für ein fremdes Chassis
## oder die Werte des eigenen Wagens samt Streckenbeschreibung.
func _update_info() -> void:
	var item = null
	match sel_src:
		"inv":
			item = Game.inventory[sel_key]
		"shop":
			item = Game.shop[sel_key]
		"eq":
			item = Game.equipped[sel_key]
	if item == null and view_chassis != Game.chassis:
		var ch := Items.find_chassis(view_chassis)
		info.text = "[font_size=22][color=#ff9933]%s[/color][/font_size]\n[color=#d8c8b0]%s[/color]\n[color=#ffd060]Preis: $%d[/color]\n\n[b]Im Vergleich zu deinem Wagen:[/b]\n%s" % [
			ch["name"], ch["desc"], ch["price"],
			Items.diff_bbcode(Game.player_stats(), Items.compute_stats(Game.equipped, view_chassis))]
		return
	if item == null:
		var ch := Items.find_chassis(Game.chassis)
		var tr: Dictionary = TrackScript.TRACKS[Game.next_track()]
		info.text = "[font_size=22][color=#ff9933]DEIN WAGEN: %s[/color][/font_size]\n[color=#d8c8b0]%s[/color]\n" % [ch["name"].to_upper(), ch["desc"]] + Items.stats_bbcode(Game.player_stats()) + "\n[color=#ff9933]Strecke: %s[/color] – %s\n\n" % [tr["name"], tr["desc"]] + "[color=#a89880]Wähle ein Teil aus Kofferraum, Ausrüstung oder Schwarzmarkt. Zerlegte Gegner lassen Teile fallen – fahr drüber, um sie einzusammeln. Kisten mit [color=#ffd060]?[/color] enthalten Zufallsbeute.\nSeltenheit: [color=#c7bdad]Schrott[/color] · [color=#739eff]Magisch[/color] · [color=#ffdb4d]Selten[/color] · [color=#ff801a]Legendär[/color][/color]"
		return
	var t := Items.tooltip(item)
	if sel_src == "shop":
		t += "\n[color=#ffd060]Preis: $%d[/color]" % item["price"]
	if sel_src != "eq":
		t += "\n\n[b]Wenn ausgerüstet:[/b]\n" + Items.compare_bbcode(Game.equipped, item, Game.chassis)
		var cur = Game.equipped[item["slot"]]
		if cur != null:
			t += "\n[color=#a89880]── Aktuell ausgerüstet ──[/color]\n" + Items.tooltip(cur)
	info.text = t


## Hebt jede Auswahl auf.
func _clear_sel() -> void:
	sel_src = ""
	sel_key = null
	inv_list.deselect_all()
	shop_list.deselect_all()


## Teil im Kofferraum gewählt.
func _on_inv_sel(i: int) -> void:
	sel_src = "inv"
	sel_key = i
	shop_list.deselect_all()
	refresh()


## Teil im Schwarzmarkt gewählt.
func _on_shop_sel(i: int) -> void:
	sel_src = "shop"
	sel_key = i
	inv_list.deselect_all()
	refresh()


## Ausrüstungsplatz angeklickt: zeigt das dort ausgerüstete Teil.
func _on_slot(slot: String) -> void:
	_clear_sel()
	if Game.equipped[slot] != null:
		sel_src = "eq"
		sel_key = slot
	refresh()


## Rüstet das gewählte Teil aus; das bisherige wandert in den Kofferraum.
func _on_equip() -> void:
	var it: Dictionary = Game.inventory[sel_key]
	var old = Game.equipped[it["slot"]]
	Game.equipped[it["slot"]] = it
	Game.inventory.remove_at(sel_key)
	if old != null:
		Game.inventory.append(old)
	Sfx.play("equip")
	_clear_sel()
	refresh()


## Legt das gewählte ausgerüstete Teil in den Kofferraum.
func _on_unequip() -> void:
	Game.inventory.append(Game.equipped[sel_key])
	Game.equipped[sel_key] = null
	Sfx.play("equip", null, 0.0, 0.8)
	_clear_sel()
	refresh()


## Verkauft das gewählte Teil zum Schrottwert.
func _on_scrap() -> void:
	Game.money += Game.inventory[sel_key]["value"]
	Game.inventory.remove_at(sel_key)
	Sfx.play("coin")
	_clear_sel()
	refresh()


## Verkauft alle Teile der Seltenheit „Schrott“.
func _on_scrap_all() -> void:
	var keep := []
	for it in Game.inventory:
		if it["rarity"] == 0:
			Game.money += it["value"]
		else:
			keep.append(it)
	Game.inventory = keep
	Sfx.play("coin")
	_clear_sel()
	refresh()


## Kauft das gewählte Schwarzmarkt-Teil, falls genug Geld da ist.
func _on_buy() -> void:
	var it: Dictionary = Game.shop[sel_key]
	if it["price"] > Game.money:
		return
	Game.money -= it["price"]
	Game.shop.remove_at(sel_key)
	it.erase("price")
	Game.inventory.append(it)
	Sfx.play("coin")
	_clear_sel()
	refresh()


## Wagen im Menü gewählt: eigene werden sofort genommen, fremde nur angezeigt.
func _on_car_sel(i: int) -> void:
	view_chassis = Items.CHASSIS[i]["id"]
	if view_chassis in Game.owned_chassis:
		Game.chassis = view_chassis
	Sfx.play("equip", null, 0.0, 0.8)
	_clear_sel()
	refresh()


## Kauft das angezeigte Chassis und setzt es ein.
func _on_buy_car() -> void:
	var ch := Items.find_chassis(view_chassis)
	if ch["price"] > Game.money:
		return
	Game.money -= ch["price"]
	Game.owned_chassis.append(ch["id"])
	Game.chassis = ch["id"]
	Sfx.play("coin")
	refresh()


## Startet das Rennen auf der gewählten Strecke.
func _on_go() -> void:
	Sfx.play("go")
	Game.save_game()
	start_race.emit()
