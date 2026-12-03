extends Node
## The mouse cursor is the player's own crosshair everywhere - main menu,
## hero select, pause, options - never the plain OS arrow.
##
## It's drawn into an image from the Crosshair settings (style, centre,
## colour, opacity, size) at the window's pixel scale and set as the
## hardware cursor, so it never lags. During play the live Reticle hides it
## and draws the animated version (spread, recoil, hit markers, reload).

const BASE_HEIGHT := 648.0
const BASE_WIDTH := 1152.0
const SHAPES := [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_IBEAM, Input.CURSOR_DRAG, Input.CURSOR_CAN_DROP, Input.CURSOR_MOVE, Input.CURSOR_CROSS]

var _key := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.changed.connect(func(key: StringName) -> void:
		if String(key).begins_with("crosshair"):
			refresh())
	get_tree().root.size_changed.connect(refresh)
	refresh.call_deferred()


## Rebuilds the cursor if the crosshair or the window scale changed.
func refresh() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var scale := pixel_scale()
	var key := "%s|%s|%s|%s|%s|%d" % [Settings.value(&"crosshair_style"), Settings.value(&"crosshair_center"), Settings.value(&"crosshair_color"), Settings.value(&"crosshair_opacity"), Settings.value(&"crosshair_size"), scale]
	if key == _key:
		return
	_key = key
	var art := build_image()
	var hotspot := Vector2(art.get_width(), art.get_height()) * 0.5
	art.resize(art.get_width() * scale, art.get_height() * scale, Image.INTERPOLATE_NEAREST)
	hotspot = (hotspot * scale).floor()
	for shape in SHAPES:
		Input.set_custom_mouse_cursor(art, shape, hotspot)


## Screen pixels per crosshair art pixel (matches the in-game reticle).
func pixel_scale() -> int:
	var window := Vector2(get_tree().root.size)
	var stretch := minf(window.x / BASE_WIDTH, window.y / BASE_HEIGHT)
	var size := float(Settings.value(&"crosshair_size"))
	# Hardware cursors top out around 256 px.
	return clampi(roundi(size * stretch), 1, 7)


## The crosshair at 1x, centred in an odd-sized square image.
static func build_image() -> Image:
	const HALF := 15
	var canvas := Image.create_empty(HALF * 2 + 1, HALF * 2 + 1, false, Image.FORMAT_RGBA8)
	var color: Color = Settings.value(&"crosshair_color")
	color.a *= float(Settings.value(&"crosshair_opacity"))
	var style: Dictionary = ReticleView.STYLES.get(Settings.value(&"crosshair_style"), ReticleView.STYLES["brackets"])
	var origin := Vector2i(HALF, HALF)
	if style.piece != null:
		var piece := _tinted(_rgba((style.piece as Texture2D).get_image()), color)
		var w := piece.get_width()
		var h := piece.get_height()
		var gap := int(style.gap)
		if style.layout == "corner":
			# One piece mirrored into the four diagonals (around the centre pixel).
			var flips := [[false, false], [true, false], [false, true], [true, true]]
			for i in 4:
				var p := piece.duplicate() as Image
				if flips[i][0]:
					p.flip_x()
				if flips[i][1]:
					p.flip_y()
				var x := origin.x + gap + 1 if flips[i][0] else origin.x - gap - w
				var y := origin.y + gap + 1 if flips[i][1] else origin.y - gap - h
				canvas.blend_rect(p, Rect2i(0, 0, w, h), Vector2i(x, y))
		else:
			# Piece art points down at the top; rotate it round the centre.
			var p := piece.duplicate() as Image
			for i in 4:
				var pw := p.get_width()
				var ph := p.get_height()
				var spot: Vector2i
				match i:
					0: spot = Vector2i(origin.x - pw / 2, origin.y - gap - ph)
					1: spot = Vector2i(origin.x + gap + 1, origin.y - ph / 2)
					2: spot = Vector2i(origin.x - pw / 2, origin.y + gap + 1)
					3: spot = Vector2i(origin.x - gap - pw, origin.y - ph / 2)
				canvas.blend_rect(p, Rect2i(0, 0, pw, ph), spot)
				p.rotate_90(CLOCKWISE)
	var center := String(Settings.value(&"crosshair_center"))
	if style.layout == "none" and center in ["none", "dot"]:
		center = "ring"
	if center != "none":
		var sheet := _rgba(ReticleView.CENTER_TEX.get_image())
		var frame := int(ReticleView.CENTER_FRAME.get(center, 0))
		var dot := _tinted(sheet.get_region(Rect2i(frame * 7, 0, 7, 7)), color)
		canvas.blend_rect(dot, Rect2i(0, 0, 7, 7), origin - Vector2i(3, 3))
	return canvas


static func _rgba(image: Image) -> Image:
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	return copy


static func _tinted(image: Image, color: Color) -> Image:
	for y in image.get_height():
		for x in image.get_width():
			image.set_pixel(x, y, image.get_pixel(x, y) * color)
	return image
