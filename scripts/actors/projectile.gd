class_name Projectile
extends Area2D
## A player bullet. Built in code by Gun.fire() from the gun + the shooter's
## stats. Walls and rocks are found with a ray each step so bullets can
## bounce off them with the right normal; enemies are hit through the Area.

const WALL_MASK := 1 | 32   # walls + rocks/crates
const RICOCHET_SPEED_KEEP := 0.95

var shooter: Node2D
var damage := 5.0
var is_crit := false
var pierce := 0
var bounce := 0
var homing := 0.0
var burn := 0.0
var freeze := 0.0
var chain := 0
var explode := 0.0
var explosion_scale := 1.0
var split := 0
## Combo perks (see Perks): damage-over-time, flight path and on-hit tricks.
var poison := 0.0
var bleed := 0.0
## Flies through rocks, blocks and crates (room walls still stop it).
var spectral := false
## Times the shot flies back to its shooter at the end of its range.
var boomerang := 0
## Size + damage gained per 100 px travelled.
var growth := 0.0
var wiggle := 0.0
var fear := 0.0
var execute := 0.0
var knockback := 60.0
var range_left := 200.0
var bullet_style := "round"
var size := 1.0
## Split children don't split again.
var is_split := false
## A replay of another machine's shot: visuals only, never damages.
var cosmetic := false
## Tesla Link (Isaac's Technology Zero): the one arc this bullet made when
## it was fired, to the previous bullet still in flight. Never re-made.
var link_target: Projectile

static var _last_fired := {}   # shooter -> last bullet

var velocity := Vector2.ZERO
var _hit: Dictionary = {}
var _spent := false
var _sprite := Sprite2D.new()
var _tint := Color.WHITE
var _trail_timer := 0.0
var _wiggle_t := 0.0
var _shape: CircleShape2D
var _base_radius := 2.5
var _start_size := 1.0
var _start_damage := 0.0
var _travelled := 0.0
var _returning := false


func _ready() -> void:
	add_to_group(&"player_bullets")
	_link_up()
	collision_layer = 8          # player_shots
	collision_mask = 4           # enemies
	monitorable = false
	var style: Dictionary = GunDB.BULLETS.get(bullet_style, GunDB.BULLETS.round)
	_sprite.texture = load(style.tex)
	_tint = style.tint * (1.25 if is_crit else 1.0)
	_sprite.modulate = _tint
	_sprite.material = Fx.unshaded()
	_sprite.scale = Vector2.ONE * size
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(style.radius) * size
	shape.shape = circle
	_shape = circle
	_base_radius = float(style.radius)
	_start_size = size
	_start_damage = damage
	_wiggle_t = randf() * TAU
	add_child(shape)
	rotation = velocity.angle()
	body_entered.connect(_on_body_entered)
	# Pop in slightly larger (reads as a muzzle "spit").
	_sprite.scale = Vector2.ONE * size * 1.5
	create_tween().tween_property(_sprite, "scale", Vector2.ONE * size, 0.08)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	if homing > 0.0:
		_steer(delta)
	var step := velocity * delta
	if wiggle > 0.0:
		# Snake from side to side round the flight line.
		_wiggle_t += delta * 16.0
		step += velocity.orthogonal().normalized() * cos(_wiggle_t) * wiggle * 70.0 * delta
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1 if spectral else WALL_MASK)
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit.collider
		if collider and collider.has_method(&"take_hit"):
			collider.take_hit(damage)
		if bounce > 0:
			bounce -= 1
			link_target = null  # Tech Zero: a bounce breaks the link for good
			global_position = hit.position + hit.normal * 1.5
			velocity = velocity.bounce(hit.normal) * RICOCHET_SPEED_KEEP
			rotation = velocity.angle()
			Fx.spark(hit.position, _tint)
			return
		global_position = hit.position
		_finish(true)
		return
	global_position += step
	range_left -= step.length()
	_travelled += step.length()
	if bullet_style == "flame":
		_sprite.rotation += delta * 9.0
		_sprite.modulate.a = clampf(range_left / 40.0, 0.2, 1.0)
	elif bullet_style in ["saw", "blade", "shard"]:
		_sprite.rotation += delta * 22.0
	if growth > 0.0:
		# Swell as it flies: bigger hitbox, harder hit (up to 3x).
		var grown := minf(3.0, 1.0 + growth * _travelled / 100.0)
		size = _start_size * grown
		damage = _start_damage * grown
		_sprite.scale = Vector2.ONE * size
		_shape.radius = _base_radius * size
	if _returning:
		if shooter and is_instance_valid(shooter):
			var home := shooter.global_position + Vector2(0, -6)
			velocity = global_position.direction_to(home) * velocity.length()
			rotation = velocity.angle()
			if global_position.distance_to(home) < 8.0:
				_finish(false)
				return
	if range_left <= 0.0:
		if boomerang > 0 and shooter and is_instance_valid(shooter):
			# Fly home (hitting everything again on the way back).
			boomerang -= 1
			_returning = true
			range_left = _travelled + 60.0
			_hit.clear()
			return
		_finish(explode > 0.0)


func _steer(delta: float) -> void:
	var target := _nearest_enemy(140.0)
	if target == null:
		return
	var desired := global_position.direction_to(target.global_position + Vector2(0, -4)) * velocity.length()
	velocity = velocity.lerp(desired, clampf(homing * 3.0 * delta, 0.0, 1.0)).normalized() * velocity.length()
	rotation = velocity.angle()


func _nearest_enemy(max_distance: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_distance
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node2D
		if _hit.has(enemy) or not enemy.call(&"can_be_hit"):
			continue
		var d := global_position.distance_to(enemy.global_position)
		if d < best_d:
			best_d = d
			best = enemy
	return best


func _on_body_entered(body: Node2D) -> void:
	if _spent or _hit.has(body) or not body.has_method(&"take_damage"):
		return
	if not body.call(&"can_be_hit"):
		return
	_hit[body] = true
	if explode > 0.0:
		_finish(true)
		return
	if not cosmetic:
		body.call(&"take_damage", damage, velocity.normalized() * knockback, is_crit, shooter)
		if burn > 0.0:
			body.call(&"ignite", damage * burn)
		if freeze > 0.0 and randf() < freeze:
			body.call(&"chill", 1.6)
		if chain > 0:
			ChainLightning.strike(body, damage * 0.6, chain, _hit, shooter)
		if poison > 0.0 and body.has_method(&"add_dot"):
			body.call(&"add_dot", "poison", damage * poison)
		if bleed > 0.0 and body.has_method(&"add_dot"):
			body.call(&"add_dot", "bleed", damage * bleed)
		if fear > 0.0 and randf() < fear:
			body.call(&"terrify", 1.4)
		if execute > 0.0 and body.has_method(&"try_execute"):
			body.call(&"try_execute", execute, shooter)
		Events.enemy_hit.emit(body, is_crit)
	if body is Enemy or body is Boss:
		if cosmetic:
			Blood.spray(global_position, velocity, 3, body.get(&"room"))
	else:
		Fx.spark(global_position, _tint)
	if split > 0 and not is_split:
		_split()
	if pierce > 0:
		pierce -= 1
	else:
		_finish(false)


## Splits into `split` weaker bullets fanning out from the impact.
func _split() -> void:
	var base_angle := velocity.angle()
	for i in split:
		var child := Projectile.new()
		child.shooter = shooter
		child.damage = damage * 0.5
		child.bullet_style = bullet_style
		child.size = size * 0.8
		child.knockback = knockback * 0.5
		child.range_left = 80.0
		child.is_split = true
		child.cosmetic = cosmetic
		child.poison = poison
		child.bleed = bleed
		child.spectral = spectral
		child._hit = _hit.duplicate()
		var angle := base_angle + (i - (split - 1) * 0.5) * 0.6
		child.velocity = Vector2.from_angle(angle) * velocity.length() * 0.8
		get_parent().add_child.call_deferred(child)
		child.set_deferred(&"global_position", global_position)


func _finish(do_explode: bool) -> void:
	if _spent:
		return
	_spent = true
	remove_from_group(&"player_bullets")
	if do_explode and explode > 0.0:
		Explosion.blast(global_position, explode * explosion_scale, damage, shooter, false)
	elif bullet_style != "flame":
		Fx.spark(global_position, _tint)
	set_deferred(&"monitoring", false)
	queue_free()


## Tesla Link: on firing, arc to the shooter's previous bullet (if it's
## still flying). One connection per bullet, like Technology Zero; later
## bullets can still connect to this one.
func _link_up() -> void:
	if shooter == null or not is_instance_valid(shooter) or not shooter.has_method(&"stat"):
		return
	if float(shooter.call(&"stat", Stats.Stat.LINKS)) <= 0.0:
		return
	var last = _last_fired.get(shooter)
	if last != null and is_instance_valid(last) and not last._spent:
		link_target = last
	_last_fired[shooter] = self
