class_name Fx
extends RefCounted
## Shared spawners for short-lived visual effects (juice).

const MUZZLE_FLARE := preload("res://assets/art/muzzle_flare.png")
const SPARK := preload("res://assets/art/spark.png")
const SMOKE_PUFF := preload("res://assets/art/smoke_puff.png")
const CASING := preload("res://assets/art/casing.png")
const SHOCKWAVE := preload("res://assets/art/shockwave.png")
const EXPLOSION := preload("res://assets/ninja/fx/explosion.png")
const SMOKE := preload("res://assets/ninja/fx/smoke.png")
const POOF := preload("res://assets/ninja/fx/smoke_ring.png")

## Values above 1.0 bloom through the WorldEnvironment glow.
const GLOW_WARM := Color(2.2, 1.7, 1.1)
const GLOW_COOL := Color(1.4, 2.2, 2.6)
const GLOW_RED := Color(2.4, 0.9, 0.9)

const MAX_DEBRIS := 120

static var _debris: Array[Node2D] = []


static func layer() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var node := tree.get_first_node_in_group(&"fx_layer")
	return node if node else tree.current_scene


## Plays a horizontal strip once at `at`, then frees itself. FX ignore the
## floor's darkness so they read in the gloom.
static func one_shot(texture: Texture2D, frame_size: Vector2i, fps: float, at: Vector2, tint := Color.WHITE, angle := 0.0) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = SpriteSheetUtil.strip(texture, frame_size, fps, false)
	sprite.modulate = tint
	sprite.rotation = angle
	sprite.material = unshaded()
	layer().add_child(sprite)
	sprite.global_position = at
	sprite.play()
	sprite.animation_finished.connect(sprite.queue_free)
	return sprite


static var _unshaded: CanvasItemMaterial


static func unshaded() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


static func muzzle_flare(at: Vector2, angle: float) -> void:
	one_shot(MUZZLE_FLARE, Vector2i(9, 9), 30.0, at, GLOW_WARM, angle)


## An impact: a dull puff of dust and a couple of chips (no glitter).
static func spark(at: Vector2, _tint := GLOW_WARM) -> void:
	var sprite := one_shot(SMOKE_PUFF, Vector2i(7, 7), 18.0, at, Color(0.55, 0.5, 0.48, 0.55), randf() * TAU)
	sprite.material = null
	sprite.scale = Vector2.ONE * 0.7
	Blood.chips(at, Color(0.55, 0.5, 0.47), 2)


## Electric crackle (lightning only).
static func zap(at: Vector2) -> void:
	one_shot(SPARK, Vector2i(7, 7), 30.0, at, Color(1.1, 1.5, 1.8), randf() * TAU)


static func puff(at: Vector2, tint := Color(1, 1, 1, 0.85)) -> void:
	var sprite := one_shot(SMOKE_PUFF, Vector2i(7, 7), 14.0, at, tint, randf() * TAU)
	sprite.create_tween().tween_property(sprite, "position:y", sprite.position.y - 4.0, 0.3)


## Dust kicked up by feet (walking, rolling, landing).
static func dust(at: Vector2) -> void:
	var sprite := one_shot(SMOKE_PUFF, Vector2i(7, 7), 16.0, at + Vector2(randf_range(-2, 2), 0), Color(0.9, 0.85, 0.8, 0.7))
	sprite.scale = Vector2.ONE * 0.8
	sprite.material = null


static func explosion(at: Vector2, radius: float) -> void:
	var boom := one_shot(EXPLOSION, Vector2i(40, 40), 22.0, at, Color(1.6, 1.3, 1.0))
	boom.scale = Vector2.ONE * clampf(radius / 18.0, 0.6, 2.5)
	boom.z_index = 6
	light_flash(at, clampf(radius / 30.0, 0.5, 2.0), Color(1.0, 0.7, 0.4), 0.35)
	var ring := one_shot(SHOCKWAVE, Vector2i(40, 40), 24.0, at, Color(1.4, 1.2, 1.0, 0.8))
	ring.scale = Vector2.ONE * clampf(radius / 18.0, 0.5, 3.0)
	for i in 4:
		puff(at + Vector2.from_angle(randf() * TAU) * randf_range(2.0, radius * 0.6), Color(0.6, 0.55, 0.55, 0.8))


## Enemy spawn / death puff (Ninja smoke ring).
static func poof(at: Vector2, tint := Color.WHITE) -> void:
	var smoke := one_shot(SMOKE, Vector2i(32, 32), 18.0, at, tint)
	smoke.z_index = 4


static func casing(at: Vector2, aim_angle: float, facing_left: bool) -> void:
	var side := -1.0 if facing_left else 1.0
	var direction := Vector2.from_angle(aim_angle - PI * 0.5 * side + randf_range(-0.3, 0.3) + PI * 0.15 * side)
	debris(CASING, at, direction * randf_range(30.0, 60.0), randf_range(50.0, 80.0))


## Small bouncing particle that settles on the floor and fades.
static func debris(texture: Texture2D, at: Vector2, velocity: Vector2, up_speed: float, tint := Color.WHITE) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.modulate = tint
	layer().add_child(sprite)
	sprite.global_position = at
	_debris.append(sprite)
	while _debris.size() > MAX_DEBRIS:
		var old = _debris.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var height := 0.0
	var vz := up_speed
	var ground := at
	var tween := sprite.create_tween()
	var steps := 18
	for i in steps:
		vz -= 420.0 * 0.03
		height = maxf(0.0, height + vz * 0.03)
		if height <= 0.0 and vz < 0.0:
			vz = -vz * 0.35
		ground += velocity * 0.03 * (1.0 - float(i) / steps)
		tween.tween_property(sprite, "global_position", ground - Vector2(0, height), 0.03)
		tween.parallel().tween_property(sprite, "rotation", sprite.rotation + randf_range(-1.0, 1.0), 0.03)
	tween.tween_interval(6.0)
	tween.tween_property(sprite, "modulate:a", 0.0, 1.0)
	tween.tween_callback(sprite.queue_free)


## Little coloured chunks when something dies.
static func gibs(at: Vector2, _tint: Color, count := 6) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Blood.spray(at, Vector2.ZERO, count * 2, tree.current_scene as Node2D, PI)


## A white flash ring that expands (blanks, boss phase changes).
static func flash_ring(at: Vector2, radius: float, tint := Color(2, 2, 2.4)) -> void:
	var ring := one_shot(SHOCKWAVE, Vector2i(40, 40), 20.0, at, tint)
	ring.scale = Vector2.ONE * 0.5
	ring.z_index = 8
	ring.create_tween().tween_property(ring, "scale", Vector2.ONE * radius / 20.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## A short burst of real light (lights up dark floors: explosions, deaths).
static func light_flash(at: Vector2, radius_scale: float, color: Color, duration: float) -> void:
	var light := PointLight2D.new()
	light.texture = Player._light_texture()
	light.texture_scale = radius_scale
	light.color = color
	light.energy = 2.2 * float(Settings.value(&"flash_strength"))
	layer().add_child(light)
	light.global_position = at
	var tween := light.create_tween()
	tween.tween_property(light, "energy", 0.0, duration).set_ease(Tween.EASE_OUT)
	tween.tween_callback(light.queue_free)


## A pulsing summoning ring on the floor while a monster materialises.
static func summon_ring(at: Vector2, duration: float, color := Color(0.5, 0.04, 0.07, 0.85)) -> void:
	var ring := Line2D.new()
	ring.width = 1.5
	ring.default_color = color
	ring.z_index = -8
	for i in 17:
		var angle := TAU * i / 16.0
		ring.add_point(Vector2(cos(angle) * 8.0, sin(angle) * 4.0))
	layer().add_child(ring)
	ring.global_position = at
	ring.scale = Vector2.ONE * 1.8
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector2.ONE * 0.6, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(ring, "rotation", 1.5, duration)
	tween.tween_property(ring, "modulate:a", 0.0, 0.1)
	tween.tween_callback(ring.queue_free)


## Connects `callable` to a long-lived signal (autoloads: Events, Net,
## Settings) and disconnects it when `owner` leaves the tree. Lambdas are
## not auto-disconnected like methods, so scene nodes must use this.
static func link(owner: Node, sig: Signal, callable: Callable) -> void:
	sig.connect(callable)
	owner.tree_exiting.connect(func() -> void:
		if sig.is_connected(callable):
			sig.disconnect(callable), CONNECT_ONE_SHOT)
