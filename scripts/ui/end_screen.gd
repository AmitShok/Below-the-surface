extends Control
## Death / victory screen with a per-player run summary (world pixels, 3x).
## Online: "back to lobby" keeps everyone connected for another run.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"

var _root := Control.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var won := Run.outcome == "victory"
	var bg := ColorRect.new()
	bg.color = Color("0d1111") if not won else Color("14201f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(_root)
	_root.scale = Vector2.ONE * 3.0
	var size := get_viewport().get_visible_rect().size / 3.0
	_root.size = size
	var origin := (size - Vector2(384, 216)) * 0.5

	var title := Wood.label("YOU ESCAPED THE DEPTHS" if won else "YOU DIED", 24, Wood.GOLD if won else Color("e0394c"))
	title.position = origin + Vector2(0, 18)
	title.size = Vector2(384, 30)
	_root.add_child(title)
	var minutes := int(Run.elapsed) / 60
	var seconds := int(Run.elapsed) % 60
	var sub := Wood.label("FLOOR %d - %s   -   %d:%02d" % [Run.floor_number, String(FloorThemes.get_theme(Run.floor_number).name).to_upper(), minutes, seconds], 8, Wood.MUTED)
	sub.position = origin + Vector2(0, 48)
	sub.size = Vector2(384, 10)
	_root.add_child(sub)

	# One small panel per player.
	var count := Run.players.size()
	var panel_w := 88.0
	var start_x := (384.0 - count * panel_w - (count - 1) * 4.0) * 0.5
	for i in count:
		var state := Run.players[i]
		var def := CharacterDB.get_character(state.character)
		var panel := Wood.panel("nine_path_bg_2")
		panel.position = origin + Vector2(start_x + i * (panel_w + 4.0), 64)
		panel.size = Vector2(panel_w, 92)
		_root.add_child(panel)
		var face := TextureRect.new()
		face.texture = load(def.face)
		face.position = Vector2((panel_w - 38) * 0.5, 6)
		panel.add_child(face)
		var who := state.display_name if state.display_name != "" else String(def.name)
		var name_label := Wood.label(who.to_upper(), 8, def.color)
		name_label.position = Vector2(0, 46)
		name_label.size = Vector2(panel_w, 10)
		panel.add_child(name_label)
		var stats := Wood.label("%d KILLS\n%d ITEMS  %d GUNS" % [state.kills, state.items.size(), state.guns.size()], 8, Wood.TEXT)
		stats.position = Vector2(0, 58)
		stats.size = Vector2(panel_w, 30)
		panel.add_child(stats)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 8)
	buttons.position = origin + Vector2(0, 170)
	buttons.size = Vector2(384, 14)
	_root.add_child(buttons)
	if Net.is_online():
		buttons.add_child(Wood.button("BACK TO LOBBY", func() -> void: SceneFader.change_scene(MENU_SCENE, 0.6), 110))
	else:
		var entries := Run.entries()
		var again := Wood.button("RUN IT BACK", func() -> void:
			Run.start_new(entries)
			SceneFader.change_scene(GAME_SCENE, 0.6), 100)
		buttons.add_child(again)
		again.grab_focus.call_deferred()
		buttons.add_child(Wood.button("MAIN MENU", func() -> void: SceneFader.change_scene(MENU_SCENE, 0.6), 100))
	Sound.play_music(&"game_over" if not won else &"menu")
	title.modulate.a = 0.0
	title.position.y -= 10
	var tween := create_tween().set_parallel()
	tween.tween_property(title, "modulate:a", 1.0, 0.8)
	tween.tween_property(title, "position:y", title.position.y + 10, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
