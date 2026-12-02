class_name AimArrow
extends Node2D
## The gamepad aim indicator, drawn as crisp 1px pixel shapes (no scaled
## sprites) from the "aim" settings. Used by Player and by the live
## preview on the options screen.
##
## It orbits an anchor point - the gun's centre (default, correct for every
## gun since it's computed from the gun sprite), the barrel tip, or the
## player's body - and points along the aim.

const STYLES := ["arrow", "chevron", "triangle", "dot", "line", "laser"]
const STYLE_LABELS := { "arrow": "Arrow", "chevron": "Chevron", "triangle": "Triangle", "dot": "Dot", "line": "Dotted line", "laser": "Laser" }
const ANCHOR_LABELS := { "gun": "Gun (centre)", "muzzle": "Gun barrel tip", "player": "Player" }
const COLOR_MODE_LABELS := { "hero": "Hero colour", "custom": "Custom" }
const OUTLINE := Color(0.05, 0.06, 0.08, 0.85)

## Hero colour (used when aim_color_mode is "hero").
var hero_color := Color.WHITE
## False inside the options preview (placed in its parent's space).
var standalone := true
var _aim := Vector2.RIGHT
var _kick := 0.0
var _time := 0.0


func _ready() -> void:
	top_level = standalone
	z_index = 12
	material = Fx.unshaded()


## Places the arrow: `anchor` in world space, `aim` a direction.
func update_aim(anchor: Vector2, aim: Vector2, firing: bool, delta: float) -> void:
	_time += delta
	if aim.length_squared() > 0.0001:
		_aim = aim.normalized()
	if firing and bool(Settings.value(&"aim_pulse")):
		_kick = 1.0
	_kick = maxf(0.0, _kick - delta * 6.0)
	if standalone:
		global_position = anchor.round()
	else:
		position = anchor
	rotation = _aim.angle()
	queue_redraw()


func _draw() -> void:
	var color := _color()
	var size := float(Settings.value(&"aim_size"))
	var width := float(Settings.value(&"aim_thickness"))
	var dist := float(Settings.value(&"aim_distance")) + _kick * 2.0
	var outline := bool(Settings.value(&"aim_outline"))
	if bool(Settings.value(&"aim_trail")):
		# Dotted guide from the anchor to the head.
		var x := 4.0
		while x < dist - 2.0:
			if outline:
				draw_rect(Rect2(x - 1, -1 - floorf(width * 0.5), 1 + width, 1 + width), OUTLINE)
			draw_rect(Rect2(x, -floorf(width * 0.5), width - 0.0, width), Color(color, color.a * 0.6))
			x += 4.0
	var style := String(Settings.value(&"aim_style"))
	if outline:
		_shape(style, dist, size, width + 2.0, OUTLINE, true)
	_shape(style, dist, size, width, color, false)


func _shape(style: String, dist: float, size: float, width: float, color: Color, is_outline: bool) -> void:
	var head := 3.0 * size
	var tip := Vector2(dist + head, 0)
	match style:
		"arrow":
			draw_line(Vector2(dist - head, 0), tip, color, width)
			draw_line(tip, Vector2(dist + head * 0.2, -head), color, width)
			draw_line(tip, Vector2(dist + head * 0.2, head), color, width)
		"chevron":
			draw_line(tip, Vector2(dist, -head), color, width)
			draw_line(tip, Vector2(dist, head), color, width)
		"triangle":
			var points := PackedVector2Array([tip, Vector2(dist, -head * 0.8), Vector2(dist, head * 0.8)])
			if is_outline:
				points = PackedVector2Array([tip + Vector2(1, 0), Vector2(dist - 1, -head * 0.8 - 1), Vector2(dist - 1, head * 0.8 + 1)])
			draw_colored_polygon(points, color)
		"dot":
			draw_circle(Vector2(dist, 0), size + 0.5 + (width - 1.0) * 0.5 + (1.0 if is_outline else 0.0), color)
		"line":
			var x := 3.0
			while x < dist + head:
				draw_line(Vector2(x, 0), Vector2(minf(x + 2.0, dist + head), 0), color, width)
				x += 4.0
			draw_circle(tip, size * 0.5 + 0.5 + (1.0 if is_outline else 0.0), color)
		"laser":
			# A thin beam that fades out, with a bright point at the head.
			var length := dist * 2.5
			var steps := 12
			for i in steps:
				var a := 1.0 - float(i) / steps
				var x0 := 3.0 + (length - 3.0) * float(i) / steps
				var x1 := 3.0 + (length - 3.0) * float(i + 1) / steps
				draw_line(Vector2(x0, 0), Vector2(x1, 0), Color(color, color.a * a), width)
			draw_circle(Vector2(dist, 0), size * 0.5 + 0.5 + (1.0 if is_outline else 0.0), color)


func _color() -> Color:
	var base: Color = hero_color if String(Settings.value(&"aim_color_mode")) == "hero" else Settings.value(&"aim_color")
	var alpha := float(Settings.value(&"aim_opacity"))
	return Color(base, alpha)
