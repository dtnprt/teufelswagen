# Teufelswagen – Code-Dokumentation

Diese Dokumentation beschreibt Aufbau, Datenmodell und Spielmechanik von *Teufelswagen*,
einem Draufsicht-Rennspiel mit Waffen und Beute im Diablo-Stil, geschrieben in **Godot 4.7** (GDScript).
Gespielt wird eine Kampagne über vier Ligen allein, oder zu zweit am geteilten Bildschirm oder
mit bis zu vier Leuten im Netzwerk.
Die Referenz aller Skripte, Funktionen und Konstanten steht in der HTML-Doku (`docs/html/index.html`).
Sie wird aus den `##`-Kommentaren im Code erzeugt.

## Grundprinzipien

- **Keine Assets.** Grafik und Sound entstehen vollständig im Code: Wagen, Strecken und Effekte werden
  mit `_draw()` gezeichnet, Klänge beim Start synthetisiert. Das Projekt besteht nur aus Skripten.
- **Szenen im Code.** Es gibt nur eine `.tscn`-Datei (`scenes/main.tscn`). Alle anderen Nodes werden in
  `_ready()` per `new()` erzeugt. Das hält die Struktur im Code sichtbar und konfliktfrei.
- **Daten als Dictionaries.** Items, Chassis und Strecken sind einfache Dictionaries in Konstanten.
  Neue Inhalte brauchen deshalb meist nur einen weiteren Eintrag in einer Liste.
- **Skripte per `preload`.** Skripte werden über `const X = preload(...)` eingebunden statt über
  `class_name`. Dadurch gibt es keine globale Klassenregistrierung und keine Ladereihenfolge-Probleme.

## Projektstruktur

| Pfad | Inhalt |
|---|---|
| `project.godot` | Projekteinstellungen, Autoloads `Game`, `Sfx` und `Net`, Fenstergröße 1280×720 |
| `scenes/main.tscn` | Einzige Szene: Wurzel-Node mit `main.gd` |
| `scripts/main.gd` | Navigation: Menü, Werkstatt, Lobbys, Rennen; baut die Splitscreen-Viewports |
| `scripts/menu.gd` | Hauptmenü |
| `scripts/game.gd` | Autoload `Game`: Kampagnenstand, Speichern/Laden, Eingabeaktionen, UI-Theme |
| `scripts/campaign.gd` | Kampagnendaten: Ligen, Fahrer, Bosse, Punkte, Texte |
| `scripts/net.gd` | Autoload `Net`: Netzwerkverbindung und Lobby-Spielerliste |
| `scripts/sfx.gd` | Autoload `Sfx`: synthetische Soundeffekte |
| `scripts/items.gd` | Item-System: Slots, Basistypen, Affixe, Unikate, Chassis, Werteberechnung |
| `scripts/garage.gd` | Werkstatt der Kampagne |
| `scripts/split_lobby.gd`, `net_lobby.gd` | Lobbys für Splitscreen und Netzwerkspiel |
| `scripts/widgets.gd` | Gemeinsame UI-Bausteine: Warnband, Logo-Banner, Wagen- und Streckenvorschau |
| `scripts/race.gd` | Ablauf eines Rennens, Ereignisse und Zustandsabgleich im Netz |
| `scripts/hud.gd` | Renn-HUD, Minikarte, Pause, Ergebnis |
| `scripts/track.gd` | Streckendaten, Geometrie, Wände, Deko |
| `scripts/car.gd` | Wagen: Physik, Waffen, Schaden, KI, Netzwerk-Puppe |
| `scripts/car_art.gd` | Zeichnet Wagen (auch für Vorschau und Logo) |
| `scripts/bullet.gd`, `mine.gd`, `firepatch.gd`, `pickup.gd` | Geschosse, Minen, Feuerspur, Pickups |
| `scripts/fx.gd` | Partikel-Effekte und schwebende Texte |
| `tools/` | Hilfsskripte: Tests, Screenshots, Logo, Streckenprüfung, Doku-Generator |
| `docs/` | Diese Doku, HTML-Doku, Logo, Screenshots |

## Ablauf und Szenenfluss

```
              ┌──► garage.gd ──(start_race)──► race.gd ──(race_over)──► garage.gd
menu.gd ──────┼──► split_lobby.gd ──(start)──► race.gd ──(race_over)──► split_lobby.gd
              └──► net_lobby.gd ──(Net.race_requested)──► race.gd ──► net_lobby.gd
```

`main.gd` hält immer genau einen Bildschirm in `current` und tauscht ihn aus. Jedes Rennen wird aus
einer **Rennkonfiguration** gebaut, egal aus welchem Modus:

```gdscript
{
	"mode": "campaign",   # "campaign", "split" oder "net"
	"track": 3,           # Index in TrackScript.TRACKS
	"laps": 3,
	"level": 5,           # Stufe von Beute und Gegnern
	"entrants": [         # Startaufstellung, vorne zuerst
		{"name": "Rostzahn", "kind": "ai", "color": Color(...), "chassis": "truck",
		 "equip": {...}, "diff": 0.88, "hp_mult": 1.2, "ai_skill": 0.95},
		{"name": "Du", "kind": "human", "input": "", "peer": 1, "equip": {...}, ...},
	],
}
```

- **Kampagne:** `Game.campaign_race_cfg()` erzeugt die Konfiguration aus Liga und Ausrüstung.
- **Splitscreen:** `split_lobby.gd` baut zwei menschliche Teilnehmer mit den Eingabepräfixen `p1_` und `p2_`.
- **Netzwerk:** Der Host baut sie in `Net.start_race()` und schickt sie per RPC an alle.

Das Rennen heißt immer `Race` und hängt direkt unter `/root/Main`. So stimmen die Node-Pfade auf allen
Rechnern überein, und RPCs auf dem Rennen erreichen ihr Gegenstück.

## Autoloads

### Game (`game.gd`)

| Feld | Bedeutung |
|---|---|
| `money` | Geld |
| `race_count` | insgesamt gefahrene Kampagnenrennen |
| `inventory` | Kofferraum (Liste von Items) |
| `equipped` | Slot → Item oder `null` |
| `shop` | Schwarzmarkt-Angebot (Items mit zusätzlichem `price`) |
| `chassis`, `owned_chassis` | gefahrener und gekaufte Wagentypen |
| `league`, `league_race`, `points` | aktuelle Liga, Rennen in der Saison, Punktetabelle |
| `final_stage`, `campaign_won` | Finale erreicht bzw. gewonnen |
| `message` | Nachricht der Rennleitung, die die Werkstatt beim nächsten Öffnen zeigt |

`level()` ist die Stufe des nächsten Rennens: Grundstufe der Liga plus Rennen der Saison.
Sie bestimmt die Stärke von Gegnern und Beute.

**Speichern:** `save_game()` schreibt den Kampagnenstand als JSON nach `user://teufelswagen_save.json`
(`save_path`). Die Werkstatt speichert bei jeder Änderung, das Rennen nach der Auswertung.
`load_game()` liest ihn zurück; `_fix_item()` wandelt dabei Zahlen, die JSON als Gleitkomma liefert,
wieder in Ganzzahlen. Testwerkzeuge setzen `save_path` um, damit der echte Spielstand unberührt bleibt.

**Eingabe:** `Game` legt drei Sätze von Eingabeaktionen an (`gas`, `brake`, `left`, `right`, `fire`,
`mine`, `nitro`, `pause`):

| Präfix | Verwendung | Tastatur | Gamepad |
|---|---|---|---|
| ohne | Kampagne, Netzwerk | WASD und Pfeile, Leertaste, E/Strg, Shift, Esc | jedes |
| `p1_` | Splitscreen Spieler 1 | WASD, Leertaste, E, linke Shift | Gamepad 1 |
| `p2_` | Splitscreen Spieler 2 | Pfeile, rechte Strg, rechte Shift, Enter | Gamepad 2 |

Gamepad: RT Gas, LT Bremse, linker Stick oder Steuerkreuz lenken, A schießen, B Mine, X oder RB Nitro, Start Pause.

Außerdem liefert `Game` mit `make_theme()` das gemeinsame UI-Theme und mit `title_font()` die Titelschrift.
`arena_loadout(waffe)` ist die einheitliche Ausrüstung für Splitscreen und Netzwerk.

### Net (`net.gd`)

Verwaltet die ENet-Verbindung (Port 24680, UDP, höchstens 4 Spieler) und die Spielerliste der Lobby.
`host()` und `join(adresse)` bauen die Verbindung auf, `leave()` trennt sie. `players` ordnet jeder
Peer-ID Name, Chassis und Waffe zu; der Host verteilt die Liste per `_sync_roster`. Signale:
`roster_changed`, `joined`, `connection_failed`, `connection_lost`, `race_requested(cfg)`.

### Sfx (`sfx.gd`)

`Sfx.play(name, pos = null, vol = 0, pitch = 1)` spielt einen Effekt ab. Mit `pos` klingt er räumlich
(`AudioStreamPlayer2D`; Hörer ist die aktuelle `Camera2D`), sonst direkt. Pro Effekt gibt es einen
Mindestabstand (`MIN_GAP`), damit Dauerfeuer nicht übersteuert. `engine_stream` und `skid_stream` sind
Endlosschleifen für Motor und Reifenquietschen, die jeder Wagen selbst abspielt. Taste **M** schaltet stumm.

## Datenmodell

### Item

```gdscript
{
	"slot": "Waffe",            # Waffe, Motor, Reifen, Panzerung, Heck, Talisman
	"base": "Nietkanone",       # Basistyp aus Items.BASES
	"name": "Gnade der Witwe",  # Anzeigename
	"rarity": 3,                # 0 Schrott, 1 Magisch, 2 Selten, 3 Legendär
	"level": 5,                 # Stufe beim Erzeugen
	"weapon": "cannon",         # nur bei Waffen: mg, shotgun, cannon
	"implicit": {"damage": 0},  # feste Werte des Basistyps
	"affixes": [{"stat": "crit", "value": 8.0}],
	"special": "explosive",     # legendärer Effekt oder ""
	"value": 444,               # Schrottwert in $
}
```

### Werte (Stats)

`Items.compute_stats(equip, chassis_id)` liefert ein Dictionary mit diesen Schlüsseln:

| Schlüssel | Bedeutung | Grundwert |
|---|---|---|
| `max_speed` | Höchstgeschwindigkeit (px/s) | 520 |
| `accel` | Beschleunigung (px/s²) | 620 |
| `handling` | Drehrate (rad/s) | 3,0 |
| `grip` | Dämpfung der Querbewegung; weniger = mehr Drift | 6 |
| `armor` | maximale Panzerung (Lebenspunkte) | 120 |
| `damage` | Grundschaden pro Kugel | 3 |
| `fire_rate` | Schuss/s (MG); andere Waffen skalieren davon | 7 |
| `fire_rate_pct` | Feuerrate in % (wird in `fire_rate` eingerechnet) | 0 |
| `crit` | Krit-Chance in %; Krits machen doppelten Schaden | 5 |
| `lifesteal` | Anteil des verursachten Schadens als Reparatur (%) | 0 |
| `mines`, `mine_damage` | Minen pro Rennen und deren Schaden | 1, 40 |
| `nitro` | Nitro in Sekunden | 1,5 |
| `ram` | Rammschaden-Basis | 8 |
| `regen` | Reparatur pro Sekunde | 0 |
| `luck` | Plünderglück in % (bessere Seltenheit) | 0 |
| `weapon`, `specials`, `chassis` | Waffentyp, Liste legendärer Effekte, Chassis-ID | – |

Reihenfolge der Berechnung: Grundwerte → Chassis-Modifikatoren → implizite Werte → Affixe →
Feuerrate-Prozent einrechnen → Mindestwerte erzwingen.

## Item-System (Diablo-Stil)

- **Seltenheit:** `roll_rarity()` würfelt `randf() × (1 + luck/100) + level × 0,01`.
  Über 0,5 ist das Teil magisch, über 0,85 selten, über 0,975 legendär.
- **Affixe:** Magische Teile haben 1–2 Affixe, seltene 3–4. Welche Affixe möglich sind,
  legt `SLOT_AFFIXES` je Slot fest. Werte werden aus `STAT_INFO` gewürfelt und steigen pro Stufe um 12 %.
- **Namen:** Magische Teile heißen „Präfix-Basis Suffix“, zum Beispiel *Schlangen-Pneus der Kurvenhexe*.
  Präfixe sind Wortbausteine wie „Höllen-“, damit keine deutsche Beugung nötig ist.
  Seltene Teile bekommen einen Fantasienamen aus zwei Silbenlisten (*Dieselkuss*).
- **Unikate:** `UNIQUES` sind legendäre Teile mit festen Affixen und einem Spezialeffekt:

| Effekt | Wirkung | Umsetzung |
|---|---|---|
| `explosive` | Geschosse explodieren | `bullet.gd` ruft `race.explosion()` |
| `doublebarrel` | zwei Läufe | `car._shoot()` feuert zwei Spuren |
| `phoenix` | einmalige Wiederbelebung mit 50 % | `car.take_damage()` |
| `flametrail` | Nitro hinterlässt Feuer | `car._physics_process()` erzeugt `firepatch.gd` |
| `goldrush` | doppeltes Kopfgeld | `race.on_car_destroyed()` |

- **Beutequellen:** Zerstörte Gegner lassen mit 75 % Wahrscheinlichkeit ein Teil ihrer eigenen
  Ausrüstung fallen, dazu eventuell ein Zufallsteil (abhängig vom Plünderglück). Kisten mit „?“ auf der
  Strecke enthalten ebenfalls Zufallsteile. Gefundene Teile landen sofort im Kofferraum.

## Wagentypen (Chassis)

`Items.CHASSIS` definiert je Wagentyp Größe, Preis, Motor-Tonhöhe und Wertänderungen:

| Wagen | Preis | Charakter |
|---|---|---|
| Rostlaube | – | ausgewogen |
| Sandfloh | $500 | schnell und wendig, wenig Panzerung |
| Ackergaul | $600 | robust, griffig, eine Mine extra |
| Leichenwagen | $900 | sehr schnell auf Geraden, träge Lenkung, Krit-Bonus |
| Monstertruck | $1400 | viel Panzerung und Rammschaden, langsam |

Jeder Kampagnenfahrer hat ein festes Chassis (`Campaign.DRIVERS`). `car_art.gd` zeichnet für jeden Typ eine eigene Form.

## Fahrphysik (`car.gd → _drive`)

Arcade-Driftmodell ohne Physik-Engine-Kräfte:

1. Die Geschwindigkeit wird in **Längsanteil** `fs` (entlang der Fahrzeugachse) und **Queranteil** `ls` zerlegt.
2. Gas, Bremse und Rückwärtsgang ändern nur `fs`. Nitro erhöht Höchstgeschwindigkeit (×1,45) und Beschleunigung (×2).
3. Der Queranteil wird pro Frame um `1 − e^(−grip·dt)` abgebaut. Was nicht abgebaut wird, ist Drift.
4. Gelenkt wird über die Rotation, skaliert mit dem Tempo. Im Stand dreht der Wagen nicht, rückwärts lenkt er umgekehrt.
5. `move_and_slide()` (CharacterBody2D, `MOTION_MODE_FLOATING`) übernimmt die Kollisionen.
   `_handle_collisions()` berechnet anschließend Ramm- und Wandschaden aus der Aufprallgeschwindigkeit.

Ab einem Queranteil von 110 px/s gilt der Wagen als driftend: Dann entstehen Bremsspuren, und beim Spieler quietschen die Reifen.

## KI (`car.gd → _ai_input`)

- **Linie:** Die KI zielt auf einen Stützpunkt `4 + Tempo/70` Punkte voraus, seitlich um `lane_offset`
  versetzt. Der Versatz wechselt alle 2–5 s, dadurch fahren die Gegner nicht in einer Kolonne.
- **Kurven:** Sie vergleicht die Richtung zweier Abschnitte voraus. Ist die Kurve scharf und das Tempo
  hoch, bremst sie leicht.
- **Festgefahren:** Liegt das Tempo länger als 1 s unter 50 px/s, setzt sie 0,9 s zurück und lenkt dabei gegen.
- **Kampf:** Steht ein Gegner in Reichweite und in einem Kegel von ±0,22 rad vor ihr, feuert sie Salven
  von 0,4–0,9 s mit Pausen von 0,6–1,4 s. Folgt jemand dicht dahinter, legt sie gelegentlich Minen.
- **Nitro:** Auf Geraden zündet sie gelegentlich Nitro.
- **Schwierigkeit:** Jede Liga hat einen Faktor `diff` (0,88 bis 1,12 im Finale) auf Topspeed und Schaden
  der Gegner. Bosse haben 20 % mehr Panzerung, der Gehörnte 60 %. Die Ausrüstung wächst mit der Stufe;
  Bosse bekommen bessere Teile (`Campaign.ai_loadout`).

## Waffen und Schaden

| Waffe | Feuerrate | Kugeln | Schaden | Reichweite |
|---|---|---|---|---|
| MG | `fire_rate` | 1 | `damage` | ca. 630 px |
| Schrot | 22 % | 6 (Streuung ±0,3) | 90 % je Kugel | ca. 300 px |
| Kanone | 28 % | 1 | 320 % | ca. 900 px |

Geschosse (`bullet.gd`) sind Node2D mit **Raycast pro Frame**. Dadurch fliegen sie nicht durch die
dünnen Segmentwände. Minen und Feuer prüfen einfach den Abstand zu den Wagen; Area2D wird nicht benutzt.
`race.explosion()` verteilt Flächenschaden mit Abfall zum Rand hin und schubst Wagen weg.

## Rennen (`race.gd`)

- **Ebenen:** Strecke → Bremsspuren → `ground` (Pickups, Minen, Feuer) → `car_layer` → `fx_layer` (Kugeln, Partikel, Texte).
- **Fortschritt:** Jeder Wagen merkt sich seinen nächsten Stützpunkt (`path_idx`) und seine Runde.
  `car._update_progress()` sucht nur in einem kleinen Fenster um den letzten Punkt. Ein Überlauf über
  das Listenende zählt als Runde. Abkürzungen sind so nicht möglich.
- **Wertung:** `standings()` sortiert erst nach Zielankunft, dann nach Fortschritt, zuletzt kommen die Wracks.
- **Belohnung (Kampagne):** Preisgeld 700/400/200/50 × Liga-Faktor (1 bis 5), aber nur bei Zielankunft;
  der Sieg im Finale bringt $5000. Dazu Kopfgeld `60 + 20 × level` pro Abschuss und Geld von Münzen.
  In Splitscreen und Netzwerk gibt es kein Geld und keine Beute; gezählt werden Platz und Abschüsse.
- **Rennende:** Sind alle menschlichen Fahrer im Ziel oder zerlegt, endet das Rennen nach 2,5 s.
- **Pickups:** Am Anfang liegen 7 auf der Strecke, danach werden alle 3,5 s welche nachgelegt (höchstens 8).
  Neue Pickups erscheinen nie in der Nähe eines Wagens.

## Kampagne (`campaign.gd`, `game.gd`)

Die Kampagne besteht aus vier Ligen zu je vier Rennen und einem Finale:

| Liga | Grundstufe | Preis-Faktor | Gegner-Faktor | Boss |
|---|---|---|---|---|
| Schrottliga | 1 | 1,0 | 0,88 | Rostzahn |
| Blechliga | 4 | 1,8 | 0,95 | Witwe Krähe |
| Stahlliga | 7 | 3,0 | 1,0 | Der Kaplan |
| Höllenliga | 10 | 5,0 | 1,05 | Der Ölbaron |
| Finale „Das Teufelsrennen“ | 14 | $5000 | 1,12 | Der Gehörnte |

- Jede Liga hat vier Rivalen und einen Boss. Pro Rennen treten drei davon an; der Boss fährt immer im
  letzten Saisonrennen und sonst mit 35 % Wahrscheinlichkeit.
- Punkte nach Platz: 10, 6, 3, 1. Wer am Saisonende unter den ersten zwei (`PROMOTE`) der Tabelle
  steht, steigt auf. Sonst beginnt die Saison derselben Liga von vorn, Geld und Ausrüstung bleiben.
- Nach der Höllenliga folgt das Finale: ein Rennen auf dem Ölfeld allein gegen den Gehörnten. Eine
  Niederlage kann beliebig oft wiederholt werden. Danach kann man in der Höllenliga weiterfahren.
- `Game.apply_campaign_result(reihenfolge, im_ziel)` bucht alles und setzt `message` für die Werkstatt.

## Mehrspieler

### Splitscreen

`main.gd` legt bei zwei lokalen Spielern ein `HBoxContainer` mit zwei `SubViewportContainer`n an.
Beide `SubViewport`s teilen sich die `world_2d` des Hauptfensters, sehen also dieselbe Spielwelt.
Das Rennen erzeugt für jeden lokalen Wagen eine **Ansicht** (`race.views`) aus eigener `Camera2D` und
eigenem HUD und hängt sie in den jeweiligen Viewport. Kamerawackeln, schwebende Texte und Log-Zeilen
gehen nur an die Ansicht des betroffenen Wagens. Nur das HUD von Spieler 1 reagiert auf die Pausetaste.

### Netzwerk

Der Host ist **autoritativ**: Nur er simuliert Physik, KI, Schaden und Pickups. Clients sind reine Anzeige.

1. **Start:** `Net.start_race()` schickt die Konfiguration an alle (`_begin`). Jeder baut das Rennen;
   Clients melden sich mit `net_ready`. Der Host wartet höchstens 12 s auf alle, dann beginnt der Countdown.
2. **Eingabe:** Der Wagen eines Clients liest dort die Tasten und schickt sie jeden Physikschritt per
   `net_input` (unzuverlässig) an den Host. Dort übernimmt `car._remote_input()` sie wie eine eigene Eingabe.
3. **Zustand:** Jeden zweiten Physikschritt schickt der Host ein `PackedFloat32Array` mit 14 Werten pro
   Wagen (`net_snapshot`): Position, Drehung, Tempo, Panzerung, Nitro, Minen, Runde, Stützpunkt,
   Statusbits, Platz, Abschüsse. Auf dem Client gleitet `car._puppet()` weich zum neuen Zustand.
4. **Ereignisse:** Alles Sichtbare und Hörbare läuft über `race.ev(art, argumente, für_wagen)`.
   Offline wird es direkt angezeigt; der Host zeigt es selbst an und schickt es per `net_event` an die
   Clients. Clients erzeugen nie selbst Ereignisse.

| Ereignis | Wirkung |
|---|---|
| `explosion`, `sparks`, `float`, `sfx`, `shake` | Effekte, Texte, Klänge, Kamerawackeln |
| `log`, `big` | Log-Zeile bzw. großer Text im HUD |
| `results` | Ergebnisfenster (beendet das Rennen auch beim Client) |
| `shot` | Client: Geschoss nur zur Anzeige (`visual_only`) |
| `pickup_add`, `mine_add`, `fire_add`, `obj_del` | Client: Pickups, Minen und Feuer anlegen oder entfernen (über `net_id`) |
| `destroyed` | Client: Wagen wird zum Wrack |

Verlässt ein Client das Rennen oder bricht die Verbindung ab, scheidet sein Wagen beim Host aus
(`on_peer_left`). Verliert ein Client den Host, kehrt er ins Hauptmenü zurück.

## Strecken (`track.gd`)

Eine Strecke ist eine **geschlossene Liste von Kontrollpunkten**. Daraus entsteht:

1. ein Catmull-Rom-Spline mit 16 Punkten pro Abschnitt (`_spline`),
2. eine Neuverteilung auf gleichmäßige 40 px Abstand (`_resample`), die Mittellinie `path`,
3. Normalen je Stützpunkt, daraus Fahrbahnränder, Kollisionswände (`ConcavePolygonShape2D`) und Zeichnung.

Die Fahrbahn ist 230 px breit. Damit die Ränder nicht ineinanderklappen, muss der Kurvenradius überall
**mindestens 150 px** betragen. Nicht benachbarte Streckenteile brauchen **mindestens 330 px** Abstand
zueinander. `tools/check_tracks.gd` prüft beides.

**Umgebungen** (`THEMES`) legen Bodenfarben, Deko-Auswahl, Deko-Menge und Ölflecken fest:
`sand`, `salt`, `canyon`, `junk`, `oil`. Die Deko wird mit einem festen Seed pro Strecke gewürfelt
und sieht deshalb jedes Mal gleich aus.

Mitgelieferte Strecken: Staubschüssel, Knochenpass, Rostkessel, Salzpfanne, Rote Schlucht, Schrottplatz, Ölfeld.

## Sound (`sfx.gd`)

Alle Klänge entstehen in `_build()` aus zwei Generatoren:

- `_gen(dauer, f0, f1, ton, rauschen, abklingen, tiefpass, anstieg, welle)`: ein Ton mit
  exponentiellem Frequenzverlauf, gemischt mit tiefpassgefiltertem Rauschen. Daraus entstehen Schüsse,
  Explosionen, Treffer und Aufpralle.
- `_notes(frequenzen, dauern, welle, abklingen)`: kurze Melodien im Retro-Stil für Pickups, Beute, Countdown und Ziel.

Motor und Reifen sind Schleifen. Ihre Länge ist ein ganzzahliges Vielfaches aller enthaltenen
Perioden, deshalb gibt es an der Nahtstelle kein Knacken. Die Motor-Tonhöhe folgt dem Tempo und dem Chassis.

## Benutzeroberfläche

- **Hauptmenü (`menu.gd`):** Kampagne fortsetzen oder neu beginnen, Splitscreen, Netzwerkspiel, Beenden.
- **Werkstatt (`garage.gd`):** Ausrüstungsplätze, Kofferraum, Schwarzmarkt mit Ligatabelle und
  Infospalte mit Wagen- und Streckenvorschau des nächsten Rennens. Nachrichten der Rennleitung
  (Liga-Intro, Aufstieg, Finale) erscheinen als Fenster. Ist ein Teil gewählt, zeigt die Infospalte den Tooltip und mit
  `Items.compare_bbcode()` die Wertänderung beim Ausrüsten.
- **Lobbys (`split_lobby.gd`, `net_lobby.gd`):** Wagen und Waffe je Spieler, Strecke, Runden und
  Zahl der KI-Gegner. Im Netzwerk wählt nur der Host die Renneinstellungen.
- **HUD (`hud.gd`):** CanvasLayer mit `PROCESS_MODE_ALWAYS`, damit Pause und Ergebnis auch bei
  angehaltenem Spiel bedienbar sind. Jedes HUD folgt seinem Wagen (`car`). Im Netzwerkspiel hält die
  Pause das Spiel nicht an, sie öffnet nur das Menü. Die Anker setzt `_anchor()`, sodass das Layout bei jeder Fenstergröße passt.

## Werkzeuge (`tools/`)

| Datei | Aufruf | Zweck |
|---|---|---|
| `check_scripts.gd` | `godot --headless --path . --script res://tools/check_scripts.gd` | kompiliert alle Skripte und meldet Fehler |
| `check_tracks.gd` | `godot --headless --path . --script res://tools/check_tracks.gd` | prüft Kurvenradien und Abstände aller Strecken |
| `smoke_test.gd` | `godot --headless --path . --fixed-fps 60 --script res://tools/smoke_test.gd` | fährt Kampagnenrennen und ein Splitscreen-Rennen per Autopilot |
| `net_test.gd` | zwei Prozesse: `… --max-fps 60 --script res://tools/net_test.gd -- host` bzw. `-- client` | Netzwerkrennen zweier Instanzen über localhost |
| `screenshots.gd` | `godot --path . --fixed-fps 60 --script res://tools/screenshots.gd` | erzeugt `docs/screenshots/*.png` |
| `logo.gd` | `godot --path . --script res://tools/logo.gd` | erzeugt `docs/logo.png` und `icon.png` |
| `gen_docs.py` | `python3 tools/gen_docs.py` | erzeugt `docs/html/index.html` aus dieser Datei und den Code-Kommentaren |

## Erweitern

**Neue Strecke:** In `track.gd` einen Eintrag zu `TRACKS` hinzufügen. Der Eintrag braucht Name,
Umgebung, Beschreibung und Kontrollpunkte. Die Punkte laufen im Uhrzeigersinn und haben etwa 400–800 px
Abstand. Gestartet wird bei Punkt 0 in Richtung Punkt 1, die Startgerade sollte also gerade sein.
Danach `check_tracks.gd` ausführen.

**Neues Unikat:** Einen Eintrag zu `Items.UNIQUES` hinzufügen. Für einen neuen Spezialeffekt einen
Text in `SPECIALS` ergänzen und die Wirkung dort einbauen, wo die anderen Effekte abgefragt werden
(`"name" in stats["specials"]`).

**Neuer Affix-Wert:** Eintrag in `STAT_INFO` (Bezeichnung, Einheit, Wertebereich, Präfix, Suffix,
Nachkommastellen) und in `BASE_STATS`. Dann den Wert in `SLOT_AFFIXES` freischalten und dort verwenden,
wo er wirken soll. Für die Anzeige zusätzlich in `SUMMARY_KEYS` und `SUMMARY_LABELS` eintragen.

**Neuer Wagentyp:** Eintrag in `Items.CHASSIS` und ein Zweig im `match kind` von `car_art.gd`.

**Neue Liga oder neuer Fahrer:** Fahrer in `Campaign.DRIVERS` (Farbe, Chassis), Liga in
`Campaign.LEAGUES` (Name, Stufe, Faktoren, Streckenfolge, Boss, Rivalen, Intro-Text).

**Neues Netzwerk-Ereignis:** In `race._apply_ev()` einen Zweig ergänzen und es mit `race.ev()` auslösen.
Argumente müssen von Godot serialisierbar sein (Zahlen, Strings, Vektoren, Farben, Arrays, Dictionaries),
also keine Nodes; Wagen werden über ihren Index `idx` übergeben.

**Neuer Sound:** In `Sfx._build()` erzeugen, Lautstärke in `VOLUME` eintragen und an der passenden Stelle `Sfx.play(...)` aufrufen.

## Bekannte Grenzen

- Die KI weicht Minen und Feuer nicht aus.
- Im Netzwerk sieht der Client seinen eigenen Wagen mit der Verzögerung eines Hin- und Rückwegs
  (keine Vorhersage). Im Heimnetz fällt das kaum auf, über weite Strecken schon.
- Kein Verbindungsaufbau durch NAT hindurch: Für Spiele über das Internet muss der Host den Port freigeben.
- Mitspieler, die während eines Rennens beitreten, warten in der Lobby auf das nächste.
- Die Fahrphysik ist bildratenabhängig angelegt. Mit festen 60 Physik-Ticks (Godot-Standard) ist das unproblematisch.
