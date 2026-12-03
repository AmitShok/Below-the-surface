class_name Juice
extends Node
## Game-feel director for a floor. Listens to gameplay events and adds:
## - kill combos: kills within 2.4 s chain; each kill pitches the kill
##   sound up, every 5th kill bursts coins out of the victim (host rolls),
##   milestones get big callouts (NICE / GREAT / RAMPAGE / UNSTOPPABLE ...),
## - the last kill of a room: slow-motion, a camera zoom punch and a flash,
## - FLAWLESS!: clear a fight without taking a hit -> bonus loot,
## - item / gun pickups: a short slow-mo beat with a white flash,
## - crits: extra shake and a spurt of blood (Blood handles all gore).

const COMBO_WINDOW := 2.4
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
var _room_hit := {}         # room cell -> true once a player got hurt there


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.enemy_hit.connect(_on_enemy_hit)
	Events.room_cleared.connect(_on_room_cleared)
	Events.player_hurt.connect(_on_player_hurt)
	Events.item_banner.connect(_on_item)
	Events.boss_died.connect(_on_boss_died)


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
	Profile.add("kills")
	_add_per_hero("kills_")
	Profile.best("best_combo", combo)
	Run.run_best_combo = maxi(Run.run_best_combo, combo)
	Sound.play(&"enemy_crit", at, 1.0 + minf(combo, 20) * 0.04)
	Events.camera_kick.emit((at - _nearest_player_pos(at)).normalized() * 1.2)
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
		Blood.spray(enemy.global_position + Vector2(0, -8), Vector2.ZERO, 4, enemy.get(&"room"), PI, 1.3)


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
			Profile.add("flawless")
			Sound.play(&"secret")
		if Net.is_authority():
			var center: Vector2 = room.global_position + Geo.ROOM_SIZE * 0.5
			room.call(&"drop_pickup", ["coin5", "key", "bomb", "heart", "ammo", "armor"].pick_random(), center + Vector2(0, 16))
	_room_hit.erase(cell)


func _on_item(_title: String, _subtitle: String, quality: int) -> void:
	Events.slow_mo(0.35, 0.18 + quality * 0.04)
	Events.screen_flash.emit(0.3 + quality * 0.08)
	Events.camera_punch.emit(0.06 + quality * 0.02)


## Online: a partner got hit (their machine reports it) - no FLAWLESS here.
func mark_hurt(cell: Vector2i) -> void:
	_room_hit[cell] = true


func _on_boss_died(_boss: Node2D) -> void:
	Profile.add("bosses")
	_add_per_hero("bosses_")
	Run.run_bosses += 1
	if Run.players.size() > 1:
		Profile.add("coop_bosses")


## Per-hero counters (skin unlocks): every hero played on this machine.
func _add_per_hero(prefix: String) -> void:
	var heroes := {}
	for state in Run.players:
		if Run.is_local(state):
			heroes[String(state.character)] = true
	for hero in heroes:
		Profile.add(prefix + hero)
