class_name Blood
extends RefCounted
## Blood: droplets that fly out of a hit and land as spatters, and pools
## that spread under a body. Stains stay on the room's floor (capped).

const POOLS := [
	preload("res://assets/art/blood/pool_1.png"),
	preload("res://assets/art/blood/pool_2.png"),
	preload("res://assets/art/blood/pool_3.png"),
]
const SPATS := [
	preload("res://assets/art/blood/spat_1.png"),
	preload("res://assets/art/blood/spat_2.png"),
	preload("res://assets/art/blood/spat_3.png"),
]
const DROP := preload("res://assets/art/blood/drop.png")
const MAX_STAINS := 260
const GRAVITY := 420.0

static var _stains: Array[Node2D] = []


## A burst of droplets thrown mostly along `dir` (the hit's direction).
## Each droplet arcs, lands and leaves a small spatter on `floor_node`.
static func spray(at: Vector2, dir: Vector2, count: int, floor_node: Node2D, spread := 0.9, speed := 1.0) -> void:
	var base := dir.normalized() if dir.length_squared() > 0.001 else Vector2.from_angle(randf() * TAU)
	for i in count:
		var angle := base.angle() + randf_range(-spread, spread)
		var velocity := Vector2.from_angle(angle) * randf_range(35.0, 110.0) * speed
		_droplet(at, velocity, randf_range(30.0, 90.0), floor_node, randf() < 0.45)


## Death: a big burst in every direction and a pool spreading underneath.
static func burst(at: Vector2, dir: Vector2, floor_node: Node2D, big := false) -> void:
	spray(at + Vector2(0, -6), dir, 10 if big else 7, floor_node, 0.7, 1.4)
	spray(at + Vector2(0, -6), Vector2.ZERO, 12 if big else 6, floor_node, PI, 1.0)
	pool(at, floor_node, 1.7 if big else randf_range(0.8, 1.1))


static func pool(at: Vector2, floor_node: Node2D, size := 1.0) -> void:
	if floor_node == null or not is_instance_valid(floor_node):
		return
	var stain := _stain(POOLS.pick_random(), at + Vector2(0, -1), floor_node)
	stain.z_index = -9
	stain.scale = Vector2.ONE * size * 0.25
	# The pool seeps out, then slowly darkens as it dries.
	var tween := stain.create_tween()
	tween.tween_property(stain, "scale", Vector2.ONE * size, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(stain, "modulate", Color(0.62, 0.55, 0.55), 6.0)


static func _droplet(at: Vector2, velocity: Vector2, up_speed: float, floor_node: Node2D, leaves_stain: bool) -> void:
	var drop := Sprite2D.new()
	drop.texture = DROP
	drop.z_index = 6
	Fx.layer().add_child(drop)
	drop.global_position = at
	var ground := at + Vector2(0, randf_range(5.0, 9.0))
	var height := ground.y - at.y
	var vz := up_speed
	var tween := drop.create_tween()
	var t := 0.0
	# Arc until it reaches the floor (simple ballistic steps).
	while t < 0.8:
		var step := 0.025
		t += step
		vz -= GRAVITY * step
		height += vz * step
		ground += velocity * step
		velocity *= 0.97
		if height <= 0.0:
			break
		tween.tween_property(drop, "global_position", ground - Vector2(0, height), step)
	var land := ground
	tween.tween_callback(func() -> void:
		if leaves_stain and floor_node and is_instance_valid(floor_node):
			var stain := _stain(SPATS.pick_random(), land, floor_node)
			stain.rotation = randf() * TAU
		drop.queue_free())


static func _stain(texture: Texture2D, at: Vector2, floor_node: Node2D) -> Sprite2D:
	var stain := Sprite2D.new()
	stain.texture = texture
	stain.flip_h = randf() < 0.5
	stain.flip_v = randf() < 0.3
	stain.z_index = -8
	stain.z_as_relative = false
	stain.modulate = Color(randf_range(0.85, 1.0), 1.0, 1.0)
	floor_node.add_child(stain)
	stain.global_position = at
	_stains.append(stain)
	while _stains.size() > MAX_STAINS:
		var old = _stains.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	return stain


static func clear_cache() -> void:
	_stains.clear()
