extends Node
## Two-process online co-op test (see tests/net_test.ps1 / README):
##   godot --headless --path . res://tests/net_test.tscn -- role=host port=7791
##   godot --headless --path . res://tests/net_test.tscn -- role=client port=7791
## The host runs the shared world; the client deals the damage, picks up a
## coin and follows into the boss room. Checks: lobby + run start, same
## floor on both machines, player positions mirrored, enemies replicated,
## client damage killing host enemies (shared HP), room clears on both,
## host-owned pickups granted to the client, boss gate + descent together.

var args := {}
var _fails := 0
var role := "host"


func _check(ok: bool, what: String) -> void:
	print("[%s] %s: %s" % [role, "ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	role = args.get("role", "host")
	var port := int(args.get("port", "7791"))
	if role == "host":
		await _host(port)
	else:
		await _client(port)
	print("NET RESULT %s: %s (%d failures)" % [role, "PASS" if _fails == 0 else "FAIL", _fails])
	Net.leave()
	Sound.quit_game(1 if _fails > 0 else 0)


func _wait_until(condition: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if condition.call():
			return true
		await get_tree().physics_frame
		left -= 1.0 / 60.0
	return condition.call()


func _game() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.has_method(&"room_node") and scene.get(&"net_ready") else null


func _signature(game: Node) -> String:
	var map: FloorMap = game.get(&"map")
	var cells := map.rooms.keys()
	cells.sort()
	var parts := []
	for cell in cells:
		parts.append("%s:%s" % [cell, map.rooms[cell].type])
	return str(hash(" ".join(parts)))


# --- Host --------------------------------------------------------------------------

func _host(port: int) -> void:
	Net.player_name = "Host"
	_check(Net.host(port) == OK, "host listening on %d" % port)
	_check(await _wait_until(func() -> bool: return Net.lobby.size() == 2, 20.0), "client joined the lobby")
	Net.lobby[1].character = "samurai"
	await get_tree().create_timer(0.5).timeout
	Net.start_run()
	_check(await _wait_until(func() -> bool: return _game() != null, 15.0), "run started (host)")
	var game := _game()
	if game == null:
		return
	print("FLOOR SIG ", _signature(game))
	var players: Array = game.get(&"players")
	_check(players.size() == 2 and players[0].is_local and not players[1].is_local, "two players, host owns P1")
	var me: Node2D = players[0]
	var buddy: Node2D = players[1]
	me.set(&"_iframes", 99999.0)
	# The client moves its hero; we must see the puppet follow.
	_check(await _wait_until(func() -> bool: return buddy.global_position.distance_to(Geo.room_center(FloorMap.START) + Vector2(60, -30)) < 6.0, 10.0), "client's movement mirrored on host")
	# Walk into a combat room -> enemies spawn for everyone.
	var map: FloorMap = game.get(&"map")
	var fight := _neighbour_of_type(map, FloorMap.START, "normal")
	_check(fight != Vector2i(-99, -99), "a combat room next to the start")
	game.call(&"_enter_room", me, fight, Geo.opposite(Geo.OFFSETS.find(fight - FloorMap.START)))
	var room: Node2D = game.call(&"room_node", fight)
	_check(await _wait_until(func() -> bool: return room.get(&"combat"), 5.0), "fight started on host")
	# The client kills everything (its hits drain the host's HP pool).
	_check(await _wait_until(func() -> bool: return map.rooms[fight].cleared, 30.0), "client's damage cleared the room (shared HP)")
	# A host-owned pickup the client must collect.
	room = game.call(&"room_node", FloorMap.START)
	room.call(&"drop_pickup", "coin5", Geo.room_center(FloorMap.START) + Vector2(-60, 30))
	_check(await _wait_until(func() -> bool: return buddy.get(&"state").coins >= 5, 15.0), "client collected the host's coin (state synced back)")
	# Boss: both players must be in the boss room; then the trapdoor.
	var boss_cell := map.boss_cell
	for door in map.doors.values():
		door.key_locked = false
	game.call(&"_enter_room", me, boss_cell, Geo.Dir.DOWN)
	var boss_room: Node2D = game.call(&"room_node", boss_cell)
	_check(await _wait_until(func() -> bool: return boss_room.get(&"boss") != null, 8.0), "boss spawned")
	_check(await _wait_until(func() -> bool: return buddy.get(&"cell") == boss_cell, 15.0), "client followed into the boss room")
	await get_tree().create_timer(1.8).timeout
	var boss: Node2D = boss_room.get(&"boss")
	if boss and is_instance_valid(boss):
		boss.call(&"apply_damage", 99999.0, false, null)
	_check(await _wait_until(func() -> bool: return map.rooms[boss_cell].cleared, 10.0), "boss room cleared")
	await get_tree().create_timer(2.0).timeout
	Net.request(&"rq_descend", [])
	_check(await _wait_until(func() -> bool: return Run.floor_number == 2 and _game() != null, 15.0), "descended to floor 2 together")
	# Give the client a moment to arrive too.
	await get_tree().create_timer(3.0).timeout


func _neighbour_of_type(map: FloorMap, cell: Vector2i, type: String) -> Vector2i:
	for dir in 4:
		var door := map.door_between(cell, dir)
		var other: Vector2i = cell + Geo.OFFSETS[dir]
		if door and not door.hidden and map.rooms.has(other) and map.rooms[other].type == type:
			return other
	# Any combat room reachable through one more room.
	for c in map.rooms:
		if map.rooms[c].type == type:
			return c
	return Vector2i(-99, -99)


# --- Client ------------------------------------------------------------------------

func _client(port: int) -> void:
	Net.player_name = "Client"
	await get_tree().create_timer(0.8).timeout
	# Join with a room code, like a friend would.
	_check(Net.join(Net.encode("127.0.0.1", port)) == OK, "connecting with a room code")
	_check(await _wait_until(func() -> bool: return Net.lobby.size() == 2, 15.0), "lobby received")
	Net.set_character(&"hunter")
	_check(await _wait_until(func() -> bool: return _game() != null, 25.0), "run started (client)")
	var game := _game()
	if game == null:
		return
	print("FLOOR SIG ", _signature(game))
	var players: Array = game.get(&"players")
	_check(players.size() == 2 and not players[0].is_local and players[1].is_local, "two players, client owns P2")
	_check(Run.players[0].character == &"samurai" and Run.players[1].character == &"hunter", "hero picks from the lobby")
	var me: Node2D = players[1]
	me.set(&"_iframes", 99999.0)
	me.call(&"place_at", Geo.room_center(FloorMap.START) + Vector2(60, -30))
	# Wait for the host to start a fight, then kill everything in it.
	var found_room := []
	var found := await _wait_until(func() -> bool:
		for room in game.call(&"rooms").values():
			if room.get(&"combat"):
				found_room.append(room)
				return true
		return false, 20.0)
	_check(found, "host's fight replicated (doors shut here too)")
	var fight_room: Node2D = found_room[0] if not found_room.is_empty() else null
	if fight_room:
		_check(await _wait_until(func() -> bool: return _count_enemies(fight_room) > 0, 5.0), "enemy puppets spawned on client")
		var cleared := await _wait_until(func() -> bool:
			for node in get_tree().get_nodes_in_group(&"enemies"):
				if node.get(&"room") == fight_room and node.call(&"can_be_hit"):
					node.call(&"take_damage", 25.0, Vector2.ZERO, false, me)
			return fight_room.get(&"info").cleared, 30.0)
		_check(cleared, "room cleared on client after our hits")
	# Grab the coin the host drops in the start room.
	var start: Node2D = game.call(&"room_node", FloorMap.START)
	var found_coin := []
	var appeared := await _wait_until(func() -> bool:
		for child in start.get_children():
			if child is Pickup and child.kind == "coin5" and child.collectable:
				found_coin.append(child)
				return true
		return false, 15.0)
	_check(appeared, "host's pickup appeared on client")
	var coin: Node2D = found_coin[0] if not found_coin.is_empty() else null
	if coin:
		await get_tree().create_timer(0.8).timeout
		me.call(&"place_at", coin.global_position)
		_check(await _wait_until(func() -> bool: return me.get(&"state").coins >= 5, 8.0), "coin granted by host")
	# Follow the host into the boss room.
	var map: FloorMap = game.get(&"map")
	var host_player: Node2D = players[0]
	_check(await _wait_until(func() -> bool: return host_player.get(&"cell") == map.boss_cell, 20.0), "host reached the boss room")
	game.call(&"_enter_room", me, map.boss_cell, Geo.Dir.DOWN)
	var boss_room: Node2D = game.call(&"room_node", map.boss_cell)
	_check(await _wait_until(func() -> bool: return boss_room.get(&"boss") != null, 8.0), "boss puppet on client")
	_check(await _wait_until(func() -> bool: return Run.floor_number == 2 and _game() != null, 30.0), "descended to floor 2 with the host")


func _count_enemies(room: Node2D) -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node.get(&"room") == room:
			count += 1
	return count
