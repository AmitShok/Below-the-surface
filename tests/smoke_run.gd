extends Node
## Automated full run (headless works):
##   godot --headless --path . res://tests/smoke_run.tscn
## Plays every floor: walks into every room, kills what spawns, grabs the
## treasure item, bombs the secret wall, beats the boss, takes the trapdoor,
## and checks the run ends in victory. Prints SMOKE RESULT.

var _fails := 0
var _log: Array[String] = []


func _ready() -> void:
	Profile.use_test_profile()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var keeper := Node.new()
	keeper.set_script(load("res://tests/smoke_keeper.gd"))
	get_tree().root.add_child.call_deferred(keeper)
	queue_free()
