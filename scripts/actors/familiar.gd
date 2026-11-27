class_name Familiar
extends Node2D
## A friendly spirit that trails its player and shoots the nearest enemy.

const SHEET := preload("res://assets/ninja/monsters/spirit.png")
const FIRE_INTERVAL := 0.75
const DAMAGE := 4.0

var player: Node2D
var index := 0
var _sprite := Sprite2D.new()
var _frames: Array[Texture2D] = []
var _cooldown := 0.0
var _time := 0.0


func _ready() -> void:
	for row in 4:
		var atlas := AtlasTexture.new()
		atlas.atlas = SHEET
		atlas.region = Rect2(0, row * 16, 16, 16)
		_frames.append(atlas)
	_sprite.texture = _frames[0]
	_sprite.offset = Vector2(0, -10)
	_sprite.modulate = Color(0.8, 1.6, 1.8, 0.85)
	_sprite.material = Fx.unshaded()
	_sprite.scale = Vector2.ONE * 0.75
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	_time += delta
	_sprite.texture = _frames[int(_time * 6.0) % 4]
	var side := -1.0 if index % 2 == 0 else 1.0
	var target: Vector2 = player.global_position + Vector2(14.0 * side, -4.0 - 6.0 * (index / 2)) + Vector2(0, sin(_time * 3.0 + index) * 2.0)
	global_position = global_position.lerp(target, clampf(delta * 6.0, 0.0, 1.0))
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	var enemy := _nearest_enemy()
	if enemy == null:
		return
	var rate_mult := 2.0 if player.call(&"stat", Stats.Stat.FAMILIARS) >= 2.0 else 1.0
	_cooldown = FIRE_INTERVAL / rate_mult
	var bullet := Projectile.new()
	bullet.shooter = player
	bullet.damage = DAMAGE * float(player.call(&"stat", Stats.Stat.DAMAGE))
	bullet.bullet_style = "magic"
	bullet.cosmetic = not player.get(&"is_local")
	bullet.range_left = 200.0
	bullet.velocity = global_position.direction_to(enemy.global_position + Vector2(0, -4)) * 230.0
	get_tree().get_first_node_in_group(&"bullet_layer").add_child(bullet)
	bullet.global_position = global_position + Vector2(0, -10)
	Sound.play(&"shot_magic", global_position, 1.3)


func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d := 170.0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node2D
		if not enemy.call(&"can_be_hit"):
			continue
		var d := global_position.distance_to(enemy.global_position)
		if d < best_d:
			best_d = d
			best = enemy
	return best
