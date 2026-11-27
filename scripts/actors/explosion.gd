class_name Explosion
extends RefCounted
## Instant blast: damages enemies (and players for bombs), breaks rocks and
## crates, and blows open secret walls (rooms listen via on_explosion).


static func blast(at: Vector2, radius: float, damage: float, source: Node2D, hurts_players: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if source and source.has_method(&"stat"):
		radius *= float(source.call(&"stat", Stats.Stat.EXPLOSION_SIZE))
	Fx.explosion(at, radius)
	Sound.play(&"explosion", at)
	Events.screen_shake.emit(clampf(radius / 60.0, 0.25, 0.7))
	Events.hit_stop(0.035)
	for node in tree.get_nodes_in_group(&"enemies"):
		var enemy := node as Node2D
		var d := enemy.global_position.distance_to(at)
		if d <= radius + float(enemy.call(&"hit_radius")) and enemy.call(&"can_be_hit"):
			var push := (enemy.global_position - at).normalized() * 160.0
			enemy.call(&"take_damage", damage, push, false, source)
			Events.enemy_hit.emit(enemy, false)
	if hurts_players:
		for node in tree.get_nodes_in_group(&"players"):
			var player := node as Node2D
			if player.global_position.distance_to(at) <= radius + 4.0:
				player.call(&"hurt", 2 if radius > 30.0 else 1, at)
	for node in tree.get_nodes_in_group(&"breakable"):
		var obstacle := node as Node2D
		if obstacle.global_position.distance_to(at) <= radius + 8.0:
			obstacle.call(&"shatter")
	tree.call_group(&"rooms", &"on_explosion", at, radius)
