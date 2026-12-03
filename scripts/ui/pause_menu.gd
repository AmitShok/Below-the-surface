extends CanvasLayer
## Pause screen (world pixels, wood UI): resume / options / quit on the
## left, the full build on the right (items, guns, synergies, stats -
## browse with arrows / d-pad / mouse; LB/RB or Q/E switch between players
## in co-op).

const MENU_SCENE := "res://scenes/main_menu.tscn"

var _root := Control.new()
var _dim := ColorRect.new()
var _buttons := VBoxContainer.new()
var _panel: BuildPanel
var _player_index := 0
var _options: OptionsMenu


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim.color = Color(0.02, 0.03, 0.03, 0.82)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	add_child(_dim)
	_root.visible = false
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var title := Wood.label("PAUSED", 16, Wood.GOLD)
	title.position = Vector2(14, 34)
	title.size = Vector2(110, 20)
	_root.add_child(title)
	_buttons.add_theme_constant_override(&"separation", 4)
	_buttons.position = Vector2(26, 70)
	_root.add_child(_buttons)
	_buttons.add_child(Wood.button("RESUME", _resume, 96))
	_buttons.add_child(Wood.button("OPTIONS", _open_options, 96))
	var cheats := Wood.button("CHEATS (F1)", _open_cheats, 96)
	cheats.name = "Cheats"
	_buttons.add_child(cheats)
	_buttons.add_child(Wood.button("QUIT TO MENU", _quit, 96))
	var floor_label := Wood.label("", 8, Wood.MUTED)
	floor_label.name = "Floor"
	floor_label.position = Vector2(14, 148)
	floor_label.size = Vector2(120, 30)
	floor_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_root.add_child(floor_label)
	_panel = BuildPanel.new()
	_panel.interactive = true
	_panel.position = Vector2(142, 12)
	_root.add_child(_panel)
	_options = OptionsMenu.new()
	add_child(_options)
	_options.closed.connect(func() -> void:
		_root.show()
		_dim.show()
		(_buttons.get_child(0) as Control).grab_focus())
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	_root.scale = Vector2.ONE * 3.0
	_root.size = size / 3.0
	_root.position = ((size - Vector2(384, 216) * 3.0) * 0.5).round()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or (_root.visible and event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		if _root.visible:
			_resume()
		elif not get_tree().paused or Net.is_online():
			_open()
		return
	if not _root.visible:
		return
	var step := Vector2i.ZERO
	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_LEFT:
				step = Vector2i(-1, 0)
			KEY_RIGHT:
				step = Vector2i(1, 0)
			KEY_UP:
				step = Vector2i(0, -1)
			KEY_DOWN:
				step = Vector2i(0, 1)
			KEY_Q:
				_switch_player(-1)
			KEY_E:
				_switch_player(1)
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT:
				step = Vector2i(-1, 0)
			JOY_BUTTON_DPAD_RIGHT:
				step = Vector2i(1, 0)
			JOY_BUTTON_LEFT_SHOULDER:
				_switch_player(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_switch_player(1)
	if step != Vector2i.ZERO:
		_panel.move_selection(step)
		get_viewport().set_input_as_handled()


func _switch_player(step: int) -> void:
	if Run.players.size() < 2:
		return
	_player_index = posmod(_player_index + step, Run.players.size())
	_panel.set_state(Run.players[_player_index])
	Sound.play(&"ui_open")


func _open() -> void:
	# Online the shared world keeps running (only this screen opens).
	if not Net.is_online():
		get_tree().paused = true
	_player_index = 0
	for state in Run.players:
		if Run.is_local(state):
			_player_index = state.index
			break
	_panel.set_state(Run.players[_player_index])
	var floor_label := _root.get_node("Floor") as Label
	var minutes := int(Run.elapsed) / 60
	floor_label.text = "FLOOR %d\n%s\n%d:%02d" % [Run.floor_number, String(FloorThemes.get_theme(Run.floor_number).name).to_upper(), minutes, int(Run.elapsed) % 60]
	if Run.players.size() > 1:
		floor_label.text += "\nQ/E: OTHER PLAYERS"
	# Online only the host owns the world, so only the host gets cheats.
	(_buttons.get_node("Cheats") as Button).disabled = not Net.is_authority()
	_root.show()
	_dim.show()
	(_buttons.get_child(0) as Control).grab_focus.call_deferred()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.12)
	Sound.play(&"ui_open")


func _resume() -> void:
	_root.hide()
	_dim.hide()
	get_tree().paused = false
	Sound.play(&"ui_back")


## Cheat menu: close the pause screen and open it (same as F1).
func _open_cheats() -> void:
	_resume()
	for node in get_parent().get_children():
		if node is CheatMenu:
			node.call(&"open")


func _open_options() -> void:
	_root.hide()
	_dim.hide()
	_options.open()


func _quit() -> void:
	# The floor-start save stays, so Continue resumes this floor.
	get_tree().paused = false
	if Net.is_online():
		Net.leave()
	SceneFader.change_scene(MENU_SCENE)
