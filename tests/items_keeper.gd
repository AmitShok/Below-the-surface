extends Node
## Active items test (headless):
##   godot --headless --path . res://tests/items_test.tscn
## Gunsmith's Die rerolls the gun in your hands (never the starter);
## the Six-Sided Die rerolls every stand in the room from the room's pool,
## shop prices included.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("[items] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.start_new([&"ninja"], 31337)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	var player: Player = (game.get(&"players") as Array)[0]
	player.controllable = false
	player.set(&"_iframes", 99999.0)
	var state := player.state

	# --- Gunsmith's Die ---------------------------------------------------------
	_check(ItemDB.get_item(&"gunsmith_die").get("active", {}).get("effect") == "gun_die", "Gunsmith's Die is an active")
	state.active = &"gunsmith_die"
	var full := int(ItemDB.get_item(&"gunsmith_die").active.charge)
	state.active_charge = full
	state.gun_index = 0
	var starter: StringName = state.guns[0].id
	player.call(&"_use_active")
	await _frames(2)
	_check(state.guns[0].id == starter, "the starter gun is never rerolled")
	_check(state.active_charge == full, "trying it on the starter gives the charge back")
	state.add_gun(&"hunter_crossbow")
	state.guns[state.gun_index].ammo = 1
	var held := state.gun_index
	var counts := {}
	for i in 12:
		var before: StringName = state.guns[held].id
		state.active_charge = full
		player.call(&"_use_active")
		await _frames(2)
		var gun: Dictionary = state.guns[held]
		var def := GunDB.get_gun(gun.id)
		counts[gun.id] = true
		if i == 0:
			_check(gun.id != before, "the held gun becomes another gun (%s -> %s)" % [before, gun.id])
			_check(int(gun.ammo) == int(def.ammo) and int(gun.mag) == int(def.mag), "it comes fully loaded")
			_check(state.guns[0].id == starter and state.gun_index == held, "the other guns and the slot stay put")
			_check(not def.get("starter", false), "never rolls a starter gun")
	_check(counts.size() >= 4, "it rolls a spread of guns (%d different in 12)" % counts.size())
	_check(int(state.active_charge) == 0, "using it spends the charge")

	# --- Six-Sided Die ----------------------------------------------------------
	var map: FloorMap = game.get(&"map")
	var shop_cell := Vector2i(-99, -99)
	for cell in map.rooms:
		if map.rooms[cell].type == "shop":
			shop_cell = cell
	_check(shop_cell != Vector2i(-99, -99), "this floor has a shop")
	if shop_cell != Vector2i(-99, -99):
		game.call(&"_enter_room", player, shop_cell, Geo.Dir.DOWN)
		await _frames(40)
		var room: Room = game.call(&"room_node", shop_cell)
		var stands := _stands(room)
		var before := stands.map(func(p: Pedestal) -> StringName: return p.content_id)
		ActiveItems.apply_world("reroll", room, player.global_position)
		await _frames(2)
		var changed := 0
		var priced := true
		for i in stands.size():
			var p: Pedestal = stands[i]
			if p.content_id != before[i]:
				changed += 1
			match p.content_type:
				"item":
					priced = priced and p.price == ItemDB.price(p.content_id) and ItemDB.get_item(p.content_id).pools.has("shop")
				"gun":
					priced = priced and p.price == GunDB.price(p.content_id)
		_check(changed >= 2, "the shop's stands are rerolled (%d of %d changed)" % [changed, stands.size()])
		_check(priced, "rerolled shop goods carry their own price and come from the shop pool")

	print("ITEMS RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


func _stands(room: Node) -> Array:
	var list := []
	for child in room.get_children():
		if child is Pedestal and not (child as Pedestal).content_id.is_empty() and (child as Pedestal).content_type in ["item", "gun", "trinket"]:
			list.append(child)
	return list


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
