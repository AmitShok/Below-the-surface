class_name ActiveItems
extends RefCounted
## Effects of Q-key active items. Each acts on the user's current room.
## Anything that changes the shared world (enemy bullets, enemies, item
## stands) runs on the host: clients send a request, see the local flash.


static func use(effect: String, player: Node2D) -> void:
	var cell: Vector2i = player.get(&"cell")
	match effect:
		"blank":
			Sound.play(&"blank", player.global_position)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 160.0)
			Events.screen_shake.emit(0.4)
			EnemyBullet.clear_all()
		"lullaby":
			Sound.play(&"secret", player.global_position)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 120.0, Color(1.6, 1.4, 2.2))
		"reroll", "reroll_pickups":
			Sound.play(&"chest_open", player.global_position)
		"dig":
			Sound.play(&"rock_break", player.global_position)
			Fx.dust(player.global_position)
			Fx.dust(player.global_position + Vector2(6, 0))
		"smash":
			Sound.play(&"explosion", player.global_position, 0.8)
			Events.screen_shake.emit(0.5)
		"soul_jar":
			var healed := (player.get(&"state") as PlayerState).heal(2)
			Sound.play(&"heart" if healed > 0 else &"empty_click", player.global_position)
			Fx.light_flash(player.global_position + Vector2(0, -6), 0.6, Color(0.6, 1.2, 1.6), 0.4)
		"holy_water":
			Sound.play(&"blank", player.global_position, 1.3)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 80.0, Color(0.9, 1.4, 2.0))
		"sickle":
			Sound.play(&"charge", player.global_position, 0.7)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 56.0, Color(1.6, 0.4, 0.4))
			Events.screen_shake.emit(0.3)
		"bone_die":
			_reroll_own_items(player)
		"gun_die":
			if not _reroll_held_gun(player):
				return
		"blood_rite":
			var state: PlayerState = player.get(&"state")
			if state.hp > 1:
				state.hp -= 1
				state.changed.emit()
				Sound.play(&"player_hurt", player.global_position)
			Blood.burst(player.global_position, Vector2.ZERO, player.call(&"room_node"), true)
			Events.screen_flash.emit(0.4)
			Events.screen_shake.emit(0.6)
		"fear_all":
			Sound.play(&"charge", player.global_position, 0.45)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 150.0, Color(1.2, 0.5, 1.8))
			Events.screen_shake.emit(0.35)
		"bleed_all":
			Sound.play(&"rock_break", player.global_position, 0.6)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 140.0, Color(2.0, 0.3, 0.3))
			Events.screen_flash.emit(0.25)
		"plague":
			Sound.play(&"shot_bubble", player.global_position, 0.45)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 110.0, Color(0.9, 2.0, 0.5))
		"cluster_bomb":
			_cluster_bombs(player)
		"reflect":
			Sound.play(&"blank", player.global_position, 1.6)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 170.0, Color(1.6, 1.9, 2.4))
		"time_stop":
			EnemyBullet.frozen_until = Time.get_ticks_msec() + int(TIME_STOP * 1000.0)
			Sound.play(&"secret", player.global_position, 0.6)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 220.0, Color(2.2, 2.0, 1.2))
			Events.screen_flash.emit(0.3)
	Net.request(&"rq_active", [effect, cell, player.global_position])
	Events.toast.emit(ItemDB.get_item(player.get(&"state").active).name.to_upper() + "!")


## Host side of an active item (any player's).
static func apply_world(effect: String, room: Node2D, origin: Vector2) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	match effect:
		"blank":
			EnemyBullet.clear_all()
			Net.broadcast(&"net_clear_bullets", [])
			for node in tree.get_nodes_in_group(&"enemies"):
				var enemy := node as Node2D
				var away := enemy.global_position - origin
				if away.length() < 120.0 and enemy.has_method(&"apply_remote_damage"):
					enemy.call(&"apply_remote_damage", 6.0, away.normalized() * 260.0)
		"lullaby":
			for node in tree.get_nodes_in_group(&"enemies"):
				if room == null or node.get(&"room") == room:
					node.call(&"stun", 3.5)
		"reroll":
			if room:
				room.call(&"reroll_items", null)
		"reroll_pickups":
			if room:
				room.call(&"reroll_pickups", null)
		"dig":
			if room:
				var loot: String = ["coin", "coin", "coin5", "bomb", "key", "heart_half", "ammo"].pick_random()
				# Dug up a little way off, so you see it come out of the ground.
				var spot := origin + Vector2(randf_range(-10, 10), 20)
				if randf() < 0.06:
					room.call(&"spawn_reward_pedestal", "trinket", spot)
				else:
					room.call(&"drop_pickup", loot, spot)
		"smash":
			if room:
				for child in room.get_children():
					if child is Obstacle:
						(child as Obstacle).shatter()
		"holy_water":
			for node in tree.get_nodes_in_group(&"enemies"):
				var enemy := node as Node2D
				if enemy.global_position.distance_to(origin) < 80.0:
					enemy.call(&"chill", 3.0)
					if enemy.has_method(&"apply_remote_damage"):
						enemy.call(&"apply_remote_damage", 8.0 + 3.0 * Run.floor_number, Vector2.ZERO)
		"sickle":
			for node in tree.get_nodes_in_group(&"enemies"):
				var enemy := node as Node2D
				var away := enemy.global_position - origin
				if away.length() < 56.0 and enemy.has_method(&"apply_remote_damage"):
					enemy.call(&"apply_remote_damage", 18.0 + 7.0 * Run.floor_number, away.normalized() * 220.0)
					Blood.spray(enemy.global_position + Vector2(0, -8), away, 6, room)
		"blood_rite":
			for node in tree.get_nodes_in_group(&"enemies"):
				if (room == null or node.get(&"room") == room) and node.has_method(&"apply_remote_damage"):
					node.call(&"apply_remote_damage", 20.0 + 9.0 * Run.floor_number, Vector2.ZERO)
					Blood.spray((node as Node2D).global_position + Vector2(0, -8), Vector2.ZERO, 5, room, PI)
		"fear_all":
			for node in _room_enemies(room):
				node.call(&"terrify", 4.0)
		"bleed_all":
			for node in _room_enemies(room):
				if node.has_method(&"add_dot"):
					node.call(&"add_dot", "bleed", 8.0 + 3.0 * Run.floor_number)
					Blood.spray((node as Node2D).global_position + Vector2(0, -8), Vector2.ZERO, 6, room, PI)
		"plague":
			for node in _room_enemies(room):
				if (node as Node2D).global_position.distance_to(origin) < 110.0 and node.has_method(&"add_dot"):
					node.call(&"add_dot", "poison", 7.0 + 2.5 * Run.floor_number)
		"reflect":
			_reflect_bullets(origin)
		"time_stop":
			EnemyBullet.frozen_until = Time.get_ticks_msec() + int(TIME_STOP * 1000.0)
			for node in _room_enemies(room):
				node.call(&"stun", TIME_STOP)


const TIME_STOP := 3.0


## Living monsters in `room` (or every monster when room is null).
static func _room_enemies(room: Node2D) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var out := []
	for node in tree.get_nodes_in_group(&"enemies"):
		if room == null or node.get(&"room") == room:
			out.append(node)
	return out


## Grenade Belt: a ring of bombs round you that go off one after another.
## They're your own blasts, so Cluster, explosion size etc. all apply.
static func _cluster_bombs(player: Node2D) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var center := player.global_position + Vector2(0, -4)
	var damage := 18.0 + 6.0 * Run.floor_number
	Sound.play(&"charge", center, 1.4)
	for i in 6:
		var spot := center + Vector2.from_angle(TAU * i / 6.0) * 44.0
		tree.create_timer(0.25 + 0.08 * i, false).timeout.connect(func() -> void:
			if is_instance_valid(player):
				Explosion.blast(spot, 26.0, damage, player, false))


## Mirror Shard (host): every enemy bullet near you turns round and hunts
## the monsters that fired it.
static func _reflect_bullets(origin: Vector2) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var parent := tree.get_first_node_in_group(&"bullet_layer")
	var cell := Geo.cell_at(origin)
	for node in tree.get_nodes_in_group(&"enemy_bullets"):
		var bullet := node as EnemyBullet
		if Geo.cell_at(bullet.global_position) != cell:
			continue
		if parent:
			var shot := Projectile.new()
			shot.damage = 6.0 + 2.0 * Run.floor_number
			shot.bullet_style = "shard"
			shot.homing = 2.5
			shot.range_left = 320.0
			shot.is_split = true
			shot.velocity = -bullet.velocity.normalized() * maxf(200.0, bullet.velocity.length() * 1.4)
			parent.add_child.call_deferred(shot)
			shot.set_deferred(&"global_position", bullet.global_position)
		bullet.pop()
	Net.broadcast(&"net_clear_bullets", [])


## Gunsmith's Die: the gun in your hands becomes a random gun you don't
## already carry, with a full magazine and reserve. Your starter can't be
## rerolled (it's your infinite-ammo fallback): the charge is given back.
static func _reroll_held_gun(player: Node2D) -> bool:
	var state: PlayerState = player.get(&"state")
	if state.gun_index == 0 or state.guns.size() <= state.gun_index:
		state.active_charge = int(ItemDB.get_item(state.active).active.charge)
		state.changed.emit()
		Sound.play(&"empty_click", player.global_position)
		Events.toast.emit("SWAP OFF YOUR STARTER GUN FIRST")
		return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var exclude: Array = Run.locked.duplicate()
	for gun in state.guns:
		exclude.append(gun.id)
	var id := GunDB.roll(rng, Run.floor_number, state.stat(Stats.Stat.LUCK), exclude, state.stat(Stats.Stat.RARITY))
	if id.is_empty():
		return true
	var def := GunDB.get_gun(id)
	state.guns[state.gun_index] = { "id": id, "ammo": int(def.ammo), "mag": int(def.mag) }
	state.refresh_after_reroll()
	Profile.discover(id)
	Sound.play(&"synergy", player.global_position)
	Fx.poof(player.global_position + Vector2(0, -10))
	return true


## Bone Die: every passive item you carry becomes a random one of the same
## pool (your own state; it syncs to partners like any pickup).
static func _reroll_own_items(player: Node2D) -> void:
	var state: PlayerState = player.get(&"state")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Passives only: never roll an active, a locked item or one you hold.
	var exclude: Array = Run.locked.duplicate()
	for id in ItemDB.ITEMS:
		if ItemDB.ITEMS[id].has("active"):
			exclude.append(id)
	var fresh: Array[StringName] = []
	for id in state.items:
		var pick := ItemDB.roll(rng, "treasure", Run.floor_number, state.stat(Stats.Stat.LUCK), exclude + fresh)
		fresh.append(pick)
	state.items = fresh
	state.refresh_after_reroll()
	Sound.play(&"synergy", player.global_position)
	Fx.flash_ring(player.global_position + Vector2(0, -6), 50.0, Color(1.8, 1.6, 1.2))
	for id in fresh:
		Profile.discover(id)
