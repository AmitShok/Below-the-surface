class_name Game
extends Node2D
## Runs one floor: generates it, builds every room, spawns the players and
## tracks which room each player is in (co-op players can split up; the
## floor and its rooms are shared). Handles room transitions, the boss
## gate, descending, death and victory.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"
const END_SCENE := "res://scenes/end_screen.tscn"
const GATE_RADIUS := 64.0
const WORLD_GLOW := preload("res://resources/world_glow.tres")
const SCREEN_FX := preload("res://shaders/screen_fx.gdshader")
const CRT := preload("res://shaders/crt.gdshader")

var map: FloorMap
var theme: Dictionary
var players: Array[Player] = []
var camera: GameCamera
var hud: Node

var _world := Node2D.new()
var _bullets := Node2D.new()
var _fx := Node2D.new()
var _rooms := {}          # Vector2i -> Room
var _placed: Array = []   # item/gun ids already put on this floor
var _transitioning := {}  # Player -> true
var _whisper_timer := 0.0
var _ending := false
var _overlay: ShaderMaterial
var _gate_toast_cooldown := 0.0


func _ready() -> void:
	add_to_group(&"game")
	if not Run.active:
		# Launched directly (F6) - start a quick solo run.
		Run.start_new([&"ninja"])
	theme = FloorThemes.get_theme(Run.floor_number)
	map = FloorMap.generate(Run.floor_seed(), Run.floor_number)
	Run.save_floor_start()
	_build_world()
	_build_rooms()
	_spawn_players()
	_build_view()
	Sound.play_music(theme.music)
	Sound.set_ambience(float(theme.ambience))
	_whisper_timer = float(theme.whispers) * randf_range(0.5, 1.0)
	Events.player_died.connect(_on_player_died)
	Events.floor_started.emit(Run.floor_number)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	env.environment = WORLD_GLOW
	add_child(env)
	var modulate_node := CanvasModulate.new()
	modulate_node.color = theme.ambient
	add_child(modulate_node)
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
	for cell in map.rooms:
		var room := Room.new()
		room.setup(map.rooms[cell], map, theme, Run.floor_number, self)
		_world.add_child(room)
		_rooms[cell] = room


func _spawn_players() -> void:
	var start := Geo.room_center(FloorMap.START)
	for i in Run.players.size():
		var player := Player.new()
		player.setup(Run.players[i])
		player.position = start + Vector2(-12 + 24 * i, 20)
		_world.add_child(player)
		player.cell = FloorMap.START
		player.set_light(float(theme.light))
		players.append(player)
		player.state.synergy_unlocked.connect(_on_synergy)
	# Spawn juice: drop in from above.
	for player in players:
		var body := player
		body.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(0.25)
		tween.tween_property(body, "modulate:a", 1.0, 0.2)
		Fx.poof(player.global_position + Vector2(0, -6))


func _build_view() -> void:
	camera = GameCamera.new()
	camera.zoom = Vector2.ONE * Geo.CAMERA_ZOOM
	add_child(camera)
	camera.make_current()
	camera.go_to_room(FloorMap.START, true)
	camera.add_room_mask()

	var overlay_layer := CanvasLayer.new()
	overlay_layer.layer = 5
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay = ShaderMaterial.new()
	_overlay.shader = SCREEN_FX
	_overlay.set_shader_parameter(&"vignette", 0.3 + 0.12 * (Run.floor_number - 1))
	overlay.material = _overlay
	overlay_layer.add_child(overlay)
	add_child(overlay_layer)
	Events.player_hurt.connect(func(_p: Node2D) -> void:
		var tween := create_tween()
		tween.tween_method(func(v: float) -> void: _overlay.set_shader_parameter(&"damage", v), 1.0, 0.0, 0.4))

	hud = load("res://scripts/ui/hud.gd").new()
	hud.set(&"game", self)
	add_child(hud)
	var crt_layer := CanvasLayer.new()
	crt_layer.layer = 50
	crt_layer.set_script(load("res://scripts/ui/crt.gd"))
	var screen := ColorRect.new()
	screen.name = "Screen"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crt_material := ShaderMaterial.new()
	crt_material.shader = CRT
	screen.material = crt_material
	crt_layer.add_child(screen)
	add_child(crt_layer)
	add_child(load("res://scripts/ui/reticle.gd").new())
	add_child(load("res://scripts/ui/pause_menu.gd").new())


func _physics_process(delta: float) -> void:
	if _ending:
		return
	for player in players:
		if player.is_alive() and not _transitioning.has(player):
			_track_room(player)
	_update_boss_gate(delta)
	_update_low_health()


func _process(delta: float) -> void:
	if float(theme.whispers) <= 0.0:
		return
	_whisper_timer -= delta
	if _whisper_timer <= 0.0:
		_whisper_timer = float(theme.whispers) * randf_range(0.6, 1.4)
		Sound.play(&"whisper", null, randf_range(0.85, 1.1))


## Which room is the player in? Crossing a doorway starts a transition.
func _track_room(player: Player) -> void:
	var now := Geo.cell_at(player.global_position + Vector2(0, -3))
	if now == player.cell or not _rooms.has(now):
		return
	var from := player.cell
	var step := now - from
	var dir := Geo.OFFSETS.find(step)
	if dir < 0:
		player.cell = now
		return
	_enter_room(player, now, Geo.opposite(dir))


## Moves the player through the door into `cell` (entering via `side`).
func _enter_room(player: Player, cell: Vector2i, side: int) -> void:
	_transitioning[player] = true
	player.cell = cell
	player.controllable = false
	var target := Geo.room_origin(cell) + Geo.entry_point(side)
	if player == players[0]:
		camera.go_to_room(cell)
	EnemyBullet.clear_all()
	var tween := create_tween()
	tween.tween_property(player, "global_position", target, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		player.place_at(target)
		player.controllable = true
		_transitioning.erase(player)
		var room: Room = _rooms[cell]
		room.player_entered(player)
		Events.room_entered.emit(player, room)
		if room.room_type == "shop" and not room.info.visited:
			Sound.play(&"buy"))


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
		var someone_here := false
		for player in living:
			var near := player.global_position.distance_to(door.global_position) <= GATE_RADIUS
			all_here = all_here and near
			someone_here = someone_here or near
		door.info.gate_closed = not all_here
		if someone_here and not all_here and _gate_toast_cooldown <= 0.0:
			_gate_toast_cooldown = 2.0
			Events.toast.emit("EVERYONE MUST BE HERE TO FACE THE BOSS")


func _update_low_health() -> void:
	var low := 0.0
	for player in players:
		if player.is_alive() and player.state.hp <= 2 and player.state.armor == 0:
			low = 1.0
	_overlay.set_shader_parameter(&"low_health", low)


# --- Rolls (no duplicates on a floor) ----------------------------------------------------

func roll_item(pool: String, rng: RandomNumberGenerator) -> StringName:
	var exclude := _placed.duplicate()
	var luck := 0.0
	for state in Run.players:
		exclude.append_array(state.items)
		if state.active != &"":
			exclude.append(state.active)
		luck = maxf(luck, state.stat(Stats.Stat.LUCK))
	var id := ItemDB.roll(rng, pool, Run.floor_number, luck, exclude)
	_placed.append(id)
	return id


func roll_gun(rng: RandomNumberGenerator) -> StringName:
	var exclude := _placed.duplicate()
	var luck := 0.0
	for state in Run.players:
		for gun in state.guns:
			exclude.append(gun.id)
		luck = maxf(luck, state.stat(Stats.Stat.LUCK))
	var id := GunDB.roll(rng, Run.floor_number, luck, exclude)
	_placed.append(id)
	return id


func room_node(cell: Vector2i) -> Room:
	return _rooms.get(cell)


func rooms() -> Dictionary:
	return _rooms


# --- Floor flow ----------------------------------------------------------------------

func on_boss_defeated(room: Room) -> void:
	if Run.is_last_floor():
		await get_tree().create_timer(2.5, false).timeout
		_finish_run("victory")
		return
	var trapdoor := room.add_trapdoor()
	trapdoor.entered.connect(func(_p: Node2D) -> void: _descend())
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
	# Ammo-in-mag, health and items carry over; dead co-op partners return at half a heart.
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
	for player in players:
		if player.is_alive():
			return
	_ending = true
	Sound.stop_music(1.0)
	await get_tree().create_timer(1.6, false).timeout
	_finish_run("death")


func _finish_run(result: String) -> void:
	_ending = true
	Run.end_run(result)
	if result == "victory":
		Sound.play(&"victory")
	else:
		Sound.play(&"game_over")
	SceneFader.change_scene(END_SCENE, 0.8)
