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
	var room: Node2D = game.call(&"room_node", fight)
	# Mid-fight: P2 walks into the shut door from outside and joins in.
	var join_dir := Geo.OFFSETS.find(fight - FloorMap.START)
	if join_dir >= 0 and room.get(&"combat"):
		var start_room: Node2D = game.call(&"room_node", FloorMap.START)
		var door: Door = start_room.call(&"get_door", join_dir)
		var step := Vector2(Geo.OFFSETS[join_dir])
		_check(door.info.combat > 0 and not door.info.is_open(), "the fight shuts the doorway")
		# The doorway is passable from outside (to join), but shots from the
		# fight never leak through it into the next room.
		var inner: Door = room.call(&"get_door", Geo.opposite(join_dir))
		var leaks := 0
		var shots: Array = []
		for i in 5:
			var from := inner.global_position + step * 36.0 + step.orthogonal() * (i - 2) * 5.0
			shots.append(EnemyBullet.fire(from, (-step).angle(), 130.0))
		await _frames(60)
		for shot in shots:
			if is_instance_valid(shot) and shot.is_in_group(&"enemy_bullets") and Geo.cell_at(shot.global_position) != fight:
				leaks += 1
		_check(leaks == 0, "enemy shots stay in the fight room (%d leaked)" % leaks)
		players[1].call(&"place_at", door.global_position - step * 22.0)
		for i in 40:
			if players[1].cell == fight:
				break
			players[1].velocity = step * 80.0
			players[1].global_position += step * 1.5
			await _frames(1)
		await _frames(30)
		_check(players[1].cell == fight, "P2 joins the fight through the shut door")
		_check(room.get(&"combat"), "the fight goes on with both inside")
		var inside: Door = room.call(&"get_door", Geo.opposite(join_dir))
		_check(inside != null and not inside.info.is_open(), "the door stays shut from the inside")
	# P1 clears the room; it's cleared for both.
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
	# Revive: P2 goes down, P1 stands beside them until they get back up.
	players[1].get(&"state").hp = 0
	players[1].call(&"_die")
	await _frames(10)
	_check(not players[1].call(&"is_alive"), "P2 is downed")
	players[0].call(&"place_at", players[1].global_position + Vector2(8, 0))
	for i in 30:
		if players[1].call(&"is_alive"):
			break
		await _frames(15)
	_check(players[1].call(&"is_alive"), "P1 revives P2 by standing beside them")
	_check(int(players[1].get(&"state").hp) >= 2, "revived with a heart")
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
