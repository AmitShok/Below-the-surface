class_name Hud
extends CanvasLayer
## In-game HUD drawn in "world pixels": a root Control scaled to the camera
## zoom so every icon matches the 1:1 art density of the game.
## Per-player panels (hearts, armor, coins/bombs/keys, active item, gun),
## the minimap, boss bar, floor banner, item banners, synergy popups, toasts.

const HEART := preload("res://assets/ninja/ui/heart.png")
const ARMOR := preload("res://assets/ninja/ui/armor.png")
const COIN := preload("res://assets/ninja/items/Treasure/GoldCoin.png")
const KEY := preload("res://assets/ninja/items/Treasure/GoldKey.png")
const BOMB := preload("res://assets/ninja/items/Projectile/Bomb.png")
const AMMO := preload("res://assets/art/pickups/ammo_icon.png")
const INFINITY := preload("res://assets/art/pickups/infinity.png")
const INK := Color("141b1b")

var game: Node

var _root := Control.new()
var _panels: Array[Control] = []
var _minimap: Minimap
var _boss_bar := Control.new()
var _boss_name := ""
var _boss_hp := 1.0
var _boss_shown := 0.0
var _banner := Label.new()
var _banner_sub := Label.new()
var _toast := Label.new()
var _synergy := Label.new()
var _synergy_sub := Label.new()
var _floor_banner := Label.new()
var _boss_face := TextureRect.new()
var _boss_intro := Label.new()
var _time := 0.0


func _ready() -> void:
	layer = 10
	add_child(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_fit)
	_fit()
	for state in Run.players:
		var panel := PlayerPanel.new()
		panel.state = state
		panel.index = state.index
		_root.add_child(panel)
		_panels.append(panel)
	_minimap = Minimap.new()
	_minimap.game = game
	_root.add_child(_minimap)

	_boss_bar.draw.connect(_draw_boss_bar)
	_boss_bar.visible = false
	_root.add_child(_boss_bar)

	for label in [_banner, _banner_sub, _toast, _synergy, _synergy_sub, _floor_banner, _boss_intro]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_constant_override(&"outline_size", 4)
		label.add_theme_color_override(&"font_outline_color", INK)
		label.add_theme_font_size_override(&"font_size", 8)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.modulate.a = 0.0
		_root.add_child(label)
	_banner.add_theme_font_size_override(&"font_size", 16)
	_synergy.add_theme_font_size_override(&"font_size", 16)
	_floor_banner.add_theme_font_size_override(&"font_size", 16)
	_boss_intro.add_theme_font_size_override(&"font_size", 16)
	_synergy.text = "SYNERGY!"
	_boss_face.texture = null
	_boss_face.modulate.a = 0.0
	_root.add_child(_boss_face)

	Events.item_banner.connect(_on_item_banner)
	Events.synergy.connect(_on_synergy)
	Events.toast.connect(_on_toast)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_health_changed.connect(func(current: float, maximum: float) -> void:
		_boss_hp = current / maxf(maximum, 1.0))
	Events.boss_died.connect(func(_b: Node2D) -> void:
		var tween := create_tween()
		tween.tween_interval(0.8)
		tween.tween_callback(func() -> void: _boss_bar.visible = false))
	_layout()
	_show_floor_banner()


## Root is the viewport in world pixels (1152x648 / 3 = 384x216 at base size).
func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	_root.scale = Vector2.ONE * Geo.CAMERA_ZOOM
	_root.size = size / Geo.CAMERA_ZOOM
	_layout()


func _layout() -> void:
	var w := _root.size.x
	var h := _root.size.y
	for i in _panels.size():
		_panels[i].position = Vector2(4, 4 + i * 60) if i < 2 else Vector2(w - 130, h - 64)
		_panels[i].size = Vector2(140, 56)
	if _minimap:
		_minimap.position = Vector2(w - 78, 4)
	_boss_bar.position = Vector2(w * 0.5 - 90, h - 28)
	_boss_bar.size = Vector2(180, 16)
	_banner.position = Vector2(0, 40)
	_banner.size = Vector2(w, 20)
	_banner_sub.position = Vector2(0, 58)
	_banner_sub.size = Vector2(w, 12)
	_synergy.position = Vector2(0, 78)
	_synergy.size = Vector2(w, 20)
	_synergy_sub.position = Vector2(0, 96)
	_synergy_sub.size = Vector2(w, 12)
	_toast.position = Vector2(0, h - 44)
	_toast.size = Vector2(w, 12)
	_floor_banner.position = Vector2(0, h * 0.5 - 40)
	_floor_banner.size = Vector2(w, 20)
	_boss_intro.position = Vector2(0, h * 0.5 + 24)
	_boss_intro.size = Vector2(w, 20)
	_boss_face.position = Vector2(w * 0.5 - 19, h * 0.5 - 22)


func _process(delta: float) -> void:
	_time += delta
	_boss_shown = lerpf(_boss_shown, _boss_hp, clampf(delta * 6.0, 0.0, 1.0))
	if _boss_bar.visible:
		_boss_bar.queue_redraw()
	# Rainbow SYNERGY text.
	if _synergy.modulate.a > 0.0:
		_synergy.add_theme_color_override(&"font_color", Color.from_hsv(fmod(_time * 1.5, 1.0), 0.6, 1.0))
	for panel in _panels:
		panel.queue_redraw()


func _show_floor_banner() -> void:
	_floor_banner.text = "FLOOR %d  -  %s" % [Run.floor_number, String(FloorThemes.get_theme(Run.floor_number).name).to_upper()]
	_fade(_floor_banner, 0.4, 2.2, 0.8)


func _fade(control: CanvasItem, fade_in: float, hold: float, fade_out: float) -> void:
	var tween := control.create_tween()
	control.modulate.a = 0.0
	tween.tween_property(control, "modulate:a", 1.0, fade_in)
	tween.tween_interval(hold)
	tween.tween_property(control, "modulate:a", 0.0, fade_out)


func _on_item_banner(title: String, subtitle: String, quality: int) -> void:
	_banner.text = title.to_upper()
	_banner.add_theme_color_override(&"font_color", ItemDB.QUALITY_COLORS[clampi(quality, 0, 4)])
	_banner_sub.text = subtitle + "   " + "*".repeat(quality + 1)
	for label in [_banner, _banner_sub]:
		_fade(label, 0.15, 2.0, 0.5)
	# Isaac streak: the title slides in.
	_banner.position.x = -40
	create_tween().tween_property(_banner, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_synergy(title: String, description: String) -> void:
	_synergy_sub.text = title.to_upper() + "  -  " + description
	for label in [_synergy, _synergy_sub]:
		_fade(label, 0.1, 2.6, 0.6)
	_synergy.scale = Vector2(1.6, 1.6)
	_synergy.pivot_offset = _synergy.size * 0.5
	create_tween().tween_property(_synergy, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Events.screen_shake.emit(0.3)


func _on_toast(text: String) -> void:
	_toast.text = text
	_fade(_toast, 0.1, 1.4, 0.4)


func _on_boss_spawned(boss: Node2D) -> void:
	_boss_name = boss.call(&"display_name")
	_boss_hp = 1.0
	_boss_shown = 0.0
	_boss_bar.visible = true
	_boss_intro.text = _boss_name.to_upper()
	_boss_face.texture = load(EnemyDB.BOSS_INFO[boss.get(&"id")].face)
	_fade(_boss_intro, 0.2, 1.4, 0.4)
	_fade(_boss_face, 0.2, 1.4, 0.4)


func _draw_boss_bar() -> void:
	var font := ThemeDB.fallback_font if _boss_bar.get_theme_default_font() == null else _boss_bar.get_theme_default_font()
	var w := _boss_bar.size.x
	_boss_bar.draw_rect(Rect2(0, 8, w, 7), INK)
	_boss_bar.draw_rect(Rect2(1, 9, w - 2, 5), Color("3b3643"))
	_boss_bar.draw_rect(Rect2(1, 9, (w - 2) * _boss_shown, 5), Color("ef9597"))
	_boss_bar.draw_rect(Rect2(1, 9, (w - 2) * _boss_hp, 5), Color("e0394c"))
	_boss_bar.draw_rect(Rect2(1, 9, (w - 2) * _boss_hp, 1), Color("ef9597"))
	_boss_bar.draw_string_outline(font, Vector2(0, 6), _boss_name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 8, 4, INK)
	_boss_bar.draw_string(font, Vector2(0, 6), _boss_name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 8, Color("f2eaf1"))


## One player's stats block.
class PlayerPanel extends Control:
	var state: PlayerState
	var index := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if state == null:
			return
		var font := get_theme_default_font()
		var x := 26.0
		# Active item box.
		draw_rect(Rect2(0, 0, 22, 22), Color(0.08, 0.1, 0.1, 0.7))
		draw_rect(Rect2(0, 0, 22, 22), Color("695953"), false)
		if not state.active.is_empty():
			var icon: Texture2D = load(ItemDB.get_item(state.active).icon)
			draw_texture(icon, Vector2(11, 11) - icon.get_size() * 0.5)
			var full := int(ItemDB.get_item(state.active).active.charge)
			var frac := clampf(float(state.active_charge) / full, 0.0, 1.0)
			draw_rect(Rect2(0, 23, 22, 3), Hud.INK)
			draw_rect(Rect2(1, 24, 20 * frac, 1), Color("ffe18d") if frac >= 1.0 else Color("79b8ce"))
		# Hearts (half-heart units), wrapping after 6.
		var containers := state.max_hp / 2
		for i in containers:
			var fill := clampi(state.hp - i * 2, 0, 2)
			var frame: int = [0, 2, 4][fill]
			var pos := Vector2(x + (i % 6) * 12, (i / 6) * 11)
			draw_texture_rect_region(Hud.HEART, Rect2(pos, Vector2(16, 16)), Rect2(frame * 16, 0, 16, 16))
		for i in state.armor:
			var j := containers + i
			var pos := Vector2(x + (j % 6) * 12, (j / 6) * 11)
			draw_texture_rect_region(Hud.ARMOR, Rect2(pos, Vector2(16, 16)), Rect2(48, 0, 16, 16))
		# Consumables.
		var y := 26.0 if containers + state.armor <= 6 else 36.0
		_counter(font, Hud.COIN, state.coins, Vector2(2, y))
		_counter(font, Hud.BOMB, state.bombs, Vector2(32, y - 3))
		_counter(font, Hud.KEY, state.keys, Vector2(62, y))
		# Gun.
		var gun := state.current_gun()
		if gun.is_empty():
			return
		var gun_y := y + 14.0
		var tex := GunDB.icon(gun.id)
		draw_texture(tex, Vector2(2, gun_y))
		var def := GunDB.get_gun(gun.id)
		var gx := 6.0 + tex.get_width()
		draw_texture(Hud.AMMO, Vector2(gx, gun_y + 1))
		var mag_text := "%d" % int(gun.mag)
		_text(font, mag_text, Vector2(gx + 7, gun_y + 7))
		var reserve_x := gx + 9 + font.get_string_size(mag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		if int(def.ammo) == 0:
			draw_texture(Hud.INFINITY, Vector2(reserve_x, gun_y + 1))
		else:
			_text(font, "/ %d" % int(gun.ammo), Vector2(reserve_x, gun_y + 7), Color("b3957f"))
		if state.guns.size() > 1:
			_text(font, "%d/%d" % [state.gun_index + 1, state.guns.size()], Vector2(2, gun_y + 18), Color("8e7c73"))

	func _counter(font: Font, icon: Texture2D, value: int, at: Vector2) -> void:
		draw_texture(icon, at)
		_text(font, "%02d" % value, at + Vector2(icon.get_width() + 2, 7))

	func _text(font: Font, text: String, at: Vector2, color := Color("f2eaf1")) -> void:
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Hud.INK)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
