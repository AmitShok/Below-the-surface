class_name ChainLightning
extends Line2D
## Lightning that hops from a struck enemy to the nearest others, plus the
## jagged bolt drawing shared by the Storm Coil and Tesla Link.

const HOP_RANGE := 90.0
const CORE := Color(1.3, 1.7, 2.1)
const GLOW := Color(0.45, 0.9, 1.5, 0.35)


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
		var to := best.global_position + Vector2(0, -4)
		points.append(to)
		bolt(from, to, 0.16)
		from = to
		best.call(&"take_damage", damage, Vector2.ZERO, false, source)
		Fx.spark(to, Fx.GLOW_COOL)
	if points.size() >= 2:
		Sound.play(&"chain", points[0])


## A jagged two-layer bolt (wide soft glow + bright core) that crackles
## for `life` seconds. Jitter scales with length so short arcs stay tight.
static func bolt(from: Vector2, to: Vector2, life := 0.12, width := 1.0) -> void:
	var length := from.distance_to(to)
	var segments := clampi(int(length / 7.0), 2, 24)
	var normal := (to - from).orthogonal().normalized()
	var points := PackedVector2Array()
	for s in segments + 1:
		var t := float(s) / segments
		var jitter := 0.0 if s == 0 or s == segments else randf_range(-1.0, 1.0) * clampf(length * 0.06, 1.5, 5.0)
		points.append(from.lerp(to, t) + normal * jitter)
	for layer in 2:
		var line := ChainLightning.new()
		line.points = points
		line.width = width * (2.5 if layer == 0 else 1.0)
		line.default_color = GLOW if layer == 0 else CORE
		line.material = Fx.unshaded()
		line.z_index = 8
		line.joint_mode = Line2D.LINE_JOINT_SHARP
		Fx.layer().add_child(line)
		var tween := line.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, life)
		tween.tween_callback(line.queue_free)
