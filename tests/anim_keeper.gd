extends Node
## Animation contact sheet (needs a window):
##   godot --path . res://tests/anim_test.tscn -- out=C:/tmp/anim.png
## Row 1: a dodge roll to the right; then one row per reload style. Each
## cell is a crop around the hero, scaled up 3x.

var args := {}
const CROP := Vector2i(120, 96)   # screen pixels around the hero
const COLS := 8


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.set_value(&"crt_enabled", false)
	Run.start_new([{ "character": args.get("hero", "ninja"), "device": -1 }], 99)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(40)
	var game := get_tree().current_scene
	var player: Player = game.get(&"players")[0]
	player.controllable = false
	player.set(&"_iframes", 0.0)
	var rows: Array[Array] = []
	# Roll.
	player.place_at(Geo.room_center(FloorMap.START) + Vector2(-60, 0))
	await _frames(20)
	player.gun.aim(Vector2.RIGHT)
	player.call(&"_start_roll", Vector2.RIGHT)
	rows.append(await _capture(player, Player.ROLL_TIME + 0.1))
	# Reloads.
	var guns: Array = String(args.get("guns", "kunai_pistol,six_shooter,boomstick,hunter_crossbow,boom_tube,spark_wand,zapper,dragon_breath")).split(",")
	for gun_name in guns:
		var gun_id := StringName(gun_name)
		player.place_at(Geo.room_center(FloorMap.START))
		player.state.add_gun(gun_id)
		player.state.gun_index = player.state.guns.size() - 1
		for gun in player.state.guns:
			if gun.id == gun_id:
				player.state.gun_index = player.state.guns.find(gun)
		player.state.changed.emit()
		await _frames(12)
		player.gun.aim(Vector2(1, 0.2).normalized())
		player.gun.play_reload_anim(gun_id, 1.1)
		rows.append(await _capture(player, 1.15))
	_save(rows)
	Sound.quit_game()


func _capture(player: Node2D, duration: float) -> Array:
	var shots: Array = []
	var interval := duration / COLS
	for i in COLS:
		await get_tree().create_timer(interval).timeout
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.linear_to_srgb()
		var screen: Vector2 = player.get_global_transform_with_canvas().origin
		var rect := Rect2i(Vector2i(screen) - CROP / 2 - Vector2i(0, 20), CROP)
		rect = rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		shots.append(image.get_region(rect))
	return shots


func _save(rows: Array) -> void:
	var cell := CROP
	var sheet := Image.create(cell.x * COLS + COLS, cell.y * rows.size() + rows.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.12))
	for r in rows.size():
		for c in rows[r].size():
			var shot: Image = rows[r][c]
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i(c * (cell.x + 1), r * (cell.y + 1)))
	if args.has("zoom"):
		sheet.resize(sheet.get_width() * int(args.zoom), sheet.get_height() * int(args.zoom), Image.INTERPOLATE_NEAREST)
	sheet.save_png(args.get("out", "user://anim.png"))
	print("saved ", args.get("out", ""))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
