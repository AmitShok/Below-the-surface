class_name Player
extends CharacterBody2D
## A playable hero. Reads controls from its own PlayerInput and keeps its
## run inventory in a PlayerState, so several can play at once (co-op).
##
## Juice: squash & stretch, walk bob, dust, dodge-roll with afterimages and
## i-frames, hit flash + blink, knockback, hit-stop and shake on damage.

signal died

const SHEET_FRAME := Vector2i(16, 16)
const ROLL_TIME := 0.34
const ROLL_IFRAMES := 0.3
const ROLL_SPEED := 175.0
const ROLL_COOLDOWN := 0.5
const HURT_IFRAMES := 1.1
const ACCEL := 900.0
const FRICTION := 1100.0
const HIT_FLASH := preload("res://shaders/hit_flash.gdshader")
const SHADOW := preload("res://assets/ninja/characters/shadow.png")

var state: PlayerState
var input: PlayerInput
## Room cell the player is standing in (set by Game).
var cell := Vector2i(-1, -1)
var gun: Gun
## Set by Game: false while transitions / cutscenes run.
var controllable := true

var _sprite := Sprite2D.new()
var _body := Node2D.new()      # squash/stretch pivot (feet)
var _shadow := Sprite2D.new()
var _light := PointLight2D.new()
var _frames: Array = []        # [dir][frame] -> AtlasTexture
var _facing := 0               # 0 down, 1 up, 2 left, 3 right
var _walk_time := 0.0
var _roll_left := 0.0
var _roll_cooldown := 0.0
var _roll_dir := Vector2.ZERO
var _iframes := 0.0
var _knock := Vector2.ZERO
var _squash_tween: Tween
var _was_moving := false
var _flash_material := ShaderMaterial.new()
var _afterimage_timer := 0.0
var _orbitals: Array[Node2D] = []
var _familiars: Array[Node2D] = []
var _dead := false


func setup(player_state: PlayerState) -> void:
	state = player_state
	input = PlayerInput.new(state.device)


func _ready() -> void:
	add_to_group(&"players")
	collision_layer = 2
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
	add_child(_body)
	_body.add_child(_sprite)
	_sprite.offset = Vector2(0, -8)
	_flash_material.shader = HIT_FLASH
	_sprite.material = _flash_material

	var sheet: Texture2D = load(CharacterDB.get_character(state.character).sheet)
	for dir in 4:
		var list: Array[Texture2D] = []
		for row in 7:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(Vector2(dir * 16, row * 16), Vector2(SHEET_FRAME))
			list.append(atlas)
		_frames.append(list)
	_sprite.texture = _frames[0][0]

	gun = Gun.new()
	gun.position = Vector2(0, -6)
	_body.add_child(gun)
	gun.setup(self, state)

	_light.texture = _light_texture()
	_light.texture_scale = 1.0
	_light.energy = 1.1
	_light.color = Color(1.0, 0.9, 0.75)
	_light.position = Vector2(0, -6)
	_light.shadow_enabled = false
	add_child(_light)
	state.changed.connect(_on_state_changed)
	_on_state_changed()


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


func _update_mask() -> void:
	# Walls always; rocks and pits unless flying.
	var flying := state != null and state.stat(Stats.Stat.FLIGHT) > 0.0
	collision_mask = 1 if flying else (1 | 32 | 64)


func _on_state_changed() -> void:
	_update_mask()
	_sync_orbitals()
	_sync_familiars()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_iframes = maxf(0.0, _iframes - delta)
	_roll_cooldown = maxf(0.0, _roll_cooldown - delta)
	var mouse := get_global_mouse_position()
	var aim := input.aim(gun.global_position, mouse) if controllable else Vector2.from_angle(gun.aim_angle)

	if _roll_left > 0.0:
		_roll(delta)
	else:
		var move := input.move() if controllable else Vector2.ZERO
		var speed := state.stat(Stats.Stat.MOVE_SPEED)
		if move != Vector2.ZERO:
			velocity = velocity.move_toward(move * speed, ACCEL * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
		if controllable and input.roll_pressed() and _roll_cooldown <= 0.0:
			_start_roll(move if move != Vector2.ZERO else aim)
		_animate_walk(delta, move)
		gun.aim(aim)
		_face(aim)
		if controllable:
			gun.tick(delta, input.shooting(), input.reload_pressed())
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
			if input.bomb_pressed():
				_place_bomb()
			if input.active_pressed():
				_use_active()
		else:
			gun.tick(delta, false, false)

	var own := velocity
	velocity += _knock
	_knock = _knock.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	velocity = own
	_blink()


func _face(aim: Vector2) -> void:
	if absf(aim.x) > absf(aim.y) * 0.9:
		_facing = 3 if aim.x > 0.0 else 2
	else:
		_facing = 0 if aim.y > 0.0 else 1


func _animate_walk(delta: float, move: Vector2) -> void:
	var moving := move != Vector2.ZERO
	if moving:
		_walk_time += delta * 9.0
		var frame := int(_walk_time) % 4
		_sprite.texture = _frames[_facing][frame]
		# Bob on the contact frames, dust on the steps.
		_sprite.position.y = -1.0 if frame % 2 == 1 else 0.0
		if int(_walk_time) != int(_walk_time - delta * 9.0) and frame % 2 == 0:
			Fx.dust(global_position + Vector2(0, -1))
			Sound.play(&"footstep", global_position)
	else:
		_walk_time = 0.0
		_sprite.texture = _frames[_facing][0]
		# Idle breathing.
		_sprite.position.y = 0.0
		_body.scale.y = 1.0 + sin(Time.get_ticks_msec() / 300.0) * 0.03
	if moving != _was_moving:
		_was_moving = moving
		_squash(Vector2(0.85, 1.15) if moving else Vector2(1.15, 0.88), 0.14)


func _squash(amount: Vector2, duration: float) -> void:
	if _squash_tween:
		_squash_tween.kill()
	_body.scale = amount
	_squash_tween = create_tween()
	_squash_tween.tween_property(_body, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Dodge roll ----------------------------------------------------------------

func _start_roll(direction: Vector2) -> void:
	_roll_dir = direction.normalized()
	_roll_left = ROLL_TIME
	_iframes = maxf(_iframes, ROLL_IFRAMES)
	_roll_cooldown = ROLL_COOLDOWN * state.stat(Stats.Stat.ROLL_COOLDOWN) + ROLL_TIME
	gun.visible = false
	Sound.play(&"roll", global_position)
	_squash(Vector2(1.3, 0.7), 0.1)
	Fx.dust(global_position)
	if state.stat(Stats.Stat.CALTROPS) > 0.0:
		Hazard.caltrop(global_position, self, state.stat(Stats.Stat.CALTROPS) > 1.0)


func _roll(delta: float) -> void:
	_roll_left -= delta
	var t := 1.0 - _roll_left / ROLL_TIME
	velocity = _roll_dir * ROLL_SPEED * lerpf(1.0, 0.45, t)
	# Tumble: spin the body and use the jump pose.
	_sprite.texture = _frames[_facing][5]
	_body.rotation = t * TAU * (1.0 if _roll_dir.x >= 0.0 else -1.0)
	_body.scale = Vector2(1.0, 0.85 + 0.15 * absf(cos(t * PI)))
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.045
		_afterimage()
	if _roll_left <= 0.0:
		_body.rotation = 0.0
		gun.visible = true
		_squash(Vector2(1.2, 0.85), 0.15)
		Fx.dust(global_position)


func _afterimage() -> void:
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.texture
	ghost.offset = _sprite.offset
	ghost.global_transform = _sprite.global_transform
	ghost.modulate = Color(CharacterDB.get_character(state.character).color, 0.5)
	ghost.material = Fx.unshaded()
	ghost.z_index = -1
	Fx.layer().add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.22)
	tween.tween_callback(ghost.queue_free)


# --- Damage --------------------------------------------------------------------

## Returns true when the hit landed (false during i-frames / rolls).
func hurt(amount: int, from: Vector2) -> bool:
	if _dead or _iframes > 0.0:
		return false
	var result := state.take_hit(amount)
	_iframes = HURT_IFRAMES
	_knock = (global_position - from).normalized() * 140.0
	_flash(Color(1, 0.3, 0.3))
	Events.hit_stop(0.07)
	Events.screen_shake.emit(0.45)
	Events.player_hurt.emit(self)
	if result == "armor":
		Sound.play(&"armor_break", global_position)
		Fx.flash_ring(global_position + Vector2(0, -6), 26.0, Color(1.6, 1.8, 2.2))
		EnemyBullet.clear_all(global_position, 50.0)
	else:
		Sound.play(&"player_hurt", global_position)
		Fx.gibs(global_position + Vector2(0, -6), Color(1.8, 0.3, 0.3), 5)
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


func _blink() -> void:
	if _iframes > 0.0 and _roll_left <= 0.0:
		_sprite.visible = int(_iframes * 20.0) % 2 == 0
	else:
		_sprite.visible = true


func _die() -> void:
	_dead = true
	gun.visible = false
	velocity = Vector2.ZERO
	collision_layer = 0
	Sound.play(&"player_death", global_position)
	Events.hit_stop(0.2)
	Events.screen_shake.emit(0.8)
	_sprite.texture = _frames[0][6]
	var tween := create_tween()
	tween.tween_property(_body, "rotation", PI * 0.5, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_body, "modulate", Color(0.6, 0.4, 0.4), 0.6)
	died.emit()
	Events.player_died.emit(self)


# --- Bombs & active items -----------------------------------------------------------

func _place_bomb() -> void:
	if state.bombs <= 0:
		Sound.play(&"empty_click", global_position)
		return
	state.bombs -= 1
	state.changed.emit()
	Bomb.place(global_position, self)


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


## Isaac pickup pose: the new item is held up over the hero's head.
func celebrate(icon: Texture2D) -> void:
	var held := Sprite2D.new()
	held.texture = icon
	held.position = Vector2(0, -24)
	held.material = Fx.unshaded()
	held.z_index = 10
	add_child(held)
	_squash(Vector2(0.8, 1.25), 0.3)
	Fx.flash_ring(global_position + Vector2(0, -20), 24.0, Color(2.0, 1.8, 1.2))
	var tween := held.create_tween()
	tween.tween_property(held, "position:y", -28.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.7)
	tween.tween_property(held, "modulate:a", 0.0, 0.25)
	tween.tween_callback(held.queue_free)


## Teleports the player (room transitions keep the familiars along).
func place_at(world: Vector2) -> void:
	global_position = world
	velocity = Vector2.ZERO
	for buddy in _familiars:
		if is_instance_valid(buddy):
			buddy.global_position = world
