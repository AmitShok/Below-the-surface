class_name Juice
extends Node
## Game-feel director for a floor. Listens to gameplay events and adds:
## - kill combos: kills within 2.4 s chain; each kill pitches the kill
##   sound up, every 5th kill bursts coins out of the victim (host rolls),
##   milestones get big callouts (NICE / GREAT / RAMPAGE / UNSTOPPABLE ...),
## - the last kill of a room: slow-motion, a camera zoom punch and a flash,
## - FLAWLESS!: clear a fight without taking a hit -> bonus loot,
## - gore: every death splats goo on the floor in the monster's own colour
##   (floor decals, capped), plus chunks,
## - item / gun pickups: a short slow-mo beat with a white flash,
## - crits: extra shake and a gold spark.

const COMBO_WINDOW := 2.4
const GOO := preload("res://assets/art/goo.png")
const DROPLET := preload("res://assets/art/droplet.png")
const MAX_DECALS := 220
const CALLOUTS := {
	5: ["NICE!", Color("a8e070")],
	10: ["GREAT!", Color("79b8ce")],
	15: ["RAMPAGE!", Color("ffcb8d")],
	25: ["UNSTOPPABLE!", Color("ef9597")],
	40: ["MASSACRE!", Color("e0394c")],
	60: ["GODLIKE!", Color("d3a2c0")],
}

var game: Node
var combo := 0
var _combo_left := 0.0
var _decals: Array[Node2D] = []
var _colors := {}           # sheet path -> blood colour
var _room_hit := {}         # room cell -> true once a player got hurt there


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.enemy_hit.connect(_on_enemy_hit)
	Events.room_cleared.connect(_on_room_cleared)
	Events.player_hurt.connect(_on_player_hurt)
	Events.item_banner.connect(_on_item)


func _process(delta: float) -> void:
	if combo <= 0:
		return
	_combo_left -= delta
	Events.combo.emit(combo, clampf(_combo_left / COMBO_WINDOW, 0.0, 1.0))
	if _combo_left <= 0.0:
		if combo >= 5:
			Events.toast.emit("COMBO x%d" % combo)
		combo = 0
		Events.combo.emit(0, 0.0)


# --- Kills & combos ----------------------------------------------------------------

func _on_enemy_killed(enemy: Node2D) -> void:
	var at := enemy.global_position
	combo += 1
	_combo_left = COMBO_WINDOW
	Sound.play(&"enemy_crit", at, 1.0 + minf(combo, 20) * 0.04)
	Events.camera_kick.emit((at - _nearest_player_pos(at)).normalized() * 1.2)
	_splat(enemy)
	if CALLOUTS.has(combo):
		var entry: Array = CALLOUTS[combo]
		Events.callout.emit(entry[0], entry[1])
		Events.screen_shake.emit(0.25)
		Sound.play(&"synergy", null, 1.0 + combo * 0.01)
	# Every 5th kill in a chain spills coins (the host owns the loot).
	if combo % 5 == 0 and Net.is_authority():
		var room: Node2D = enemy.get(&"room")
		if room and is_instance_valid(room):
			for i in mini(1 + combo / 10, 4):
				room.call(&"drop_pickup", "coin", at)
			if combo >= 15 and randf() < 0.35:
				room.call(&"drop_pickup", "heart_half", at)


func _on_enemy_hit(enemy: Node2D, is_crit: bool) -> void:
	if is_crit and is_instance_valid(enemy):
		Events.screen_shake.emit(0.12)
		Fx.spark(enemy.global_position + Vector2(0, -8), Fx.GLOW_WARM)


func _nearest_player_pos(at: Vector2) -> Vector2:
	var best := at
	var best_d := INF
	for node in get_tree().get_nodes_in_group(&"players"):
		var d := (node as Node2D).global_position.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = (node as Node2D).global_position
	return best


# --- Room clears ---------------------------------------------------------------------

func _on_player_hurt(player: Node2D) -> void:
	_room_hit[player.get(&"cell")] = true


func _on_room_cleared(room: Node2D) -> void:
	var cell: Vector2i = room.get(&"cell")
	var here := false
	for node in get_tree().get_nodes_in_group(&"players"):
		if node.get(&"is_local") and node.get(&"cell") == cell:
			here = true
	if here:
		# The last kill lands in slow motion.
		Events.slow_mo(0.3, 0.45)
		Events.camera_punch.emit(0.12)
		Events.screen_flash.emit(0.25)
		Events.screen_shake.emit(0.35)
		for dir in 4:
			var door: Node2D = room.call(&"get_door", dir)
			if door:
				Fx.puff(door.global_position)
				Fx.dust(door.global_position)
	var fought: bool = room.get(&"room_type") in ["normal", "boss"]
	if fought and not _room_hit.has(cell):
		if here:
			Events.callout.emit("FLAWLESS!", Color("ffe18d"))
			Sound.play(&"secret")
		if Net.is_authority():
			var center: Vector2 = room.global_position + Geo.ROOM_SIZE * 0.5
			room.call(&"drop_pickup", ["coin5", "key", "bomb", "heart", "ammo", "armor"].pick_random(), center + Vector2(0, 16))
	_room_hit.erase(cell)


func _on_item(_title: String, _subtitle: String, quality: int) -> void:
	Events.slow_mo(0.35, 0.18 + quality * 0.04)
	Events.screen_flash.emit(0.3 + quality * 0.08)
	Events.camera_punch.emit(0.06 + quality * 0.02)


# --- Gore ----------------------------------------------------------------------------

## Goo splat + droplets in the monster's colour, left on the floor.
func _splat(enemy: Node2D) -> void:
	var color := _blood_color(enemy)
	var at := enemy.global_position
	var parent := enemy.get(&"room") as Node2D
	if parent == null or not is_instance_valid(parent):
		return
	var decal := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = GOO
	atlas.region = Rect2((randi() % 3) * 16, 0, 16, 9)
	decal.texture = atlas
	decal.modulate = Color(color.r * 0.8, color.g * 0.8, color.b * 0.8, 0.85)
	decal.flip_h = randf() < 0.5
	decal.rotation = randf_range(-0.4, 0.4)
	decal.z_index = -9
	decal.z_as_relative = false
	decal.scale = Vector2.ONE * (1.6 if enemy is Boss else randf_range(0.9, 1.3))
	parent.add_child(decal)
	decal.global_position = at + Vector2(0, -2)
	_decals.append(decal)
	while _decals.size() > MAX_DECALS:
		var old = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	for i in (14 if enemy is Boss else 5):
		var velocity := Vector2.from_angle(randf() * TAU) * randf_range(30.0, 100.0)
		Fx.debris(DROPLET, at + Vector2(0, -6), velocity, randf_range(50.0, 120.0), color)


func _blood_color(enemy: Node2D) -> Color:
	var def: Dictionary = enemy.get(&"def") if enemy.get(&"def") != null else {}
	var key: String = def.get("sheet", "boss")
	if _colors.has(key):
		return _colors[key]
	var color := Color(0.75, 0.15, 0.2)
	if def.has("sheet"):
		var image: Image = (load(def.sheet) as Texture2D).get_image()
		image.convert(Image.FORMAT_RGBA8)
		var sum := Vector3.ZERO
		var count := 0
		for y in 16:
			for x in 16:
				var c := image.get_pixel(x, y)
				# Skip outlines and near-black so the colour is the body's.
				if c.a > 0.5 and c.get_luminance() > 0.2:
					sum += Vector3(c.r, c.g, c.b)
					count += 1
		if count > 0:
			sum /= count
			color = Color(sum.x, sum.y, sum.z).lerp(Color(0.6, 0.1, 0.12), 0.25)
	_colors[key] = color
	return color


## Online: a partner got hit (their machine reports it) - no FLAWLESS here.
func mark_hurt(cell: Vector2i) -> void:
	_room_hit[cell] = true
