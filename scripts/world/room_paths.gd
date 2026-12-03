class_name RoomPaths
extends RefCounted
## Tile pathfinding inside one room (A* over the 19x11 floor grid).
##
## Two grids: walkers avoid rocks, blocks, crates and pits; bosses ("big")
## only avoid the solid ones, since they stomp across pits. Obstacles that
## break open their tile again. Points are in room-local space.

var _walk := AStarGrid2D.new()
var _big := AStarGrid2D.new()


func _init() -> void:
	for grid: AStarGrid2D in [_walk, _big]:
		grid.region = Rect2i(0, 0, Geo.COLS, Geo.ROWS)
		grid.cell_size = Vector2(Geo.TILE, Geo.TILE)
		grid.offset = Vector2(Geo.WALL + Geo.TILE * 0.5, Geo.WALL + Geo.TILE * 0.5)
		# No corner cutting: a diagonal step needs both side tiles open.
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.update()


func set_solid(tile: Vector2i, solid: bool, pit: bool) -> void:
	if not _walk.is_in_boundsv(tile):
		return
	_walk.set_point_solid(tile, solid)
	if not pit:
		_big.set_point_solid(tile, solid)


func is_solid(tile: Vector2i, big := false) -> bool:
	var grid := _big if big else _walk
	return not grid.is_in_boundsv(tile) or grid.is_point_solid(tile)


## Room-local waypoints from `from` to `to` (tile centres). If `to` can't be
## reached, the path ends at the closest reachable tile.
func path(from: Vector2, to: Vector2, big := false) -> PackedVector2Array:
	var grid := _big if big else _walk
	var a := _open_tile(grid, from)
	var b := _open_tile(grid, to)
	if a == b:
		return PackedVector2Array()
	return grid.get_point_path(a, b, true)


## The open tile nearest a room-local point (clamped into the grid).
func _open_tile(grid: AStarGrid2D, local: Vector2) -> Vector2i:
	var tile := Geo.tile_at(local)
	tile = Vector2i(clampi(tile.x, 0, Geo.COLS - 1), clampi(tile.y, 0, Geo.ROWS - 1))
	if not grid.is_point_solid(tile):
		return tile
	var best := tile
	var best_d := INF
	for r in range(1, 4):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := tile + Vector2i(dx, dy)
				if grid.is_in_boundsv(t) and not grid.is_point_solid(t):
					var d := (Geo.tile_center(t.x, t.y)).distance_squared_to(local)
					if d < best_d:
						best_d = d
						best = t
		if best_d < INF:
			return best
	return tile
