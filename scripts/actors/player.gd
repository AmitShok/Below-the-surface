class_name Player
extends CharacterBody2D
## A playable hero. Reads controls from its own PlayerInput and keeps its
## run inventory in a PlayerState, so several can play at once.
##
## Co-op: a player is either LOCAL (driven by a PlayerInput on this machine
## - couch co-op can have several) or REMOTE (a puppet of a player on another
## machine, moved by network snapshots). Only local players take damage,
## collect things and fire real (damaging) bullets on this machine.
##
## Animation: a layered rig - feet pivot (squash/stretch, lean) -> hop
## offset (roll arcs, step bob) -> sprite. Squash is a spring, so moves
## blend instead of snapping; facing has hysteresis so aiming near a
## diagonal doesn't flicker; the walk cycle advances by distance travelled
## so feet never slide.

signal died

const ROLL_TIME := 0.36
const ROLL_IFRAMES := 0.3
const ROLL_SPEED := 175.0
const ROLL_COOLDOWN := 0.5
const ROLL_HOP := 5.0
const HURT_IFRAMES := 1.1
const ACCEL := 950.0
const FRICTION := 1150.0
## Pixels walked per animation frame.
const STRIDE := 6.5
const SQUASH_STIFFNESS := 420.0
const SQUASH_DAMPING := 18.0
const HIT_FLASH := preload("res://shaders/hit_flash.gdshader")
const SHADOW := preload("res://assets/ninja/characters/shadow.png")

## Sheet rows (Ninja Adventure 64x112 character sheets).
const ROW_JUMP := 5
const ROW_SPECIAL := 6

var state: PlayerState
var input: PlayerInput
## Room cell the player is standing in (set by Game).
var cell := Vector2i(-1, -1)
var gun: Gun
## Set by Game: false while transitions / cutscenes run.
var controllable := true
## False for puppets of players on other machines.
var is_local := true

var _feet := Node2D.new()      # squash / lean pivot at the feet
var _hop := Node2D.new()       # vertical offset (roll arc, step bob)
var _sprite := Sprite2D.new()
var _shadow := Sprite2D.new()
var _light := PointLight2D.new()
var _aim_arrow := AimArrow.new()
var _tag := Polygon2D.new()
var _reload_bar := Node2D.new()
var _muzzle_light := PointLight2D.new()
var _bar_flash := 0.0
var _was_reloading := false
var _frames: Array = []        # [dir][row] -> AtlasTexture
var _facing := 0               # 0 down, 1 up, 2 left, 3 right
var _stride := 0.0
var _step_frame := 0
var _roll_left := 0.0
var _roll_cooldown := 0.0
var _roll_dir := Vector2.ZERO
var _iframes := 0.0
var _knock := Vector2.ZERO
var _flash_material := ShaderMaterial.new()
var _afterimage_timer := 0.0
var _orbitals: Array[Node2D] = []
var _familiars: Array[Node2D] = []
var _tesla: TeslaLinks
var _dead := false
var _time := 0.0
var _moving := false
var _pose_override := -1       # sheet row forced for a moment (celebrate)
var _pose_left := 0.0
# Squash spring (scale = 1 + _squash).
var _squash := Vector2.ZERO
var _squash_velocity := Vector2.ZERO
var _lean := 0.0
# Remote puppet targets.
var _remote_target := Vector2.ZERO
var _remote_aim := 0.0
var _remote_move := Vector2.ZERO
var _remote_seen := false


func setup(player_state: PlayerState, local := true) -> void:
	state = player_state
	is_local = local
	input = PlayerInput.new(state.device)


func _ready() -> void:
	add_to_group(&"players")
	collision_layer = 2 if is_local else 0
	_update_mask()
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 5)
	shape.shape = rect
	shape.position = Vector2(0, -2.5)
	add_child(shape)

	_shadow.texture = SHADOW
	_shadow.position = Vector2(0, -1)
	_shadow.modulate = Color(1, 1, 1, 0.6)
	add_child(_shadow)
	add_child(_feet)
	_feet.add_child(_hop)
	_hop.add_child(_sprite)
	_sprite.offset = Vector2(0, -8)
	_flash_material.shader = HIT_FLASH
	_sprite.material = _flash_material

	var sheet: Texture2D = SkinDB.hero_texture(load(CharacterDB.get_character(state.character).sheet), state.character, state.skin)
	for dir in 4:
		var list: Array[Texture2D] = []
		for row in 7:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(Vector2(dir * 16, row * 16), Vector2(16, 16))
			list.append(atlas)
		_frames.append(list)
	_sprite.texture = _frames[0][0]
	var roll_sheet: Texture2D = SkinDB.hero_texture(load("res://assets/art/heroes/%s_roll.png" % state.character), state.character, state.skin)
	for i in roll_sheet.get_width() / 16:
		var roll_atlas := AtlasTexture.new()
		roll_atlas.atlas = roll_sheet
		roll_atlas.region = Rect2(i * 16, 0, 16, 16)
		_roll_frames.append(roll_atlas)

	gun = Gun.new()
	gun.position = Vector2(0, -6)
	_hop.add_child(gun)
	gun.setup(self, state)
	gun.fired.connect(func() -> void:
		_muzzle_light.energy = 1.8
		_muzzle_light.global_position = gun.muzzle_position())

	_light.texture = _light_texture()
	_light.energy = 1.1
	_light.color = Color(1.0, 0.9, 0.75)
	_light.position = Vector2(0, -6)
	add_child(_light)
	# Muzzle flash light: every shot lights up the gloom for an instant.
	_muzzle_light.texture = _light_texture()
	_muzzle_light.texture_scale = 0.35
	_muzzle_light.color = Color(1.0, 0.8, 0.5)
	_muzzle_light.energy = 0.0
	add_child(_muzzle_light)

	# Gamepad players get an aim arrow (there's no mouse crosshair for them).
	_aim_arrow.hero_color = CharacterDB.get_character(state.character).color
	_aim_arrow.visible = false
	add_child(_aim_arrow)
	# Co-op: a small coloured marker above each hero.
	_tag.polygon = PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(0, 3)])
	_tag.color = CharacterDB.get_character(state.character).color
	_tag.position = Vector2(0, -25)
	_tag.material = Fx.unshaded()
	_tag.z_index = 12
	_tag.visible = Run.players.size() > 1
	_reload_bar.position = Vector2(0, -27)
	_reload_bar.z_index = 12
	_reload_bar.material = Fx.unshaded()
	_reload_bar.draw.connect(_draw_reload_bar)
	add_child(_reload_bar)
	add_child(_tag)

	state.changed.connect(_on_state_changed)
	_on_state_changed()
	_remote_target = global_position


static var _light_tex: GradientTexture2D


static func _light_texture() -> GradientTexture2D:
	if _light_tex == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.55, Color(1, 1, 1, 0.55))
		_light_tex = GradientTexture2D.new()
		_light_tex.gradient = gradient
		_light_tex.fill = GradientTexture2D.FILL_RADIAL
		_light_tex.fill_from = Vector2(0.5, 0.5)
		_light_tex.fill_to = Vector2(1.0, 0.5)
		_light_tex.width = 256
		_light_tex.height = 256
	return _light_tex


## Floor darkness: 0 = no light needed, > 0 = light radius scale.
func set_light(radius_scale: float) -> void:
	_light.visible = radius_scale > 0.0
	_light.texture_scale = maxf(0.1, radius_scale * 0.75)


func stat(which: Stats.Stat) -> float:
	return state.stat(which)


func is_alive() -> bool:
	return not _dead


func is_rolling() -> bool:
	return _roll_left > 0.0


func facing() -> int:
	return _facing


func _update_mask() -> void:
	var flying := state != null and state.stat(Stats.Stat.FLIGHT) > 0.0
	collision_mask = 1 if flying else (1 | 32 | 64)


func _on_state_changed() -> void:
	_update_mask()
	_sync_orbitals()
	_sync_familiars()
	if state.stat(Stats.Stat.LINKS) > 0.0 and (_tesla == null or not is_instance_valid(_tesla)):
		_tesla = TeslaLinks.new()
		_tesla.player = self
		add_child.call_deferred(_tesla)
	# Remote players' deaths arrive through their synced state.
	if not is_local and state.hp <= 0 and not _dead:
		_die()
	elif not is_local and state.hp > 0 and _dead:
		revive(state.hp)


# --- Main loop ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	_footprints()
	if not is_local:
		_puppet(delta)
		_animate(delta)
		return
	if _dead:
		_animate(delta)
		return
	_iframes = maxf(0.0, _iframes - delta)
	_roll_cooldown = maxf(0.0, _roll_cooldown - delta)
	var mouse := get_global_mouse_position()
	var aim := input.aim(gun.global_position, mouse) if controllable else Vector2.from_angle(gun.aim_angle)
	var move := Vector2.ZERO

	if _roll_left > 0.0:
		_roll(delta)
	else:
		move = input.move() if controllable else Vector2.ZERO
		var speed := state.stat(Stats.Stat.MOVE_SPEED)
		if move != Vector2.ZERO:
			velocity = velocity.move_toward(move * speed, ACCEL * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
		if controllable and input.roll_pressed() and _roll_cooldown <= 0.0:
			_start_roll(move if move != Vector2.ZERO else aim)
		gun.aim(aim)
		_set_facing(aim)
		if controllable:
			gun.tick(delta, input.shooting(), input.reload_pressed())
			_handle_gun_cycle()
			if input.bomb_pressed():
				_place_bomb()
			if input.active_pressed():
				_use_active()
			if input.ping_pressed() and Run.players.size() > 1:
				_ping(aim)
		else:
			gun.tick(delta, false, false)

	_moving = move != Vector2.ZERO
	var own := velocity
	velocity += _knock
	_knock = _knock.move_toward(Vector2.ZERO, 900.0 * delta)
	var before := global_position
	move_and_slide()
	_stride += (global_position - before).length()
	velocity = own
	_animate(delta)
	_update_aim_arrow(aim)


func _handle_gun_cycle() -> void:
	var cycle := input.gun_cycle()
	if cycle >= 100:
		if cycle - 100 < state.guns.size() and cycle - 100 != state.gun_index:
			gun.cancel_reload()
			state.gun_index = cycle - 100
			state.changed.emit()
			Sound.play(&"reload_out", global_position, 1.3)
	elif cycle != 0:
		gun.cancel_reload()
		state.cycle_gun(cycle)
		Sound.play(&"reload_out", global_position, 1.3)


func _update_aim_arrow(aim: Vector2) -> void:
	var pad := not input.is_keyboard() or PlayerInput._pad0() and Input.get_joy_axis(0, JOY_AXIS_RIGHT_X) ** 2 + Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y) ** 2 > 0.1
	_aim_arrow.visible = (pad or bool(Settings.value(&"aim_mouse"))) and not _dead and _roll_left <= 0.0
	if _aim_arrow.visible:
		var anchor := gun.center_position()
		match String(Settings.value(&"aim_anchor")):
			"muzzle":
				anchor = gun.muzzle_position()
			"player":
				anchor = _sprite.global_position + Vector2(0, -8)
		_aim_arrow.update_aim(anchor, aim, controllable and input.shooting(), get_physics_process_delta_time())


## Hysteresis: only turn when the aim is clearly in another quadrant.
func _set_facing(aim: Vector2) -> void:
	var want := _facing
	if absf(aim.x) > absf(aim.y) * 1.2:
		want = 3 if aim.x > 0.0 else 2
	elif absf(aim.y) > absf(aim.x) * 1.2:
		want = 0 if aim.y > 0.0 else 1
	if want != _facing:
		_facing = want
		_kick_squash(Vector2(0.12, -0.08))


# --- Animation ---------------------------------------------------------------------

func _animate(delta: float) -> void:
	# Squash spring.
	var force := -SQUASH_STIFFNESS * _squash - SQUASH_DAMPING * _squash_velocity
	_squash_velocity += force * delta
	_squash += _squash_velocity * delta
	var breathe := 0.0
	if _dead:
		_sprite.texture = _frames[0][ROW_SPECIAL]
		_feet.scale = Vector2.ONE
		_hop.position.y = 0.0
		return
	if _pose_left > 0.0:
		_pose_left -= delta
		_sprite.texture = _frames[1][_pose_override]
	elif _roll_left > 0.0:
		_sprite.texture = _roll_frame()
	elif _moving:
		# Cycle advances with distance so feet don't slide.
		var frame := int(_stride / STRIDE) % 4
		if frame != _step_frame:
			_step_frame = frame
			if frame % 2 == 1:
				Fx.dust(global_position + Vector2(randf_range(-2, 2), -1))
				Sound.play(&"footstep", global_position)
		_sprite.texture = _frames[_facing][frame]
		# Stepping frames sit 1px lower (weight on the planted foot).
		_hop.position.y = 0.0 if frame % 2 == 1 else -1.0
	else:
		_stride = 0.0
		_step_frame = 0
		_sprite.texture = _frames[_facing][0]
		_hop.position.y = 0.0
		breathe = sin(_time * 2.6) * 0.03
	# Lean into movement.
	var target_lean := clampf(velocity.x / 900.0, -0.09, 0.09) if _roll_left <= 0.0 else 0.0
	_lean = lerpf(_lean, target_lean, clampf(delta * 12.0, 0.0, 1.0))
	if _roll_left <= 0.0:
		_feet.rotation = _lean
	_feet.scale = Vector2(1.0 + _squash.x - breathe * 0.5, 1.0 + _squash.y + breathe)
	_shadow.scale = Vector2.ONE * (1.0 + _hop.position.y * 0.04)
	_update_flight()
	# Start / stop accents.
	if _moving != _was_moving_anim:
		_was_moving_anim = _moving
		_kick_squash(Vector2(-0.08, 0.1) if _moving else Vector2(0.12, -0.1))


var _was_moving_anim := false
var _roll_frames: Array[Texture2D] = []
var _roll_t := 0.0
var _roll_index := -1


## Adds an impulse to the squash spring (x = wider, y = taller).
func _kick_squash(amount: Vector2) -> void:
	_squash += amount
	_squash_velocity = Vector2.ZERO


# --- Dodge roll ----------------------------------------------------------------

func _start_roll(direction: Vector2) -> void:
	_roll_dir = direction.normalized()
	_roll_left = ROLL_TIME
	_iframes = maxf(_iframes, ROLL_IFRAMES)
	_roll_cooldown = ROLL_COOLDOWN * state.stat(Stats.Stat.ROLL_COOLDOWN) + ROLL_TIME
	_set_facing(_roll_dir)
	gun.visible = false
	Sound.play(&"roll", global_position)
	_kick_squash(Vector2(0.25, -0.22))
	Fx.dust(global_position)
	if state.stat(Stats.Stat.CALTROPS) > 0.0:
		Hazard.caltrop(global_position, self, state.stat(Stats.Stat.CALTROPS) > 1.0)
	Net.player_event(state.index, "roll", { "dir": _roll_dir })
	Perks.on_roll(self)


func _roll(delta: float) -> void:
	_roll_left -= delta
	var t := 1.0 - _roll_left / ROLL_TIME
	velocity = _roll_dir * ROLL_SPEED * lerpf(1.0, 0.4, t * t)
	_roll_visual(t)
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.04
		_afterimage()
	if _roll_left <= 0.0:
		_end_roll()


## Roll phases (fractions of ROLL_TIME): crouch, tumble, land.
const ROLL_CROUCH := 0.14
const ROLL_TUMBLE_END := 0.86
## Tumble frames shown over the roll (1.5 turns of the 4-frame ball).
const ROLL_TUMBLE_FRAMES := 6


## Crouch (jump pose) -> hand-drawn tumble frames -> landing stand. The
## sprite itself never rotates; the ball's cap and belt travel round it.
func _roll_frame() -> Texture2D:
	var t := _roll_t
	if t < ROLL_CROUCH:
		_sprite.flip_h = false
		return _frames[_facing][ROW_JUMP]
	if t < ROLL_TUMBLE_END:
		var index := int((t - ROLL_CROUCH) / (ROLL_TUMBLE_END - ROLL_CROUCH) * ROLL_TUMBLE_FRAMES)
		if index != _roll_index:
			_roll_index = index
			# Each quarter turn scuffs the floor.
			if index % 2 == 0:
				Fx.dust(global_position + Vector2(-_roll_side() * 4.0, -1))
		_sprite.flip_h = _roll_side() < 0.0
		return _roll_frames[index % _roll_frames.size()]
	_sprite.flip_h = false
	return _frames[_facing][0]


## +1 tumbling to the right, -1 to the left (vertical rolls keep facing).
func _roll_side() -> float:
	if absf(_roll_dir.x) > 0.2:
		return signf(_roll_dir.x)
	return -1.0 if _facing == 2 else 1.0


## Body motion during the roll (local rolls and remote puppets): squat to
## load the dive, a ball that skips along the floor, then a squashy stop.
func _roll_visual(t: float) -> void:
	_roll_t = t
	_feet.rotation = 0.0
	if t < ROLL_CROUCH:
		_hop.position.y = 0.0
		_squash = _squash.lerp(Vector2(0.22, -0.2), 0.5)
	elif t < ROLL_TUMBLE_END:
		var k := (t - ROLL_CROUCH) / (ROLL_TUMBLE_END - ROLL_CROUCH)
		# Two little skips while tumbling.
		_hop.position.y = -absf(sin(k * PI * 2.0)) * ROLL_HOP * 0.5
		_squash = _squash.lerp(Vector2.ZERO, 0.4)
	else:
		_hop.position.y = 0.0


func _end_roll() -> void:
	_roll_left = 0.0
	_roll_index = -1
	_sprite.flip_h = false
	_hop.position.y = 0.0
	_feet.rotation = 0.0
	gun.visible = not _dead
	gun.scale = Vector2(0.3, gun.scale.y)
	create_tween().tween_property(gun, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_kick_squash(Vector2(0.22, -0.18))
	Fx.dust(global_position + Vector2(-3, 0))
	Fx.dust(global_position + Vector2(3, 0))


func _afterimage() -> void:
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.texture
	ghost.offset = _sprite.offset
	ghost.flip_h = _sprite.flip_h
	ghost.global_transform = _sprite.global_transform
	ghost.modulate = Color(CharacterDB.get_character(state.character).color, 0.45)
	ghost.material = Fx.unshaded()
	ghost.z_index = -1
	Fx.layer().add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


# --- Remote puppets ----------------------------------------------------------------

## Network snapshot from the machine that owns this player.
func apply_remote(position_value: Vector2, aim_angle: float, move_value: Vector2, room: Vector2i) -> void:
	_remote_target = position_value
	_remote_aim = aim_angle
	_remote_move = move_value
	cell = room
	if not _remote_seen:
		_remote_seen = true
		global_position = position_value


func _puppet(delta: float) -> void:
	var to := _remote_target - global_position
	if to.length() > 64.0:
		global_position = _remote_target   # teleports / room changes
	else:
		global_position = global_position.lerp(_remote_target, clampf(delta * 14.0, 0.0, 1.0))
	_stride += to.length() * clampf(delta * 14.0, 0.0, 1.0)
	velocity = _remote_move * state.stat(Stats.Stat.MOVE_SPEED)
	_moving = _remote_move.length() > 0.1
	if _roll_left > 0.0:
		_roll_left -= delta
		_roll_visual(1.0 - _roll_left / ROLL_TIME)
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_afterimage_timer = 0.04
			_afterimage()
		if _roll_left <= 0.0:
			_end_roll()
		return
	var aim := Vector2.from_angle(_remote_aim)
	gun.aim(aim)
	_set_facing(aim)


## Events from the owning machine (rolls, hurt flashes, pickups poses...).
func remote_event(kind: String, data: Dictionary) -> void:
	match kind:
		"roll":
			_roll_dir = data.dir
			_roll_left = ROLL_TIME
			gun.visible = false
			_kick_squash(Vector2(0.25, -0.22))
			Sound.play(&"roll", global_position)
		"hurt":
			_flash(Color(1, 0.3, 0.3))
			_kick_squash(Vector2(0.2, -0.2))
			Sound.play(&"player_hurt", global_position)
		"celebrate":
			_pose_override = ROW_SPECIAL
			_pose_left = 0.9
			_kick_squash(Vector2(-0.2, 0.25))
		"reload":
			gun.play_reload_anim(StringName(data.gun), float(data.time))


# --- Damage --------------------------------------------------------------------

## Returns true when the hit landed (false during i-frames / rolls, and on
## remote puppets - their own machine decides).
func hurt(amount: int, from: Vector2) -> bool:
	if not is_local or _dead or _iframes > 0.0 or CheatMenu.god:
		return false
	# Fragile (glass cannon curses): every hit cuts deeper.
	var result := state.take_hit(amount + state.stat_int(Stats.Stat.FRAGILE))
	_iframes = HURT_IFRAMES
	Perks.on_hurt(self)
	_knock = (global_position - from).normalized() * 140.0
	_flash(Color(1, 0.3, 0.3))
	_kick_squash(Vector2(0.3, -0.25))
	Events.hit_stop(0.07)
	Events.screen_shake.emit(0.45)
	Events.player_hurt.emit(self)
	Net.player_event(state.index, "hurt", {})
	if result == "armor":
		Sound.play(&"armor_break", global_position)
		Fx.flash_ring(global_position + Vector2(0, -6), 26.0, Color(1.6, 1.8, 2.2))
		EnemyBullet.clear_all(global_position, 50.0)
	else:
		Sound.play(&"player_hurt", global_position)
		Blood.spray(global_position + Vector2(0, -6), Vector2.ZERO, 8, room_node(), PI)
	if result == "dead":
		_die()
	return true


func heal(amount: int) -> void:
	if state.heal(amount) > 0:
		_flash(Color(0.5, 1.5, 0.6))


func _flash(color: Color) -> void:
	_flash_material.set_shader_parameter(&"flash_color", color)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: _flash_material.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.25)


func _process(delta: float) -> void:
	var reloading := gun != null and gun.reload_anim_progress() >= 0.0
	if _was_reloading and not reloading:
		_bar_flash = 0.2
	_was_reloading = reloading
	_bar_flash = maxf(0.0, _bar_flash - delta)
	_muzzle_light.energy = maxf(0.0, _muzzle_light.energy - delta * 14.0)
	_reload_bar.queue_redraw()
	if _iframes > 0.0 and _roll_left <= 0.0 and not _dead:
		_sprite.visible = int(_iframes * 20.0) % 2 == 0
	else:
		_sprite.visible = true


func _die() -> void:
	_dead = true
	gun.visible = false
	_aim_arrow.visible = false
	velocity = Vector2.ZERO
	collision_layer = 0
	_roll_left = 0.0
	_feet.rotation = 0.0
	Sound.play(&"player_death", global_position)
	Events.hit_stop(0.2)
	Events.screen_shake.emit(0.8)
	_sprite.modulate = Color(0.75, 0.6, 0.6)
	_kick_squash(Vector2(0.4, -0.35))
	died.emit()
	Events.player_died.emit(self)


## Co-op: a downed partner comes back (next floor / room clear).
func revive(hp := 1) -> void:
	if not _dead:
		return
	_dead = false
	state.hp = maxi(state.hp, hp)
	collision_layer = 2 if is_local else 0
	gun.visible = true
	_sprite.modulate = Color.WHITE
	_iframes = 1.5
	_kick_squash(Vector2(-0.25, 0.3))
	Fx.flash_ring(global_position + Vector2(0, -8), 30.0, Color(1.6, 2.0, 1.6))
	Sound.play(&"heart", global_position)
	state.changed.emit()


# --- Bombs & active items -----------------------------------------------------------

func _place_bomb() -> void:
	if state.bombs <= 0:
		Sound.play(&"empty_click", global_position)
		return
	state.bombs -= 1
	state.changed.emit()
	Bomb.place(global_position, self)
	Profile.add("bombs")
	Net.world_event("bomb", { "pos": global_position, "player": state.index })


func _use_active() -> void:
	if state.active.is_empty():
		return
	if not state.active_ready():
		Sound.play(&"empty_click", global_position)
		return
	var effect: String = ItemDB.get_item(state.active).active.effect
	state.active_charge = 0
	state.changed.emit()
	ActiveItems.use(effect, self)


# --- Orbitals & familiars ---------------------------------------------------------

func _sync_orbitals() -> void:
	var want := state.stat_int(Stats.Stat.ORBITALS)
	while _orbitals.size() < want:
		var orb := Orbital.new()
		orb.player = self
		add_child(orb)
		_orbitals.append(orb)
	while _orbitals.size() > want:
		_orbitals.pop_back().queue_free()
	for i in _orbitals.size():
		(_orbitals[i] as Orbital).phase = TAU * i / maxf(1.0, _orbitals.size())


func _sync_familiars() -> void:
	var want := state.stat_int(Stats.Stat.FAMILIARS)
	while _familiars.size() < want:
		var buddy := Familiar.new()
		buddy.player = self
		buddy.index = _familiars.size()
		var parent := get_parent()
		if parent:
			parent.add_child.call_deferred(buddy)
			buddy.set_deferred(&"global_position", global_position)
		_familiars.append(buddy)
	while _familiars.size() > want:
		_familiars.pop_back().queue_free()


## Isaac pickup pose: arms up, the new item held over the hero's head.
func celebrate(icon: Texture2D) -> void:
	var held := Sprite2D.new()
	held.texture = icon
	held.position = Vector2(0, -24)
	held.material = Fx.unshaded()
	held.z_index = 10
	add_child(held)
	_pose_override = ROW_SPECIAL
	_pose_left = 0.9
	_kick_squash(Vector2(-0.2, 0.25))
	Fx.flash_ring(global_position + Vector2(0, -20), 24.0, Color(2.0, 1.8, 1.2))
	Net.player_event(state.index, "celebrate", {})
	var tween := held.create_tween()
	tween.tween_property(held, "position:y", -28.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.7)
	tween.tween_property(held, "modulate:a", 0.0, 0.25)
	tween.tween_callback(held.queue_free)


## Teleports the player (room transitions keep the familiars along).
func place_at(world: Vector2) -> void:
	global_position = world
	velocity = Vector2.ZERO
	_remote_target = world
	for buddy in _familiars:
		if is_instance_valid(buddy):
			buddy.global_position = world


## Gungeon-style reload bar over the head: a slider runs along it and the
## bar flashes when the gun is ready again.
func _draw_reload_bar() -> void:
	var p := gun.reload_anim_progress()
	if p < 0.0 and _bar_flash <= 0.0:
		return
	var ink := Color("141b1b")
	_reload_bar.draw_rect(Rect2(-9, -2, 18, 4), ink)
	if p >= 0.0:
		_reload_bar.draw_rect(Rect2(-8, -1, 16, 2), Color("3b3643"))
		_reload_bar.draw_rect(Rect2(-8, -1, 16.0 * p, 2), Color("ffcb8d"))
		var x := -8.0 + 16.0 * p
		_reload_bar.draw_rect(Rect2(x - 1, -3, 2, 6), Color("f2eaf1"))
	else:
		_reload_bar.draw_rect(Rect2(-8, -1, 16, 2), Color(2.0, 2.0, 1.6, _bar_flash / 0.2))


## Horror director: dims / kills this player's light (flickers, blackouts).
func set_light_mult(mult: float) -> void:
	_light.energy = 1.1 * mult


# --- Gore -------------------------------------------------------------------------------

var _bloody := 0.0
var _print_from := Vector2.INF
var _print_side := 1.0
var _wet_check := 0.0


## The Room node this player is standing in (blood stains go there).
func room_node() -> Node2D:
	var game := get_tree().current_scene
	return game.call(&"room_node", cell) if game and game.has_method(&"room_node") else null


## Walk through a fresh blood pool and you track red footprints for a while.
func _footprints() -> void:
	_wet_check -= get_physics_process_delta_time()
	if _wet_check <= 0.0:
		_wet_check = 0.1
		if Blood.is_wet(global_position):
			_bloody = 1.0
	if _print_from == Vector2.INF or global_position.distance_to(_print_from) > 40.0:
		_print_from = global_position
		return
	if _bloody <= 0.0 or _roll_left > 0.0 or is_flying():
		_print_from = global_position
		return
	var step := global_position - _print_from
	if step.length() < 7.0:
		return
	_print_side = -_print_side
	var side := step.normalized().orthogonal() * 2.0 * _print_side
	Blood.footprint(global_position + side, step.angle(), _bloody, room_node())
	_bloody -= 0.07
	_print_from = global_position


func is_flying() -> bool:
	return state != null and state.stat(Stats.Stat.FLIGHT) > 0.0


# --- Flight -----------------------------------------------------------------------------

const WING_UP := preload("res://assets/art/blood/wing_up.png")
const WING_DOWN := preload("res://assets/art/blood/wing_down.png")
const HOVER := 7.0

var _wings: Array[Sprite2D] = []
var _flight := 0.0   # 0 grounded .. 1 fully airborne (eases in / out)


## Flying heroes sprout wings, rise off the floor and draw above rocks,
## pits and blocks; the shadow stays on the ground below.
func _update_flight() -> void:
	var want := 1.0 if is_flying() and not _dead else 0.0
	_flight = move_toward(_flight, want, get_process_delta_time() * 2.5)
	if _flight <= 0.0:
		if not _wings.is_empty():
			for wing in _wings:
				wing.queue_free()
			_wings.clear()
			z_index = 0
		return
	if _wings.is_empty():
		for side in [-1.0, 1.0]:
			var wing := Sprite2D.new()
			wing.centered = false
			wing.flip_h = side > 0.0
			wing.material = _sprite.material
			_hop.add_child(wing)
			_hop.move_child(wing, 0)
			_wings.append(wing)
		Fx.puff(global_position + Vector2(0, -10), Color(1, 1, 1, 0.6))
	# Above everything that stands on the floor.
	z_index = 6
	var flap := sin(_time * 11.0)
	var lift := ease(_flight, -2.0)
	_hop.position.y = -HOVER * lift + flap * 1.2 * lift
	_shadow.scale = Vector2.ONE * lerpf(1.0, 0.7 + flap * 0.05, lift)
	_shadow.modulate.a = lerpf(0.6, 0.4, lift)
	var back := _facing == 1   # facing up: wings are in front of us
	for i in _wings.size():
		var wing := _wings[i]
		wing.texture = WING_UP if flap > 0.0 else WING_DOWN
		wing.z_index = 1 if back else -1
		wing.scale = Vector2.ONE * lift
		var side := -1.0 if i == 0 else 1.0
		# Side views: the far wing tucks in behind the body.
		var spread := 1.0
		if (_facing == 2 and side > 0.0) or (_facing == 3 and side < 0.0):
			spread = 0.5
		wing.scale.x = lift * spread
		wing.position = Vector2(-16.0 * spread if side < 0.0 else 0.0, -20.0) + Vector2(side * 1.0, 0)
		wing.modulate = Color(1, 1, 1, 0.95)


# --- Pings (co-op) ------------------------------------------------------------------

var _ping_cooldown := 0


## Marks the spot you aim at (the mouse, or a little way along a pad's aim)
## and says what's there, for everyone.
func _ping(aim: Vector2, at_override := Vector2.INF) -> void:
	var now := Time.get_ticks_msec()
	if now < _ping_cooldown:
		return
	_ping_cooldown = now + 400
	var at := get_global_mouse_position() if input.is_keyboard() and not PlayerInput._pad0() else gun.global_position + aim.normalized() * 70.0
	if at_override != Vector2.INF:
		at = at_override
	var origin := Geo.room_origin(cell)
	at = at.clamp(origin + Vector2(Geo.WALL, Geo.WALL), origin + Geo.ROOM_SIZE - Vector2(Geo.WALL, Geo.WALL))
	var word := _ping_word(at)
	var color: Color = CharacterDB.get_character(state.character).color
	Ping.spawn(at, color, word)
	Net.world_event("ping", { "pos": at, "player": state.index, "word": word })


## What's near the pinged spot, in a word or two.
func _ping_word(at: Vector2) -> String:
	var best := "HERE"
	var best_d := 22.0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var d := (node as Node2D).global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = "LOOK OUT"
	for node in get_tree().get_nodes_in_group(&"pedestals"):
		var pedestal := node as Pedestal
		var d := pedestal.global_position.distance_to(at)
		if d < best_d and not pedestal.content_id.is_empty():
			best_d = d
			best = Profile.name_of(pedestal.content_id).to_upper() if pedestal.content_type != "pickup" else String(pedestal.content_id).to_upper()
	for node in get_tree().get_nodes_in_group(&"pickups"):
		var d := (node as Node2D).global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = String(node.get(&"kind")).replace("_half", "").replace("coin5", "coins").to_upper()
	var room_node_here: Node = room_node()
	if room_node_here:
		for child in room_node_here.get_children():
			if child is Chest and not (child as Chest).is_opened() and (child as Node2D).global_position.distance_to(at) < best_d:
				best_d = (child as Node2D).global_position.distance_to(at)
				best = "GOLD CHEST" if (child as Chest).locked else "CHEST"
	return best
