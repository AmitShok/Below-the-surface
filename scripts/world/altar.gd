class_name Altar
extends Area2D
## Sacrifice room altar: step onto the spikes to give half a heart of real
## blood (armor can't take it). The more you give on one floor, the better
## the gifts get (rolled by the host - see Room.sacrifice_reward).

const TEX := preload("res://assets/art/props/altar.png")

var room: Node2D
var _cooldown := 0.0
var _sprite := Sprite2D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_sprite.texture = TEX
	_sprite.offset = Vector2(0, -7)
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 8)
	shape.shape = rect
	shape.position = Vector2(0, -4)
	add_child(shape)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	for body in get_overlapping_bodies():
		if body is Player and body.is_local and body.is_alive():
			_offer(body)
			return


func _offer(player: Player) -> void:
	_cooldown = 1.4
	var state := player.state
	if state.hp <= 1:
		Events.toast.emit("YOU HAVE NOTHING LEFT TO GIVE")
		return
	state.hp -= 1
	state.changed.emit()
	Sound.play(&"player_hurt", player.global_position)
	Sound.play(&"whisper", global_position)
	Profile.add("sacrifices")
	Events.screen_shake.emit(0.25)
	Events.player_hurt.emit(player)
	Blood.spray(global_position + Vector2(0, -8), Vector2.ZERO, 12, room, PI, 1.2)
	Blood.pool(global_position + Vector2(0, 4), room, 0.6)
	_sprite.scale = Vector2(1.15, 0.85)
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if Net.is_authority():
		room.call(&"sacrifice_reward", global_position)
	else:
		Net.request(&"rq_sacrifice", [room.get(&"cell")])
