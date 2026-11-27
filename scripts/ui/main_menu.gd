extends Control
## Title screen + character select.
## Title: Continue (floor-start save), New Run, Options, Quit.
## Select: pick one of the four Ninja Adventure heroes, then descend.

const GAME_SCENE := "res://scenes/game.tscn"
const FLOORS := preload("res://assets/ninja/tiles/floors.png")
const INK := Color("141b1b")

var _title_box := VBoxContainer.new()
var _select_box := VBoxContainer.new()
var _cards: Array[Control] = []
var _selected := 0
var _options: OptionsMenu
var _time := 0.0
var _info := Label.new()
var _heroes: Array[TextureRect] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_background()
	_build_title()
	_build_select()
	_options = OptionsMenu.new()
	add_child(_options)
	_options.closed.connect(func() -> void: _title_box.show())
	_select_box.hide()
	Sound.play_music(&"menu")
	Sound.set_ambience(0.25)


func _build_background() -> void:
	var image := FLOORS.get_image()
	image.convert(Image.FORMAT_RGBA8)
	var tile := ImageTexture.create_from_image(image.get_region(Rect2i(Vector2i(20, 14) * 16, Vector2i(32, 32))))
	var floor_rect := TextureRect.new()
	floor_rect.texture = tile
	floor_rect.stretch_mode = TextureRect.STRETCH_TILE
	floor_rect.scale = Vector2(3, 3)
	floor_rect.size = get_viewport_rect().size / 3.0 + Vector2(32, 32)
	floor_rect.modulate = Color(0.35, 0.3, 0.35)
	add_child(floor_rect)
	var vignette := ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/screen_fx.gdshader")
	material.set_shader_parameter(&"vignette", 0.9)
	vignette.material = material
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)


func _build_title() -> void:
	_title_box.set_anchors_preset(Control.PRESET_CENTER)
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override(&"separation", 16)
	_title_box.position = Vector2(-450, -230)
	_title_box.custom_minimum_size = Vector2(900, 460)
	add_child(_title_box)
	var title := Label.new()
	title.text = "BELOW THE SURFACE"
	title.add_theme_font_size_override(&"font_size", 64)
	title.add_theme_color_override(&"font_color", Color("ffcb8d"))
	title.add_theme_constant_override(&"outline_size", 18)
	title.add_theme_color_override(&"font_outline_color", INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(title)
	var tagline := Label.new()
	tagline.text = "every floor goes deeper. every floor gets darker."
	tagline.add_theme_font_size_override(&"font_size", 16)
	tagline.add_theme_color_override(&"font_color", Color("b3957f"))
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(tagline)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	_title_box.add_child(spacer)
	if Run.has_save():
		_add_button(_title_box, "Continue", _continue)
		var summary := Label.new()
		summary.text = Run.save_summary()
		summary.add_theme_font_size_override(&"font_size", 14)
		summary.add_theme_color_override(&"font_color", Color("8e7c73"))
		summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title_box.add_child(summary)
	_add_button(_title_box, "New Run", func() -> void:
		_title_box.hide()
		_select_box.show())
	_add_button(_title_box, "Options", func() -> void:
		_title_box.hide()
		_options.open())
	_add_button(_title_box, "Quit", func() -> void: Sound.quit_game())


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _build_select() -> void:
	_select_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_select_box.add_theme_constant_override(&"separation", 24)
	add_child(_select_box)
	var header := Label.new()
	header.text = "CHOOSE YOUR HERO"
	header.add_theme_font_size_override(&"font_size", 40)
	header.add_theme_constant_override(&"outline_size", 10)
	header.add_theme_color_override(&"font_outline_color", INK)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_select_box.add_child(header)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 24)
	_select_box.add_child(row)
	for i in CharacterDB.ORDER.size():
		var id: StringName = CharacterDB.ORDER[i]
		var def := CharacterDB.get_character(id)
		var card := Button.new()
		card.custom_minimum_size = Vector2(210, 260)
		card.toggle_mode = true
		card.pressed.connect(_select.bind(i))
		row.add_child(card)
		_cards.append(card)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(box)
		var hero := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = load(def.sheet)
		atlas.region = Rect2(0, 0, 16, 16)
		hero.texture = atlas
		hero.custom_minimum_size = Vector2(96, 96)
		hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hero.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(hero)
		_heroes.append(hero)
		var name_label := Label.new()
		name_label.text = "%s\n%s" % [def.name, def.title]
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_color_override(&"font_color", def.color)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name_label)
		var stats := Label.new()
		stats.text = "%d hearts%s\n%s" % [def.hearts, (" + %d armor" % def.armor) if def.armor > 0 else "", GunDB.get_gun(def.gun).name]
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats.add_theme_font_size_override(&"font_size", 14)
		stats.add_theme_color_override(&"font_color", Color("b3957f"))
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(stats)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override(&"font_size", 18)
	_select_box.add_child(_info)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 20)
	_select_box.add_child(buttons)
	_add_button(buttons, "Back", func() -> void:
		_select_box.hide()
		_title_box.show())
	_add_button(buttons, "Descend", _start_run)
	_select(0)


func _select(index: int) -> void:
	_selected = index
	for i in _cards.size():
		(_cards[i] as Button).set_pressed_no_signal(i == index)
	var def := CharacterDB.get_character(CharacterDB.ORDER[index])
	_info.text = def.perk


func _process(delta: float) -> void:
	_time += delta
	# The chosen hero walks in place; the others idle.
	for i in _heroes.size():
		var atlas := _heroes[i].texture as AtlasTexture
		var frame := int(_time * 8.0) % 4 if i == _selected and _select_box.visible else 0
		atlas.region = Rect2(0, frame * 16, 16, 16)


func _unhandled_input(event: InputEvent) -> void:
	if not _select_box.visible:
		return
	if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		_select(posmod(_selected - 1, _cards.size()))
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		_select(posmod(_selected + 1, _cards.size()))
	elif event.is_action_pressed(&"ui_accept"):
		_start_run()


func _continue() -> void:
	if Run.load_save():
		SceneFader.change_scene(GAME_SCENE, 0.6)


func _start_run() -> void:
	Run.delete_save()
	Run.start_new([CharacterDB.ORDER[_selected]])
	SceneFader.change_scene(GAME_SCENE, 0.6)
