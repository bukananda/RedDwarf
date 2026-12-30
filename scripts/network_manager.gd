extends Node

## Manages multiplayer session setup (ENet for local/LAN dev, Offline for solo).
## Kept isolated from gameplay so online Room Code (EOS / Relay) can be plugged in later.

signal connection_succeeded
signal connection_failed
signal server_disconnected

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func start_solo() -> void:
	disconnect_game()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	connection_succeeded.emit()


func host_game(port: int = DEFAULT_PORT, max_players: int = MAX_PLAYERS) -> Error:
	disconnect_game()
	var clamped_players := clampi(max_players, 1, MAX_PLAYERS)
	var max_clients := maxi(1, clamped_players - 1)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_clients)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	connection_succeeded.emit()
	return OK


func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
	disconnect_game()
	var clean_address := address.strip_edges()
	if clean_address.is_empty():
		clean_address = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func disconnect_game() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null


func _on_connected_to_server() -> void:
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	disconnect_game()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	disconnect_game()
	server_disconnected.emit()
