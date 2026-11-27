class_name Bomb
extends Node2D
## A lit bomb (Isaac): blinks faster and faster, then explodes. Blasts
## break rocks, hurt everyone nearby (unless bomb-immune) and blow open
## secret walls.

const TEXTURE := preload("res://assets/ninja/items/Projectile/Bomb.png")
const FUSE := 1.6
const RADIUS := 34.0
const DAMAGE := 40.0

var owner_player: Node2D
var _left := FUSE
var _sprite := Sprite2D.new()


static func place(at: Vector2, player: Node2D) -> Bomb:
	var bomb := Bomb.new()
	bomb.owner_player = player
	var tree := Engine.get_main_loop() as SceneTree
	var parent := tree.get_first_node_in_group(&"world")
	(parent if parent else tree.current_scene).add_child(bomb)
	bomb.global_position = at
	return bomb


func _ready() -> void:
	_sprite.texture = TEXTURE
	_sprite.offset = Vector2(0, -6)
	add_child(_sprite)
	Sound.play(&"fuse", global_position)
	scale = Vector2(1.4, 0.6)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_left -= delta
	var rate := lerpf(4.0, 22.0, 1.0 - _left / FUSE)
	var on := sin(Time.get_ticks_msec() / 1000.0 * rate * TAU) > 0.0
	_sprite.modulate = Color(2.2, 1.2, 1.0) if on else Color.WHITE
	_sprite.scale = Vector2.ONE * (1.0 + (0.12 if on else 0.0) * (1.0 - _left / FUSE))
	if _left <= 0.0:
		var immune: bool = owner_player != null and owner_player.call(&"stat", Stats.Stat.BOMB_IMMUNE) > 0.0
		Explosion.blast(global_position + Vector2(0, -4), RADIUS, DAMAGE, owner_player, false)
		# Bombs hurt players in range (except a bomb-immune owner).
		for node in get_tree().get_nodes_in_group(&"players"):
			var player := node as Node2D
			if immune and player == owner_player:
				continue
			if player.global_position.distance_to(global_position) <= RADIUS * 0.8:
				player.call(&"hurt", 2, global_position)
		queue_free()
