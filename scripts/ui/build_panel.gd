class_name BuildPanel
extends Control
## "What am I running?" - a player's whole build, Isaac-pause style:
## guns, every item (framed in its quality colour, newest last), active
## synergies, the stat sheet, and a detail line for the selected item.
## World pixels (lives under a 3x-scaled root). Used by the pause screen
## (navigable with arrows / d-pad / mouse) and the hold-I overlay.

const SIZE := Vector2(232, 192)
const SLOT := 18
const PER_ROW := 11
const INK := Color("0d1111")

var state: PlayerState
var interactive := false
var _selected := 0
var _entries: Array = []   # [kind, id] for items then guns
var _hover := -1
var _time := 0.0


func _ready() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS if interactive else Control.MOUSE_FILTER_IGNORE
	var bg := Wood.panel("nine_path_bg_2")
	bg.size = SIZE
	bg.show_behind_parent = true
	add_child(bg)


func set_state(player_state: PlayerState) -> void:
	state = player_state
	_selected = clampi(_selected, 0, maxi(0, _entry_count() - 1))
	queue_redraw()


func _entry_count() -> int:
	return state.items.size() + state.guns.size() + (1 if state and state.trinket != &"" else 0) if state else 0


func _rebuild_entries() -> void:
	_entries.clear()
	for id in state.items:
		_entries.append(["item", id])
	for gun in state.guns:
		_entries.append(["gun", gun.id])
	if state.trinket != &"":
		_entries.append(["trinket", state.trinket])


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func move_selection(step: Vector2i) -> void:
	if _entries.is_empty():
		return
	var count := _entries.size()
	_selected = clampi(_selected + step.x + step.y * PER_ROW, 0, count - 1)
	Sound.play(&"ui_hover")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = _slot_at(event.position)
		if _hover >= 0:
			_selected = _hover


func _slot_at(p: Vector2) -> int:
	for i in _entries.size():
		if _slot_rect(i).has_point(p):
			return i
	return -1


func _slot_rect(i: int) -> Rect2:
	var items := state.items.size()
	if i < items:
		return Rect2(Vector2(8 + (i % PER_ROW) * (SLOT + 2), 26 + mini(i / PER_ROW, 2) * (SLOT + 2)), Vector2(SLOT, SLOT))
	if i >= items + state.guns.size():
		return Rect2(Vector2(SIZE.x - 8 - SLOT, 4), Vector2(SLOT, SLOT))
	var g := i - items
	return Rect2(Vector2(8 + g * 27, 96), Vector2(25, SLOT))


func _draw() -> void:
	if state == null:
		return
	_rebuild_entries()
	var font := get_theme_default_font()
	var who := CharacterDB.get_character(state.character)
	var name := state.display_name if state.display_name != "" else String(who.name)
	Hud.outlined(self, font, Vector2(8, 13), "%s  -  BUILD" % name.to_upper(), 8, who.color)
	Hud.outlined(self, font, Vector2(8, 23), "ITEMS  %d" % state.items.size(), 8, Wood.MUTED)
	if state.items.is_empty():
		Hud.outlined(self, font, Vector2(10, 40), "nothing yet - find some loot!", 8, Color("695953"))
	# Item grid.
	for i in _entries.size():
		var entry: Array = _entries[i]
		var rect := _slot_rect(i)
		var quality := 0
		var tex: Texture2D
		if entry[0] == "item":
			var item := ItemDB.get_item(entry[1])
			quality = int(item.quality)
			tex = ItemDB.icon(entry[1])
		elif entry[0] == "trinket":
			quality = int(TrinketDB.get_trinket(entry[1]).quality) + 1
			tex = TrinketDB.icon(entry[1])
		else:
			quality = int(GunDB.get_gun(entry[1]).quality)
			tex = GunDB.icon(entry[1])
		var frame_color: Color = ItemDB.QUALITY_COLORS[quality]
		draw_rect(rect, Color(0.05, 0.06, 0.06, 0.8))
		draw_rect(rect, frame_color * Color(1, 1, 1, 0.8), false)
		if entry[0] == "gun" and state.guns[i - state.items.size()].id == state.current_gun().get("id"):
			draw_rect(rect.grow(1), Wood.GOLD, false)
		draw_texture(tex, (rect.position + (rect.size - tex.get_size()) * 0.5).round())
		if entry[0] == "item" and state.active == entry[1]:
			Hud.outlined(self, font, rect.position + Vector2(1, 7), "Q", 8, Wood.GOLD)
		if i == _selected and (interactive or _hover >= 0):
			var pulse := 0.6 + 0.4 * sin(_time * 8.0)
			draw_rect(rect.grow(2), Color(1, 1, 1, pulse), false)
	Hud.outlined(self, font, Vector2(8, 91), "GUNS", 8, Wood.MUTED)
	Hud.outlined(self, font, Vector2(SIZE.x - 12 - SLOT - 40, 13), "TRINKET", 8, Wood.MUTED)
	if state.trinket == &"":
		draw_rect(Rect2(Vector2(SIZE.x - 8 - SLOT, 4), Vector2(SLOT, SLOT)), Color("3b3643"), false)
	Hud.outlined(self, font, Vector2(8, 123), "STATS", 8, Wood.MUTED)
	# Detail line for the selected entry (or the newest item).
	var detail_index := _selected if interactive or _hover >= 0 else state.items.size() - 1
	if detail_index >= 0 and detail_index < _entries.size():
		var entry: Array = _entries[detail_index]
		var title := ""
		var desc := ""
		var quality := 0
		if entry[0] == "item":
			var item := ItemDB.get_item(entry[1])
			title = item.name
			desc = item.desc
			quality = int(item.quality)
			for mod in item.get("mods", []):
				desc += "  " + Stats.describe(mod)
		elif entry[0] == "trinket":
			var trinket := TrinketDB.get_trinket(entry[1])
			title = trinket.name + "  (trinket)"
			desc = trinket.desc
			quality = int(trinket.quality) + 1
		else:
			var gun := GunDB.get_gun(entry[1])
			title = gun.name
			desc = gun.desc
			quality = int(gun.quality)
		Hud.outlined(self, font, Vector2(8, 158), "%s  [%s]" % [title.to_upper(), ItemDB.QUALITY_NAMES[quality].to_upper()], 8, ItemDB.QUALITY_COLORS[quality])
		draw_string(font, Vector2(8, 168), desc, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 16, 8, Wood.TEXT)
	# Synergies.
	var syn := []
	for id in state.synergies:
		syn.append(String(SynergyDB.SYNERGIES[id].name).to_upper())
	if not syn.is_empty():
		Hud.outlined(self, font, Vector2(8, 184), "SYNERGY: " + ", ".join(syn), 8, Color.from_hsv(fmod(_time * 0.5, 1.0), 0.45, 1.0))
	# Stat sheet on the right of the guns row.
	var stats := [
		["DMG", "x%.2f" % state.stat(Stats.Stat.DAMAGE)],
		["RATE", "x%.2f" % state.stat(Stats.Stat.FIRE_RATE)],
		["SPD", "%d" % roundi(state.stat(Stats.Stat.MOVE_SPEED))],
		["RNG", "x%.2f" % state.stat(Stats.Stat.RANGE)],
		["LUCK", "%.1f" % state.stat(Stats.Stat.LUCK)],
		["CRIT", "%d%%" % roundi(state.stat(Stats.Stat.CRIT_CHANCE) * 100.0)],
	]
	for i in stats.size():
		var x := 8.0 + (i % 3) * 76.0
		var y := 133.0 + (i / 3) * 10.0
		draw_string(font, Vector2(x, y), stats[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Wood.MUTED)
		draw_string(font, Vector2(x + 28, y), stats[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Wood.TEXT)
