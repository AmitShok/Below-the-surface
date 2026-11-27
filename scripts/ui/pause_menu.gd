extends CanvasLayer
## Pause screen: resume / options / quit, plus each player's stats, items
## and active synergies (so you can read what you've built).

const MENU_SCENE := "res://scenes/main_menu.tscn"

var _root := Control.new()
var _info := RichTextLabel.new()
var _options: OptionsMenu


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.hide()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override(&"separation", 60)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(row)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 14)
	row.add_child(column)
	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_font_size_override(&"font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	for entry in [["Resume", _resume], ["Options", _open_options], ["Quit to menu", _quit]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(300, 0)
		button.pressed.connect(entry[1])
		column.add_child(button)

	_info.custom_minimum_size = Vector2(520, 460)
	_info.bbcode_enabled = true
	_info.fit_content = false
	_info.add_theme_font_size_override(&"normal_font_size", 18)
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_info)

	_options = OptionsMenu.new()
	add_child(_options)
	_options.closed.connect(func() -> void: _root.show())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _root.visible:
			_resume()
		elif not get_tree().paused:
			_open()


func _open() -> void:
	get_tree().paused = true
	_refresh_info()
	_root.show()
	Sound.play(&"ui_open")


func _resume() -> void:
	_root.hide()
	get_tree().paused = false
	Sound.play(&"ui_back")


func _open_options() -> void:
	_root.hide()
	_options.open()


func _quit() -> void:
	# The floor-start save stays, so Continue resumes this floor.
	get_tree().paused = false
	SceneFader.change_scene(MENU_SCENE)


func _refresh_info() -> void:
	var text := "[b]FLOOR %d  -  %s[/b]\n\n" % [Run.floor_number, FloorThemes.get_theme(Run.floor_number).name]
	for state in Run.players:
		var who := CharacterDB.get_character(state.character)
		text += "[color=#%s][b]%s %s[/b][/color]\n" % [Color(who.color).to_html(false), who.name, who.title]
		text += "Damage x%.2f   Fire rate x%.2f   Speed %d   Luck %.1f\n" % [state.stat(Stats.Stat.DAMAGE), state.stat(Stats.Stat.FIRE_RATE), roundi(state.stat(Stats.Stat.MOVE_SPEED)), state.stat(Stats.Stat.LUCK)]
		text += "Range x%.2f   Shot speed x%.2f   Crit %d%%   Kills %d\n" % [state.stat(Stats.Stat.RANGE), state.stat(Stats.Stat.SHOT_SPEED), roundi(state.stat(Stats.Stat.CRIT_CHANCE) * 100.0), state.kills]
		var names := []
		for id in state.items:
			var item := ItemDB.get_item(id)
			names.append("[color=#%s]%s[/color]" % [ItemDB.QUALITY_COLORS[int(item.quality)].to_html(false), item.name])
		text += "Items: " + (", ".join(names) if not names.is_empty() else "none") + "\n"
		var guns := []
		for gun in state.guns:
			guns.append(GunDB.get_gun(gun.id).name)
		text += "Guns: " + ", ".join(guns) + "\n"
		if not state.synergies.is_empty():
			var syn := []
			for id in state.synergies:
				syn.append(SynergyDB.SYNERGIES[id].name)
			text += "[color=#ffe18d]Synergies: " + ", ".join(syn) + "[/color]\n"
		text += "\n"
	_info.text = text
