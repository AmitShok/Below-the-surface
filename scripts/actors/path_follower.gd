class_name PathFollower
extends RefCounted
## Steers a ground monster towards a goal without getting stuck on rocks,
## crates, pits or walls.
##
## With a clear line (a body-sized shape cast) it heads straight for the
## goal. Otherwise it follows the room's A* path, skipping waypoints it can
## already see past so the route looks natural instead of tile-by-tile.
## If the body stops making progress it forces a fresh path for a moment.

## Body radius used for the clear-line checks.
var radius := 5.0
## Physics layers that block this body.
var mask := 1 | 32 | 64
## Bosses walk over pits.
var big := false
## Offset from the body's feet to its collision centre.
var center := Vector2(0, -4)

var _points := PackedVector2Array()   # world space, collision-centre heights
var _index := 0
var _repath := 0.0
var _goal_tile := Vector2i(-99, -99)
var _sight_timer := 0.0
var _clear := true
var _forced := 0.0
var _last := Vector2.INF
var _still := 0.0
var _shape := CircleShape2D.new()


## Unit direction for `body` to move this frame to reach `goal` (feet).
func direction(body: CollisionObject2D, room: Node2D, goal: Vector2, delta: float) -> Vector2:
	var from := body.global_position + center
	var target := goal + center
	_track_progress(body.global_position, delta)
	_forced = maxf(0.0, _forced - delta)
	_sight_timer -= delta
	if _sight_timer <= 0.0:
		_sight_timer = 0.1
		_clear = _forced <= 0.0 and can_pass(body, from, target)
	if _clear or room == null or not ("paths" in room):
		_points.clear()
		return from.direction_to(target)
	_repath -= delta
	var goal_tile := Geo.tile_at(target - room.global_position)
	if _points.is_empty() or _repath <= 0.0 or goal_tile != _goal_tile:
		_build(room, from, target, goal_tile)
	# Drop waypoints we've reached, or can see past (one look-ahead a frame).
	while _index < _points.size() and from.distance_to(_points[_index]) < 3.0:
		_index += 1
	if _index + 1 < _points.size() and can_pass(body, from, _points[_index + 1]):
		_index += 1
	if _index >= _points.size():
		_points.clear()
		return from.direction_to(target)
	return from.direction_to(_points[_index])


## True if the body's circle can travel from `a` to `b` without hitting
## anything on `mask` (world space, collision centres).
func can_pass(body: CollisionObject2D, a: Vector2, b: Vector2) -> bool:
	if a.distance_squared_to(b) < 1.0:
		return true
	_shape.radius = radius + 1.0
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = _shape
	params.transform = Transform2D(0.0, a)
	params.motion = b - a
	params.collision_mask = mask
	params.exclude = [body.get_rid()]
	var result := body.get_world_2d().direct_space_state.cast_motion(params)
	return result.size() > 0 and result[0] >= 1.0


func clear() -> void:
	_points.clear()


func _build(room: Node2D, from: Vector2, target: Vector2, goal_tile: Vector2i) -> void:
	_repath = 0.35
	_goal_tile = goal_tile
	var origin := room.global_position
	var local: PackedVector2Array = room.paths.path(from - origin, target - origin, big)
	_points.clear()
	for p in local:
		_points.append(p + origin)
	# The first point is the tile we're standing in: skip it.
	_index = 1 if _points.size() > 1 else 0


## Notices a body that's trying to move but not going anywhere (wedged on a
## corner, pushed into a gap) and makes it path around for a while.
func _track_progress(at: Vector2, delta: float) -> void:
	if _last != Vector2.INF and at.distance_to(_last) < 8.0 * delta:
		_still += delta
		if _still > 0.35:
			_still = 0.0
			_forced = 1.2
			_repath = 0.0
			_sight_timer = 0.0
	else:
		_still = 0.0
	_last = at
