class_name ChainLightning
extends Line2D
## Lightning that hops from a struck enemy to the nearest others.

const HOP_RANGE := 90.0


static func strike(origin: Node2D, damage: float, hops: int, already: Dictionary, source: Node2D) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var visited := already.duplicate()
	visited[origin] = true
	var from := origin.global_position + Vector2(0, -4)
	var points: Array[Vector2] = [from]
	for i in hops:
		var best: Node2D = null
		var best_d := HOP_RANGE
		for node in tree.get_nodes_in_group(&"enemies"):
			var enemy := node as Node2D
			if visited.has(enemy) or not enemy.call(&"can_be_hit"):
				continue
			var d := from.distance_to(enemy.global_position)
			if d < best_d:
				best_d = d
				best = enemy
		if best == null:
			break
		visited[best] = true
		from = best.global_position + Vector2(0, -4)
		points.append(from)
		best.call(&"take_damage", damage, Vector2.ZERO, false, source)
	if points.size() < 2:
		return
	Sound.play(&"chain", points[0])
	var bolt := ChainLightning.new()
	bolt.width = 1.0
	bolt.default_color = Fx.GLOW_COOL
	bolt.material = Fx.unshaded()
	bolt.z_index = 8
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		for s in 4:
			var t := float(s) / 4.0
			var jitter := Vector2(randf_range(-3, 3), randf_range(-3, 3)) if s > 0 else Vector2.ZERO
			bolt.add_point(a.lerp(b, t) + jitter)
	bolt.add_point(points[-1])
	Fx.layer().add_child(bolt)
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "modulate:a", 0.0, 0.18)
	tween.tween_callback(bolt.queue_free)
