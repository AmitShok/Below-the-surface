extends Control
## Death / victory screen (world pixels, 3x): a slow title drop, the run's
## floor and time, one card per player with their whole build (items,
## trinket, guns, kills), and anything unlocked during the run.
## Online: "back to lobby" keeps everyone connected for another run.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"

var _root := Control.new()
var _won := false
var _time := 0.0
var _vignette: ColorRect
var _cards: Array[Control] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_won = Run.outcome == "victory"
	var bg := ColorRect.new()
	bg.color = Color("0a0c0c") if not _won else Color("101a19")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# A slow pulse of colour from the edges (blood red / victory gold).
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\nuniform vec4 tint : source_color;\nuniform float strength = 0.5;\nvoid fragment() {\n\tfloat d = length((UV - 0.5) * vec2(1.6, 1.0));\n\tCOLOR = vec4(tint.rgb, smoothstep(0.35, 1.0, d) * strength);\n}"
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"tint", Color("e0394c") if not _won else Color("ffcb8d"))
	_vignette.material = material
	add_child(_vignette)
	add_child(_root)
	_root.scale = Vector2.ONE * 3.0
	var size := get_viewport().get_visible_rect().size / 3.0
	_root.size = size
	var origin := ((size - Vector2(384, 216)) * 0.5).round()

	var title := Wood.label("YOU ESCAPED THE DEPTHS" if _won else "YOU DIED", 16 if _won else 24, Wood.GOLD if _won else Color("e0394c"))
	title.add_theme_constant_override(&"shadow_offset_x", 3)
	title.add_theme_constant_override(&"shadow_offset_y", 3)
	_root.add_child(title)
	title.position = origin + Vector2(0, 8 if not _won else 14)
	title.size = Vector2(384, 30)
	var minutes := int(Run.elapsed) / 60
	var seconds := int(Run.elapsed) % 60
	var kills := 0
	for state in Run.players:
		kills += state.kills
	var sub := Wood.label("FLOOR %d: %s    %d:%02d    %d KILLS" % [Run.floor_number, String(FloorThemes.get_theme(Run.floor_number).name).to_upper(), minutes, seconds, kills], 8, Wood.MUTED)
	if Run.descent > 0:
		sub.text = DescentDB.level_name(Run.descent) + "    " + sub.text
	_root.add_child(sub)
	sub.position = origin + Vector2(0, 38)
	sub.size = Vector2(384, 10)

	# One card per player.
	var count := Run.players.size()
	var card_w := 92.0 if count > 2 else 120.0
	var start_x := (384.0 - count * card_w - (count - 1) * 4.0) * 0.5
	for i in count:
		var card := _player_card(Run.players[i], card_w)
		card.position = origin + Vector2(start_x + i * (card_w + 4.0), 52)
		_root.add_child(card)
		_cards.append(card)

	# How it ended and the score.
	var score := Run.score()
	var best := Profile.count("best_score")
	var parts := PackedStringArray()
	if Run.death_note != "" and not _won:
		parts.append(Run.death_note)
	parts.append("SCORE %s" % _thousands(score))
	if score >= best and score > 0 and Profile.history.size() > 1:
		parts.append("NEW BEST!")
	if Run.daily:
		parts.append("DAILY BEST %s" % _thousands(Profile.daily_best(Run.daily_date())))
	var score_line := Wood.label("     ".join(parts), 8, Wood.GOLD)
	_root.add_child(score_line)
	score_line.position = origin + Vector2(0, 150)
	score_line.size = Vector2(384, 10)
	score_line.modulate.a = 0.0
	score_line.create_tween().tween_property(score_line, "modulate:a", 1.0, 0.5).set_delay(1.1)
	# Unlocked during this run (and the next Descent level after a win).
	var unlocks: Array = Profile.run_unlocks.duplicate()
	if _won and Run.descent < DescentDB.MAX:
		unlocks.append(StringName(DescentDB.level_name(Run.descent + 1)))
	if not unlocks.is_empty():
		var names := []
		for id in unlocks:
			names.append(Profile.name_of(id).to_upper())
		var label := Wood.label("UNLOCKED:  " + ",  ".join(names), 8, Color("ffe18d"))
		_root.add_child(label)
		label.position = origin + Vector2(0, 162)
		label.size = Vector2(384, 10)
		label.modulate.a = 0.0
		var flash := label.create_tween()
		flash.tween_interval(1.4)
		flash.tween_property(label, "modulate:a", 1.0, 0.5)
		flash.tween_property(label, "modulate", Color(1.5, 1.4, 1.1), 0.25)
		flash.tween_property(label, "modulate", Color.WHITE, 0.5)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", 8)
	buttons.position = origin + Vector2(0, 178)
	buttons.size = Vector2(384, 14)
	_root.add_child(buttons)
	if Net.is_online():
		buttons.add_child(Wood.button("BACK TO LOBBY", func() -> void: SceneFader.change_scene(MENU_SCENE, 0.6), 110))
	else:
		var entries := Run.entries()
		var again := Wood.button("RUN IT BACK", func() -> void:
			Run.start_new(entries)
			SceneFader.change_scene(GAME_SCENE, 0.6), 100)
		buttons.add_child(again)
		again.grab_focus.call_deferred()
		buttons.add_child(Wood.button("MAIN MENU", func() -> void: SceneFader.change_scene(MENU_SCENE, 0.6), 100))
	Sound.play_music(&"game_over" if not _won else &"menu")

	# Entrance: title drops in, cards rise one by one, buttons last.
	title.modulate.a = 0.0
	title.position.y -= 10
	var tween := create_tween().set_parallel()
	tween.tween_property(title, "modulate:a", 1.0, 0.8)
	tween.tween_property(title, "position:y", title.position.y + 10, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	sub.modulate.a = 0.0
	tween.tween_property(sub, "modulate:a", 1.0, 0.6).set_delay(0.5)
	for i in _cards.size():
		var card := _cards[i]
		card.modulate.a = 0.0
		var rest := card.position.y
		card.position.y += 12
		tween.tween_property(card, "modulate:a", 1.0, 0.4).set_delay(0.7 + i * 0.15)
		tween.tween_property(card, "position:y", rest, 0.5).set_delay(0.7 + i * 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	buttons.modulate.a = 0.0
	tween.tween_property(buttons, "modulate:a", 1.0, 0.4).set_delay(1.2)


func _process(delta: float) -> void:
	_time += delta
	(_vignette.material as ShaderMaterial).set_shader_parameter(&"strength", 0.32 + 0.1 * sin(_time * (1.6 if not _won else 1.0)))


func _player_card(state: PlayerState, width: float) -> Control:
	var def := CharacterDB.get_character(state.character)
	var card := Wood.panel("nine_path_bg_2")
	var rows := clampi(ceili((state.items.size() + state.guns.size() + (1 if state.trinket != &"" else 0)) / floorf((width - 12) / 13.0)), 1, 3)
	card.size = Vector2(width, 54 + rows * 13)
	var frame := Wood.panel("nine_path_panel")
	frame.draw_center = false
	frame.size = card.size
	frame.modulate = def.color
	card.add_child(frame)
	var face := TextureRect.new()
	face.texture = SkinDB.hero_texture(load(def.face), state.character, state.skin)
	face.position = Vector2(6, 6)
	if state.hp <= 0 and not _won:
		face.modulate = Color(0.55, 0.35, 0.35)
	card.add_child(face)
	var who := state.display_name if state.display_name != "" else String(def.name)
	var name_label := Wood.label(who.to_upper(), 8, def.color, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.position = Vector2(48, 8)
	name_label.size = Vector2(width - 52, 10)
	card.add_child(name_label)
	var line := Wood.label("%d KILLS" % state.kills, 8, Wood.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	line.position = Vector2(48, 19)
	line.size = Vector2(width - 52, 10)
	card.add_child(line)
	var line2 := Wood.label("%d ITEMS" % state.items.size(), 8, Wood.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	line2.position = Vector2(48, 29)
	line2.size = Vector2(width - 52, 10)
	card.add_child(line2)
	# The build: items, then trinket and guns, as a little icon grid.
	var grid := Control.new()
	grid.position = Vector2(6, 48)
	grid.size = Vector2(width - 12, 52)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icons: Array = []
	for id in state.items:
		icons.append([ItemDB.icon(id), int(ItemDB.get_item(id).quality)])
	if state.trinket != &"":
		icons.append([TrinketDB.icon(state.trinket), int(TrinketDB.get_trinket(state.trinket).quality) + 1])
	for gun in state.guns:
		icons.append([GunDB.icon(gun.id), int(GunDB.get_gun(gun.id).quality)])
	var per_row := int((width - 12) / 13.0)
	var font := get_theme_default_font()
	grid.draw.connect(func() -> void:
		var shown := mini(icons.size(), per_row * 3)
		for i in shown:
			var at := Vector2((i % per_row) * 13, (i / per_row) * 13)
			grid.draw_rect(Rect2(at, Vector2(12, 12)), Color(0.04, 0.05, 0.05, 0.8))
			grid.draw_rect(Rect2(at, Vector2(12, 12)), ItemDB.quality_color(icons[i][1]) * Color(1, 1, 1, 0.6), false)
			var tex: Texture2D = icons[i][0]
			grid.draw_texture_rect(tex, Rect2(at + Vector2(1, 1), Vector2(10, 10)), false)
		if icons.size() > shown:
			grid.draw_string(font, Vector2(0, 50), "+%d more" % (icons.size() - shown), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Wood.MUTED))
	card.add_child(grid)
	return card


static func _thousands(value: int) -> String:
	var text := str(value)
	var out := ""
	while text.length() > 3:
		out = "," + text.substr(text.length() - 3) + out
		text = text.substr(0, text.length() - 3)
	return text + out
