class_name Pedestal
extends Area2D
## An item, gun or shop good floating over a stone stand. Touch to take it
## (shops charge coins). Items show the Isaac-style name banner; actives
## swap with the one you hold (the old one is left on the stand).

const DUNGEON := preload("res://assets/ninja/tiles/dungeon.png")
const STAND := Vector2i(2, 3)

## "item" | "gun" | "trinket" | "pickup" (shop consumables: heart, key, bomb, ammo, armor)
var content_type := "item"
var content_id: StringName
var price := 0
var room: Node2D
var show_stand := true

var _icon := Sprite2D.new()
var _glow := Sprite2D.new()
var _price_label: Label
var _time := 0.0
var _cooldown := 0.6
var _empty := false
var _base_y := -22.0


func set_content(type: String, id: StringName) -> void:
	content_type = type
	content_id = id
	_empty = id.is_empty()
	if is_inside_tree():
		_refresh()


func _ready() -> void:
	add_to_group(&"pedestals")
	collision_layer = 128
	collision_mask = 2
	monitorable = false
	if show_stand:
		var stand := Sprite2D.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = DUNGEON
		atlas.region = Rect2(Vector2(STAND * 16), Vector2(16, 16))
		stand.texture = atlas
		stand.offset = Vector2(0, -8)
		add_child(stand)
		# The stand is solid so you can't walk through it.
		var body := StaticBody2D.new()
		body.collision_layer = 32
		var block := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(12, 6)
		block.shape = rect
		block.position = Vector2(0, -3)
		body.add_child(block)
		add_child(body)
	if not show_stand:
		_base_y = -12.0
	_glow.texture = preload("res://assets/art/spark.png")
	_glow.region_enabled = true
	_glow.region_rect = Rect2(0, 0, 7, 7)
	_glow.scale = Vector2(3, 3)
	_glow.material = Fx.unshaded()
	_glow.position = Vector2(0, _base_y)
	add_child(_glow)
	_icon.position = Vector2(0, _base_y)
	_icon.material = Fx.unshaded()
	add_child(_icon)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	shape.shape = circle
	shape.position = Vector2(0, -6)
	add_child(shape)
	if price > 0:
		_price_label = Label.new()
		_price_label.add_theme_font_size_override(&"font_size", 8)
		_price_label.add_theme_constant_override(&"shadow_offset_x", 1)
		_price_label.add_theme_constant_override(&"shadow_offset_y", 1)
		_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_price_label.size = Vector2(40, 10)
		_price_label.position = Vector2(-20, 1)
		_price_label.material = Fx.unshaded()
		add_child(_price_label)
	_refresh()


func _refresh() -> void:
	_icon.visible = not _empty
	_glow.visible = not _empty
	if _price_label:
		_price_label.visible = not _empty
		_price_label.text = "%d c" % effective_price()
	if _empty:
		return
	var color := Color.WHITE
	match content_type:
		"item":
			_icon.texture = ItemDB.icon(content_id)
			color = ItemDB.QUALITY_COLORS[int(ItemDB.get_item(content_id).quality)]
		"gun":
			_icon.texture = GunDB.icon(content_id)
			color = ItemDB.QUALITY_COLORS[int(GunDB.get_gun(content_id).quality)]
		"trinket":
			_icon.texture = TrinketDB.icon(content_id)
			color = ItemDB.QUALITY_COLORS[int(TrinketDB.get_trinket(content_id).quality) + 1]
		"pickup":
			var def: Dictionary = Pickup.KINDS[String(content_id)]
			var tex: Texture2D = load(def.tex)
			if def.has("region"):
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = def.region
				tex = atlas
			elif def.has("frames"):
				var atlas2 := AtlasTexture.new()
				atlas2.atlas = tex
				atlas2.region = Rect2(Vector2.ZERO, Vector2(def.size))
				tex = atlas2
			_icon.texture = tex
	_glow.modulate = Color(color.r * 1.6, color.g * 1.6, color.b * 1.6, 0.55)


func _physics_process(delta: float) -> void:
	_time += delta
	_cooldown -= delta
	_icon.position.y = _base_y + sin(_time * 2.5) * 2.0
	_glow.position.y = _icon.position.y
	_glow.rotation += delta * 0.8
	if _price_label and price > 0:
		var anyone_rich := false
		for node in get_tree().get_nodes_in_group(&"players"):
			if (node.get(&"state") as PlayerState).coins >= effective_price():
				anyone_rich = true
		_price_label.modulate = Color.WHITE if anyone_rich else Color(1, 0.5, 0.5)
		_price_label.text = "%d c" % effective_price()
	if _empty or _cooldown > 0.0:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group(&"players") and body.call(&"is_alive") and body.get(&"is_local"):
			_take(body)
			return


func _take(player: Node2D) -> void:
	var state: PlayerState = player.get(&"state")
	if price > 0 and state.coins < effective_price():
		_cooldown = 0.8
		Events.toast.emit("NOT ENOUGH COINS")
		Sound.play(&"empty_click", global_position)
		return
	if content_type == "pickup" and not Pickup.can_take(String(content_id), state):
		_cooldown = 0.8
		return
	_cooldown = 1.0
	if not Net.is_authority():
		# The host owns the stand: ask for its contents.
		Net.request(&"rq_take", [room.get(&"cell"), String(name), state.index])
		return
	var type := content_type
	var id := content_id
	var cost := price
	set_content(content_type, &"")
	price = 0
	var dropped := grant(player, type, id, cost, _icon.texture)
	if not dropped.is_empty():
		set_content("trinket" if type == "trinket" else "item", dropped)
	if room:
		Net.broadcast(&"net_pedestal_set", [room.get(&"cell"), String(name), content_type, content_id, 0])
		room.call(&"on_pedestal_taken", self)


## Host: hand over the contents to a client's player (returns them, or "").
func take_for_remote() -> Array:
	if _empty:
		return []
	var result := [content_type, content_id, price]
	set_content(content_type, &"")
	price = 0
	return result


## Gives `type`/`id` to a player (pays `cost`). Returns a swapped-out active
## item to leave on the stand, or "".
static func grant(player: Node2D, type: String, id: StringName, cost: int, icon: Texture2D) -> StringName:
	var state: PlayerState = player.get(&"state")
	if cost > 0:
		cost = ceili(cost * (1.0 - maxf(state.stat(Stats.Stat.SHOP_DISCOUNT), 0.3 if Run.omen() == "greed" else 0.0)))
		if Run.has_descent(7):
			cost = ceili(cost * 1.3)
		state.coins = maxi(0, state.coins - cost)
		Profile.add("purchases")
		Sound.play(&"buy", player.global_position)
	if type != "pickup" and player.get(&"is_local"):
		Profile.discover(id)
	var dropped: StringName = &""
	match type:
		"item":
			var item := ItemDB.get_item(id)
			dropped = state.add_item(id)
			Sound.play(&"item_pick")
			Events.item_banner.emit(item.name, item.desc, int(item.quality))
			player.call(&"celebrate", icon if icon else ItemDB.icon(id))
		"gun":
			var gun := GunDB.get_gun(id)
			state.add_gun(id)
			Sound.play(&"gun_pick")
			Events.item_banner.emit(gun.name, gun.desc, int(gun.quality))
			player.call(&"celebrate", icon if icon else GunDB.icon(id))
		"trinket":
			var trinket := TrinketDB.get_trinket(id)
			dropped = state.set_trinket(id)
			Sound.play(&"item_pick")
			Events.item_banner.emit(trinket.name, trinket.desc, int(trinket.quality) + 1)
			player.call(&"celebrate", icon if icon else TrinketDB.icon(id))
		"pickup":
			Pickup.apply(String(id), state, player.global_position)
	state.changed.emit()
	return dropped


## The price after the best shop discount any local player has.
func effective_price() -> int:
	if price <= 0:
		return 0
	var discount := 0.0
	if Run.omen() == "greed":
		discount = 0.3
	for node in get_tree().get_nodes_in_group(&"players"):
		if node.get(&"is_local"):
			discount = maxf(discount, (node.get(&"state") as PlayerState).stat(Stats.Stat.SHOP_DISCOUNT))
	return ceili(price * (1.0 - discount) * (1.3 if Run.has_descent(7) else 1.0))
