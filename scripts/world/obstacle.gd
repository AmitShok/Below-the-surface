class_name Obstacle
extends StaticBody2D
## One layout tile: rock (bombs break it), stone block (permanent), crate
## (shots break it) or pit (blocks walking only - bullets and fliers cross).
## Positioned at the tile's bottom-centre so it y-sorts with actors.

const DUNGEON := preload("res://assets/ninja/tiles/dungeon.png")
const HOLES := preload("res://assets/ninja/tiles/holes.png")

## Atlas tiles (col, row) in dungeon.png.
const ROCK := Vector2i(8, 3)
const BLOCK := Vector2i(0, 2)
const CRATE := Vector2i(2, 1)

var kind := "rock"
var hp := 12.0
var room: Node2D
var _sprite := Sprite2D.new()


static func create(type: String, tile: Vector2i, pit_above: bool, owner_room: Node2D) -> Obstacle:
	var obstacle := Obstacle.new()
	obstacle.kind = type
	obstacle.room = owner_room
	obstacle.position = Geo.tile_center(tile.x, tile.y) + Vector2(0, 8)
	var atlas := AtlasTexture.new()
	match type:
		"rock":
			atlas.atlas = DUNGEON
			atlas.region = Rect2(Vector2(ROCK * 16), Vector2(16, 16))
		"block":
			atlas.atlas = DUNGEON
			atlas.region = Rect2(Vector2(BLOCK * 16), Vector2(16, 16))
		"crate":
			atlas.atlas = DUNGEON
			atlas.region = Rect2(Vector2(CRATE * 16), Vector2(16, 16))
		"pit":
			atlas.atlas = HOLES
			# Interior tile when the pit continues above, rim tile otherwise.
			atlas.region = Rect2(32, 16 if pit_above else 0, 16, 16)
	obstacle._sprite.texture = atlas
	return obstacle


func _ready() -> void:
	_sprite.offset = Vector2(0, -8)
	add_child(_sprite)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	if kind == "pit":
		collision_layer = 64
		rect.size = Vector2(14, 14)
		shape.position = Vector2(0, -8)
		z_index = -8
		z_as_relative = true
	else:
		collision_layer = 32
		rect.size = Vector2(16, 14)
		shape.position = Vector2(0, -7)
	shape.shape = rect
	add_child(shape)
	if kind == "rock" or kind == "crate":
		add_to_group(&"breakable")
	if kind == "crate":
		hp = 10.0


## Bullets hitting crates.
func take_hit(damage: float) -> void:
	if kind != "crate":
		return
	hp -= damage
	_sprite.position.x = randf_range(-1, 1)
	create_tween().tween_property(_sprite, "position:x", 0.0, 0.08)
	if hp <= 0.0:
		shatter()


## Explosions (and crate damage) destroy rocks and crates.
func shatter() -> void:
	if not is_inside_tree() or (kind != "rock" and kind != "crate"):
		return
	Sound.play(&"rock_break", global_position)
	for i in 6:
		Fx.debris(Blood.CHIP, global_position + Vector2(0, -8), Vector2.from_angle(randf() * TAU) * randf_range(30, 80), randf_range(40, 90), Color(0.7, 0.65, 0.6) if kind == "rock" else Color(0.8, 0.6, 0.4))
	Fx.puff(global_position + Vector2(0, -8), Color(0.8, 0.75, 0.7, 0.8))
	# Rocks sometimes hide a little something (Isaac tinted rocks, lite).
	if room and randf() < 0.025:
		room.call(&"spawn_reward_pedestal", "trinket", global_position)
	elif room and randf() < (0.12 if kind == "rock" else 0.2):
		room.call(&"drop_pickup", ["coin", "coin", "bomb", "key", "heart_half"].pick_random(), global_position + Vector2(0, -6))
	if room:
		room.call(&"on_obstacle_removed", self)
	queue_free()
