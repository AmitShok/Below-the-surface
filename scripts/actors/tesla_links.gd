class_name TeslaLinks
extends Node2D
## Tesla Link - our Technology Zero (Binding of Isaac):
## - every bullet makes ONE arc when fired, to the previous bullet still in
##   flight (Projectile._link_up); later bullets can link to it, but a
##   broken link (target gone, or the bullet bounced) is never re-made,
## - familiar shots join the chain (they're the player's bullets too),
## - the arc deals 30% of the bullet's damage, 15 times a second, to every
##   enemy touching it (Repentance numbers; Faraday Cage doubles it),
## - no length limit - arcs stretch as the bullets spread apart.
## Look: thin white-hot core with a cyan halo, re-jagged every frame so it
## buzzes, tiny sparks spitting off it, and a crackle while arcs exist.
## Remote players' arcs are drawn too; only the owner's machine deals damage.

const TICKS_PER_SECOND := 15.0
const DAMAGE_FRACTION := 0.3
const HALO := Color(0.35, 0.8, 1.4, 0.45)
const CORE := Color(1.6, 1.9, 2.2)

var player: Node2D
var _tick := 0.0
var _links: Array = []   # [from_bullet, to_bullet]
var _crackle := 0.0


func _ready() -> void:
	z_index = 7
	material = Fx.unshaded()
	top_level = true


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	_links.clear()
	for node in get_tree().get_nodes_in_group(&"player_bullets"):
		var bullet := node as Projectile
		if bullet.shooter != player:
			continue
		var target := bullet.link_target
		if target != null and is_instance_valid(target) and not target._spent:
			_links.append([bullet, target])
		else:
			bullet.link_target = null
	queue_redraw()
	if _links.is_empty():
		return
	_crackle -= delta
	if _crackle <= 0.0:
		_crackle = randf_range(0.08, 0.16)
		Sound.play(&"burn", _links[0][0].global_position, randf_range(2.2, 3.0))
	if not player.get(&"is_local"):
		return
	_tick -= delta
	while _tick <= 0.0:
		_tick += 1.0 / TICKS_PER_SECOND
		_zap()


## One damage tick: each enemy touching any arc takes 30% of that arc's
## bullet damage (scaled by the Links stat), once per arc.
func _zap() -> void:
	var level := float(player.call(&"stat", Stats.Stat.LINKS))
	for link in _links:
		var a: Vector2 = link[0].global_position
		var b: Vector2 = link[1].global_position
		var damage: float = link[0].damage * DAMAGE_FRACTION * level
		for node in get_tree().get_nodes_in_group(&"enemies"):
			var enemy := node as Node2D
			if not enemy.call(&"can_be_hit"):
				continue
			var p := enemy.global_position + Vector2(0, -4)
			var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_to(closest) <= float(enemy.call(&"hit_radius")):
				enemy.call(&"take_damage", damage, Vector2.ZERO, false, player)
				if randf() < 0.35:
					Fx.spark(closest, Fx.GLOW_COOL)


func _draw() -> void:
	for link in _links:
		var a: Vector2 = link[0].global_position
		var b: Vector2 = link[1].global_position
		var points := _jag(a, b)
		draw_polyline(points, HALO, 2.5)
		draw_polyline(points, CORE, 1.0)
		# Sparks spitting off the arc.
		if randf() < 0.25:
			var p := a.lerp(b, randf())
			draw_rect(Rect2(p + Vector2(randf_range(-3, 3), randf_range(-3, 3)), Vector2.ONE), CORE)


func _jag(a: Vector2, b: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var length := a.distance_to(b)
	var segments := clampi(int(length / 6.0), 1, 30)
	var normal := (b - a).orthogonal().normalized() if length > 0.01 else Vector2.ZERO
	for s in segments + 1:
		var t := float(s) / segments
		var jitter := 0.0 if s == 0 or s == segments else randf_range(-1.8, 1.8)
		points.append(a.lerp(b, t) + normal * jitter)
	return points
