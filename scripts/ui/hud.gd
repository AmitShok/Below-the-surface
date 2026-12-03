class_name Hud
extends CanvasLayer
## In-game HUD drawn in "world pixels": a root Control scaled 3x so every
## icon and the 8px pixel font match the game's 1:1 art density.
## Per-player panels in the corners (P1 top-left, P2 top-right, P3/P4
## bottom), minimap top-centre in co-op (top-right solo), boss bar, floor
## banner, item banners, synergy popups and toasts.

const HEART := preload("res://assets/ninja/ui/heart.png")
const COIN := preload("res://assets/ninja/items/Treasure/GoldCoin.png")
const KEY := preload("res://assets/ninja/items/Treasure/GoldKey.png")
const BOMB := preload("res://assets/ninja/items/Projectile/Bomb.png")
const AMMO := preload("res://assets/art/pickups/ammo_icon.png")
const INFINITY := preload("res://assets/art/pickups/infinity.png")
const INK := Color("0d1111")
const TEXT := Color("f2eaf1")
const SCALE := 3.0

var game: Node

var _root := Control.new()
var _panels: Array[PlayerPanel] = []
var _minimap: Minimap
var _boss_bar := Control.new()
var _boss_name := ""
var _boss_hp := 1.0
var _boss_shown := 0.0
var _banner := Label.new()
var _banner_sub := Label.new()
## Dark ribbon behind the item banner (quality-coloured edges).
var _ribbon := Control.new()
var _ribbon_color := Color.WHITE
var _toast := Label.new()
var _synergy := Label.new()
var _synergy_sub := Label.new()
var _floor_banner := Label.new()
var _floor_sub := Label.new()
var _boss_face := TextureRect.new()
var _boss_intro := Label.new()
var _boss_quote := Label.new()
## Cinematic bars for boss entrances.
var _bar_top := ColorRect.new()
var _bar_bottom := ColorRect.new()
var _time := 0.0
var _build: BuildPanel
var _combo := Control.new()
var _combo_count := 0
var _combo_left := 0.0
var _combo_pop := 0.0
var _callout := Label.new()


## Text with a 1px ink outline (bitmap fonts have no vector outline).
static func outlined(canvas: CanvasItem, font: Font, at: Vector2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var step := float(size) / 8.0
	for offset in [Vector2(-step, 0), Vector2(step, 0), Vector2(0, -step), Vector2(0, step), Vector2(step, step)]:
		canvas.draw_string(font, at + offset, text, align, width, size, INK)
	canvas.draw_string(font, at, text, align, width, size, color)


func _ready() -> void:
	layer = 10
	add_child(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for state in Run.players:
		var panel := PlayerPanel.new()
		panel.state = state
		panel.index = state.index
		panel.coop = Run.players.size() > 1
		panel.right_aligned = state.index % 2 == 1
		_root.add_child(panel)
		_panels.append(panel)
	_minimap = Minimap.new()
	_minimap.game = game
	_root.add_child(_minimap)

	_boss_bar.draw.connect(_draw_boss_bar)
	_boss_bar.visible = false
	_root.add_child(_boss_bar)

	_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon.modulate.a = 0.0
	_ribbon.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, _ribbon.size)
		# Fades out towards both ends.
		for i in 16:
			var t := float(i) / 16.0
			var a := 0.7 * (1.0 - t)
			var half := r.size.x * 0.5
			var x0 := half * t
			var w := half / 16.0 + 1.0
			_ribbon.draw_rect(Rect2(half - x0 - w, 0, w, r.size.y), Color(0.02, 0.02, 0.03, a))
			_ribbon.draw_rect(Rect2(half + x0, 0, w, r.size.y), Color(0.02, 0.02, 0.03, a))
			_ribbon.draw_rect(Rect2(half - x0 - w, 0, w, 1), Color(_ribbon_color, a))
			_ribbon.draw_rect(Rect2(half + x0, 0, w, 1), Color(_ribbon_color, a))
			_ribbon.draw_rect(Rect2(half - x0 - w, r.size.y - 1, w, 1), Color(_ribbon_color, a))
			_ribbon.draw_rect(Rect2(half + x0, r.size.y - 1, w, 1), Color(_ribbon_color, a)))
	_root.add_child(_ribbon)
	_root.move_child(_ribbon, 0)
	for bar in [_bar_top, _bar_bottom]:
		bar.color = Color(0, 0, 0, 0.92)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.size = Vector2(0, 0)
		_root.add_child(bar)
	_boss_quote.modulate.a = 0.0
	_boss_quote.add_theme_color_override(&"font_color", Color("b3957f"))
	for label in [_banner, _banner_sub, _toast, _synergy, _synergy_sub, _floor_banner, _floor_sub, _boss_intro, _boss_quote]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override(&"font_size", 8)
		label.add_theme_constant_override(&"shadow_offset_x", 1)
		label.add_theme_constant_override(&"shadow_offset_y", 1)
		label.add_theme_color_override(&"font_shadow_color", INK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.modulate.a = 0.0
		_root.add_child(label)
	for big in [_banner, _synergy, _floor_banner, _boss_intro]:
		big.add_theme_font_size_override(&"font_size", 16)
		big.add_theme_constant_override(&"shadow_offset_x", 2)
		big.add_theme_constant_override(&"shadow_offset_y", 2)
	_synergy.text = "SYNERGY!"
	_floor_sub.add_theme_color_override(&"font_color", Color("b3957f"))
	# Faces vary in size (pack art 38px, our crops larger): fit them to 38x38.
	_boss_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_face.size = Vector2(38, 38)
	_boss_face.modulate.a = 0.0
	_root.add_child(_boss_face)
	_combo.draw.connect(_draw_combo)
	_combo.size = Vector2(70, 22)
	_root.add_child(_combo)
	_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout.add_theme_font_size_override(&"font_size", 24)
	_callout.add_theme_constant_override(&"shadow_offset_x", 3)
	_callout.add_theme_constant_override(&"shadow_offset_y", 3)
	_callout.add_theme_color_override(&"font_shadow_color", INK)
	_callout.modulate.a = 0.0
	_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_callout)
	_build = BuildPanel.new()
	_build.visible = false
	_root.add_child(_build)

	Events.item_banner.connect(_on_item_banner)
	Events.synergy.connect(_on_synergy)
	Events.toast.connect(_on_toast)
	Events.combo.connect(_on_combo)
	Events.callout.connect(_on_callout)
	Events.boss_spawned.connect(_on_boss_spawned)
	Fx.link(self, Events.boss_health_changed, func(current: float, maximum: float) -> void:
		_boss_hp = current / maxf(maximum, 1.0))
	Fx.link(self, Events.boss_died, func(_b: Node2D) -> void:
		var tween := create_tween()
		tween.tween_interval(0.8)
		tween.tween_callback(func() -> void: _boss_bar.visible = false))
	Fx.link(self, Settings.changed, func(key: StringName) -> void:
		if key == &"large_hud":
			_fit())
	get_viewport().size_changed.connect(_fit)
	_fit()
	_show_floor_banner()


## Root = the viewport in world pixels (1152x648 / 3 = 384x216).
func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	var s := hud_scale(size)
	_root.scale = Vector2.ONE * s
	_root.size = size / s
	_layout()


func _layout() -> void:
	var w := _root.size.x
	var h := _root.size.y
	for i in _panels.size():
		var panel := _panels[i]
		panel.size = Vector2(120, 60)
		var x := 4.0 if i % 2 == 0 else w - 124.0
		var y := 4.0 if i < 2 else h - 64.0
		panel.position = Vector2(x, y)
	if _minimap:
		var coop := _panels.size() > 1
		_minimap.home = Vector2((w - _minimap.size.x) * 0.5, 3) if coop else Vector2(w - _minimap.size.x - 5, 4)
	_boss_bar.position = Vector2(w * 0.5 - 90, h - 30)
	_boss_bar.size = Vector2(180, 18)
	_banner.position = Vector2(0, 44)
	_banner.size = Vector2(w, 20)
	_banner_sub.position = Vector2(0, 62)
	_banner_sub.size = Vector2(w, 12)
	_ribbon.position = Vector2(w * 0.5 - 175, 42)
	_ribbon.size = Vector2(350, 34)
	_synergy.position = Vector2(0, 80)
	_synergy.size = Vector2(w, 20)
	_synergy_sub.position = Vector2(0, 98)
	_synergy_sub.size = Vector2(w, 12)
	_toast.position = Vector2(0, h - 46)
	_toast.size = Vector2(w, 12)
	_floor_banner.position = Vector2(0, h * 0.5 - 44)
	_floor_banner.size = Vector2(w, 20)
	_floor_sub.position = Vector2(0, h * 0.5 - 24)
	_floor_sub.size = Vector2(w, 12)
	_boss_intro.position = Vector2(0, h * 0.5 + 24)
	_boss_intro.size = Vector2(w, 20)
	_boss_quote.position = Vector2(0, h * 0.5 + 42)
	_boss_quote.size = Vector2(w, 12)
	_bar_top.size.x = w
	_bar_bottom.size.x = w
	_bar_bottom.position.y = h - _bar_bottom.size.y
	_boss_face.position = Vector2(w * 0.5 - 19, h * 0.5 - 22)
	_callout.position = Vector2(0, h * 0.5 - 60)
	_callout.size = Vector2(w, 30)
	if _minimap:
		_combo.position = _minimap.home + Vector2(_minimap.size.x - 70, _minimap.size.y + 3)


func _process(delta: float) -> void:
	_time += delta
	_boss_shown = lerpf(_boss_shown, _boss_hp, clampf(delta * 6.0, 0.0, 1.0))
	_update_build_overlay()
	if _boss_bar.visible:
		_boss_bar.queue_redraw()
	_combo.queue_redraw()
	if _synergy.modulate.a > 0.0:
		_synergy.add_theme_color_override(&"font_color", Color.from_hsv(fmod(_time * 1.5, 1.0), 0.55, 1.0))
	for panel in _panels:
		panel.queue_redraw()


func _show_floor_banner() -> void:
	_floor_banner.text = "FLOOR %d" % Run.floor_number
	_floor_sub.text = String(FloorThemes.get_theme(Run.floor_number).name).to_upper()
	var omen := Run.omen()
	if omen != "":
		var info: Dictionary = FloorThemes.OMENS[omen]
		_floor_sub.text += "
" + String(info.name)
		Events.toast.emit(String(info.desc).to_upper())
	_fade(_floor_banner, 0.4, 2.2, 0.8)
	_fade(_floor_sub, 0.6, 2.0, 0.8)


func _fade(control: CanvasItem, fade_in: float, hold: float, fade_out: float) -> void:
	var tween := control.create_tween()
	control.modulate.a = 0.0
	tween.tween_property(control, "modulate:a", 1.0, fade_in)
	tween.tween_interval(hold)
	tween.tween_property(control, "modulate:a", 0.0, fade_out)


func _on_item_banner(title: String, subtitle: String, quality: int) -> void:
	_banner.text = title.to_upper()
	_banner.add_theme_color_override(&"font_color", ItemDB.quality_color(clampi(quality, 0, 4)))
	_banner_sub.text = "%s  -  %s" % [subtitle, ItemDB.QUALITY_NAMES[clampi(quality, 0, 4)]]
	for label in [_banner, _banner_sub]:
		_fade(label, 0.15, 2.0, 0.5)
	_ribbon_color = ItemDB.quality_color(clampi(quality, 0, 4))
	_ribbon.queue_redraw()
	_fade(_ribbon, 0.15, 2.0, 0.5)
	_banner.position.x = -40
	create_tween().tween_property(_banner, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_synergy(title: String, description: String) -> void:
	_synergy_sub.text = title.to_upper() + "  -  " + description
	for label in [_synergy, _synergy_sub]:
		_fade(label, 0.1, 2.6, 0.6)
	_synergy.pivot_offset = _synergy.size * 0.5
	_synergy.scale = Vector2(1.6, 1.6)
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
	_boss_face.texture = EnemyDB.boss_face(boss.get(&"id"))
	_fade(_boss_intro, 0.2, 1.4, 0.4)
	_fade(_boss_face, 0.2, 1.4, 0.4)
	_boss_quote.text = String(EnemyDB.BOSS_INFO[boss.get(&"id")].get("quote", ""))
	_fade(_boss_quote, 0.5, 1.4, 0.5)
	_letterbox(2.2)
	Events.camera_punch.emit(0.14)
	Events.screen_shake.emit(0.5)
	Sound.play(&"boss_alert", null, 0.55)


func _draw_boss_bar() -> void:
	var font := _boss_bar.get_theme_default_font()
	var w := _boss_bar.size.x
	_boss_bar.draw_rect(Rect2(0, 9, w, 8), INK)
	_boss_bar.draw_rect(Rect2(1, 10, w - 2, 6), Color("3b3643"))
	_boss_bar.draw_rect(Rect2(1, 10, (w - 2) * _boss_shown, 6), Color("ef9597"))
	_boss_bar.draw_rect(Rect2(1, 10, (w - 2) * _boss_hp, 6), Color("e0394c"))
	_boss_bar.draw_rect(Rect2(1, 10, (w - 2) * _boss_hp, 1), Color("ef9597"))
	outlined(_boss_bar, font, Vector2(0, 7), _boss_name.to_upper(), 8, TEXT, HORIZONTAL_ALIGNMENT_CENTER, w)


## One player's block: hearts, armor, coins/bombs/keys, active item, gun.
class PlayerPanel extends Control:
	var state: PlayerState
	var index := 0
	var coop := false
	var right_aligned := false
	# Juice: counters pop when they change, hearts shake when you're hit.
	var _last := {}
	var _pop := {}
	var _shake := 0.0
	var _time := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_time += delta
		_shake = maxf(0.0, _shake - delta)
		for key in _pop.keys():
			_pop[key] = maxf(0.0, _pop[key] - delta)
		if state == null:
			return
		for key in ["coins", "bombs", "keys", "hp", "armor"]:
			var value: int = state.get(key)
			if _last.has(key) and value != _last[key]:
				_pop[key] = 0.35
				if (key == "hp" or key == "armor") and value < _last[key]:
					_shake = 0.4
			_last[key] = value

	func _popped(key: String) -> float:
		return float(_pop.get(key, 0.0)) / 0.35

	## x positions mirror for panels on the right side of the screen.
	func _x(x: float, width := 0.0) -> float:
		return size.x - x - width if right_aligned else x

	func _draw() -> void:
		if state == null:
			return
		var font := get_theme_default_font()
		var who := CharacterDB.get_character(state.character)
		var y := 0.0
		if coop:
			var tag := "P%d %s" % [index + 1, (state.display_name if state.display_name != "" else String(who.name)).to_upper()]
			var align := HORIZONTAL_ALIGNMENT_RIGHT if right_aligned else HORIZONTAL_ALIGNMENT_LEFT
			Hud.outlined(self, font, Vector2(0, 7), tag, 8, who.color, align, size.x)
			if state.hp <= 0:
				Hud.outlined(self, font, Vector2(0, 17), "DOWN - back after the boss", 8, Color("e0394c"), align, size.x)
				return
			y = 10.0
		# Active item box.
		var box_x := _x(0.0, 22.0)
		draw_rect(Rect2(box_x, y, 22, 22), Color(0.06, 0.08, 0.08, 0.75))
		draw_rect(Rect2(box_x, y, 22, 22), Color("695953"), false)
		if not state.active.is_empty():
			var icon: Texture2D = ItemDB.icon(state.active)
			draw_texture(icon, Vector2(box_x + 11, y + 11) - icon.get_size() * 0.5)
			var full := int(ItemDB.get_item(state.active).active.charge)
			var frac := clampf(float(state.active_charge) / full, 0.0, 1.0)
			draw_rect(Rect2(box_x, y + 23, 22, 3), Hud.INK)
			draw_rect(Rect2(box_x + 1, y + 24, 20 * frac, 1), Color("ffe18d") if frac >= 1.0 else Color("79b8ce"))
		# Hearts (half-heart units), 6 per row, then armor.
		var containers := state.max_hp / 2
		var hx := 26.0
		var jolt := Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() * ceilf(_shake * 4.0) if _shake > 0.0 else Vector2.ZERO
		var heal_pop := _popped("hp") if _shake <= 0.0 else 0.0
		for i in containers + state.armor:
			var pos := Vector2(_x(hx + (i % 6) * 12, 16), y + (i / 6) * 11 - 2) + jolt
			# A healing ripple runs along the hearts.
			pos.y -= roundf(maxf(0.0, sin(heal_pop * PI * 2.0 - i * 0.6)) * 2.0 * heal_pop)
			# Last heart throbs when you're on half a heart.
			if state.hp <= 1 and i == 0:
				pos.y -= 1.0 if int(_time * 4.0) % 2 == 0 else 0.0
			if i < containers:
				var fill := clampi(state.hp - i * 2, 0, 2)
				var frame: int = [0, 2, 4][fill]
				draw_texture_rect_region(Hud.HEART, Rect2(pos, Vector2(16, 16)), Rect2(frame * 16, 0, 16, 16))
			else:
				Hud.draw_shield(self, pos + Vector2(3, 2))
		# Consumables.
		var row := y + (26.0 if containers + state.armor <= 6 else 30.0)
		_counter(font, Hud.COIN, state.coins, 0.0, row + 1, "coins")
		_counter(font, Hud.BOMB, state.bombs, 30.0, row - 2, "bombs")
		_counter(font, Hud.KEY, state.keys, 62.0, row + 1, "keys")
		# Trinket after the counters.
		if state.trinket != &"":
			draw_texture(TrinketDB.icon(state.trinket), Vector2(_x(92.0, 16.0), row - 3))
		# Gun.
		var gun := state.current_gun()
		if gun.is_empty():
			return
		var gun_y := row + 13.0
		var tex := SkinDB.gun_texture(gun.id, SkinDB.finish_for(state, gun.id))
		draw_texture(tex, Vector2(_x(0.0, tex.get_width()), gun_y))
		var def := GunDB.get_gun(gun.id)
		var gx := 4.0 + tex.get_width()
		draw_texture(Hud.AMMO, Vector2(_x(gx, 4), gun_y + 1))
		var text := "%d" % int(gun.mag)
		if int(def.ammo) > 0:
			text += " / %d" % int(gun.ammo)
		var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		# Low ammo blinks red; an empty, unreloadable gun says so.
		var mag_size := maxi(1, roundi(float(def.mag) * state.stat(Stats.Stat.MAG_SIZE)))
		var low := int(gun.mag) <= maxi(1, mag_size / 4)
		var ammo_color := Hud.TEXT
		if low and int(_time * 6.0) % 2 == 0:
			ammo_color = Color("ef5f5f")
		Hud.outlined(self, font, Vector2(_x(gx + 7, text_w), gun_y + 7), text, 8, ammo_color)
		if int(gun.mag) == 0 and int(def.ammo) > 0 and int(gun.ammo) == 0 and int(_time * 3.0) % 2 == 0:
			var empty := "EMPTY"
			var empty_w := font.get_string_size(empty, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			Hud.outlined(self, font, Vector2(_x(gx + 12 + text_w, empty_w), gun_y + 7), empty, 8, Color("ef5f5f"))
		if int(def.ammo) == 0:
			draw_texture(Hud.INFINITY, Vector2(_x(gx + 9 + text_w, 8), gun_y + 1))
		if state.guns.size() > 1:
			var slot := "%d/%d" % [state.gun_index + 1, state.guns.size()]
			var slot_w := font.get_string_size(slot, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			Hud.outlined(self, font, Vector2(_x(0.0, slot_w), gun_y + 18), slot, 8, Color("8e7c73"))

	func _counter(font: Font, icon: Texture2D, value: int, x: float, y: float, key: String) -> void:
		var text := "%02d" % value
		var icon_w := icon.get_width()
		var pop := _popped(key)
		var lift := roundf(sin(pop * PI) * 3.0)
		draw_texture(icon, Vector2(_x(x, icon_w), y - lift))
		var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var color := Hud.TEXT.lerp(Color("ffe18d"), pop)
		Hud.outlined(self, font, Vector2(_x(x + icon_w + 2, text_w), y + 7 - lift), text, 8, color)


## A small steel shield (one armor piece), drawn pixel by pixel.
static func draw_shield(canvas: CanvasItem, at: Vector2) -> void:
	var rows := [
		".kkkkkkkk.",
		"kSSSSsssmk",
		"kSwSSsssmk",
		"kSSSSsssmk",
		"kSSSSsssmk",
		".kSSSssmk.",
		".kSSSssmk.",
		"..kSSsmk..",
		"...kSmk...",
		"....kk....",
	]
	var colors := { "k": Color("141b1b"), "S": Color("b8dce5"), "s": Color("79b8ce"), "m": Color("4a5270"), "w": Color("f2eaf1") }
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if colors.has(ch):
				canvas.draw_rect(Rect2(at + Vector2(x, y + 1), Vector2.ONE), colors[ch])


## Hold I (or a gamepad's Back button) to see your build without pausing.
func _update_build_overlay() -> void:
	var who := -1
	if Input.is_action_pressed(&"build"):
		for state in Run.players:
			if Run.is_local(state) and state.device == -1:
				who = state.index
				break
	for state in Run.players:
		if who < 0 and Run.is_local(state) and state.device >= 0 and Input.is_joy_button_pressed(state.device, Controls.pad(&"build")):
			who = state.index
	if who < 0 and Input.is_action_pressed(&"build") and not Run.players.is_empty():
		who = 0
	var wanted := who >= 0
	if wanted and (not _build.visible or _build.state != Run.players[who]):
		_build.set_state(Run.players[who])
		_build.position = ((_root.size - BuildPanel.SIZE) * 0.5).round()
		_build.scale = Vector2(0.9, 0.9)
		_build.pivot_offset = BuildPanel.SIZE * 0.5
		create_tween().tween_property(_build, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_build.visible = wanted


# --- Combo meter & callouts ----------------------------------------------------------

func _on_combo(count: int, left: float) -> void:
	if count > _combo_count:
		_combo_pop = 1.0
	_combo_count = count
	_combo_left = left


func _draw_combo() -> void:
	if _combo_count < 2:
		return
	_combo_pop = maxf(0.0, _combo_pop - get_process_delta_time() * 4.0)
	var font := _combo.get_theme_default_font()
	var tier := clampi(_combo_count / 5, 0, 4)
	var color: Color = [Color("f2eaf1"), Color("a8e070"), Color("79b8ce"), Color("ffcb8d"), Color("e0394c")][tier]
	var size := 16 if _combo_count < 10 else 24
	var lift := roundf(_combo_pop * 3.0)
	outlined(_combo, font, Vector2(0, 14 - lift), "x%d" % _combo_count, size, color, HORIZONTAL_ALIGNMENT_RIGHT, 70)
	outlined(_combo, font, Vector2(0, 21), "COMBO", 8, Color(color, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, 70)
	# Draining timer bar.
	_combo.draw_rect(Rect2(20, 23, 50, 2), INK)
	_combo.draw_rect(Rect2(20, 23, 50 * _combo_left, 2), color)


func _on_callout(text: String, color: Color) -> void:
	_callout.text = text
	_callout.add_theme_color_override(&"font_color", color)
	_callout.pivot_offset = _callout.size * 0.5
	_callout.scale = Vector2(2.0, 2.0)
	_callout.rotation = randf_range(-0.08, 0.08)
	_callout.modulate.a = 1.0
	var tween := _callout.create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_callout, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.6)
	tween.tween_property(_callout, "modulate:a", 0.0, 0.4)


## Black bars slide in from the top and bottom, hold, and slide away.
func _letterbox(hold: float) -> void:
	var h := _root.size.y
	var tween := create_tween().set_parallel()
	tween.tween_property(_bar_top, "size:y", 22.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(v: float) -> void:
		_bar_bottom.size.y = v
		_bar_bottom.position.y = h - v, 0.0, 22.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(hold)
	tween.chain().tween_property(_bar_top, "size:y", 0.0, 0.5)
	tween.parallel().tween_method(func(v: float) -> void:
		_bar_bottom.size.y = v
		_bar_bottom.position.y = h - v, 22.0, 0.0, 0.5)


## Whole-pixel HUD scale: 3 at 1152x648 (one step more with Large HUD).
static func hud_scale(size: Vector2) -> float:
	var base := maxf(1.0, floorf(minf(size.x / 384.0, size.y / 216.0)))
	return base + (1.0 if bool(Settings.value(&"large_hud")) else 0.0)
