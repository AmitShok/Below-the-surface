class_name OptionsMenu
extends CanvasLayer
## Options screen: Audio, Video and Crosshair tabs. Every control writes
## straight to the Settings autoload (applied and saved immediately). The
## crosshair tab has live previews that animate recoil and hit markers.

signal closed

const LABEL_COLOR := Color("94b0c2")
const SWATCHES := [
	Color("f4f4f4"), Color("73eff7"), Color("a7f070"), Color("ffcd75"),
	Color("ef7d57"), Color("ff77a8"), Color("c06ce8"), Color("41a6f6"),
]
const STYLE_LABELS := { "brackets": "Brackets", "round": "Round", "cross": "Cross", "chevrons": "Chevrons", "dot": "Dot" }
const CENTER_LABELS := { "none": "None", "dot": "Dot", "plus": "Plus", "ring": "Ring" }

var _was_paused := false
var _root := Control.new()
## Everything is laid out in world pixels (like every other menu) and scaled
## up by an integer, with the wood theme.
var _pix := Control.new()
var _tabs := TabContainer.new()
var _refreshers: Array[Callable] = []
var _previews: Array[ReticleView] = []
var _preview_time := 0.0
var _lit_label: Label
## Rebinding in progress: { "setting", "kind" ("key" / "pad"), "button" }.
var _capture := {}
var _aim_preview: Node2D
var _aim_preview_arrow: AimArrow
var _aim_preview_gun: Sprite2D
var _aim_preview_hero: Sprite2D


func _ready() -> void:
	# Above every screen that can open it (main menu / select UI use 20),
	# below the CRT pass (50) and the cursor (60).
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.hide()


func open() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	_refresh_all()
	_root.show()
	Sound.play(&"ui_open")
	_focus_first.call_deferred()


func close() -> void:
	_root.hide()
	get_tree().paused = _was_paused
	Sound.play(&"ui_back")
	closed.emit()


func is_open() -> bool:
	return _root.visible


## Gamepad: d-pad / stick moves between rows, left/right changes sliders
## and colours, A toggles / opens, LB / RB (or Q / E) switch tabs, B or
## Start goes back.
func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if not _capture.is_empty():
		_capture_input(event)
		return
	# An open dropdown handles its own input (B closes just the dropdown).
	var focus := _root.get_viewport().gui_get_focus_owner()
	if focus is OptionButton and (focus as OptionButton).get_popup().visible:
		return
	var tab_step := 0
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			tab_step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			tab_step = 1
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q:
			tab_step = -1
		elif event.physical_keycode == KEY_E:
			tab_step = 1
	if tab_step != 0:
		_tabs.current_tab = posmod(_tabs.current_tab + tab_step, _tabs.get_tab_count())
		Sound.play(&"ui_hover")
		_focus_first.call_deferred()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if is_open():
		get_viewport().set_input_as_handled()


## Focus the first control on the current tab (gamepad / keyboard).
func _focus_first() -> void:
	var page := _tabs.get_current_tab_control()
	if page == null:
		return
	var stack: Array[Node] = [page]
	while not stack.is_empty():
		var node: Node = stack.pop_front()
		if node is Control and node != page and (node as Control).focus_mode == Control.FOCUS_ALL and (node as Control).is_visible_in_tree():
			(node as Control).grab_focus()
			return
		# Depth-first, in reading order.
		var children: Array[Node] = node.get_children()
		children.append_array(stack)
		stack = children


func _process(delta: float) -> void:
	if not is_open():
		return
	_highlight_focused_row()
	_animate_aim_preview(delta)
	# Preview animation: a burst of three shots, a hit marker, then rest.
	_preview_time += delta
	var cycle := fmod(_preview_time, 1.6)
	for i in _previews.size():
		var view := _previews[i]
		var recoil := 0.0
		if Settings.value(&"crosshair_recoil"):
			for shot in 3:
				var t := cycle - shot * 0.12
				if t >= 0.0:
					recoil = maxf(recoil, 2.5 * exp(-t * 10.0) * (1.0 + shot * 0.3))
		var breathe := 1.0 if bool(Settings.value(&"crosshair_breathe")) and sin(_preview_time * 3.2) > 0.6 else 0.0
		view.extra_gap = roundf(recoil + breathe)
		view.pulse = cycle < 0.3 and fmod(cycle, 0.12) < 0.06
		var on_target: bool = i == 1 and bool(Settings.value(&"crosshair_react"))
		view.color = Settings.value(&"crosshair_target_color") if on_target else Settings.value(&"crosshair_color")
		if cycle > 0.05 and cycle < 0.06 + delta:
			view.show_hit(i == 1)


# --- Layout -------------------------------------------------------------------

func _build() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.051, 0.055, 0.086, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_pix.theme = Wood.theme()
	_root.add_child(_pix)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pix.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(364, 200)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 3)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := _label("OPTIONS", 34, Color("ffcd75"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var hint := _label("[Esc] / B back     [Q] [E] / LB RB tabs", 14, LABEL_COLOR)
	hint.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(hint)

	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override(&"font_size", 8)
	# Tab switching is LB / RB; d-pad up from the first row should not land
	# on the tab bar.
	_tabs.get_tab_bar().focus_mode = Control.FOCUS_NONE
	vbox.add_child(_tabs)
	_build_audio()
	_build_video()
	_build_crosshair()
	_build_aim()
	_build_access()
	_build_controls()

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override(&"separation", 4)
	vbox.add_child(footer)
	var reset := Wood.button("RESET TAB", func() -> void:
		Settings.reset_section(["audio", "video", "crosshair", "aim", "access", "controls"][_tabs.current_tab])
		_refresh_all(), 60)
	footer.add_child(reset)
	var back := Wood.button("BACK", close, 44)
	footer.add_child(back)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _page(tab_name: String) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 4)
	scroll.add_child(margin)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 3)
	margin.add_child(grid)
	return grid


func _build_audio() -> void:
	var grid := _page("Audio")
	_slider(grid, "Master volume", &"master_volume", 0.0, 1.0, 0.05, _percent)
	_slider(grid, "Music", &"music_volume", 0.0, 1.0, 0.05, _percent)
	_slider(grid, "Sound effects", &"sfx_volume", 0.0, 1.0, 0.05, _percent)
	_slider(grid, "Interface", &"ui_volume", 0.0, 1.0, 0.05, _percent)
	_slider(grid, "Ambience", &"ambience_volume", 0.0, 1.0, 0.05, _percent)
	_toggle(grid, "Mute all", &"muted")


func _build_video() -> void:
	var grid := _page("Video")
	_toggle(grid, "Fullscreen", &"fullscreen")
	_toggle(grid, "V-Sync", &"vsync")
	_toggle(grid, "CRT effect", &"crt_enabled")
	_slider(grid, "CRT strength", &"crt_strength", 0.2, 1.0, 0.05, _percent)
	_slider(grid, "Screen shake", &"shake_strength", 0.0, 1.5, 0.05, _percent)
	_toggle(grid, "Hit-stop (impact freeze)", &"hit_stop")
	_toggle(grid, "Damage numbers", &"damage_numbers")


func _build_crosshair() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Crosshair"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_tabs.add_child(scroll)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 8)
	scroll.add_child(row)

	var margin := MarginContainer.new()
	for side in [&"margin_left", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 4)
	row.add_child(margin)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 3)
	margin.add_child(grid)
	_choice(grid, "Style", &"crosshair_style", STYLE_LABELS)
	_slider(grid, "Size", &"crosshair_size", 1.0, 6.0, 1.0, func(v: float) -> String: return "x%d" % roundi(v))
	_color(grid, "Colour", &"crosshair_color")
	_choice(grid, "Centre", &"crosshair_center", CENTER_LABELS)
	_slider(grid, "Opacity", &"crosshair_opacity", 0.3, 1.0, 0.05, _percent)
	_toggle(grid, "Change colour on target", &"crosshair_react")
	_color(grid, "Target colour", &"crosshair_target_color")
	_toggle(grid, "Spin", &"crosshair_spin")
	_slider(grid, "Spin speed", &"crosshair_spin_speed", 30.0, 360.0, 10.0, func(v: float) -> String: return "%d deg/s" % roundi(v))
	_toggle(grid, "Breathing", &"crosshair_breathe")
	_toggle(grid, "Recoil kick", &"crosshair_recoil")
	_toggle(grid, "Hit marker", &"crosshair_hit_marker")

	var previews := VBoxContainer.new()
	previews.add_theme_constant_override(&"separation", 4)
	previews.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(previews)
	previews.add_child(_label("PREVIEW", 15, Color("ffcd75")))
	for caption in ["Aiming", "On target"]:
		previews.add_child(_preview_box(caption))


func _preview_box(caption: String) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(72, 46)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("38734f")  # arena grass, so colours read in context
	style.border_color = Color("1a1c2c")
	style.set_border_width_all(1)
	box.add_theme_stylebox_override(&"panel", style)
	var holder := Control.new()
	holder.clip_contents = true
	box.add_child(holder)
	var view := ReticleView.new()
	# The crosshair is drawn in screen pixels: undo the menu's pixel scale.
	view.scale = Vector2.ONE / maxf(1.0, _pixel_scale())
	holder.add_child(view)
	holder.resized.connect(func() -> void: view.position = (holder.size * 0.5).round())
	_previews.append(view)
	var label := _label(caption, 13, Color("f4f4f4"))
	label.position = Vector2(3, 1)
	holder.add_child(label)
	return box


# --- Controls -----------------------------------------------------------------

func _row_label(grid: GridContainer, text: String) -> void:
	var label := _label(text, 17, Color("f4f4f4"))
	label.custom_minimum_size.x = 88
	grid.add_child(label)


func _slider(grid: GridContainer, text: String, key: StringName, low: float, high: float, step: float, format: Callable) -> void:
	_row_label(grid, text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size = Vector2(74, 11)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := _label("", 16, LABEL_COLOR)
	readout.custom_minimum_size.x = 30
	slider.value_changed.connect(func(v: float) -> void:
		readout.text = format.call(v)
		var stored = Settings.value(key)
		Settings.set_value(key, roundi(v) if stored is int else v))
	row.add_child(slider)
	row.add_child(readout)
	grid.add_child(row)
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(float(Settings.value(key)))
		readout.text = format.call(slider.value))


func _toggle(grid: GridContainer, text: String, key: StringName) -> void:
	_row_label(grid, text)
	var check := CheckButton.new()
	check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	check.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	grid.add_child(check)
	_refreshers.append(func() -> void: check.set_pressed_no_signal(bool(Settings.value(key))))


func _choice(grid: GridContainer, text: String, key: StringName, labels: Dictionary) -> void:
	_row_label(grid, text)
	var option := OptionButton.new()
	option.custom_minimum_size.x = 74
	# Same width for every dropdown (they would grow to their longest item).
	option.fit_to_longest_item = false
	option.clip_text = true
	option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	option.add_theme_font_size_override(&"font_size", 8)
	option.get_popup().add_theme_font_size_override(&"font_size", 8)
	var ids: Array = labels.keys()
	for id in ids:
		option.add_item(labels[id])
	option.item_selected.connect(func(index: int) -> void: Settings.set_value(key, ids[index]))
	grid.add_child(option)
	_refreshers.append(func() -> void: option.select(maxi(0, ids.find(Settings.value(key)))))


func _color(grid: GridContainer, text: String, key: StringName) -> void:
	_row_label(grid, text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 2)
	var swatches: Array[Button] = []
	for swatch_color in SWATCHES:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(8, 8)
		swatch.focus_mode = Control.FOCUS_ALL
		swatch.tooltip_text = "#" + swatch_color.to_html(false)
		for state in [&"normal", &"hover", &"pressed", &"focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = swatch_color
			style.set_border_width_all(1)
			style.border_color = Color("1a1c2c") if state == &"normal" else Color("f4f4f4")
			swatch.add_theme_stylebox_override(state, style)
		swatch.pressed.connect(func() -> void: Settings.set_value(key, swatch_color))
		row.add_child(swatch)
		swatches.append(swatch)
	var picker := ColorPickerButton.new()
	# The colour picker popup is mouse-only; pads use the swatches.
	picker.focus_mode = Control.FOCUS_CLICK
	picker.custom_minimum_size = Vector2(14, 8)
	picker.edit_alpha = false
	picker.tooltip_text = "Custom colour"
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.set_border_width_all(1)
		frame.border_color = Color("f4f4f4") if state == &"hover" else Color("566c86")
		frame.set_content_margin_all(1)
		picker.add_theme_stylebox_override(state, frame)
	picker.color_changed.connect(func(c: Color) -> void: Settings.set_value(key, c))
	row.add_child(picker)
	grid.add_child(row)
	_refreshers.append(func() -> void:
		var current: Color = Settings.value(key)
		picker.color = current
		for i in swatches.size():
			swatches[i].modulate = Color.WHITE if SWATCHES[i].is_equal_approx(current) else Color(1, 1, 1, 0.55))
	Fx.link(self, Settings.changed, func(changed_key: StringName) -> void:
		if changed_key == key:
			_refresh_all())


func _refresh_all() -> void:
	for refresh in _refreshers:
		refresh.call()


func _percent(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _label(text: String, font_size: int, color: Color) -> Label:
	# Pixel font: titles 16, everything else 8 (old sizes map onto these).
	return Wood.label(text, 16 if font_size >= 30 else 8, color, HORIZONTAL_ALIGNMENT_LEFT)


## The row whose control has focus gets a gold, arrowed label (so pad
## players always see where they are).
func _highlight_focused_row() -> void:
	var focus := _root.get_viewport().gui_get_focus_owner()
	var label: Label = null
	var node: Node = focus
	while node and node != _root:
		var parent := node.get_parent()
		if parent is GridContainer:
			var index := node.get_index()
			if index > 0 and parent.get_child(index - 1) is Label:
				label = parent.get_child(index - 1)
			break
		node = parent
	if label == _lit_label:
		return
	if _lit_label and is_instance_valid(_lit_label):
		_lit_label.text = _lit_label.text.trim_prefix("> ")
		_lit_label.add_theme_color_override(&"font_color", Color("f4f4f4"))
	_lit_label = label
	if label:
		label.text = "> " + label.text
		label.add_theme_color_override(&"font_color", Color("ffcd75"))


# --- Aim arrow tab ---------------------------------------------------------------

func _build_aim() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Aim"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_tabs.add_child(scroll)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 8)
	scroll.add_child(row)
	var margin := MarginContainer.new()
	for side in [&"margin_left", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 4)
	row.add_child(margin)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 3)
	margin.add_child(grid)
	_choice(grid, "Style", &"aim_style", AimArrow.STYLE_LABELS)
	_choice(grid, "Centre on", &"aim_anchor", AimArrow.ANCHOR_LABELS)
	_slider(grid, "Distance", &"aim_distance", 6.0, 40.0, 1.0, func(v: float) -> String: return "%d px" % roundi(v))
	_slider(grid, "Size", &"aim_size", 1.0, 3.0, 1.0, func(v: float) -> String: return "x%d" % roundi(v))
	_slider(grid, "Thickness", &"aim_thickness", 1.0, 3.0, 1.0, func(v: float) -> String: return "%d px" % roundi(v))
	_choice(grid, "Colour from", &"aim_color_mode", AimArrow.COLOR_MODE_LABELS)
	_color(grid, "Custom colour", &"aim_color")
	_slider(grid, "Opacity", &"aim_opacity", 0.2, 1.0, 0.05, _percent)
	_toggle(grid, "Dark outline", &"aim_outline")
	_toggle(grid, "Dotted guide line", &"aim_trail")
	_toggle(grid, "Kick when firing", &"aim_pulse")
	_toggle(grid, "Show for mouse players too", &"aim_mouse")

	var previews := VBoxContainer.new()
	previews.add_theme_constant_override(&"separation", 4)
	previews.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(previews)
	previews.add_child(_label("PREVIEW", 15, Color("ffcd75")))
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(64, 64)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("3b3643")
	style.border_color = Color("1a1c2c")
	style.set_border_width_all(1)
	box.add_theme_stylebox_override(&"panel", style)
	previews.add_child(box)
	var holder := Control.new()
	holder.clip_contents = true
	box.add_child(holder)
	# A hero with a gun, aiming around in a slow circle (4x scale).
	_aim_preview = Node2D.new()
	_aim_preview.scale = Vector2(4, 4) / 3.0
	holder.add_child(_aim_preview)
	holder.resized.connect(func() -> void: _aim_preview.position = (holder.size * 0.5 + Vector2(0, 8)).round())
	_aim_preview_hero = Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load(CharacterDB.get_character(&"ninja").sheet)
	atlas.region = Rect2(0, 0, 16, 16)
	_aim_preview_hero.texture = atlas
	_aim_preview_hero.offset = Vector2(0, -8)
	_aim_preview.add_child(_aim_preview_hero)
	_aim_preview_gun = Sprite2D.new()
	_aim_preview_gun.texture = GunDB.icon(&"kunai_pistol")
	_aim_preview_gun.centered = false
	var grip: Array = GunDB.get_gun(&"kunai_pistol").grip
	_aim_preview_gun.offset = -Vector2(grip[0], grip[1])
	_aim_preview.add_child(_aim_preview_gun)
	_aim_preview_arrow = AimArrow.new()
	_aim_preview_arrow.standalone = false
	_aim_preview_arrow.hero_color = CharacterDB.get_character(&"ninja").color
	_aim_preview.add_child(_aim_preview_arrow)
	previews.add_child(_label("For gamepads", 13, LABEL_COLOR))


func _animate_aim_preview(delta: float) -> void:
	if _aim_preview == null or not _aim_preview.is_visible_in_tree():
		return
	var angle := fmod(_preview_time * 0.9, TAU)
	var aim := Vector2.from_angle(angle)
	var shoulder := Vector2(0, -6)
	# Same maths as Gun: held HOLD_DISTANCE out along the aim, flipped left.
	_aim_preview_gun.position = shoulder + aim * Gun.HOLD_DISTANCE
	_aim_preview_gun.rotation = angle
	_aim_preview_gun.scale.y = -1.0 if aim.x < 0.0 else 1.0
	_aim_preview_gun.z_index = -1 if aim.y < -0.5 else 1
	var frame: int = [0, 3, 1, 2][posmod(roundi(angle / (PI * 0.5)), 4)]
	(_aim_preview_hero.texture as AtlasTexture).region = Rect2(frame * 16, 0, 16, 16)
	var anchor: Vector2 = _aim_preview_gun.transform * (_aim_preview_gun.texture.get_size() * 0.5 + _aim_preview_gun.offset)
	match String(Settings.value(&"aim_anchor")):
		"muzzle":
			var data := GunDB.get_gun(&"kunai_pistol")
			anchor = _aim_preview_gun.transform * (Vector2(data.muzzle[0], data.muzzle[1]) + _aim_preview_gun.offset)
		"player":
			anchor = Vector2(0, -8)
	var firing := fmod(_preview_time, 1.6) < 0.4 and fmod(_preview_time, 0.2) < delta * 1.5
	_aim_preview_arrow.update_aim(anchor, aim, firing, delta)


## Integer pixel scale that fits the 384x216 layout in the window.
func _pixel_scale() -> float:
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1152, 648)
	return maxf(1.0, floorf(minf(size.x / 384.0, size.y / 216.0)))


func _fit() -> void:
	var s := _pixel_scale()
	_pix.scale = Vector2.ONE * s
	_pix.size = get_viewport().get_visible_rect().size / s
	for child in _pix.get_children():
		if child is Control:
			(child as Control).size = _pix.size
	for view in _previews:
		view.scale = Vector2.ONE / s


# --- Access tab --------------------------------------------------------------------

func _build_access() -> void:
	var grid := _page("Access")
	_choice(grid, "Gore", &"gore", { "full": "Full", "reduced": "Reduced", "off": "Off" })
	_slider(grid, "Screen flashes", &"flash_strength", 0.0, 1.0, 0.1, _percent)
	_choice(grid, "Rarity colours", &"colorblind", { "off": "Normal", "on": "Colourblind" })
	_toggle(grid, "Large HUD", &"large_hud")
	_slider(grid, "Screen shake", &"shake_strength", 0.0, 1.5, 0.05, _percent)


# --- Controls tab ------------------------------------------------------------------

## [label, keyboard action, gamepad binding (or "")].
const BINDINGS := [
	["Move up", "move_up", ""], ["Move down", "move_down", ""],
	["Move left", "move_left", ""], ["Move right", "move_right", ""],
	["Roll", "roll", "roll"], ["Bomb", "bomb", "bomb"],
	["Active item", "active_item", "active"], ["Reload", "reload", "reload"],
	["Swap gun", "swap_gun", ""], ["Map", "map", ""],
	["Build", "build", "build"], ["Ping", "ping", "ping"],
]


func _build_controls() -> void:
	var grid := _page("Controls")
	var head_a := _label("", 8, LABEL_COLOR)
	grid.add_child(head_a)
	var heads := HBoxContainer.new()
	heads.add_theme_constant_override(&"separation", 4)
	for text in ["KEYBOARD", "CONTROLLER"]:
		var head := _label(text, 8, LABEL_COLOR)
		head.custom_minimum_size.x = 56
		heads.add_child(head)
	grid.add_child(heads)
	for entry in BINDINGS:
		_row_label(grid, entry[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 4)
		row.add_child(_bind_button("key_" + String(entry[1]), "key"))
		if String(entry[2]) != "":
			row.add_child(_bind_button("pad_" + String(entry[2]), "pad"))
		else:
			var fixed := _label("stick", 8, Color("695953")) if entry[1].begins_with("move") else _label("-", 8, Color("695953"))
			fixed.custom_minimum_size.x = 56
			row.add_child(fixed)
		grid.add_child(row)
	var note := _label("Click a binding, then press the new key or button. Esc / Start cancels.", 8, Color("8e7c73"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 116
	grid.add_child(_label("", 8, LABEL_COLOR))
	grid.add_child(note)


func _bind_button(setting: String, kind: String) -> Button:
	var button := Wood.button("", func() -> void: pass, 56)
	button.pressed.connect(func() -> void:
		_capture = { "setting": setting, "kind": kind, "button": button }
		button.text = "PRESS..." if kind == "key" else "PRESS A BUTTON")
	_refreshers.append(func() -> void:
		button.text = Controls.binding_name(StringName(setting)))
	return button


func _capture_input(event: InputEvent) -> void:
	var button: Button = _capture.button
	var setting := StringName(_capture.setting)
	if _capture.kind == "key" and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode != KEY_ESCAPE:
			Settings.set_value(setting, int(event.physical_keycode))
			Sound.play(&"ui_click")
		_end_capture()
	elif _capture.kind == "pad" and event is InputEventJoypadButton and event.pressed:
		if event.button_index != JOY_BUTTON_START:
			Settings.set_value(setting, int(event.button_index))
			Sound.play(&"ui_click")
		_end_capture()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		_end_capture()
	get_viewport().set_input_as_handled()
	if is_instance_valid(button):
		button.text = Controls.binding_name(setting)


func _end_capture() -> void:
	_capture = {}
	_refresh_all()
