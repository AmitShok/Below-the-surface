class_name Ping
extends Node2D
## A co-op ping: a bouncing marker in the pinging player's colour with a
## word about what's there ("HOLY GRAIL", "LOOK OUT", "CHEST"...). Lives a
## few seconds; the minimap shows live pings too (group "pings").

const LIFE := 3.5

var color := Color.WHITE
var text := "HERE"
var cell := Vector2i.ZERO
var _age := 0.0
var _label := Label.new()


## Spawns a ping in the world (every machine calls this for its own copy).
static func spawn(at: Vector2, player_color: Color, word: String) -> Ping:
	var tree := Engine.get_main_loop() as SceneTree
	for old in tree.get_nodes_in_group(&"pings"):
		# One ping per colour at a time.
		if (old as Ping).color == player_color:
			old.queue_free()
	var ping := Ping.new()
	ping.color = player_color
	ping.text = word
	ping.cell = Geo.cell_at(at)
	var parent := tree.get_first_node_in_group(&"world")
	(parent if parent else tree.current_scene).add_child(ping)
	ping.global_position = at.round()
	Sound.play(&"ui_open", at, 1.4)
	return ping


func _ready() -> void:
	add_to_group(&"pings")
	z_index = 25
	z_as_relative = false
	_label.text = text
	_label.add_theme_font_size_override(&"font_size", 8)
	_label.add_theme_color_override(&"font_color", color)
	_label.add_theme_color_override(&"font_shadow_color", Hud.INK)
	_label.add_theme_constant_override(&"shadow_offset_x", 1)
	_label.add_theme_constant_override(&"shadow_offset_y", 1)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(120, 10)
	_label.position = Vector2(-60, -34)
	_label.material = Fx.unshaded()
	add_child(_label)
	material = Fx.unshaded()


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	modulate.a = clampf((LIFE - _age) / 0.6, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	# A ring on the floor that ripples out, and a chevron bobbing above.
	var ripple := fmod(_age * 1.4, 1.0)
	draw_arc(Vector2.ZERO, 4.0 + ripple * 10.0, 0.0, TAU, 24, Color(color, 1.0 - ripple), 1.0)
	draw_arc(Vector2.ZERO, 4.0, 0.0, TAU, 16, color, 1.0)
	var bob := -16.0 - absf(sin(_age * 5.0)) * 4.0
	var points := PackedVector2Array([Vector2(-4, bob - 4), Vector2(0, bob), Vector2(4, bob - 4)])
	draw_polyline(points, Hud.INK, 3.0)
	draw_polyline(points, color, 1.0)
