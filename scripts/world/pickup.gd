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


func _toss() -> void:
	var land := global_position + Vector2(randf_range(-14, 14), randf_range(-6, 10))
	var tween := create_tween()
	tween.tween_property(self, "global_position", land, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var hop := _sprite.create_tween()
	hop.tween_property(_sprite, "position:y", -18.0, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(_sprite, "position:y", -6.0, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_time += delta
	_grace -= delta
	if _grace <= 0.0:
		_sprite.position.y = -6.0 + sin(_time * 4.0) * 1.0
	if not collectable or _grace > 0.0:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group(&"players") and body.call(&"is_alive") and _try_collect(body):
			return


func _try_collect(player: Node2D) -> bool:
	var state: PlayerState = player.get(&"state")
	match kind:
		"coin":
			state.coins = mini(99, state.coins + 1)
			Sound.play(&"coin", global_position)
		"coin5":
			state.coins = mini(99, state.coins + 5)
			Sound.play(&"coin", global_position, 0.8)
		"heart", "heart_half":
			if state.hp >= state.max_hp:
				return false
			state.heal(2 if kind == "heart" else 1)
			Sound.play(&"heart", global_position)
		"key":
			state.keys = mini(99, state.keys + 1)
			Sound.play(&"key", global_position)
		"bomb":
			state.bombs = mini(99, state.bombs + 1)
			Sound.play(&"bomb_pick", global_position)
		"ammo":
			state.add_ammo_box()
			Sound.play(&"ammo", global_position)
			DamageNumber.spawn_text(global_position + Vector2(0, -14), "AMMO", Color("71ddee"))
		"armor":
			state.armor = mini(6, state.armor + 1)
			Sound.play(&"armor_break", global_position, 1.4)
	state.changed.emit()
	_collect_fx()
	return true


func _collect_fx() -> void:
	collectable = false
	set_deferred(&"monitoring", false)
	Fx.spark(global_position + Vector2(0, -6), Fx.GLOW_WARM)
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, "position:y", -20.0, 0.18)
	tween.tween_property(_sprite, "scale", Vector2(1.6, 0.4), 0.18)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(queue_free)
