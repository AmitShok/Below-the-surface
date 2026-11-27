extends SceneTree
## Builds resources/pixel_font.tres from the Ninja Adventure 8x8 bitmap
## font (assets/ninja/ui/font8x8.png, CC0): white glyphs, proportional
## advances (trimmed to each glyph's ink + 1px gap), integer-only scaling
## so it stays crisp at 8, 16, 24, 32 ... px.
##   godot --headless --path . -s art_src/tools/build_font.gd

const SOURCE := "res://assets/ninja/ui/font8x8.png"
const OUT := "res://resources/pixel_font.tres"
const CELL := 8
const COLUMNS := 15
const FIRST := 32
const LAST := 126
const SIZE := Vector2i(8, 0)


func _init() -> void:
	var source := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	source.convert(Image.FORMAT_RGBA8)
	# Recolour to white so labels can tint it.
	var image := Image.create(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
	for y in source.get_height():
		for x in source.get_width():
			if source.get_pixel(x, y).a > 0.5:
				image.set_pixel(x, y, Color.WHITE)
	var font := FontFile.new()
	font.fixed_size = 8
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.allow_system_fallback = false
	font.set_texture_image(0, SIZE, 0, image)
	font.set_cache_ascent(0, 8, 7.0)
	font.set_cache_descent(0, 8, 2.0)
	for code in range(FIRST, LAST + 1):
		var index := code - FIRST
		var cell := Vector2i((index % COLUMNS) * CELL, (index / COLUMNS) * CELL)
		var left := CELL
		var right := -1
		for x in CELL:
			for y in CELL:
				if image.get_pixel(cell.x + x, cell.y + y).a > 0.5:
					left = mini(left, x)
					right = maxi(right, x)
		var advance := 4.0
		var uv := Rect2(cell, Vector2(CELL, CELL))
		var offset_x := 0.0
		if right >= 0:
			uv = Rect2(cell.x + left, cell.y, right - left + 1, CELL)
			advance = float(right - left + 2)
		font.set_glyph_advance(0, 8, code, Vector2(advance, 0))
		font.set_glyph_offset(0, SIZE, code, Vector2(offset_x, -7))
		font.set_glyph_size(0, SIZE, code, uv.size)
		font.set_glyph_uv_rect(0, SIZE, code, uv)
		font.set_glyph_texture_idx(0, SIZE, code, 0)
	var err := ResourceSaver.save(font, OUT)
	print("pixel font saved: ", error_string(err))
	quit()
