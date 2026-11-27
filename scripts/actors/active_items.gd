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
