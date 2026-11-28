extends SceneTree
## Builds resources/pixel_font.tres from the hand-drawn 5x7 font sheet
## (assets/art/ui/font5x7.png, made by art_src/tools/build_font.lua):
## proportional advances (each glyph's ink + 1px gap), 7px caps, real
## descenders, integer-only scaling so it stays crisp at 8, 16, 24 ... px.
##   godot --headless --path . -s art_src/tools/build_font.gd

const SOURCE := "res://assets/art/ui/font5x7.png"
const OUT := "res://resources/pixel_font.tres"
const CELL := Vector2i(8, 10)
const COLUMNS := 16
const FIRST := 32
const LAST := 126
const SIZE := Vector2i(8, 0)
const ASCENT := 7.0
const DESCENT := 2.0


func _init() -> void:
	var source := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	source.convert(Image.FORMAT_RGBA8)
	var image := Image.create(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
	for y in source.get_height():
		for x in source.get_width():
			var c := source.get_pixel(x, y)
			if c.a > 0.5 and c.g > 0.5:
				image.set_pixel(x, y, Color.WHITE)
	var font := FontFile.new()
	font.fixed_size = 8
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.allow_system_fallback = false
	font.set_texture_image(0, SIZE, 0, image)
	font.set_cache_ascent(0, 8, ASCENT)
	font.set_cache_descent(0, 8, DESCENT)
	for code in range(FIRST, LAST + 1):
		var index := code - FIRST
		var cell := Vector2i((index % COLUMNS) * CELL.x, (index / COLUMNS) * CELL.y)
		var left := CELL.x
		var right := -1
		var marker := -1
		for x in CELL.x:
			for y in CELL.y:
				var c := source.get_pixel(cell.x + x, cell.y + y)
				if c.a > 0.5 and c.g > 0.5:
					left = mini(left, x)
					right = maxi(right, x)
				elif c.a > 0.5:
					marker = x
		var advance := float(marker + 2) if right < 0 else float(right - left + 2)
		var uv := Rect2(cell, Vector2(1, 9))
		if right >= 0:
			uv = Rect2(cell.x + left, cell.y, right - left + 1, 9)
		font.set_glyph_advance(0, 8, code, Vector2(advance, 0))
		font.set_glyph_offset(0, SIZE, code, Vector2(0, -ASCENT))
		font.set_glyph_size(0, SIZE, code, uv.size)
		font.set_glyph_uv_rect(0, SIZE, code, uv)
		font.set_glyph_texture_idx(0, SIZE, code, 0)
	var err := ResourceSaver.save(font, OUT)
	print("pixel font saved: ", error_string(err))
	quit()
