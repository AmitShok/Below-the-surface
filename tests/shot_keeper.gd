extends Node
## Lives on the root across scene changes; see shot.gd.
## Scenarios: menu, select, couch, online, start, combat, boss, shop,
## treasure, split (2 couch players in different rooms).
## Options: floor=, hero=, players= (couch run), items=a,b, guns=a,b,
## wait=, fire=. Looks: skin=, finish= (unlocked for the shot), locked (keep them locked).

var args := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var scenario: String = args.get("scenario", "start")
	if (args.has("skin") or args.has("finish")) and not args.has("locked"):
		for row in SkinDB.unlockables():
			var unlock: Dictionary = row[2].unlock
			Profile.counters[unlock.counter] = maxi(int(Profile.counters.get(unlock.counter, 0)), int(unlock.goal))
	if args.has("pin"):
		# Pin the menu crosshair (normally at the mouse) for the screenshot.
		var xy := String(args.pin).split(",")
		Cursor.pin = Vector2(float(xy[0]), float(xy[1]))
	if scenario in ["menu", "select", "couch", "online", "codex", "padmenu", "padoptions", "options", "rebind"]:
		if args.has("save"):
			# A mid-run save so the menu shows CONTINUE (removed again below).
			Run.start_new([&"hunter"], 5)
			Run.floor_number = 2
			Run.save_floor_start()
		if args.has("descent"):
			Profile.best("descent_unlocked", 8)
			Run.descent = int(args.descent)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		await _frames(40)
		var menu := get_tree().current_scene
		match scenario:
			"select":
				menu.call(&"_open_heroes", 0)
				var cards: Array = menu.get(&"_cards")
				cards[0].call(&"set_hero", int(args.get("pick", "1")))
				if args.has("skin") or args.has("finish"):
					var card: Control = cards[0]
					card.set(&"skin_id", StringName(args.get("skin", card.get(&"skin_id"))))
					card.set(&"finish_id", StringName(args.get("finish", card.get(&"finish_id"))))
					card.call(&"_refresh")
			"couch":
				menu.call(&"_open_heroes", 1)
				var cards: Array = menu.get(&"_cards")
				cards[1].call(&"set_joined", true, 0)
				cards[1].call(&"set_hero", 2)
				cards[2].call(&"set_joined", true, 1)
				cards[2].call(&"set_hero", 3)
				cards[1].call(&"set_ready", true)
			"online":
				menu.call(&"_show_screen", menu.get(&"_online_screen"))
			"options":
				var opts: Node = menu.get(&"_options")
				menu.call(&"_hide_all")
				opts.call(&"open")
				opts.get(&"_tabs").current_tab = int(args.get("tab", "0"))
			"rebind":
				var opt: Node = menu.get(&"_options")
				menu.call(&"_hide_all")
				opt.call(&"open")
				var old_key = Settings.value(&"key_roll")
				var old_pad = Settings.value(&"pad_roll")
				opt.set(&"_capture", { "setting": "key_roll", "kind": "key", "button": null })
				var key := InputEventKey.new()
				key.physical_keycode = KEY_F
				key.pressed = true
				Input.parse_input_event(key)
				await _frames(3)
				var has_f := false
				for e in InputMap.action_get_events(&"roll"):
					if e is InputEventKey and e.physical_keycode == KEY_F:
						has_f = true
				print("REBIND key: ", Controls.binding_name(&"key_roll"), " in input map: ", has_f)
				opt.set(&"_capture", { "setting": "pad_roll", "kind": "pad", "button": null })
				var pad_event := InputEventJoypadButton.new()
				pad_event.button_index = JOY_BUTTON_RIGHT_STICK
				pad_event.pressed = true
				Input.parse_input_event(pad_event)
				await _frames(3)
				print("REBIND pad: ", Controls.binding_name(&"pad_roll"), " = ", Controls.pad(&"roll") == JOY_BUTTON_RIGHT_STICK)
				Settings.set_value(&"key_roll", old_key)
				Settings.set_value(&"pad_roll", old_pad)
				print("REBIND restored: ", Controls.binding_name(&"key_roll"), " ", Controls.binding_name(&"pad_roll"))
				_save()
				return
			"padoptions":
				# Drive the options screen with gamepad buttons only.
				var options: Node = menu.get(&"_options")
				menu.call(&"_hide_all")
				options.call(&"open")
				await _frames(5)
				var vp := get_viewport()
				print("PADOPT first focus: ", vp.gui_get_focus_owner())
				var before := float(Settings.value(&"master_volume"))
				await _pad(JOY_BUTTON_DPAD_LEFT)
				print("PADOPT master volume ", before, " -> ", Settings.value(&"master_volume"))
				await _pad(JOY_BUTTON_DPAD_RIGHT)
				await _pad(JOY_BUTTON_RIGHT_SHOULDER)
				print("PADOPT tab: ", options.get(&"_tabs").current_tab, " focus: ", vp.gui_get_focus_owner())
				var crt_before = Settings.value(&"fullscreen")
				await _pad(JOY_BUTTON_DPAD_DOWN)
				await _pad(JOY_BUTTON_DPAD_DOWN)
				var crt_was = Settings.value(&"crt_enabled")
				await _pad(JOY_BUTTON_A)
				print("PADOPT crt toggled: ", crt_was, " -> ", Settings.value(&"crt_enabled"))
				await _pad(JOY_BUTTON_A)
				await _pad(JOY_BUTTON_RIGHT_SHOULDER)
				print("PADOPT tab: ", options.get(&"_tabs").current_tab)
				await _frames(20)
				await _pad(JOY_BUTTON_B)
				print("PADOPT closed: ", not options.call(&"is_open"), " title menu visible: ", (menu.get(&"_menu") as Control).visible)
				_save()
				return
			"padmenu":
				# Gamepad A on the focused title button (SOLO RUN) opens hero select.
				await _frames(10)
				for pressed in [true, false]:
					var pad := InputEventJoypadButton.new()
					pad.device = 0
					pad.button_index = JOY_BUTTON_A
					pad.pressed = pressed
					Input.parse_input_event(pad)
					await _frames(3)
				print("PADMENU heroes visible: ", (menu.get(&"_heroes_screen") as Control).visible)
			"codex":
				# A profile part-way through: some finds, a few challenges done.
				for id in ItemDB.ITEMS.keys() + GunDB.GUNS.keys() + TrinketDB.TRINKETS.keys():
					if args.has("all") or String(id) in ["fortune_cookie", "tea_leaf", "bat_wings", "tesla_link", "holy_grail", "kunai_pistol", "storm_coil", "gold_tooth", "lodestone"]:
						Profile.discover(StringName(id))
				for counter in [["kills", 300], ["bosses", 2], ["best_combo", 14], ["purchases", 10]]:
					Profile.add(counter[0], counter[1])
				var notes := ["KILLED BY THE MAW", "DIED IN THE CATACOMBS", "ESCAPED THE DEPTHS", "KILLED BY THE BROOD MOTHER"]
				for r in 6:
					Profile.record_run({ "date": "2026-12-0%dT21:14:00" % (r + 1), "won": r == 2, "heroes": [["ninja", "hunter", "samurai"][r % 3]] + (["sorcerer"] if r == 4 else []), "floor": [7, 2, 7, 4, 3, 5][r], "time": 600 + r * 97, "kills": 80 + r * 31, "bosses": [6, 1, 7, 3, 2, 4][r], "score": 4000 + r * 1733, "descent": 1 if r == 1 else 0, "daily": r == 3, "note": notes[r % 4], "items": ["fortune_cookie", "bat_wings", "tesla_link", "ruby", "holy_grail"], "coop": r == 4 })
				var codex: Node = menu.get(&"_codex")
				menu.call(&"_hide_all")
				codex.call(&"open")
				codex.call(&"_set_tab", int(args.get("tab", "0")))
				codex.set(&"_selected", int(args.get("pick", "2")))
		await _frames(int(args.get("wait", "40")))
		_save()
		return
	if scenario == "end":
		var heroes_end := ["ninja", "samurai", "hunter", "sorcerer"]
		var list := []
		for i in int(args.get("players", "2")):
			list.append({ "character": heroes_end[i], "device": i - 1 })
		Run.start_new(list, 7)
		Run.floor_number = 3
		Run.elapsed = 754.0
		for state in Run.players:
			for id in ["fortune_cookie", "bat_wings", "tesla_link", "tea_leaf", "holy_grail", "lucky_nut", "love_letter"]:
				state.add_item(StringName(id))
			state.add_gun(&"storm_coil")
			state.set_trinket(&"lodestone")
			state.kills = 87
		Run.end_run("victory" if args.has("won") else "dead")
		Profile.run_unlocks = [&"tesla_link", &"gold_tooth"]
		get_tree().change_scene_to_file("res://scenes/end_screen.tscn")
		await _frames(int(args.get("wait", "150")))
		_save()
		return
	# Inspection: setting=key:value (in memory only, never saved).
	for pair in String(args.get("setting", "")).split(";", false):
		var kv := pair.split(":")
		var v: Variant = kv[1]
		if kv[1] in ["true", "false"]:
			v = kv[1] == "true"
		elif kv[1].is_valid_float():
			v = float(kv[1])
		Settings._values[StringName(kv[0])] = v
	if args.has("pad"):
		Controls.using_pad = true
	var count := int(args.get("players", "1"))
	if scenario == "split":
		count = maxi(count, 2)
	var heroes := ["ninja", "samurai", "hunter", "sorcerer"]
	var entries := []
	for i in count:
		entries.append({ "character": args.get("hero", heroes[i]) if i == 0 else heroes[i], "device": -1 if i == 0 else i - 1 })
	if args.has("boss"):
		EnemyDB.forced_boss = StringName(args.boss)
	Run.start_new(entries, int(args.get("seed", "12345")))
	if args.has("skin"):
		Run.players[0].skin = StringName(args.skin)
	if args.has("finish"):
		Run.players[0].finish = StringName(args.finish)
	Run.floor_number = int(args.get("floor", "1"))
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(20)
	var game := get_tree().current_scene
	var player: Node2D = game.get(&"players")[0]
	var map: FloorMap = game.get(&"map")
	for item in String(args.get("items", "")).split(",", false):
		player.get(&"state").call(&"add_item", StringName(item))
	for gun in String(args.get("guns", "")).split(",", false):
		player.get(&"state").call(&"add_gun", StringName(gun))
	if args.has("trinket"):
		player.get(&"state").call(&"set_trinket", StringName(args.trinket))
	var target := FloorMap.START
	match scenario:
		"combat", "boss", "shop", "treasure", "split", "room":
			var want: String = { "combat": "normal", "boss": "boss", "shop": "shop", "treasure": "treasure", "split": "normal", "room": args.get("kind", "curse") }[scenario]
			for cell in map.rooms:
				if map.rooms[cell].type == want:
					target = cell
					break
		"near", "pause":
			# A cleared room next to a special room (door icon in view).
			var kind: String = args.get("kind", "treasure")
			for cell in map.rooms:
				for dir in 4:
					var other: Vector2i = cell + Geo.OFFSETS[dir]
					if map.rooms.has(other) and map.rooms[other].type == kind and map.rooms[cell].type != kind:
						target = cell
			if target != FloorMap.START:
				map.rooms[target].cleared = true
	if target != FloorMap.START:
		for door in map.doors.values():
			door.key_locked = false
			door.gate_closed = false
		game.call(&"_enter_room", player, target, Geo.Dir.DOWN)
	if args.has("spawn"):
		var here: Node2D = game.call(&"room_node", player.get(&"cell"))
		var ids := String(args.spawn).split(",", false)
		for i in ids.size():
			var parts := ids[i].split(":")
			here.call(&"spawn_enemy", StringName(parts[0]), player.global_position + Vector2.from_angle(-PI * 0.9 + i * 0.6) * 55.0, parts[1] if parts.size() > 1 else "")
	if args.has("lit"):
		# Inspection only: full light, no dread overlay.
		(game.get(&"ambient_node") as CanvasModulate).color = Color(1, 1, 1)
		var horror_node: Node = game.get(&"horror")
		if horror_node:
			horror_node.process_mode = Node.PROCESS_MODE_DISABLED
		player.set(&"_iframes", 9999.0)
	if args.has("corrupt"):
		await _frames(5)
		player.set(&"_iframes", 9999.0)
		for e in get_tree().get_nodes_in_group(&"enemies"):
			var mat := (e.get(&"_flash") as ShaderMaterial)
			if mat:
				mat.set_shader_parameter(&"corrupt", float(args.corrupt))
	await _frames(int(args.get("wait", "90")))
	if args.has("fire"):
		Input.action_press(&"shoot")
		await _frames(int(args.get("fire", "20")))
	if args.has("active"):
		var st: PlayerState = player.get(&"state")
		st.active = StringName(args.active)
		st.active_charge = 99
		var here: Node = game.call(&"room_node", player.get(&"cell"))
		var hp_sum := func() -> float:
			var total := 0.0
			for e in get_tree().get_nodes_in_group(&"enemies"):
				total += float(e.get(&"hp"))
			return total
		var before: float = hp_sum.call()
		var rocks := 0
		for c in here.get_children():
			if c is Obstacle:
				rocks += 1
		var pickups := get_tree().get_nodes_in_group(&"pickups").size()
		var items_before := st.items.duplicate()
		var hp_before := st.hp
		player.call(&"_use_active")
		await _frames(40)
		var rocks_after := 0
		for c in here.get_children():
			if c is Obstacle and is_instance_valid(c) and not c.is_queued_for_deletion():
				rocks_after += 1
		print("  wallet: coins %d keys %d bombs %d" % [st.coins, st.keys, st.bombs])
		print("ACTIVE %s: enemy hp %.0f -> %.0f, player hp %d -> %d, pickups %d -> %d, obstacles %d -> %d, items %s -> %s" % [args.active, before, hp_sum.call(), hp_before, st.hp, pickups, get_tree().get_nodes_in_group(&"pickups").size(), rocks, rocks_after, items_before, st.items])
	if args.has("offer"):
		# Stand on the sacrifice altar for a while.
		for child in (game.call(&"room_node", player.get(&"cell")) as Node).get_children():
			if child is Altar:
				player.call(&"place_at", child.global_position + Vector2(0, -2))
		await _frames(int(args.offer))
	if args.has("litter"):
		# Leave things behind in the start room, then look at the map.
		var start_room: Node2D = game.get(&"_rooms")[FloorMap.START]
		var mid: Vector2 = start_room.global_position + Geo.ROOM_SIZE * 0.5
		for kind in ["coin", "key", "heart"]:
			start_room.call(&"drop_pickup", kind, mid + Vector2(randf_range(-40, 40), 30))
		start_room.call(&"spawn_chest_local", "litter_chest", true, Geo.ROOM_SIZE * 0.5 + Vector2(40, 0))
		start_room.call(&"spawn_reward_pedestal", "item", mid + Vector2(-60, 0))
		await _frames(40)
		Input.action_press(&"map")
		await _frames(10)
	if args.has("bleed"):
		# Hit every enemy a few times, then kill half of them.
		var enemies := get_tree().get_nodes_in_group(&"enemies")
		for round_i in 3:
			for enemy in enemies:
				if is_instance_valid(enemy):
					enemy.call(&"take_damage", 1.0, Vector2.from_angle(randf() * TAU) * 40.0, round_i == 2, player)
			await _frames(12)
		for i in enemies.size():
			if i % 2 == 0 and is_instance_valid(enemies[i]):
				enemies[i].call(&"take_damage", 999.0, Vector2.RIGHT * 60.0, false, player)
		await _frames(int(args.get("bleed", "20")))
	if args.has("ping"):
		for node in get_tree().get_nodes_in_group(&"pedestals"):
			if Geo.cell_at((node as Node2D).global_position) == player.get(&"cell"):
				player.set(&"_ping_cooldown", 0)
				player.call(&"_ping", Vector2.RIGHT, (node as Node2D).global_position + Vector2(0, -6))
				break
		await _frames(int(args.ping))
	if args.has("cursorsheet"):
		# The hardware cursor for every crosshair style x centre (in memory only).
		var keep_style: Variant = Settings._values[&"crosshair_style"]
		var keep_center: Variant = Settings._values[&"crosshair_center"]
		var zoom := 6
		var cell := 31 * zoom + 6
		var sheet := Image.create(ReticleView.CENTERS.size() * cell + 6, ReticleView.STYLE_NAMES.size() * cell + 6, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("5d275d"))
		for s in ReticleView.STYLE_NAMES.size():
			for c in ReticleView.CENTERS.size():
				Settings._values[&"crosshair_style"] = ReticleView.STYLE_NAMES[s]
				Settings._values[&"crosshair_center"] = ReticleView.CENTERS[c]
				var img: Image = Cursor.build_image()
				img.resize(img.get_width() * zoom, img.get_height() * zoom, Image.INTERPOLATE_NEAREST)
				sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(6 + c * cell, 6 + s * cell))
				# Mark the hotspot.
				var hot := Vector2i(6 + c * cell, 6 + s * cell) + Vector2i(15 * zoom + zoom / 2, 15 * zoom + zoom / 2)
				sheet.set_pixelv(hot, Color.RED)
		Settings._values[&"crosshair_style"] = keep_style
		Settings._values[&"crosshair_center"] = keep_center
		sheet.save_png(args.cursorsheet)
		print("CURSORSHEET saved")
	if args.has("aimsheet"):
		# 8 aim directions x 4 guns, cropped round the hero and enlarged.
		player.set(&"controllable", false)
		var guns_to_show := ["kunai_pistol", "hunter_crossbow", "boom_tube", "gatling"]
		var crop := 66
		var zoom := 2
		var sheet := Image.create(8 * crop * zoom + 9 * 4, guns_to_show.size() * crop * zoom + (guns_to_show.size() + 1) * 4, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("1a1c2c"))
		for g in guns_to_show.size():
			var st: PlayerState = player.get(&"state")
			st.add_gun(StringName(guns_to_show[g]))
			st.changed.emit()
			await _frames(20)
			for d in 8:
				var dir := Vector2.from_angle(d * TAU / 8.0 - PI * 0.5)
				player.get(&"gun").call(&"aim", dir)
				player.call(&"_set_facing", dir)
				await _frames(4)
				var img := get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				img.linear_to_srgb()
				var at: Vector2 = get_viewport().get_canvas_transform() * (player.global_position + Vector2(0, -8))
				var part := img.get_region(Rect2i(Vector2i(at) - Vector2i(crop / 2, crop / 2), Vector2i(crop, crop)))
				part.resize(crop * zoom, crop * zoom, Image.INTERPOLATE_NEAREST)
				sheet.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(4 + d * (crop * zoom + 4), 4 + g * (crop * zoom + 4)))
		sheet.save_png(args.aimsheet)
		print("AIMSHEET saved")
	if args.has("killboss"):
		var bosses := get_tree().get_nodes_in_group(&"bosses")
		player.set(&"_iframes", 9999.0)
		for b in bosses:
			b.set(&"_intro", 0.0)
			b.call(&"take_damage", 99999.0, Vector2.ZERO, false, player)
		await _frames(int(args.killboss))
	if args.has("scare"):
		var horror: Node = game.get(&"horror")
		var locals: Array = [player]
		for i in 4:
			horror.call(&"_spawn_eyes", locals)
		horror.call(&"_make_figure", player.global_position + Vector2(110, -40), false)
		await _frames(90)
	if args.has("banner"):
		var item := ItemDB.get_item(&"tesla_link")
		Events.item_banner.emit(item.name, item.desc, int(item.quality))
		await _frames(20)
	if args.has("build"):
		Input.action_press(&"build")
		await _frames(15)
	if args.has("cheats"):
		for child in game.get_children():
			if child is CheatMenu:
				for id in [&"ghost_egg", &"octopus", &"broken_watch"]:
					game.get(&"players")[0].state.add_item(id)
				game.get(&"players")[0].state.add_gun(&"harpoon")
				game.get(&"players")[0].state.set_trinket(&"skull_ring")
				child.call(&"open")
				child.call(&"_select_tab", int(args.cheats))
				if args.has("hover"):
					child.get(&"_info").text = "Click to remove Ghost Egg  [ITEM]  Kills release a hungry soul"
		await _frames(20)
	if scenario == "pause":
		for child in game.get_children():
			if child.has_method(&"_open") and child.get_script().resource_path.ends_with("pause_menu.gd"):
				child.call(&"_open")
		await _frames(20)
	_save()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _save() -> void:
	if args.has("save"):
		Run.delete_save()
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.linear_to_srgb()
	image.save_png(args.get("out", "user://shot.png"))
	print("saved ", args.get("out", "user://shot.png"))
	Sound.quit_game()


## Press and release a gamepad button on pad 0.
func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(3)
