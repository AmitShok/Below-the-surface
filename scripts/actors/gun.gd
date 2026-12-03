class_name Gun
extends Node2D
## The gun a player holds. Reads the equipped gun from the player's
## PlayerState and layers the player's stats on top every shot, so items
## and synergies apply instantly. Fires Projectiles; juice is the
## Vlambeer recipe (flare, kick, shell, camera nudge, shake).

signal fired
signal reload_started(duration: float)
signal reloaded

const MULTISHOT_FAN := 0.16  # radians between extra shots
const RECOIL := 2.0
const HOLD_DISTANCE := 3.0
## Where the hands hold the gun, relative to the hero's feet: hand height,
## nudged to the side the hero faces.
const HAND_HEIGHT := -4.5

var player: Node2D
var state: PlayerState
var aim_angle := 0.0

var _cooldown := 0.0
var _reload_left := 0.0
var _reload_total := 0.0
var _gun_id: StringName
var _sprite := Sprite2D.new()
var _holder := Node2D.new()
var _muzzle := Vector2.ZERO
var _kick_tween: Tween
var _trigger_was_down := false
var _anim: ReloadAnim
var _anim_left := 0.0
var _anim_total := 1.0
## Fists drawn on the grip (and on the barrel of long guns).
var _front_hand := GunHand.new()
var _back_hand := GunHand.new()
var _two_handed := false


func _ready() -> void:
	add_child(_holder)
	_holder.add_child(_sprite)
	_sprite.z_index = 0
	# The support hand sits behind the gun, the trigger hand in front of it.
	_back_hand.z_index = -1
	_front_hand.z_index = 1
	_holder.add_child(_back_hand)
	_holder.add_child(_front_hand)
	_anim = ReloadAnim.new(self, _holder, _sprite)


func setup(owner_player: Node2D, player_state: PlayerState) -> void:
	player = owner_player
	state = player_state
	state.changed.connect(_sync)
	_sync()


func _sync() -> void:
	var gun := state.current_gun()
	if gun.is_empty():
		return
	if gun.id != _gun_id:
		_gun_id = gun.id
		if _anim:
			_anim.stop()
		_anim_left = 0.0
		_reload_left = 0.0
		var data := GunDB.get_gun(_gun_id)
		_sprite.texture = SkinDB.gun_texture(_gun_id, SkinDB.finish_for(state, _gun_id))
		_sprite.centered = false
		var grip := Vector2(data.grip[0], data.grip[1])
		_sprite.offset = -grip
		_muzzle = Vector2(data.muzzle[0], data.muzzle[1]) - grip
		# Trigger hand on the grip; long guns get a support hand on the barrel.
		var skin: Color = CharacterDB.get_character(state.character).get("hand", Color("f1c471"))
		_front_hand.color = skin
		_back_hand.color = skin.darkened(0.15)
		_front_hand.position = Vector2(0, 0.5)
		var width := _sprite.texture.get_width()
		_two_handed = width >= 14
		_back_hand.visible = _two_handed
		_back_hand.position = Vector2(clampf(_muzzle.x - 5.0, 4.0, 9.0), 0.5)
		_front_hand.queue_redraw()
		_back_hand.queue_redraw()
		_holder.position = Vector2(HOLD_DISTANCE, 0)
		# Pop the new gun in.
		_holder.scale = Vector2(0.4, 1.4)
		create_tween().tween_property(_holder, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func data() -> Dictionary:
	return state.gun_data(_gun_id)


func magazine_size() -> int:
	return maxi(1, roundi(float(data().mag) * state.stat(Stats.Stat.MAG_SIZE)))


func is_reloading() -> bool:
	return _reload_left > 0.0


func reload_progress() -> float:
	return 1.0 - _reload_left / _reload_total if is_reloading() else 1.0


## Points the gun from the hands; flips instead of rotating upside down.
func aim(direction: Vector2) -> void:
	aim_angle = direction.angle()
	rotation = aim_angle
	var side := -1.0 if direction.x < 0.0 else 1.0
	scale.y = side
	# Aiming up the gun is held beside the head and drawn behind the body;
	# otherwise at hand height, pushed a little along the aim.
	var up := direction.y < -0.35
	position = Vector2(side * (3.0 if up else 1.5), HAND_HEIGHT) + direction * 1.0
	# Behind the body (hands included) when aiming up, in front otherwise.
	z_index = -2 if up else 1
	# Aiming up, the body hides the support hand.
	_back_hand.visible = _two_handed and not up


func muzzle_position() -> Vector2:
	return _holder.global_transform * _muzzle


func tick(delta: float, trigger_down: bool, reload_pressed: bool) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var gun := state.current_gun()
	if gun.is_empty():
		return
	if is_reloading():
		_reload_left -= delta * 1.0
		if _reload_left <= 0.0:
			_finish_reload(gun)
		_trigger_was_down = trigger_down
		return
	if reload_pressed and gun.mag < magazine_size() and _has_reserve(gun):
		_start_reload(gun)
		return
	var d := data()
	var wants := trigger_down
	_trigger_was_down = trigger_down
	if not wants or _cooldown > 0.0:
		return
	if gun.mag <= 0:
		if _has_reserve(gun):
			_start_reload(gun)
		else:
			Sound.play(&"empty_click", global_position)
			_cooldown = 0.3
		return
	if d.get("lightning", false):
		_fire_lightning(gun, d)
	else:
		_fire(gun, d)


func _has_reserve(gun: Dictionary) -> bool:
	return int(GunDB.get_gun(gun.id).ammo) == 0 or int(gun.ammo) > 0


func _fire(gun: Dictionary, d: Dictionary, echo := false) -> void:
	var count := int(d.get("count", 1)) + state.stat_int(Stats.Stat.EXTRA_SHOTS)
	var spread := deg_to_rad(float(d.spread) * state.stat(Stats.Stat.SPREAD))
	var is_ring := float(d.spread) >= 359.0
	var origin := muzzle_position()
	var speed := float(d.speed) * state.stat(Stats.Stat.SHOT_SPEED)
	var damage := float(d.damage) * state.stat(Stats.Stat.DAMAGE) * Perks.damage_mult(player)
	var crit_chance := state.stat(Stats.Stat.CRIT_CHANCE)
	var crit_mult := Stats.CRIT_MULTIPLIER + state.stat(Stats.Stat.CRIT_DAMAGE)
	# Last round in the magazine: Last Shot makes it hit harder and burst.
	var last_shot := Perks.value(player, Stats.Stat.LAST_SHOT)
	var is_last := not echo and last_shot > 0.0 and int(gun.mag) == 1
	if is_last:
		damage *= 1.0 + last_shot
	var parent := get_tree().get_first_node_in_group(&"bullet_layer")
	var volley := []
	var angles: Array[float] = []
	for i in count:
		if is_ring:
			angles.append(aim_angle + TAU * i / count)
		elif int(d.get("count", 1)) > 1:
			angles.append(aim_angle + randf_range(-0.5, 0.5) * spread)
		else:
			angles.append(aim_angle + (i - (count - 1) * 0.5) * MULTISHOT_FAN + randf_range(-0.5, 0.5) * spread)
	# Backshot: the same again out of the back.
	var backs := int(Perks.value(player, Stats.Stat.BACKSHOT))
	for b in backs:
		angles.append(aim_angle + PI + (b - (backs - 1) * 0.5) * MULTISHOT_FAN)
	var perk := {
		"poison": Perks.value(player, Stats.Stat.POISON), "bleed": Perks.value(player, Stats.Stat.BLEED),
		"spectral": Perks.value(player, Stats.Stat.SPECTRAL) > 0.0, "boomerang": int(Perks.value(player, Stats.Stat.BOOMERANG)),
		"growth": Perks.value(player, Stats.Stat.GROWTH), "wiggle": Perks.value(player, Stats.Stat.WIGGLE),
		"fear": Perks.value(player, Stats.Stat.FEAR), "execute": minf(0.35, Perks.value(player, Stats.Stat.EXECUTE)),
	}
	for angle in angles:
		var crit := randf() < crit_chance
		var bullet := Projectile.new()
		bullet.shooter = player
		bullet.damage = damage * (crit_mult if crit else 1.0)
		bullet.is_crit = crit
		bullet.pierce = int(d.get("pierce", 0)) + state.stat_int(Stats.Stat.PIERCE)
		bullet.bounce = int(d.get("bounce", 0)) + state.stat_int(Stats.Stat.BOUNCE)
		bullet.homing = float(d.get("homing", 0.0)) + state.stat(Stats.Stat.HOMING)
		bullet.burn = float(d.get("burn", 0.0)) + state.stat(Stats.Stat.BURN)
		bullet.freeze = state.stat(Stats.Stat.FREEZE)
		bullet.chain = int(d.get("chain", 0)) + state.stat_int(Stats.Stat.CHAIN)
		bullet.explode = float(d.get("explode", 0.0)) + state.stat(Stats.Stat.EXPLOSIVE) + (24.0 if is_last else 0.0)
		bullet.explosion_scale = 1.0
		bullet.split = int(d.get("split", 0)) + state.stat_int(Stats.Stat.SPLIT)
		bullet.knockback = 60.0 * float(d.get("knock", 1.0)) * state.stat(Stats.Stat.KNOCKBACK)
		bullet.range_left = float(d.range) * state.stat(Stats.Stat.RANGE)
		bullet.size = state.stat(Stats.Stat.SHOT_SIZE) * float(d.get("size", 1.0)) * (1.5 if is_last else 1.0)
		bullet.bullet_style = d.bullet
		bullet.poison = perk.poison
		bullet.bleed = perk.bleed
		bullet.spectral = perk.spectral
		bullet.boomerang = perk.boomerang
		bullet.growth = perk.growth
		bullet.wiggle = perk.wiggle
		bullet.fear = perk.fear
		bullet.execute = perk.execute
		bullet.velocity = Vector2.from_angle(angle) * speed * randf_range(0.95, 1.05)
		volley.append([bullet.velocity, bullet.pierce, bullet.bounce, bullet.homing, bullet.explode, bullet.split, bullet.range_left, bullet.size,
			{ "spectral": perk.spectral, "boomerang": perk.boomerang, "growth": perk.growth, "wiggle": perk.wiggle }])
		parent.add_child(bullet)
		bullet.global_position = origin
	if is_last:
		Fx.flash_ring(origin, 14.0, Color(2.4, 1.6, 0.8))
	var shake := float(d.get("shake", 0.04))
	Sound.play(d.sound, origin, float(d.get("pitch", 1.0)) * randf_range(0.97, 1.03) * (1.12 if echo else 1.0))
	Fx.muzzle_flare(origin, aim_angle)
	Net.shot(state.index, { "origin": origin, "aim": aim_angle, "style": d.bullet, "sound": d.sound, "pitch": float(d.get("pitch", 1.0)), "bullets": volley })
	if echo:
		return
	if not CheatMenu.bottomless:
		gun.mag -= 1
	_cooldown = 1.0 / maxf(0.5, float(d.rate) * state.stat(Stats.Stat.FIRE_RATE) * Perks.fire_rate_mult(player))
	_kick()
	Events.screen_shake.emit(shake)
	Events.camera_kick.emit(-Vector2.from_angle(aim_angle) * (1.0 + shake * 14.0))
	if d.bullet in ["round", "pellet"]:
		Fx.casing(_holder.global_position, aim_angle, scale.y < 0.0)
	# Echo: the whole volley again a moment later (free).
	if randf() < minf(0.75, Perks.value(player, Stats.Stat.ECHO)):
		get_tree().create_timer(0.11, false).timeout.connect(func() -> void:
			if is_inside_tree() and player and player.call(&"is_alive"):
				_fire(gun, d, true))
	fired.emit()
	state.changed.emit()
	if gun.mag <= 0 and _has_reserve(gun):
		_start_reload(gun)


func _kick() -> void:
	if _kick_tween:
		_kick_tween.kill()
	_holder.position = Vector2(HOLD_DISTANCE - RECOIL, 0)
	_holder.rotation = -0.25
	_kick_tween = create_tween().set_parallel()
	_kick_tween.tween_property(_holder, "position", Vector2(HOLD_DISTANCE, 0), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_kick_tween.tween_property(_holder, "rotation", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _start_reload(gun: Dictionary) -> void:
	var d := data()
	_reload_total = maxf(0.15, float(d.reload) / state.stat(Stats.Stat.RELOAD_SPEED))
	_reload_left = _reload_total
	Sound.play(&"reload_out", global_position)
	reload_started.emit(_reload_total)
	play_reload_anim(_gun_id, _reload_total)
	Net.player_event(state.index, "reload", { "gun": String(_gun_id), "time": _reload_total })
	Perks.on_reload(player)


## Plays the mechanical reload for `gun_id` over `duration` seconds (also
## used to mirror a partner's reload online).
func play_reload_anim(gun_id: StringName, duration: float) -> void:
	if _kick_tween:
		_kick_tween.kill()
	_anim_total = maxf(0.05, duration)
	_anim_left = _anim_total
	_anim.start(gun_id, Vector2(HOLD_DISTANCE, 0))


func _process(delta: float) -> void:
	if _anim and _anim.active:
		_anim_left -= delta
		_anim.update(clampf(1.0 - _anim_left / _anim_total, 0.0, 1.0), delta)
		if _anim_left <= 0.0:
			_anim.finish()


func _finish_reload(gun: Dictionary) -> void:
	_reload_left = 0.0
	var size := magazine_size()
	var reserve := int(GunDB.get_gun(gun.id).ammo)
	if reserve == 0:
		gun.mag = size
	else:
		var need := size - int(gun.mag)
		var take := mini(need, int(gun.ammo))
		gun.mag += take
		if not CheatMenu.infinite_ammo:
			gun.ammo -= take
	if _anim.active:
		_anim.finish()
	reloaded.emit()
	state.changed.emit()


## Cancels any reload (gun swaps).
func cancel_reload() -> void:
	_reload_left = 0.0
	_anim_left = 0.0
	_anim.stop()


## Online: replay another machine's volley as cosmetic bullets (they look
## and bounce the same but never deal damage here - the shooter's machine
## reports its own hits).
func remote_fire(data: Dictionary) -> void:
	var parent := get_tree().get_first_node_in_group(&"bullet_layer")
	if parent == null:
		return
	var origin: Vector2 = data.origin
	for pair in data.get("bolts", []):
		ChainLightning.bolt(pair[0], pair[1], 0.14, 1.2)
	for entry in data.bullets:
		var bullet := Projectile.new()
		bullet.shooter = player
		bullet.cosmetic = true
		bullet.velocity = entry[0]
		bullet.pierce = entry[1]
		bullet.bounce = entry[2]
		bullet.homing = entry[3]
		bullet.explode = entry[4]
		bullet.split = entry[5]
		bullet.range_left = entry[6]
		bullet.size = entry[7]
		if entry.size() > 8:
			var extra: Dictionary = entry[8]
			bullet.spectral = bool(extra.get("spectral", false))
			bullet.boomerang = int(extra.get("boomerang", 0))
			bullet.growth = float(extra.get("growth", 0.0))
			bullet.wiggle = float(extra.get("wiggle", 0.0))
		bullet.bullet_style = data.style
		parent.add_child(bullet)
		bullet.global_position = origin
	aim(Vector2.from_angle(float(data.aim)))
	_kick()
	Sound.play(StringName(data.sound), origin, float(data.get("pitch", 1.0)))
	Fx.muzzle_flare(origin, float(data.aim))


## 0..1 while a reload animation plays, -1 otherwise (drives the reload bar).
func reload_anim_progress() -> float:
	if _anim == null or not _anim.active:
		return -1.0
	return clampf(1.0 - _anim_left / _anim_total, 0.0, 1.0)


# --- Storm Coil: hitscan chain lightning ---------------------------------------------

## Instant bolt to the enemy nearest the aim line (within range and line of
## sight), which then leaps on to the next enemies. Extra-shot items add
## more bolts to different targets.
func _fire_lightning(gun: Dictionary, d: Dictionary) -> void:
	var origin := muzzle_position()
	var damage := float(d.damage) * state.stat(Stats.Stat.DAMAGE)
	var hops := int(d.get("chain", 0)) + state.stat_int(Stats.Stat.CHAIN)
	var reach := float(d.range) * state.stat(Stats.Stat.RANGE)
	var count := 1 + state.stat_int(Stats.Stat.EXTRA_SHOTS)
	var crit_chance := state.stat(Stats.Stat.CRIT_CHANCE)
	var hit := {}
	var bolts := []
	for i in count:
		var target := _lightning_target(origin, reach, hit)
		var end: Vector2
		if target:
			hit[target] = true
			end = target.global_position + Vector2(0, -4)
			var crit := randf() < crit_chance
			var amount := damage * (Stats.CRIT_MULTIPLIER if crit else 1.0)
			target.call(&"take_damage", amount, origin.direction_to(end) * 40.0, crit, player)
			Events.enemy_hit.emit(target, crit)
			var burn := state.stat(Stats.Stat.BURN)
			if burn > 0.0:
				target.call(&"ignite", amount * burn)
			if state.stat(Stats.Stat.FREEZE) > randf():
				target.call(&"chill", 1.6)
			ChainLightning.strike(target, amount * 0.7, hops, hit, player)
		else:
			# Nothing in reach: the bolt cracks into the nearest wall.
			var dir := Vector2.from_angle(aim_angle + randf_range(-0.25, 0.25))
			end = origin + dir * reach
			var query := PhysicsRayQueryParameters2D.create(origin, end, 1 | 32)
			var ray := get_world_2d().direct_space_state.intersect_ray(query)
			if not ray.is_empty():
				end = ray.position
			Fx.zap(end)
		ChainLightning.bolt(origin, end, 0.14, 1.0)
		bolts.append([origin, end])
	if not CheatMenu.bottomless:
		gun.mag -= 1
	_cooldown = 1.0 / maxf(0.5, float(d.rate) * state.stat(Stats.Stat.FIRE_RATE))
	_kick()
	Sound.play(d.sound, origin, 0.8 * float(d.get("pitch", 1.0)))
	Sound.play(&"chain", origin)
	Events.screen_shake.emit(float(d.get("shake", 0.05)))
	Events.camera_kick.emit(-Vector2.from_angle(aim_angle) * 1.5)
	Fx.muzzle_flare(origin, aim_angle)
	fired.emit()
	state.changed.emit()
	Net.shot(state.index, { "origin": origin, "aim": aim_angle, "style": "zap", "sound": d.sound, "bullets": [], "bolts": bolts })
	if gun.mag <= 0 and _has_reserve(gun):
		_start_reload(gun)


func _lightning_target(origin: Vector2, reach: float, skip: Dictionary) -> Node2D:
	var best: Node2D = null
	var best_score := INF
	var space := get_world_2d().direct_space_state
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node2D
		if skip.has(enemy) or not enemy.call(&"can_be_hit"):
			continue
		var to := enemy.global_position + Vector2(0, -4) - origin
		var distance := to.length()
		if distance > reach:
			continue
		var off := absf(angle_difference(aim_angle, to.angle()))
		if off > 0.7:
			continue
		var query := PhysicsRayQueryParameters2D.create(origin, origin + to, 1 | 32)
		if not space.intersect_ray(query).is_empty():
			continue
		var score := distance * (1.0 + off * 2.5)
		if score < best_score:
			best_score = score
			best = enemy
	return best


## World position of the middle of the gun sprite (whatever its size and
## grip), so the aim arrow can circle the gun itself.
func center_position() -> Vector2:
	if _sprite.texture == null:
		return _holder.global_position
	return _holder.global_transform * (_sprite.texture.get_size() * 0.5 + _sprite.offset)


## A small fist (outline + skin) drawn where a hand holds the gun.
class GunHand extends Node2D:
	var color := Color("f1c471")

	func _draw() -> void:
		draw_rect(Rect2(-2, -2, 4, 4), Color("141b1b"))
		draw_rect(Rect2(-1, -1, 2, 2), color)
		draw_rect(Rect2(-1, -1, 2, 1), color.lightened(0.25))
