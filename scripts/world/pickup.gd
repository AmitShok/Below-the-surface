class_name Pickup
extends Area2D
## Coins, hearts, keys, bombs, ammo and armor. Pops out in a little arc,
## bobs, and is collected by touching (hearts stay if you're at full HP).

const I := "res://assets/ninja/items/"
const KINDS := {
	"coin": { "tex": I + "Treasure/Coin2.png", "frames": 4, "size": Vector2i(10, 10) },
	"coin5": { "tex": I + "Treasure/GoldCoin.png", "tint": Color(1.3, 1.2, 0.9) },
	"heart": { "tex": "res://assets/ninja/ui/heart.png", "region": Rect2(64, 0, 16, 16) },
	"heart_half": { "tex": "res://assets/ninja/ui/heart.png", "region": Rect2(32, 0, 16, 16) },
	"key": { "tex": I + "Treasure/GoldKey.png" },
	"bomb": { "tex": I + "Projectile/Bomb.png" },
	"ammo": { "tex": "res://assets/art/pickups/ammo.png" },
	"armor": { "tex": "res://assets/ninja/ui/armor.png", "region": Rect2(48, 0, 16, 16) },
}

var kind := "coin"
## Shop pickups are bought through a Pedestal instead.
var collectable := true
var _sprite: Node2D
var _time := 0.0
var _grace := 0.35
var _request_cooldown := 0.0
## The Room that owns this pickup (for network names).
var room: Node2D


static func spawn(kind_id: String, parent: Node, at: Vector2, toss := true) -> Pickup:
	var pickup := Pickup.new()
	pickup.kind = kind_id
	parent.add_child(pickup)
	pickup.global_position = at
	if toss:
		pickup._toss()
	return pickup


func _ready() -> void:
	add_to_group(&"pickups")
	collision_layer = 128
	collision_mask = 2
	monitorable = false
	var def: Dictionary = KINDS.get(kind, KINDS.coin)
	if def.has("frames"):
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = SpriteSheetUtil.strip(load(def.tex), def.size, 8.0, true)
		anim.play()
		anim.frame = randi() % 4
		_sprite = anim
	else:
		var sprite := Sprite2D.new()
		var tex: Texture2D = load(def.tex)
		if def.has("region"):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = def.region
			tex = atlas
		sprite.texture = tex
		_sprite = sprite
	_sprite.modulate = def.get("tint", Color.WHITE)
	_sprite.position = Vector2(0, -6)
	add_child(_sprite)
	var shadow := Sprite2D.new()
	shadow.texture = preload("res://assets/ninja/characters/shadow.png")
	shadow.modulate = Color(1, 1, 1, 0.4)
	shadow.scale = Vector2(0.7, 0.7)
	shadow.show_behind_parent = true
	add_child(shadow)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	shape.position = Vector2(0, -4)
	add_child(shape)
	_time = randf() * 3.0


func _toss(land := Vector2.INF) -> void:
	if land == Vector2.INF:
		land = global_position + Vector2(randf_range(-14, 14), randf_range(-6, 10))

	var tween := create_tween()
	tween.tween_property(self, "global_position", land, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var hop := _sprite.create_tween()
	hop.tween_property(_sprite, "position:y", -18.0, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(_sprite, "position:y", -6.0, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_time += delta
	_grace -= delta
	_request_cooldown -= delta
	if _grace <= 0.0:
		_sprite.position.y = -6.0 + sin(_time * 4.0) * 1.0
	if not collectable or _grace > 0.0:
		return
	_magnet(delta)
	for body in get_overlapping_bodies():
		if body.is_in_group(&"players") and body.call(&"is_alive") and body.get(&"is_local"):
			var state: PlayerState = body.get(&"state")
			if not can_take(kind, state):
				continue
			if Net.is_authority():
				# Host / offline: take it now and tell everyone it's gone.
				_try_collect(body)
				if room:
					Net.broadcast(&"net_remove_pickup", [room.get(&"cell"), String(name), true])
				return
			elif _request_cooldown <= 0.0 and room:
				# Client: the host owns pickups - ask for it.
				_request_cooldown = 0.5
				Net.request(&"rq_pickup", [room.get(&"cell"), String(name), state.index])
				return


static func can_take(kind_id: String, state: PlayerState) -> bool:
	if kind_id.begins_with("heart"):
		return state.hp < state.max_hp
	return true


## Applies a pickup to a player's state (also used for network grants).
static func apply(kind_id: String, state: PlayerState, at: Vector2) -> void:
	match kind_id:
		"coin":
			state.coins = mini(99, state.coins + 1)
			Profile.best("most_coins", state.coins)
			Sound.play(&"coin", at)
		"coin5":
			state.coins = mini(99, state.coins + 5)
			Profile.best("most_coins", state.coins)
			Sound.play(&"coin", at, 0.8)
		"heart", "heart_half":
			state.heal(2 if kind_id == "heart" else 1)
			Sound.play(&"heart", at)
		"key":
			state.keys = mini(99, state.keys + 1)
			Sound.play(&"key", at)
		"bomb":
			state.bombs = mini(99, state.bombs + 1)
			Sound.play(&"bomb_pick", at)
		"ammo":
			state.add_ammo_box()
			Sound.play(&"ammo", at)
			DamageNumber.spawn_text(at + Vector2(0, -14), "AMMO", Color("71ddee"))
		"armor":
			state.armor = mini(6, state.armor + 1)
			Sound.play(&"armor_break", at, 1.4)
	state.changed.emit()


func _try_collect(player: Node2D) -> bool:
	var state: PlayerState = player.get(&"state")
	if not can_take(kind, state):
		return false
	apply(kind, state, global_position)
	_collect_fx()
	return true


func _collect_fx() -> void:
	if not collectable:
		return
	collectable = false
	set_deferred(&"monitoring", false)
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, "position:y", -20.0, 0.18)
	tween.tween_property(_sprite, "scale", Vector2(1.6, 0.4), 0.18)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(queue_free)


## Coins and ammo get pulled to a nearby player (on their own machine).
func _magnet(delta: float) -> void:
	var always := kind.begins_with("coin") or kind == "ammo"
	var best: Node2D = null
	var best_d := INF
	var reach := 34.0
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node2D
		if not player.get(&"is_local") or not player.call(&"is_alive"):
			continue
		var magnet := float(player.call(&"stat", Stats.Stat.MAGNET))
		# A Lodestone also pulls keys, bombs and armor (not hearts).
		if not always and (magnet <= 1.0 or kind.begins_with("heart")):
			continue
		var d := global_position.distance_to(player.global_position)
		if d < 34.0 * magnet and d < best_d:
			best_d = d
			best = player
			reach = 34.0 * magnet
	if best:
		var pull := clampf((reach - best_d) * 9.0, 60.0, 260.0)
		global_position = global_position.move_toward(best.global_position + Vector2(0, -2), pull * delta)
