class_name EnemyBullet
extends Area2D
## A hostile bullet. Spawned through EnemyBullet.fire() so every pattern
## (aimed, rings, spirals, waves) shares one code path.
## Rolling players pass straight through (dodge-roll i-frames); blanks and
## room clears erase every bullet in the "enemy_bullets" group.

const STYLES := {
	"small": { "tex": "res://assets/art/bullets/enemy.png", "radius": 2.5, "tint": Color(1.6, 1.0, 1.1) },
	"big": { "tex": "res://assets/art/bullets/enemy_big.png", "radius": 3.5, "tint": Color(1.6, 1.0, 1.1) },
	"fire": { "tex": "res://assets/art/bullets/enemy_fire.png", "radius": 2.5, "tint": Color(1.8, 1.3, 0.9) },
	"orb": { "tex": "res://assets/ninja/fx/energy_ball.png", "radius": 4.0, "tint": Color(0.8, 0.55, 1.0), "frames": 4 },
	"fireball": { "tex": "res://assets/ninja/fx/fireball.png", "radius": 4.0, "tint": Color(1.8, 1.4, 1.0), "frames": 4 },
}

var velocity := Vector2.ZERO
## Added to the heading every second (curving bullets / spirals).
var turn := 0.0
## Speed change per second (bullets that brake or accelerate).
var accel := 0.0
var homing := 0.0
var life := 6.0
var style := "small"
var damage := 1

## What stops an enemy bullet: room walls and shut doors (1) and solid
## obstacles - rocks, blocks, crates (32). Pits (64) are gaps you can't walk
## over but can shoot across, so they're left out.
const BLOCK_MASK := 1 | 32

var _sprite: Node2D
var _dying := false
## The room this bullet was fired in; it never flies on into another one
## (co-op: a door left passable for a mid-fight join can't leak bullets).
var _cell := Vector2i.ZERO
## Broken Watch: every enemy bullet hangs in the air until this time (msec).
static var frozen_until := 0


## Central spawn point for every enemy bullet (online play later only has to
## sync this). Speed is scaled by the players' slow-bullet items.
static func fire(from: Vector2, angle: float, speed: float, bullet_style := "small", extra := {}) -> EnemyBullet:
	var tree := Engine.get_main_loop() as SceneTree
	# Descent 2 (Swift Death): every enemy bullet is faster.
	if Run.has_descent(2):
		speed *= 1.15
	Net.enemy_bullet(from, angle, speed, bullet_style, extra)
	var bullet := EnemyBullet.new()
	bullet.style = bullet_style
	bullet.velocity = Vector2.from_angle(angle) * speed * speed_scale()
	bullet.turn = extra.get("turn", 0.0)
	bullet.accel = extra.get("accel", 0.0)
	bullet.homing = extra.get("homing", 0.0)
	bullet.life = extra.get("life", 6.0)
	var parent := tree.get_first_node_in_group(&"bullet_layer")
	if parent == null:
		parent = tree.current_scene
	parent.add_child(bullet)
	bullet.global_position = from
	bullet._cell = Geo.cell_at(from)
	return bullet


static func speed_scale() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var scale := 1.0
	for node in tree.get_nodes_in_group(&"players"):
		if node.has_method(&"stat"):
			scale = minf(scale, float(node.call(&"stat", Stats.Stat.ENEMY_SHOT_SPEED)))
	return scale


## Erases every enemy bullet (blank, room clear), with a little pop each.
static func clear_all(origin := Vector2.INF, radius := INF) -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var count := 0
	for node in tree.get_nodes_in_group(&"enemy_bullets"):
		var bullet := node as EnemyBullet
		if origin == Vector2.INF or bullet.global_position.distance_to(origin) <= radius:
			bullet.pop()
			count += 1
	return count


func _ready() -> void:
	add_to_group(&"enemy_bullets")
	collision_layer = 16       # enemy_shots
	# The area only finds players; walls and obstacles are ray-checked in
	# _physics_process (area overlaps missed static walls entirely).
	collision_mask = 2
	monitorable = false
	var def: Dictionary = STYLES.get(style, STYLES.small)
	if def.has("frames"):
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = SpriteSheetUtil.strip(load(def.tex), Vector2i(16, 16), 12.0, true)
		anim.play()
		_sprite = anim
	else:
		var sprite := Sprite2D.new()
		sprite.texture = load(def.tex)
		_sprite = sprite
	_sprite.modulate = def.tint
	_sprite.material = Fx.unshaded()
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = def.radius
	shape.shape = circle
	add_child(shape)
	z_index = 6
	body_entered.connect(_on_body_entered)
	_sprite.scale = Vector2.ONE * 0.4
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.1)


func _physics_process(delta: float) -> void:
	if _dying:
		return
	if Time.get_ticks_msec() < frozen_until:
		return
	if turn != 0.0:
		velocity = velocity.rotated(turn * delta)
	if accel != 0.0:
		var speed := maxf(20.0, velocity.length() + accel * delta)
		velocity = velocity.normalized() * speed
	if homing > 0.0:
		var target := _nearest_player()
		if target:
			var desired := global_position.direction_to(target.global_position) * velocity.length()
			velocity = velocity.lerp(desired, clampf(homing * delta, 0.0, 1.0)).normalized() * velocity.length()
	var step := velocity * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, BLOCK_MASK)
	query.collide_with_areas = false
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		pop()
		return
	global_position += step
	if Geo.cell_at(global_position) != _cell:
		pop()
		return
	if _sprite is Sprite2D:
		_sprite.rotation += delta * 6.0
	life -= delta
	if life <= 0.0:
		pop()


func _nearest_player() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node2D
		if player.call(&"is_alive"):
			var d := global_position.distance_squared_to(player.global_position)
			if d < best_d:
				best_d = d
				best = player
	return best


func _on_body_entered(body: Node2D) -> void:
	if _dying:
		return
	if body.is_in_group(&"players"):
		if body.call(&"hurt", damage, global_position):
			pop()
		return
	pop()


func pop() -> void:
	if _dying:
		return
	_dying = true
	remove_from_group(&"enemy_bullets")
	set_deferred(&"monitoring", false)
	var tween := create_tween()
	tween.tween_property(_sprite, "scale", Vector2.ONE * 1.6, 0.06)
	tween.parallel().tween_property(_sprite, "modulate:a", 0.0, 0.08)
	tween.tween_callback(queue_free)
