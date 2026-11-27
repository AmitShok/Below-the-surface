extends Node
## Lives on the root across scene changes; see shot.gd.

var args := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var scenario: String = args.get("scenario", "start")
	if scenario in ["menu", "select"]:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		await _frames(40)
		if scenario == "select":
			var menu := get_tree().current_scene
			menu.get(&"_title_box").hide()
			menu.get(&"_select_box").show()
			menu.call(&"_select", int(args.get("pick", "1")))
		await _frames(30)
		_save()
		return
	Run.start_new([StringName(args.get("hero", "ninja"))], int(args.get("seed", "12345")))
	Run.floor_number = int(args.get("floor", "1"))
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(20)
	var game := get_tree().current_scene
	var player: Node2D = game.get(&"players")[0]
	var map: FloorMap = game.get(&"map")
	for item in String(args.get("items", "")).split(",", false):
		player.get(&"state").call(&"add_item", StringName(item))
	for gun in String(args.get("guns", "")).split(",", false):
		player.get(&"state").call(&"add_gun", StringName(gun))
	var target := FloorMap.START
	match scenario:
		"combat", "boss", "shop", "treasure":
			var want: String = { "combat": "normal", "boss": "boss", "shop": "shop", "treasure": "treasure" }[scenario]
			for cell in map.rooms:
				if map.rooms[cell].type == want:
					target = cell
					break
	if target != FloorMap.START:
		for door in map.doors.values():
			door.key_locked = false
			door.gate_closed = false
		game.call(&"_enter_room", player, target, Geo.Dir.DOWN)
	await _frames(int(args.get("wait", "90")))
	if args.has("fire"):
		Input.action_press(&"shoot")
		await _frames(int(args.get("fire", "20")))
	_save()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _save() -> void:
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	if image.get_format() != Image.FORMAT_RGBA8 or ProjectSettings.get_setting("rendering/viewport/hdr_2d"):
		image.linear_to_srgb()
	image.save_png(args.get("out", "user://shot.png"))
	print("saved ", args.get("out", "user://shot.png"))
	Sound.quit_game()
