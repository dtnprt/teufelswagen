extends Node
## Autoload "Net": Netzwerkspiel über ENet (UDP). Ein Spieler hostet, bis zu drei treten bei.
## Verwaltet die Lobby (Spielerliste mit Name, Wagen und Waffe) und verteilt den Rennstart.
## Das Rennen selbst synchronisiert race.gd (Host rechnet, Clients zeigen an).

signal roster_changed
signal race_requested(cfg: Dictionary)
signal connection_failed
signal connection_lost
signal joined

const PORT := 24680
const MAX_CLIENTS := 3
## Lackfarben der menschlichen Spieler in Beitrittsreihenfolge.
const COLORS := [Color(0.86, 0.45, 0.12), Color(0.2, 0.55, 0.85), Color(0.3, 0.7, 0.3), Color(0.85, 0.75, 0.2)]

## Spielerliste: Peer-ID → {"name", "chassis", "weapon"}.
var players: Dictionary = {}
var my_name := "Fahrer"
var my_chassis := "rostlaube"
var my_weapon := "MG"


## Verbindet die Signale der MultiplayerAPI.
func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_lost)


## Läuft gerade ein Netzwerkspiel (als Host oder Client)?
func active() -> bool:
	return multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


## Ist diese Maschine der Host?
func is_host() -> bool:
	return active() and multiplayer.is_server()


## Eigene Lobby-Angaben.
func my_info() -> Dictionary:
	return {"name": my_name, "chassis": my_chassis, "weapon": my_weapon}


## Startet einen Server auf `port`. Gibt einen Godot-Fehlercode zurück (OK = 0).
func host(port: int = PORT) -> int:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players = {1: my_info()}
	roster_changed.emit()
	return OK


## Verbindet sich mit einem Host. Das Ergebnis kommt über `joined` oder `connection_failed`.
func join(address: String, port: int = PORT) -> int:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


## Verlässt das Netzwerkspiel und schließt die Verbindung.
func leave() -> void:
	if active():
		multiplayer.multiplayer_peer.close()
	_reset()


## Zurück in den Offline-Zustand.
func _reset() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	roster_changed.emit()


## Eigene Angaben geändert (Name, Wagen, Waffe): an den Host melden bzw. als Host verteilen.
func update_me() -> void:
	if not active():
		return
	if is_host():
		players[1] = my_info()
		_sync_roster.rpc(players)
	else:
		_register.rpc_id(1, my_info())


## Client: Verbindung kam nicht zustande.
func _on_failed() -> void:
	_reset()
	connection_failed.emit()


## Client: Host ist weg.
func _on_lost() -> void:
	_reset()
	connection_lost.emit()


## Client: erfolgreich verbunden, beim Host anmelden.
func _on_connected() -> void:
	_register.rpc_id(1, my_info())
	joined.emit()


## Host: ein neuer Peer ist da; die Anmeldung folgt per _register.
func _on_peer_connected(_id: int) -> void:
	pass


## Host: ein Peer ist weg; aus der Liste nehmen und allen Bescheid geben.
func _on_peer_disconnected(id: int) -> void:
	if is_host():
		players.erase(id)
		_sync_roster.rpc(players)


## Host empfängt Anmeldung oder Änderung eines Clients.
@rpc("any_peer", "call_remote", "reliable")
func _register(info: Dictionary) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	players[id] = {"name": str(info.get("name", "Fahrer")).left(16), "chassis": info.get("chassis", "rostlaube"),
		"weapon": info.get("weapon", "MG")}
	_sync_roster.rpc(players)


## Alle: neue Spielerliste vom Host.
@rpc("authority", "call_local", "reliable")
func _sync_roster(p: Dictionary) -> void:
	players = p
	roster_changed.emit()


## Host: baut die Rennkonfiguration (Menschen plus KI-Auffüllung) und startet überall das Rennen.
func start_race(track: int, laps: int, ai_count: int) -> void:
	if not is_host():
		return
	var entrants := []
	var ids := players.keys()
	ids.sort()
	var i := 0
	for id in ids:
		var p: Dictionary = players[id]
		entrants.append({"name": p["name"], "color": COLORS[i % COLORS.size()], "chassis": p["chassis"],
			"kind": "human", "peer": id, "input": "", "equip": Game.arena_loadout(p["weapon"])})
		i += 1
	entrants.append_array(arena_ai(ai_count))
	# Menschen hinten in die Startaufstellung
	entrants.reverse()
	var cfg := {"mode": "net", "track": track, "laps": laps, "level": 3, "entrants": entrants}
	_begin.rpc(cfg)


## KI-Gegner mit Arena-Ausrüstung für Splitscreen und Netzwerk.
static func arena_ai(count: int) -> Array:
	var Campaign = load("res://scripts/campaign.gd")
	var names: Array = Campaign.DRIVERS.keys()
	names.erase("Der Gehörnte")
	names.shuffle()
	var out := []
	for k in count:
		var d: Dictionary = Campaign.DRIVERS[names[k]]
		out.append({"name": names[k], "color": d["color"], "chassis": d["chassis"], "kind": "ai",
			"equip": Game.arena_loadout(["MG", "Schrotspritze", "Nietkanone"].pick_random()),
			"diff": 0.95, "ai_skill": randf_range(0.92, 1.0)})
	return out


## Alle: Rennen mit dieser Konfiguration starten.
@rpc("authority", "call_local", "reliable")
func _begin(cfg: Dictionary) -> void:
	race_requested.emit(cfg)
