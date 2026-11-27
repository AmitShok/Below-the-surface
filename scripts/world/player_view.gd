class_name PlayerView
extends RefCounted
## One camera onto the shared world: either the main screen camera, or a
## split-screen pane (SubViewport sharing the main World2D) for couch co-op.
## Each view frames a room; a screen-space RoomMask blacks out everything
## outside that room so neighbouring rooms never peek in.

## Split-screen zoom: integer so pixel art stays crisp; the camera follows
## its player inside the room when the room doesn't fit the pane.
const SPLIT_ZOOM := 2.0

var camera: GameCamera
var mask: RoomMask
var container: SubViewportContainer
var viewport: SubViewport
var player: Node2D
var cell := Vector2i(-999, -999)


## The main screen's view.
static func main_view(parent: Node) -> PlayerView:
	var view := PlayerView.new()
	view.camera = GameCamera.new()
	view.camera.zoom = Vector2.ONE * Geo.CAMERA_ZOOM
	parent.add_child(view.camera)
	view.camera.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 1
	view.mask = RoomMask.new()
	view.mask.camera = view.camera
	layer.add_child(view.mask)
	parent.add_child(layer)
	return view


## A split-screen pane inside `holder` (a Control on a CanvasLayer).
static func split_view(holder: Control, world: World2D) -> PlayerView:
	var view := PlayerView.new()
	view.container = SubViewportContainer.new()
	view.container.stretch = true
	view.container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(view.container)
	view.viewport = SubViewport.new()
	view.viewport.world_2d = world
	view.viewport.use_hdr_2d = true
	view.viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.viewport.handle_input_locally = false
	view.container.add_child(view.viewport)
	view.camera = GameCamera.new()
	view.camera.zoom = Vector2.ONE * SPLIT_ZOOM
	view.viewport.add_child(view.camera)
	view.camera.make_current()
	var layer := CanvasLayer.new()
	view.mask = RoomMask.new()
	view.mask.camera = view.camera
	layer.add_child(view.mask)
	view.viewport.add_child(layer)
	return view


## Frames `room_cell` (glides when it changes).
func frame_room(room_cell: Vector2i, instant := false) -> void:
	if room_cell != cell:
		cell = room_cell
		camera.go_to_room(room_cell, instant)
	mask.room = Rect2(Geo.room_origin(room_cell), Geo.ROOM_SIZE)


## Split panes: follow the player, clamped so the view stays in the room.
func follow(target: Node2D, size: Vector2) -> void:
	var room_cell: Vector2i = target.get(&"cell")
	var rect := Rect2(Geo.room_origin(room_cell), Geo.ROOM_SIZE)
	var half := size / (2.0 * SPLIT_ZOOM)
	var pos := target.global_position + Vector2(0, -6)
	var x := rect.get_center().x if half.x * 2.0 >= rect.size.x else clampf(pos.x, rect.position.x + half.x, rect.end.x - half.x)
	var y := rect.get_center().y if half.y * 2.0 >= rect.size.y else clampf(pos.y, rect.position.y + half.y, rect.end.y - half.y)
	var target_pos := Vector2(x, y)
	if room_cell != cell:
		cell = room_cell
		camera.position = target_pos
	camera.position = camera.position.lerp(target_pos, 0.2)
	mask.room = rect


class RoomMask extends Control:
	## Blacks out the screen outside the framed room (screen space).
	var camera: Camera2D
	var room := Rect2()
	const INK := Color("0d1111")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if camera == null or room.size == Vector2.ZERO:
			return
		var view_size := get_viewport_rect().size
		var center := camera.get_screen_center_position()
		var top_left := (room.position - center) * camera.zoom + view_size * 0.5
		var bottom_right := (room.end - center) * camera.zoom + view_size * 0.5
		top_left = top_left.round()
		bottom_right = bottom_right.round()
		draw_rect(Rect2(0, 0, view_size.x, maxf(0.0, top_left.y)), INK)
		draw_rect(Rect2(0, bottom_right.y, view_size.x, maxf(0.0, view_size.y - bottom_right.y)), INK)
		draw_rect(Rect2(0, top_left.y, maxf(0.0, top_left.x), bottom_right.y - top_left.y), INK)
		draw_rect(Rect2(bottom_right.x, top_left.y, maxf(0.0, view_size.x - bottom_right.x), bottom_right.y - top_left.y), INK)
