extends Node
## See smoke_run.gd. Lives on the root across scene changes.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.start_new([&"samurai"], 4242)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	for floor_number in range(1, FloorThemes.FLOOR_COUNT + 1):
		var game := get_tree().current_scene
		_check(game != null and game.has_method(&"room_node"), "floor %d: game scene loaded" % floor_number)
		if game == null:
			break
		_check(Run.floor_number == floor_number, "floor number %d (got %d)" % [floor_number, Run.floor_number])
		await _play_floor(game, floor_number)
		if floor_number < FloorThemes.FLOOR_COUNT:
			# Trapdoor -> next floor.
			var waited := 0
			while get_tree().current_scene == game and waited < 600:
				await _frames(1)
				waited += 1
			await _frames(60)
	# Victory -> end screen.
	var waited_end := 0
	while (get_tree().current_scene == null or not get_tree().current_scene.scene_file_path.ends_with("end_screen.tscn")) and waited_end < 900:
		await _frames(1)
		waited_end += 1
	_check(get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("end_screen.tscn"), "reached the end screen")
	_check(Run.outcome == "victory", "run outcome is victory (got '%s')" % Run.outcome)
	_check(not Run.has_save(), "save deleted after the run")
	print("SMOKE RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


func _play_floor(game: Node, floor_number: int) -> void:
	var player: Node2D = game.get(&"players")[0]
	var state: PlayerState = player.get(&"state")
	# Keep the bot alive: lots of hearts and endless i-frames.
	state.max_hp = 24
	state.hp = 24
	player.set(&"_iframes", 99999.0)
	state.keys = 5
	var map: FloorMap = game.get(&"map")
	_check(FileAccess.file_exists(Run.PATH), "floor %d: floor-start save written" % floor_number)
	# Visit rooms in BFS order through real doors (secret last, boss last).
	var order := _bfs(map)
	var items_before := state.items.size() + state.guns.size()
	var previous := FloorMap.START
	for cell in order:
		var info: FloorMap.RoomInfo = map.rooms[cell]
		if info.type == "boss" or info.type == "secret":
			continue
		await _visit(game, player, previous, cell)
		previous = cell
		var room: Node2D = game.call(&"room_node", cell)
		if info.type == "normal":
			_check(room.get(&"combat") or info.cleared, "floor %d: fight started in %s" % [floor_number, cell])
			await _clear_room(room)
			_check(info.cleared, "floor %d: room %s cleared" % [floor_number, cell])
			_check(not room.get(&"combat"), "floor %d: doors reopened in %s" % [floor_number, cell])
		elif info.type == "treasure":
			await _touch_pedestals(room, player)
	_check(state.items.size() + state.guns.size() > items_before, "floor %d: picked up the treasure" % floor_number)
	# Secret room: bomb the wall from the neighbouring room.
	await _find_secret(game, map, player)
	# Boss.
	var boss_cell := map.boss_cell
	var neighbour := FloorMap.START
	for dir in 4:
		var n: Vector2i = boss_cell + Geo.OFFSETS[dir]
		if map.rooms.has(n) and map.door_between(boss_cell, dir) and not map.door_between(boss_cell, dir).hidden:
			neighbour = n
	await _visit(game, player, previous, neighbour)
	await _visit(game, player, neighbour, boss_cell)
	var room: Node2D = game.call(&"room_node", boss_cell)
	await _frames(10)
	var boss: Node2D = room.get(&"boss")
	_check(boss != null, "floor %d: boss spawned" % floor_number)
	await _frames(150)  # let the boss attack a little
	await _clear_room(room)
	# The boss death scene plays in slow motion first; the trapdoor (or
	# the victory) comes after it.
	for wait_i in 40:
		var found := false
		for child in room.get_children():
			if child is Trapdoor:
				found = true
		if found or (room.get(&"boss") == null or not is_instance_valid(room.get(&"boss"))):
			break
		await _frames(15)
	await _frames(30)
	_check(map.rooms[boss_cell].cleared, "floor %d: boss room cleared" % floor_number)
	if floor_number < FloorThemes.FLOOR_COUNT:
		var trapdoor: Node2D = null
		for child in room.get_children():
			if child is Trapdoor:
				trapdoor = child
		_check(trapdoor != null, "floor %d: trapdoor appeared" % floor_number)
		if trapdoor:
			await _frames(40)
			player.call(&"place_at", trapdoor.global_position)
	print("floor %d ok: %d rooms, items %d, guns %d" % [floor_number, map.rooms.size(), state.items.size(), state.guns.size()])


func _visit(game: Node, player: Node2D, from: Vector2i, to: Vector2i) -> void:
	# Teleport next to the right door, then let the real transition run.
	var step := to - from
	var dir := Geo.OFFSETS.find(step)
	if dir < 0:
		dir = Geo.Dir.DOWN
	var map: FloorMap = game.get(&"map")
	var door := map.door_between(to, Geo.opposite(dir))
	if door:
		door.key_locked = false
		door.gate_closed = false
	game.call(&"_enter_room", player, to, Geo.opposite(dir))
	await _frames(30)
	_check(player.get(&"cell") == to, "entered room %s" % to)


func _clear_room(room: Node2D) -> void:
	for attempt in 40:
		var alive := 0
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if node.get(&"room") == room:
				alive += 1
				if node.call(&"can_be_hit"):
					node.call(&"take_damage", maxf(60.0, float(node.get(&"max_hp")) / 12.0), Vector2.ZERO, false, null)
		if alive == 0 and not room.get(&"combat"):
			return
		await _frames(15)


func _touch_pedestals(room: Node2D, player: Node2D) -> void:
	for child in room.get_children():
		if child is Pedestal and not (child as Pedestal).content_id.is_empty():
			player.call(&"place_at", child.global_position + Vector2(0, 2))
			await _frames(45)


func _find_secret(game: Node, map: FloorMap, player: Node2D) -> void:
	for key in map.doors:
		var door: FloorMap.DoorInfo = map.doors[key]
		if door.kind != "secret":
			continue
		var outside: Vector2i = door.a if map.rooms[door.a].type != "secret" else door.b
		var room: Node2D = game.call(&"room_node", outside)
		for dir in 4:
			var d: Door = room.call(&"get_door", dir)
			if d and d.info == door:
				Bomb.place(d.global_position + Vector2(Geo.OFFSETS[dir]) * -14.0, player)
				await _frames(140)
				_check(not door.hidden, "secret wall blown open")
				return


func _bfs(map: FloorMap) -> Array[Vector2i]:
	var order: Array[Vector2i] = []
	var seen := { FloorMap.START: true }
	var queue: Array[Vector2i] = [FloorMap.START]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		order.append(c)
		for dir in 4:
			var door := map.door_between(c, dir)
			if door == null or door.hidden:
				continue
			var n: Vector2i = c + Geo.OFFSETS[dir]
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	order.remove_at(0)
	return order


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
