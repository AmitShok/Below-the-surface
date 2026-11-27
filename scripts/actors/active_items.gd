class_name ActiveItems
extends RefCounted
## Effects of Q-key active items. Each acts on the user's current room.


static func use(effect: String, player: Node2D) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var game := tree.get_first_node_in_group(&"game")
	var room: Node2D = game.call(&"room_node", player.get(&"cell")) if game else null
	match effect:
		"blank":
			Sound.play(&"blank", player.global_position)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 160.0)
			Events.screen_shake.emit(0.4)
			EnemyBullet.clear_all()
			for node in tree.get_nodes_in_group(&"enemies"):
				var enemy := node as Node2D
				var away := enemy.global_position - player.global_position
				if away.length() < 120.0:
					enemy.call(&"take_damage", 6.0, away.normalized() * 260.0, false, player)
		"lullaby":
			Sound.play(&"secret", player.global_position)
			for node in tree.get_nodes_in_group(&"enemies"):
				if room == null or node.get(&"room") == room:
					node.call(&"stun", 3.5)
			Fx.flash_ring(player.global_position + Vector2(0, -6), 120.0, Color(1.6, 1.4, 2.2))
		"reroll":
			if room:
				room.call(&"reroll_items", player)
			Sound.play(&"chest_open", player.global_position)
		"reroll_pickups":
			if room:
				room.call(&"reroll_pickups", player)
			Sound.play(&"chest_open", player.global_position)
	Events.toast.emit(ItemDB.get_item(player.get(&"state").active).name.to_upper() + "!")
