class_name CheatMenu
extends CanvasLayer
## Testing menu inside a run (F1 or `): spawn or give any item, gun or
## trinket, spawn any monster (elite or not) or boss, drop pickups, chests
## and a trapdoor; edit your build (BUILD tab: click to remove); and
## toggle cheats (invincible, infinite ammo, no reload, one-hit kills,
## rapid fire, always crit, super speed, flight, frozen monsters, active
## always charged) plus money, healing, map reveal, teleport and skip floor.
##
## Spawns go through the same host paths as the game itself (pedestals,
## pickups, monsters and bosses are broadcast), so it works solo, couch and
## as an online host. Online clients can't use it (the host owns the world).
## Toggles last until the run ends (they reset when a new run starts).

const TABS := ["BUILD", "ITEMS", "GUNS", "TRINKETS", "MONSTERS", "BOSSES", "DROPS", "CHEATS"]
const TAB_WIDTHS := [34, 34, 30, 52, 54, 40, 36, 40]
const ELITE_CYCLE := ["", "frenzied", "bloated", "spectral"]
const COUNT_CYCLE := [1, 3, 5, 10]
const PICKUP_KINDS := ["coin", "coin5", "heart", "heart_half", "key", "bomb", "ammo", "armor"]
## [flag, button label, what it does]
const TOGGLES := [
	["god", "INVINCIBLE", "Nothing can hurt you"],
	["infinite_ammo", "INFINITE AMMO", "Reloading never uses up your reserve"],
	["bottomless", "NO RELOAD", "Your magazine never runs dry"],
	["one_hit", "ONE-HIT KILLS", "Every hit kills, bosses too"],
	["rapid_fire", "RAPID FIRE", "Triple fire rate"],
	["always_crit", "ALWAYS CRIT", "Every shot is a crit"],
	["super_speed", "SUPER SPEED", "Run 70% faster"],
	["flight", "FLIGHT", "Fly over pits and rocks"],
	["freeze_monsters", "FREEZE MONSTERS", "Monsters and their bullets stand still"],
	["instant_active", "ACTIVE READY", "Your active item recharges instantly"],
]

## True while the menu is up (the reticle hands the cursor to the menu).
static var is_open := false
## Toggle cheats (static: they survive the scene reload between floors).
static var god := false
static var infinite_ammo := false
static var bottomless := false
static var one_hit := false
static var rapid_fire := false
static var always_crit := false
static var super_speed := false
static var flight := false
static var freeze_monsters := false
static var instant_active := false
## Any stat-changing toggle on (a cheap check in PlayerState.stat).
static var any_on := false
static var _run_seed := -1


## Stat cheats, applied on top of the build (PlayerState.stat).
static func adjust_stat(which: Stats.Stat, value: float) -> float:
	match which:
		Stats.Stat.FIRE_RATE:
			return value * 3.0 if rapid_fire else value
		Stats.Stat.CRIT_CHANCE:
			return 1.0 if always_crit else value
		Stats.Stat.MOVE_SPEED:
			return value * 1.7 if super_speed else value
		Stats.Stat.FLIGHT:
			return maxf(value, 1.0) if flight else value
	return value


static func reset_toggles() -> void:
	for toggle in TOGGLES:
		CheatMenu.set_toggle(toggle[0], false)


static func set_toggle(flag: String, on: bool) -> void:
	match flag:
		"god": god = on
		"infinite_ammo": infinite_ammo = on
		"bottomless": bottomless = on
		"one_hit": one_hit = on
		"rapid_fire": rapid_fire = on
		"always_crit": always_crit = on
		"super_speed": super_speed = on
		"flight": flight = on
		"freeze_monsters": freeze_monsters = on
		"instant_active": instant_active = on
	any_on = rapid_fire or always_crit or super_speed or flight


static func get_toggle(flag: String) -> bool:
	match flag:
		"god": return god
		"infinite_ammo": return infinite_ammo
		"bottomless": return bottomless
		"one_hit": return one_hit
		"rapid_fire": return rapid_fire
		"always_crit": return always_crit
		"super_speed": return super_speed
		"flight": return flight
		"freeze_monsters": return freeze_monsters
		"instant_active": return instant_active
	return false

var game: Node
var _root := Control.new()
var _dim := ColorRect.new()
var _tab := 0
var _tab_buttons: Array[Button] = []
var _search := LineEdit.new()
var _mode_button: Button
var _elite_button: Button
var _count_button: Button
var _clear_button: Button
var _scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _info := Label.new()
var _give := false
var _elite := 0
var _count := 0
var _held_control := {}   # player -> controllable before opening
var _wide := 86.0        # text button width for the current tab


func _ready() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	is_open = false
	# A new run starts clean (the same run keeps its toggles floor to floor).
	if Run.run_seed != _run_seed:
		_run_seed = Run.run_seed
		reset_toggles()
	_dim.color = Color(0.02, 0.03, 0.03, 0.7)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.visible = false
	add_child(_dim)
	_root.visible = false
	_root.theme = Wood.theme()
	add_child(_root)
	var back := Wood.panel()
	back.set_anchors_preset(Control.PRESET_TOP_LEFT)
	back.position = Vector2(6, 4)
	back.size = Vector2(372, 208)
	_root.add_child(back)

	var x := 12.0
	for i in TABS.size():
		var button := Wood.button(TABS[i], _select_tab.bind(i), TAB_WIDTHS[i])
		button.position = Vector2(x, 9)
		x += TAB_WIDTHS[i] + 2
		_root.add_child(button)
		_tab_buttons.append(button)

	_search.placeholder_text = "search..."
	_search.position = Vector2(14, 27)
	_search.add_theme_font_size_override(&"font_size", 8)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.06, 0.05, 0.05, 0.95)
	field.border_color = Wood.MUTED
	field.set_border_width_all(1)
	field.content_margin_left = 3
	field.content_margin_right = 3
	field.content_margin_top = 1
	field.content_margin_bottom = 1
	_search.add_theme_stylebox_override(&"normal", field)
	var focused := field.duplicate() as StyleBoxFlat
	focused.border_color = Wood.GOLD
	_search.add_theme_stylebox_override(&"focus", focused)
	_search.add_theme_color_override(&"font_color", Wood.TEXT)
	_search.add_theme_color_override(&"font_placeholder_color", Wood.MUTED)
	# Size last: it grows to the default style first and never shrinks back.
	_search.size = Vector2(110, 0)
	_search.text_changed.connect(func(_t: String) -> void: _rebuild())
	_root.add_child(_search)
	_mode_button = Wood.button("", _toggle_mode, 74)
	_mode_button.position = Vector2(130, 27)
	_root.add_child(_mode_button)
	_elite_button = Wood.button("", _cycle_elite, 74)
	_elite_button.position = Vector2(130, 27)
	_root.add_child(_elite_button)
	_count_button = Wood.button("", _cycle_count, 50)
	_count_button.position = Vector2(208, 27)
	_root.add_child(_count_button)
	_clear_button = Wood.button("REMOVE ALL", _clear_build, 74)
	_clear_button.position = Vector2(130, 27)
	_root.add_child(_clear_button)
	var hint := Wood.label("F1: CLOSE", 8, Wood.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.position = Vector2(236, 29)
	hint.size = Vector2(132, 12)
	_root.add_child(hint)

	_scroll.position = Vector2(14, 48)
	_scroll.size = Vector2(356, 125)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(_scroll)
	_grid.add_theme_constant_override(&"h_separation", 2)
	_grid.add_theme_constant_override(&"v_separation", 2)
	_scroll.add_child(_grid)

	_info.position = Vector2(14, 176)
	_info.size = Vector2(356, 30)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.add_theme_font_size_override(&"font_size", 8)
	_info.add_theme_color_override(&"font_color", Wood.TEXT)
	_info.add_theme_color_override(&"font_shadow_color", Wood.INK)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_info)

	get_viewport().size_changed.connect(_fit)
	_fit()
	_select_tab(0)


func _exit_tree() -> void:
	is_open = false


func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	_root.scale = Vector2.ONE * 3.0
	_root.size = size / 3.0
	_root.position = ((size - Vector2(384, 216) * 3.0) * 0.5).round()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = event.physical_keycode
	if key == KEY_F1 or key == KEY_QUOTELEFT or (is_open and key == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if is_open:
			close()
		elif key != KEY_ESCAPE:
			open()


func open() -> void:
	if is_open or get_tree().paused:
		return
	if not Net.is_authority():
		Events.toast.emit("ONLY THE HOST CAN USE CHEATS")
		return
	is_open = true
	if not Net.is_online():
		get_tree().paused = true
	for player in _players():
		_held_control[player] = player.controllable
		player.controllable = false
	_root.show()
	_dim.show()
	_rebuild()
	_search.size = Vector2(110, 0)   # in the tree now: shrink to the slim style
	_search.grab_focus.call_deferred()
	Sound.play(&"ui_open")


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.hide()
	_dim.hide()
	_search.release_focus()
	for player in _held_control:
		if is_instance_valid(player):
			player.controllable = _held_control[player]
	_held_control.clear()
	if not Net.is_online():
		get_tree().paused = false
	Sound.play(&"ui_back")


# --- Layout -----------------------------------------------------------------

func _select_tab(index: int) -> void:
	_tab = index
	for i in _tab_buttons.size():
		_tab_buttons[i].modulate = Color(1.25, 1.15, 0.8) if i == index else Color(0.75, 0.75, 0.75)
	_search.text = ""
	_rebuild()


func _rebuild() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var tab: String = TABS[_tab]
	_mode_button.visible = tab in ["ITEMS", "GUNS", "TRINKETS"]
	_mode_button.text = "MODE: GIVE" if _give else "MODE: SPAWN"
	_elite_button.visible = tab == "MONSTERS"
	_elite_button.text = "ELITE: " + (String(ELITE_CYCLE[_elite]).to_upper() if _elite > 0 else "NONE")
	_count_button.visible = tab == "MONSTERS"
	_count_button.text = "x%d" % COUNT_CYCLE[_count]
	_clear_button.visible = tab == "BUILD"
	_search.visible = tab != "CHEATS"
	_info.text = ""
	_wide = 86.0
	match tab:
		"BUILD":
			_grid.columns = 18
			_build_icons()
		"ITEMS":
			_grid.columns = 18
			for id in _sorted(ItemDB.ITEMS, func(id: StringName) -> int: return int(ItemDB.ITEMS[id].quality)):
				var def: Dictionary = ItemDB.ITEMS[id]
				if _matches(id, def.name):
					var kind := "ACTIVE" if def.has("active") else "ITEM"
					_icon(ItemDB.icon(id), ItemDB.quality_color(int(def.quality)), "%s  [%s %s]  %s" % [def.name, ItemDB.QUALITY_NAMES[int(def.quality)].to_upper(), kind, def.desc],
						_take.bind("item", id))
		"GUNS":
			_grid.columns = 18
			for id in _sorted(GunDB.GUNS, func(id: StringName) -> int: return int(GunDB.GUNS[id].quality)):
				var def: Dictionary = GunDB.GUNS[id]
				if _matches(id, def.name):
					_icon(GunDB.icon(id), ItemDB.quality_color(int(def.quality)), "%s  [%s]  %s" % [def.name, GunDB.QUALITY_LETTERS[int(def.quality)], def.desc],
						_take.bind("gun", id))
		"TRINKETS":
			_grid.columns = 18
			for id in TrinketDB.ORDER:
				var def: Dictionary = TrinketDB.TRINKETS[id]
				if _matches(id, def.name):
					_icon(TrinketDB.icon(id), ItemDB.quality_color(int(def.quality) + 1), "%s  [TRINKET]  %s" % [def.name, def.desc],
						_take.bind("trinket", id))
		"MONSTERS":
			_grid.columns = 4
			for id in EnemyDB.ENEMIES:
				var def: Dictionary = EnemyDB.ENEMIES[id]
				if _matches(id, def.name):
					_text(String(def.name).to_upper(), "%s  HP %d" % [def.name, int(def.hp)], _spawn_monster.bind(id))
		"BOSSES":
			_grid.columns = 2
			for id in EnemyDB.BOSS_INFO:
				var def: Dictionary = EnemyDB.BOSS_INFO[id]
				if _matches(id, def.name):
					_text(String(def.name).to_upper(), "%s - %s" % [def.name, def.quote], _spawn_boss.bind(id), 176)
		"DROPS":
			_grid.columns = 4
			for kind in PICKUP_KINDS:
				if _matches(StringName(kind), kind):
					_text(kind.replace("_", " ").to_upper(), "Drop a %s" % kind.replace("_", " "), _drop.bind(kind))
			for entry in [["CHEST", "A chest", _chest.bind(false)], ["LOCKED CHEST", "A locked chest", _chest.bind(true)],
					["RANDOM ITEM", "A random treasure item", _reward.bind("item")], ["RANDOM GUN", "A random gun", _reward.bind("gun")],
					["RANDOM TRINKET", "A random trinket", _reward.bind("trinket")], ["TRAPDOOR", "Open the way down here", _trapdoor]]:
				if _matches(StringName(entry[0]), entry[0]):
					_text(entry[0], entry[1], entry[2])
		"CHEATS":
			_grid.columns = 3
			_wide = 112.0
			# Toggles first (lit gold when on), then one-shot cheats.
			for toggle in TOGGLES:
				var on := get_toggle(toggle[0])
				_text("%s: %s" % [toggle[1], "ON" if on else "OFF"], toggle[2], _toggle.bind(toggle[0]))
				if on:
					_grid.get_child(_grid.get_child_count() - 1).modulate = Color(1.5, 1.3, 0.6)
			_text("FULL HEAL", "Back to full health", _cheat_pick.bind({ "heal": 99 }))
			_text("+1 HEART", "One more heart container", _cheat_pick.bind({ "hearts": 1, "heal": 2 }))
			_text("+2 ARMOR", "Two armor", _cheat_pick.bind({ "armor": 2 }))
			_text("+99 COINS", "Rich", _cheat_pick.bind({ "coins": 99 }))
			_text("+99 KEYS", "Every door", _cheat_pick.bind({ "keys": 99 }))
			_text("+99 BOMBS", "Every wall", _cheat_pick.bind({ "bombs": 99 }))
			_text("REFILL AMMO", "Every gun full", _cheat_pick.bind({ "ammo": 1 }))
			_text("CHARGE ACTIVE", "Your active item is ready", _charge_active)
			_text("KILL ROOM", "Every monster in this room dies", _kill_room)
			_text("CLEAR BULLETS", "Erase every enemy bullet", _clear_bullets)
			_text("REVEAL MAP", "Show every room on the map", _reveal_map)
			_text("GO TO BOSS", "Teleport to the boss room", _go_to_boss)
			_text("NEXT FLOOR", "Skip to the next floor", _next_floor)
			_text("CLEAR BUILD", "Lose every item, gun (but your starter) and trinket", _clear_build)
	_scroll.scroll_vertical = 0


func _sorted(db: Dictionary, quality: Callable) -> Array:
	var ids: Array = db.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var qa: int = quality.call(a)
		var qb: int = quality.call(b)
		return qa < qb if qa != qb else String(a) < String(b))
	return ids


func _matches(id: StringName, name: String) -> bool:
	var query := _search.text.strip_edges().to_lower()
	return query.is_empty() or String(id).to_lower().contains(query) or name.to_lower().contains(query)


func _icon(texture: Texture2D, border: Color, info: String, action: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(18, 18)
	button.icon = texture
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override(&"icon_max_width", 16)
	button.focus_mode = Control.FOCUS_NONE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.07, 0.9)
	style.border_color = border * Color(1, 1, 1, 0.6)
	style.set_border_width_all(1)
	button.add_theme_stylebox_override(&"normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.3, 0.24, 0.18)
	hover.border_color = border
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", hover)
	button.mouse_entered.connect(func() -> void: _info.text = info)
	button.pressed.connect(action)
	_grid.add_child(button)


func _text(label: String, info: String, action: Callable, width := 0.0) -> void:
	var button := Wood.button(label, action, width if width > 0.0 else _wide)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_entered.connect(func() -> void: _info.text = info)
	_grid.add_child(button)


func _toggle_mode() -> void:
	_give = not _give
	_rebuild()


func _cycle_elite() -> void:
	_elite = (_elite + 1) % ELITE_CYCLE.size()
	_rebuild()


func _cycle_count() -> void:
	_count = (_count + 1) % COUNT_CYCLE.size()
	_rebuild()


# --- Who and where ------------------------------------------------------------

func _players() -> Array:
	return get_tree().get_nodes_in_group(&"players").filter(func(p: Node) -> bool: return p.get(&"is_local"))


## The cheats act on the first local player (and the room they stand in).
func _first_player() -> Player:
	for player in _players():
		return player as Player
	return null


func _room() -> Room:
	var player := _first_player()
	return player.call(&"room_node") as Room if player else null


func _near_player(min_d := 24.0, max_d := 56.0) -> Vector2:
	var room := _room()
	var player := _first_player()
	return room.random_free_point(player.global_position, min_d, max_d) if room else player.global_position


func _done(text: String) -> void:
	Sound.play(&"ui_open", Vector2.INF, 1.3)
	_info.text = text


# --- Actions ------------------------------------------------------------------

## Items, guns and trinkets: a free stand on the floor near you (SPAWN) or
## straight into your build (GIVE).
func _take(type: String, id: StringName) -> void:
	var player := _first_player()
	var room := _room()
	if player == null:
		return
	if _give:
		var state := player.state
		match type:
			"item":
				state.add_item(id)
			"gun":
				state.add_gun(id)
			"trinket":
				state.set_trinket(id)
		Profile.discover(id)
		_done("Gave %s" % id)
		return
	if room == null:
		return
	var local := room.to_local(_near_player()).clamp(Vector2(32, 40), Geo.ROOM_SIZE - Vector2(32, 24))
	var node_name: String = game.call(&"net_name", "ped")
	room.call(&"_spawn_pedestal_local", node_name, type, id, local, false)
	Net.broadcast(&"net_spawn_pedestal", [room.cell, node_name, type, id, local, false])
	_done("Spawned %s" % id)


func _spawn_monster(id: StringName) -> void:
	var room := _room()
	if room == null:
		return
	var elite: String = ELITE_CYCLE[_elite]
	for i in COUNT_CYCLE[_count]:
		room.spawn_enemy(id, _near_player(60.0, 140.0), elite)
	_done("Spawned %d %s%s" % [COUNT_CYCLE[_count], (elite + " ") if elite != "" else "", id])


func _spawn_boss(id: StringName) -> void:
	var room := _room()
	if room == null:
		return
	var node_name: String = game.call(&"net_name", "boss")
	room.spawn_boss_local(id, node_name, false)
	Net.broadcast(&"net_spawn_boss", [room.cell, id, node_name])
	Sound.play_music(&"boss", 0.6)
	_done("Spawned %s" % EnemyDB.BOSS_INFO[id].name)
	close()


func _drop(kind: String) -> void:
	var room := _room()
	if room:
		room.drop_pickup(kind, _near_player())
		_done("Dropped %s" % kind)


func _chest(locked: bool) -> void:
	var room := _room()
	if room:
		room.call(&"_spawn_chest", locked, _near_player(30.0, 60.0))
		_done("Spawned a chest")


func _reward(type: String) -> void:
	var room := _room()
	if room:
		room.spawn_reward_pedestal(type, _near_player())
		_done("Spawned a random %s" % type)


func _trapdoor() -> void:
	var room := _room()
	if room:
		game.call(&"_open_trapdoor", room)
		Net.broadcast(&"net_trapdoor", [room.cell])
		close()


func _toggle(flag: String) -> void:
	var on := not get_toggle(flag)
	set_toggle(flag, on)
	for player in _players():
		var state: PlayerState = player.state
		if on and flag == "infinite_ammo":
			state.refill_all_ammo()
		# Stats changed: speed, flight (collision), fire rate, crits.
		state.changed.emit()
	if not on and flag == "freeze_monsters":
		EnemyBullet.frozen_until = 0
	_rebuild()
	_info.text = "%s %s" % [flag.replace("_", " ").to_upper(), "ON" if on else "OFF"]


## Toggles that act every frame: frozen monsters, an always-ready active.
func _process(_delta: float) -> void:
	if get_tree().paused:
		return
	if freeze_monsters:
		EnemyBullet.frozen_until = Time.get_ticks_msec() + 200
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if not bool(node.get(&"_dead")):
				node.call(&"stun", 0.2)
	if instant_active:
		for player in _players():
			var state: PlayerState = player.state
			if not state.active.is_empty():
				var full := int(ItemDB.get_item(state.active).active.charge)
				if state.active_charge < full:
					state.active_charge = full
					state.changed.emit()


func _cheat_pick(pick: Dictionary) -> void:
	for player in _players():
		var state: PlayerState = player.state
		state.call(&"_apply_pick", pick)
		state.changed.emit()
	_done("Done")


func _charge_active() -> void:
	for player in _players():
		var state: PlayerState = player.state
		if not state.active.is_empty():
			state.active_charge = int(ItemDB.get_item(state.active).active.charge)
			state.changed.emit()
	_done("Active charged")


func _kill_room() -> void:
	var room := _room()
	var player := _first_player()
	var killed := 0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node.get(&"room") == room and node.has_method(&"take_damage"):
			node.call(&"take_damage", 999999.0, Vector2.ZERO, false, player)
			killed += 1
	_done("Killed %d" % killed)


func _clear_bullets() -> void:
	EnemyBullet.clear_all()
	Net.broadcast(&"net_clear_bullets", [])
	_done("Bullets cleared")


func _reveal_map() -> void:
	var map: FloorMap = game.get(&"map")
	for cell in map.rooms:
		map.rooms[cell].seen = true
	_done("Map revealed")


func _go_to_boss() -> void:
	var map: FloorMap = game.get(&"map")
	var player := _first_player()
	for cell in map.rooms:
		if map.rooms[cell].type == "boss":
			map.rooms[cell].seen = true
			close()
			game.call(&"_enter_room", player, cell, Geo.Dir.DOWN)
			return


func _next_floor() -> void:
	close()
	Net.request(&"rq_descend", [])


# --- Build editing --------------------------------------------------------------

## BUILD tab: everything the first local player carries; click to remove.
func _build_icons() -> void:
	var player := _first_player()
	if player == null:
		return
	var state := player.state
	var shown := 0
	for id in state.items:
		var def := ItemDB.get_item(id)
		if _matches(id, def.name):
			var kind := "ACTIVE" if def.has("active") else "ITEM"
			_icon(ItemDB.icon(id), ItemDB.quality_color(int(def.quality)), "Click to remove %s  [%s]  %s" % [def.name, kind, def.desc],
				_remove.bind("item", id, 0))
			shown += 1
	for i in range(1, state.guns.size()):
		var id: StringName = state.guns[i].id
		var def := GunDB.get_gun(id)
		if _matches(id, def.name):
			_icon(GunDB.icon(id), ItemDB.quality_color(int(def.quality)), "Click to remove %s  [GUN]  %s" % [def.name, def.desc],
				_remove.bind("gun", id, i))
			shown += 1
	if not state.trinket.is_empty():
		var def := TrinketDB.get_trinket(state.trinket)
		if _matches(state.trinket, def.name):
			_icon(TrinketDB.icon(state.trinket), ItemDB.quality_color(int(def.quality) + 1), "Click to remove %s  [TRINKET]  %s" % [def.name, def.desc],
				_remove.bind("trinket", state.trinket, 0))
			shown += 1
	if shown == 0:
		_info.text = "Nothing to remove: your build is just your starter gun."
	elif state.synergies.size() > 0:
		var names := state.synergies.map(func(s: StringName) -> String: return String(SynergyDB.SYNERGIES[s].name))
		_info.text = "SYNERGIES: " + ", ".join(names)


func _remove(type: String, id: StringName, gun_slot: int) -> void:
	var player := _first_player()
	if player == null:
		return
	var state := player.state
	match type:
		"item":
			state.remove_item(id)
		"gun":
			# Slots shift as guns go, so find it again by id.
			for i in range(1, state.guns.size()):
				if state.guns[i].id == id:
					gun_slot = i
					break
			state.remove_gun(gun_slot)
		"trinket":
			state.set_trinket(&"")
	Sound.play(&"ui_back")
	_rebuild()
	_info.text = "Removed %s" % id


## Wipes the build back to the starter gun (one-time pickups like hearts
## and coins stay).
func _clear_build() -> void:
	for player in _players():
		var state: PlayerState = player.state
		state.items.clear()
		state.active = &""
		state.active_charge = 0
		state.trinket = &""
		while state.guns.size() > 1:
			state.guns.remove_at(state.guns.size() - 1)
		state.gun_index = 0
		state.refresh_after_reroll()
	_rebuild()
	_info.text = "Build cleared"
