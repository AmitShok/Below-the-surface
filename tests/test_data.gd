extends Node
## Headless data + generation tests:
##   godot --headless --path . res://tests/test_data.tscn
## Checks every item/gun/enemy/synergy reference, every room layout
## (size + all doors reachable) and 200 generated floors per depth.

var _fails := 0


func _ready() -> void:
	Profile.use_test_profile()
	_test_items()
	_test_guns()
	_test_enemies()
	_test_synergies()
	_test_layouts()
	_test_floors()
	_test_stats()
	_test_save_roundtrip()
	_test_descent()
	_test_daily_and_history()
	_test_room_codes()
	print("TEST RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)


func _test_items() -> void:
	var by_quality := [0, 0, 0, 0, 0]
	for id in ItemDB.ITEMS:
		var item: Dictionary = ItemDB.ITEMS[id]
		_check(ResourceLoader.exists(item.icon), "item icon %s -> %s" % [id, item.icon])
		_check(item.quality >= 0 and item.quality <= 4, "item quality %s" % id)
		_check(not item.pools.is_empty(), "item pools %s" % id)
		for mod in item.get("mods", []):
			_check(mod.size() == 3, "item mod shape %s" % id)
		by_quality[item.quality] += 1
	print("items: %d  by quality %s" % [ItemDB.ITEMS.size(), by_quality])
	_check(ItemDB.ITEMS.size() >= 40, "at least 40 items")
	var rng := RandomNumberGenerator.new()
	for pool in ["treasure", "shop", "boss", "secret"]:
		for i in 50:
			var id := ItemDB.roll(rng, pool, 1 + i % 4, 0.0, [])
			_check(ItemDB.ITEMS.has(id), "roll %s gave %s" % [pool, id])


func _test_guns() -> void:
	var found := 0
	for id in GunDB.GUNS:
		var gun: Dictionary = GunDB.GUNS[id]
		_check(ResourceLoader.exists(GunDB.G + String(id) + ".png"), "gun sprite %s" % id)
		_check(GunDB.BULLETS.has(gun.bullet), "gun bullet style %s" % id)
		for key in ["damage", "rate", "mag", "reload", "ammo", "speed", "spread", "range", "sound", "grip", "muzzle"]:
			_check(gun.has(key), "gun %s missing %s" % [id, key])
		_check(Sound.SOUNDS.has(gun.sound), "gun sound %s" % id)
		var tex: Texture2D = GunDB.icon(id)
		if tex:
			_check(gun.muzzle[0] < tex.get_width() and gun.muzzle[1] < tex.get_height(), "gun muzzle inside sprite %s" % id)
		if not gun.get("starter", false):
			found += 1
	for style in GunDB.BULLETS:
		_check(ResourceLoader.exists(GunDB.BULLETS[style].tex), "bullet tex %s" % style)
	print("guns: %d (%d found guns)" % [GunDB.GUNS.size(), found])
	_check(found >= 14, "at least 14 found guns")


func _test_enemies() -> void:
	for id in EnemyDB.ENEMIES:
		var def: Dictionary = EnemyDB.ENEMIES[id]
		_check(ResourceLoader.exists(def.sheet), "enemy sheet %s" % id)
		_check(def.brain in ["chaser", "hopper", "flyer", "turret", "gunner", "charger", "burrower", "spinner", "exploder", "warden", "stalker"], "enemy brain %s" % id)
	for floor_number in range(1, FloorThemes.FLOOR_COUNT + 1):
		_check(not EnemyDB.pool(floor_number).is_empty(), "enemy pool floor %d" % floor_number)
	for pool in EnemyDB.BOSS_POOLS:
		for id in pool:
			_check(EnemyDB.BOSS_INFO.has(id), "boss pool entry %s has info" % id)
	_check(EnemyDB.BOSS_POOLS.size() == FloorThemes.FLOOR_COUNT, "a boss pool per floor")
	_check(FloorThemes.THEMES.size() == FloorThemes.FLOOR_COUNT, "a theme per floor")
	for theme in FloorThemes.THEMES:
		_check(Sound.MUSIC.has(theme.music), "music for %s" % theme.name)
	for id in EnemyDB.BOSS_INFO:
		_check(Boss.LOOKS.has(id), "boss look %s" % id)
		for anim in ["idle", "move"]:
			_check(ResourceLoader.exists(Boss.LOOKS[id][anim][0]), "boss sheet %s %s" % [id, anim])
		_check(ResourceLoader.exists(EnemyDB.BOSS_INFO[id].face), "boss face %s" % id)
	print("enemies: %d  bosses: %d" % [EnemyDB.ENEMIES.size(), EnemyDB.BOSS_INFO.size()])


func _test_synergies() -> void:
	for id in SynergyDB.SYNERGIES:
		var def: Dictionary = SynergyDB.SYNERGIES[id]
		for need in def.needs:
			_check(ItemDB.ITEMS.has(need) or GunDB.GUNS.has(need) or TrinketDB.TRINKETS.has(need), "synergy %s needs unknown %s" % [id, need])
		if def.has("gun"):
			_check(GunDB.GUNS.has(def.gun), "synergy gun %s" % id)
	print("synergies: %d" % SynergyDB.SYNERGIES.size())
	_check(SynergyDB.SYNERGIES.size() >= 10, "at least 10 synergies")
	var state := PlayerState.create(&"ninja", 0, -1)
	var unlocked := []
	state.synergy_unlocked.connect(func(id: StringName) -> void: unlocked.append(id))
	state.add_item(&"fire_scroll")
	state.add_item(&"dynamite_rounds")
	_check(unlocked.has(&"napalm"), "napalm unlocks from items")
	state.add_gun(&"boomstick")
	state.add_item(&"kunai_belt")
	_check(state.synergies.has(&"buckshot_storm"), "gun synergy unlocks")
	_check(int(state.gun_data(&"boomstick").count) == 9, "buckshot storm adds pellets")


func _test_layouts() -> void:
	var all: Array = RoomLayouts.COMBAT + RoomLayouts.BOSS
	for i in all.size():
		var layout: Array = all[i]
		_check(layout.size() == RoomLayouts.ROWS, "layout %d rows" % i)
		for row in layout:
			_check(String(row).length() == RoomLayouts.COLS, "layout %d row width" % i)
		for flips in [[false, false], [true, false], [false, true], [true, true]]:
			var built := RoomLayouts.build(layout, flips[0], flips[1])
			_check(_connected(built), "layout %d (flip %s) keeps doors connected" % [i, flips])
	print("layouts: %d combat, %d boss" % [RoomLayouts.COMBAT.size(), RoomLayouts.BOSS.size()])


## Flood fill from the top door: every other door approach must be
## reachable (rocks count as passable since bombs clear them).
func _connected(rows: Array[String]) -> bool:
	var start := Vector2i(9, 0)
	var seen := { start: true }
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for o in Geo.OFFSETS:
			var n: Vector2i = c + o
			if n.x < 0 or n.y < 0 or n.x >= RoomLayouts.COLS or n.y >= RoomLayouts.ROWS or seen.has(n):
				continue
			var ch := rows[n.y][n.x]
			if ch == "B" or ch == "P":
				continue
			seen[n] = true
			queue.append(n)
	for door in [Vector2i(9, 10), Vector2i(0, 5), Vector2i(18, 5)]:
		if not seen.has(door):
			return false
	return true


func _test_floors() -> void:
	var special_count := {}
	for floor_number in range(1, FloorThemes.FLOOR_COUNT + 1):
		var sizes := []
		for seed_value in 200:
			var map := FloorMap.generate(seed_value * 7919 + floor_number, floor_number)
			var types := {}
			for cell in map.rooms:
				types[map.rooms[cell].type] = types.get(map.rooms[cell].type, 0) + 1
			var tag := "floor %d seed %d" % [floor_number, seed_value]
			_check(types.get("start", 0) == 1, tag + ": one start")
			_check(types.get("boss", 0) == 1, tag + ": one boss")
			_check(types.get("treasure", 0) == 1, tag + ": treasure")
			_check(types.get("shop", 0) == 1, tag + ": shop")
			_check(types.get("secret", 0) == 1, tag + ": secret")
			_check(types.get("normal", 0) >= 3, tag + ": combat rooms")
			for kind in ["challenge", "curse", "sacrifice"]:
				_check(types.get(kind, 0) <= 1, tag + ": at most one " + kind)
				special_count[kind] = special_count.get(kind, 0) + types.get(kind, 0)
			_check(_reachable(map, map.boss_cell), tag + ": boss reachable")
			var again := FloorMap.generate(seed_value * 7919 + floor_number, floor_number)
			_check(again.rooms.keys() == map.rooms.keys() and again.boss_cell == map.boss_cell, tag + " deterministic")
			sizes.append(map.rooms.size())
		sizes.sort()
		print("floor %d: rooms %d..%d" % [floor_number, sizes[0], sizes[-1]])
	print("special rooms over 1400 floors: ", special_count)
	for kind in ["challenge", "curse", "sacrifice"]:
		_check(special_count.get(kind, 0) > 100, "%s rooms appear" % kind)


func _reachable(map: FloorMap, goal: Vector2i) -> bool:
	var seen := { FloorMap.START: true }
	var queue: Array[Vector2i] = [FloorMap.START]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == goal:
			return true
		for dir in 4:
			var door := map.door_between(c, dir)
			if door == null or door.hidden:
				continue
			var n: Vector2i = c + Geo.OFFSETS[dir]
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return false


func _test_stats() -> void:
	var mods := [[Stats.Stat.DAMAGE, Stats.Mode.FLAT, 0.5], [Stats.Stat.DAMAGE, Stats.Mode.PCT, 0.2], [Stats.Stat.DAMAGE, Stats.Mode.PCT, 0.3]]
	_check(is_equal_approx(Stats.compute(Stats.Stat.DAMAGE, mods), 2.25), "stacking rule (1+0.5)*(1+0.5)")
	_check(Stats.compute(Stats.Stat.FIRE_RATE, [[Stats.Stat.FIRE_RATE, Stats.Mode.PCT, -5.0]]) >= 0.3, "floor clamps")
	var state := PlayerState.create(&"samurai", 0, -1)
	_check(state.max_hp == 8 and state.armor == 1, "samurai hearts/armor")
	_check(state.take_hit(1) == "armor" and state.hp == 8, "armor absorbs first hit")
	state.take_hit(1)
	_check(state.hp == 7, "half heart damage")
	state.add_item(&"onigiri")
	_check(state.max_hp == 10, "HP up item")


func _test_save_roundtrip() -> void:
	var state := PlayerState.create(&"hunter", 0, -1)
	state.add_item(&"ruby")
	state.add_item(&"pan_flute")
	state.add_gun(&"zapper")
	state.coins = 17
	var copy := PlayerState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(copy.items == state.items, "save items")
	_check(copy.active == &"pan_flute", "save active")
	_check(copy.guns.size() == 2 and copy.guns[1].id == &"zapper", "save guns")
	_check(copy.coins == 17 and copy.keys == 1, "save pickups")
	_check(is_equal_approx(copy.stat(Stats.Stat.DAMAGE), state.stat(Stats.Stat.DAMAGE)), "save stats")


func _test_descent() -> void:
	_check(DescentDB.LEVELS.size() == DescentDB.MAX + 1, "a description per Descent level")
	Run.descent = 6
	Run.start_new([&"samurai"], 99)
	_check(Run.players[0].max_hp == int(CharacterDB.get_character(&"samurai").hearts) * 2 - 2, "Descent 6 starts with a heart less")
	Run.descent = 8
	for floor_number in range(1, FloorThemes.FLOOR_COUNT + 1):
		Run.floor_number = floor_number
		_check(Run.omen() in ["darkness", "unknown", "blood_moon"], "Descent 8 curses floor %d" % floor_number)
	Run.descent = 0
	Run.start_new([&"samurai"], 99)
	_check(Run.players[0].max_hp == int(CharacterDB.get_character(&"samurai").hearts) * 2, "Normal keeps every heart")


func _test_daily_and_history() -> void:
	Run.start_daily()
	var seed_a := Run.run_seed
	var hero_a := Run.players[0].character
	_check(Run.daily, "daily run is flagged")
	Run.start_daily()
	_check(Run.run_seed == seed_a and Run.players[0].character == hero_a, "daily seed and hero are fixed for the day")
	_check(hero_a in CharacterDB.ORDER.slice(0, 4), "daily hero is a starting hero")
	var before := Profile.history.size()
	Run.floor_number = 3
	Run.end_run("dead")
	_check(Profile.history.size() == before + 1, "a finished run joins the history")
	_check(int(Profile.history[0].floor) == 3 and Profile.history[0].daily, "history keeps floor and daily flag")
	_check(Profile.daily_best(Run.daily_date()) == Run.score(), "daily best is recorded")
	Run.start_new([&"ninja"], 5)
	_check(not Run.daily, "a normal run is not daily")


func _test_room_codes() -> void:
	var code := Net.encode("203.0.113.45", 7777)
	_check(code.length() == 11 and code[5] == "-", "room code looks like XXXXX-XXXXX (%s)" % code)
	_check(Net.decode(code) == ["203.0.113.45", 7777], "room code decodes back")
	_check(Net.decode(code.to_lower().replace("-", " ")) == ["203.0.113.45", 7777], "codes forgive case and spaces")
	_check(Net.decode(Net.encode("10.0.0.1", 7777).replace("1", "I")) == ["10.0.0.1", 7777], "codes forgive I for 1")
	_check(Net.decode("192.168.1.20") == ["192.168.1.20", Net.DEFAULT_PORT], "a plain IP still works")
	_check(Net.decode("192.168.1.20:7801") == ["192.168.1.20", 7801], "ip:port still works")
	_check(Net.decode("HELLO") == [], "nonsense is rejected")
