class_name Codex
extends Control
## The Codex (main menu): every item, gun and trinket, plus the challenges
## that unlock the rest. Things you've picked up show in full; things you
## haven't found yet are dark silhouettes; locked ones carry a padlock and
## say which challenge frees them. World pixels (384x216).
##
## Tabs: Q/E, LB/RB or click. Move: arrows / WASD / d-pad / mouse.
## Back: Esc / B.

signal closed

const TABS := ["ITEMS", "GUNS", "TRINKETS", "CHALLENGES", "RECORDS"]
const SLOT := 18
const GAP := 2
const PER_ROW := 11
const GRID := Vector2(18, 48)
const DETAIL := Rect2(254, 44, 114, 140)

var _tab := 0
var _selected := 0
var _entries: Array = []      # [type, id]
var _time := 0.0
var _move_cooldown := 0.0
var _tab_buttons: Array[Button] = []
## Hero faces, loaded up front (textures first loaded inside _draw show blank).
var _faces := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	for id in CharacterDB.ORDER:
		_faces[id] = load(CharacterDB.get_character(id).face)
	size = Vector2(384, 216)
	var panel := Wood.panel("nine_path_bg_2")
	panel.position = Vector2(10, 38)
	panel.size = Vector2(364, 152)
	panel.show_behind_parent = true
	add_child(panel)
	var header := Wood.label("CODEX", 16, Wood.GOLD)
	header.position = Vector2(0, 4)
	header.size = Vector2(384, 18)
	add_child(header)
	var row := HBoxContainer.new()
	row.position = Vector2(44, 22)
	row.add_theme_constant_override(&"separation", 4)
	add_child(row)
	for i in TABS.size():
		var index := i
		var button := Wood.button(TABS[i], func() -> void: _set_tab(index), 56)
		button.focus_mode = Control.FOCUS_NONE
		row.add_child(button)
		_tab_buttons.append(button)
	var back := Wood.button("BACK", close, 52)
	back.position = Vector2(6, 200)
	add_child(back)
	visible = false

func open() -> void:
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	_set_tab(_tab)

func close() -> void:
	if not visible:
		return
	visible = false
	Sound.play(&"ui_back")
	closed.emit()

func _set_tab(index: int) -> void:
	_tab = posmod(index, TABS.size())
	_selected = 0
	_entries.clear()
	match _tab:
		0:
			for id in ItemDB.ITEMS:
				_entries.append(["item", id])
			_entries.sort_custom(func(a: Array, b: Array) -> bool: return _quality(a) < _quality(b) or (_quality(a) == _quality(b) and String(a[1]) < String(b[1])))
		1:
			for id in GunDB.GUNS:
				_entries.append(["gun", id])
			_entries.sort_custom(func(a: Array, b: Array) -> bool: return _quality(a) < _quality(b) or (_quality(a) == _quality(b) and String(a[1]) < String(b[1])))
		2:
			for id in TrinketDB.ORDER:
				_entries.append(["trinket", id])
		3:
			for challenge in ChallengeDB.CHALLENGES:
				_entries.append(["challenge", challenge])
		4:
			for run in Profile.history:
				_entries.append(["run", run])
	for i in _tab_buttons.size():
		_tab_buttons[i].modulate = Color.WHITE if i == _tab else Color(0.6, 0.55, 0.55)
	Sound.play(&"ui_hover")
	queue_redraw()

func _quality(entry: Array) -> int:
	match entry[0]:
		"item":
			return int(ItemDB.ITEMS[entry[1]].quality)
		"gun":
			return int(GunDB.GUNS[entry[1]].quality)
		"trinket":
			return int(TrinketDB.TRINKETS[entry[1]].quality) + 1
	return 0

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_move_cooldown -= delta
	# Gamepad sticks / d-pad held down.
	var move := Vector2i.ZERO
	var stick := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	if stick.length() > 0.5 and _move_cooldown <= 0.0:
		move = Vector2i(roundi(stick.x), roundi(stick.y))
		_move_cooldown = 0.16
	if move != Vector2i.ZERO:
		_move(move)
	queue_redraw()

func _move(step: Vector2i) -> void:
	if _entries.is_empty():
		return
	var per_row := 1 if _tab >= 3 else PER_ROW
	var next := clampi(_selected + step.x + step.y * per_row, 0, _entries.size() - 1)
	if _tab >= 3:
		next = clampi(_selected + step.y, 0, _entries.size() - 1)
	if next != _selected:
		_selected = next
		Sound.play(&"ui_hover")

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				_set_tab(_tab - 1)
			KEY_E:
				_set_tab(_tab + 1)
			KEY_W:
				_move(Vector2i.UP)
			KEY_S:
				_move(Vector2i.DOWN)
			KEY_A:
				_move(Vector2i.LEFT)
			KEY_D:
				_move(Vector2i.RIGHT)
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_set_tab(_tab - 1)
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_set_tab(_tab + 1)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		for i in _entries.size():
			if _rect(i).has_point(event.position):
				if i != _selected:
					_selected = i
					Sound.play(&"ui_hover")
				return

func _rect(i: int) -> Rect2:
	if _tab >= 3:
		return Rect2(Vector2(18, 44 + i * 11), Vector2(232, 10))
	return Rect2(GRID + Vector2((i % PER_ROW) * (SLOT + GAP), (i / PER_ROW) * (SLOT + GAP)), Vector2(SLOT, SLOT))

# --- Drawing -----------------------------------------------------------------------------

func _draw() -> void:
	if not visible:
		return
	var font := get_theme_default_font()
	# Completion counter.
	var found := 0
	var total := 0
	for entry in _entries:
		if entry[0] == "run":
			continue
		if entry[0] == "challenge":
			total += 1
			found += 1 if Profile.is_done(entry[1].id) else 0
		else:
			total += 1
			found += 1 if Profile.is_found(entry[1]) else 0
	var counter := ("COMPLETED %d / %d" if _tab == 3 else "DISCOVERED %d / %d") % [found, total]
	if _tab == 4:
		counter = "RUNS %d  WINS %d  BEST %d" % [Profile.count("runs"), Profile.count("wins"), Profile.count("best_score")]
		found = Profile.count("wins")
		total = maxi(1, Profile.count("runs"))
	Hud.outlined(self, font, Vector2(18, 183), counter, 8, Wood.MUTED)
	if _tab != 4:
		draw_rect(Rect2(140, 178, 106, 4), Hud.INK)
		draw_rect(Rect2(141, 179, 104.0 * found / maxf(1.0, total), 2), Wood.GOLD)
	if _tab == 3:
		_draw_challenges(font)
	elif _tab == 4:
		_draw_runs(font)
	else:
		_draw_grid()
	_draw_detail(font)

func _draw_grid() -> void:
	for i in _entries.size():
		var entry: Array = _entries[i]
		var rect := _rect(i)
		var id: StringName = entry[1]
		var known := Profile.is_found(id)
		var unlocked := Profile.is_unlocked(id)
		var quality := _quality(entry)
		var frame: Color = ItemDB.QUALITY_COLORS[quality] if known else Color("3b3643")
		draw_rect(rect, Color(0.05, 0.06, 0.06, 0.85))
		draw_rect(rect, frame * Color(1, 1, 1, 0.85), false)
		var tex := _icon(entry)
		if tex:
			var at := (rect.position + (rect.size - tex.get_size()) * 0.5).round()
			if known:
				draw_texture(tex, at)
			else:
				# Not found yet: a dark silhouette.
				draw_texture(tex, at, Color(0.13, 0.11, 0.13, 1.0) if unlocked else Color(0.05, 0.04, 0.05, 1.0))
		if not unlocked:
			_draw_padlock(rect.position + Vector2(SLOT - 7, SLOT - 8))
		if i == _selected:
			var pulse := 0.6 + 0.4 * sin(_time * 8.0)
			draw_rect(rect.grow(2), Color(1, 1, 1, pulse), false)

func _draw_challenges(font: Font) -> void:
	for i in _entries.size():
		var challenge: Dictionary = _entries[i][1]
		var rect := _rect(i)
		var complete := Profile.is_done(challenge.id)
		if i == _selected:
			draw_rect(rect.grow(1), Color(1, 1, 1, 0.12 + 0.06 * sin(_time * 6.0)))
		var color := Wood.GOLD if complete else Wood.TEXT
		Hud.outlined(self, font, rect.position + Vector2(2, 8), String(challenge.name).to_upper(), 8, color)
		# Progress bar.
		var progress := clampf(float(Profile.count(challenge.counter)) / float(challenge.goal), 0.0, 1.0)
		draw_rect(Rect2(rect.position + Vector2(118, 3), Vector2(64, 5)), Hud.INK)
		draw_rect(Rect2(rect.position + Vector2(119, 4), Vector2(62.0 * progress, 3)), Color("a8e070") if complete else Color("79b8ce"))
		# What it unlocks.
		var x := rect.position.x + 190.0
		for id in challenge.unlocks:
			var tex := _icon([_type_of(id), id])
			if tex:
				draw_texture_rect(tex, Rect2(Vector2(x, rect.position.y - 0.5), Vector2(11, 11)), false, Color.WHITE if complete else Color(0.15, 0.13, 0.15))
				x += 14.0

func _draw_detail(font: Font) -> void:
	draw_rect(DETAIL, Color(0.04, 0.05, 0.05, 0.6))
	draw_rect(DETAIL, Color("3b3643"), false)
	_selected = clampi(_selected, 0, maxi(0, _entries.size() - 1))
	if _selected >= _entries.size():
		return
	var entry: Array = _entries[_selected]
	var x := DETAIL.position.x + 5
	var y := DETAIL.position.y + 10
	var width := DETAIL.size.x - 10
	if entry[0] == "run":
		_draw_run_detail(font, entry[1], x, y, width)
		return
	if entry[0] == "challenge":
		var challenge: Dictionary = entry[1]
		var complete := Profile.is_done(challenge.id)
		y += _wrap(font, String(challenge.name).to_upper(), x, y, width, Wood.GOLD, true) + 2
		y += _wrap(font, challenge.desc, x, y, width, Wood.TEXT) + 2
		var value := mini(Profile.count(challenge.counter), int(challenge.goal))
		y += _wrap(font, "%d / %d" % [value, int(challenge.goal)], x, y, width, Color("a8e070") if complete else Wood.MUTED) + 6
		Hud.outlined(self, font, Vector2(x, y), "UNLOCKS" if not complete else "UNLOCKED", 8, Wood.MUTED)
		y += 6
		for id in challenge.unlocks:
			var tex := _icon([_type_of(id), id])
			if tex:
				draw_texture_rect(tex, Rect2(Vector2(x, y), Vector2(16, 16)), false, Color.WHITE if complete else Color(0.2, 0.18, 0.2))
			_wrap(font, Profile.name_of(id) if complete else "???", x + 20, y + 11, width - 20, Wood.TEXT)
			y += 20
		return
	var id: StringName = entry[1]
	var known := Profile.is_found(id)
	var unlocked := Profile.is_unlocked(id)
	var quality := _quality(entry)
	var tex := _icon(entry)
	# Big icon.
	if tex:
		var big := Rect2(Vector2(x + (width - 32) * 0.5, y - 4), Vector2(32, 32))
		draw_rect(big.grow(2), Color(0.02, 0.03, 0.03, 0.8))
		draw_texture_rect(tex, Rect2(big.position + (big.size - tex.get_size() * 2.0) * 0.5, tex.get_size() * 2.0), false, Color.WHITE if known else Color(0.13, 0.11, 0.13))
	y += 40
	if not unlocked:
		var challenge := ChallengeDB.for_id(id)
		Hud.outlined(self, font, Vector2(x, y), "LOCKED", 8, Color("e0394c"))
		y += 11
		y += _wrap(font, "Challenge:", x, y, width, Wood.MUTED)
		y += _wrap(font, String(challenge.get("name", "?")), x, y, width, Wood.GOLD) + 2
		_wrap(font, String(challenge.get("desc", "")), x, y, width, Wood.TEXT)
		return
	if not known:
		Hud.outlined(self, font, Vector2(x, y), "???", 8, Wood.MUTED)
		y += 11
		_wrap(font, "Not found yet. Pick it up in a run to learn what it does.", x, y, width, Color("8e7c73"))
		return
	var def := _def(entry)
	y += _wrap(font, String(def.name).to_upper(), x, y, width, ItemDB.QUALITY_COLORS[quality], true)
	var kind := "TRINKET" if entry[0] == "trinket" else ("GUN" if entry[0] == "gun" else ("ACTIVE" if def.has("active") else ("CO-OP ITEM" if def.get("coop", false) else "ITEM")))
	y += _wrap(font, "%s %s" % [ItemDB.QUALITY_NAMES[quality].to_upper(), kind], x, y, width, Wood.MUTED) + 3
	y += _wrap(font, String(def.desc), x, y, width, Wood.TEXT) + 4
	var lines := []
	for mod in def.get("mods", []):
		lines.append([Stats.describe(mod), Color("a8e070") if mod[2] >= 0.0 else Color("ef9597")])
	if entry[0] == "gun":
		lines.append(["Damage %d" % int(def.damage), Color("79b8ce")])
		lines.append(["Fire rate %.1f/s" % float(def.rate), Color("79b8ce")])
		lines.append(["Magazine %d" % int(def.mag), Color("79b8ce")])
	for line in lines:
		if y > DETAIL.end.y - 3:
			break
		y += _wrap(font, line[0], x, y, width, line[1])

## Draws `text` wrapped to `width` (first baseline at y); returns its height.
func _wrap(font: Font, text: String, x: float, y: float, width: float, color: Color, outlined := false) -> float:
	var lines := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, 8)
	if outlined:
		# Hud.outlined is single-line: split by width ourselves.
		var words := text.split(" ")
		var line := ""
		var row := 0
		for word in words:
			var test := word if line == "" else line + " " + word
			if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > width and line != "":
				Hud.outlined(self, font, Vector2(x, y + row * 10), line, 8, color)
				row += 1
				line = word
			else:
				line = test
		Hud.outlined(self, font, Vector2(x, y + row * 10), line, 8, color)
		return (row + 1) * 10.0
	draw_multiline_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, width, 8, -1, color)
	return maxf(10.0, lines.y + 1.0)

func _draw_padlock(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(1, 0), Vector2(4, 3)), Hud.INK)
	draw_rect(Rect2(at + Vector2(2, 1), Vector2(2, 2)), Color(0, 0, 0, 0))
	draw_rect(Rect2(at + Vector2(1, 0), Vector2(4, 1)), Color("abc2bc"))
	draw_rect(Rect2(at + Vector2(1, 0), Vector2(1, 3)), Color("abc2bc"))
	draw_rect(Rect2(at + Vector2(4, 0), Vector2(1, 3)), Color("abc2bc"))
	draw_rect(Rect2(at + Vector2(0, 3), Vector2(6, 5)), Hud.INK)
	draw_rect(Rect2(at + Vector2(1, 4), Vector2(4, 3)), Color("f1c471"))
	draw_rect(Rect2(at + Vector2(2, 5), Vector2(2, 1)), Hud.INK)

func _icon(entry: Array) -> Texture2D:
	match entry[0]:
		"item":
			return ItemDB.icon(entry[1])
		"gun":
			return GunDB.icon(entry[1])
		"trinket":
			return TrinketDB.icon(entry[1])
		"hero":
			return _faces.get(entry[1])
	return null

func _def(entry: Array) -> Dictionary:
	match entry[0]:
		"item":
			return ItemDB.get_item(entry[1])
		"gun":
			return GunDB.get_gun(entry[1])
	return TrinketDB.get_trinket(entry[1])

static func _type_of(id: StringName) -> String:
	if CharacterDB.CHARACTERS.has(id):
		return "hero"
	if ItemDB.ITEMS.has(id):
		return "item"
	if GunDB.GUNS.has(id):
		return "gun"
	return "trinket"


# --- Records -----------------------------------------------------------------------------

func _draw_runs(font: Font) -> void:
	if _entries.is_empty():
		_wrap(font, "No runs yet. Every run you finish is kept here, with its score and build.", 22, 60, 220, Wood.MUTED)
		return
	for i in mini(_entries.size(), 11):
		var run: Dictionary = _entries[i][1]
		var rect := _rect(i)
		if i == _selected:
			draw_rect(rect.grow(1), Color(1, 1, 1, 0.12 + 0.06 * sin(_time * 6.0)))
		var heroes: Array = run.get("heroes", [])
		var face_x := rect.position.x + 1
		for hero in heroes.slice(0, 2):
			var tex: Texture2D = _faces.get(StringName(hero))
			if tex == null:
				continue
			draw_texture_rect(tex, Rect2(Vector2(face_x, rect.position.y - 0.5), Vector2(10, 10)), false)
			face_x += 11
		var won: bool = run.get("won", false)
		var color := Wood.GOLD if won else Wood.TEXT
		var tag := ("D%d " % int(run.descent)) if int(run.get("descent", 0)) > 0 else ""
		if run.get("daily", false):
			tag = "DAILY " + tag
		Hud.outlined(self, font, Vector2(rect.position.x + 26, rect.position.y + 8), "%sF%d  %s" % [tag, int(run.floor), "WIN" if won else "DIED"], 8, color)
		Hud.outlined(self, font, Vector2(rect.position.x, rect.position.y + 8), "%d" % int(run.score), 8, Wood.MUTED, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 2)


func _draw_run_detail(font: Font, run: Dictionary, x: float, y: float, width: float) -> void:
	var won: bool = run.get("won", false)
	y += _wrap(font, String(run.get("note", "")), x, y, width, Wood.GOLD if won else Color("e0394c"), true) + 2
	var names := []
	for hero in run.get("heroes", []):
		names.append(String(CharacterDB.get_character(StringName(hero)).name))
	y += _wrap(font, " & ".join(names) + ("  (co-op)" if run.get("coop", false) else ""), x, y, width, Wood.TEXT)
	var t := int(run.get("time", 0))
	y += _wrap(font, "Floor %d   %d:%02d" % [int(run.floor), t / 60, t % 60], x, y, width, Wood.MUTED)
	y += _wrap(font, "%d kills   %d bosses" % [int(run.kills), int(run.get("bosses", 0))], x, y, width, Wood.MUTED)
	if int(run.get("descent", 0)) > 0:
		y += _wrap(font, DescentDB.level_name(int(run.descent)), x, y, width, Color("e0394c"))
	y += _wrap(font, "SCORE %d" % int(run.score), x, y, width, Wood.GOLD, true) + 2
	# The build: item icons.
	var items: Array = run.get("items", [])
	var per_row := int(width / 13.0)
	for i in mini(items.size(), per_row * 3):
		var at := Vector2(x + (i % per_row) * 13, y + (i / per_row) * 13)
		if ItemDB.ITEMS.has(StringName(items[i])):
			draw_texture_rect(ItemDB.icon(StringName(items[i])), Rect2(at, Vector2(11, 11)), false)
	y += ceilf(mini(items.size(), per_row * 3) / float(per_row)) * 13 + 4
	_wrap(font, String(run.get("date", "")).replace("T", " "), x, minf(y, DETAIL.end.y - 4), width, Color("695953"))
