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
