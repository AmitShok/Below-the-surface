class_name Boss
extends CharacterBody2D
## Floor bosses: Ninja Adventure giants with bullet-hell patterns.
## Each boss cycles through attacks; under half health it enters phase 2
## (faster, denser patterns, adds). Shares the Enemy damage interface, so
## every player's hits drain the same health bar.

signal died(boss: Boss)

const HIT_FLASH := preload("res://shaders/monster.gdshader")
const B := "res://assets/ninja/bosses/"
const A := "res://assets/art/bosses/"
const SHADOW := preload("res://assets/ninja/characters/shadow.png")

const LOOKS := {
	&"giant_slime": { "idle": [B + "giant_slime_idle.png", Vector2i(62, 52), 5], "move": [B + "giant_slime_jump.png", Vector2i(62, 52), 13], "foot": 6 },
	&"giant_spirit": { "idle": [B + "giant_spirit_idle.png", Vector2i(50, 50), 5], "move": [B + "giant_spirit_idle.png", Vector2i(50, 50), 5], "foot": 4, "flying": true },
	&"red_samurai": { "idle": [B + "red_samurai_idle.png", Vector2i(48, 48), 12], "move": [B + "red_samurai_walk.png", Vector2i(48, 48), 12], "foot": 4 },
	&"demon_cyclop": { "idle": [B + "demon_cyclop_idle.png", Vector2i(50, 50), 5], "move": [B + "demon_cyclop_walk.png", Vector2i(50, 50), 6], "foot": 3 },
	# Our own bosses (art_src/tools/build_bosses.lua). center = shot origin height,
	# radius = how wide they are to bullets.
	&"brood_mother": { "idle": [A + "brood_mother_idle.png", Vector2i(56, 42), 4], "move": [A + "brood_mother_walk.png", Vector2i(56, 42), 4], "foot": 3, "center": -14.0, "radius": 18.0, "faces_left": true },
	&"bone_colossus": { "idle": [A + "bone_colossus_idle.png", Vector2i(50, 52), 4], "move": [A + "bone_colossus_idle.png", Vector2i(50, 52), 4], "foot": 3, "center": -32.0, "radius": 16.0 },
	&"drowned_one": { "idle": [A + "drowned_one_idle.png", Vector2i(54, 52), 4], "move": [A + "drowned_one_idle.png", Vector2i(54, 52), 4], "foot": 4, "flying": true, "center": -32.0, "radius": 16.0 },
	&"flesh_amalgam": { "idle": [A + "flesh_amalgam_idle.png", Vector2i(58, 50), 4], "move": [A + "flesh_amalgam_idle.png", Vector2i(58, 50), 4], "foot": 3, "center": -22.0, "radius": 20.0 },
	&"the_hanged": { "idle": [A + "the_hanged_idle.png", Vector2i(34, 62), 4], "move": [A + "the_hanged_idle.png", Vector2i(34, 62), 4], "foot": 3, "flying": true, "center": -38.0, "radius": 12.0 },
	&"the_maw": { "idle": [A + "the_maw_idle.png", Vector2i(66, 58), 4], "move": [A + "the_maw_idle.png", Vector2i(66, 58), 4], "foot": 3, "center": -26.0, "radius": 24.0 },
}

var id: StringName
var room: Node2D
var hp := 400.0
var max_hp := 400.0
var floor_number := 1
var phase := 1

var _sprite := AnimatedSprite2D.new()
var _body := Node2D.new()
var _flash := ShaderMaterial.new()
var _dead := false
var _busy := false
var _move_target := Vector2.ZERO
var _move_speed := 0.0
var _dot_dps := 0.0
var _dot_left := 0.0
var _dot_kind := "poison"
## Walks around the boss room's pillars (fast dashes still go straight).
var _path := PathFollower.new()
var _burn_dps := 0.0
var _burn_left := 0.0
var _chill_left := 0.0
var _stun_left := 0.0
var _time := 0.0
var _pattern_index := 0
var _intro := 1.6
## Clients: a copy driven by host snapshots (patterns run on the host).
var puppet := false
var _net_target := Vector2.ZERO


func setup(boss_id: StringName, owner_room: Node2D, floor_value: int) -> void:
	id = boss_id
	room = owner_room
	floor_number = floor_value
	max_hp = EnemyDB.boss_hp(boss_id, floor_value)
	if Run.has_descent(1):
		max_hp *= 1.25
	hp = max_hp


func _ready() -> void:
	add_to_group(&"enemies")
	add_to_group(&"bosses")
	collision_layer = 4
	var look: Dictionary = LOOKS[id]
	collision_mask = 1 if look.get("flying", false) else (1 | 32)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = clampf(float(look.get("radius", 16.0)) * 0.8, 10.0, 20.0)
	shape.shape = circle
	shape.position = Vector2(0, minf(-12.0, float(look.get("center", -14.0)) * 0.7))
	add_child(shape)
	_path.radius = circle.radius
	_path.center = shape.position
	_path.mask = collision_mask
	_path.big = true
	var shadow := Sprite2D.new()
	shadow.texture = SHADOW
	shadow.scale = Vector2(3.0, 2.0)
	shadow.modulate = Color(1, 1, 1, 0.5)
	add_child(shadow)
	add_child(_body)
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim in ["idle", "move"]:
		var info: Array = look[anim]
		SpriteSheetUtil.add_animation(frames, StringName(anim), SpriteSheetUtil.slice(load(info[0]), info[1], 0, info[2]), 8.0, true)
	_sprite.sprite_frames = frames
	_sprite.play(&"idle")
	var size: Vector2i = look.idle[1]
	_sprite.offset = Vector2(0, -size.y * 0.5 + int(look.foot))
	_flash.shader = HIT_FLASH
	_flash.set_shader_parameter(&"corrupt", float(FloorThemes.get_theme(floor_number).get("corrupt", 0.0)))
	_sprite.material = _flash
	_body.add_child(_sprite)
	# A dim, menacing light of its own so it reads in the dark deep floors.
	var glow := PointLight2D.new()
	glow.texture = Player._light_texture()
	glow.texture_scale = 0.9 + float(look.get("radius", 16.0)) * 0.02
	glow.color = Color(1.0, 0.45, 0.4)
	glow.energy = 0.55 + floor_number * 0.05
	glow.position = Vector2(0, float(look.get("center", -14.0)))
	_body.add_child(glow)
	_move_target = global_position
	Events.boss_spawned.emit(self)
	Events.boss_health_changed.emit(hp, max_hp)
	_body.scale = Vector2(0.3, 2.0)
	create_tween().tween_property(_body, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func can_be_hit() -> bool:
	return not _dead and _intro <= 0.0


func hit_radius() -> float:
	return float(LOOKS[id].get("radius", 16.0))


func display_name() -> String:
	return EnemyDB.BOSS_INFO[id].name


func target() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node2D
		if player.call(&"is_alive") and (room == null or player.get(&"cell") == room.get(&"cell")):
			var d := global_position.distance_squared_to(player.global_position)
			if d < best_d:
				best_d = d
				best = player
	return best


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	if _intro > 0.0:
		_intro -= delta
	if puppet:
		_puppet_tick(delta)
		return
	_tick_status(delta)
	if _intro > 0.0:
		return
	if not _busy and _stun_left <= 0.0:
		_run_next_pattern()
	var to := _move_target - global_position
	var speed := _move_speed * (0.5 if _chill_left > 0.0 else 1.0)
	velocity = to.limit_length(speed) if to.length() > 2.0 else Vector2.ZERO
	if speed > 0.0 and to.length() > 2.0:
		var dir := to.normalized()
		if _move_speed < 200.0 and not LOOKS[id].get("flying", false):
			dir = _path.direction(self, room, _move_target, delta)
		velocity = dir * speed
	move_and_slide()
	if velocity.x != 0.0:
		_sprite.flip_h = (velocity.x < 0.0) != bool(LOOKS[id].get("faces_left", false))
	if LOOKS[id].get("flying", false):
		_body.position.y = sin(_time * 2.0) * 3.0
	_contact_all()


## Only players on this machine get hurt here (others on their own machine).
func _contact_all() -> void:
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node2D
		if player.get(&"is_local") and player.global_position.distance_to(global_position) < 16.0:
			player.call(&"hurt", 1, global_position)


# --- Network puppet (clients) -------------------------------------------------------

func snapshot() -> Array:
	return [String(name), global_position, 1 if _sprite.flip_h else 0, _body.modulate.a < 0.5, hp, phase]


func apply_net(pos: Vector2, flip: int, hidden: bool, net_hp: float, net_phase: int) -> void:
	_net_target = pos
	_sprite.flip_h = flip == 1
	_body.modulate.a = 0.0 if hidden else 1.0
	if not is_equal_approx(net_hp, hp):
		hp = net_hp
		Events.boss_health_changed.emit(maxf(hp, 0.0), max_hp)
	if net_phase == 2 and phase == 1:
		_enter_phase_two()


func _puppet_tick(delta: float) -> void:
	if _net_target != Vector2.ZERO:
		var before := global_position
		global_position = global_position.lerp(_net_target, clampf(delta * 10.0, 0.0, 1.0))
		_sprite.play(&"move" if before.distance_to(global_position) > 0.2 else &"idle")
	if LOOKS[id].get("flying", false):
		_body.position.y = sin(_time * 2.0) * 3.0
	_contact_all()


func _run_next_pattern() -> void:
	_busy = true
	var patterns: Array = _patterns()
	var pattern: Callable = patterns[_pattern_index % patterns.size()]
	_pattern_index += 1
	await pattern.call()
	if _dead:
		return
	await _wait(0.6 if phase == 1 else 0.35)
	_busy = false


func _patterns() -> Array:
	match id:
		&"giant_slime":
			return [_slime_hop, _slime_hop, _slime_spit, _slime_hop]
		&"giant_spirit":
			return [_spirit_spiral, _spirit_fan, _spirit_teleport]
		&"red_samurai":
			return [_samurai_dash, _samurai_waves, _samurai_dash, _samurai_wall]
		&"demon_cyclop":
			return [_cyclop_stream, _cyclop_spirals, _cyclop_rings, _cyclop_summon]
		&"brood_mother":
			return [_brood_skitter, _brood_eggs, _brood_web, _brood_skitter]
		&"bone_colossus":
			return [_bone_slam, _bone_fans, _bone_rain, _bone_skulls]
		&"drowned_one":
			return [_drowned_tentacles, _drowned_ink, _drowned_dive]
		&"flesh_amalgam":
			return [_flesh_pulse, _flesh_spew, _flesh_crawl, _flesh_split]
		&"the_hanged":
			return [_hanged_swing, _hanged_whispers, _hanged_drop]
		&"the_maw":
			return [_maw_vomit, _maw_inhale, _maw_teeth, _maw_spit]
	return [_slime_spit]


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _alive() -> bool:
	return not _dead and is_inside_tree()


func _center() -> Vector2:
	return global_position + Vector2(0, float(LOOKS[id].get("center", -14.0)))


func _aim_angle() -> float:
	var player := target()
	if player == null:
		return PI * 0.5
	return _center().direction_to(player.global_position + Vector2(0, -6)).angle()


func _ring(count: int, speed: float, style := "small", offset := 0.0, extra := {}) -> void:
	for i in count:
		EnemyBullet.fire(_center(), offset + TAU * i / count, speed, style, extra)


func _fan(count: int, spread: float, speed: float, style := "small") -> void:
	var angle := _aim_angle()
	for i in count:
		var t := (float(i) / maxf(1.0, count - 1.0)) - 0.5
		EnemyBullet.fire(_center(), angle + t * spread, speed, style)


func _random_spot(margin := 48.0) -> Vector2:
	var origin: Vector2 = room.global_position if room else Vector2.ZERO
	return origin + Vector2(randf_range(margin, Geo.ROOM_W - margin), randf_range(margin, Geo.ROOM_H - margin))


# --- Gloop, the Hungry -----------------------------------------------------------

func _slime_hop() -> void:
	var player := target()
	if player == null:
		return
	_sprite.play(&"move")
	_squash(Vector2(1.3, 0.7), 0.2)
	await _wait(0.25)
	if not _alive():
		return
	Sound.play(&"hop", global_position, 0.6)
	_move_target = global_position.lerp(player.global_position, 0.8)
	_move_speed = 150.0
	var up := create_tween()
	up.tween_property(_body, "position:y", -26.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	up.tween_property(_body, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _wait(0.55)
	if not _alive():
		return
	_move_speed = 0.0
	_sprite.play(&"idle")
	_squash(Vector2(1.5, 0.6), 0.3)
	Events.screen_shake.emit(0.4)
	Sound.play(&"rock_break", global_position)
	Fx.dust(global_position + Vector2(-12, 0))
	Fx.dust(global_position + Vector2(12, 0))
	_ring(14 if phase == 1 else 18, 80.0, "big", randf() * TAU)
	if phase == 2:
		await _wait(0.25)
		if _alive():
			_ring(18, 60.0, "small", randf() * TAU)
		if _alive() and _pattern_index % 2 == 0 and room:
			room.call(&"spawn_enemy", &"slime", global_position + Vector2(-20, 6))
			room.call(&"spawn_enemy", &"slime", global_position + Vector2(20, 6))


func _slime_spit() -> void:
	for wave in (3 if phase == 1 else 5):
		if not _alive():
			return
		_squash(Vector2(1.2, 0.85), 0.15)
		_fan(5, 0.9, 110.0, "small")
		Sound.play(&"enemy_shoot", global_position)
		await _wait(0.3)


# --- The Hollow Wraith -------------------------------------------------------------

func _spirit_spiral() -> void:
	var arms := 3 if phase == 1 else 4
	var spin := randf() * TAU
	var direction := 1.0 if randf() < 0.5 else -1.0
	for i in (22 if phase == 1 else 30):
		if not _alive():
			return
		spin += 0.22 * direction
		for arm in arms:
			EnemyBullet.fire(_center(), spin + TAU * arm / arms, 75.0, "small")
		if i % 4 == 0:
			Sound.play(&"enemy_shoot", global_position)
		await _wait(0.1)


func _spirit_fan() -> void:
	_move_target = _random_spot(70.0)
	_move_speed = 50.0
	for wave in 3:
		if not _alive():
			return
		_fan(7 if phase == 1 else 9, 1.3, 95.0, "big")
		Sound.play(&"enemy_shoot", global_position)
		await _wait(0.5)
	_move_speed = 0.0


func _spirit_teleport() -> void:
	var fade := create_tween()
	fade.tween_property(_body, "modulate:a", 0.0, 0.35)
	await _wait(0.4)
	if not _alive():
		return
	collision_layer = 0
	global_position = _random_spot(60.0)
	_move_target = global_position
	await _wait(0.4)
	if not _alive():
		return
	collision_layer = 4
	create_tween().tween_property(_body, "modulate:a", 1.0, 0.25)
	Fx.flash_ring(_center(), 40.0, Color(1.4, 1.8, 2.2))
	_ring(8, 50.0, "orb", randf() * TAU, { "homing": 0.9, "life": 4.5 })
	if phase == 2 and room:
		room.call(&"spawn_enemy", &"bat", global_position + Vector2(-16, 0))
		room.call(&"spawn_enemy", &"bat", global_position + Vector2(16, 0))


# --- Akaoni, Red Blade -------------------------------------------------------------

func _samurai_dash() -> void:
	var player := target()
	if player == null:
		return
	_sprite.play(&"idle")
	Sound.play(&"enemy_alert", global_position)
	_squash(Vector2(1.25, 0.8), 0.4)
	await _wait(0.5 if phase == 1 else 0.3)
	if not _alive():
		return
	var dir := global_position.direction_to(player.global_position)
	_move_target = global_position + dir * 240.0
	_move_speed = 260.0
	_sprite.play(&"move")
	Sound.play(&"charge", global_position)
	for i in 8:
		await _wait(0.06)
		if not _alive():
			return
		# Sword sparks fly out sideways along the dash.
		EnemyBullet.fire(_center(), dir.angle() + PI * 0.5, 60.0, "fire")
		EnemyBullet.fire(_center(), dir.angle() - PI * 0.5, 60.0, "fire")
		if get_slide_collision_count() > 0:
			break
	_move_speed = 0.0
	_move_target = global_position
	_sprite.play(&"idle")
	Events.screen_shake.emit(0.3)
	if phase == 2:
		_ring(16, 85.0, "small", randf() * TAU)


func _samurai_waves() -> void:
	for wave in (2 if phase == 1 else 3):
		if not _alive():
			return
		_squash(Vector2(0.8, 1.2), 0.15)
		Sound.play(&"charge", global_position)
		_fan(11, 2.0, 100.0, "fire")
		await _wait(0.45)
		if not _alive():
			return
		_fan(10, 2.0, 80.0, "small")
		await _wait(0.35)


func _samurai_wall() -> void:
	# A wall of bullets sweeps across the room with one gap to slip through.
	var origin: Vector2 = room.global_position if room else Vector2.ZERO
	var from_left := randf() < 0.5
	var gap := randi_range(2, 8)
	for row in 11:
		if abs(row - gap) <= (1 if phase == 2 else 1):
			continue
		var y := origin.y + Geo.WALL + row * 16 + 8
		var x := origin.x + (Geo.WALL + 6.0 if from_left else Geo.ROOM_W - Geo.WALL - 6.0)
		EnemyBullet.fire(Vector2(x, y), 0.0 if from_left else PI, 70.0, "big")
	Sound.play(&"enemy_alert", global_position)
	await _wait(1.2)


# --- The Eye Below ---------------------------------------------------------------

func _cyclop_stream() -> void:
	_sprite.play(&"move")
	var player := target()
	if player:
		_move_target = global_position.lerp(player.global_position, 0.3)
		_move_speed = 22.0
	for i in (24 if phase == 1 else 36):
		if not _alive():
			return
		EnemyBullet.fire(_center(), _aim_angle() + sin(i * 0.5) * 0.25, 140.0, "small")
		if i % 3 == 0:
			Sound.play(&"enemy_shoot", global_position)
		await _wait(0.06)
	_move_speed = 0.0
	_sprite.play(&"idle")


func _cyclop_spirals() -> void:
	var spin := 0.0
	for i in 26:
		if not _alive():
			return
		spin += 0.2
		for arm in 2:
			EnemyBullet.fire(_center(), spin + PI * arm, 80.0, "fire")
			EnemyBullet.fire(_center(), -spin + PI * arm + 0.5, 80.0, "small")
		await _wait(0.09 if phase == 1 else 0.065)


func _cyclop_rings() -> void:
	for i in (3 if phase == 1 else 5):
		if not _alive():
			return
		_squash(Vector2(1.3, 0.75), 0.2)
		Events.screen_shake.emit(0.2)
		_ring(20, 70.0 + i * 10.0, "big", i * 0.16)
		Sound.play(&"enemy_fire", global_position)
		await _wait(0.5)


func _cyclop_summon() -> void:
	if room == null:
		return
	Sound.play(&"spawn", global_position)
	var kinds := [&"skull", &"eye"] if phase == 1 else [&"skull", &"lantern", &"skull"]
	for kind in kinds:
		room.call(&"spawn_enemy", kind, _random_spot(50.0))
	await _wait(0.8)


# --- Damage ------------------------------------------------------------------------

## Same rules as Enemy.take_damage: one shared HP pool on the host.
func take_damage(amount: float, _knock: Vector2, is_crit: bool, source: Node2D) -> void:
	if not can_be_hit():
		return
	if source and source.is_in_group(&"players") and not source.get(&"is_local"):
		return
	if CheatMenu.one_hit and source and source.is_in_group(&"players"):
		amount = maxf(amount, hp + 1.0)
	_flash.set_shader_parameter(&"flash", 0.9)
	create_tween().tween_method(func(v: float) -> void: _flash.set_shader_parameter(&"flash", v), 0.9, 0.0, 0.1)
	DamageNumber.spawn(global_position + Vector2(0, -34), amount, is_crit)
	Blood.spray(_center(), _knock, 5 if is_crit else 2, room)
	Sound.play(&"enemy_crit" if is_crit else &"enemy_hit", global_position)
	if puppet:
		Net.request(&"rq_damage", [String(name), amount, Vector2.ZERO, is_crit])
		return
	apply_damage(amount, is_crit, source)


func apply_damage(amount: float, _is_crit: bool, _source: Node2D) -> void:
	if _dead:
		return
	hp -= amount
	Events.boss_health_changed.emit(maxf(hp, 0.0), max_hp)
	if phase == 1 and hp <= max_hp * (0.75 if Run.has_descent(5) else 0.5) and hp > 0.0:
		_enter_phase_two()
	if hp <= 0.0:
		_die()


func apply_remote_damage(amount: float, _knock: Vector2) -> void:
	_flash.set_shader_parameter(&"flash", 0.9)
	create_tween().tween_method(func(v: float) -> void: _flash.set_shader_parameter(&"flash", v), 0.9, 0.0, 0.1)
	apply_damage(amount, false, null)


func net_die() -> void:
	_die()


func _enter_phase_two() -> void:
	phase = 2
	Sound.play(&"boss_alert")
	Events.screen_shake.emit(0.6)
	Events.toast.emit("%s IS ENRAGED!" % display_name().to_upper())
	EnemyBullet.clear_all()
	Fx.flash_ring(_center(), 90.0, Color(2.4, 0.8, 0.8))
	_sprite.self_modulate = Color(1.25, 0.85, 0.85)


func ignite(dps: float) -> void:
	if puppet:
		Net.request(&"rq_status", [String(name), "burn", dps])
		return
	_burn_dps = maxf(_burn_dps, dps)
	_burn_left = 3.0


func chill(seconds: float) -> void:
	if puppet:
		Net.request(&"rq_status", [String(name), "chill", seconds])
		return
	_chill_left = maxf(_chill_left, seconds * 0.5)


func stun(seconds: float) -> void:
	_stun_left = maxf(_stun_left, seconds * 0.35)


## Bosses shrug fear off fast.
func terrify(seconds: float) -> void:
	stun(seconds * 0.5)


## Poison / bleed stack on bosses too (capped lower).
func add_dot(kind: String, dps: float) -> void:
	if puppet:
		Net.request(&"rq_status", [String(name), kind, dps])
		return
	_dot_dps = minf(_dot_dps + dps * 0.6, max_hp * 0.02)
	_dot_left = 3.5
	_dot_kind = kind


## Execute never one-shots a boss.
func try_execute(_fraction: float, _source: Node2D) -> void:
	pass


func _tick_status(delta: float) -> void:
	_stun_left = maxf(0.0, _stun_left - delta)
	_chill_left = maxf(0.0, _chill_left - delta)
	if _burn_left > 0.0:
		_burn_left -= delta
		hp -= _burn_dps * delta
		Events.boss_health_changed.emit(maxf(hp, 0.0), max_hp)
		if hp <= 0.0:
			_die()
	if _dot_left > 0.0:
		_dot_left -= delta
		hp -= _dot_dps * delta
		if randf() < delta * 6.0:
			if _dot_kind == "bleed":
				Blood.drip(_center() + Vector2(randf_range(-10, 10), 4), room)
			else:
				Fx.puff(_center() + Vector2(randf_range(-10, 10), 0), Color(0.5, 1.4, 0.3, 0.7))
		if _dot_left <= 0.0:
			_dot_dps = 0.0
		Events.boss_health_changed.emit(maxf(hp, 0.0), max_hp)
		if hp <= 0.0:
			_die()


func _squash(amount: Vector2, duration: float) -> void:
	_body.scale = amount
	create_tween().tween_property(_body, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _die() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group(&"enemies")
	collision_layer = 0
	EnemyBullet.clear_all()
	Sound.play(&"boss_die", global_position)
	Events.hit_stop(0.25)
	Events.screen_shake.emit(1.0)
	if not puppet:
		Net.broadcast(&"net_enemy_dead", [String(name)])
		# Kill any adds so the room clears with the boss.
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if node.get(&"room") == room and node.has_method(&"apply_damage"):
				node.call(&"apply_damage", 9999.0, false, null)
	# Death scene: it freezes in slow motion, convulses and bleeds from
	# everywhere, then bursts in a white flash into a rain of gore, leaving
	# its body behind.
	Events.slow_mo(0.35, 1.6)
	Events.camera_punch.emit(0.18)
	_sprite.pause()
	var radius := float(LOOKS[id].get("radius", 16.0))
	var tween := create_tween()
	for i in 14:
		tween.tween_callback(func() -> void:
			_body.position = Vector2(randf_range(-2, 2), randf_range(-2, 2))
			_flash.set_shader_parameter(&"flash", 0.8 if i % 2 == 0 else 0.0)
			var wound := _center() + Vector2(randf_range(-radius, radius), randf_range(-radius, radius) * 0.7)
			Blood.spray(wound, wound - _center(), 8, room, 0.9, 1.6)
			if i % 3 == 0:
				Blood.gore(wound, wound - _center(), room, 2)
				Sound.play(&"enemy_crit", wound, 0.6)
			Events.screen_shake.emit(0.15 + i * 0.02))
		tween.tween_interval(0.09)
	tween.tween_callback(func() -> void:
		_flash.set_shader_parameter(&"flash", 0.0)
		_body.position = Vector2.ZERO
		Events.screen_flash.emit(0.9)
		Events.screen_shake.emit(1.0)
		Events.camera_punch.emit(0.25)
		Sound.play(&"explosion", global_position, 0.6)
		Blood.burst(global_position, Vector2.ZERO, room, true)
		Blood.spray(_center(), Vector2.ZERO, 30, room, PI, 2.2)
		Blood.gore(_center(), Vector2.ZERO, room, 18)
		Blood.pool(global_position, room, 2.6)
		var frame_tex := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
		Blood.corpse(frame_tex, global_position + Vector2(0, -float(LOOKS[id].idle[1].y) * 0.25), room, 1.0, _sprite.flip_h))
	tween.tween_property(_body, "scale", Vector2(1.6, 0.0), 0.12)
	tween.tween_callback(func() -> void:
		Events.boss_died.emit(self)
		died.emit(self)
		queue_free())


# --- Shared helpers for the newer bosses --------------------------------------------

func _room_origin() -> Vector2:
	return room.global_position if room else Vector2.ZERO


## A warning circle on the floor, then a burst of bullets from that spot.
func _delayed_burst(at: Vector2, delay: float, count: int, speed: float, style := "small") -> void:
	Fx.summon_ring(at, delay, Color(0.7, 0.08, 0.1, 0.9))
	await _wait(delay)
	if not _alive():
		return
	Blood.spray(at, Vector2.ZERO, 6, room, PI, 1.0)
	for i in count:
		EnemyBullet.fire(at, TAU * i / count + randf() * 0.3, speed, style)
	Sound.play(&"enemy_fire", at)


func _player_spot() -> Vector2:
	var player := target()
	return player.global_position if player else _random_spot()


# --- The Brood Mother -----------------------------------------------------------------

func _brood_skitter() -> void:
	# Scuttles to a new spot, dropping a trail of slow eggs-bullets.
	_sprite.play(&"move")
	_move_target = _random_spot(60.0)
	_move_speed = 120.0 if phase == 1 else 160.0
	Sound.play(&"charge", global_position, 1.4)
	for i in 10:
		await _wait(0.08)
		if not _alive():
			return
		EnemyBullet.fire(global_position + Vector2(0, -6), randf() * TAU, 18.0, "small", { "life": 3.0 })
	_move_speed = 0.0
	_sprite.play(&"idle")
	_fan(5 if phase == 1 else 7, 1.0, 95.0, "small")


func _brood_eggs() -> void:
	# Lays eggs around the player that hatch into bullet bursts (and, enraged, spiders).
	_squash(Vector2(1.25, 0.8), 0.3)
	Sound.play(&"spawn", global_position)
	var spots := []
	for i in (3 if phase == 1 else 4):
		spots.append(_player_spot() + Vector2.from_angle(randf() * TAU) * randf_range(20.0, 55.0))
	for spot in spots:
		_delayed_burst(spot, 0.9, 8, 70.0)
	await _wait(1.0)
	if phase == 2 and room and _alive():
		room.call(&"spawn_enemy", &"spider", spots[0])
		room.call(&"spawn_enemy", &"spider", spots[1])
	await _wait(0.4)


func _brood_web() -> void:
	for wave in (2 if phase == 1 else 3):
		if not _alive():
			return
		_fan(9, 1.6, 55.0, "orb")
		Sound.play(&"enemy_shoot", global_position, 0.8)
		await _wait(0.6)


# --- The Bone Colossus ------------------------------------------------------------------

func _bone_slam() -> void:
	_squash(Vector2(0.8, 1.25), 0.3)
	await _wait(0.35)
	if not _alive():
		return
	_squash(Vector2(1.4, 0.65), 0.3)
	Events.screen_shake.emit(0.5)
	Sound.play(&"rock_break", global_position)
	Fx.dust(global_position + Vector2(-14, 0))
	Fx.dust(global_position + Vector2(14, 0))
	_ring(16, 75.0, "big", randf() * TAU)
	await _wait(0.3)
	if _alive():
		_ring(16, 55.0, "big", randf() * TAU)
	if phase == 2:
		await _wait(0.3)
		if _alive():
			_ring(24, 90.0, "small", randf() * TAU)


func _bone_fans() -> void:
	for wave in (3 if phase == 1 else 4):
		if not _alive():
			return
		_fan(7 if wave % 2 == 0 else 6, 1.4, 105.0, "big")
		Sound.play(&"enemy_shoot", global_position)
		await _wait(0.45)


func _bone_rain() -> void:
	# Bones rain down from the ceiling across the room.
	var origin := _room_origin()
	Sound.play(&"enemy_alert", global_position)
	for i in (22 if phase == 1 else 34):
		if not _alive():
			return
		var x := origin.x + randf_range(Geo.WALL + 8.0, Geo.ROOM_W - Geo.WALL - 8.0)
		EnemyBullet.fire(Vector2(x, origin.y + Geo.WALL + 4.0), PI * 0.5 + randf_range(-0.1, 0.1), 70.0 + randf() * 30.0, "big")
		await _wait(0.07)


func _bone_skulls() -> void:
	if room == null:
		return
	Sound.play(&"spawn", global_position)
	for i in (2 if phase == 1 else 3):
		room.call(&"spawn_enemy", &"skull", _random_spot(50.0))
	_ring(6, 45.0, "orb", randf() * TAU, { "homing": 0.8, "life": 4.0 })
	await _wait(0.9)


# --- The Drowned One --------------------------------------------------------------------

func _drowned_tentacles() -> void:
	# Curling arms of bullets that bend as they fly.
	var spin := randf() * TAU
	var arms := 4 if phase == 1 else 6
	for i in 18:
		if not _alive():
			return
		spin += 0.18
		for arm in arms:
			EnemyBullet.fire(_center(), spin + TAU * arm / arms, 70.0, "small", { "turn": 0.9 if arm % 2 == 0 else -0.9 })
		if i % 3 == 0:
			Sound.play(&"enemy_shoot", global_position, 0.7)
		await _wait(0.11)


func _drowned_ink() -> void:
	for i in (2 if phase == 1 else 3):
		if not _alive():
			return
		_squash(Vector2(1.25, 0.8), 0.25)
		_ring(18, 45.0, "orb", randf() * TAU, { "accel": 25.0 })
		Sound.play(&"enemy_fire", global_position, 0.7)
		await _wait(0.7)


func _drowned_dive() -> void:
	# Sinks out of sight and surfaces near you.
	create_tween().tween_property(_body, "modulate:a", 0.0, 0.4)
	await _wait(0.45)
	if not _alive():
		return
	collision_layer = 0
	var spot := _player_spot() + Vector2.from_angle(randf() * TAU) * 70.0
	var origin := _room_origin()
	spot = spot.clamp(origin + Vector2(48, 48), origin + Geo.ROOM_SIZE - Vector2(48, 40))
	Fx.summon_ring(spot, 0.6, Color(0.2, 0.6, 0.6, 0.9))
	await _wait(0.6)
	if not _alive():
		return
	global_position = spot
	_move_target = spot
	collision_layer = 4
	create_tween().tween_property(_body, "modulate:a", 1.0, 0.2)
	Blood.spray(_center(), Vector2.ZERO, 8, room, PI, 1.2)
	_ring(14 if phase == 1 else 20, 80.0, "big", randf() * TAU)


# --- The Amalgam -------------------------------------------------------------------------

func _flesh_pulse() -> void:
	for beat in (3 if phase == 1 else 4):
		if not _alive():
			return
		Sound.play(&"heartbeat", global_position)
		_squash(Vector2(1.2, 1.2), 0.2)
		_ring(18, 65.0, "big", beat * 0.17)
		Blood.spray(_center(), Vector2.ZERO, 5, room, PI, 1.0)
		await _wait(0.55)


func _flesh_spew() -> void:
	for i in (20 if phase == 1 else 30):
		if not _alive():
			return
		EnemyBullet.fire(_center(), _aim_angle() + sin(i * 0.6) * 0.45, 100.0, "big")
		if i % 4 == 0:
			Sound.play(&"enemy_shoot", global_position, 0.6)
			Blood.spray(_center(), Vector2.from_angle(_aim_angle()), 3, room)
		await _wait(0.08)


func _flesh_crawl() -> void:
	var player := target()
	if player:
		_move_target = global_position.lerp(player.global_position, 0.5)
		_move_speed = 26.0
	var spin := 0.0
	for i in 24:
		if not _alive():
			return
		spin += 0.3
		EnemyBullet.fire(_center(), spin, 60.0, "small")
		EnemyBullet.fire(_center(), spin + PI, 60.0, "small")
		await _wait(0.09)
	_move_speed = 0.0


func _flesh_split() -> void:
	if room == null:
		return
	Sound.play(&"spawn", global_position)
	Blood.burst(global_position, Vector2.ZERO, room, true)
	var kinds := [&"larva", &"slime"] if phase == 1 else [&"larva", &"larva", &"beast"]
	for kind in kinds:
		room.call(&"spawn_enemy", kind, global_position + Vector2.from_angle(randf() * TAU) * 30.0)
	await _wait(1.0)


# --- The Hanged --------------------------------------------------------------------------

func _hanged_swing() -> void:
	# Swings across the room on its rope, dropping a curtain of bullets.
	var origin := _room_origin()
	var left := origin.x + 60.0
	var right := origin.x + Geo.ROOM_W - 60.0
	var y := global_position.y
	for leg in 2:
		_move_target = Vector2(right if global_position.x < origin.x + Geo.ROOM_W * 0.5 else left, y)
		_move_speed = 110.0 if phase == 1 else 150.0
		for i in 14:
			await _wait(0.08)
			if not _alive():
				return
			EnemyBullet.fire(_center() + Vector2(0, 20), PI * 0.5 + randf_range(-0.2, 0.2), 70.0, "small")
	_move_speed = 0.0


func _hanged_whispers() -> void:
	Sound.play(&"whisper", global_position)
	for wave in (2 if phase == 1 else 3):
		if not _alive():
			return
		_fan(5, 1.2, 40.0, "orb")
		_ring(8, 35.0, "orb", randf() * TAU, { "homing": 1.1, "life": 4.0 })
		await _wait(0.8)


func _hanged_drop() -> void:
	# Vanishes, then hangs right above you and bursts in a cross.
	create_tween().tween_property(_body, "modulate:a", 0.0, 0.3)
	Sound.play(&"sting", global_position)
	await _wait(0.4)
	if not _alive():
		return
	collision_layer = 0
	var origin := _room_origin()
	var spot := (_player_spot() + Vector2(0, -50)).clamp(origin + Vector2(40, 60), origin + Geo.ROOM_SIZE - Vector2(40, 30))
	global_position = spot
	_move_target = spot
	await _wait(0.5)
	if not _alive():
		return
	collision_layer = 4
	create_tween().tween_property(_body, "modulate:a", 1.0, 0.15)
	Events.screen_shake.emit(0.3)
	for arm in (4 if phase == 1 else 8):
		var angle := TAU * arm / (4 if phase == 1 else 8) + PI * 0.25
		for step in 4:
			EnemyBullet.fire(_center(), angle, 50.0 + step * 18.0, "big")


# --- The Maw (final boss) -----------------------------------------------------------------

func _maw_vomit() -> void:
	for wave in (4 if phase == 1 else 6):
		if not _alive():
			return
		_squash(Vector2(1.15, 0.9), 0.2)
		var angle := _aim_angle()
		for i in 9:
			var t := (i / 8.0) - 0.5
			EnemyBullet.fire(_center(), angle + t * 1.1, 85.0 + randf() * 25.0, "fire" if i % 2 == 0 else "big")
		Blood.spray(_center(), Vector2.from_angle(angle), 6, room, 0.5, 1.6)
		Sound.play(&"enemy_fire", global_position, 0.6)
		await _wait(0.4)


func _maw_inhale() -> void:
	# It breathes in: everyone nearby is dragged towards the teeth while
	# rings close in. (Local players are pulled on their own machine.)
	Sound.play(&"boss_alert", global_position, 0.6)
	var t := 0.0
	var ring_left := 0.0
	while t < (2.0 if phase == 1 else 2.8):
		if not _alive():
			return
		var delta := get_physics_process_delta_time()
		t += delta
		ring_left -= delta
		for node in get_tree().get_nodes_in_group(&"players"):
			var player := node as Node2D
			if player.get(&"is_local") and player.call(&"is_alive") and player.get(&"cell") == room.get(&"cell"):
				var pull := player.global_position.direction_to(global_position) * 34.0 * delta
				player.global_position += pull
		if ring_left <= 0.0:
			ring_left = 0.6
			_ring(14, 60.0, "small", randf() * TAU)
		await get_tree().physics_frame
	_squash(Vector2(1.3, 0.75), 0.3)
	_ring(24, 90.0, "big", randf() * TAU)


func _maw_teeth() -> void:
	# Two walls of teeth close in from both sides, each with a gap.
	var origin := _room_origin()
	for side in 2:
		var gap := randi_range(2, 8)
		for row in 11:
			if abs(row - gap) <= 1:
				continue
			var y := origin.y + Geo.WALL + row * 16 + 8
			var x := origin.x + (Geo.WALL + 6.0 if side == 0 else Geo.ROOM_W - Geo.WALL - 6.0)
			EnemyBullet.fire(Vector2(x, y), 0.0 if side == 0 else PI, 60.0 if phase == 1 else 75.0, "big")
		Sound.play(&"enemy_alert", global_position)
		await _wait(0.9)
		if not _alive():
			return


func _maw_spit() -> void:
	if room == null:
		return
	Sound.play(&"spawn", global_position)
	var kinds := [&"larva", &"skull"] if phase == 1 else [&"beast", &"skull", &"larva"]
	for kind in kinds:
		room.call(&"spawn_enemy", kind, _center() + Vector2.from_angle(randf_range(0.3, PI - 0.3)) * 40.0)
	_ring(10, 50.0, "orb", randf() * TAU, { "homing": 0.6, "life": 4.0 })
	await _wait(0.8)
