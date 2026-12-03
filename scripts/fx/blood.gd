class_name Blood
extends RefCounted
## Gore. Droplets fly out of every hit and land as spatters; deaths throw
## flesh and bone chunks that bounce, smear blood and stay; pools seep out
## under bodies; wounded monsters drip; anyone who walks through a pool
## leaves bloody footprints for a while. Stains stay on the room's floor
## (capped, oldest go first).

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
const CHUNKS := [
	preload("res://assets/art/blood/chunk_meat.png"),
	preload("res://assets/art/blood/chunk_meat2.png"),
	preload("res://assets/art/blood/chunk_skin.png"),
	preload("res://assets/art/blood/chunk_meat.png"),
	preload("res://assets/art/blood/chunk_bone.png"),
	preload("res://assets/art/blood/chunk_rib.png"),
	preload("res://assets/art/blood/chunk_eye.png"),
]
const DROP := preload("res://assets/art/blood/drop.png")
const FOOTPRINT := preload("res://assets/art/blood/footprint.png")
const CHIP := preload("res://assets/art/blood/chip.png")
const MAX_STAINS := 420
const MAX_CHUNKS := 90
const GRAVITY := 420.0

static var _stains: Array[Node2D] = []
static var _chunks: Array[Node2D] = []
## Fresh pools you can step in: [Node2D stain, radius].
static var _wet: Array = []


## A burst of droplets thrown mostly along `dir` (the hit's direction).
## Each droplet arcs, lands and leaves a small spatter on `floor_node`.
## Gore setting: "full", "reduced" (half the blood, no chunks or bodies) or
## "off" (dust instead of blood, no stains).
static func level() -> String:
	return String(Settings.value(&"gore"))


static func spray(at: Vector2, dir: Vector2, count: int, floor_node: Node2D, spread := 0.9, speed := 1.0) -> void:
	if level() == "off":
		Fx.spark(at)
		return
	if level() == "reduced":
		count = ceili(count * 0.5)
	var base := dir.normalized() if dir.length_squared() > 0.001 else Vector2.from_angle(randf() * TAU)
	for i in count:
		var angle := base.angle() + randf_range(-spread, spread)
		var velocity := Vector2.from_angle(angle) * randf_range(35.0, 130.0) * speed
		_droplet(at, velocity, randf_range(30.0, 100.0), floor_node, randf() < 0.6)


## Death: a fountain of blood, chunks of meat and bone, and a pool.
static func burst(at: Vector2, dir: Vector2, floor_node: Node2D, big := false) -> void:
	if level() == "off":
		Fx.puff(at + Vector2(0, -6), Color(0.45, 0.4, 0.4, 0.8))
		return
	Sound.play(&"squelch", at, 0.8 if big else 1.0)
	if big or randf() < 0.4:
		Sound.play(&"bone_crack", at)
	spray(at + Vector2(0, -6), dir, 16 if big else 11, floor_node, 0.7, 1.5)
	spray(at + Vector2(0, -6), Vector2.ZERO, 18 if big else 9, floor_node, PI, 1.1)
	gore(at + Vector2(0, -6), dir, floor_node, 9 if big else randi_range(4, 6))
	pool(at, floor_node, 1.9 if big else randf_range(0.9, 1.25))


## Chunks of flesh and bone that tumble, bounce, smear and stay.
static func gore(at: Vector2, dir: Vector2, floor_node: Node2D, count: int) -> void:
	if level() != "full":
		return
	var base := dir.normalized() if dir.length_squared() > 0.001 else Vector2.ZERO
	for i in count:
		var velocity := Vector2.from_angle(randf() * TAU) * randf_range(40.0, 120.0) + base * 70.0
		_chunk(at, velocity, randf_range(70.0, 150.0), floor_node)


static func pool(at: Vector2, floor_node: Node2D, size := 1.0) -> void:
	if level() == "off":
		return
	if level() == "reduced":
		size *= 0.6
	if floor_node == null or not is_instance_valid(floor_node):
		return
	var stain := _stain(POOLS.pick_random(), at + Vector2(0, -1), floor_node)
	stain.z_index = -9
	stain.scale = Vector2.ONE * size * 0.25
	_wet.append([stain, 10.0 * size])
	# The pool seeps out, then slowly darkens as it dries.
	var tween := stain.create_tween()
	tween.tween_property(stain, "scale", Vector2.ONE * size, 1.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(stain, "modulate", Color(0.62, 0.55, 0.55), 8.0)


## One drop falling straight down (wounded monsters, dripping chunks).
static func drip(at: Vector2, floor_node: Node2D) -> void:
	if level() == "off":
		return
	_droplet(at, Vector2(randf_range(-6, 6), 0), 0.0, floor_node, true)


## Is `at` standing in a fresh pool? (Footprints.)
static func is_wet(at: Vector2) -> bool:
	for i in range(_wet.size() - 1, -1, -1):
		var entry: Array = _wet[i]
		if not is_instance_valid(entry[0]):
			_wet.remove_at(i)
			continue
		var stain := entry[0] as Node2D
		var d := (at - stain.global_position) * Vector2(1.0, 1.8)
		if d.length() < float(entry[1]):
			return true
	return false


static func footprint(at: Vector2, angle: float, strength: float, floor_node: Node2D) -> void:
	if level() == "off":
		return
	if floor_node == null or not is_instance_valid(floor_node):
		return
	var print_node := _stain(FOOTPRINT, at, floor_node)
	print_node.flip_h = false
	print_node.flip_v = false
	print_node.rotation = angle + PI * 0.5
	print_node.modulate = Color(1, 1, 1, clampf(strength, 0.15, 0.9))


## Stone / wood chips (bullets hitting walls, rocks breaking).
static func chips(at: Vector2, tint: Color, count := 3) -> void:
	for i in count:
		Fx.debris(CHIP, at, Vector2.from_angle(randf() * TAU) * randf_range(20.0, 60.0), randf_range(30.0, 70.0), tint)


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
	while t < 0.9:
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


static func _chunk(at: Vector2, velocity: Vector2, up_speed: float, floor_node: Node2D) -> void:
	if floor_node == null or not is_instance_valid(floor_node):
		return
	var chunk := Sprite2D.new()
	chunk.texture = CHUNKS.pick_random()
	chunk.z_index = 5
	Fx.layer().add_child(chunk)
	chunk.global_position = at
	_chunks.append(chunk)
	while _chunks.size() > MAX_CHUNKS:
		var old = _chunks.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var ground := at + Vector2(0, 6)
	var height := 6.0
	var vz := up_speed
	var spin := randf_range(-14.0, 14.0)
	var tween := chunk.create_tween()
	var bounces := 0
	var t := 0.0
	while t < 1.6 and bounces < 3:
		var step := 0.03
		t += step
		vz -= GRAVITY * step
		height += vz * step
		ground += velocity * step
		if height <= 0.0:
			height = 0.0
			vz = -vz * 0.35
			velocity *= 0.5
			spin *= 0.5
			bounces += 1
			# Each bounce smacks a smear of blood onto the floor.
			var hit_at := ground
			tween.tween_callback(func() -> void:
				if bounces == 1 and randf() < 0.3:
					Sound.play(&"splat", hit_at)
				if is_instance_valid(floor_node):
					var smear := _stain(SPATS.pick_random(), hit_at, floor_node)
					smear.rotation = velocity.angle()
					smear.scale = Vector2(1.4, 0.8))
		tween.tween_property(chunk, "global_position", ground - Vector2(0, height), step)
		tween.parallel().tween_property(chunk, "rotation", chunk.rotation + spin * t, step)
	# Resting chunks sink to floor level (under the living) and darken.
	tween.tween_callback(func() -> void: chunk.z_index = -7)
	tween.tween_property(chunk, "modulate", Color(0.7, 0.62, 0.62), 10.0)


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
	_chunks.clear()
	_wet.clear()


## The dead stay where they fell: a darkened body lying on its side in its
## own blood (counts towards the stain cap, oldest go first).
static func corpse(texture: Texture2D, at: Vector2, floor_node: Node2D, size := 1.0, flip := false) -> void:
	if level() != "full":
		return
	if texture == null or floor_node == null or not is_instance_valid(floor_node):
		return
	var body := _stain(texture, at + Vector2(0, -2), floor_node)
	body.flip_h = flip
	body.flip_v = false
	body.z_index = -7
	body.rotation = (PI * 0.5 if flip else -PI * 0.5) + randf_range(-0.2, 0.2)
	body.scale = Vector2.ONE * size
	body.modulate = Color(0.55, 0.4, 0.42)
	# It slumps over, then slowly darkens.
	var tween := body.create_tween()
	body.rotation *= 0.3
	tween.tween_property(body, "rotation", (PI * 0.5 if flip else -PI * 0.5) * randf_range(0.85, 1.05), 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(body, "modulate", Color(0.38, 0.26, 0.28), 8.0)
