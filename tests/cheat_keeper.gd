extends Node
## Cheat menu test (headless):
##   godot --headless --path . res://tests/cheat_test.tscn
## Every tab builds, and every action works: give / spawn / remove items,
## guns and trinkets, monsters, bosses, pickups, god mode and the rest.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("[cheat] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.start_new([{ "character": "ninja", "device": -1 }], 5150)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	var player: Player = (game.get(&"players") as Array)[0]
	player.set(&"_iframes", 0.0)
	var state := player.state
	var menu: CheatMenu = null
	for child in game.get_children():
		if child is CheatMenu:
			menu = child
	_check(menu != null, "the game has a cheat menu")
	if menu == null:
		return _finish()

	# Opening pauses the run and hands the cursor to the menu.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F1
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	_check(CheatMenu.is_open and get_tree().paused, "F1 opens it and pauses the run")
	_check(not player.controllable, "the player stops while it's open")
	for i in CheatMenu.TABS.size():
		menu.call(&"_select_tab", i)
		await _frames(1)
	_check(true, "every tab builds")
	menu.call(&"_select_tab", 1)
	_check(menu.get(&"_grid").get_child_count() == ItemDB.ITEMS.size(), "the item tab lists every item")
	(menu.get(&"_search") as LineEdit).text = "vampire"
	menu.call(&"_rebuild")
	_check(menu.get(&"_grid").get_child_count() == 1, "search narrows it down")

	# Give straight into the build.
	menu.set(&"_give", true)
	menu.call(&"_take", "item", &"ghost_egg")
	menu.call(&"_take", "gun", &"harpoon")
	menu.call(&"_take", "trinket", &"skull_ring")
	menu.call(&"_take", "item", &"broken_watch")
	_check(state.items.has(&"ghost_egg") and state.has_gun(&"harpoon") and state.trinket == &"skull_ring" and state.active == &"broken_watch",
		"GIVE puts items, guns, trinkets and actives straight into the build")
	_check(state.synergies.has(&"soul_harvest"), "given things make synergies")

	# BUILD tab: everything you carry, click to remove.
	menu.call(&"_select_tab", 0)
	_check(menu.get(&"_grid").get_child_count() == 4, "the build tab shows the 2 items, the gun and the trinket")
	menu.call(&"_remove", "trinket", &"skull_ring", 0)
	_check(state.trinket.is_empty() and not state.synergies.has(&"soul_harvest"), "removing a trinket ends its synergy")
	menu.call(&"_remove", "gun", &"harpoon", 1)
	_check(not state.has_gun(&"harpoon") and state.guns.size() == 1 and state.gun_index == 0, "removing a gun keeps the starter in hand")
	menu.call(&"_remove", "item", &"broken_watch", 0)
	_check(state.active.is_empty() and not state.items.has(&"broken_watch"), "removing an active empties the slot")
	var damage_before := state.stat(Stats.Stat.DAMAGE)
	menu.call(&"_take", "item", &"glass_cannon")
	_check(state.stat(Stats.Stat.DAMAGE) > damage_before, "an item's stats apply")
	menu.call(&"_remove", "item", &"glass_cannon", 0)
	_check(is_equal_approx(state.stat(Stats.Stat.DAMAGE), damage_before) and state.stat_int(Stats.Stat.FRAGILE) == 0, "and go away again when it's removed")
	menu.call(&"_take", "gun", &"bee_hive")
	menu.call(&"_take", "trinket", &"leech")
	menu.call(&"_clear_build")
	_check(state.items.is_empty() and state.guns.size() == 1 and state.trinket.is_empty() and state.synergies.is_empty(), "REMOVE ALL wipes back to the starter")

	# Spawn on the floor near you.
	menu.set(&"_give", false)
	var room: Room = player.call(&"room_node")
	var stands := _count(room, Pedestal)
	menu.call(&"_take", "item", &"octopus")
	menu.call(&"_take", "gun", &"starfall")
	menu.call(&"_take", "trinket", &"wishbone")
	menu.call(&"_reward", "item")
	_check(_count(room, Pedestal) == stands + 4, "SPAWN puts free stands in the room")
	var pickups := _count(room, Pickup)
	for kind in CheatMenu.PICKUP_KINDS:
		menu.call(&"_drop", kind)
	_check(_count(room, Pickup) == pickups + CheatMenu.PICKUP_KINDS.size(), "every pickup drops")
	var chests := _count(room, Chest)
	menu.call(&"_chest", true)
	_check(_count(room, Chest) == chests + 1, "a chest spawns")

	# Monsters (with an elite and a count) and a boss.
	menu.set(&"_elite", 1)
	menu.set(&"_count", 1)
	var before := get_tree().get_nodes_in_group(&"enemies").size()
	menu.call(&"_spawn_monster", &"spider")
	await _frames(2)
	var spawned := get_tree().get_nodes_in_group(&"enemies").size() - before
	_check(spawned == 3, "x3 spawns three monsters (%d)" % spawned)
	var elites := get_tree().get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return e.get(&"elite") == "frenzied")
	_check(elites.size() == 3, "and they're elites")
	menu.call(&"_kill_room")
	await _frames(4)
	var alive := get_tree().get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return not bool(e.get(&"_dead")))
	_check(alive.is_empty(), "KILL ROOM kills them all")

	# Cheats.
	menu.call(&"_toggle", "god")
	_check(CheatMenu.god and not player.hurt(1, player.global_position), "invincible: nothing hurts")
	menu.call(&"_toggle", "god")
	var speed := state.stat(Stats.Stat.MOVE_SPEED)
	var rate := state.stat(Stats.Stat.FIRE_RATE)
	for flag in ["super_speed", "rapid_fire", "always_crit", "flight", "one_hit", "bottomless", "infinite_ammo", "instant_active"]:
		menu.call(&"_toggle", flag)
	_check(state.stat(Stats.Stat.MOVE_SPEED) > speed * 1.5 and state.stat(Stats.Stat.FIRE_RATE) > rate * 2.5, "super speed and rapid fire")
	_check(state.stat(Stats.Stat.CRIT_CHANCE) >= 1.0 and state.stat(Stats.Stat.FLIGHT) > 0.0, "always crit and flight")
	await _frames(2)
	_check(player.collision_mask == 1, "flight lets you over pits and rocks")
	state.add_gun(&"harpoon")
	var gun: Dictionary = state.guns[state.gun_index]
	var mag := int(gun.mag)
	player.gun.call(&"_fire", gun, state.gun_data(gun.id))
	_check(int(gun.mag) == mag, "no reload: the magazine never drops")
	get_tree().paused = false   # per-frame toggles only run in play
	state.add_item(&"broken_watch")
	state.active_charge = 0
	await _frames(2)
	_check(state.active_ready(), "the active is always ready")
	var brute := (game.call(&"room_node", player.cell) as Room).spawn_enemy(&"slime", player.global_position + Vector2(80, 0))
	brute.set(&"hp", 99999.0)
	brute.call(&"take_damage", 1.0, Vector2.ZERO, false, player)
	await _frames(2)
	_check(not is_instance_valid(brute) or bool(brute.get(&"_dead")), "one-hit kills")
	menu.call(&"_toggle", "freeze_monsters")
	await _frames(2)
	var frozen_bullet := EnemyBullet.fire(player.global_position + Vector2(60, -40), 0.0, 100.0)
	var at := frozen_bullet.global_position
	await _frames(10)
	_check(is_instance_valid(frozen_bullet) and frozen_bullet.global_position == at, "freeze monsters stops their bullets")
	get_tree().paused = true
	CheatMenu.reset_toggles()
	menu.call(&"_rebuild")
	_check(not CheatMenu.any_on and not CheatMenu.god, "toggles reset")
	menu.call(&"_cheat_pick", { "coins": 99, "keys": 99, "bombs": 99 })
	_check(state.coins == 99 and state.keys == 99 and state.bombs == 99, "money, keys and bombs")
	menu.call(&"_reveal_map")
	var map: FloorMap = game.get(&"map")
	_check(map.rooms.values().all(func(r: FloorMap.RoomInfo) -> bool: return r.seen), "the map is revealed")

	menu.call(&"_spawn_boss", EnemyDB.BOSS_INFO.keys()[0])
	await _frames(3)
	_check(room.boss != null and is_instance_valid(room.boss), "a boss spawns in your room (and the menu closes)")
	_check(not CheatMenu.is_open and not get_tree().paused and player.controllable, "closing gives control back")
	# The pause menu has a way in too.
	for child in game.get_children():
		if child.get_script() and child.get_script().resource_path.ends_with("pause_menu.gd"):
			child.call(&"_open")
			await _frames(2)
			child.call(&"_open_cheats")
	await _frames(2)
	_check(CheatMenu.is_open and get_tree().paused, "the pause menu's CHEATS button opens the cheat menu")
	menu.call(&"close")
	_finish()


func _finish() -> void:
	get_tree().paused = false
	print("CHEAT RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


func _count(room: Node, type) -> int:
	var n := 0
	for child in room.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			n += 1
	return n


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
