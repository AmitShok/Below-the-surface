class_name Geo
extends RefCounted
## Room geometry shared by generation, rooms, cameras and the minimap.
## A room is 19x11 floor tiles inside a 16px wall, so 336x208 px, which
## fits a 384x216 view (1152x648 window at camera zoom 3) Isaac-style.

const TILE := 16
const COLS := 19
const ROWS := 11
const WALL := 16
const ROOM_W := COLS * TILE + WALL * 2   # 336
const ROOM_H := ROWS * TILE + WALL * 2   # 208
const ROOM_SIZE := Vector2(ROOM_W, ROOM_H)
const DOOR_WIDTH := 32
const CAMERA_ZOOM := 3.0

enum Dir { UP, RIGHT, DOWN, LEFT }
const OFFSETS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


static func opposite(dir: int) -> int:
	return (dir + 2) % 4


## World position of a room's top-left corner.
static func room_origin(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * ROOM_W, cell.y * ROOM_H)


static func room_center(cell: Vector2i) -> Vector2:
	return room_origin(cell) + ROOM_SIZE * 0.5


## Which room cell a world position is in.
static func cell_at(world: Vector2) -> Vector2i:
	return Vector2i(floori(world.x / ROOM_W), floori(world.y / ROOM_H))


## Local (room-space) centre of a floor tile.
static func tile_center(col: int, row: int) -> Vector2:
	return Vector2(WALL + col * TILE + TILE * 0.5, WALL + row * TILE + TILE * 0.5)


## Local tile under a room-space position (may be out of range).
static func tile_at(local: Vector2) -> Vector2i:
	return Vector2i(floori((local.x - WALL) / TILE), floori((local.y - WALL) / TILE))


## Room-space centre of the doorway on `dir` (in the middle of the wall).
static func door_center(dir: int) -> Vector2:
	match dir:
		Dir.UP:
			return Vector2(ROOM_W * 0.5, WALL * 0.5)
		Dir.RIGHT:
			return Vector2(ROOM_W - WALL * 0.5, ROOM_H * 0.5)
		Dir.DOWN:
			return Vector2(ROOM_W * 0.5, ROOM_H - WALL * 0.5)
	return Vector2(WALL * 0.5, ROOM_H * 0.5)


## Where a player stands just inside the room after coming through `dir`.
static func entry_point(dir: int) -> Vector2:
	return door_center(dir) - Vector2(OFFSETS[dir]) * 26.0


## Inner floor rectangle in room space.
static func inner_rect() -> Rect2:
	return Rect2(WALL, WALL, COLS * TILE, ROWS * TILE)
