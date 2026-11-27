class_name Orbital
extends Area2D
## A shuriken circling its player: cuts enemies and blocks enemy bullets.

const TEXTURE := preload("res://assets/ninja/items/Projectile/Shuriken.png")
const RADIUS := 20.0
const SPEED := 3.4
const DAMAGE := 5.0

var player: Node2D
var phase := 0.0
var _sprite := Sprite2D.new()
var _cooldowns := {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4 | 16  # enemies + enemy bullets
	monitorable = false
	_sprite.texture = TEXTURE
	_sprite.material = Fx.unshaded()
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	shape.shape = circle
	add_child(shape)
	area_entered.connect(func(area: Area2D) -> void:
		if area is EnemyBullet:
			(area as EnemyBullet).pop())


func _physics_process(delta: float) -> void:
	phase += SPEED * delta
	position = Vector2.from_angle(phase) * RADIUS + Vector2(0, -6)
	_sprite.rotation += delta * 14.0
	for key in _cooldowns.keys():
		_cooldowns[key] -= delta
		if _cooldowns[key] <= 0.0:
			_cooldowns.erase(key)
	for body in get_overlapping_bodies():
		if body.has_method(&"take_damage") and not _cooldowns.has(body) and body.call(&"can_be_hit"):
			var damage := DAMAGE * float(player.call(&"stat", Stats.Stat.DAMAGE))
			body.call(&"take_damage", damage, (body.global_position - global_position).normalized() * 40.0, false, player)
			_cooldowns[body] = 0.3
			Fx.spark(global_position)
