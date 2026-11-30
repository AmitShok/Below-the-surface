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
		if randf() < state.stat(Stats.Stat.KEY_SAVER):
			Events.toast.emit("FREE UNLOCK!")
		else:
			state.keys -= 1
		state.changed.emit()
		Sound.play(&"unlock", global_position)
		Profile.add("locked_chests")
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
	_roll_loot()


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


## Host: what spills out.
## Free (brown) chest: 2-3 everyday pickups, rarely a trinket.
## Locked (gold) chest: 4-6 valuable pickups (gold coins, full hearts,
## armor, keys), often a trinket, and in rare cases an item or a gun.
func _roll_loot() -> void:
	var luck := 0.0
	var extra := 0
	for node in get_tree().get_nodes_in_group(&"players"):
		var state: PlayerState = node.get(&"state")
		luck = maxf(luck, state.stat(Stats.Stat.LUCK))
		extra = maxi(extra, state.stat_int(Stats.Stat.CHEST_LUCK))
	var at := global_position + Vector2(0, -6)
	var below := global_position + Vector2(0, 20)
	if locked:
		var roll := randf()
		if roll < 0.06 + luck * 0.01:
			room.call(&"spawn_reward_pedestal", "item", below)
		elif roll < 0.09 + luck * 0.015:
			room.call(&"spawn_reward_pedestal", "gun", below)
		elif roll < 0.3 + luck * 0.02:
			room.call(&"spawn_reward_pedestal", "trinket", below)
		var table := ["coin5", "coin5", "coin", "coin", "heart", "armor", "key", "bomb", "bomb", "ammo"]
		for i in randi_range(4, 6) + extra * 2:
			room.call(&"drop_pickup", table.pick_random(), at)
	else:
		if randf() < 0.05 + luck * 0.01:
			room.call(&"spawn_reward_pedestal", "trinket", below)
		var table := ["coin", "coin", "coin", "key", "bomb", "heart_half", "ammo"]
		for i in randi_range(2, 3) + extra:
			room.call(&"drop_pickup", table.pick_random(), at)
