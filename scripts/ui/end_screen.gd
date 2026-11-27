extends Control
## Death / victory screen with a run summary.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color("141b1b") if Run.outcome != "victory" else Color("1e2a2a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 18)
	add_child(box)
	var won := Run.outcome == "victory"
	var title := Label.new()
	title.text = "YOU ESCAPED THE DEPTHS" if won else "YOU DIED"
	title.add_theme_font_size_override(&"font_size", 64)
	title.add_theme_color_override(&"font_color", Color("ffcb8d") if won else Color("e0394c"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var details := Label.new()
	var minutes := int(Run.elapsed) / 60
	var seconds := int(Run.elapsed) % 60
	var lines := ["Floor %d: %s" % [Run.floor_number, FloorThemes.get_theme(Run.floor_number).name], "Time %d:%02d" % [minutes, seconds]]
	for state in Run.players:
		var def := CharacterDB.get_character(state.character)
		lines.append("%s - %d kills, %d items, %d guns" % [def.name, state.kills, state.items.size(), state.guns.size()])
	details.text = "\n".join(lines)
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_theme_color_override(&"font_color", Color("b3957f"))
	box.add_child(details)
	var again := Button.new()
	again.text = "Run it back"
	again.custom_minimum_size = Vector2(320, 0)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var characters := Run.players.map(func(p: PlayerState) -> StringName: return p.character)
	again.pressed.connect(func() -> void:
		Run.start_new(characters)
		SceneFader.change_scene(GAME_SCENE, 0.6))
	box.add_child(again)
	var menu := Button.new()
	menu.text = "Main menu"
	menu.custom_minimum_size = Vector2(320, 0)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.pressed.connect(func() -> void: SceneFader.change_scene(MENU_SCENE, 0.6))
	box.add_child(menu)
	Sound.play_music(&"game_over" if not won else &"menu")
	title.modulate.a = 0.0
	create_tween().tween_property(title, "modulate:a", 1.0, 1.0)
