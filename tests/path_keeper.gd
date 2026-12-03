extends Node
## Pathfinding test (headless):
##   godot --headless --path . res://tests/path_test.tscn
## Monsters walled in by rocks, cut off by a line of pits, or around a
## corner must still reach the player instead of grinding against the wall.

var _fails := 0
var _room: Node2D
var _player: Node2D


func _check(ok: bool, what: String) -> void:
	print("[path] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.start_new([{ "character": "ninja", "device": -1 }], 4242)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	_player = (game.get(&"players") as Array)[0]
	_player.set(&"controllable", false)
	_player.set(&"_iframes", 99999.0)
	_room = game.call(&"room_node", FloorMap.START)

	# Grid search on its own: around a wall, and an obstacle breaking open.
	var paths := RoomPaths.new()
	for row in range(0, 10):
		paths.set_solid(Vector2i(9, row), true, false)
	var route := paths.path(Geo.tile_center(2, 2), Geo.tile_center(16, 2))
	_check(route.size() > 0 and route[route.size() - 1] == Geo.tile_center(16, 2), "A* finds the way round a wall")
	var under := false
	for p in route:
		under = under or Geo.tile_at(p).y == 10
	_check(under, "the route goes through the one gap")
	paths.set_solid(Vector2i(9, 2), false, false)
	route = paths.path(Geo.tile_center(2, 2), Geo.tile_center(16, 2))
	_check(route.size() == 15, "a broken rock opens the short way")
	_check(not paths.is_solid(Vector2i(9, 2)) and paths.is_solid(Vector2i(9, 3)), "solid tiles tracked")
	paths.set_solid(Vector2i(4, 4), true, true)
	_check(paths.is_solid(Vector2i(4, 4)) and not paths.is_solid(Vector2i(4, 4), true), "bosses walk over pits")

	# 1: a cup of rocks with the opening facing away from the player.
	var cup: Array[Vector2i] = []
	for col in range(6, 13):
		cup.append(Vector2i(col, 3))
	for row in range(4, 8):
		cup.append(Vector2i(6, row))
		cup.append(Vector2i(12, row))
	await _chase("rock", cup, Vector2i(9, 5), Vector2i(9, 1), &"spider", "spider climbs out of a rock cup")
	# 2: a line of pits with one gap at the far end.
	var pits: Array[Vector2i] = []
	for col in range(0, 18):
		pits.append(Vector2i(col, 5))
	await _chase("pit", pits, Vector2i(2, 8), Vector2i(2, 2), &"spider", "spider walks round a line of pits", 16.0)
	# 3: an L-shaped wall of crates, the player hiding round the corner.
	var ell: Array[Vector2i] = []
	for row in range(2, 9):
		ell.append(Vector2i(10, row))
	for col in range(4, 10):
		ell.append(Vector2i(col, 8))
	await _chase("block", ell, Vector2i(7, 5), Vector2i(13, 5), &"skull", "skull finds its way round an L-wall")
	# 4: a hopping slime has to get out of the cup too.
	await _chase("rock", cup, Vector2i(9, 5), Vector2i(9, 1), &"slime", "slime hops out of a rock cup", 14.0)

	# Walls vs gaps: nobody walks over either, but only walls stop shots.
	var mask := int(_player.get(&"collision_mask"))
	_check(mask & 32 != 0 and mask & 64 != 0, "players can't walk over rocks/blocks/crates or pits")
	for kind in ["rock", "block", "crate"]:
		await _shot_at(kind, true, "an enemy shot stops on a %s" % kind)
	await _shot_at("pit", false, "an enemy shot flies over a pit")
	# A solid wall (away from any doorway) stops it before the next room.
	var from := _room.global_position + Geo.tile_center(3, 1)
	var bullet := EnemyBullet.fire(from, -PI * 0.5, 140.0)
	await _frames(40)
	_check(not is_instance_valid(bullet) or not bullet.is_in_group(&"enemy_bullets"), "an enemy shot stops on the room wall")
	_check(not is_instance_valid(bullet) or Geo.cell_at(bullet.global_position) == FloorMap.START, "it never reaches the next room")

	print("PATH RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


## Builds the obstacles, puts a monster at `from` and the player at `to`,
## and checks the monster reaches the player in time.
func _chase(kind: String, tiles: Array[Vector2i], from: Vector2i, to: Vector2i, id: StringName, what: String, seconds := 9.0) -> void:
	for tile in tiles:
		_room.call(&"_add_obstacle", kind, tile)
	_player.call(&"place_at", _room.global_position + Geo.tile_center(to.x, to.y) + Vector2(0, 6))
	var enemy: Node2D = _room.call(&"spawn_enemy", id, _room.global_position + Geo.tile_center(from.x, from.y) + Vector2(0, 6))
	enemy.set(&"hp", 99999.0)
	var best := INF
	var frames := int(seconds * 60.0)
	for i in frames:
		await get_tree().physics_frame
		if not is_instance_valid(enemy):
			break
		best = minf(best, enemy.global_position.distance_to(_player.global_position))
		if best < 10.0:
			break
	_check(best < 10.0, "%s (closest %.0f px)" % [what, best])
	if is_instance_valid(enemy):
		enemy.queue_free()
	for child in _room.get_children():
		if child is Obstacle:
			_room.call(&"on_obstacle_removed", child)
			child.queue_free()
	await _frames(2)


## Fires an enemy shot along row 5 at an obstacle in column 10 and checks
## whether it stops there (`blocks`) or flies on past it.
func _shot_at(kind: String, blocks: bool, what: String) -> void:
	_room.call(&"_add_obstacle", kind, Vector2i(10, 5))
	_player.call(&"place_at", _room.global_position + Geo.tile_center(9, 9))
	var bullet := EnemyBullet.fire(_room.global_position + Geo.tile_center(6, 5), 0.0, 120.0)
	var furthest := 0.0
	for i in 50:
		await get_tree().physics_frame
		if not is_instance_valid(bullet) or not bullet.is_in_group(&"enemy_bullets"):
			break
		furthest = maxf(furthest, bullet.global_position.x - _room.global_position.x)
	var past := furthest > Geo.tile_center(11, 5).x
	_check(past != blocks, "%s (reached x=%.0f)" % [what, furthest])
	if is_instance_valid(bullet):
		bullet.pop()
	for child in _room.get_children():
		if child is Obstacle:
			_room.call(&"on_obstacle_removed", child)
			child.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
