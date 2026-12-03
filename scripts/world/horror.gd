class_name Horror
extends Node
## Dread director: makes every floor creepier than the last, driven by the
## floor theme's dread settings (FloorThemes). Purely local presentation -
## nothing here changes the shared world, so co-op stays in sync.
##
## - screen: grain, desaturation, chromatic aberration, colour cast, tear
##   lines (deep floors), heartbeat vignette squeeze, blackouts
## - lights flicker; on deeper floors they cut out entirely (blackouts),
##   never during a fight
## - watching eyes open in the dark corners of your room and snap shut when
##   you come near
## - shadow figures stand at the edge of the room; they vanish when you
##   look at them or walk up to them
## - jump scares: a blackout can end with a figure right behind you
## - heartbeat (faster at low health), whispers, creaks, tremors, a low
##   drone, and detuned music

const FIGURE := preload("res://assets/art/pickups/shadow_figure.png")

var game: Node
var theme: Dictionary
var overlay: ShaderMaterial
var ambient: CanvasModulate

var _dread := 0.0
var _blackout := 0.0
var _blackout_target := 0.0
var _beat := 0.0
var _beat_timer := 2.0
var _whisper_timer := 10.0
var _creak_timer := 6.0
var _flicker_timer := 8.0
var _blackout_timer := 30.0
var _tremor_timer := 30.0
var _eye_timer := 3.0
var _figure_timer := 6.0
var _flicker := 1.0
var _eyes: Array[Node2D] = []
var _figures: Array[Node2D] = []
var _base_ambient := Color.WHITE


func setup(owner_game: Node, floor_theme: Dictionary, shader: ShaderMaterial, modulate_node: CanvasModulate) -> void:
	game = owner_game
	theme = floor_theme
	overlay = shader
	ambient = modulate_node
	_base_ambient = theme.ambient
	_dread = float(theme.get("dread", 0.0))


func _ready() -> void:
	overlay.set_shader_parameter(&"grain", theme.get("grain", 0.0))
	overlay.set_shader_parameter(&"desaturate", theme.get("desaturate", 0.0))
	overlay.set_shader_parameter(&"aberration", theme.get("aberration", 0.0))
	var tint: Color = theme.get("tint", Color.WHITE)
	# Curses colour the whole floor.
	match Run.omen():
		"blood_moon":
			tint *= Color(1.18, 0.78, 0.78)
			overlay.set_shader_parameter(&"vignette", 0.48)
		"darkness":
			overlay.set_shader_parameter(&"vignette", 0.6)
		"unknown":
			tint *= Color(0.92, 0.88, 1.05)
	overlay.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	overlay.set_shader_parameter(&"distort", theme.get("distort", 0.0))
	Sound.set_music_pitch(float(theme.get("music_pitch", 1.0)))
	Sound.set_drone(clampf((_dread - 0.35) * 1.4, 0.0, 1.0))
	_whisper_timer = maxf(4.0, float(theme.whispers) * randf_range(0.3, 0.8))
	_blackout_timer = float(theme.get("blackout", 0.0)) * randf_range(0.6, 1.2)
	_figure_timer = randf_range(5.0, 10.0)


func _exit_tree() -> void:
	Sound.set_music_pitch(1.0)
	Sound.set_drone(0.0)


func _local_players() -> Array:
	var result := []
	for node in get_tree().get_nodes_in_group(&"players"):
		if node.get(&"is_local") and node.call(&"is_alive"):
			result.append(node)
	return result


func _in_fight() -> bool:
	for player in _local_players():
		var room: Node2D = game.call(&"room_node", player.get(&"cell"))
		if room and room.get(&"combat"):
			return true
	return false


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var players := _local_players()
	_tick_heartbeat(delta, players)
	_tick_sounds(delta)
	_tick_lights(delta, players)
	_tick_eyes(delta, players)
	_tick_figures(delta, players)
	_tick_tremor(delta)
	_blackout = move_toward(_blackout, _blackout_target, delta * (6.0 if _blackout_target > _blackout else 2.5))
	overlay.set_shader_parameter(&"blackout", _blackout)
	_beat = maxf(0.0, _beat - delta * 3.0)
	overlay.set_shader_parameter(&"heartbeat", _beat * minf(1.0, 0.4 + _dread))
	# Things in the dark stay visible through blackouts.
	var boost := 1.0 / maxf(0.08, 1.0 - _blackout * 0.94)
	for eye in _eyes:
		if is_instance_valid(eye):
			eye.set(&"boost", boost)


# --- Heartbeat & sounds ------------------------------------------------------------------

func _tick_heartbeat(delta: float, players: Array) -> void:
	var interval := float(theme.get("heartbeat", 0.0))
	for player in players:
		if player.state.hp <= 2 and player.state.armor == 0:
			interval = 0.85 if interval <= 0.0 else minf(interval, 0.85)
	if interval <= 0.0:
		return
	_beat_timer -= delta
	if _beat_timer <= 0.0:
		_beat_timer = interval * randf_range(0.9, 1.1)
		_beat = 1.0
		Sound.play(&"heartbeat")


func _tick_sounds(delta: float) -> void:
	if float(theme.whispers) > 0.0:
		_whisper_timer -= delta
		if _whisper_timer <= 0.0:
			_whisper_timer = float(theme.whispers) * randf_range(0.6, 1.4)
			Sound.play(&"whisper", null, randf_range(0.8, 1.05) - _dread * 0.15)
	_creak_timer -= delta
	if _creak_timer <= 0.0:
		_creak_timer = randf_range(14.0, 30.0) / maxf(0.3, _dread + 0.3)
		Sound.play(&"creak", null, randf_range(0.6, 1.1))


# --- Lights ------------------------------------------------------------------------------

func _tick_lights(delta: float, players: Array) -> void:
	# Flickers: a stuttering dip of every light.
	if _dread >= 0.3:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			_flicker_timer = randf_range(10.0, 22.0) / _dread
			_play_flicker()
	# Blackouts (never during a fight - it should scare, not cheat).
	var every := float(theme.get("blackout", 0.0))
	if every > 0.0:
		_blackout_timer -= delta
		if _blackout_timer <= 0.0 and not _in_fight():
			_blackout_timer = every * randf_range(0.7, 1.3)
			_do_blackout(players)
	var light := _flicker
	# Curse of Darkness: the light never holds steady.
	if Run.omen() == "darkness":
		var t := Time.get_ticks_msec() * 0.001
		light *= 1.0 - 0.22 * absf(sin(t * 13.0) * sin(t * 7.3))
	ambient.color = _base_ambient * Color(light, light, light)
	for player in players:
		player.call(&"set_light_mult", light * (1.0 - _blackout * 0.85))


func _play_flicker() -> void:
	var tween := create_tween()
	for v in [0.35, 1.0, 0.15, 0.9, 0.05, 0.7, 1.0]:
		tween.tween_property(self, "_flicker", v, randf_range(0.03, 0.09))
	Sound.play(&"burn", null, 3.0)


func _do_blackout(players: Array) -> void:
	_blackout_target = 1.0
	Sound.play(&"whisper", null, 0.6)
	var hold := randf_range(0.8, 1.6) * (0.6 + _dread)
	# Eyes open everywhere while it's dark.
	for i in int(theme.get("eyes", 0)) + 2:
		_spawn_eyes(players)
	await get_tree().create_timer(hold, false).timeout
	if not is_inside_tree():
		return
	var scare := randf() < float(theme.get("jumpscare", 0.0)) and not players.is_empty()
	_blackout_target = 0.0
	if scare:
		var player: Node2D = players[randi() % players.size()]
		var aim: float = player.get(&"gun").get(&"aim_angle")
		var behind: Vector2 = player.global_position - Vector2.from_angle(aim) * 20.0
		var figure := _make_figure(behind, true)
		Sound.play(&"sting")
		Events.screen_shake.emit(0.6)
		Events.screen_flash.emit(0.15)
		await get_tree().create_timer(0.45, false).timeout
		if is_instance_valid(figure):
			figure.call(&"vanish")


# --- Eyes in the dark ------------------------------------------------------------------

func _tick_eyes(delta: float, players: Array) -> void:
	for i in range(_eyes.size() - 1, -1, -1):
		if not is_instance_valid(_eyes[i]):
			_eyes.remove_at(i)
	var max_eyes := int(theme.get("eyes", 0))
	if max_eyes <= 0:
		return
	_eye_timer -= delta
	if _eye_timer <= 0.0:
		_eye_timer = randf_range(4.0, 9.0) * (1.4 - _dread)
		if _eyes.size() < max_eyes:
			_spawn_eyes(players)


func _spawn_eyes(players: Array) -> void:
	if players.is_empty():
		return
	var player: Node2D = players[randi() % players.size()]
	var room: Node2D = game.call(&"room_node", player.get(&"cell"))
	if room == null:
		return
	var spot: Vector2 = _dark_spot(room, players, 100.0)
	if spot == Vector2.INF:
		return
	var eyes := WatchingEyes.new()
	eyes.players = players
	eyes.yellow = randf() < 0.3
	Fx.layer().add_child(eyes)
	eyes.global_position = spot
	_eyes.append(eyes)


## A floor point near the room's edge, far from every local player.
func _dark_spot(room: Node2D, players: Array, min_distance: float) -> Vector2:
	for attempt in 20:
		var local := Vector2(randf_range(22, Geo.ROOM_W - 22), randf_range(22, Geo.ROOM_H - 22))
		# Pull towards the walls.
		if randf() < 0.7:
			if randf() < 0.5:
				local.x = 22.0 if randf() < 0.5 else Geo.ROOM_W - 22.0
			else:
				local.y = 24.0 if randf() < 0.5 else Geo.ROOM_H - 22.0
		var world: Vector2 = room.global_position + local
		var ok := true
		for player in players:
			if (player as Node2D).global_position.distance_to(world) < min_distance:
				ok = false
		if ok:
			return world
	return Vector2.INF


# --- Shadow figures --------------------------------------------------------------------

func _tick_figures(delta: float, players: Array) -> void:
	for i in range(_figures.size() - 1, -1, -1):
		if not is_instance_valid(_figures[i]):
			_figures.remove_at(i)
	var chance := float(theme.get("figures", 0.0))
	if chance <= 0.0 or players.is_empty():
		return
	_figure_timer -= delta
	if _figure_timer > 0.0:
		return
	_figure_timer = randf_range(8.0, 16.0)
	if randf() > chance or not _figures.is_empty():
		return
	var player: Node2D = players[randi() % players.size()]
	var room: Node2D = game.call(&"room_node", player.get(&"cell"))
	if room == null:
		return
	var spot := _dark_spot(room, players, 120.0)
	if spot != Vector2.INF:
		_make_figure(spot, false)


func _make_figure(at: Vector2, scare: bool) -> Node2D:
	var figure := ShadowFigure.new()
	figure.texture = FIGURE
	figure.players = _local_players()
	figure.creeps = _dread >= 0.9 and not scare
	figure.instant = scare
	Fx.layer().add_child(figure)
	figure.global_position = at
	_figures.append(figure)
	return figure


# --- Tremors ---------------------------------------------------------------------------

func _tick_tremor(delta: float) -> void:
	if _dread < 0.7:
		return
	_tremor_timer -= delta
	if _tremor_timer <= 0.0:
		_tremor_timer = randf_range(20.0, 40.0) / _dread
		Events.screen_shake.emit(0.25 + _dread * 0.15)
		Sound.play(&"explosion", null, 0.3)
		for player in _local_players():
			for i in 5:
				Fx.dust((player as Node2D).global_position + Vector2(randf_range(-120, 120), randf_range(-80, 60)))


## Two pinpricks in the dark that blink, stare, and shut when you come near.
class WatchingEyes extends Node2D:
	var players: Array = []
	var yellow := false
	var immortal := false
	var boost := 1.0
	var _life := 0.0
	var _open := 0.0
	var _blink := 2.0
	var _closing := false

	func _ready() -> void:
		material = Fx.unshaded()
		z_index = 9
		_life = randf_range(6.0, 14.0)

	func _process(delta: float) -> void:
		_life -= delta
		_blink -= delta
		if _blink <= 0.0:
			_blink = randf_range(1.5, 4.0)
		var near := false
		for player in players:
			if is_instance_valid(player) and (player as Node2D).global_position.distance_to(global_position) < 64.0:
				near = true
		if not immortal and (near or _life <= 0.0):
			_closing = true
		_open = move_toward(_open, 0.0 if _closing else 1.0, delta * (6.0 if _closing else 1.2))
		if _closing and _open <= 0.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var height := 1.0 if _blink > 0.12 else 0.0
		if height <= 0.0 or _open <= 0.0:
			return
		var base := Color(1.6, 1.3, 0.3) if yellow else Color(2.2, 0.25, 0.25)
		var color := Color(base.r * boost, base.g * boost, base.b * boost, _open)
		draw_rect(Rect2(-3, 0, 2, height), color)
		draw_rect(Rect2(2, 0, 2, height), color)


## A tall silhouette with red eyes. Look at it or walk up and it's gone.
class ShadowFigure extends Sprite2D:
	var players: Array = []
	var creeps := false
	var instant := false
	var _gone := false
	var _life := 0.0

	func _ready() -> void:
		offset = Vector2(0, -12)
		z_index = 3
		modulate = Color(1, 1, 1, 0.0)
		_life = randf_range(5.0, 9.0)
		var eyes := WatchingEyes.new()
		eyes.position = Vector2(0, -21)
		eyes.immortal = true
		add_child(eyes)
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.92, 0.05 if instant else 1.2)
		if not instant:
			Sound.play(&"whisper", null, 0.55)

	func _process(delta: float) -> void:
		if _gone:
			return
		_life -= delta
		scale.x = 1.0 + sin(Time.get_ticks_msec() / 400.0) * 0.04
		for player in players:
			if not is_instance_valid(player):
				continue
			var to: Vector2 = global_position - (player as Node2D).global_position
			var aim: float = player.get(&"gun").get(&"aim_angle")
			var looked := absf(angle_difference(aim, to.angle())) < 0.3 and to.length() < 200.0
			if not instant and (to.length() < 80.0 or looked):
				vanish()
				return
			if creeps:
				global_position -= to.normalized() * 6.0 * delta
		if _life <= 0.0 and not instant:
			vanish()

	func vanish() -> void:
		if _gone:
			return
		_gone = true
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector2(0.2, 1.4), 0.18)
		tween.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
		tween.tween_callback(queue_free)
