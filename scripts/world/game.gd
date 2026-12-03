class_name Game
extends Node2D
## Runs one floor: generates it, builds every room, spawns the players and
## tracks which room each player is in.
##
## Co-op (couch and online) - one shared floor:
## - players can split up and clear different rooms at the same time; a
##   room cleared by anyone is cleared for everyone,
## - enemies are shared (one HP pool; everyone's damage adds up),
## - the boss door only opens when every living player stands at it.
## Couch: each local player has a PlayerInput; when everyone is in the same
## room the screen frames that room (Isaac-style), when they split up it
## becomes split-screen. Online: the host is authoritative for the world
## (see Net); handlers below named net_* apply host messages, rq_* serve
## client requests on the host.

const GAME_SCENE := "res://scenes/game.tscn"
const END_SCENE := "res://scenes/end_screen.tscn"
const GATE_RADIUS := 64.0
const WORLD_GLOW := preload("res://resources/world_glow.tres")
const SCREEN_FX := preload("res://shaders/screen_fx.gdshader")
const CRT := preload("res://shaders/crt.gdshader")

var map: FloorMap
var theme: Dictionary
var players: Array[Player] = []
var hud: Node
var juice: Juice
var horror: Horror
var ambient_node: CanvasModulate
## True once rooms + players exist (network messages wait for this).
var net_ready := false

var _world := Node2D.new()
var _bullets := Node2D.new()
var _fx := Node2D.new()
var _rooms := {}          # Vector2i -> Room
var _enemies := {}        # name -> enemy / boss node
var _placed: Array = []   # item/gun ids already put on this floor
var _transitioning := {}  # Player -> true
var _ending := false
var _overlay: ShaderMaterial
var _gate_toast_cooldown := 0.0
var _net_counter := 0
var _main_view: PlayerView
var _split_layer := CanvasLayer.new()
var _split_holder := Control.new()
var _split_views: Array[PlayerView] = []
var _split_active := false


func _ready() -> void:
	add_to_group(&"game")
	if not Run.active:
		# Launched directly (F6) - start a quick solo run.
		Run.start_new([&"ninja"])
	theme = FloorThemes.get_theme(Run.floor_number)
	map = FloorMap.generate(Run.floor_seed(), Run.floor_number)
	Run.save_floor_start()
	Profile.best("deepest", Run.floor_number)
	_build_world()
	_build_rooms()
	_spawn_players()
	_build_view()
	Sound.play_music(theme.music)
	Sound.set_ambience(float(theme.ambience))
	Events.player_died.connect(_on_player_died)
	Events.floor_started.emit(Run.floor_number)
	net_ready = true
	Net.flush_queue()


func _build_world() -> void:
	var env := WorldEnvironment.new()
	env.environment = WORLD_GLOW
	add_child(env)
	var modulate_node := CanvasModulate.new()
	modulate_node.color = theme.ambient
	add_child(modulate_node)
	ambient_node = modulate_node
	_world.y_sort_enabled = true
	_world.add_to_group(&"world")
	add_child(_world)
	_bullets.z_index = 5
	_bullets.add_to_group(&"bullet_layer")
	add_child(_bullets)
	_fx.z_index = 7
	_fx.add_to_group(&"fx_layer")
	add_child(_fx)


func _build_rooms() -> void:
	# Sorted so every machine builds (and rolls) rooms in the same order.
	var cells := map.rooms.keys()
	cells.sort()
	for cell in cells:
		var room := Room.new()
		room.setup(map.rooms[cell], map, theme, Run.floor_number, self)
		_world.add_child(room)
		_rooms[cell] = room


func _spawn_players() -> void:
	# Gamepad 0 also drives the keyboard player unless someone else owns it.
	PlayerInput.keyboard_uses_pad0 = true
	for state in Run.players:
		if state.device == 0 and Run.is_local(state):
			PlayerInput.keyboard_uses_pad0 = false
	var start := Geo.room_center(FloorMap.START)
	for i in Run.players.size():
		var state := Run.players[i]
		var player := Player.new()
		player.setup(state, Run.is_local(state))
		player.position = start + Vector2(-12 * (Run.players.size() - 1) + 24 * i, 20)
		player.name = "Player%d" % i
		_world.add_child(player)
		player.cell = FloorMap.START
		player.set_light(float(theme.light) * (0.65 if Run.omen() == "darkness" else 1.0))
		players.append(player)
		if player.is_local:
			state.synergy_unlocked.connect(_on_synergy)
			if not state.has_meta(&"net_synced"):
				state.set_meta(&"net_synced", true)
				state.changed.connect(Net.mark_state_dirty.bind(state.index))
			Net.mark_state_dirty(state.index)
		if state.hp <= 0:
			state.hp = 1
		player.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(0.25 + 0.1 * i)
		tween.tween_property(player, "modulate:a", 1.0, 0.2)
		Fx.poof(player.global_position + Vector2(0, -6))


func local_players() -> Array[Player]:
	var result: Array[Player] = []
	for player in players:
		if player.is_local:
			result.append(player)
	return result


func _build_view() -> void:
	_main_view = PlayerView.main_view(self)
	_main_view.frame_room(FloorMap.START, true)
	# Couch co-op split-screen panes (shown only when players split up).
	_split_layer.layer = 2
	_split_layer.visible = false
	_split_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_split_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split_layer.add_child(_split_holder)
	add_child(_split_layer)
	var locals := local_players()
	if locals.size() > 1:
		for player in locals:
			var view := PlayerView.split_view(_split_holder, get_viewport().world_2d)
			view.player = player
			_split_views.append(view)
		get_viewport().size_changed.connect(_layout_split)
		_layout_split()

	var overlay_layer := CanvasLayer.new()
	overlay_layer.layer = 5
	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay = ShaderMaterial.new()
	_overlay.shader = SCREEN_FX
	_overlay.set_shader_parameter(&"vignette", 0.3 + 0.12 * (Run.floor_number - 1))
	overlay.material = _overlay
	overlay_layer.add_child(overlay)
	add_child(overlay_layer)
	Fx.link(self, Events.player_hurt, func(_p: Node2D) -> void:
		var tween := create_tween()
		tween.tween_method(func(v: float) -> void: _overlay.set_shader_parameter(&"damage", v), 1.0, 0.0, 0.4))
	# White flash (item pickups, last kills).
	var flash := ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1, 1, 1, 0)
	overlay_layer.add_child(flash)
	Fx.link(self, Events.screen_flash, func(amount: float) -> void:
		flash.color.a = clampf(amount * float(Settings.value(&"flash_strength")), 0.0, 0.8)
		var tween := flash.create_tween()
		tween.set_ignore_time_scale(true)
		tween.tween_property(flash, "color:a", 0.0, 0.25))
	horror = Horror.new()
	horror.setup(self, theme, _overlay, ambient_node)
	add_child(horror)
	juice = Juice.new()
	juice.game = self
	add_child(juice)
	var revive := Revive.new()
	revive.game = self
	_world.add_child(revive)

	hud = load("res://scripts/ui/hud.gd").new()
	hud.set(&"game", self)
	add_child(hud)
	var crt_layer := CanvasLayer.new()
	crt_layer.layer = 50
	crt_layer.set_script(load("res://scripts/ui/crt.gd"))
	var screen := ColorRect.new()
	screen.name = "Screen"
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crt_material := ShaderMaterial.new()
	crt_material.shader = CRT
	screen.material = crt_material
	crt_layer.add_child(screen)
	add_child(crt_layer)
	add_child(load("res://scripts/ui/reticle.gd").new())
	add_child(load("res://scripts/ui/pause_menu.gd").new())
	var cheats: Node = load("res://scripts/ui/cheat_menu.gd").new()
	cheats.set(&"game", self)
	add_child(cheats)


## 2 players side by side, 3-4 in quadrants (1px gap).
func _layout_split() -> void:
	var size := get_viewport().get_visible_rect().size
	var count := _split_views.size()
	for i in count:
		var rect: Rect2
		if count == 2:
			rect = Rect2(Vector2(i * size.x * 0.5, 0), Vector2(size.x * 0.5, size.y))
		else:
			rect = Rect2(Vector2((i % 2) * size.x * 0.5, (i / 2) * size.y * 0.5), size * 0.5)
		var container := _split_views[i].container
		container.position = rect.position + Vector2(2, 2)
		container.size = rect.size - Vector2(4, 4)


func _physics_process(delta: float) -> void:
	if _ending:
		return
	for player in players:
		if player.is_local and player.is_alive() and not _transitioning.has(player):
			_track_room(player)
	_update_boss_gate(delta)
	_update_low_health()


func _process(_delta: float) -> void:
	_update_views()


## One shared room view while the local players are together; split-screen
## (couch) when they're in different rooms.
func _update_views() -> void:
	var locals := local_players()
	var focus: Player = null
	var cells := {}
	for player in locals:
		if player.is_alive():
			cells[player.cell] = true
			if focus == null:
				focus = player
	if focus == null:
		# Everyone here is down: spectate a living partner (online).
		for player in players:
			if player.is_alive():
				focus = player
				break
	if focus == null and not players.is_empty():
		focus = players[0]
	var split := _split_views.size() > 1 and cells.size() > 1
	if split != _split_active:
		_split_active = split
		_split_layer.visible = split
		for view in _split_views:
			view.cell = Vector2i(-999, -999)
	if split:
		for view in _split_views:
			view.follow(view.player, view.container.size)
	elif focus:
		_main_view.frame_room(focus.cell)


## Which room is a local player in? Crossing a doorway starts a transition.
func _track_room(player: Player) -> void:
	var now := Geo.cell_at(player.global_position + Vector2(0, -3))
	if now == player.cell or not _rooms.has(now):
		return
	var step := now - player.cell
	var dir := Geo.OFFSETS.find(step)
	if dir < 0:
		player.cell = now
		return
	# Curse room doors bite whoever walks through them (fliers excepted).
	var door := map.door_between(player.cell, dir)
	var bite := door != null and door.kind == "curse" and not player.is_flying()
	_enter_room(player, now, Geo.opposite(dir), bite)


## Moves a local player through the door into `cell` (entering via `side`).
func _enter_room(player: Player, cell: Vector2i, side: int, bite := false) -> void:
	_transitioning[player] = true
	player.cell = cell
	player.controllable = false
	var target := Geo.room_origin(cell) + Geo.entry_point(side)
	var tween := create_tween()
	tween.tween_property(player, "global_position", target, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		player.place_at(target)
		player.controllable = true
		_transitioning.erase(player)
		var room: Room = _rooms[cell]
		room.mark_visited()
		if bite:
			player.hurt(1, target + Vector2(0, -12))
			Events.toast.emit("THE DOOR BITES")
		Net.request(&"rq_enter", [cell, player.state.index])
		Events.room_entered.emit(player, room))


## Boss doors stay shut until every living player is gathered at one.
func _update_boss_gate(delta: float) -> void:
	_gate_toast_cooldown -= delta
	var boss_room: Room = _rooms.get(map.boss_cell)
	if boss_room == null:
		return
	var living: Array[Player] = []
	for player in players:
		if player.is_alive():
			living.append(player)
	for dir in 4:
		var door := boss_room.get_door(dir)
		if door == null:
			continue
		if boss_room.info.cleared or boss_room.combat:
			door.info.gate_closed = false
			continue
		var all_here := not living.is_empty()
		var local_here := false
		for player in living:
			var near := player.global_position.distance_to(door.global_position) <= GATE_RADIUS
			all_here = all_here and near
			if near and player.is_local:
				local_here = true
		door.info.gate_closed = not all_here
		if local_here and not all_here and _gate_toast_cooldown <= 0.0:
			_gate_toast_cooldown = 2.0
			Events.toast.emit("EVERYONE MUST BE HERE TO FACE THE BOSS")


func _update_low_health() -> void:
	var low := 0.0
	for player in local_players():
		if player.is_alive() and player.state.hp <= 2 and player.state.armor == 0:
			low = 1.0
	_overlay.set_shader_parameter(&"low_health", low)


# --- Rolls (no duplicates on a floor) ----------------------------------------------------

## Online every machine must roll the same things, so only the floor's own
## history counts; offline the players' inventories are excluded too.
func roll_item(pool: String, rng: RandomNumberGenerator) -> StringName:
	var exclude := _placed.duplicate()
	var rarity := 0.0
	var luck := 0.0
	if not Net.is_online():
		for state in Run.players:
			exclude.append_array(state.items)
			if state.active != &"":
				exclude.append(state.active)
			luck = maxf(luck, state.stat(Stats.Stat.LUCK))
			rarity = maxf(rarity, state.stat(Stats.Stat.RARITY))
	exclude.append_array(Run.locked)
	var id := ItemDB.roll(rng, pool, Run.floor_number, luck, exclude, rarity)
	_placed.append(id)
	return id


func roll_gun(rng: RandomNumberGenerator) -> StringName:
	var exclude := _placed.duplicate()
	var rarity := 0.0
	var luck := 0.0
	if not Net.is_online():
		for state in Run.players:
			for gun in state.guns:
				exclude.append(gun.id)
			luck = maxf(luck, state.stat(Stats.Stat.LUCK))
			rarity = maxf(rarity, state.stat(Stats.Stat.RARITY))
	exclude.append_array(Run.locked)
	var id := GunDB.roll(rng, Run.floor_number, luck, exclude, rarity)
	_placed.append(id)
	return id


func roll_trinket(rng: RandomNumberGenerator) -> StringName:
	var exclude := _placed.duplicate()
	var rarity := 0.0
	if not Net.is_online():
		for state in Run.players:
			exclude.append(state.trinket)
			rarity = maxf(rarity, state.stat(Stats.Stat.RARITY))
	exclude.append_array(Run.locked)
	var id := TrinketDB.roll(rng, exclude, rarity)
	_placed.append(id)
	return id


func room_node(cell: Vector2i) -> Room:
	return _rooms.get(cell)


func rooms() -> Dictionary:
	return _rooms


## Host: unique names for things spawned at runtime (same on every machine).
func net_name(prefix: String) -> String:
	_net_counter += 1
	return "%s%d" % [prefix, _net_counter]


func register_enemy(node: Node2D) -> void:
	_enemies[String(node.name)] = node


func _enemy(node_name: String) -> Node2D:
	var node: Node2D = _enemies.get(node_name)
	return node if is_instance_valid(node) else null


func _player(index: int) -> Player:
	return players[index] if index >= 0 and index < players.size() else null


# --- Floor flow ----------------------------------------------------------------------

## Host: the boss is down.
func on_boss_defeated(room: Room) -> void:
	# Downed co-op partners get back up.
	for player in players:
		if not player.is_alive() and player.is_local:
			player.revive(2)
	Net.broadcast(&"net_boss_defeated", [])
	if Run.is_last_floor():
		await get_tree().create_timer(2.5, false).timeout
		_end_everywhere("victory")
		return
	_open_trapdoor(room)
	Net.broadcast(&"net_trapdoor", [room.cell])


func _open_trapdoor(room: Room) -> void:
	var trapdoor := room.add_trapdoor()
	trapdoor.entered.connect(func(_p: Node2D) -> void: Net.request(&"rq_descend", []))
	Events.toast.emit("THE WAY DOWN IS OPEN")


func _descend() -> void:
	if _ending:
		return
	_ending = true
	Sound.play(&"trapdoor")
	for player in players:
		player.controllable = false
		var tween := create_tween()
		tween.tween_property(player, "scale", Vector2(0.2, 0.2), 0.4)
		tween.parallel().tween_property(player, "modulate:a", 0.0, 0.4)
	# Downed partners come back at half a heart.
	for state in Run.players:
		if state.hp <= 0:
			state.hp = 1
	Run.next_floor()
	await get_tree().create_timer(0.5, false).timeout
	SceneFader.change_scene(GAME_SCENE, 0.6)


func _on_synergy(id: StringName) -> void:
	var def: Dictionary = SynergyDB.SYNERGIES[id]
	Sound.play(&"synergy")
	Events.synergy.emit(def.name, def.desc)


func _on_player_died(_player: Node2D) -> void:
	if not Net.is_authority():
		return
	_check_party_dead()


## Host: the run ends when nobody is left standing.
func _check_party_dead() -> void:
	for state in Run.players:
		if state.hp > 0:
			return
	if _ending:
		return
	_ending = true
	Sound.stop_music(1.0)
	await get_tree().create_timer(1.6, false).timeout
	_end_everywhere("death")


func _end_everywhere(result: String) -> void:
	Net.broadcast(&"net_end", [result])
	_finish_run(result)


func _finish_run(result: String) -> void:
	_ending = true
	if result != "victory":
		Run.death_note = _death_note()
	Run.end_run(result)
	Sound.play(&"victory" if result == "victory" else &"game_over")
	SceneFader.change_scene(END_SCENE, 0.8)


# --- Network: messages from other machines ---------------------------------------------

func net_player(index: int, pos: Vector2, aim: float, move: Vector2, cell: Vector2i) -> void:
	var player := _player(index)
	if player and not player.is_local:
		player.apply_remote(pos, aim, move, cell)


func net_state(index: int, data: Dictionary) -> void:
	var player := _player(index)
	if player and not player.is_local:
		player.state.apply_remote_dict(data)
		if Net.is_authority() and player.state.hp <= 0:
			_check_party_dead()


func net_player_event(index: int, kind: String, data: Dictionary) -> void:
	var player := _player(index)
	if player and not player.is_local:
		player.remote_event(kind, data)
		if kind == "hurt" and juice:
			juice.mark_hurt(player.cell)


func net_shot(index: int, data: Dictionary) -> void:
	var player := _player(index)
	if player and not player.is_local:
		player.gun.remote_fire(data)


func net_world_event(kind: String, data: Dictionary) -> void:
	match kind:
		"bomb":
			Bomb.place(data.pos, _player(int(data.player)))
		"ping":
			var who := _player(int(data.player))
			if who:
				Ping.spawn(data.pos, CharacterDB.get_character(who.state.character).color, String(data.word))
		"revive":
			var downed := _player(int(data.player))
			if downed and downed.is_local:
				downed.revive(int(data.hp))
			Events.callout.emit("REVIVED!", Color("a8e070"))
		"unlock":
			var door: FloorMap.DoorInfo = map.doors.get(data.door)
			if door and door.key_locked:
				door.key_locked = false
				Sound.play(&"unlock")


func net_room_fight(cell: Vector2i, is_boss := false) -> void:
	var room := room_node(cell)
	if room:
		room.net_begin_combat(is_boss)


func net_spawn_enemy(cell: Vector2i, id: StringName, node_name: String, local: Vector2, elite := "") -> void:
	var room := room_node(cell)
	if room and _enemy(node_name) == null:
		room.spawn_enemy_local(id, node_name, local, true, elite)


func net_spawn_boss(cell: Vector2i, boss_id: StringName, node_name: String) -> void:
	var room := room_node(cell)
	if room and _enemy(node_name) == null:
		room.spawn_boss_local(boss_id, node_name, true)


func net_enemies(_cell: Vector2i, data: Array) -> void:
	for entry in data:
		var node := _enemy(entry[0])
		if node == null:
			continue
		if node is Boss:
			node.call(&"apply_net", entry[1], entry[2], entry[3], entry[4], entry[5])
		else:
			node.call(&"apply_net", entry[1], entry[2], entry[3])


func net_bullets(batch: Array) -> void:
	for entry in batch:
		EnemyBullet.fire(entry[0], entry[1], entry[2], entry[3], entry[4])


func net_enemy_dead(node_name: String) -> void:
	var node := _enemy(node_name)
	if node:
		node.call(&"net_die")


func net_room_cleared(cell: Vector2i) -> void:
	var room := room_node(cell)
	if room:
		room.finish_clear()


func net_visited(cell: Vector2i) -> void:
	var room := room_node(cell)
	if room:
		room.mark_visited()


func net_spawn_pickup(cell: Vector2i, kind: String, node_name: String, start: Vector2, land: Vector2) -> void:
	var room := room_node(cell)
	if room and room.get_node_or_null(NodePath(node_name)) == null:
		room.spawn_pickup_local(kind, node_name, start, land)


func net_remove_pickup(cell: Vector2i, node_name: String, collected := false) -> void:
	var room := room_node(cell)
	if room:
		room.remove_pickup(node_name, collected)


func net_grant_pickup(kind: String, index: int) -> void:
	var player := _player(index)
	if player and player.is_local:
		Pickup.apply(kind, player.state, player.global_position)


func net_spawn_pedestal(cell: Vector2i, node_name: String, type: String, id: StringName, local: Vector2, stand: bool) -> void:
	var room := room_node(cell)
	if room and room.get_node_or_null(NodePath(node_name)) == null:
		room._spawn_pedestal_local(node_name, type, id, local, stand)


func net_pedestal_set(cell: Vector2i, node_name: String, type: String, id: StringName, price: int) -> void:
	var room := room_node(cell)
	var pedestal := room.get_node_or_null(NodePath(node_name)) as Pedestal if room else null
	if pedestal:
		pedestal.price = price
		pedestal.set_content(type, id)


func net_grant_pedestal(index: int, type: String, id: StringName, price: int, cell: Vector2i, node_name: String) -> void:
	var player := _player(index)
	if player == null or not player.is_local:
		return
	var dropped := Pedestal.grant(player, type, id, price, null)
	if not dropped.is_empty():
		Net.request(&"rq_pedestal_put", [cell, node_name, "trinket" if type == "trinket" else "item", dropped])


func net_spawn_chest(cell: Vector2i, node_name: String, locked: bool, local: Vector2) -> void:
	var room := room_node(cell)
	if room and room.get_node_or_null(NodePath(node_name)) == null:
		room.spawn_chest_local(node_name, locked, local)


func net_chest_opened(cell: Vector2i, node_name: String) -> void:
	var room := room_node(cell)
	var chest := room.get_node_or_null(NodePath(node_name)) as Chest if room else null
	if chest:
		chest.open_visual()


func net_boss_defeated() -> void:
	for player in players:
		if not player.is_alive() and player.is_local:
			player.revive(2)


func net_trapdoor(cell: Vector2i) -> void:
	var room := room_node(cell)
	if room:
		_open_trapdoor(room)


func net_descend() -> void:
	_descend()


func net_end(result: String) -> void:
	_finish_run(result)


func net_clear_bullets() -> void:
	EnemyBullet.clear_all()


func net_peer_left(peer_id: int) -> void:
	for player in players:
		if player.state.peer_id == peer_id and player.is_alive():
			player.state.hp = 0
			player.state.changed.emit()
			Events.toast.emit("%s LEFT THE GAME" % CharacterDB.get_character(player.state.character).name.to_upper())
	if Net.is_authority():
		_check_party_dead()


## Host: positions of every enemy in rooms with a fight going on.
func net_enemy_snapshots() -> Array:
	var result := []
	for cell in _rooms:
		var room: Room = _rooms[cell]
		if not room.combat:
			continue
		var data := []
		for child in room.get_children():
			if child.is_in_group(&"enemies") and child.has_method(&"snapshot"):
				data.append(child.call(&"snapshot"))
		if not data.is_empty():
			result.append([cell, data])
	return result


# --- Network: requests served by the host (sender peer first) ------------------------------

func rq_enter(_peer: int, cell: Vector2i, index: int) -> void:
	var room := room_node(cell)
	var player := _player(index)
	if room == null or player == null:
		return
	player.cell = cell
	room.player_entered(player)
	Net.broadcast(&"net_visited", [cell])


func rq_damage(_peer: int, node_name: String, amount: float, knock: Vector2, _crit: bool) -> void:
	var node := _enemy(node_name)
	if node and node.has_method(&"apply_remote_damage"):
		node.call(&"apply_remote_damage", amount, knock)


func rq_status(_peer: int, node_name: String, kind: String, value: float) -> void:
	var node := _enemy(node_name)
	if node == null:
		return
	if kind == "burn":
		node.call(&"ignite", value)
	elif kind == "chill":
		node.call(&"chill", value)
	elif kind == "fear":
		node.call(&"terrify", value)
	elif kind in ["poison", "bleed"]:
		node.call(&"add_dot", kind, value)


func rq_pickup(peer: int, cell: Vector2i, node_name: String, index: int) -> void:
	var room := room_node(cell)
	var pickup := room.get_node_or_null(NodePath(node_name)) as Pickup if room else null
	if pickup == null or not pickup.collectable:
		return
	var kind := pickup.kind
	room.remove_pickup(node_name, true)
	Net.broadcast(&"net_remove_pickup", [cell, node_name, true])
	Net.send_to(peer, &"net_grant_pickup", [kind, index])


func rq_take(peer: int, cell: Vector2i, node_name: String, index: int) -> void:
	var room := room_node(cell)
	var pedestal := room.get_node_or_null(NodePath(node_name)) as Pedestal if room else null
	if pedestal == null:
		return
	var taken := pedestal.take_for_remote()
	if taken.is_empty():
		return
	Net.broadcast(&"net_pedestal_set", [cell, node_name, taken[0], &"", 0])
	Net.send_to(peer, &"net_grant_pedestal", [index, taken[0], taken[1], taken[2], cell, node_name])


func rq_pedestal_put(_peer: int, cell: Vector2i, node_name: String, type: String, id: StringName) -> void:
	var room := room_node(cell)
	var pedestal := room.get_node_or_null(NodePath(node_name)) as Pedestal if room else null
	if pedestal:
		pedestal.price = 0
		pedestal.set_content(type, id)
		Net.broadcast(&"net_pedestal_set", [cell, node_name, type, id, 0])


func rq_chest(_peer: int, cell: Vector2i, node_name: String) -> void:
	var room := room_node(cell)
	var chest := room.get_node_or_null(NodePath(node_name)) as Chest if room else null
	if chest:
		chest.open_and_reward()


func rq_active(_peer: int, effect: String, cell: Vector2i, origin: Vector2) -> void:
	ActiveItems.apply_world(effect, room_node(cell), origin)


func rq_descend(_peer: int) -> void:
	if _ending:
		return
	Net.broadcast(&"net_descend", [])
	_descend()


## Co-op: a player walks into the door of a room that is mid-fight and
## joins it (the doors stay shut from the inside until it's cleared).
func join_fight(player: Player, cell: Vector2i, side: int) -> void:
	if _transitioning.has(player) or player.cell == cell or not _rooms.has(cell):
		return
	_enter_room(player, cell, side)
	Events.toast.emit("JOINING THE FIGHT!")


func rq_sacrifice(_peer: int, cell: Vector2i) -> void:
	var room := room_node(cell)
	if room:
		for child in room.get_children():
			if child is Altar:
				room.sacrifice_reward(child.global_position)
				return


func rq_gamble(_peer: int, cell: Vector2i) -> void:
	var room := room_node(cell)
	if room:
		for child in room.get_children():
			if child is SlotMachine:
				room.gamble_reward(child.global_position + Vector2(0, 14))
				return


## "KILLED BY THE MAW" in a boss fight, else "DIED IN THE CATACOMBS".
func _death_note() -> String:
	for player in local_players():
		var room := room_node(player.cell)
		if room and room.get(&"boss") and is_instance_valid(room.get(&"boss")):
			return "KILLED BY " + String(room.get(&"boss").call(&"display_name")).to_upper()
	return "DIED IN " + String(theme.name).to_upper()
