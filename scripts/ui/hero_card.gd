class_name HeroCard
extends Control
## A player's hero-select card (world pixels, 92x150): animated hero on a
## glowing plinth, name and title, hearts/armor, starting gun, stat pips,
## perk, and arrows to browse heroes. States: empty ("press A to join"),
## choosing, ready (gold frame, victory pose). Used by solo, couch co-op
## and the online lobby.

signal changed
signal ready_changed(is_ready: bool)

const SIZE := Vector2(92, 150)
const HEART := preload("res://assets/ninja/ui/icon_heart.png")
const KEYBOARD := preload("res://assets/ninja/ui/icon_keyboard.png")
const GAMEPAD := preload("res://assets/ninja/ui/icon_gamepad.png")
const SHADOW := preload("res://assets/ninja/characters/shadow.png")

var slot := 0
## -1 keyboard + mouse, 0.. gamepad, -2 remote (online partner).
var device := -1
var joined := false
var is_ready := false
var hero_index := 0
var player_label := ""
## False for online partners' cards (read-only).
var interactive := true
## The look on show (SkinDB). Your own cards follow the Profile; a locked
## one can be previewed but not readied.
var skin_id: StringName = &"classic"
var finish_id: StringName = &"standard"

var _bg: NinePatchRect
var _frame: NinePatchRect
var _hero := TextureRect.new()
var _atlas := AtlasTexture.new()
var _plinth := TextureRect.new()
var _name := Wood.label("", 8)
var _title := Wood.label("", 8, Wood.MUTED)
var _tag := Wood.label("", 8, Wood.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
var _device_icon := TextureRect.new()
var _gun_icon := TextureRect.new()
var _gun_name := Wood.label("", 8, Wood.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
var _perk := Wood.label("", 8, Wood.MUTED)
var _status := Wood.label("", 8, Wood.GOLD)
var _join := Wood.label("PRESS  A\nTO JOIN", 8, Wood.MUTED)
var _left := TextureButton.new()
var _right := TextureButton.new()
var _stats := Control.new()
var _time := 0.0
var _bounce := 0.0


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	_bg = Wood.panel("nine_path_bg_2")
	_bg.size = SIZE
	add_child(_bg)
	_frame = Wood.panel("nine_path_panel")
	_frame.size = SIZE
	_frame.draw_center = false
	add_child(_frame)

	_tag.position = Vector2(6, 4)
	_tag.size = Vector2(60, 10)
	add_child(_tag)
	_device_icon.position = Vector2(SIZE.x - 26, 3)
	_device_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_device_icon)

	_plinth.texture = SHADOW
	_plinth.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plinth.size = Vector2(36, 14)
	_plinth.position = Vector2((SIZE.x - 36) * 0.5, 56)
	_plinth.modulate = Color(1, 1, 1, 0.8)
	_plinth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plinth)
	_hero.texture = _atlas
	_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero.stretch_mode = TextureRect.STRETCH_SCALE
	_hero.size = Vector2(48, 48)
	_hero.position = Vector2((SIZE.x - 48) * 0.5, 15)
	_hero.pivot_offset = Vector2(24, 48)
	_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero)

	for arrow in [_left, _right]:
		arrow.texture_normal = Wood.texture("arrow_left" if arrow == _left else "arrow_right")
		arrow.texture_hover = Wood.texture("arrow_left_hover" if arrow == _left else "arrow_right_hover")
		arrow.size = Vector2(16, 16)
		arrow.position = Vector2(4 if arrow == _left else SIZE.x - 20, 32)
		arrow.focus_mode = Control.FOCUS_NONE
		add_child(arrow)
	_left.pressed.connect(func() -> void: browse(-1))
	_right.pressed.connect(func() -> void: browse(1))

	_name.position = Vector2(0, 66)
	_name.size = Vector2(SIZE.x, 10)
	add_child(_name)
	_title.position = Vector2(0, 75)
	_title.size = Vector2(SIZE.x, 10)
	add_child(_title)
	_stats.position = Vector2(6, 85)
	_stats.size = Vector2(SIZE.x - 12, 40)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.draw.connect(_draw_stats)
	add_child(_stats)
	_gun_icon.position = Vector2(6, 123)
	_gun_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gun_icon)
	_gun_name.position = Vector2(28, 122)
	_gun_name.clip_text = true
	_gun_name.size = Vector2(SIZE.x - 32, 10)
	add_child(_gun_name)
	# Locked heroes: the challenge that frees them, where the stats go.
	_perk.visible = false
	_perk.position = Vector2(4, 88)
	_perk.size = Vector2(SIZE.x - 8, 30)
	_perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_perk)
	_status.position = Vector2(0, 137)
	_status.size = Vector2(SIZE.x, 10)
	add_child(_status)
	_join.position = Vector2(0, 60)
	_join.size = Vector2(SIZE.x, 24)
	add_child(_join)
	_refresh()


func set_hero(index: int) -> void:
	hero_index = posmod(index, CharacterDB.ORDER.size())
	if interactive:
		skin_id = Profile.skin_of(hero_id())
		finish_id = Profile.finish_of(hero_id())
	_refresh()


## Online partners: show the look they picked.
func set_look(skin: StringName, finish: StringName) -> void:
	skin_id = skin
	finish_id = finish
	_refresh()


## Next / previous skin for this hero (locked ones preview, not saved).
func cycle_skin(step: int) -> void:
	if not joined or is_ready or not interactive or is_locked():
		return
	var list := SkinDB.skins(hero_id())
	var at := 0
	for i in list.size():
		if list[i].id == skin_id:
			at = i
	var entry: Dictionary = list[posmod(at + step, list.size())]
	skin_id = entry.id
	if SkinDB.is_unlocked(entry):
		Profile.set_skin(hero_id(), skin_id)
	_pop(&"ui_hover")


## Next / previous finish for this hero's starter gun.
func cycle_finish(step: int) -> void:
	if not joined or is_ready or not interactive or is_locked():
		return
	var list := SkinDB.finishes()
	var at := 0
	for i in list.size():
		if list[i].id == finish_id:
			at = i
	var entry: Dictionary = list[posmod(at + step, list.size())]
	finish_id = entry.id
	if SkinDB.is_unlocked(entry):
		Profile.set_finish(hero_id(), finish_id)
	_pop(&"ui_hover")


func _pop(sound: StringName) -> void:
	Sound.play(sound)
	_hero.scale = Vector2(1.25, 0.8)
	create_tween().tween_property(_hero, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh()
	changed.emit()


## The skin or finish on show isn't earned yet.
func look_locked() -> bool:
	return not SkinDB.is_unlocked(SkinDB.skin(hero_id(), skin_id)) or not SkinDB.is_unlocked(SkinDB.finish(finish_id))


func hero_id() -> StringName:
	return CharacterDB.ORDER[hero_index]


func browse(step: int) -> void:
	if not joined or is_ready or not interactive:
		return
	set_hero(hero_index + step)
	Sound.play(&"ui_hover")
	_hero.scale = Vector2(0.6, 1.3)
	create_tween().tween_property(_hero, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	changed.emit()


func set_ready(value: bool) -> void:
	if not joined or value == is_ready:
		return
	if value and (is_locked() or look_locked()):
		Sound.play(&"empty_click")
		return
	is_ready = value
	Sound.play(&"ui_click" if value else &"ui_back")
	if value:
		_bounce = 1.0
		_hero.scale = Vector2(1.3, 0.7)
		create_tween().tween_property(_hero, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_refresh()
	ready_changed.emit(value)


func set_joined(value: bool, device_id := -1) -> void:
	joined = value
	device = device_id
	is_ready = false
	if value:
		Sound.play(&"ui_open")
		scale = Vector2(0.8, 1.2)
		pivot_offset = SIZE * 0.5
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	var def := CharacterDB.get_character(hero_id())
	var showing := joined
	for node in [_hero, _plinth, _name, _title, _stats, _gun_icon, _gun_name, _status]:
		node.visible = showing
	_left.visible = showing and interactive and not is_ready
	_right.visible = _left.visible
	_join.visible = not joined
	_tag.text = player_label if player_label != "" else "P%d" % (slot + 1)
	_device_icon.texture = KEYBOARD if device == -1 else (GAMEPAD if device >= 0 else null)
	_device_icon.visible = joined
	_atlas.atlas = SkinDB.hero_texture(load(def.sheet), hero_id(), skin_id)
	_atlas.region = Rect2(0, 0, 16, 16)
	_name.text = String(def.name).to_upper()
	_name.add_theme_color_override(&"font_color", def.color)
	var skin := SkinDB.skin(hero_id(), skin_id)
	_title.text = String(def.title) if skin_id == SkinDB.CLASSIC else String(skin.name)
	_title.add_theme_color_override(&"font_color", Wood.MUTED if skin_id == SkinDB.CLASSIC else Wood.GOLD)
	var gun := GunDB.get_gun(def.gun)
	_gun_icon.texture = SkinDB.gun_texture(def.gun, finish_id)
	var finish := SkinDB.finish(finish_id)
	# The row only fits ~12 letters: a finish shows its name in gold (the icon
	# already shows which gun it is).
	_gun_name.text = String(gun.name) if finish_id == SkinDB.STANDARD else String(finish.name)
	_gun_name.add_theme_color_override(&"font_color", Wood.TEXT if finish_id == SkinDB.STANDARD else Wood.GOLD)
	if is_ready:
		_status.text = "READY!"
		_status.add_theme_color_override(&"font_color", Wood.GOLD)
	elif not interactive:
		_status.text = "CHOOSING..."
		_status.add_theme_color_override(&"font_color", Wood.MUTED)
	else:
		_status.text = ("PRESS ENTER" if device == -1 else "PRESS A") if device != -2 else ""
		_status.add_theme_color_override(&"font_color", Wood.MUTED)
	_frame.modulate = Wood.GOLD * Color(1.3, 1.3, 1.3) if is_ready else (Color(def.color, 1.0) if joined else Color(0.5, 0.45, 0.45))
	# A hero still locked behind a challenge: a silhouette and the challenge.
	var locked := joined and is_locked()
	_hero.modulate = Color(0.04, 0.03, 0.05) if locked else Color.WHITE
	_stats.visible = joined and not locked
	_gun_icon.visible = joined and not locked
	_gun_name.visible = joined and not locked
	_perk.visible = locked
	if locked:
		var challenge := ChallengeDB.for_id(hero_id())
		_name.text = "???"
		_name.add_theme_color_override(&"font_color", Wood.MUTED)
		_title.text = "LOCKED"
		_perk.text = String(challenge.get("desc", ""))
		_status.text = "SEE THE CODEX"
		_status.add_theme_color_override(&"font_color", Color("e0394c"))
		_frame.modulate = Color(0.45, 0.4, 0.4)
	elif joined and look_locked():
		# A skin or finish not earned yet, in short (the full wording is in the
		# unlock toast / README). A skin: two lines where the stats go. A
		# finish: the gun row itself turns red with its goal.
		if not SkinDB.is_unlocked(skin):
			_stats.visible = false
			_perk.visible = true
			_perk.text = "Skin locked\n%s" % SkinDB.short_progress(skin)
			_hero.modulate = Color(0.55, 0.5, 0.6)
		if not SkinDB.is_unlocked(finish):
			_gun_name.text = SkinDB.short_progress(finish)
			_gun_name.add_theme_color_override(&"font_color", Color("e0394c"))
		_status.text = "LOCKED LOOK"
		_status.add_theme_color_override(&"font_color", Color("e0394c"))
	_stats.queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_bounce = maxf(0.0, _bounce - delta * 2.0)
	if joined:
		if is_ready:
			# Victory pose, hopping.
			_atlas.region = Rect2(16, 96, 16, 16)
			_hero.position.y = 15 - absf(sin(_time * 7.0)) * 3.0
		else:
			# Walk in place, turning to show every side.
			var dir: int = [0, 3, 1, 2][int(_time / 1.6) % 4]
			_atlas.region = Rect2(dir * 16, (int(_time * 7.0) % 4) * 16, 16, 16)
			_hero.position.y = 15 - (1.0 if int(_time * 7.0) % 2 == 0 else 0.0)
		_plinth.modulate = Color(1.0, 1.0, 1.0, 0.55 + 0.25 * sin(_time * 3.0))
	else:
		_join.modulate.a = 0.55 + 0.45 * sin(_time * 4.0)
	if is_ready:
		_frame.self_modulate = Color(1, 1, 1, 0.75 + 0.25 * sin(_time * 6.0))
	else:
		_frame.self_modulate = Color.WHITE


func _gui_input(event: InputEvent) -> void:
	# Mouse: click the hero to change skin, the gun row to change its finish
	# (right click goes back), anywhere else below the hero to ready up.
	if event is InputEventMouseButton and event.pressed and interactive and joined and device == -1:
		var p: Vector2 = event.position
		var step := -1 if event.button_index == MOUSE_BUTTON_RIGHT else 1
		if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			return
		if p.y >= 14 and p.y < 64 and p.x > 22 and p.x < SIZE.x - 22:
			cycle_skin(step)
		elif p.y >= 119 and p.y < 134:
			cycle_finish(step)
		elif p.y > 60 and event.button_index == MOUSE_BUTTON_LEFT:
			set_ready(not is_ready)


## Hearts / armor, then SPD / DMG / LUCK pips.
func _draw_stats() -> void:
	var def := CharacterDB.get_character(hero_id())
	var x := 0.0
	for i in int(def.hearts):
		_stats.draw_texture(HEART, Vector2(x, 0))
		x += 13
	for i in int(def.armor):
		Hud.draw_shield(_stats, Vector2(x + 1, 0))
		x += 12
	var font := get_theme_default_font()
	var rows := [["SPD", _pips_speed(def)], ["DMG", _pips_damage(def)], ["LCK", _pips_luck(def)]]
	for i in rows.size():
		var y := 13.0 + i * 9.0
		_stats.draw_string(font, Vector2(0, y + 6), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Wood.MUTED)
		for p in 5:
			var on: bool = p < int(rows[i][1])
			_stats.draw_rect(Rect2(26 + p * 11, y + 1, 9, 5), Color("ffcb8d") if on else Color("3b3643"))
			if on:
				_stats.draw_rect(Rect2(26 + p * 11, y + 1, 9, 1), Color("ffe18d"))


static func _pips_speed(def: Dictionary) -> int:
	var speed := Stats.compute(Stats.Stat.MOVE_SPEED, def.mods)
	return clampi(roundi((speed - 70.0) / 6.0) + 1, 1, 5)


static func _pips_damage(def: Dictionary) -> int:
	var gun := GunDB.get_gun(def.gun)
	var dps := float(gun.damage) * float(gun.rate) * Stats.compute(Stats.Stat.DAMAGE, def.mods) * Stats.compute(Stats.Stat.FIRE_RATE, def.mods)
	return clampi(roundi((dps - 12.0) / 4.0), 1, 5)


static func _pips_luck(def: Dictionary) -> int:
	return clampi(1 + roundi(Stats.compute(Stats.Stat.LUCK, def.mods) * 2.0), 1, 5)




func is_locked() -> bool:
	return not Profile.is_unlocked(hero_id())
