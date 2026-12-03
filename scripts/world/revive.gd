class_name Revive
extends Node2D
## Co-op revives: stand next to a downed partner and a ring fills around
## them; when it closes they get back up with a heart (more with Blood
## Oath). Several rescuers don't stack, but the REVIVE_SPEED stat does.
## Walking away lets the ring drain slowly. Downed partners still come back
## on their own when the floor's boss dies.
##
## Online: the rescuer's machine fills the ring and tells everyone; only
## the downed player's own machine actually revives them.

const REVIVE_TIME := 3.0
const REACH := 22.0

var game: Node
var _progress := {}   # player index -> seconds filled
var _time := 0.0


func _ready() -> void:
	z_index = 20
	z_as_relative = false


func _physics_process(delta: float) -> void:
	_time += delta
	if game == null:
		return
	var players: Array = game.get(&"players")
	for downed in players:
		if not is_instance_valid(downed) or downed.is_alive():
			_progress.erase(downed.state.index if is_instance_valid(downed) else -1)
			continue
		var speed := 0.0
		var bonus_hp := 0
		for rescuer in players:
			if rescuer == downed or not rescuer.is_local or not rescuer.is_alive():
				continue
			if rescuer.cell == downed.cell and rescuer.global_position.distance_to(downed.global_position) <= REACH:
				speed = maxf(speed, float(rescuer.stat(Stats.Stat.REVIVE_SPEED)))
				bonus_hp = maxi(bonus_hp, rescuer.state.stat_int(Stats.Stat.REVIVE_HP))
		var index: int = downed.state.index
		var filled: float = _progress.get(index, 0.0)
		if speed > 0.0:
			filled += delta * speed
			if int(filled * 4.0) != int((filled - delta * speed) * 4.0):
				Sound.play(&"heartbeat", downed.global_position, 1.4)
		else:
			filled = maxf(0.0, filled - delta * 0.5)
		if filled >= REVIVE_TIME:
			filled = 0.0
			_revive(downed, 2 + bonus_hp)
		_progress[index] = filled
	queue_redraw()


func _revive(downed: Node2D, hp: int) -> void:
	Events.callout.emit("REVIVED!", Color("a8e070"))
	if downed.get(&"is_local"):
		downed.call(&"revive", hp)
	else:
		Net.world_event("revive", { "player": downed.get(&"state").index, "hp": hp })


## Rings around downed players: a faint pulse ("you can help"), filling
## up while someone stands close.
func _draw() -> void:
	if game == null:
		return
	for downed in game.get(&"players"):
		if not is_instance_valid(downed) or downed.is_alive():
			continue
		var at: Vector2 = downed.global_position + Vector2(0, -8)
		var color: Color = CharacterDB.get_character(downed.state.character).color
		var pulse := 0.35 + 0.25 * sin(_time * 4.0)
		draw_arc(at, 13.0, 0.0, TAU, 32, Color(color, pulse), 1.0)
		var filled: float = _progress.get(downed.state.index, 0.0)
		if filled > 0.0:
			draw_arc(at, 13.0, -PI * 0.5, -PI * 0.5 + TAU * filled / REVIVE_TIME, 32, Color(0.66, 1.0, 0.5), 2.0)
