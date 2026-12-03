class_name Wood
extends RefCounted
## Pixel UI kit built from the Ninja Adventure "Theme Wood" (CC0). Menus
## are laid out in world pixels (384x216 at 3x) so panels, buttons, icons
## and the 8px font share the game's 1:1 pixel density.

const DIR := "res://assets/ninja/ui/wood/"
const INK := Color("0d1111")
const TEXT := Color("f2eaf1")
const MUTED := Color("b3957f")
const GOLD := Color("ffcb8d")

static var _styles := {}


static func texture(name: String) -> Texture2D:
	return load(DIR + name + ".png")


## A nine-patch panel (`name` = nine_path_panel, nine_path_bg_2 ...).
static func panel(name := "nine_path_bg_2", margin := 5) -> NinePatchRect:
	var rect := NinePatchRect.new()
	rect.texture = texture(name)
	rect.patch_margin_left = margin
	rect.patch_margin_top = margin
	rect.patch_margin_right = margin
	rect.patch_margin_bottom = margin
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func _style(name: String, margin := 3) -> StyleBoxTexture:
	if _styles.has(name):
		return _styles[name]
	var style := StyleBoxTexture.new()
	style.texture = texture(name)
	style.texture_margin_left = margin
	style.texture_margin_right = margin
	style.texture_margin_top = margin
	style.texture_margin_bottom = margin
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 1
	style.content_margin_bottom = 2
	_styles[name] = style
	return style


## Wooden button with hover/press juice and a pointer when focused.
static func button(text: String, action: Callable, width := 96.0) -> Button:
	var button := WoodButton.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 14)
	button.add_theme_font_size_override(&"font_size", 8)
	button.add_theme_stylebox_override(&"normal", _style("button_normal"))
	button.add_theme_stylebox_override(&"hover", _style("button_hover"))
	button.add_theme_stylebox_override(&"focus", _style("button_hover"))
	button.add_theme_stylebox_override(&"pressed", _style("button_pressed"))
	button.add_theme_stylebox_override(&"disabled", _style("button_disabled"))
	for key in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		button.add_theme_color_override(key, Color("3b2a22") if key == &"font_color" else INK)
	button.add_theme_color_override(&"font_disabled_color", Color("695953"))
	button.pressed.connect(action)
	return button


static func label(text: String, size := 8, color := TEXT, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_shadow_color", INK)
	label.add_theme_constant_override(&"shadow_offset_x", maxi(1, size / 8))
	label.add_theme_constant_override(&"shadow_offset_y", maxi(1, size / 8))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


class WoodButton extends Button:
	## Hover: nudge right + a little bob; press: squash. A wooden arrow
	## points at the focused button (keyboard / gamepad navigation).
	var _arrow := TextureRect.new()
	var _time := 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		_arrow.texture = Wood.texture("arrow_right_hover")
		_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_arrow.visible = false
		add_child(_arrow)
		mouse_entered.connect(grab_focus)
		focus_entered.connect(func() -> void:
			_arrow.visible = true
			Sound.play(&"ui_hover"))
		focus_exited.connect(func() -> void: _arrow.visible = false)
		button_down.connect(func() -> void:
			pivot_offset = size * 0.5
			scale = Vector2(1.08, 0.85))
		button_up.connect(func() -> void:
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

	func _process(delta: float) -> void:
		_time += delta
		if _arrow.visible:
			_arrow.position = Vector2(-17 + sin(_time * 8.0) * 1.5, (size.y - 16) * 0.5)


static var _theme: Theme


## A Theme built from the wood kit (buttons, toggles, sliders, tabs,
## dropdowns, panels, focus frame) for controls laid out in world pixels.
static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 8
	for kind in [&"Button", &"OptionButton"]:
		t.set_stylebox(&"normal", kind, _style("button_normal"))
		t.set_stylebox(&"hover", kind, _style("button_hover"))
		t.set_stylebox(&"pressed", kind, _style("button_pressed"))
		t.set_stylebox(&"focus", kind, _style("button_hover"))
		t.set_stylebox(&"disabled", kind, _style("button_disabled"))
		t.set_color(&"font_color", kind, Color("3b2a22"))
		for key in [&"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
			t.set_color(key, kind, INK)
	var empty := StyleBoxEmpty.new()
	for key in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		t.set_stylebox(key, &"CheckButton", empty)
	t.set_stylebox(&"focus", &"CheckButton", _style("nine_path_focus", 3))
	t.set_icon(&"checked", &"CheckButton", texture("button_checked"))
	t.set_icon(&"unchecked", &"CheckButton", texture("button_unchecked"))
	t.set_icon(&"checked_disabled", &"CheckButton", texture("button_checked_disabled"))
	t.set_icon(&"unchecked_disabled", &"CheckButton", texture("button_unchecked_disabled"))
	var track := _style("nine_path_panel_interior", 4)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	t.set_stylebox(&"slider", &"HSlider", track)
	t.set_stylebox(&"grabber_area", &"HSlider", _style("slider_progress", 4))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", _style("slider_progress_hover", 4))
	t.set_stylebox(&"focus", &"HSlider", _style("nine_path_focus", 3))
	t.set_icon(&"grabber", &"HSlider", texture("h_slidder_grabber"))
	t.set_icon(&"grabber_highlight", &"HSlider", texture("h_slidder_grabber_hover"))
	t.set_icon(&"grabber_disabled", &"HSlider", texture("h_slidder_grabber_disabled"))
	t.set_stylebox(&"panel", &"PanelContainer", _style("nine_path_bg_2", 5))
	t.set_stylebox(&"panel", &"PopupMenu", _style("nine_path_bg_2", 5))
	var page := _style("nine_path_bg_2", 5)
	page.content_margin_left = 4
	page.content_margin_right = 4
	page.content_margin_top = 3
	page.content_margin_bottom = 3
	t.set_stylebox(&"panel", &"TabContainer", page)
	# Slim wood scrollbars.
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(0.05, 0.05, 0.06, 0.6)
	bar.content_margin_left = 2
	bar.content_margin_right = 2
	var knob := StyleBoxFlat.new()
	knob.bg_color = Color("c8966b")
	knob.content_margin_left = 2
	knob.content_margin_right = 2
	var knob_hot := knob.duplicate() as StyleBoxFlat
	knob_hot.bg_color = GOLD
	t.set_stylebox(&"scroll", &"VScrollBar", bar)
	t.set_stylebox(&"grabber", &"VScrollBar", knob)
	t.set_stylebox(&"grabber_highlight", &"VScrollBar", knob_hot)
	t.set_stylebox(&"grabber_pressed", &"VScrollBar", knob_hot)
	for pair in [[&"tab_selected", "tab_selected"], [&"tab_unselected", "tab_unselected"], [&"tab_hovered", "tab_hover"], [&"tab_disabled", "tab_disabled"]]:
		# Its own copy (the shared button styles have other margins).
		var tab := _style(pair[1], 4).duplicate() as StyleBoxTexture
		tab.content_margin_left = 6
		tab.content_margin_right = 6
		tab.content_margin_top = 3
		tab.content_margin_bottom = 2
		t.set_stylebox(pair[0], &"TabContainer", tab)
	t.set_color(&"font_selected_color", &"TabContainer", INK)
	t.set_color(&"font_unselected_color", &"TabContainer", Color("f2e6d8"))
	t.set_color(&"font_hovered_color", &"TabContainer", INK)
	t.set_color(&"font_outline_color", &"TabContainer", INK)
	t.set_color(&"font_color", &"PopupMenu", TEXT)
	t.set_color(&"font_hover_color", &"PopupMenu", GOLD)
	_theme = t
	return t
