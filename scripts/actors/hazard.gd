class_name Hazard
extends Area2D
## Ground hazards: player caltrops (hurt enemies) and floor spikes (hurt
## players who walk on them; rolling or flying players are safe).

const CALTROP := preload("res://assets/art/pickups/caltrop.png")
const SPIKES := preload("res://assets/ninja/tiles/dungeon.png")

var hurts_players := false
var damage := 6.0
var life := 6.0
var explodes := false
var source: Node2D
var _tick := 0.0


static func caltrop(at: Vector2, player: Node2D, explosive: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hazard := Hazard.new()
	hazard.source = player
	hazard.explodes = explosive
	hazard.damage = 8.0
	var parent := tree.get_first_node_in_group(&"world")
	(parent if parent else tree.current_scene).add_child(hazard)
	hazard.global_position = at
	var sprite := Sprite2D.new()
	sprite.texture = CALTROP
	hazard.add_child(sprite)
	hazard._shape(5.0)


## Spike tile placed by a room layout (permanent).
static func spikes(parent: Node, local: Vector2) -> Hazard:
	var hazard := Hazard.new()
	hazard.hurts_players = true
	hazard.life = INF
	hazard.position = local
	hazard.z_index = -5
	var sprite := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = SPIKES
	atlas.region = Rect2(64, 16, 16, 16)
	sprite.texture = atlas
	hazard.add_child(sprite)
	parent.add_child(hazard)
	hazard._shape(6.0)
	return hazard


func _shape(radius: float) -> void:
	collision_layer = 0
	collision_mask = 2 if hurts_players else 4
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0:
		return
	for body in get_overlapping_bodies():
		if hurts_players:
			if body.is_in_group(&"players") and not body.call(&"is_rolling") and body.call(&"stat", Stats.Stat.FLIGHT) <= 0.0:
				body.call(&"hurt", 1, global_position)
		elif body.has_method(&"take_damage") and body.call(&"can_be_hit"):
			if explodes:
				Explosion.blast(global_position, 22.0, damage * 2.0, source, false)
				queue_free()
				return
			body.call(&"take_damage", damage, Vector2.ZERO, false, source)
			_tick = 0.4
