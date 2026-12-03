class_name Enemy
extends CharacterBody2D
## A Ninja Adventure monster driven by EnemyDB data.
##
## Enemies are shared by everyone (co-op): one HP pool, any player's damage
## counts, and all damage goes through take_damage() so online play can make
## the host authoritative later. They only chase players in their own room.

signal died(enemy: Enemy)

const HIT_FLASH := preload("res://shaders/monster.gdshader")
const SHADOW := preload("res://assets/ninja/characters/shadow.png")
const ACTIVATE_DELAY := 0.7
## Elite variants: tougher, aura-tinted, and they drop extra loot.
const ELITES := {
	"frenzied": { "name": "Frenzied", "color": Color(1.7, 0.45, 0.4), "hp": 1.4, "speed": 1.45, "cooldown": 0.6, "scale": 1.0 },
	"bloated": { "name": "Bloated", "color": Color(1.35, 1.05, 0.45), "hp": 2.4, "speed": 0.8, "cooldown": 1.0, "scale": 1.3, "death_ring": 12 },
	"spectral": { "name": "Spectral", "color": Color(0.65, 0.9, 1.7), "hp": 1.6, "speed": 1.15, "cooldown": 0.85, "scale": 1.0 },
}

var id: StringName
var def: Dictionary
## The Room node this enemy belongs to.
var room: Node2D
var hp := 10.0
var max_hp := 10.0
var floor_number := 1
## "" or a key of ELITES.
var elite := ""

var _sprite := Sprite2D.new()
var _body := Node2D.new()
var _shadow := Sprite2D.new()
var _frames: Array = []
var _facing := 0
var _anim_time := 0.0
var _flash := ShaderMaterial.new()
var _knock := Vector2.ZERO
var _attack_timer := 0.0
var _state_timer := 0.0
var _state := "idle"
var _wake := ACTIVATE_DELAY
var _burn_dps := 0.0
var _burn_left := 0.0
var _chill_left := 0.0
var _stun_left := 0.0
var _dead := false
var _wander := Vector2.ZERO
var _spiral := 0.0
var _charge_dir := Vector2.ZERO
var _hurt_cooldown := {}
var _poison_dps := 0.0
var _poison_left := 0.0
var _bleed_dps := 0.0
var _bleed_left := 0.0
var _fear_left := 0.0
## The last player to hit it (burn / poison / bleed kills credit them).
var _last_hitter: Node2D
## Walks around rocks, pits and walls (ground monsters only).
var _path := PathFollower.new()
var _goal := Vector2.ZERO
var _dt := 0.0
## Clients: a copy driven by host snapshots (no AI, HP lives on the host).
var puppet := false
var _net_target := Vector2.ZERO
var _net_facing := 0
var _net_seen := false


func setup(enemy_id: StringName, owner_room: Node2D, floor_value: int) -> void:
	id = enemy_id
	def = EnemyDB.get_enemy(enemy_id)
	room = owner_room
	floor_number = floor_value
	max_hp = float(def.hp) * EnemyDB.hp_scale(floor_value)
	if Run.omen() == "blood_moon":
		max_hp *= 1.3
	if elite != "":
		max_hp *= float(ELITES[elite].hp)
	if Run.has_descent(1):
		max_hp *= 1.25
	hp = max_hp


func _ready() -> void:
	add_to_group(&"enemies")
	collision_layer = 4
	var flying: bool = def.get("flying", false)
	# Spectral elites drift through rocks and pits like flyers.
	collision_mask = 1 if flying or elite == "spectral" else (1 | 32 | 64)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0 if def.get("big", false) else 5.0
	_path.radius = circle.radius
	shape.shape = circle
	shape.position = Vector2(0, -4)
	add_child(shape)

	_shadow.texture = SHADOW
	_shadow.modulate = Color(1, 1, 1, 0.55)
	_shadow.position = Vector2(0, -1)
	add_child(_shadow)
	if elite != "":
		# A small light in the elite colour: it reads even on the darkest floors.
		var aura := PointLight2D.new()
		aura.texture = Player._light_texture()
		aura.texture_scale = 0.28
		aura.color = ELITES[elite].color
		aura.energy = 1.1
		aura.position = Vector2(0, -6)
		add_child(aura)
	add_child(_body)
	_body.add_child(_sprite)
	_sprite.offset = Vector2(0, -8 - (4 if flying else 0))
	_flash.shader = HIT_FLASH
	_flash.set_shader_parameter(&"corrupt", float(FloorThemes.get_theme(floor_number).get("corrupt", 0.0)))
	_sprite.material = _flash
	_body.scale = Vector2.ONE * _base_scale()
	var sheet: Texture2D = load(def.sheet)
	for dir in 4:
		var list: Array[Texture2D] = []
		for row in 4:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(dir * 16, row * 16, 16, 16)
			list.append(atlas)
		_frames.append(list)
	_sprite.texture = _frames[0][0]
	_attack_timer = float(def.get("cooldown", 2.0)) * randf_range(0.6, 1.2)
	_spiral = randf() * TAU
	if def.get("ghost", false):
		_sprite.modulate = Color(1, 1, 1, 0.75)
	# Spawn: rise out of a puff.
	_body.scale = Vector2(0.2, 1.6) * _body.scale
	var target := Vector2.ONE * _base_scale()
	create_tween().tween_property(_body, "scale", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.puff(global_position + Vector2(0, -6), Color(0.25, 0.18, 0.2, 0.8))
	Fx.summon_ring(global_position, ACTIVATE_DELAY)
	_body.modulate.a = 0.0
	create_tween().tween_property(_body, "modulate:a", 1.0, ACTIVATE_DELAY * 0.8)


func can_be_hit() -> bool:
	return not _dead and _state != "buried"


func hit_radius() -> float:
	return 7.0


func target() -> Node2D:
	## Nearest living player in this enemy's room.
	var best: Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node2D
		if not player.call(&"is_alive"):
			continue
		if room and player.get(&"cell") != room.get(&"cell"):
			continue
		var d := global_position.distance_squared_to(player.global_position)
		if d < best_d:
			best_d = d
			best = player
	return best


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_anim_time += delta
	if puppet:
		_puppet_tick(delta)
		return
	_tick_status(delta)
	# Wounded monsters bleed as they move.
	if hp < max_hp * 0.6 and randf() < delta * (4.0 if hp < max_hp * 0.3 else 1.6):
		Blood.drip(global_position + Vector2(randf_range(-4, 4), -8), room)
	if _wake > 0.0:
		_wake -= delta
		_animate(Vector2.ZERO)
		return
	var player := target()
	var move := Vector2.ZERO
	var speed := float(def.speed) * (0.45 if _chill_left > 0.0 else 1.0) * (float(ELITES[elite].speed) if elite != "" else 1.0)
	if _stun_left > 0.0 or player == null:
		move = Vector2.ZERO
	else:
		_goal = player.global_position
		_dt = delta
		move = _think(player, delta)
	velocity = move * speed + _knock
	_knock = _knock.move_toward(Vector2.ZERO, 600.0 * delta)
	move_and_slide()
	_animate(move if move != Vector2.ZERO else (player.global_position - global_position if player else Vector2.ZERO))
	_contact_all()


## Returns the desired move direction (unit-ish) for this frame.
func _think(player: Node2D, delta: float) -> Vector2:
	var to_player := player.global_position - global_position
	var dir := to_player.normalized()
	_attack_timer -= delta
	match String(def.brain):
		"chaser":
			_maybe_attack(player)
			return _steer(dir)
		"hopper":
			# Hop, pause, hop.
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = "hop" if _state != "hop" else "rest"
				_state_timer = 0.45 if _state == "hop" else randf_range(0.4, 0.8)
				if _state == "hop":
					Sound.play(&"hop", global_position)
					_squash(Vector2(1.3, 0.7))
			_maybe_attack(player)
			return _steer(dir) * 1.8 if _state == "hop" else Vector2.ZERO
		"flyer":
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state_timer = randf_range(0.5, 1.2)
				_wander = Vector2.from_angle(randf() * TAU) * 0.8
				Sound.play(&"wings", global_position)
			_maybe_attack(player)
			return (dir * 0.7 + _wander).normalized()
		"turret":
			_maybe_attack(player)
			return Vector2.ZERO
		"spinner":
			if _attack_timer <= 0.0:
				_attack_timer = float(def.cooldown)
				_spiral += 0.45
				for arm in 2:
					EnemyBullet.fire(global_position + Vector2(0, -8), _spiral + PI * arm, 70.0, "fire" if def.get("fire", false) else "small")
				if randf() < 0.15:
					Sound.play(&"enemy_fire", global_position)
			return Vector2.ZERO
		"gunner":
			# Keep a comfortable distance and strafe.
			_maybe_attack(player)
			var dist := to_player.length()
			if dist < 70.0:
				return -dir
			if dist > 130.0:
				return _steer(dir)
			return dir.orthogonal() * (1.0 if int(_anim_time / 2.0) % 2 == 0 else -1.0) * 0.6
		"charger":
			return _charger(player, dir, delta)
		"burrower":
			return _burrower(player, delta)
		"exploder":
			return _exploder(player, to_player, delta)
		"warden":
			return _warden(player, to_player, dir)
		"stalker":
			_stalk(to_player.length())
			return _steer(dir)
	return Vector2.ZERO


## Heads for the target player: straight when the way is clear, otherwise
## along the room's path around rocks, crates and pits. `dir` is the
## straight-line direction (used by flyers and spectral elites).
func _steer(dir: Vector2) -> Vector2:
	if def.get("flying", false) or elite == "spectral":
		return dir
	return _path.direction(self, room, _goal, _dt)


func _charger(player: Node2D, dir: Vector2, delta: float) -> Vector2:
	_state_timer -= delta
	match _state:
		"windup":
			_body.position.x = sin(_anim_time * 60.0) * 1.0
			if _state_timer <= 0.0:
				_state = "charge"
				_state_timer = 0.6
				Sound.play(&"charge", global_position)
			return Vector2.ZERO
		"charge":
			_body.position.x = 0.0
			if _state_timer <= 0.0 or get_slide_collision_count() > 0:
				if get_slide_collision_count() > 0:
					Events.screen_shake.emit(0.15)
					Fx.dust(global_position)
				_state = "rest"
				_state_timer = randf_range(0.6, 1.0)
			return _charge_dir * 3.4
		"rest":
			if _state_timer <= 0.0:
				_state = "stalk"
				_state_timer = randf_range(0.8, 1.6)
			return Vector2.ZERO
	# stalk
	if _state_timer <= 0.0 and global_position.distance_to(player.global_position) < 150.0:
		_state = "windup"
		_state_timer = 0.45
		_charge_dir = dir
		Sound.play(&"enemy_alert", global_position)
		_squash(Vector2(1.3, 0.75))
		return Vector2.ZERO
	return _steer(dir) * 0.7


func _burrower(player: Node2D, delta: float) -> Vector2:
	_state_timer -= delta
	match _state:
		"buried":
			_body.visible = false
			_shadow.scale = Vector2.ONE * 0.6
			if _state_timer <= 0.0:
				# Pop up near the player.
				var spot: Vector2 = room.call(&"random_free_point", player.global_position, 40.0, 90.0) if room else global_position
				global_position = spot
				_state = "up"
				_state_timer = 1.6
				_body.visible = true
				_shadow.scale = Vector2.ONE
				_squash(Vector2(0.6, 1.5))
				Fx.dust(global_position)
				_attack_timer = 0.35
			return Vector2.ZERO
		"up":
			if _attack_timer <= 0.0 and _attack_timer > -1.0:
				_attack_timer = -2.0
				_ring(int(def.get("bullets", 8)), 80.0, "small")
			if _state_timer <= 0.0:
				_state = "buried"
				_state_timer = 1.3
				Fx.dust(global_position)
			return Vector2.ZERO
	_state = "buried"
	_state_timer = 0.8
	return Vector2.ZERO


func _maybe_attack(player: Node2D) -> void:
	if def.attack == "none" or _attack_timer > 0.0:
		return
	_attack_timer = float(def.get("cooldown", 2.0)) * randf_range(0.85, 1.2) * (float(ELITES[elite].cooldown) if elite != "" else 1.0)
	var from := global_position + Vector2(0, -8)
	var angle := from.direction_to(player.global_position + Vector2(0, -6)).angle()
	var style := "fire" if def.get("fire", false) else "small"
	var speed := 85.0 + 8.0 * floor_number
	_squash(Vector2(1.25, 0.8))
	match String(def.attack):
		"aimed":
			EnemyBullet.fire(from, angle, speed, style)
		"spread3":
			for i in 3:
				EnemyBullet.fire(from, angle + (i - 1) * 0.28, speed, style)
		"ring":
			_ring(int(def.get("bullets", 8)), speed * 0.8, style)
		"burst":
			for i in int(def.get("bullets", 3)):
				get_tree().create_timer(0.12 * i, false).timeout.connect(func() -> void:
					if is_inside_tree() and not _dead:
						var a := (global_position + Vector2(0, -8)).direction_to(player.global_position + Vector2(0, -6)).angle()
						EnemyBullet.fire(global_position + Vector2(0, -8), a, speed * 1.1, style))
		"homing":
			EnemyBullet.fire(from, angle, speed * 0.6, "orb", { "homing": 1.6, "life": 4.0 })
	Sound.play(&"enemy_fire" if def.get("fire", false) else &"enemy_shoot", global_position)


func _ring(count: int, speed: float, style: String) -> void:
	var offset := randf() * TAU
	for i in count:
		EnemyBullet.fire(global_position + Vector2(0, -8), offset + TAU * i / count, speed, style)
	Sound.play(&"enemy_shoot", global_position)


## Hurts every local player touching this enemy (puppet players are hurt
## on their own machine).
func _contact_all() -> void:
	if _state == "buried":
		return
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node2D
		if player.get(&"is_local") and global_position.distance_to(player.global_position) < 10.0:
			player.call(&"hurt", 1, global_position)


# --- Network puppet (clients) -------------------------------------------------------

## Host snapshot: position, facing, state flags.
func apply_net(pos: Vector2, facing: int, buried: bool) -> void:
	_net_target = pos
	_net_facing = facing
	_state = "buried" if buried else "idle"
	if not _net_seen:
		_net_seen = true
		global_position = pos


func _puppet_tick(delta: float) -> void:
	var before := global_position
	if _net_target != Vector2.ZERO:
		global_position = global_position.lerp(_net_target, clampf(delta * 12.0, 0.0, 1.0))
	velocity = (global_position - before) / maxf(delta, 0.001)
	_body.visible = _state != "buried"
	_facing = _net_facing
	_sprite.self_modulate = _elite_tint(Color.WHITE)
	if String(def.get("brain", "")) == "stalker":
		var near := INF
		for node in get_tree().get_nodes_in_group(&"players"):
			if node.get(&"is_local"):
				near = minf(near, (node as Node2D).global_position.distance_to(global_position))
		_stalk(near)
	_animate(Vector2.ZERO)
	_contact_all()


func snapshot() -> Array:
	return [String(name), global_position, _facing, _state == "buried"]


# --- Damage & status ----------------------------------------------------------------

## Entry point for every hit. Hits from a remote player's puppet are ignored
## (their own machine reports them); on clients the hit shows locally and is
## sent to the host, which owns the shared HP.
func take_damage(amount: float, knock: Vector2, is_crit: bool, source: Node2D) -> void:
	if _dead:
		return
	if source and source.is_in_group(&"players") and not source.get(&"is_local"):
		return
	if CheatMenu.one_hit and source and source.is_in_group(&"players"):
		amount = maxf(amount, hp + 1.0)
	_hit_feedback(amount, knock, is_crit)
	if source and source.is_in_group(&"players"):
		_last_hitter = source
	if puppet:
		Net.request(&"rq_damage", [String(name), amount, knock, is_crit])
		return
	apply_damage(amount, is_crit, source)


## Host: subtract HP (local hits, or a client's rq_damage).
func apply_damage(amount: float, _is_crit: bool, source: Node2D) -> void:
	if _dead:
		return
	# A nearby Warden soaks most of the hit.
	if is_shielded():
		amount *= 0.35
	hp -= amount
	if hp <= 0.0:
		_die(source)


## Host: a client's hit arrives (it already showed the feedback there).
func apply_remote_damage(amount: float, knock: Vector2) -> void:
	_knock += knock * (0.3 if def.get("big", false) else 1.0)
	_flash.set_shader_parameter(&"flash", 1.0)
	create_tween().tween_method(func(v: float) -> void: _flash.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.12)
	apply_damage(amount, false, null)


func _hit_feedback(amount: float, knock: Vector2, is_crit: bool) -> void:
	_knock += knock * (0.3 if def.get("big", false) else 1.0)
	_flash.set_shader_parameter(&"flash", 1.0)
	create_tween().tween_method(func(v: float) -> void: _flash.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.12)
	_squash(Vector2(1.2, 0.85))
	Blood.spray(global_position + Vector2(0, -8), knock, 6 if is_crit else 3, room)
	DamageNumber.spawn(global_position + Vector2(0, -16), amount, is_crit)
	Sound.play(&"enemy_crit" if is_crit else &"enemy_hit", global_position)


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
	_chill_left = maxf(_chill_left, seconds)


func stun(seconds: float) -> void:
	if puppet:
		return
	_stun_left = maxf(_stun_left, seconds)


## Fear: the monster freezes, shaking (a stun with its own look).
func terrify(seconds: float) -> void:
	if puppet:
		Net.request(&"rq_status", [String(name), "fear", seconds])
		return
	_stun_left = maxf(_stun_left, seconds)
	_fear_left = maxf(_fear_left, seconds)


## Poison / bleed: stacking damage over time (Perks).
func add_dot(kind: String, dps: float) -> void:
	if puppet:
		Net.request(&"rq_status", [String(name), kind, dps])
		return
	if kind == "poison":
		_poison_dps = minf(_poison_dps + dps, max_hp * 0.25)
		_poison_left = 4.0
	elif kind == "bleed":
		_bleed_dps = minf(_bleed_dps + dps, max_hp * 0.3)
		_bleed_left = 3.0


## Execute: below `fraction` of its HP it dies on the spot (host).
func try_execute(fraction: float, source: Node2D) -> void:
	if puppet or _dead or hp > max_hp * fraction:
		return
	Blood.gore(global_position + Vector2(0, -8), _knock, room, 8)
	DamageNumber.spawn(global_position + Vector2(0, -22), hp, true)
	hp = 0.0
	_die(source)


func _tick_status(delta: float) -> void:
	_stun_left = maxf(0.0, _stun_left - delta)
	_chill_left = maxf(0.0, _chill_left - delta)
	var tint := Color.WHITE
	if _chill_left > 0.0:
		tint = Color(0.6, 0.9, 1.4)
	if _stun_left > 0.0:
		tint = Color(0.8, 0.8, 1.2)
	if _burn_left > 0.0:
		_burn_left -= delta
		hp -= _burn_dps * delta
		tint = Color(1.6, 0.9, 0.6)
		if randf() < delta * 6.0:
			Fx.puff(global_position + Vector2(randf_range(-4, 4), -10), Color(1.8, 0.9, 0.4, 0.8))
		Sound.play(&"burn", global_position)
		if hp <= 0.0:
			_die(null)
			return
	if _poison_left > 0.0:
		_poison_left -= delta
		hp -= _poison_dps * delta
		tint *= Color(0.7, 1.5, 0.6)
		if randf() < delta * 5.0:
			Fx.puff(global_position + Vector2(randf_range(-4, 4), -12), Color(0.5, 1.4, 0.3, 0.7))
		if _poison_left <= 0.0:
			_poison_dps = 0.0
		if hp <= 0.0:
			_die(null)
			return
	if _bleed_left > 0.0:
		_bleed_left -= delta
		hp -= _bleed_dps * delta
		tint *= Color(1.4, 0.7, 0.7)
		if randf() < delta * 9.0:
			Blood.drip(global_position + Vector2(randf_range(-5, 5), -6), room)
		if _bleed_left <= 0.0:
			_bleed_dps = 0.0
		if hp <= 0.0:
			_die(null)
			return
	if _fear_left > 0.0:
		_fear_left -= delta
		_body.position.x = sin(_anim_time * 70.0) * 1.2
		tint *= Color(0.75, 0.65, 1.3)
		if _fear_left <= 0.0:
			_body.position.x = 0.0
	if is_shielded():
		tint *= Color(0.85, 0.7, 1.5)
	if def.get("ghost", false):
		tint.a = 0.75
	tint = _elite_tint(tint)
	_sprite.self_modulate = tint


func _die(source: Node2D) -> void:
	if _dead:
		return
	if source == null or not is_instance_valid(source):
		source = _last_hitter if is_instance_valid(_last_hitter) else null
	_death_fx()
	if source and source.get(&"state") is PlayerState:
		(source.get(&"state") as PlayerState).kills += 1
	# Poison is catching: it jumps to every monster close by.
	if _poison_left > 0.0 and _poison_dps > 0.0:
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if node != self and node.has_method(&"add_dot") and (node as Node2D).global_position.distance_to(global_position) < 44.0:
				node.call(&"add_dot", "poison", _poison_dps * 0.6)
		Fx.flash_ring(global_position + Vector2(0, -6), 40.0, Color(0.6, 1.6, 0.4))
	Perks.on_kill(self, source, room)
	Net.broadcast(&"net_enemy_dead", [String(name)])
	if def.has("death_ring"):
		_ring(int(def.death_ring), 70.0, "small")
	if elite != "":
		if ELITES[elite].has("death_ring"):
			_ring(int(ELITES[elite].death_ring), 65.0, "big")
		# Elites leave something worth having.
		if room:
			room.call(&"drop_pickup", ["coin5", "heart", "key", "bomb", "armor", "coin5"].pick_random(), global_position)
		Profile.add("elites")
		Run.run_elites += 1
	if def.has("spawn_on_death") and room:
		for i in 2:
			room.call(&"spawn_enemy", def.spawn_on_death, global_position + Vector2(randf_range(-8, 8), randf_range(-6, 6)))
	# Coin drop chance from greed items.
	var coin_luck := 0.0
	for node in get_tree().get_nodes_in_group(&"players"):
		coin_luck = maxf(coin_luck, float(node.call(&"stat", Stats.Stat.COIN_LUCK)))
	if Run.omen() == "blood_moon":
		coin_luck += 0.08
	if room and randf() < 0.04 + coin_luck:
		room.call(&"drop_pickup", "coin", global_position)
	var heart_drop := 0.0
	for node in get_tree().get_nodes_in_group(&"players"):
		heart_drop = maxf(heart_drop, float(node.call(&"stat", Stats.Stat.HEART_DROP)))
	if room and randf() < heart_drop:
		room.call(&"drop_pickup", "heart_half", global_position)


## Death visuals (host: real death; client: the host said it died).
func _death_fx() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group(&"enemies")
	collision_layer = 0
	Sound.play(&"enemy_die", global_position)
	Events.hit_stop(0.03)
	Events.screen_shake.emit(0.12)
	Blood.burst(global_position, _knock, room, def.get("big", false))
	# Bloaters and splitters leave nothing whole behind.
	if String(def.get("brain", "")) != "exploder" and not def.has("spawn_on_death"):
		Blood.corpse(_sprite.texture, global_position, room, _base_scale(), randf() < 0.5)
	Fx.light_flash(global_position + Vector2(0, -6), 0.3, Color(0.9, 0.2, 0.2), 0.2)
	Events.enemy_killed.emit(self)
	died.emit(self)
	var tween := create_tween()
	tween.tween_property(_body, "scale", Vector2(1.6, 0.2), 0.12)
	tween.tween_callback(queue_free)


func net_die() -> void:
	_death_fx()

func _animate(move: Vector2) -> void:
	if move != Vector2.ZERO:
		if absf(move.x) > absf(move.y):
			_facing = 3 if move.x > 0.0 else 2
		else:
			_facing = 0 if move.y > 0.0 else 1
	var fps := 8.0 if velocity.length() > 5.0 else 4.0
	_sprite.texture = _frames[_facing][int(_anim_time * fps) % 4]
	if def.get("flying", false):
		_sprite.position.y = sin(_anim_time * 5.0) * 2.0


func _squash(amount: Vector2) -> void:
	var base := Vector2.ONE * _base_scale()
	_body.scale = amount * base
	create_tween().tween_property(_body, "scale", base, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)




func _base_scale() -> float:
	return float(def.get("scale", 1.25 if def.get("big", false) else 1.0)) * (float(ELITES[elite].scale) if elite != "" else 1.0)


# --- Newer behaviours -----------------------------------------------------------------

## Bloater: waddles at you; close up it swells for a moment, then bursts
## into a ring of bullets (its death_ring) and a shower of gore.
func _exploder(_player: Node2D, to_player: Vector2, delta: float) -> Vector2:
	if _state == "swell":
		_state_timer -= delta
		_body.scale = Vector2.ONE * _base_scale() * (1.0 + (0.7 - _state_timer) * 0.6)
		_flash.set_shader_parameter(&"flash", 0.5 + 0.5 * sin(_anim_time * 40.0))
		if _state_timer <= 0.0:
			Blood.burst(global_position, Vector2.ZERO, room, true)
			hp = 0.0
			_die(null)
		return Vector2.ZERO
	if to_player.length() < 26.0:
		_state = "swell"
		_state_timer = 0.7
		Sound.play(&"enemy_alert", global_position, 1.4)
		return Vector2.ZERO
	return _steer(to_player.normalized())


## Warden: hangs back behind the other monsters, shielding them (they take
## far less damage near it) and sending slow homing lights at you.
func _warden(player: Node2D, to_player: Vector2, dir: Vector2) -> Vector2:
	_maybe_attack(player)
	var dist := to_player.length()
	if dist < 90.0:
		return -dir
	# Drift towards the middle of its allies.
	var sum := Vector2.ZERO
	var count := 0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node != self and node is Enemy and (node as Enemy).room == room:
			sum += (node as Node2D).global_position
			count += 1
	if count > 0:
		var to_allies := sum / count - global_position
		if to_allies.length() > 30.0:
			return to_allies.normalized() * 0.7
	return dir.orthogonal() * 0.4


## Stalker: almost invisible in the dark until it is close.
func _stalk(distance: float) -> void:
	var alpha := clampf((110.0 - distance) / 70.0, 0.06, 1.0)
	_body.modulate.a = alpha
	if distance < 50.0 and randf() < 0.01:
		Sound.play(&"creak", global_position)


## True when a living Warden (other than this enemy) is close enough to
## shield it.
func is_shielded() -> bool:
	if def.get("brain", "") == "warden":
		return false
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node is Enemy and node != self and String((node as Enemy).def.get("brain", "")) == "warden" and not (node as Enemy)._dead:
			if (node as Node2D).global_position.distance_to(global_position) < 70.0:
				return true
	return false


## Elites pulse with their colour (and spectral ones are see-through).
func _elite_tint(tint: Color) -> Color:
	if elite == "":
		return tint
	var info: Dictionary = ELITES[elite]
	var pulse := 0.35 + 0.25 * sin(_anim_time * 6.0)
	var result := tint.lerp(info.color, pulse)
	if elite == "spectral":
		result.a = minf(tint.a, 0.55 + 0.15 * sin(_anim_time * 3.0))
	return result
