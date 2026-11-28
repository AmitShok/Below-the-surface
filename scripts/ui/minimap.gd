class_name Minimap
extends Control
## Isaac-style minimap. Shows the 5x5 rooms around you (hold M for the
## whole floor): visited rooms bright, seen-but-unvisited rooms dim, fights
## in progress tinted, special rooms marked with their icons (crown,
## money bag, skull, star), doors drawn as links, and a blinking marker per
## player in their colour.

const CELL := Vector2(11, 9)
const STEP := Vector2(13, 11)
const WINDOW := 5
const ICONS := {
	"treasure": preload("res://assets/art/icons/treasure.png"),
	"shop": preload("res://assets/art/icons/shop.png"),
	"boss": preload("res://assets/art/icons/boss.png"),
	"secret": preload("res://assets/art/icons/secret.png"),
}

var game: Node
## Resting position (set by the HUD layout).
var home := Vector2.ZERO
var _time := 0.0
var _big := false
var _center := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = STEP * WINDOW + Vector2(4, 4)


func _process(delta: float) -> void:
	_time += delta
	_big = Input.is_action_pressed(&"map")
	var parent_size: Vector2 = (get_parent() as Control).size
	if _big:
		size = STEP * FloorMap.GRID + Vector2(4, 4)
		position = ((parent_size - size) * 0.5).round()
	else:
		size = STEP * WINDOW + Vector2(4, 4)
		position = home
	queue_redraw()


func _focus_cell() -> Vector2i:
	var players: Array = game.get(&"players")
	for player in players:
		if is_instance_valid(player) and player.get(&"is_local"):
			return player.get(&"cell")
	return FloorMap.START


func _draw() -> void:
	if game == null or game.get(&"map") == null:
		return
	var map: FloorMap = game.get(&"map")
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.04, 0.7))
	draw_rect(Rect2(Vector2.ZERO, size), Color("3b3643"), false)
	var origin: Vector2i
	if _big:
		origin = Vector2i.ZERO
	else:
		var focus := _focus_cell()
		var target := Vector2(focus - Vector2i(WINDOW / 2, WINDOW / 2))
		_center = _center.lerp(target, 0.25) if _center != Vector2.ZERO else target
		origin = Vector2i(_center.round())
	var span := FloorMap.GRID if _big else WINDOW
	# Door links first (under the cells).
	for key in map.doors:
		var door: FloorMap.DoorInfo = map.doors[key]
		if door.hidden:
			continue
		var a: FloorMap.RoomInfo = map.rooms[door.a]
		var b: FloorMap.RoomInfo = map.rooms[door.b]
		if not ((a.visited or a.seen) and (b.visited or b.seen)):
			continue
		var pa := _cell_pos(door.a, origin) + CELL * 0.5
		var pb := _cell_pos(door.b, origin) + CELL * 0.5
		if _inside(pa, span) and _inside(pb, span):
			draw_line(pa, pb, Color("695953"), 1.0)
	for cell in map.rooms:
		var info: FloorMap.RoomInfo = map.rooms[cell]
		if not info.visited and not info.seen:
			continue
		var pos := _cell_pos(cell, origin)
		if not _inside(pos + CELL * 0.5, span):
			continue
		var fill := Color("e3dccb") if info.visited else Color("5c5450")
		if info.visited and not info.cleared:
			fill = Color("c46a5a")
		draw_rect(Rect2(pos, CELL), Color("141b1b"))
		draw_rect(Rect2(pos + Vector2.ONE, CELL - Vector2(2, 2)), fill)
		if ICONS.has(info.type):
			var icon: Texture2D = ICONS[info.type]
			draw_texture(icon, (pos + (CELL - icon.get_size()) * 0.5).round())
	# Players.
	for player in game.get(&"players"):
		if not is_instance_valid(player):
			continue
		var cell: Vector2i = player.get(&"cell")
		var pos := _cell_pos(cell, origin)
		if not _inside(pos + CELL * 0.5, span):
			continue
		var color: Color = CharacterDB.get_character(player.get(&"state").character).color
		var on := int(_time * 3.0 + player.get(&"state").index) % 2 == 0
		draw_rect(Rect2(pos - Vector2.ONE, CELL + Vector2(2, 2)), color if on else Color(color, 0.4), false)
		if not ICONS.has(map.rooms[cell].type):
			draw_rect(Rect2(pos + CELL * 0.5 - Vector2(1.5, 1.5), Vector2(3, 3)), color)


func _cell_pos(cell: Vector2i, origin: Vector2i) -> Vector2:
	return Vector2(2, 2) + Vector2(cell - origin) * STEP


func _inside(center: Vector2, span: int) -> bool:
	return center.x >= 0 and center.y >= 0 and center.x <= STEP.x * span + 2 and center.y <= STEP.y * span + 2
