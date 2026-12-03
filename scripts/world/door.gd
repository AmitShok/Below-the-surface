class_name Door
extends Node2D
## One room's side of a doorway. The open/closed/locked state lives in the
## shared FloorMap.DoorInfo, so both rooms always agree (co-op: a door
## closed by a fight is closed for everyone). Touching a key-locked door
## with a key unlocks it.

const D := "res://assets/art/doors/"

var info: FloorMap.DoorInfo
var dir := 0
var room: Node2D

var _sprite := Sprite2D.new()
var _blocker := StaticBody2D.new()
var _blocker_shape := CollisionShape2D.new()
var _knock := Area2D.new()
var _shown := ""
var _toast_cooldown := 0.0
var _icon: Sprite2D
var _icon_time := 0.0


func _ready() -> void:
	position = Geo.door_center(dir)
	rotation = [0.0, PI * 0.5, PI, -PI * 0.5][dir]
	z_index = -4
	add_child(_sprite)
	_blocker.collision_layer = 1
	_blocker.collision_mask = 0
	var rect := RectangleShape2D.new()
	rect.size = Vector2(Geo.DOOR_WIDTH, Geo.WALL)
	_blocker_shape.shape = rect
	_blocker.add_child(_blocker_shape)
	add_child(_blocker)
	# Touch zone on the room side of the door (for keys and the boss gate).
	_knock.collision_layer = 0
	_knock.collision_mask = 2
	_knock.monitorable = false
	var zone := CollisionShape2D.new()
	var zone_rect := RectangleShape2D.new()
	zone_rect.size = Vector2(Geo.DOOR_WIDTH + 4, 14)
	zone.shape = zone_rect
	zone.position = Vector2(0, 12)
	_knock.add_child(zone)
	add_child(_knock)
	_refresh()


func _physics_process(delta: float) -> void:
	_toast_cooldown -= delta
	_refresh()
	_update_icon(delta)
	if info.key_locked:
		for body in _knock.get_overlapping_bodies():
			if body.is_in_group(&"players"):
				_try_unlock(body)
	elif _joinable():
		# A fight is on next door: walking into the door joins it.
		var step := Vector2(Geo.OFFSETS[dir])
		for body in _knock.get_overlapping_bodies():
			if body is Player and body.is_local and body.is_alive() and body.velocity.dot(step) > 5.0:
				var game := get_tree().get_first_node_in_group(&"game")
				if game:
					game.call(&"join_fight", body, _other_cell(), Geo.opposite(dir))


func _try_unlock(player: Node2D) -> void:
	var state: PlayerState = player.get(&"state")
	if state.keys <= 0:
		if _toast_cooldown <= 0.0:
			_toast_cooldown = 1.5
			Events.toast.emit("NEED A KEY")
		return
	if randf() < state.stat(Stats.Stat.KEY_SAVER):
		Events.toast.emit("FREE UNLOCK!")
	else:
		state.keys -= 1
	state.changed.emit()
	info.key_locked = false
	Net.world_event("unlock", { "door": info.id })
	Sound.play(&"unlock", global_position)
	Fx.dust(global_position)


## Kind of door art seen from this room (the special room's colours show
## on both sides).
func _art_kind() -> String:
	if info.kind in ["treasure", "shop", "boss"]:
		return info.kind
	# A curse room hides behind a skull door, stained red.
	if info.kind == "curse":
		return "boss"
	return "normal"


func _refresh() -> void:
	var state := ""
	if info.kind == "secret":
		state = "secret_hidden" if info.hidden else "secret_open"
		# The secret room itself always shows its hole.
		if info.hidden and room and room.get(&"room_type") == "secret":
			state = "secret_open"
	elif info.key_locked:
		state = _art_kind() + "_locked"
	elif info.is_open():
		state = _art_kind() + "_open"
	else:
		state = _art_kind() + "_closed"
	var open := info.is_open()
	var joinable := _joinable()
	_blocker_shape.set_deferred(&"disabled", open or joinable)
	# Outside a fight the door looks open: you can walk in and join it.
	if not open and joinable:
		state = _art_kind() + "_open"
		open = true
	if state == _shown:
		return
	var was_open := _shown.ends_with("_open")
	_shown = state
	_sprite.texture = load(D + "door_" + state + ".png")
	_sprite.modulate = Color(1, 1, 1, 0.55) if state == "secret_hidden" else Color.WHITE
	if info.kind == "curse":
		_sprite.modulate = Color(1.0, 0.45, 0.45)
	if was_open != open and is_inside_tree() and _shown != "":
		# Slam / swing juice.
		_sprite.scale = Vector2(1.0, 0.7) if not open else Vector2(1.0, 1.15)
		create_tween().tween_property(_sprite, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## World-space centre of the doorway.
func world_center() -> Vector2:
	return global_position


## Special rooms announce themselves: their icon floats just inside the
## neighbouring room's doorway (secret rooms only once blown open).
func _update_icon(delta: float) -> void:
	var kind := ""
	if info.kind in ["treasure", "shop", "boss", "challenge", "curse", "sacrifice"]:
		kind = info.kind
	elif info.kind == "secret" and not info.hidden:
		kind = "secret"
	var wanted: bool = kind != "" and room != null and room.get(&"room_type") != kind
	if wanted and _icon == null:
		_icon = Sprite2D.new()
		_icon.texture = load("res://assets/art/icons/%s.png" % kind)
		_icon.material = Fx.unshaded()
		_icon.z_index = 20
		_icon.top_level = true
		add_child(_icon)
		_icon.scale = Vector2.ZERO
		create_tween().tween_property(_icon, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _icon:
		_icon.visible = wanted
	if not wanted:
		return
	_icon_time += delta
	var inward := -Vector2(Geo.OFFSETS[dir])
	_icon.global_position = (global_position + inward * 17.0 + Vector2(0, sin(_icon_time * 3.0) * 1.5)).round()
	# Boss icons pulse an ominous red.
	if kind == "boss":
		_icon.modulate = Color(1.0, 1.0, 1.0).lerp(Color(2.0, 0.6, 0.6), 0.5 + 0.5 * sin(_icon_time * 4.0))


func _other_cell() -> Vector2i:
	var mine: Vector2i = room.get(&"cell") if room else info.a
	return info.b if info.a == mine else info.a


## Shut only because the room on the other side is fighting, and our side
## is calm: players out here may still walk in and join (co-op).
func _joinable() -> bool:
	if info.combat <= 0 or info.key_locked or info.hidden or info.gate_closed or room == null:
		return false
	if room.get(&"combat"):
		return false
	var game := get_tree().get_first_node_in_group(&"game") if is_inside_tree() else null
	if game == null:
		return false
	var other: Node = game.call(&"room_node", _other_cell())
	return other != null and other.get(&"combat")
