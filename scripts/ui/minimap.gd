class_name Minimap
extends Control
## Isaac-style minimap: visited rooms solid, seen rooms dim, icons for
## special rooms, a marker per player. Hold M for the big map.

const CELL := Vector2(7, 5)
const GAP := 1.0
const ICON_COLORS := {
	"treasure": Color("ffcb8d"),
	"shop": Color("8feff1"),
	"boss": Color("e0394c"),
	"secret": Color("d3a2c0"),
	"start": Color("b3957f"),
}

var game: Node
var _time := 0.0
var _big := false
## Resting position (set by the HUD layout).
var home := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = (CELL + Vector2(GAP, GAP)) * FloorMap.GRID


func _process(delta: float) -> void:
	_time += delta
	var want_big := Input.is_action_pressed(&"map")
	if want_big != _big:
		_big = want_big
		scale = Vector2.ONE * (2.0 if _big else 1.0)
		var parent_size: Vector2 = (get_parent() as Control).size
		position = (parent_size - size * scale) * 0.5 if _big else home
	if not _big:
		position = home
	queue_redraw()


func _draw() -> void:
	if game == null or game.get(&"map") == null:
		return
	var map: FloorMap = game.get(&"map")
	draw_rect(Rect2(Vector2(-2, -2), size + Vector2(3, 3)), Color(0.05, 0.06, 0.06, 0.55))
	for cell in map.rooms:
		var info: FloorMap.RoomInfo = map.rooms[cell]
		if not info.visited and not info.seen:
			continue
		var rect := Rect2(Vector2(cell) * (CELL + Vector2(GAP, GAP)), CELL)
		var fill := Color("f2eaf1") if info.visited else Color("695953")
		if info.visited and not info.cleared:
			fill = Color("b3957f")
		draw_rect(rect, fill)
		if ICON_COLORS.has(info.type) and info.type != "start":
			var icon := Rect2(rect.position + Vector2(2, 1), Vector2(3, 3))
			draw_rect(icon.grow(1), Color("141b1b"))
			draw_rect(icon, ICON_COLORS[info.type])
	# Players (blinking).
	var players: Array = game.get(&"players")
	for player in players:
		if not is_instance_valid(player):
			continue
		var cell: Vector2i = player.get(&"cell")
		var rect := Rect2(Vector2(cell) * (CELL + Vector2(GAP, GAP)) + Vector2(2, 1), Vector2(3, 3))
		var color: Color = CharacterDB.get_character(player.get(&"state").character).color
		if int(_time * 3.0) % 2 == 0:
			draw_rect(rect, color)
