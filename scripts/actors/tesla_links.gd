class_name TeslaLinks
extends Node2D
## Tesla Link (Isaac's Technology Zero): each of a player's bullets in
## flight is joined to the next one by a crackling arc of lightning. Arcs
## zap any enemy they cross. Remote players' links are drawn too, but only
## the owning machine deals the damage.

const MAX_GAP := 72.0
const TICK := 0.12
const BASE_DAMAGE := 2.5

var player: Node2D
var _tick := 0.0
var _jitter := 0.0
var _links: Array = []   # [from, to]
var _shapes: Array = []  # jagged points per link


func _ready() -> void:
	z_index = 7
	material = Fx.unshaded()
	top_level = true


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	var level := float(player.call(&"stat", Stats.Stat.LINKS))
	if level <= 0.0:
		_links.clear()
		queue_redraw()
		return
	# This player's live bullets, oldest first.
	var bullets: Array = []
	for node in get_tree().get_nodes_in_group(&"player_bullets"):
		if node.get(&"shooter") == player:
			bullets.append(node)
	bullets.sort_custom(func(a: Node, b: Node) -> bool: return a.get_instance_id() < b.get_instance_id())
	_links.clear()
	for i in range(1, bullets.size()):
		var a: Vector2 = bullets[i - 1].global_position
		var b: Vector2 = bullets[i].global_position
		if a.distance_to(b) <= MAX_GAP:
			_links.append([a, b])
	_jitter -= delta
	if _jitter <= 0.0:
		_jitter = 0.05
		_shapes.clear()
		for link in _links:
			_shapes.append(_jag(link[0], link[1]))
		if not _links.is_empty() and randf() < 0.3:
			Sound.play(&"burn", _links[0][0], 2.5)
	queue_redraw()
	if not player.get(&"is_local"):
		return
	_tick -= delta
	if _tick > 0.0 or _links.is_empty():
		return
	_tick = TICK
	var damage := BASE_DAMAGE * level * float(player.call(&"stat", Stats.Stat.DAMAGE))
	var zapped := {}
	for link in _links:
		for node in get_tree().get_nodes_in_group(&"enemies"):
			var enemy := node as Node2D
			if zapped.has(enemy) or not enemy.call(&"can_be_hit"):
				continue
			var p := enemy.global_position + Vector2(0, -4)
			var closest := Geometry2D.get_closest_point_to_segment(p, link[0], link[1])
			if p.distance_to(closest) <= 7.0:
				zapped[enemy] = true
				enemy.call(&"take_damage", damage, Vector2.ZERO, false, player)
				Fx.spark(closest, Fx.GLOW_COOL)


func _jag(a: Vector2, b: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var segments := clampi(int(a.distance_to(b) / 8.0), 2, 10)
	var normal := (b - a).orthogonal().normalized()
	for s in segments + 1:
		var t := float(s) / segments
		var jitter := 0.0 if s == 0 or s == segments else randf_range(-2.5, 2.5)
		points.append(a.lerp(b, t) + normal * jitter)
	return points


func _draw() -> void:
	if _links.is_empty():
		return
	for i in mini(_links.size(), _shapes.size()):
		var points: PackedVector2Array = _shapes[i]
		# Re-anchor the ends on the live bullets (shapes refresh every 50 ms).
		points[0] = _links[i][0]
		points[points.size() - 1] = _links[i][1]
		draw_polyline(points, ChainLightning.GLOW, 3.0)
		draw_polyline(points, ChainLightning.CORE, 1.0)
