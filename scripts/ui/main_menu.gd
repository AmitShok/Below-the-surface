extends Control
## Title screen, hero select (solo + couch co-op) and the online lobby.
##
## Everything is laid out in world pixels (384x216, scaled 3x) over a live
## diorama of a dungeon room: torches flicker, monsters wander, heroes dash
## past, dust drifts, fog rolls and the scene parallaxes with the mouse.
## The title letters wave and shimmer.
##
## Couch co-op: P1 plays on keyboard + mouse; anyone pressing A / Start on
## a gamepad joins as the next player (up to 4). Each player browses heroes
## with left/right and readies up; when everyone is ready, the run starts.

const GAME_SCENE := "res://scenes/game.tscn"
const SCALE := 3.0
const TITLE := "BELOW THE SURFACE"

enum Mode { SOLO, COUCH, ONLINE }

var _root := Control.new()
var _diorama: Diorama
var _title_box := Control.new()
var _letters: Array[Label] = []
var _menu := VBoxContainer.new()
var _menu_panel: NinePatchRect
var _footer: Label
var _heroes_screen := Control.new()
var _heroes_row := HBoxContainer.new()
var _heroes_header: Label
var _heroes_hint: Label
var _perk_line: Label
var _descent_line: Label
var _descent_rule: Label
var _cards: Array[HeroCard] = []
var _online_screen := Control.new()
var _lobby_screen := Control.new()
var _lobby_row := HBoxContainer.new()
var _lobby_status: Label
var _start_button: Button
var _copy_button: Button
var _name_edit := LineEdit.new()
var _ip_edit := LineEdit.new()
var _online_status: Label
var _options: OptionsMenu
var _codex: Codex
var _mode := Mode.SOLO
var _time := 0.0
var _stick_cooldown := {}
var _leaving := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_diorama = Diorama.new()
	_root.add_child(_diorama)
	_build_title()
	_build_menu()
	_build_heroes_screen()
	_build_online_screen()
	_build_lobby_screen()
	_options = OptionsMenu.new()
	add_child(_options)
	_options.closed.connect(_show_title)
	_codex = Codex.new()
	_root.add_child(_codex)
	_codex.closed.connect(_show_title)
	get_viewport().size_changed.connect(_fit)
	_fit()
	Net.lobby_changed.connect(_refresh_lobby)
	Fx.link(self, Controls.device_changed, func(_pad: bool) -> void:
		if _heroes_hint:
			_heroes_hint.text = _hero_hint())
	Fx.link(self, Net.connected, func() -> void: _online_status.text = "CONNECTED!")
	Fx.link(self, Net.connection_failed, func(reason: String) -> void:
		_online_status.text = reason.to_upper()
		_show_screen(_online_screen))
	Fx.link(self, Net.disconnected, func(reason: String) -> void:
		_online_status.text = reason.to_upper()
		_show_screen(_online_screen))
	Sound.play_music(&"menu")
	Sound.set_ambience(0.25)
	if Net.is_online():
		_mode = Mode.ONLINE
		_show_lobby()
	else:
		_show_title()
	_intro()


func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	_root.scale = Vector2.ONE * SCALE
	_root.size = size / SCALE
	var w := _root.size.x
	var h := _root.size.y
	_diorama.position = Vector2((w - Geo.ROOM_W) * 0.5, (h - Geo.ROOM_H) * 0.5)
	_title_box.position = Vector2(0, 22)
	_title_box.size = Vector2(w, 40)
	_layout_title()
	_menu.size = Vector2(104, 0)
	var menu_h := _menu.get_combined_minimum_size().y
	_menu.position = Vector2((w - 104) * 0.5, minf(78.0, h - menu_h - 22.0))
	_menu_panel.position = _menu.position - Vector2(10, 7)
	_menu_panel.size = Vector2(124, menu_h + 14)
	_footer.position = Vector2(0, h - 12)
	_footer.size = Vector2(w, 10)
	_footer.text = _footer_text()
	for screen in [_heroes_screen, _online_screen, _lobby_screen]:
		screen.size = Vector2(w, h)
		screen.position = Vector2((w - 384.0) * 0.5, (h - 216.0) * 0.5)
	if _codex:
		_codex.position = Vector2((w - 384.0) * 0.5, (h - 216.0) * 0.5)


# --- Title ---------------------------------------------------------------------------

func _build_title() -> void:
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_box)
	for ch in TITLE:
		var letter := Wood.label(ch, 24, Wood.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		letter.add_theme_constant_override(&"shadow_offset_x", 3)
		letter.add_theme_constant_override(&"shadow_offset_y", 3)
		_title_box.add_child(letter)
		_letters.append(letter)
	var tagline := Wood.label("every floor goes deeper.  every floor gets darker.", 8, Wood.MUTED)
	tagline.name = "Tagline"
	_title_box.add_child(tagline)


func _layout_title() -> void:
	var font := get_theme_default_font()
	var widths: Array[float] = []
	var total := 0.0
	for letter in _letters:
		var w := font.get_string_size(letter.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x if letter.text != " " else 9.0
		widths.append(w)
		total += w
	var x := (_title_box.size.x - total) * 0.5
	for i in _letters.size():
		_letters[i].position = Vector2(x, 0)
		_letters[i].size = Vector2(widths[i] + 3, 30)
		_letters[i].set_meta(&"x", x)
		x += widths[i]
	var tagline := _title_box.get_node("Tagline") as Label
	tagline.position = Vector2(0, 31)
	tagline.size = Vector2(_title_box.size.x, 10)


func _intro() -> void:
	for i in _letters.size():
		var letter := _letters[i]
		letter.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(0.04 * i)
		tween.tween_property(letter, "modulate:a", 1.0, 0.15)
	_menu.modulate.a = 0.0
	create_tween().tween_property(_menu, "modulate:a", 1.0, 0.5).set_delay(0.6)


func _build_menu() -> void:
	_menu_panel = Wood.panel("nine_path_bg_2")
	_menu_panel.modulate = Color(1, 1, 1, 0.92)
	_root.add_child(_menu_panel)
	_menu.add_theme_constant_override(&"separation", 1)
	_root.add_child(_menu)
	_footer = Wood.label("", 8, Color("8e7c73"))
	_root.add_child(_footer)
	if Run.has_save():
		_menu.add_child(Wood.button("CONTINUE  (F%d)" % Run.save_floor(), _continue, 104))
	_menu.add_child(Wood.button("SOLO RUN", func() -> void: _open_heroes(Mode.SOLO), 104))
	_menu.add_child(Wood.button("DAILY RUN", _start_daily, 104))
	_menu.add_child(Wood.button("COUCH CO-OP", func() -> void: _open_heroes(Mode.COUCH), 104))
	_menu.add_child(Wood.button("ONLINE CO-OP", func() -> void: _show_screen(_online_screen), 104))
	_menu.add_child(Wood.button("CODEX", func() -> void:
		_hide_all()
		_diorama.dim(true)
		_codex.open(), 104))
	_menu.add_child(Wood.button("OPTIONS", func() -> void:
		_hide_all()
		_options.open(), 104))
	_menu.add_child(Wood.button("QUIT", func() -> void: Sound.quit_game(), 104))


func _hide_all() -> void:
	_title_box.visible = false
	_menu.visible = false
	_menu_panel.visible = false
	_footer.visible = false
	if _codex:
		_codex.visible = false
	for screen in [_heroes_screen, _online_screen, _lobby_screen]:
		screen.visible = false


func _show_title() -> void:
	_hide_all()
	_title_box.visible = true
	_menu.visible = true
	_menu_panel.visible = true
	_footer.visible = true
	_footer.text = _footer_text()
	_diorama.dim(false)
	(_menu.get_child(0) as Control).grab_focus.call_deferred()


func _show_screen(screen: Control) -> void:
	_hide_all()
	screen.visible = true
	_diorama.dim(true)
	screen.modulate.a = 0.0
	create_tween().tween_property(screen, "modulate:a", 1.0, 0.2)


# --- Hero select (solo + couch) ---------------------------------------------------------

func _build_heroes_screen() -> void:
	_heroes_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_heroes_screen)
	_heroes_header = Wood.label("CHOOSE YOUR HERO", 16, Wood.GOLD)
	_heroes_header.position = Vector2(0, 6)
	_heroes_header.size = Vector2(384, 18)
	_heroes_screen.add_child(_heroes_header)
	# Descent selector (only once Descent 1 is unlocked by a win).
	_descent_line = Wood.label("", 8, Color("e0394c"))
	_descent_line.position = Vector2(0, 191)
	_descent_line.size = Vector2(384, 10)
	_descent_line.mouse_filter = Control.MOUSE_FILTER_STOP
	_descent_line.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_change_descent(1 if event.button_index == MOUSE_BUTTON_LEFT else -1))
	_heroes_screen.add_child(_descent_line)
	_descent_rule = Wood.label("", 8, Wood.MUTED)
	_descent_rule.visible = false
	_heroes_screen.add_child(_descent_rule)
	_heroes_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_heroes_row.add_theme_constant_override(&"separation", 3)
	_heroes_row.position = Vector2(0, 28)
	_heroes_row.size = Vector2(384, HeroCard.SIZE.y)
	_heroes_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heroes_screen.add_child(_heroes_row)
	for i in 4:
		var card := HeroCard.new()
		card.slot = i
		card.changed.connect(_update_perk)
		card.ready_changed.connect(func(_r: bool) -> void: _check_all_ready())
		_heroes_row.add_child(card)
		card.set_hero(i)
		_cards.append(card)
	_perk_line = Wood.label("", 8, Wood.TEXT)
	_perk_line.position = Vector2(0, 181)
	_perk_line.size = Vector2(384, 10)
	_heroes_screen.add_child(_perk_line)
	_heroes_hint = Wood.label("", 8, Wood.MUTED)
	_heroes_hint.position = Vector2(64, 202)
	_heroes_hint.size = Vector2(316, 10)
	_heroes_screen.add_child(_heroes_hint)
	var back := Wood.button("BACK", _show_title, 52)
	back.position = Vector2(6, 200)
	_heroes_screen.add_child(back)


func _open_heroes(mode: Mode) -> void:
	_mode = mode
	_leaving = false
	for i in _cards.size():
		var card := _cards[i]
		card.interactive = true
		card.player_label = ""
		card.visible = mode == Mode.COUCH or i == 0
		card.set_joined(i == 0, -1 if i == 0 else 99)
	_heroes_header.text = "CHOOSE YOUR HERO" if mode == Mode.SOLO else "COUCH CO-OP"
	_heroes_hint.text = _hero_hint()
	_refresh_descent()
	_update_perk()
	_show_screen(_heroes_screen)


func _update_perk() -> void:
	_perk_line.text = ("???" if _cards[0].is_locked() else String(CharacterDB.get_character(_cards[0].hero_id()).perk).to_upper()) if _mode == Mode.SOLO else ""


func _check_all_ready() -> void:
	var joined := 0
	for card in _cards:
		if card.joined and card.visible:
			joined += 1
			if not card.is_ready:
				return
	if joined > 0:
		_start_local_run()


func _start_local_run() -> void:
	if _leaving:
		return
	_leaving = true
	var entries := []
	for card in _cards:
		if card.joined and card.visible:
			entries.append({ "character": String(card.hero_id()), "device": card.device, "peer": 1, "name": "" })
	Run.delete_save()
	Run.start_new(entries)
	Sound.play(&"item_pick")
	await get_tree().create_timer(0.45).timeout
	SceneFader.change_scene(GAME_SCENE, 0.6)


func _card_for_device(device: int) -> HeroCard:
	for card in _cards:
		if card.joined and card.device == device and card.visible:
			return card
	return null


func _input(event: InputEvent) -> void:
	if _heroes_screen.visible:
		_heroes_input(event)
	elif _lobby_screen.visible:
		_lobby_input(event)


func _heroes_input(event: InputEvent) -> void:
	# Descent level: W / S or up / down (keyboard), d-pad up / down (any pad).
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_W, KEY_S, KEY_UP, KEY_DOWN]:
		_change_descent(1 if event.physical_keycode in [KEY_W, KEY_UP] else -1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN] and _descent_max() > 0:
		_change_descent(1 if event.button_index == JOY_BUTTON_DPAD_UP else -1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var card := _cards[0]
		match event.physical_keycode:
			KEY_A, KEY_LEFT:
				card.browse(-1)
			KEY_D, KEY_RIGHT:
				card.browse(1)
			KEY_Q:
				card.cycle_skin(1)
			KEY_E:
				card.cycle_finish(1)
			KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
				card.set_ready(not card.is_ready)
			KEY_ESCAPE:
				if card.is_ready:
					card.set_ready(false)
				else:
					_show_title()
			_:
				return
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		var device: int = event.device
		var card := _card_for_device(device)
		if card == null:
			if _mode == Mode.SOLO:
				card = _cards[0]
			elif event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
				for slot in _cards:
					if not slot.joined:
						slot.set_joined(true, device)
						break
				get_viewport().set_input_as_handled()
				return
			else:
				return
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
				card.browse(-1)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
				card.browse(1)
			JOY_BUTTON_X:
				card.cycle_skin(1)
			JOY_BUTTON_Y:
				card.cycle_finish(1)
			JOY_BUTTON_A, JOY_BUTTON_START:
				card.set_ready(not card.is_ready)
			JOY_BUTTON_B:
				if card.is_ready:
					card.set_ready(false)
				elif card.slot > 0:
					card.set_joined(false, 99)
				else:
					_show_title()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X and absf(event.axis_value) > 0.6:
		var card := _card_for_device(event.device)
		if card == null and _mode == Mode.SOLO:
			card = _cards[0]
		if card and _time - float(_stick_cooldown.get(event.device, -1.0)) > 0.25:
			_stick_cooldown[event.device] = _time
			card.browse(1 if event.axis_value > 0.0 else -1)


# --- Online ----------------------------------------------------------------------------

func _build_online_screen() -> void:
	_online_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_online_screen)
	var panel := Wood.panel("nine_path_bg_2")
	panel.position = Vector2(96, 28)
	panel.size = Vector2(192, 162)
	_online_screen.add_child(panel)
	var header := Wood.label("ONLINE CO-OP", 16, Wood.GOLD)
	header.position = Vector2(0, 6)
	header.size = Vector2(384, 18)
	_online_screen.add_child(header)
	var box := VBoxContainer.new()
	box.position = Vector2(108, 36)
	box.size = Vector2(168, 150)
	box.add_theme_constant_override(&"separation", 3)
	_online_screen.add_child(box)
	box.add_child(Wood.label("YOUR NAME", 8, Wood.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	_style_edit(_name_edit, "Player")
	_name_edit.text = "Player"
	box.add_child(_name_edit)
	box.add_child(Wood.button("HOST A GAME", _host, 168))
	box.add_child(Wood.label("OR JOIN WITH A ROOM CODE", 8, Wood.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	_style_edit(_ip_edit, "XXXXX-XXXXX")
	_ip_edit.text = ""
	box.add_child(_ip_edit)
	box.add_child(Wood.button("JOIN", _join, 168))
	_online_status = Wood.label("", 8, Wood.GOLD)
	_online_status.custom_minimum_size = Vector2(168, 18)
	_online_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_online_status)
	var back := Wood.button("BACK", func() -> void:
		Net.leave()
		_show_title(), 52)
	back.position = Vector2(6, 200)
	_online_screen.add_child(back)


func _style_edit(edit: LineEdit, placeholder: String) -> void:
	edit.placeholder_text = placeholder
	edit.add_theme_font_size_override(&"font_size", 8)
	edit.custom_minimum_size = Vector2(168, 13)
	var style := StyleBoxTexture.new()
	style.texture = Wood.texture("nine_path_bg")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 4)
	style.content_margin_left = 4
	style.content_margin_right = 4
	edit.add_theme_stylebox_override(&"normal", style)
	edit.add_theme_stylebox_override(&"focus", style)
	edit.add_theme_color_override(&"font_color", Wood.TEXT)
	edit.add_theme_color_override(&"caret_color", Wood.GOLD)


func _host() -> void:
	Net.player_name = _name_edit.text.strip_edges() if _name_edit.text.strip_edges() != "" else "Host"
	var err := Net.host()
	if err != OK:
		_online_status.text = "COULD NOT HOST (PORT %d IN USE?)" % Net.DEFAULT_PORT
		return
	_mode = Mode.ONLINE
	_show_lobby()


func _join() -> void:
	Net.player_name = _name_edit.text.strip_edges() if _name_edit.text.strip_edges() != "" else "Guest"
	var err := Net.join(_ip_edit.text.strip_edges())
	if err != OK:
		_online_status.text = "THAT IS NOT A ROOM CODE"
		return
	_online_status.text = "CONNECTING..."
	_mode = Mode.ONLINE
	Net.connected.connect(_show_lobby, CONNECT_ONE_SHOT)


func _build_lobby_screen() -> void:
	_lobby_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lobby_screen)
	var header := Wood.label("ONLINE LOBBY", 16, Wood.GOLD)
	header.position = Vector2(0, 6)
	header.size = Vector2(384, 18)
	_lobby_screen.add_child(header)
	_lobby_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_lobby_row.add_theme_constant_override(&"separation", 3)
	_lobby_row.position = Vector2(0, 28)
	_lobby_row.size = Vector2(384, HeroCard.SIZE.y)
	_lobby_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_screen.add_child(_lobby_row)
	_lobby_status = Wood.label("", 8, Wood.MUTED)
	_lobby_status.position = Vector2(0, 183)
	_lobby_status.size = Vector2(384, 10)
	_lobby_screen.add_child(_lobby_status)
	_start_button = Wood.button("START RUN", func() -> void: Net.start_run(), 80)
	_start_button.position = Vector2(298, 200)
	_lobby_screen.add_child(_start_button)
	_copy_button = Wood.button("COPY CODE", func() -> void:
		var code: String = Net.room_code if Net.room_code != "" else Net.lan_code
		DisplayServer.clipboard_set(code)
		_lobby_status.text = "COPIED %s - SEND IT TO YOUR FRIENDS" % code
		Sound.play(&"ui_click"), 80)
	_copy_button.position = Vector2(152, 200)
	_lobby_screen.add_child(_copy_button)
	var leave := Wood.button("LEAVE", func() -> void:
		Net.leave()
		_show_screen(_online_screen), 52)
	leave.position = Vector2(6, 200)
	_lobby_screen.add_child(leave)


func _show_lobby() -> void:
	_show_screen(_lobby_screen)
	_refresh_lobby()


## One card per connected player; my own card is the interactive one.
func _refresh_lobby() -> void:
	if not Net.is_online() or not _lobby_screen.visible:
		return
	for child in _lobby_row.get_children():
		child.queue_free()
	var ids := Net.lobby.keys()
	ids.sort()
	for i in ids.size():
		var id: int = ids[i]
		var entry: Dictionary = Net.lobby[id]
		var card := HeroCard.new()
		card.slot = i
		card.player_label = String(entry.name).substr(0, 10).to_upper()
		var mine := id == Net.my_id()
		card.interactive = mine
		_lobby_row.add_child(card)
		card.set_hero(maxi(0, CharacterDB.ORDER.find(StringName(entry.character))))
		card.set_joined(true, -1 if mine else -2)
		if not mine:
			card.set_look(StringName(entry.get("skin", "classic")), StringName(entry.get("finish", "standard")))
		if mine:
			card.changed.connect(_send_lobby_pick)
			card.set_meta(&"mine", true)
	if Net.mode == Net.Mode.HOST:
		# Room codes: the internet one once the router opened, else the Wi-Fi one.
		if Net.room_code != "":
			_lobby_status.text = "%d/%d PLAYERS   ROOM CODE %s   (SAME WIFI %s)" % [ids.size(), Net.MAX_PLAYERS, Net.room_code, Net.lan_code]
		else:
			_lobby_status.text = "%d/%d PLAYERS   WIFI CODE %s   (OR VPN)" % [ids.size(), Net.MAX_PLAYERS, Net.lan_code]
		_start_button.visible = true
		_copy_button.visible = true
	else:
		_lobby_status.text = "%d/%d PLAYERS - WAITING FOR THE HOST" % [ids.size(), Net.MAX_PLAYERS]
		_start_button.visible = false
		_copy_button.visible = false


func _my_lobby_card() -> HeroCard:
	for child in _lobby_row.get_children():
		if child.has_meta(&"mine") and not child.is_queued_for_deletion():
			return child
	return null


func _send_lobby_pick() -> void:
	var card := _my_lobby_card()
	if card:
		Net.set_character(card.hero_id())


func _lobby_input(event: InputEvent) -> void:
	var card := _my_lobby_card()
	if card == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_A, KEY_LEFT:
				card.browse(-1)
			KEY_Q:
				card.cycle_skin(1)
			KEY_E:
				card.cycle_finish(1)
			KEY_D, KEY_RIGHT:
				card.browse(1)
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_DPAD_LEFT:
			card.browse(-1)
		elif event.button_index == JOY_BUTTON_DPAD_RIGHT:
			card.browse(1)
		elif event.button_index == JOY_BUTTON_X:
			card.cycle_skin(1)
		elif event.button_index == JOY_BUTTON_Y:
			card.cycle_finish(1)


func _continue() -> void:
	if Run.load_save():
		SceneFader.change_scene(GAME_SCENE, 0.6)


func _process(delta: float) -> void:
	_time += delta
	# Wavy, shimmering title.
	for i in _letters.size():
		var letter := _letters[i]
		letter.position = Vector2(float(letter.get_meta(&"x", 0.0)), sin(_time * 2.4 + i * 0.45) * 2.0)
		var warm := 0.5 + 0.5 * sin(_time * 1.3 - i * 0.3)
		letter.add_theme_color_override(&"font_color", Color("ffcb8d").lerp(Color("ef9597"), warm * 0.45))
	# Mouse parallax on the diorama.
	var mouse := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size - Vector2(0.5, 0.5)
	var home := Vector2((_root.size.x - Geo.ROOM_W) * 0.5, (_root.size.y - Geo.ROOM_H) * 0.5)
	_diorama.position = _diorama.position.lerp(home - mouse * 10.0, clampf(delta * 5.0, 0.0, 1.0))


## Live background: a dungeon room with life in it.
class Diorama extends Node2D:
	const MONSTERS := ["slime", "bat", "skull", "spider", "eye", "spirit", "mushroom"]
	var _walkers: Array = []   # [sprite, frames, dir, target, speed, flying]
	var _motes: Array = []
	var _torches: Array[AnimatedSprite2D] = []
	var _fog := Sprite2D.new()
	var _runner: Sprite2D
	var _runner_frames: Array = []
	var _runner_dir := 1.0
	var _runner_timer := 2.0
	var _time := 0.0
	var _dim_target := 1.0
	var _dim := 1.0

	func _ready() -> void:
		var image: Image = (load("res://assets/ninja/tiles/floors.png") as Texture2D).get_image()
		image.convert(Image.FORMAT_RGBA8)
		var tile := ImageTexture.create_from_image(image.get_region(Rect2i(Vector2i(20, 14) * 16, Vector2i(32, 32))))
		var floor_sprite := Sprite2D.new()
		floor_sprite.texture = tile
		floor_sprite.centered = false
		floor_sprite.region_enabled = true
		floor_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		floor_sprite.region_rect = Rect2(0, 0, Geo.ROOM_W + 200, Geo.ROOM_H + 120)
		floor_sprite.position = Vector2(-100, -60)
		floor_sprite.modulate = Color(0.4, 0.36, 0.42)
		add_child(floor_sprite)
		var walls := Sprite2D.new()
		walls.texture = Room.wall_texture(2)
		walls.centered = false
		walls.modulate = Color(0.75, 0.7, 0.7)
		add_child(walls)
		# The fire sheet (12 frames of 8x12) is a one-shot burst - ignite, burn,
		# die out; a torch loops only its steady burning frames, back and forth.
		var flame := SpriteFrames.new()
		flame.set_animation_speed(&"default", 9.0)
		var burst := SpriteSheetUtil.slice(load("res://assets/ninja/fx/fire_particle.png"), Vector2i(8, 12))
		for i in [3, 4, 5, 6, 7, 6, 5, 4]:
			flame.add_frame(&"default", burst[i])
		for x in [72.0, Geo.ROOM_W - 72.0]:
			var torch := AnimatedSprite2D.new()
			torch.sprite_frames = flame
			torch.play()
			# Out of step with each other, and both leaning towards the middle.
			torch.frame = randi() % flame.get_frame_count(&"default")
			torch.speed_scale = randf_range(0.85, 1.15)
			torch.flip_h = x > Geo.ROOM_W * 0.5
			torch.position = Vector2(x, 6)
			torch.scale = Vector2(1.4, 1.4)
			add_child(torch)
			_torches.append(torch)
		for i in 7:
			_add_walker(MONSTERS[i % MONSTERS.size()])
		for i in 40:
			_motes.append([Vector2(randf() * Geo.ROOM_W, randf() * Geo.ROOM_H), randf_range(2.0, 7.0), randf() * TAU])
		_fog.texture = load("res://assets/ninja/fx/fog.png")
		_fog.centered = false
		_fog.region_enabled = true
		_fog.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_fog.region_rect = Rect2(0, 0, Geo.ROOM_W, Geo.ROOM_H)
		_fog.modulate = Color(0.8, 0.85, 1.0, 0.025)
		add_child(_fog)

	func _add_walker(id: String) -> void:
		var def := EnemyDB.get_enemy(StringName(id))
		var sprite := Sprite2D.new()
		sprite.offset = Vector2(0, -8)
		var frames := []
		var sheet: Texture2D = load(def.sheet)
		for dir in 4:
			var list := []
			for row in 4:
				var atlas := AtlasTexture.new()
				atlas.atlas = sheet
				atlas.region = Rect2(dir * 16, row * 16, 16, 16)
				list.append(atlas)
			frames.append(list)
		sprite.position = Vector2(randf_range(40, Geo.ROOM_W - 40), randf_range(40, Geo.ROOM_H - 30))
		add_child(sprite)
		_walkers.append([sprite, frames, 0, sprite.position, randf_range(10, 22), def.get("flying", false)])

	func dim(on: bool) -> void:
		_dim_target = 0.45 if on else 0.75

	func _process(delta: float) -> void:
		_time += delta
		_dim = lerpf(_dim, _dim_target, clampf(delta * 4.0, 0.0, 1.0))
		modulate = Color(_dim, _dim, _dim)
		for torch in _torches:
			torch.modulate = Color(2.0, 1.5, 0.9) * (0.85 + 0.15 * sin(_time * 17.0 + torch.position.x))
		for walker in _walkers:
			var sprite: Sprite2D = walker[0]
			var to: Vector2 = walker[3] - sprite.position
			if to.length() < 3.0:
				walker[3] = Vector2(randf_range(40, Geo.ROOM_W - 40), randf_range(40, Geo.ROOM_H - 30))
			else:
				sprite.position += to.normalized() * float(walker[4]) * delta
				if absf(to.x) > absf(to.y):
					walker[2] = 3 if to.x > 0.0 else 2
				else:
					walker[2] = 0 if to.y > 0.0 else 1
			sprite.texture = walker[1][walker[2]][int(_time * 6.0 + sprite.position.x) % 4]
			if walker[5]:
				sprite.offset.y = -12.0 + sin(_time * 4.0 + sprite.position.y) * 2.0
		# A hero sprints across now and then.
		_runner_timer -= delta
		if _runner_timer <= 0.0 and _runner == null:
			_spawn_runner()
		if _runner:
			_runner.position.x += 95.0 * delta * _runner_dir
			_runner.texture = _runner_frames[int(_time * 12.0) % 4]
			if _runner.position.x > Geo.ROOM_W + 30 or _runner.position.x < -30:
				_runner.queue_free()
				_runner = null
				_runner_timer = randf_range(3.0, 6.0)
		_fog.region_rect.position += Vector2(5.0, 1.5) * delta
		queue_redraw()

	func _spawn_runner() -> void:
		var unlocked := CharacterDB.ORDER.filter(func(h: StringName) -> bool: return Profile.is_unlocked(h))
		var id: StringName = unlocked[randi() % unlocked.size()]
		var sheet: Texture2D = load(CharacterDB.get_character(id).sheet)
		_runner_dir = 1.0 if randf() < 0.5 else -1.0
		_runner_frames = []
		for row in 4:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2((3 if _runner_dir > 0.0 else 2) * 16, row * 16, 16, 16)
			_runner_frames.append(atlas)
		_runner = Sprite2D.new()
		_runner.offset = Vector2(0, -8)
		_runner.position = Vector2(-20.0 if _runner_dir > 0.0 else Geo.ROOM_W + 20.0, randf_range(150, 190))
		add_child(_runner)

	func _draw() -> void:
		# Dust motes drifting in the torchlight.
		for mote in _motes:
			var p: Vector2 = mote[0]
			p.y = fposmod(p.y - float(mote[1]) * _time, Geo.ROOM_H)
			p.x += sin(_time * 0.7 + float(mote[2])) * 6.0
			var a := 0.25 + 0.25 * sin(_time * 2.0 + float(mote[2]))
			draw_rect(Rect2(p.round(), Vector2.ONE), Color(1.0, 0.85, 0.6, a))


## "CODEX 12/84 FOUND  -  3/11 CHALLENGES" under the title menu.
func _footer_text() -> String:
	var total := ItemDB.ITEMS.size() + GunDB.GUNS.size() + TrinketDB.TRINKETS.size()
	var challenges := 0
	for challenge in ChallengeDB.CHALLENGES:
		if Profile.is_done(challenge.id):
			challenges += 1
	var text := "CODEX  %d / %d FOUND     CHALLENGES  %d / %d" % [Profile.found.size(), total, challenges, ChallengeDB.CHALLENGES.size()]
	var today := Profile.daily_best(Run.daily_date())
	if today > 0:
		text += "     DAILY BEST %d" % today
	return text


# --- Descent levels ---------------------------------------------------------------------

func _descent_max() -> int:
	return mini(Profile.count("descent_unlocked"), DescentDB.MAX)


func _change_descent(step: int) -> void:
	var top := _descent_max()
	if top <= 0:
		return
	Run.descent = clampi(Run.descent + step, 0, top)
	Sound.play(&"ui_hover")
	_refresh_descent()


func _refresh_descent() -> void:
	var top := _descent_max()
	Run.descent = clampi(Run.descent, 0, top)
	_descent_line.visible = top > 0
	_descent_rule.visible = false
	_descent_line.text = "< %s >   W/S" % DescentDB.level_name(Run.descent)
	_descent_line.add_theme_color_override(&"font_color", Color("e0394c") if Run.descent > 0 else Wood.MUTED)
	if Run.descent > 0:
		var rule := String(DescentDB.LEVELS[Run.descent].desc)
		_descent_line.text = "< D%d %s >  %s%s" % [Run.descent, String(DescentDB.LEVELS[Run.descent].name).to_upper(), rule, " (+ all below)" if Run.descent > 1 else ""]


## Today's daily run: same seed and hero for everyone, Normal difficulty.
func _start_daily() -> void:
	if _leaving:
		return
	_leaving = true
	Run.delete_save()
	Run.start_daily()
	Sound.play(&"ui_click")
	SceneFader.change_scene("res://scenes/game.tscn", 0.6)


## Hero-select help for the device in use.
func _hero_hint() -> String:
	if _mode != Mode.SOLO:
		return "PADS: A JOIN, X SKIN, Y GUN.  KEYS: Q SKIN, E GUN.  ALL READY = GO!"
	return "D-PAD HERO  X SKIN  Y GUN  A READY  B BACK" if Controls.using_pad else "A/D HERO  Q SKIN  E GUN  ENTER READY  ESC BACK"
