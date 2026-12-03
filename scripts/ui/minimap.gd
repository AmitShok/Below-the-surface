class_name Minimap
extends Control
## Isaac-style minimap. Shows the 5x5 rooms around you (hold M for the
## whole floor): visited rooms bright, seen-but-unvisited rooms dim, fights
## in progress tinted, special rooms marked with their icons (crown,
## money bag, skull, star), doors drawn as links, and a blinking marker per
## player in their colour.

const CELL := Vector2(15, 11)
const STEP := Vector2(17, 13)
const WINDOW := 5
const ICONS := {
	"treasure": preload("res://assets/art/icons/treasure.png"),
	"shop": preload("res://assets/art/icons/shop.png"),
	"boss": preload("res://assets/art/icons/boss.png"),
	"secret": preload("res://assets/art/icons/secret.png"),
	"challenge": preload("res://assets/art/icons/challenge.png"),
	"curse": preload("res://assets/art/icons/curse.png"),
	"sacrifice": preload("res://assets/art/icons/sacrifice.png"),
}
## Things left behind, most important first (5x5 markers).
const LEFTOVER_ORDER := ["item", "gun", "trinket", "locked", "chest", "key", "heart", "armor", "bomb", "coin", "ammo"]
const MINI := "res://assets/art/icons/mini_%s.png"

var game: Node
## Resting position (set by the HUD layout).
var home := Vector2.ZERO
var _time := 0.0
var _big := false
var _center := Vector2.ZERO
var _leftovers := {}   # cell -> Array of marker names
var _scan_left := 0.0
var _mini := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = STEP * WINDOW + Vector2(4, 4)


func _process(delta: float) -> void:
	_time += delta
	_big = Input.is_action_pressed(&"map")
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = 0.3
		_scan_leftovers()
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
	# Curse of the Unknown: only the rooms players stand in.
	var lost := Run.omen() == "unknown"
	var here := {}
	for player in game.get(&"players"):
		if is_instance_valid(player):
			here[player.get(&"cell")] = true
	# Door links first (under the cells).
	for key in map.doors:
		var door: FloorMap.DoorInfo = map.doors[key]
		if lost:
			break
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
		if lost and not here.has(cell):
			continue
		var pos := _cell_pos(cell, origin)
		if not _inside(pos + CELL * 0.5, span):
			continue
		var fill := Color("e3dccb") if info.visited else Color("5c5450")
		if info.visited and not info.cleared:
			fill = Color("c46a5a")
		draw_rect(Rect2(pos, CELL), Color("141b1b"))
		draw_rect(Rect2(pos + Vector2.ONE, CELL - Vector2(2, 2)), fill)
		var left: Array = _leftovers.get(cell, [])
		if ICONS.has(info.type):
			var icon: Texture2D = ICONS[info.type]
			var at := (pos + (CELL - icon.get_size()) * 0.5).round()
			if not left.is_empty():
				at.x = pos.x + 1
				draw_texture(_mini_icon(left[0]), pos + Vector2(CELL.x - 6, 3))
			draw_texture(icon, at)
		elif not left.is_empty():
			var shown := mini(left.size(), 2)
			var x0 := pos.x + (CELL.x - (shown * 6 - 1)) * 0.5
			for i in shown:
				draw_texture(_mini_icon(left[i]), Vector2(floorf(x0 + i * 6), pos.y + 3))
	if lost:
		# Static over the lost map.
		var seed_value := int(_time * 12.0)
		for i in int(size.x * size.y / 9.0):
			var h := absi(hash([seed_value, i]))
			var p := Vector2(h % int(size.x), (h / 7) % int(size.y))
			draw_rect(Rect2(p, Vector2.ONE), Color(0.6, 0.5, 0.7, 0.12 + float(h % 5) * 0.04))
	if lost:
		Hud.outlined(self, get_theme_default_font(), Vector2(0, size.y - 4), "?", 8, Color("a5608b"), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 3)
	# Live pings blink in the pinger's colour.
	for node in get_tree().get_nodes_in_group(&"pings"):
		var ping := node as Ping
		var ping_pos := _cell_pos(ping.cell, origin)
		if _inside(ping_pos + CELL * 0.5, span) and int(_time * 6.0) % 2 == 0:
			draw_rect(Rect2(ping_pos + Vector2(CELL.x - 4, 1), Vector2(3, 3)), ping.color)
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


func _mini_icon(marker: String) -> Texture2D:
	if not _mini.has(marker):
		_mini[marker] = load(MINI % marker)
	return _mini[marker]


## What is still lying around in each visited room (shop stock excluded).
func _scan_leftovers() -> void:
	_leftovers.clear()
	if game == null or game.get(&"map") == null:
		return
	var map: FloorMap = game.get(&"map")
	var rooms: Dictionary = game.get(&"_rooms")
	for cell in rooms:
		if not map.rooms.has(cell) or not map.rooms[cell].visited:
			continue
		var found := {}
		for child in (rooms[cell] as Node).get_children():
			if child is Pedestal:
				if child.get(&"_empty") or child.price > 0:
					continue
				match child.content_type:
					"item", "gun", "trinket":
						found[child.content_type] = true
					"pickup":
						found[_pickup_marker(String(child.content_id))] = true
			elif child is Pickup and child.collectable:
				found[_pickup_marker(child.kind)] = true
			elif child is Chest and not child.is_opened():
				found["locked" if child.locked else "chest"] = true
		var list := []
		for marker in LEFTOVER_ORDER:
			if found.has(marker):
				list.append(marker)
		if not list.is_empty():
			_leftovers[cell] = list


static func _pickup_marker(kind: String) -> String:
	if kind.begins_with("coin"):
		return "coin"
	if kind.begins_with("heart"):
		return "heart"
	return kind if kind in ["key", "bomb", "ammo", "armor"] else "coin"
