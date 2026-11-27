extends Node
## Couch co-op test (headless):
##   godot --headless --path . res://tests/couch_test.tscn
## Two local players: split-screen turns on when they're in different rooms
## and off when they meet; rooms are shared (one clears it for both); the
## boss door waits for both; both descend together.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("[couch] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.start_new([{ "character": "ninja", "device": -1 }, { "character": "sorcerer", "device": 0 }], 777)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	var players: Array = game.get(&"players")
	_check(players.size() == 2 and players[0].is_local and players[1].is_local, "two local players")
	_check(not PlayerInput.keyboard_uses_pad0, "pad 0 belongs to P2, not the keyboard player")
	_check((game.get(&"_split_views") as Array).size() == 2, "two split-screen panes prepared")
	for p in players:
		p.set(&"_iframes", 99999.0)
	await _frames(10)
	_check(not game.get(&"_split_active"), "shared view while together")
	var map: FloorMap = game.get(&"map")
	var fight := Vector2i(-99, -99)
	for dir in 4:
		var door := map.door_between(FloorMap.START, dir)
		if door and not door.hidden and map.rooms[FloorMap.START + Geo.OFFSETS[dir]].type == "normal":
			fight = FloorMap.START + Geo.OFFSETS[dir]
	if fight == Vector2i(-99, -99):
		for cell in map.rooms:
			if map.rooms[cell].type == "normal":
				fight = cell
	game.call(&"_enter_room", players[0], fight, Geo.Dir.DOWN)
	await _frames(40)
	_check(game.get(&"_split_active"), "split-screen when players are in different rooms")
	# P1 clears the room; it's cleared for both.
	var room: Node2D = game.call(&"room_node", fight)
	for attempt in 40:
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if node.get(&"room") == room and node.call(&"can_be_hit"):
				node.call(&"take_damage", 60.0, Vector2.ZERO, false, players[0])
		if map.rooms[fight].cleared:
			break
		await _frames(15)
	_check(map.rooms[fight].cleared, "P1 cleared the room")
	game.call(&"_enter_room", players[1], fight, Geo.Dir.DOWN)
	await _frames(40)
	_check(not room.get(&"combat"), "P2 walks into an already-cleared room")
	_check(not game.get(&"_split_active"), "back to one view when they meet")
	# Boss gate: shut with only P1 there, open with both.
	var boss_room: Node2D = game.call(&"room_node", map.boss_cell)
	var gate: Door = null
	for dir in 4:
		var door: Door = boss_room.call(&"get_door", dir)
		if door and door.info.kind == "boss":
			gate = door
	_check(gate != null, "boss room has a boss door")
	if gate:
		var outside := gate.global_position + Vector2(Geo.OFFSETS[gate.dir]) * 30.0
		players[0].set(&"cell", Geo.cell_at(outside))
		players[0].call(&"place_at", outside)
		players[0].set(&"cell", Geo.cell_at(outside))
		players[1].set(&"cell", FloorMap.START)
		players[1].call(&"place_at", Geo.room_center(FloorMap.START))
		await _frames(10)
		_check(gate.info.gate_closed, "boss door shut while P2 is elsewhere")
		players[1].set(&"cell", Geo.cell_at(outside))
		players[1].call(&"place_at", outside + Vector2(8, 0))
		players[1].set(&"cell", Geo.cell_at(outside))
		await _frames(10)
		_check(not gate.info.gate_closed, "boss door opens with everyone there")
	print("COUCH RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
