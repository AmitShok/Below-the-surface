class_name SlotMachine
extends Area2D
## The shop's gambling machine: walk into it to feed it a coin. Mostly it
## eats your money; sometimes it pays out (the host rolls the prize - see
## Room.gamble_reward).

const TEX := preload("res://assets/art/props/slot_machine.png")

var room: Node2D
var _cooldown := 0.0
var _spin := 0.0
var _sprite := Sprite2D.new()
var _atlas := AtlasTexture.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_atlas.atlas = TEX
	_atlas.region = Rect2(0, 0, 16, 16)
	_sprite.texture = _atlas
	_sprite.offset = Vector2(0, -8)
	add_child(_sprite)
	# Solid cabinet, with a touch zone just in front of it.
	var body := StaticBody2D.new()
	body.collision_layer = 32
	var block := CollisionShape2D.new()
	var block_rect := RectangleShape2D.new()
	block_rect.size = Vector2(14, 6)
	block.shape = block_rect
	block.position = Vector2(0, -3)
	body.add_child(block)
	add_child(body)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 10)
	shape.shape = rect
	shape.position = Vector2(0, 2)
	add_child(shape)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if _spin > 0.0:
		_spin -= delta
		_atlas.region.position.x = 16.0 if int(_spin * 20.0) % 2 == 0 else 0.0
		if _spin <= 0.0:
			_atlas.region.position.x = 0.0
	if _cooldown > 0.0:
		return
	for body in get_overlapping_bodies():
		if body is Player and body.is_local and body.is_alive():
			_play(body)
			return


func _play(player: Player) -> void:
	_cooldown = 1.0
	var state := player.state
	if state.coins <= 0:
		Events.toast.emit("NEED A COIN")
		return
	state.coins -= 1
	state.changed.emit()
	Sound.play(&"buy", global_position)
	_spin = 0.6
	_sprite.scale = Vector2(0.9, 1.1)
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.6, false).timeout
	if not is_inside_tree():
		return
	if Net.is_authority():
		room.call(&"gamble_reward", global_position + Vector2(0, 14))
	else:
		Net.request(&"rq_gamble", [room.get(&"cell")])
