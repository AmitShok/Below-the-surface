extends Node
## Global gameplay event bus (autoload "Events").
## Lets FX, cameras and UI react to gameplay without hard references.
## Also owns game-speed juice: hit-stop (freeze frames) and slow-motion.

signal screen_shake(trauma: float)
## Directional camera nudge (world px), e.g. opposite the aim when firing.
signal camera_kick(offset: Vector2)
## Brief zoom-in punch (0.1 = 10% closer), e.g. on the last kill of a room.
signal camera_punch(amount: float)
## Full-screen white flash (0..1).
signal screen_flash(amount: float)
signal enemy_killed(enemy: Node2D)
## A player bullet connected (drives the reticle hit marker).
signal enemy_hit(enemy: Node2D, is_crit: bool)
signal boss_spawned(boss: Node2D)
signal boss_health_changed(current: float, maximum: float)
signal boss_died(boss: Node2D)
signal player_hurt(player: Node2D)
signal player_died(player: Node2D)
## A player stepped into a room (co-op: players can be in different rooms).
signal room_entered(player: Node2D, room: Node2D)
signal room_cleared(room: Node2D)
## Pedestal / gun pickup: drives the Isaac-style name banner.
signal item_banner(title: String, subtitle: String, quality: int)
signal synergy(title: String, description: String)
signal floor_started(floor_number: int)
## Generic toast in the middle of the screen ("NEED A KEY", "ALL PLAYERS MUST BE HERE").
signal toast(text: String)
## Kill combo changed (count 0 = ended); `left` = 0..1 time remaining.
signal combo(count: int, left: float)
## Big centre callout ("RAMPAGE!", "FLAWLESS!").
signal callout(text: String, color: Color)

var _hit_stop_until := 0
var _slow_until := 0
var _slow_scale := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Time-scale juice is local-only feel; online it would make the host's
## shared world stutter for everyone, so it's skipped there.
func _time_juice_allowed() -> bool:
	return not get_tree().paused and not Net.is_online()


## Freeze-frame for impact. Uses real time so it works while slowed.
func hit_stop(seconds: float) -> void:
	if not _time_juice_allowed() or not Settings.value(&"hit_stop"):
		return
	_hit_stop_until = maxi(_hit_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	_apply()


## Slow motion for `seconds` of real time (last kill, item pickup).
func slow_mo(scale: float, seconds: float) -> void:
	if not _time_juice_allowed():
		return
	_slow_until = maxi(_slow_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	_slow_scale = scale
	_apply()


func _apply() -> void:
	var now := Time.get_ticks_msec()
	if now < _hit_stop_until:
		Engine.time_scale = 0.05
	elif now < _slow_until:
		Engine.time_scale = _slow_scale
	else:
		Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	if Engine.time_scale != 1.0 or _hit_stop_until > 0 or _slow_until > 0:
		var now := Time.get_ticks_msec()
		if now >= _hit_stop_until:
			_hit_stop_until = 0
		if now >= _slow_until:
			_slow_until = 0
		if get_tree().paused:
			Engine.time_scale = 1.0
		else:
			_apply()
