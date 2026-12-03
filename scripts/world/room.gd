class_name Room
extends Node2D
## One room of the floor, built from its FloorMap.RoomInfo. Every room of
## the floor exists at once at its grid position (so co-op players can be
## in different rooms); a room's fight starts when the first player walks
## in and its doors (shared DoorInfo) shut for everyone until it's cleared.

signal cleared(room: Room)

const WALLS := preload("res://assets/ninja/tiles/walls.png")
const FLOORS := preload("res://assets/ninja/tiles/floors.png")
const FOG := preload("res://assets/ninja/fx/fog.png")
const SHOPKEEPER := preload("res://assets/ninja/characters/Master.png")

var info: FloorMap.RoomInfo
var map: FloorMap
var theme: Dictionary
var floor_number := 1
var cell := Vector2i.ZERO
var room_type := "normal"
## Fight in progress (doors shut).
var combat := false
var boss: Node2D
var game: Node

var _rng := RandomNumberGenerator.new()
var _doors := {}             # dir -> Door
var _blocked := {}           # Vector2i tile -> String kind ("R","B","P","C")
## A* over the floor tiles, so monsters walk around obstacles.
var paths := RoomPaths.new()
var _enemies: Array[Node2D] = []
var _fog: Sprite2D
var _fight_started := false
var _build_index := 0

static var _wall_cache := {}
static var _floor_cache := {}


func setup(room_info: FloorMap.RoomInfo, floor_map: FloorMap, floor_theme: Dictionary, floor_value: int, owner_game: Node) -> void:
	info = room_info
	map = floor_map
	theme = floor_theme
	floor_number = floor_value
	cell = info.cell
	room_type = info.type
	game = owner_game
	_rng.seed = info.seed


func _ready() -> void:
	add_to_group(&"rooms")
	position = Geo.room_origin(cell)
	y_sort_enabled = true
	_build_floor()
	_build_walls()
	_build_doors()
	_build_layout()
	match room_type:
		"start":
			_build_start()
		"treasure":
			_build_treasure()
		"shop":
			_build_shop()
		"secret":
			_build_secret()
		"challenge":
			_build_label("PROVE YOURSELF", Color(0.9, 0.75, 0.5, 0.5))
		"curse":
			_build_curse()
		"sacrifice":
			_build_sacrifice()
	if float(theme.fog) > 0.0:
		_build_fog()
	_build_dread()


# --- Building ----------------------------------------------------------------------

func _build_floor() -> void:
	var key := [theme.floor, theme.floor_tint]
	if not _floor_cache.has(key):
		var image := FLOORS.get_image()
		image.convert(Image.FORMAT_RGBA8)
		var tile: Vector2i = theme.floor
		_floor_cache[key] = ImageTexture.create_from_image(image.get_region(Rect2i(tile * 16, Vector2i(32, 32))))
	var sprite := Sprite2D.new()
	sprite.texture = _floor_cache[key]
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Vector2.ZERO, Geo.inner_rect().size)
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sprite.position = Geo.inner_rect().position
	sprite.modulate = theme.floor_tint
	sprite.z_index = -20
	add_child(sprite)
	# A few darker scuffs so big floors don't look tiled.
	for i in _rng.randi_range(2, 5):
		var scuff := Sprite2D.new()
		scuff.texture = preload("res://assets/art/smoke_puff.png")
		scuff.region_enabled = true
		scuff.region_rect = Rect2(7 * (i % 3), 0, 7, 7)
		scuff.scale = Vector2.ONE * _rng.randf_range(2.0, 4.0)
		scuff.modulate = Color(0, 0, 0, 0.12)
		scuff.position = Vector2(_rng.randf_range(40, Geo.ROOM_W - 40), _rng.randf_range(40, Geo.ROOM_H - 40))
		scuff.z_index = -19
		add_child(scuff)


static func wall_texture(frame: int) -> ImageTexture:
	if _wall_cache.has(frame):
		return _wall_cache[frame]
	var source := WALLS.get_image()
	source.convert(Image.FORMAT_RGBA8)
	var o := Vector2i((frame % 2) * 80, (frame / 2) * 96)
	var out := Image.create(Geo.ROOM_W, Geo.ROOM_H, false, Image.FORMAT_RGBA8)
	var t := Geo.TILE
	var w := Geo.ROOM_W
	var h := Geo.ROOM_H
	# Edges: plain tiles with a stone joint every few tiles.
	var x := t
	var n := 0
	while x < w - t:
		var joint := n % 5 == 2
		out.blit_rect(source, Rect2i(o + Vector2i(24 if joint else 48, 0), Vector2i(t, t)), Vector2i(x, 0))
		out.blit_rect(source, Rect2i(o + Vector2i(24 if joint else 48, 60), Vector2i(t, t)), Vector2i(x, h - t))
		x += t
		n += 1
	var y := t
	n = 0
	while y < h - t:
		var joint := n % 4 == 2
		out.blit_rect(source, Rect2i(o + Vector2i(0, 40 if joint else 16), Vector2i(t, t)), Vector2i(0, y))
		out.blit_rect(source, Rect2i(o + Vector2i(64, 40 if joint else 16), Vector2i(t, t)), Vector2i(w - t, y))
		y += t
		n += 1
	out.blit_rect(source, Rect2i(o, Vector2i(t, t)), Vector2i(0, 0))
	out.blit_rect(source, Rect2i(o + Vector2i(64, 0), Vector2i(t, t)), Vector2i(w - t, 0))
	out.blit_rect(source, Rect2i(o + Vector2i(0, 60), Vector2i(t, t)), Vector2i(0, h - t))
	out.blit_rect(source, Rect2i(o + Vector2i(64, 60), Vector2i(t, t)), Vector2i(w - t, h - t))
	var texture := ImageTexture.create_from_image(out)
	_wall_cache[frame] = texture
	return texture


func _build_walls() -> void:
	var sprite := Sprite2D.new()
	sprite.texture = wall_texture(int(theme.wall))
	sprite.centered = false
	sprite.modulate = theme.wall_tint
	sprite.z_index = -10
	add_child(sprite)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var w := float(Geo.ROOM_W)
	var h := float(Geo.ROOM_H)
	var wall := float(Geo.WALL)
	var half_gap := Geo.DOOR_WIDTH * 0.5
	for dir in 4:
		var has_door := map.door_between(cell, dir) != null
		var horizontal := dir == Geo.Dir.UP or dir == Geo.Dir.DOWN
		var length := w if horizontal else h
		var mid := length * 0.5
		var segments: Array = [[0.0, length]]
		if has_door:
			segments = [[0.0, mid - half_gap], [mid + half_gap, length]]
		for seg in segments:
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			var seg_len: float = seg[1] - seg[0]
			var center: float = (seg[0] + seg[1]) * 0.5
			if horizontal:
				rect.size = Vector2(seg_len, wall)
				shape.position = Vector2(center, wall * 0.5 if dir == Geo.Dir.UP else h - wall * 0.5)
			else:
				rect.size = Vector2(wall, seg_len)
				shape.position = Vector2(wall * 0.5 if dir == Geo.Dir.LEFT else w - wall * 0.5, center)
			shape.shape = rect
			body.add_child(shape)


func _build_doors() -> void:
	for dir in 4:
		var door_info := map.door_between(cell, dir)
		if door_info == null:
			continue
		var door := Door.new()
		door.info = door_info
		door.dir = dir
		door.room = self
		add_child(door)
		_doors[dir] = door


func _build_layout() -> void:
	for row in Geo.ROWS:
		var line: String = info.layout[row]
		for col in Geo.COLS:
			var ch := line[col]
			var tile := Vector2i(col, row)
			match ch:
				"R":
					_add_obstacle("rock", tile)
				"B":
					_add_obstacle("block", tile)
				"C":
					_add_obstacle("crate", tile)
				"P":
					var above := row > 0 and info.layout[row - 1][col] == "P"
					_add_obstacle("pit", tile, above)
				"S":
					Hazard.spikes(self, Geo.tile_center(col, row))


func _add_obstacle(kind: String, tile: Vector2i, pit_above := false) -> void:
	var obstacle := Obstacle.create(kind, tile, pit_above, self)
	add_child(obstacle)
	_blocked[tile] = kind
	paths.set_solid(tile, true, kind == "pit")


func on_obstacle_removed(obstacle: Obstacle) -> void:
	var tile := Geo.tile_at(obstacle.position - Vector2(0, 8))
	_blocked.erase(tile)
	paths.set_solid(tile, false, obstacle.kind == "pit")


func _build_fog() -> void:
	_fog = Sprite2D.new()
	_fog.texture = FOG
	_fog.centered = false
	_fog.region_enabled = true
	_fog.region_rect = Rect2(0, 0, Geo.ROOM_W, Geo.ROOM_H)
	_fog.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var tint: Color = theme.fog_tint
	_fog.modulate = Color(tint.r, tint.g, tint.b, float(theme.fog))
	_fog.z_index = 30
	add_child(_fog)


func _process(delta: float) -> void:
	if _fog:
		_fog.region_rect.position += Vector2(6.0, 2.0) * delta
	if combat:
		_check_clear()


# --- Room types ------------------------------------------------------------------

func _build_start() -> void:
	if floor_number != 1:
		return
	var lines := Controls.help_lines()
	var labels: Array[Label] = []
	for i in lines.size():
		var label := Label.new()
		labels.append(label)
		label.text = lines[i]
		label.add_theme_font_size_override(&"font_size", 8)
		label.modulate = Color(1, 1, 1, 0.45)
		label.add_theme_constant_override(&"shadow_offset_x", 1)
		label.add_theme_constant_override(&"shadow_offset_y", 1)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(Geo.COLS * Geo.TILE, 10)
		label.position = Vector2(Geo.WALL, 128 + i * 12)
		label.z_index = -15
		add_child(label)
	# The help follows the device you use and your bindings.
	Fx.link(self, Controls.device_changed, func(_pad: bool) -> void:
		var fresh := Controls.help_lines()
		for i in labels.size():
			labels[i].text = fresh[i])

func _build_treasure() -> void:
	var center := Geo.ROOM_SIZE * 0.5 + Vector2(0, 8)
	if _rng.randf() < 0.7:
		_add_pedestal("item", game.call(&"roll_item", "treasure", _rng), center)
	else:
		_add_pedestal("gun", game.call(&"roll_gun", _rng), center)


func _build_secret() -> void:
	var center := Geo.ROOM_SIZE * 0.5 + Vector2(0, 8)
	if _rng.randf() < 0.65:
		_add_pedestal("item", game.call(&"roll_item", "secret", _rng), center)
	else:
		_add_pedestal("gun", game.call(&"roll_gun", _rng), center)
	for i in 4:
		_make_pickup("coin", center + Vector2(-40 + i * 26, 40), _build_name("coin"), false)


func _build_shop() -> void:
	var keeper := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = SHOPKEEPER
	atlas.region = Rect2(0, 0, 16, 16)
	keeper.texture = atlas
	keeper.offset = Vector2(0, -8)
	keeper.position = Vector2(Geo.ROOM_W * 0.5, 62)
	add_child(keeper)
	var bob := keeper.create_tween().set_loops()
	bob.tween_property(keeper, "scale", Vector2(1.05, 0.95), 0.6)
	bob.tween_property(keeper, "scale", Vector2.ONE, 0.6)
	var y := 128.0
	var xs := [72.0, 120.0, 168.0, 216.0, 264.0]
	var item: StringName = game.call(&"roll_item", "shop", _rng)
	_add_pedestal("item", item, Vector2(xs[0], y), ItemDB.price(item))
	var gun: StringName = game.call(&"roll_gun", _rng)
	_add_pedestal("gun", gun, Vector2(xs[1], y), GunDB.price(gun))
	var goods := [["heart", 3], ["key", 5], ["bomb", 5], ["ammo", 6], ["armor", 8]]
	FloorMap._shuffle(goods, _rng)
	for i in 2:
		_add_pedestal("pickup", StringName(goods[i][0]), Vector2(xs[2 + i], y), int(goods[i][1]))
	# Half the shops also sell a trinket.
	if _rng.randf() < 0.5:
		var trinket: StringName = game.call(&"roll_trinket", _rng)
		_add_pedestal("trinket", trinket, Vector2(xs[4], y), [6, 9, 12][int(TrinketDB.get_trinket(trinket).quality)])
	else:
		_add_pedestal("pickup", StringName(goods[2][0]), Vector2(xs[4], y), int(goods[2][1]))
	# A slot machine in the corner, for the desperate.
	var machine := SlotMachine.new()
	machine.name = _build_name("slots")
	machine.room = self
	machine.position = Vector2(48, 64)
	add_child(machine)


## Names of things built with the room are the same on every machine.
func _build_name(prefix: String) -> String:
	_build_index += 1
	return "%s_%d_%d_%d" % [prefix, cell.x, cell.y, _build_index]


func _add_pedestal(type: String, id: StringName, local: Vector2, price := 0, stand := true, node_name := "") -> Pedestal:
	var pedestal := Pedestal.new()
	pedestal.name = node_name if node_name != "" else _build_name("ped")
	pedestal.price = price
	pedestal.room = self
	pedestal.show_stand = stand
	pedestal.set_content(type, id)
	pedestal.position = local
	add_child(pedestal)
	return pedestal


## Chest / boss rewards (host decides, clients get net_spawn_pedestal).
func spawn_reward_pedestal(type: String, world: Vector2) -> void:
	if not Net.is_authority():
		return
	var local := to_local(world).clamp(Vector2(32, 40), Geo.ROOM_SIZE - Vector2(32, 24))
	var id: StringName
	match type:
		"item":
			id = game.call(&"roll_item", "treasure", _rng)
		"trinket":
			id = game.call(&"roll_trinket", _rng)
		_:
			id = game.call(&"roll_gun", _rng)
	var node_name: String = game.call(&"net_name", "ped")
	_spawn_pedestal_local(node_name, type, id, local, false)
	Net.broadcast(&"net_spawn_pedestal", [cell, node_name, type, id, local, false])


func _spawn_pedestal_local(node_name: String, type: String, id: StringName, local: Vector2, stand: bool) -> void:
	var pedestal := _add_pedestal(type, id, local, 0, stand, node_name)
	pedestal.scale = Vector2(0.2, 1.8)
	pedestal.create_tween().tween_property(pedestal, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func on_pedestal_taken(_pedestal: Pedestal) -> void:
	pass


# --- Players & fights (host-authoritative) -------------------------------------------

## Called on the host once a player (any machine's) is fully inside.
func player_entered(_player: Node2D) -> void:
	mark_visited()
	if not Net.is_authority() or info.cleared or _fight_started:
		return
	if room_type == "normal":
		_start_fight()
	elif room_type == "boss":
		_start_boss()
	elif room_type == "challenge":
		_challenge_wave = 1
		Events.callout.emit("WAVE 1 / 3", Color("ffcb8d"))
		_start_fight()


func mark_visited() -> void:
	info.visited = true
	map.reveal_around(cell)


func _start_fight() -> void:
	_begin_combat()
	Net.broadcast(&"net_room_fight", [cell])
	_spawn_wave(0)


## Fills the room with a budget of monsters (some of them elites).
func _spawn_wave(bonus: int) -> void:
	var budget := bonus + 3 + mini(floor_number, 5) * 2 + _rng.randi_range(0, 2) + mini(info.distance, 4) / 2
	# Co-op: a few more enemies per extra player.
	budget += (Run.players.size() - 1) * (2 + floor_number)
	var pool := EnemyDB.pool(floor_number)
	var spots := _spawn_spots()
	var picks: Array[StringName] = []
	var guard := 0
	while budget > 0 and guard < 60:
		guard += 1
		var id: StringName = pool[_rng.randi() % pool.size()]
		var cost := int(EnemyDB.get_enemy(id).cost)
		if cost > budget:
			continue
		budget -= cost
		picks.append(id)
	# Elites: rarer early, common deep down.
	var elite_chance := (0.045 + 0.025 * floor_number) * (2.0 if Run.has_descent(4) else 1.0)
	for i in picks.size():
		var spot: Vector2 = spots[i % spots.size()] + Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
		var elite := ""
		if _rng.randf() < elite_chance:
			elite = Enemy.ELITES.keys()[_rng.randi() % Enemy.ELITES.size()]
		spawn_enemy(picks[i], global_position + spot, elite)


## Doors shut (all machines).
func _begin_combat() -> void:
	if _fight_started:
		return
	_fight_started = true
	combat = true
	_set_doors_combat(true)
	Sound.play(&"door_close")


## Client: the host started this room's fight.
func net_begin_combat(is_boss: bool) -> void:
	_begin_combat()
	mark_visited()
	if is_boss:
		Sound.play(&"boss_alert")
		Sound.play_music(&"boss_final" if floor_number >= FloorThemes.FLOOR_COUNT else &"boss", 0.6)


func _start_boss() -> void:
	_begin_combat()
	Net.broadcast(&"net_room_fight", [cell, true])
	Sound.play(&"boss_alert")
	var boss_id: StringName = EnemyDB.boss_for_floor(floor_number, Run.floor_seed())
	var node_name: String = game.call(&"net_name", "boss")
	spawn_boss_local(boss_id, node_name, false)
	Net.broadcast(&"net_spawn_boss", [cell, boss_id, node_name])
	Sound.play_music(&"boss_final" if floor_number >= FloorThemes.FLOOR_COUNT else &"boss", 0.6)


func spawn_boss_local(boss_id: StringName, node_name: String, puppet: bool) -> Node2D:
	var node := Boss.new()
	node.name = node_name
	node.puppet = puppet
	node.setup(boss_id, self, floor_number)
	node.position = Geo.ROOM_SIZE * 0.5 + Vector2(0, -10)
	add_child(node)
	boss = node
	_enemies.append(node)
	game.call(&"register_enemy", node)
	if not puppet:
		node.died.connect(_on_boss_died)
	return node


## Spawns an enemy into this room (also used by bosses and splitters).
## Host only - clients get the same enemy through net_spawn_enemy.
func spawn_enemy(id: StringName, world: Vector2, elite := "") -> Node2D:
	if not Net.is_authority():
		return null
	var local := to_local(world).clamp(Vector2(24, 26), Geo.ROOM_SIZE - Vector2(24, 18))
	var node_name: String = game.call(&"net_name", "e")
	var enemy := spawn_enemy_local(id, node_name, local, false, elite)
	Net.broadcast(&"net_spawn_enemy", [cell, id, node_name, local, elite])
	if not combat and not info.cleared:
		_fight_started = false
		_begin_combat()
		Net.broadcast(&"net_room_fight", [cell])
	return enemy


func spawn_enemy_local(id: StringName, node_name: String, local: Vector2, puppet: bool, elite := "") -> Node2D:
	var enemy := Enemy.new()
	enemy.name = node_name
	enemy.puppet = puppet
	enemy.elite = elite
	enemy.setup(id, self, floor_number)
	enemy.position = local
	add_child(enemy)
	_enemies.append(enemy)
	game.call(&"register_enemy", enemy)
	Sound.play(&"spawn", global_position + local)
	return enemy


func _spawn_spots() -> Array[Vector2]:
	var preferred: Array[Vector2] = []
	var others: Array[Vector2] = []
	for row in Geo.ROWS:
		for col in Geo.COLS:
			var ch: String = info.layout[row][col]
			if RoomLayouts.blocks_walk(ch) or ch == "S":
				continue
			var p := Geo.tile_center(col, row) + Vector2(0, 6)
			var near_door := false
			for dir in _doors:
				if p.distance_to(Geo.door_center(dir)) < 72.0:
					near_door = true
			if near_door:
				continue
			if ch == "e":
				preferred.append(p)
			else:
				others.append(p)
	FloorMap._shuffle(preferred, _rng)
	FloorMap._shuffle(others, _rng)
	preferred.append_array(others)
	if preferred.is_empty():
		preferred.append(Geo.ROOM_SIZE * 0.5)
	return preferred


func _set_doors_combat(on: bool) -> void:
	for dir in _doors:
		var door: Door = _doors[dir]
		door.info.combat = maxi(0, door.info.combat + (1 if on else -1))


func _check_clear() -> void:
	if not Net.is_authority():
		return
	for i in range(_enemies.size() - 1, -1, -1):
		if not is_instance_valid(_enemies[i]) or not _enemies[i].is_in_group(&"enemies"):
			_enemies.remove_at(i)
	if not _enemies.is_empty():
		return
	# Challenge rooms: three waves before the doors open.
	if room_type == "challenge" and _challenge_wave < 3:
		if not _wave_pending:
			_wave_pending = true
			_next_wave()
		return
	finish_clear()
	Net.broadcast(&"net_room_cleared", [cell])
	if room_type == "normal":
		_room_reward()
	if room_type == "challenge":
		_challenge_reward()


## Doors open, bullets vanish, actives charge (every machine).
func finish_clear() -> void:
	if info.cleared and not combat:
		return
	combat = false
	info.cleared = true
	_set_doors_combat(false)
	EnemyBullet.clear_all()
	Sound.play(&"door_open")
	Sound.play(&"room_clear")
	for node in get_tree().get_nodes_in_group(&"players"):
		if node.get(&"is_local"):
			(node.get(&"state") as PlayerState).charge_active()
	Events.room_cleared.emit(self)
	cleared.emit(self)


func _room_reward() -> void:
	var luck := 0.0
	for node in get_tree().get_nodes_in_group(&"players"):
		luck = maxf(luck, float(node.call(&"stat", Stats.Stat.LUCK)))
	if randf() > 0.55 + luck * 0.05 + (0.25 if Run.omen() == "plenty" else 0.0):
		return
	var table := [["coin", 26], ["coin5", 6], ["heart_half", 10], ["heart", 6], ["key", 12], ["bomb", 12], ["ammo", 18], ["armor", 4], ["chest", 7], ["locked_chest", 4], ["trinket", 3]]
	# Descent 3 (Famine): rooms never give hearts.
	if Run.has_descent(3):
		table = table.filter(func(entry: Array) -> bool: return not String(entry[0]).begins_with("heart"))
	var total := 0
	for entry in table:
		total += entry[1]
	var roll := randi() % total
	var pick := "coin"
	for entry in table:
		roll -= entry[1]
		if roll < 0:
			pick = entry[0]
			break
	var at := global_position + random_free_point(Vector2.INF, 0.0, 0.0, true)
	if pick == "trinket":
		spawn_reward_pedestal("trinket", at)
		return
	if pick == "chest" or pick == "locked_chest":
		var node_name: String = game.call(&"net_name", "chest")
		spawn_chest_local(node_name, pick == "locked_chest", to_local(at))
		Net.broadcast(&"net_spawn_chest", [cell, node_name, pick == "locked_chest", to_local(at)])
	else:
		drop_pickup(pick, at)


func spawn_chest_local(node_name: String, locked: bool, local: Vector2) -> Chest:
	var chest := Chest.new()
	chest.name = node_name
	chest.locked = locked
	chest.room = self
	chest.position = local
	add_child(chest)
	return chest


func _on_boss_died(_boss: Node2D) -> void:
	if not Net.is_authority():
		return
	var center := Geo.ROOM_SIZE * 0.5
	var node_name: String = game.call(&"net_name", "ped")
	var id: StringName = game.call(&"roll_item", "boss", _rng)
	_spawn_pedestal_local(node_name, "item", id, center + Vector2(-40, 8), true)
	Net.broadcast(&"net_spawn_pedestal", [cell, node_name, "item", id, center + Vector2(-40, 8), true])
	drop_pickup("heart", global_position + center + Vector2(40, 0))
	game.call(&"on_boss_defeated", self)


func add_trapdoor() -> Trapdoor:
	var trapdoor := Trapdoor.new()
	trapdoor.wall_frame = int(theme.wall)
	trapdoor.position = Geo.ROOM_SIZE * 0.5 + Vector2(0, 30)
	add_child(trapdoor)
	return trapdoor


# --- Helpers used by actors -----------------------------------------------------------

## Host only: drop a pickup and tell everyone (clients ignore the call).
func drop_pickup(kind: String, world: Vector2) -> void:
	if not Net.is_authority():
		return
	var node_name: String = game.call(&"net_name", "pk")
	# The host picks where it lands so every machine shows it in one place.
	var start := to_local(world).clamp(Vector2(24, 26), Geo.ROOM_SIZE - Vector2(24, 18))
	var land := (start + Vector2(randf_range(-14, 14), randf_range(-6, 10))).clamp(Vector2(24, 26), Geo.ROOM_SIZE - Vector2(24, 18))
	_make_pickup(kind, start, node_name, true, land)
	Net.broadcast(&"net_spawn_pickup", [cell, kind, node_name, start, land])


func _make_pickup(kind: String, local: Vector2, node_name: String, toss: bool, land := Vector2.INF) -> Pickup:
	var pickup := Pickup.new()
	pickup.kind = kind
	pickup.name = node_name
	pickup.room = self
	add_child(pickup)
	pickup.position = local
	if toss:
		pickup.call(&"_toss", global_position + land if land != Vector2.INF else Vector2.INF)
	return pickup


## Client side of net_spawn_pickup.
func spawn_pickup_local(kind: String, node_name: String, start: Vector2, land: Vector2) -> void:
	_make_pickup(kind, start, node_name, true, land)


## A walkable point (room space). With `near` set, between min/max distance.
func random_free_point(near: Vector2, min_d: float, max_d: float, local_only := false) -> Vector2:
	for attempt in 40:
		var col := _rng.randi_range(1, Geo.COLS - 2)
		var row := _rng.randi_range(1, Geo.ROWS - 2)
		if _blocked.has(Vector2i(col, row)):
			continue
		var p := Geo.tile_center(col, row) + Vector2(0, 6)
		if near != Vector2.INF:
			var d := (global_position + p).distance_to(near)
			if d < min_d or d > max_d:
				continue
		return p if local_only else global_position + p
	var fallback := Geo.ROOM_SIZE * 0.5
	return fallback if local_only else global_position + fallback


## Secret walls give way to nearby explosions (deterministic on every machine).
func on_explosion(world: Vector2, radius: float) -> void:
	for dir in _doors:
		var door: Door = _doors[dir]
		if door.info.hidden and door.global_position.distance_to(world) <= radius + 20.0:
			door.info.hidden = false
			Sound.play(&"secret")
			Events.toast.emit("SECRET ROOM!")
			Fx.puff(door.global_position)
			map.reveal_around(cell)
			var other: FloorMap.RoomInfo = map.room(cell + Geo.OFFSETS[dir])
			if other:
				other.seen = true


## Host: re-roll every item, gun and trinket on a stand in this room (the
## Six-Sided Die). Items roll from this room's own pool - a shop stays a
## shop, a boss room keeps boss-quality loot - and shop prices follow.
func reroll_items(_player: Node2D) -> void:
	if not Net.is_authority():
		return
	var pool := "treasure"
	if room_type in ["shop", "boss", "secret"]:
		pool = room_type
	for node in get_children():
		var pedestal := node as Pedestal
		if pedestal == null or pedestal.content_id.is_empty():
			continue
		var id: StringName
		match pedestal.content_type:
			"item":
				id = game.call(&"roll_item", pool, _rng)
				if pedestal.price > 0:
					pedestal.price = ItemDB.price(id)
			"gun":
				id = game.call(&"roll_gun", _rng)
				if pedestal.price > 0:
					pedestal.price = GunDB.price(id)
			"trinket":
				id = game.call(&"roll_trinket", _rng)
				if pedestal.price > 0:
					pedestal.price = [6, 9, 12][int(TrinketDB.get_trinket(id).quality)]
			_:
				continue
		Fx.poof(pedestal.global_position + Vector2(0, -20))
		pedestal.set_content(pedestal.content_type, id)
		Net.broadcast(&"net_pedestal_set", [cell, String(pedestal.name), pedestal.content_type, id, pedestal.price])


func reroll_pickups(player: Node2D) -> void:
	if not Net.is_authority():
		return
	for node in get_children():
		var pickup := node as Pickup
		if pickup == null or not pickup.collectable:
			continue
		var at := pickup.global_position
		remove_pickup(String(pickup.name), false)
		Net.broadcast(&"net_remove_pickup", [cell, String(pickup.name)])
		drop_pickup(["coin", "coin5", "heart", "key", "bomb", "ammo", "armor"].pick_random(), at)
	reroll_items(player)


func remove_pickup(node_name: String, collected: bool) -> void:
	var pickup := get_node_or_null(NodePath(node_name)) as Pickup
	if pickup == null:
		return
	if collected:
		pickup.call(&"_collect_fx")
	else:
		Fx.poof(pickup.global_position)
		pickup.queue_free()


func get_door(dir: int) -> Door:
	return _doors.get(dir)


# --- Dread decor (deterministic, so co-op players see the same) -----------------

## Old blood on the floor and, deeper down, warnings scrawled in it.
func _build_dread() -> void:
	if room_type == "start" and floor_number == 1:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = info.seed + 991
	_build_wall_blood(rng)
	var splats := rng.randi_range(0, int(theme.get("blood", 0)))
	if Blood.level() == "off":
		splats = 0
	for i in splats:
		var decal := Sprite2D.new()
		decal.texture = Blood.POOLS[rng.randi_range(0, 2)]
		decal.modulate = Color(0.5, 0.36, 0.36, rng.randf_range(0.6, 0.9))
		decal.scale = Vector2.ONE * rng.randf_range(0.8, 1.6)
		decal.rotation = rng.randf_range(-PI, PI)
		decal.z_index = -18
		decal.position = Vector2(rng.randf_range(30, Geo.ROOM_W - 30), rng.randf_range(30, Geo.ROOM_H - 30))
		add_child(decal)
		# A smear trailing off it.
		if rng.randf() < 0.5:
			var smear := decal.duplicate() as Sprite2D
			smear.scale = Vector2(decal.scale.x * 2.2, decal.scale.y * 0.45)
			smear.position += Vector2.from_angle(decal.rotation) * 10.0
			smear.modulate.a *= 0.6
			add_child(smear)
	if rng.randf() < float(theme.get("scrawls", 0.0)):
		var label := Label.new()
		label.text = FloorThemes.SCRAWLS[rng.randi() % FloorThemes.SCRAWLS.size()]
		label.add_theme_font_size_override(&"font_size", 16 if rng.randf() < 0.5 else 8)
		label.add_theme_color_override(&"font_color", Color(0.45, 0.03, 0.06, 0.8))
		label.size = Vector2(200, 20)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.pivot_offset = label.size * 0.5
		label.rotation = rng.randf_range(-0.25, 0.25)
		label.position = Vector2(rng.randf_range(60, Geo.ROOM_W - 260), rng.randf_range(40, Geo.ROOM_H - 60))
		label.z_index = -17
		add_child(label)


# --- Special rooms ---------------------------------------------------------------------

var _challenge_wave := 0
var _wave_pending := false
var _sacrifices := 0


func _build_label(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", 16)
	label.add_theme_color_override(&"font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(Geo.ROOM_W, 20)
	label.position = Vector2(0, 40)
	label.z_index = -15
	add_child(label)


## Curse room: something strong, paid for at the door (see Game._enter_room).
func _build_curse() -> void:
	_build_label("IT WILL COST YOU", Color(0.55, 0.05, 0.08, 0.7))
	var center := Geo.ROOM_SIZE * 0.5 + Vector2(0, 8)
	if _rng.randf() < 0.6:
		_add_pedestal("item", game.call(&"roll_item", "secret", _rng), center)
	else:
		spawn_chest_local(_build_name("chest"), true, center)
		for i in 3:
			_make_pickup("coin5" if i == 1 else "coin", center + Vector2(-26 + i * 26, 36), _build_name("coin"), false)
	for i in 5:
		Blood.pool(global_position + center + Vector2(_rng.randf_range(-90, 90), _rng.randf_range(-50, 50)), self, _rng.randf_range(0.8, 1.6))


func _build_sacrifice() -> void:
	_build_label("GIVE", Color(0.55, 0.05, 0.08, 0.7))
	var altar := Altar.new()
	altar.name = _build_name("altar")
	altar.room = self
	altar.position = Geo.ROOM_SIZE * 0.5 + Vector2(0, 10)
	add_child(altar)


## Host: the next challenge wave arrives (bigger each time).
func _next_wave() -> void:
	await get_tree().create_timer(0.9, false).timeout
	if not is_inside_tree():
		return
	_challenge_wave += 1
	_wave_pending = false
	Events.callout.emit("WAVE %d / 3" % _challenge_wave, Color("ffcb8d"))
	Sound.play(&"boss_alert")
	_spawn_wave(_challenge_wave * 2)


## Host: survived all three waves.
func _challenge_reward() -> void:
	var center := global_position + Geo.ROOM_SIZE * 0.5
	spawn_reward_pedestal("item", center + Vector2(-24, 0))
	_spawn_chest(false, center + Vector2(28, 8))
	Events.callout.emit("CHALLENGE COMPLETE!", Color("ffe18d"))


func _spawn_chest(locked: bool, at: Vector2) -> void:
	var node_name: String = game.call(&"net_name", "chest")
	spawn_chest_local(node_name, locked, to_local(at))
	Net.broadcast(&"net_spawn_chest", [cell, node_name, locked, to_local(at)])


## Host: someone bled on the altar. The more blood, the better the gifts.
func sacrifice_reward(at: Vector2) -> void:
	_sacrifices += 1
	var roll := randf()
	var spot := at + Vector2(randf_range(-24, 24), 22)
	match mini(_sacrifices, 4):
		1:
			if roll < 0.55:
				drop_pickup("coin", spot)
				drop_pickup("coin", spot)
		2:
			if roll < 0.5:
				_spawn_chest(false, spot)
			elif roll < 0.75:
				drop_pickup("coin5", spot)
		3:
			if roll < 0.35:
				spawn_reward_pedestal("item", spot)
			elif roll < 0.65:
				_spawn_chest(true, spot)
		_:
			if roll < 0.25:
				spawn_reward_pedestal("item", spot)
			elif roll < 0.45:
				_spawn_chest(true, spot)
			elif roll < 0.6:
				drop_pickup("heart", spot)
			elif roll < 0.7:
				spawn_reward_pedestal("trinket", spot)


## Host: a coin went into the slot machine.
func gamble_reward(at: Vector2) -> void:
	var roll := randf()
	if roll < 0.55:
		Sound.play(&"empty_click", at)
		return
	Sound.play(&"coin", at)
	if roll < 0.72:
		drop_pickup("coin", at)
		drop_pickup("coin", at)
	elif roll < 0.8:
		drop_pickup("bomb", at)
	elif roll < 0.87:
		drop_pickup("key", at)
	elif roll < 0.92:
		drop_pickup("heart_half", at)
	elif roll < 0.97:
		# Jackpot!
		for i in 5:
			drop_pickup("coin5" if i == 0 else "coin", at)
		Events.callout.emit("JACKPOT!", Color("ffe18d"))
	else:
		spawn_reward_pedestal("trinket", at)


## Blood on the walls: splatters on the wall faces with drips running down,
## and long hand-drawn smears. More of it the deeper the floor.
func _build_wall_blood(rng: RandomNumberGenerator) -> void:
	if Blood.level() == "off":
		return
	var amount := int(round(float(theme.get("blood", 0)) * 1.4))
	for i in amount:
		var side := rng.randi_range(0, 3)
		var spot: Vector2
		match side:
			0:  # top wall face (most visible)
				spot = Vector2(rng.randf_range(Geo.WALL + 8, Geo.ROOM_W - Geo.WALL - 8), rng.randf_range(4, Geo.WALL - 2))
			1:
				spot = Vector2(rng.randf_range(Geo.WALL + 8, Geo.ROOM_W - Geo.WALL - 8), Geo.ROOM_H - rng.randf_range(4, Geo.WALL - 4))
			2:
				spot = Vector2(rng.randf_range(4, Geo.WALL - 3), rng.randf_range(Geo.WALL + 8, Geo.ROOM_H - Geo.WALL - 8))
			_:
				spot = Vector2(Geo.ROOM_W - rng.randf_range(4, Geo.WALL - 3), rng.randf_range(Geo.WALL + 8, Geo.ROOM_H - Geo.WALL - 8))
		var splat := Sprite2D.new()
		splat.texture = Blood.SPATS[rng.randi_range(0, 2)] if rng.randf() < 0.6 else Blood.POOLS[rng.randi_range(0, 2)]
		splat.scale = Vector2.ONE * rng.randf_range(0.7, 1.3)
		splat.rotation = rng.randf() * TAU
		splat.modulate = Color(0.45, 0.28, 0.3, rng.randf_range(0.8, 1.0))
		splat.position = spot
		splat.z_index = -9
		add_child(splat)
		# Drips run down the top wall onto the floor.
		if side == 0:
			for d in rng.randi_range(1, 3):
				var drip := Line2D.new()
				var x := spot.x + rng.randf_range(-4, 4)
				drip.add_point(Vector2(x, spot.y))
				drip.add_point(Vector2(x, spot.y + rng.randf_range(4, 14)))
				drip.width = 1.0 if rng.randf() < 0.6 else 2.0
				drip.default_color = Color(0.25, 0.02, 0.05, 0.95)
				drip.z_index = -9
				add_child(drip)
	# Deep floors: smears dragged along the floor by something.
	if floor_number >= 4:
		for i in rng.randi_range(0, floor_number - 3):
			var smear := Line2D.new()
			var from := Vector2(rng.randf_range(40, Geo.ROOM_W - 40), rng.randf_range(40, Geo.ROOM_H - 40))
			var dir := Vector2.from_angle(rng.randf() * TAU)
			for p in 6:
				smear.add_point(from + dir * p * 9.0 + dir.orthogonal() * sin(p * 1.3) * 3.0)
			smear.width = rng.randf_range(3.0, 5.0)
			smear.default_color = Color(0.33, 0.03, 0.06, 0.65)
			smear.begin_cap_mode = Line2D.LINE_CAP_ROUND
			smear.end_cap_mode = Line2D.LINE_CAP_ROUND
			smear.z_index = -18
			add_child(smear)
