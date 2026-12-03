class_name ReloadAnim
extends RefCounted
## Mechanical reload animations, one style per kind of gun - parts move
## instead of the whole gun spinning:
##   mag      tilt up, the empty magazine drops out and clatters, a fresh
##            one slides into the well, slide racked, gun settles back
##   revolver muzzle dips, six casings eject, rounds go in one click at a
##            time, cylinder flicked shut
##   shells   break-action opens, two hulls pop out, shells pushed in one
##            by one, snapped shut
##   bolt     string drawn back, a bolt slides into the groove, twang
##   rocket   tube lowered, a rocket fed in from the back, locked with a clunk
##   magic    raised, motes of light spiral into the tip, flash when full
##   cell     spent power cell ejects (still glowing), new cell clicked in
##   fuel     nozzle vents steam, tank sloshes, valve twisted
## Poses are keyed on reload progress (0..1), so any reload speed works.
## Local coordinates are the gun holder's: +x along the barrel, +y towards
## the grip side; positive rotation dips the muzzle.

const MAG := preload("res://assets/art/reload/mag.png")
const SHELL := preload("res://assets/art/reload/shell.png")
const CELL := preload("res://assets/art/reload/cell.png")
const BOLT := preload("res://assets/art/reload/bolt.png")
const ROCKET := preload("res://assets/art/bullets/rocket.png")

const STYLES := {
	&"kunai_pistol": "mag", &"pea_shooter": "mag", &"buzzer": "mag", &"longshot": "mag",
	&"hydra": "mag", &"gatling": "mag", &"banshee": "mag",
	&"six_shooter": "revolver",
	&"boomstick": "shells",
	&"hunter_crossbow": "bolt",
	&"boom_tube": "rocket", &"seeker": "rocket",
	&"spark_wand": "magic", &"nova": "magic", &"bubbler": "magic",
	&"ray_gun": "cell", &"zapper": "cell", &"storm_coil": "cell",
	&"dragon_breath": "fuel", &"plague_spitter": "fuel",
	&"snake_eye": "mag", &"twin_fang": "mag", &"leech_rifle": "mag",
	&"blunderbuss": "shells", &"gravedigger": "shells",
	&"harpoon": "bolt", &"saw_launcher": "bolt", &"headsman": "bolt",
	&"hand_cannon": "rocket",
	&"mitosis": "magic", &"soul_reaver": "magic", &"dread_lantern": "magic", &"bee_hive": "magic", &"starfall": "magic",
}

var gun: Node2D          # the Gun
var holder: Node2D       # rotates / slides
var sprite: Sprite2D     # the gun art (glow)
var style := "mag"
var active := false
var _done := {}
var _prop: Sprite2D      # the part currently being inserted
var _spin := 0.0         # transient extra rotation (snaps, clicks)
var _slide := 0.0        # transient slide along the barrel
var _rest := Vector2.ZERO


func _init(owner_gun: Node2D, owner_holder: Node2D, owner_sprite: Sprite2D) -> void:
	gun = owner_gun
	holder = owner_holder
	sprite = owner_sprite


static func style_for(id: StringName) -> String:
	return STYLES.get(id, "mag")


func start(gun_id: StringName, rest: Vector2) -> void:
	style = style_for(gun_id)
	_rest = rest
	_done.clear()
	_spin = 0.0
	_slide = 0.0
	active = true
	_clear_prop()


func stop() -> void:
	active = false
	_clear_prop()
	holder.rotation = 0.0
	holder.position = _rest
	sprite.self_modulate = Color.WHITE


## Called every frame with reload progress 0..1.
func update(p: float, delta: float) -> void:
	if not active:
		return
	_spin = move_toward(_spin, 0.0, delta * 3.0)
	_slide = move_toward(_slide, 0.0, delta * 30.0)
	var rot := 0.0
	var back := 0.0
	match style:
		"mag":
			rot = -0.55 * _phase(p, 0.0, 0.15, 0.82, 1.0) + sin(p * 30.0) * 0.02 * _phase(p, 0.15, 0.2, 0.45, 0.5)
			_at(p, 0.12, "drop", func() -> void: _drop(MAG, Vector2(1, 3), Color.WHITE))
			_insert(p, MAG, 0.42, 0.62, Vector2(1, 12), Vector2(1, 3))
			_at(p, 0.62, "seat", func() -> void:
				_spin = -0.18
				Sound.play(&"reload_in", gun.global_position, 1.15))
			_at(p, 0.72, "rack", func() -> void:
				_slide = -2.5
				Sound.play(&"empty_click", gun.global_position, 0.8))
		"revolver":
			rot = 0.6 * _phase(p, 0.0, 0.12, 0.8, 0.9) - 0.3 * _phase(p, 0.8, 0.86, 0.9, 1.0)
			_at(p, 0.14, "eject", func() -> void:
				for i in 6:
					Fx.casing(holder.global_position, gun.rotation, gun.scale.y < 0.0))
			for i in 6:
				var t := 0.3 + i * 0.08
				_at(p, t, "round%d" % i, func() -> void:
					_spin = 0.08
					Sound.play(&"casing", gun.global_position, 1.3 + i * 0.05))
			_at(p, 0.82, "flick", func() -> void: Sound.play(&"reload_in", gun.global_position))
		"shells":
			rot = 0.75 * _phase(p, 0.0, 0.12, 0.78, 0.86) - 0.2 * _phase(p, 0.78, 0.84, 0.88, 1.0)
			_at(p, 0.15, "eject", func() -> void:
				_drop(SHELL, Vector2(-2, -1), Color.WHITE)
				_drop(SHELL, Vector2(-1, -1), Color.WHITE))
			_insert(p, SHELL, 0.32, 0.46, Vector2(-8, -6), Vector2(-1, -1))
			_insert(p, SHELL, 0.52, 0.66, Vector2(-8, -6), Vector2(-1, -1), "2")
			_at(p, 0.46, "in1", func() -> void:
				_spin = 0.1
				Sound.play(&"casing", gun.global_position, 0.9))
			_at(p, 0.66, "in2", func() -> void:
				_spin = 0.1
				Sound.play(&"casing", gun.global_position, 0.95))
			_at(p, 0.8, "snap", func() -> void:
				_spin = -0.3
				Sound.play(&"reload_in", gun.global_position, 0.9))
		"bolt":
			back = -3.0 * _phase(p, 0.0, 0.25, 0.72, 0.78)
			rot = -0.12 * _phase(p, 0.0, 0.25, 0.72, 0.8)
			_insert(p, BOLT, 0.28, 0.66, Vector2(-14, -2), Vector2(0, -2))
			_at(p, 0.74, "twang", func() -> void:
				_slide = 2.5
				Sound.play(&"reload_in", gun.global_position, 1.3))
		"rocket":
			rot = 0.35 * _phase(p, 0.0, 0.15, 0.78, 0.9)
			_insert(p, ROCKET, 0.22, 0.68, Vector2(-16, -1), Vector2(-4, -1))
			_at(p, 0.7, "clunk", func() -> void:
				_slide = 2.0
				_spin = -0.12
				Sound.play(&"reload_in", gun.global_position, 0.7))
		"magic":
			rot = -0.7 * _phase(p, 0.0, 0.18, 0.85, 1.0)
			sprite.self_modulate = Color.WHITE.lerp(Color(1.8, 1.9, 2.3), _phase(p, 0.15, 0.85, 0.9, 1.0) * 0.8)
			var mote := int(p * 18.0)
			if p > 0.15 and p < 0.85:
				_at(p, p, "mote%d" % mote, func() -> void: _mote())
			_at(p, 0.86, "flash", func() -> void:
				Fx.flash_ring(gun.call(&"muzzle_position"), 12.0, Color(1.6, 2.2, 2.6))
				Sound.play(&"shot_magic", gun.global_position, 0.7))
		"cell":
			rot = -0.4 * _phase(p, 0.0, 0.15, 0.82, 1.0)
			_at(p, 0.14, "drop", func() -> void: _drop(CELL, Vector2(1, 3), Color(1.4, 1.8, 2.0)))
			_insert(p, CELL, 0.42, 0.64, Vector2(1, 12), Vector2(1, 3))
			_at(p, 0.64, "seat", func() -> void:
				_spin = -0.15
				Fx.zap(holder.global_position)
				Sound.play(&"shot_zap", gun.global_position, 1.6))
		"fuel":
			rot = 0.4 * _phase(p, 0.0, 0.15, 0.8, 1.0) + sin(p * 40.0) * 0.03
			var puff := int(p * 10.0)
			if p > 0.1 and p < 0.7:
				_at(p, p, "puff%d" % puff, func() -> void:
					Fx.puff(gun.call(&"muzzle_position"), Color(0.9, 0.9, 1.0, 0.7))
					Sound.play(&"burn", gun.global_position))
			_at(p, 0.75, "valve", func() -> void:
				_spin = -0.2
				Sound.play(&"reload_in", gun.global_position, 0.8))
	holder.rotation = rot + _spin
	holder.position = _rest + Vector2(back + _slide, 0)


## Final snap back to the aim (also played when the reload completes).
func finish() -> void:
	active = false
	_clear_prop()
	sprite.self_modulate = Color.WHITE
	holder.position = _rest
	var tween := holder.create_tween()
	tween.tween_property(holder, "rotation", 0.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 0 -> 1 between a0..a1, holds 1, then 1 -> 0 between b0..b1 (smoothstep).
static func _phase(p: float, a0: float, a1: float, b0: float, b1: float) -> float:
	var up := smoothstep(a0, a1, p) if a1 > a0 else 1.0
	var down := 1.0 - smoothstep(b0, b1, p) if b1 > b0 else 1.0
	return minf(up, down)


func _at(p: float, t: float, key: String, action: Callable) -> void:
	if p >= t and not _done.has(key):
		_done[key] = true
		action.call()


## A part flying out of the gun and clattering on the floor.
func _drop(texture: Texture2D, local: Vector2, tint: Color) -> void:
	var at: Vector2 = holder.global_transform * local
	var side := -1.0 if gun.scale.y < 0.0 else 1.0
	Fx.debris(texture, at, Vector2(randf_range(-20, 20) - 10.0 * side, randf_range(10, 25)), randf_range(30, 55), tint)


## A part sliding from `from` into `to` (holder space) between t0 and t1.
func _insert(p: float, texture: Texture2D, t0: float, t1: float, from: Vector2, to: Vector2, tag := "") -> void:
	var key := "insert" + tag
	if p < t0 or p > t1 + 0.02:
		if _done.has(key) and p > t1:
			_clear_prop()
			_done.erase(key)
			_done[key + "done"] = true
		return
	if _done.has(key + "done"):
		return
	if not _done.has(key):
		_done[key] = true
		_clear_prop()
		_prop = Sprite2D.new()
		_prop.texture = texture
		_prop.z_index = 2
		holder.add_child(_prop)
	var k := smoothstep(t0, t1, p)
	# Ease in, then a tiny overshoot as it seats.
	_prop.position = from.lerp(to, k).round()
	_prop.modulate.a = clampf((p - t0) / 0.05, 0.0, 1.0)


func _clear_prop() -> void:
	if _prop and is_instance_valid(_prop):
		_prop.queue_free()
	_prop = null


## A mote of light spiralling into the muzzle.
func _mote() -> void:
	var tip: Vector2 = gun.call(&"muzzle_position")
	var spark := Sprite2D.new()
	spark.texture = preload("res://assets/art/spark.png")
	spark.region_enabled = true
	spark.region_rect = Rect2(0, 0, 7, 7)
	spark.modulate = Fx.GLOW_COOL
	spark.material = Fx.unshaded()
	spark.z_index = 8
	Fx.layer().add_child(spark)
	var angle := randf() * TAU
	spark.global_position = tip + Vector2.from_angle(angle) * randf_range(10, 16)
	spark.scale = Vector2.ONE * 0.6
	var tween := spark.create_tween().set_parallel()
	tween.tween_property(spark, "global_position", tip, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(spark, "scale", Vector2.ONE * 0.2, 0.22)
	tween.chain().tween_callback(spark.queue_free)
