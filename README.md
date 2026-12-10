<p align="center"><img src="docs/logo.png" alt="Teufelswagen" width="720"></p>

**Teufelswagen** ist ein Draufsicht-Rennspiel in Godot 4.7: Wüstenrennen mit Maschinengewehren,
Minen, Nitro und Beute im Diablo-Stil. Fahr dich durch vier Ligen nach oben, zerleg die Konkurrenz,
plündere ihre Wracks und tritt am Ende gegen den Gehörnten an. Allein, zu zweit am geteilten
Bildschirm oder mit bis zu vier Leuten im Netzwerk.

Alle Grafiken werden per Code gezeichnet, alle Klänge zur Laufzeit synthetisiert. Es gibt keine Assets.

<p align="center">
  <img src="docs/screenshots/rennen_rote_schlucht.png" width="49%">
  <img src="docs/screenshots/werkstatt.png" width="49%">
  <img src="docs/screenshots/splitscreen.png" width="49%">
  <img src="docs/screenshots/rennen_oelfeld.png" width="49%">
</p>

## Starten

[Godot 4.7](https://godotengine.org/) installieren, dann:

```sh
godot --path .
```

oder das Projekt im Godot-Editor öffnen und F5 drücken.

## Spielmodi

- **Kampagne:** Schrottliga, Blechliga, Stahlliga, Höllenliga mit je vier Rennen und einem Boss.
  Die ersten zwei der Tabelle steigen auf. Am Ende wartet das Teufelsrennen. Zwischen den Rennen
  rüstest du in der Werkstatt auf, kaufst neue Wagen und verkaufst Schrott. Der Stand wird automatisch gespeichert.
- **Splitscreen:** Zwei Spieler an einem Rechner, wahlweise mit KI-Gegnern.
- **Netzwerk:** Bis zu vier Spieler; einer hostet (UDP-Port 24680), die anderen treten über die IP-Adresse bei.

## Steuerung

| | Solo / Netzwerk | Splitscreen Spieler 1 | Splitscreen Spieler 2 | Gamepad |
|---|---|---|---|---|
| Fahren | WASD oder Pfeile | WASD | Pfeile | RT / LT, Stick |
| Schießen | Leertaste | Leertaste | rechte Strg | A |
| Mine | E oder Strg | E | rechte Shift | B |
| Nitro | Shift | linke Shift | Enter | X oder RB |
| Pause | Esc | Esc | | Start |

**M** schaltet den Ton stumm.

## Inhalt

- 7 Strecken in fünf Umgebungen: Staubschüssel, Knochenpass, Rostkessel, Salzpfanne, Rote Schlucht, Schrottplatz, Ölfeld
- 5 Wagentypen: Rostlaube, Sandfloh, Ackergaul, Leichenwagen, Monstertruck
- 3 Waffentypen, 6 Ausrüstungsplätze, Teile in vier Seltenheitsstufen mit zufälligen Affixen und legendären Unikaten

## Dokumentation

- [Code-Dokumentation (deutsch)](docs/CODE_DOKU.md)
- HTML-Referenz aller Skripte: `docs/html/index.html` (neu erzeugen mit `python3 tools/gen_docs.py`)

## Lizenz

[MIT](LICENSE)
