class_name Trapdoor
extends Area2D
## The way down. Opens after the boss dies; stepping in takes everyone to
## the next floor (the boss room is entered together, so the party is here).

signal entered(player: Node2D)

const WALLS := preload("res://assets/ninja/tiles/walls.png")

var wall_frame := 0
var _sprite := Sprite2D.new()
var _armed := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	z_index = -6
	var atlas := AtlasTexture.new()
	atlas.atlas = WALLS
	var origin := Vector2((wall_frame % 2) * 80, (wall_frame / 2) * 96)
	atlas.region = Rect2(origin + Vector2(32, 15), Vector2(32, 33))
	_sprite.texture = atlas
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	add_child(shape)
	_sprite.scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_property(_sprite, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _armed = true)
	Sound.play(&"trapdoor", global_position)
	Fx.poof(global_position)


func _physics_process(_delta: float) -> void:
	if not _armed:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group(&"players") and body.call(&"is_alive"):
			_armed = false
			entered.emit(body)
			return
