extends Node
## Global gameplay event bus (autoload "Events").
## Lets FX, cameras and UI react to gameplay without hard references.

signal screen_shake(trauma: float)
## Directional camera nudge (world px), e.g. opposite the aim when firing.
signal camera_kick(offset: Vector2)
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

var _hit_stop_until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Freeze-frame for impact. Uses real time so it works while slowed.
func hit_stop(seconds: float) -> void:
	if get_tree().paused or not Settings.value(&"hit_stop"):
		return
	_hit_stop_until = maxi(_hit_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	Engine.time_scale = 0.05


func _process(_delta: float) -> void:
	if _hit_stop_until > 0 and Time.get_ticks_msec() >= _hit_stop_until:
		_hit_stop_until = 0
		Engine.time_scale = 1.0
