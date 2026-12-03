extends Node
## Combo mechanics test (headless):
##   godot --headless --path . res://tests/combo_test.tscn
## The Arsenal drop: gun perks, trinket synergies, poison / bleed / fear /
## execute, on-kill souls and corpse blasts, boomerang shots, Glass Cannon,
## and the Broken Watch / Mirror Shard actives.

var _fails := 0
var _room: Node2D
var _player: Player


func _check(ok: bool, what: String) -> void:
	print("[combo] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Run.start_new([{ "character": "ninja", "device": -1 }], 777)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	_player = (game.get(&"players") as Array)[0]
	_player.controllable = false
	_player.set(&"_iframes", 99999.0)
	_room = game.call(&"room_node", FloorMap.START)
	var state := _player.state

	# --- Every new gun is wired up -------------------------------------------
	var arsenal := [&"plague_spitter", &"snake_eye", &"blunderbuss", &"harpoon", &"saw_launcher", &"mitosis",
		&"hand_cannon", &"twin_fang", &"gravedigger", &"soul_reaver", &"dread_lantern", &"bee_hive",
		&"leech_rifle", &"headsman", &"starfall"]
	var wired := true
	for id in arsenal:
		var d := GunDB.get_gun(id)
		wired = wired and not d.is_empty() and GunDB.icon(id) != null and GunDB.BULLETS.has(d.bullet) and ReloadAnim.STYLES.has(id)
	_check(wired, "all 15 new guns have data, art, a bullet look and a reload style")

	# --- Gun perks: the held gun's keys add to the player's stats -------------
	state.add_gun(&"harpoon")
	_check(Perks.value(_player, Stats.Stat.BOOMERANG) >= 1.0, "holding the Harpoon gives boomerang shots")
	_check(Perks.value(_player, Stats.Stat.BLEED) >= 0.5, "holding the Harpoon gives bleed")

	# --- Trinkets count toward synergies --------------------------------------
	state.add_item(&"ghost_egg")
	state.set_trinket(&"skull_ring")
	_check(state.synergies.has(&"soul_harvest"), "Ghost Egg + Skull Ring trinket = Soul Harvest")
	_check(state.stat_int(Stats.Stat.SOUL_SHOTS) >= 4, "souls stack: item + trinket + synergy (%d)" % state.stat_int(Stats.Stat.SOUL_SHOTS))

	# --- Glass Cannon, then Glass Jaw ------------------------------------------
	state.add_item(&"glass_cannon")
	_check(state.stat_int(Stats.Stat.FRAGILE) == 1, "Glass Cannon makes you fragile")
	state.add_item(&"iron_jacket")
	_check(state.synergies.has(&"glass_jaw") and state.stat_int(Stats.Stat.FRAGILE) == 0, "Iron Jacket + Glass Cannon = Glass Jaw, fragile gone")

	# --- Poison ticks -----------------------------------------------------------
	var far := _room.global_position + Geo.tile_center(14, 7) + Vector2(0, 6)
	_player.call(&"place_at", _room.global_position + Geo.tile_center(2, 2) + Vector2(0, 6))
	var toad := _spawn(far)
	toad.call(&"add_dot", "poison", 20.0)
	await _frames(70)
	_check(is_instance_valid(toad) and float(toad.get(&"hp")) < 9990.0, "poison eats away at a monster (%.0f dmg)" % (10000.0 - float(toad.get(&"hp"))))

	# --- Fear -------------------------------------------------------------------
	if is_instance_valid(toad):
		toad.call(&"terrify", 1.0)
		_check(float(toad.get(&"_fear_left")) > 0.5, "fear grips a monster")

	# --- Execute ----------------------------------------------------------------
	if is_instance_valid(toad):
		toad.set(&"hp", float(toad.get(&"max_hp")) * 0.05)
		toad.call(&"try_execute", 0.12, _player)
		await _frames(2)
		_check(not is_instance_valid(toad) or bool(toad.get(&"_dead")), "a monster on its last legs is executed")

	# --- On kill: souls fly out --------------------------------------------------
	await _frames(5)
	var before := _count_style("soul")
	var victim := _spawn(far)
	victim.set(&"hp", 1.0)
	victim.call(&"take_damage", 50.0, Vector2.ZERO, false, _player)
	await _frames(3)
	_check(_count_style("soul") >= before + 4, "a kill lets out hungry souls (%d)" % (_count_style("soul") - before))

	# --- Boomerang shots fly home -------------------------------------------------
	var shot := Projectile.new()
	shot.shooter = _player
	shot.damage = 1.0
	shot.boomerang = 1
	shot.range_left = 40.0
	shot.velocity = Vector2.RIGHT * 200.0
	get_tree().get_first_node_in_group(&"bullet_layer").add_child(shot)
	shot.global_position = _player.global_position + Vector2(0, -6)
	var came_back := false
	for i in 60:
		await get_tree().physics_frame
		if not is_instance_valid(shot):
			came_back = true
			break
		came_back = came_back or shot.velocity.x < 0.0
	_check(came_back, "a boomerang shot turns round and flies home")

	# --- Broken Watch: bullets hang in the air ------------------------------------
	EnemyBullet.frozen_until = 0
	var bullet := EnemyBullet.fire(_room.global_position + Geo.tile_center(9, 3), 0.0, 100.0)
	ActiveItems.apply_world("time_stop", _room, _player.global_position)
	var start := bullet.global_position
	await _frames(20)
	_check(is_instance_valid(bullet) and bullet.global_position == start, "Broken Watch freezes enemy bullets")
	EnemyBullet.frozen_until = 0
	await _frames(5)
	_check(is_instance_valid(bullet) and bullet.global_position != start, "they fly on when time starts again")

	# --- Mirror Shard: enemy bullets turn on their makers ------------------------
	var shards := _count_style("shard")
	ActiveItems.apply_world("reflect", _room, _player.global_position)
	await _frames(3)
	_check(get_tree().get_nodes_in_group(&"enemy_bullets").is_empty(), "Mirror Shard takes every enemy bullet")
	_check(_count_style("shard") > shards, "and fires them back as your own shots")

	print("COMBO RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


func _spawn(at: Vector2) -> Node2D:
	var enemy: Node2D = _room.call(&"spawn_enemy", &"spider", at)
	enemy.set(&"max_hp", 10000.0)
	enemy.set(&"hp", 10000.0)
	enemy.call(&"stun", 30.0)
	return enemy


func _count_style(style: String) -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group(&"player_bullets"):
		if (node as Projectile).bullet_style == style:
			n += 1
	return n


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
