extends Node
## Online co-op (autoload "Net"), Godot high-level multiplayer over ENet.
##
## Model: the HOST is authoritative for the shared world - room fights,
## enemies (AI, HP, deaths), enemy bullets, pickups, pedestals, chests,
## floor flow. Every machine generates the same floor from the run seed.
## Each machine owns its own player(s): movement, aim, bullets and taking
## damage are simulated locally and mirrored to others, so controls feel
## instant. Damage a client deals to an enemy is sent to the host, which
## owns the one shared HP pool - two players' hits add up, and a kill is a
## kill for everyone.
##
## Offline (solo / couch co-op) every helper here is a cheap no-op.

signal lobby_changed
signal connected
signal connection_failed(reason: String)
signal disconnected(reason: String)

enum Mode { OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 7777
## Room codes: Crockford base 32 (no I, L, O or U to misread).
const CODE_ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const MAX_PLAYERS := 4
const SNAPSHOT_RATE := 20.0

var mode := Mode.OFFLINE
## peer_id -> { "name": String, "character": String, "skin": String, "finish": String, "ready": bool }
var lobby := {}
var player_name := "Player"

var _snapshot_timer := 0.0
var _bullet_batch: Array = []
## Messages that arrived before the game scene was ready.
var _queue: Array = []
var _state_dirty := {}
var _state_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void:
		_reset()
		connection_failed.emit("Could not reach the host."))
	multiplayer.server_disconnected.connect(func() -> void:
		var was_playing := Run.active
		_reset()
		disconnected.emit("The host left the game.")
		if was_playing:
			Run.active = false
			SceneFader.change_scene("res://scenes/main_menu.tscn"))


func is_online() -> bool:
	return mode != Mode.OFFLINE


func is_authority() -> bool:
	return mode != Mode.CLIENT


func my_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


# --- Lobby -----------------------------------------------------------------------

func host(port := DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	lobby = { 1: { "name": player_name, "character": "ninja", "skin": String(Profile.skin_of(&"ninja")), "finish": String(Profile.finish_of(&"ninja")), "ready": true } }
	lan_code = encode(lan_ip(), port)
	room_code = ""
	lobby_changed.emit()
	_open_router_port(port)
	return OK


func join(address: String, port := DEFAULT_PORT) -> Error:
	# A room code, or a plain "ip" / "ip:port".
	var target := decode(address)
	if target.is_empty():
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	# A bare IP uses the port asked for; a code or "ip:port" carries its own.
	var target_port: int = port if address.count(".") == 3 and not address.contains(":") else int(target[1])
	var err := peer.create_client(String(target[0]), target_port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	lobby = {}
	return OK


func leave() -> void:
	_reset()


func _reset() -> void:
	_close_router_port()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFFLINE
	lobby = {}
	_queue.clear()
	_bullet_batch.clear()
	lobby_changed.emit()


## My pick in the lobby: hero plus my look for it (from my own Profile).
func set_character(character: StringName) -> void:
	var skin := String(Profile.skin_of(character))
	var finish := String(Profile.finish_of(character))
	if mode == Mode.HOST:
		lobby[1].character = String(character)
		lobby[1].skin = skin
		lobby[1].finish = finish
		_broadcast_lobby()
	elif mode == Mode.CLIENT:
		_register.rpc_id(1, player_name, String(character), skin, finish)


func _on_connected() -> void:
	_register.rpc_id(1, player_name, "ninja", String(Profile.skin_of(&"ninja")), String(Profile.finish_of(&"ninja")))
	connected.emit()


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	if mode == Mode.HOST:
		lobby.erase(id)
		_broadcast_lobby()
	var game := _game()
	if game:
		game.call(&"net_peer_left", id)


@rpc("any_peer", "reliable")
func _register(display_name: String, character: String, skin: String, finish: String) -> void:
	if mode != Mode.HOST or Run.active:
		return
	var id := multiplayer.get_remote_sender_id()
	lobby[id] = { "name": display_name.substr(0, 16), "character": character, "skin": skin, "finish": finish, "ready": true }
	_broadcast_lobby()


func _broadcast_lobby() -> void:
	_lobby_update.rpc(lobby)
	lobby_changed.emit()


@rpc("authority", "reliable")
func _lobby_update(data: Dictionary) -> void:
	lobby = data
	lobby_changed.emit()


## Host: start the run for everyone in the lobby.
func start_run() -> void:
	if mode != Mode.HOST:
		return
	var ids := lobby.keys()
	ids.sort()
	var entries := []
	for id in ids:
		entries.append({ "character": lobby[id].character, "peer": id, "name": lobby[id].name,
			"skin": lobby[id].get("skin", "classic"), "finish": lobby[id].get("finish", "standard") })
	_start.rpc(randi(), entries, Profile.locked_ids(), Run.descent)


@rpc("authority", "call_local", "reliable")
func _start(seed_value: int, entries: Array, locked: Array = [], descent := 0) -> void:
	_queue.clear()
	Run.delete_save()
	Run.descent = descent
	Run.start_new(entries, seed_value, locked)
	SceneFader.change_scene("res://scenes/game.tscn", 0.6)


# --- Message plumbing ----------------------------------------------------------

func _game() -> Node:
	return get_tree().get_first_node_in_group(&"game") if is_inside_tree() else null


## Runs `method` on the Game, or queues it until the floor is built.
func _deliver(method: StringName, args: Array) -> void:
	var game := _game()
	if game and game.get(&"net_ready"):
		game.callv(method, args)
	else:
		_queue.append([method, args, Run.floor_number])


## Called by Game once its rooms and players exist.
func flush_queue() -> void:
	var game := _game()
	var pending := _queue
	_queue = []
	for entry in pending:
		if entry[2] == Run.floor_number and game:
			game.callv(entry[0], entry[1])


func _physics_process(delta: float) -> void:
	if not is_online() or not Run.active:
		return
	var game := _game()
	if game == null or not game.get(&"net_ready"):
		return
	_snapshot_timer -= delta
	if _snapshot_timer <= 0.0:
		_snapshot_timer = 1.0 / SNAPSHOT_RATE
		for player in game.get(&"players"):
			if player.is_local and is_instance_valid(player):
				_rx_player.rpc(player.state.index, player.global_position, player.gun.aim_angle, player.velocity / maxf(1.0, player.stat(Stats.Stat.MOVE_SPEED)), player.cell)
		if mode == Mode.HOST:
			for snapshot in game.call(&"net_enemy_snapshots"):
				_rx_enemies.rpc(snapshot[0], snapshot[1])
	if mode == Mode.HOST and not _bullet_batch.is_empty():
		_rx_bullets.rpc(_bullet_batch)
		_bullet_batch = []
	# Inventory / health of local players, at most 10x a second.
	_state_timer -= delta
	if _state_timer <= 0.0 and not _state_dirty.is_empty():
		_state_timer = 0.1
		for index in _state_dirty:
			if index < Run.players.size():
				_rx_state.rpc(index, Run.players[index].to_dict())
		_state_dirty.clear()


# --- Players (every machine -> everyone) -------------------------------------------

func mark_state_dirty(index: int) -> void:
	if is_online():
		_state_dirty[index] = true


@rpc("any_peer", "unreliable_ordered")
func _rx_player(index: int, pos: Vector2, aim: float, move: Vector2, cell: Vector2i) -> void:
	_deliver(&"net_player", [index, pos, aim, move, cell])


@rpc("any_peer", "reliable")
func _rx_state(index: int, data: Dictionary) -> void:
	_deliver(&"net_state", [index, data])


func player_event(index: int, kind: String, data: Dictionary) -> void:
	if is_online():
		_rx_player_event.rpc(index, kind, data)


@rpc("any_peer", "reliable")
func _rx_player_event(index: int, kind: String, data: Dictionary) -> void:
	_deliver(&"net_player_event", [index, kind, data])


## Cosmetic copy of a local player's volley for everyone else.
func shot(index: int, data: Dictionary) -> void:
	if is_online():
		_rx_shot.rpc(index, data)


@rpc("any_peer", "unreliable_ordered")
func _rx_shot(index: int, data: Dictionary) -> void:
	_deliver(&"net_shot", [index, data])


## Bombs and other things a player drops into the world.
func world_event(kind: String, data: Dictionary) -> void:
	if is_online():
		_rx_world_event.rpc(kind, data)


@rpc("any_peer", "reliable")
func _rx_world_event(kind: String, data: Dictionary) -> void:
	_deliver(&"net_world_event", [kind, data])


# --- Host -> clients ---------------------------------------------------------------

## Host only: replicate a world event to clients (call_local = false).
func broadcast(method: StringName, args: Array) -> void:
	if mode == Mode.HOST:
		_rx_host.rpc(method, args)


@rpc("authority", "reliable")
func _rx_host(method: StringName, args: Array) -> void:
	# Only whitelisted net_ handlers can be reached.
	if String(method).begins_with("net_"):
		_deliver(method, args)


## Host only: reply to one client.
func send_to(peer: int, method: StringName, args: Array) -> void:
	if mode != Mode.HOST:
		return
	if peer == 1:
		_deliver(method, args)
	else:
		_rx_host.rpc_id(peer, method, args)


## Host: queue an enemy bullet for this frame's batch.
func enemy_bullet(from: Vector2, angle: float, speed: float, style: String, extra: Dictionary) -> void:
	if mode == Mode.HOST:
		_bullet_batch.append([from, angle, speed, style, extra])


@rpc("authority", "unreliable_ordered")
func _rx_enemies(cell: Vector2i, data: Array) -> void:
	_deliver(&"net_enemies", [cell, data])


@rpc("authority", "reliable")
func _rx_bullets(batch: Array) -> void:
	_deliver(&"net_bullets", [batch])


# --- Clients -> host (requests) ----------------------------------------------------

## Client: ask the host to do something with the shared world. On the host
## (and offline) the request runs immediately.
func request(method: StringName, args: Array) -> void:
	if mode == Mode.CLIENT:
		_rq.rpc_id(1, method, args)
	else:
		var game := _game()
		if game:
			game.callv(method, [1] + args)


@rpc("any_peer", "reliable")
func _rq(method: StringName, args: Array) -> void:
	if mode != Mode.HOST or not String(method).begins_with("rq_"):
		return
	_deliver(method, [multiplayer.get_remote_sender_id()] + args)


# --- Router port (UPnP) --------------------------------------------------------------
# The host asks the home router to forward the game port automatically, so
# friends can join over the internet without manual port forwarding (works
# on most home routers that have UPnP switched on). Runs on a thread: the
# router search takes a second or two. Skipped in headless tests.

signal router_port_result(external_address: String)

## The address friends can join from the internet ("" = not known).
var external_address := ""
var _upnp: UPNP
var _upnp_thread: Thread
var _mapped_port := 0


func _open_router_port(port: int) -> void:
	external_address = ""
	if DisplayServer.get_name() == "headless" or _upnp_thread != null:
		return
	_upnp_thread = Thread.new()
	_upnp_thread.start(_upnp_work.bind(port))


func _upnp_work(port: int) -> void:
	var upnp := UPNP.new()
	var result := ""
	if upnp.discover(2000, 2) == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() and upnp.get_gateway().is_valid_gateway():
		if upnp.add_port_mapping(port, port, "Below the Surface", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
			result = upnp.query_external_address()
			_upnp = upnp
			_mapped_port = port
	_upnp_finished.call_deferred(result)


func _upnp_finished(address: String) -> void:
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	external_address = address
	room_code = encode(address, _mapped_port) if address != "" else ""
	router_port_result.emit(address)
	lobby_changed.emit()


func _close_router_port() -> void:
	room_code = ""
	lan_code = ""
	if _upnp and _mapped_port > 0:
		_upnp.delete_port_mapping(_mapped_port, "UDP")
	_upnp = null
	_mapped_port = 0
	external_address = ""


func _exit_tree() -> void:
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	_close_router_port()


# --- Room codes (from Hide iT) --------------------------------------------------------
# An IPv4 address and port packed into 10 characters (XXXXX-XXXXX), so the
# host sends a short code instead of an address. room_code works over the
# internet (once UPnP opened the router); lan_code works on the same Wi-Fi,
# or across the internet through a VPN such as Tailscale or ZeroTier.

var room_code := ""
var lan_code := ""


static func encode(ip: String, port: int) -> String:
	var parts := ip.split(".")
	if parts.size() != 4:
		return ""
	var value := 0
	for p in parts:
		value = (value << 8) | (int(p) & 255)
	value = (value << 16) | (port & 65535)
	var text := ""
	for i in 10:
		text = CODE_ALPHABET[value & 31] + text
		value >>= 5
	return text.substr(0, 5) + "-" + text.substr(5)


## A room code, or "ip" / "ip:port". Returns [ip, port], or [] if neither.
static func decode(code: String) -> Array:
	var clean := code.strip_edges().to_upper()
	if clean.count(".") == 3:
		var bits := clean.split(":")
		return [bits[0], int(bits[1]) if bits.size() > 1 else DEFAULT_PORT]
	if clean == "LOCALHOST":
		return ["127.0.0.1", DEFAULT_PORT]
	clean = clean.replace("-", "").replace(" ", "").replace("O", "0").replace("I", "1").replace("L", "1")
	if clean.length() != 10:
		return []
	var value := 0
	for ch in clean:
		var digit := CODE_ALPHABET.find(ch)
		if digit < 0:
			return []
		value = (value << 5) | digit
	var port := value & 65535
	value >>= 16
	return ["%d.%d.%d.%d" % [(value >> 24) & 255, (value >> 16) & 255, (value >> 8) & 255, value & 255], port]


## This machine's address on the local network.
static func lan_ip() -> String:
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and (address.begins_with("192.168.") or address.begins_with("10.") or address.begins_with("172.")):
			return address
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254"):
			return address
	return "127.0.0.1"
