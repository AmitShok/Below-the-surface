class_name FloorMap
extends RefCounted
## Procedural floor layout (Isaac-style): rooms grow out from the start on
## a 9x9 grid without forming loops; the furthest dead end becomes the boss
## room, other dead ends the treasure room and shop, and the empty cell
## touching the most rooms hides the secret room.
##
## The floor is ONE shared world: room and door state live here and every
## player sees the same thing (a room cleared by anyone is cleared for all).

const GRID := 9
const START := Vector2i(4, 4)

class RoomInfo:
	var cell: Vector2i
	var type := "normal"   # start, normal, treasure, shop, secret, boss
	var layout: Array[String] = []
	var cleared := false
	var visited := false
	## Seen on the map (a neighbour of a visited room).
	var seen := false
	## Deterministic per-room seed (same rooms on Continue).
	var seed := 0
	var distance := 0

	func neighbours_dirs(map: FloorMap) -> Array[int]:
		var dirs: Array[int] = []
		for dir in 4:
			if map.door_between(cell, dir) != null:
				dirs.append(dir)
		return dirs


class DoorInfo:
	var a: Vector2i
	var b: Vector2i
	## normal, treasure, shop, boss, secret, challenge, curse, sacrifice
	var kind := "normal"
	## Needs a key (shops; treasure rooms below floor 1).
	var key_locked := false
	## Secret wall not yet blown open.
	var hidden := false
	## Rooms currently fighting; any > 0 shuts the door.
	var combat := 0
	## Boss doors: shut until every living player stands at them (co-op).
	var gate_closed := false
	## Stable key (same on every machine) for network messages.
	var id := ""

	func is_open() -> bool:
		return not key_locked and not hidden and combat <= 0 and not gate_closed


var rooms := {}   # Vector2i -> RoomInfo
var doors := {}   # String -> DoorInfo
var floor_number := 1
var boss_cell := Vector2i.ZERO


static func generate(seed_value: int, floor_number: int) -> FloorMap:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var target := clampi(7 + floor_number * 2 + rng.randi_range(0, 2), 8, 18)
	for attempt in 200:
		var map := FloorMap.new()
		map.floor_number = floor_number
		if map._try_build(rng, target):
			return map
	push_error("FloorMap: generation failed, using fallback")
	var fallback := FloorMap.new()
	fallback._build_fallback()
	return fallback


func _try_build(rng: RandomNumberGenerator, target: int) -> bool:
	var cells := { START: true }
	var queue: Array[Vector2i] = [START]
	var steps := 0
	while not queue.is_empty() and cells.size() < target and steps < 400:
		steps += 1
		var cell: Vector2i = queue.pop_front()
		var dirs := [0, 1, 2, 3]
		_shuffle(dirs, rng)
		var added := false
		for dir in dirs:
			var next: Vector2i = cell + Geo.OFFSETS[dir]
			if not _in_grid(next) or cells.has(next) or cells.size() >= target:
				continue
			if _count_neighbours(cells, next) > 1:
				continue
			if rng.randf() < 0.5:
				continue
			cells[next] = true
			queue.append(next)
			added = true
		# Keep growing even when a branch gives up early.
		if not added and queue.is_empty() and cells.size() < target:
			queue.append(cells.keys()[rng.randi() % cells.size()])
	if cells.size() < target:
		return false

	var distances := _distances(cells)
	var dead_ends: Array[Vector2i] = []
	for cell in cells:
		if cell != START and _count_neighbours(cells, cell) == 1:
			dead_ends.append(cell)
	if dead_ends.size() < 3:
		return false
	dead_ends.sort_custom(func(x: Vector2i, y: Vector2i) -> bool:
		if distances[x] == distances[y]:
			return x.x * 100 + x.y < y.x * 100 + y.y
		return distances[x] > distances[y])
	if distances[dead_ends[0]] < 3:
		return false

	for cell in cells:
		var info := RoomInfo.new()
		info.cell = cell
		info.distance = distances[cell]
		info.seed = rng.randi()
		rooms[cell] = info
	rooms[START].type = "start"
	boss_cell = dead_ends[0]
	rooms[boss_cell].type = "boss"
	var others := dead_ends.slice(1)
	_shuffle(others, rng)
	rooms[others[0]].type = "treasure"
	rooms[others[1]].type = "shop"
	# Spare dead ends may become special rooms (each kind at most once).
	var specials := ["challenge", "curse", "sacrifice"]
	_shuffle(specials, rng)
	var slot := 2
	for kind in specials:
		if slot >= others.size():
			break
		if rng.randf() < 0.7:
			rooms[others[slot]].type = kind
			slot += 1

	# Secret room: the empty cell touching the most rooms (never the boss).
	var best := Vector2i(-1, -1)
	var best_score := 0
	for x in GRID:
		for y in GRID:
			var cell := Vector2i(x, y)
			if cells.has(cell):
				continue
			var score := 0
			var touches_boss := false
			for dir in 4:
				var n := cell + Geo.OFFSETS[dir]
				if cells.has(n):
					score += 1
					if n == boss_cell:
						touches_boss = true
			if touches_boss or score == 0:
				continue
			score = score * 10 + rng.randi_range(0, 9)
			if score > best_score:
				best_score = score
				best = cell
	if best.x < 0:
		return false
	var secret := RoomInfo.new()
	secret.cell = best
	secret.type = "secret"
	secret.seed = rng.randi()
	secret.cleared = true
	rooms[best] = secret

	# Doors between every pair of adjacent rooms.
	for cell in rooms:
		for dir in [Geo.Dir.RIGHT, Geo.Dir.DOWN]:
			var other: Vector2i = cell + Geo.OFFSETS[dir]
			if not rooms.has(other):
				continue
			var door := DoorInfo.new()
			door.a = cell
			door.b = other
			var types := [rooms[cell].type, rooms[other].type]
			if "secret" in types:
				door.kind = "secret"
				door.hidden = true
			elif "boss" in types:
				door.kind = "boss"
			elif "shop" in types:
				door.kind = "shop"
				door.key_locked = true
			elif "treasure" in types:
				door.kind = "treasure"
				door.key_locked = floor_number > 1
			elif "curse" in types:
				door.kind = "curse"
			elif "challenge" in types:
				door.kind = "challenge"
			elif "sacrifice" in types:
				door.kind = "sacrifice"
			door.id = _key(cell, dir)
			doors[door.id] = door

	# Every room except the start and secret starts with its layout.
	for cell in rooms:
		var info: RoomInfo = rooms[cell]
		var room_rng := RandomNumberGenerator.new()
		room_rng.seed = info.seed
		var source: Array = RoomLayouts.COMBAT[0]
		if info.type == "normal":
			source = RoomLayouts.COMBAT[room_rng.randi_range(1, RoomLayouts.COMBAT.size() - 1)]
		elif info.type == "boss":
			source = RoomLayouts.BOSS[room_rng.randi() % RoomLayouts.BOSS.size()]
		info.layout = RoomLayouts.build(source, room_rng.randf() < 0.5, room_rng.randf() < 0.5)
		info.cleared = not (info.type in ["normal", "boss", "challenge"])
	rooms[START].visited = true
	reveal_around(START)
	return true


func _build_fallback() -> void:
	# A straight corridor: start -> normal -> treasure/shop branches -> boss.
	var layout := [START, START + Vector2i(1, 0), START + Vector2i(2, 0), START + Vector2i(3, 0), START + Vector2i(1, -1), START + Vector2i(1, 1)]
	var types := ["start", "normal", "normal", "boss", "treasure", "shop"]
	for i in layout.size():
		var info := RoomInfo.new()
		info.cell = layout[i]
		info.type = types[i]
		info.layout = RoomLayouts.build(RoomLayouts.COMBAT[0], false, false)
		info.cleared = info.type != "normal" and info.type != "boss"
		rooms[info.cell] = info
	boss_cell = layout[3]
	for cell in rooms:
		for dir in [Geo.Dir.RIGHT, Geo.Dir.DOWN]:
			var other: Vector2i = cell + Geo.OFFSETS[dir]
			if rooms.has(other):
				var door := DoorInfo.new()
				door.a = cell
				door.b = other
				door.id = _key(cell, dir)
				doors[door.id] = door
	rooms[START].visited = true
	reveal_around(START)


## The door leaving `cell` towards `dir`, or null.
func door_between(cell: Vector2i, dir: int) -> DoorInfo:
	if dir == Geo.Dir.UP or dir == Geo.Dir.LEFT:
		return doors.get(_key(cell + Geo.OFFSETS[dir], Geo.opposite(dir)))
	return doors.get(_key(cell, dir))


func room(cell: Vector2i) -> RoomInfo:
	return rooms.get(cell)


## Marks neighbours (behind visible doors) as seen on the minimap.
func reveal_around(cell: Vector2i) -> void:
	for dir in 4:
		var door := door_between(cell, dir)
		if door and not door.hidden:
			var other: RoomInfo = rooms.get(cell + Geo.OFFSETS[dir])
			if other:
				other.seen = true


## Whole-map reveal (compass-style items, debug).
func reveal_all() -> void:
	for cell in rooms:
		if rooms[cell].type != "secret":
			rooms[cell].seen = true


static func _key(cell: Vector2i, dir: int) -> String:
	return "%d,%d,%d" % [cell.x, cell.y, dir]


func _in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID and cell.y < GRID


func _count_neighbours(cells: Dictionary, cell: Vector2i) -> int:
	var count := 0
	for offset in Geo.OFFSETS:
		if cells.has(cell + offset):
			count += 1
	return count


func _distances(cells: Dictionary) -> Dictionary:
	var result := { START: 0 }
	var queue: Array[Vector2i] = [START]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for offset in Geo.OFFSETS:
			var next: Vector2i = cell + offset
			if cells.has(next) and not result.has(next):
				result[next] = result[cell] + 1
				queue.append(next)
	return result


static func _shuffle(array: Array, rng: RandomNumberGenerator) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = array[i]
		array[i] = array[j]
		array[j] = tmp
