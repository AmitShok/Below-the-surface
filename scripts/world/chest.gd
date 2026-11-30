class_name Chest
extends Area2D
## Brown chests open on touch (pickups, sometimes an item); locked teal
## chests need a key and hold a gun or an item (Gungeon style).

const LITTLE := preload("res://assets/ninja/items/Treasure/LittleTreasureChest.png")
const BIG := preload("res://assets/ninja/items/Treasure/BigTreasureChest.png")

var locked := false
var room: Node2D
var _opened := false
var _sprite := Sprite2D.new()
var _atlas := AtlasTexture.new()
var _toast_cooldown := 0.0
var _request_cooldown := 0.0


func _ready() -> void:
	collision_layer = 128
	collision_mask = 2
	monitorable = false
	_atlas.atlas = BIG if locked else LITTLE
	_atlas.region = Rect2(0, 0, 16, 14 if locked else 16)
	_sprite.texture = _atlas
	_sprite.offset = Vector2(0, -7)
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	shape.position = Vector2(0, -5)
	add_child(shape)
	_sprite.scale = Vector2(0.3, 1.6)
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_toast_cooldown -= delta
	_request_cooldown -= delta
	if _opened:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group(&"players") and body.call(&"is_alive") and body.get(&"is_local"):
			_try_open(body)
			return


func _try_open(player: Node2D) -> void:
	var state: PlayerState = player.get(&"state")
	if not Net.is_authority() and _request_cooldown > 0.0:
		return
	if locked:
		if state.keys <= 0:
			if _toast_cooldown <= 0.0:
				Events.toast.emit("NEED A KEY")
				_toast_cooldown = 1.5
			return
		state.keys -= 1
		state.changed.emit()
		Sound.play(&"unlock", global_position)
	if not Net.is_authority():
		_request_cooldown = 999.0  # one request per chest
		Net.request(&"rq_chest", [room.get(&"cell"), String(name)])
		return
	open_and_reward()


## Host: opens the chest everywhere and rolls its loot.
func open_and_reward() -> void:
	if _opened:
		return
	open_visual()
	if room:
		Net.broadcast(&"net_chest_opened", [room.get(&"cell"), String(name)])
	if room == null:
		return
	if locked:
		room.call(&"spawn_reward_pedestal", "gun" if randf() < 0.6 else "item", global_position + Vector2(0, 18))
	elif randf() < 0.1:
		room.call(&"spawn_reward_pedestal", "item", global_position + Vector2(0, 18))
	else:
		for i in randi_range(2, 3):
			room.call(&"drop_pickup", ["coin", "coin", "coin", "key", "bomb", "heart_half", "ammo"].pick_random(), global_position + Vector2(0, -6))


func open_visual() -> void:
	if _opened:
		return
	_opened = true
	_atlas.region.position.x = 16
	Sound.play(&"chest_open", global_position)
	_sprite.scale = Vector2(1.3, 0.7)
	create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.puff(global_position + Vector2(0, -8), Color(0.8, 0.75, 0.7, 0.7))


func is_opened() -> bool:
	return _opened
